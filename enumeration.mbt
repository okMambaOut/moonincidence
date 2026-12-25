///|
priv struct WorkBudget {
  mut remaining : Int32
}

///|
fn WorkBudget::create(max_states : Int32) -> WorkBudget raise OrderError {
  if max_states <= 0 {
    raise InvalidBudget
  }
  { remaining: max_states, }
}

///|
fn WorkBudget::step(self : WorkBudget) -> Unit raise OrderError {
  if self.remaining == 0 {
    raise BudgetExceeded
  }
  self.remaining -= 1
}

///|
/// Complete ideal enumeration, excluding before including in internal linear order.
/// If either bound is insufficient, raises and returns no partial array.
pub fn Poset::enumerate_ideals(
  self : Poset,
  max_states : Int32,
  max_results : Int32,
) -> Array[Ideal] raise OrderError {
  let budget = WorkBudget::create(max_states)
  let out : Array[Ideal] = []
  let _ = self.visit_ideals(budget, max_results, bits => {
    out.push({ order: self, included: bits.copy(), })
  })
  out
}

///|
/// The bit vector is borrowed only for the duration of the callback.
fn Poset::visit_ideals(
  self : Poset,
  budget : WorkBudget,
  max_results : Int32,
  consume : (Array[Bool]) -> Unit raise OrderError,
) -> Int32 raise OrderError {
  if max_results <= 0 {
    raise InvalidBudget
  }
  let included = Array::make(self.count, false)
  let mut found = 0
  fn visit(depth : Int32) -> Unit raise OrderError {
    budget.step()
    // Skip forced exclusions without allocating a one-child search state.
    // Every internal state now has two children, hence exactly 2*I-1 visits
    // for I ideals, independent of tie breaking in the linear extension.
    for pos in depth..<self.count {
      let y = self.linear[pos]
      let mut ready = true
      for x in 0..<self.count {
        if x != y && self.rel(x, y) && !included[x] {
          ready = false
          break
        }
      }
      if ready {
        visit(pos + 1)
        included[y] = true
        visit(pos + 1)
        included[y] = false
        return
      }
    }
    if found >= max_results {
      raise BudgetExceeded
    }
    found += 1
    consume(included)
  }
  visit(0)
  found
}

///|
/// Rank generating coefficients of the ideal lattice, indexed by ideal size.
pub fn Poset::ideal_size_counts(
  self : Poset,
  max_states : Int32,
  max_results : Int32,
) -> Array[Int64] raise OrderError {
  let budget = WorkBudget::create(max_states)
  let counts = Array::make(self.count + 1, 0L)
  let _ = self.visit_ideals(budget, max_results, bits => {
    let ideal : Ideal = { order: self, included: bits, }
    let k = ideal.size()
    counts[k] = checked_add(counts[k], 1L)
  })
  counts
}

///|
/// Complete lexicographic linear extensions; limit exhaustion is an error.
pub fn Poset::enumerate_extensions(
  self : Poset,
  max_states : Int32,
  max_results : Int32,
) -> Array[Array[Int32]] raise OrderError {
  let budget = WorkBudget::create(max_states)
  if max_results <= 0 {
    raise InvalidBudget
  }
  let out : Array[Array[Int32]] = []
  let path : Array[Int32] = []
  fn visit(ideal : Ideal) -> Unit raise OrderError {
    budget.step()
    if path.length() == self.count {
      if out.length() >= max_results {
        raise BudgetExceeded
      }
      out.push(path.copy())
      return
    }
    for x in ideal.addable() {
      path.push(x)
      visit(ideal.add(x))
      let _ = path.pop()
    }
  }
  visit(Ideal::empty(self))
  out
}
