///|
/// Number of order-preserving maps into a chain of `labels` labels.
/// strict=true requires x<y => f(x)<f(y); otherwise f(x)<=f(y).
/// Both bounds must be positive, even when no ideal search is needed.
pub fn Poset::order_polynomial(
  self : Poset,
  labels : Int32,
  strict : Bool,
  max_states : Int32,
  max_ideals : Int32,
) -> Int64 raise OrderError {
  if labels < 0 {
    raise InvalidSubset
  }
  let budget = WorkBudget::create(max_states)
  if max_ideals <= 0 {
    raise InvalidBudget
  }
  if self.count == 0 {
    return 1L
  }
  if labels == 0 {
    return 0L
  }
  // A strict label belongs to [earliest[x], labels - tails[x] + 1].
  // If every comparison already separates these intervals, all choices
  // are independent. This includes two labels and rigid multilayer orders.
  let tails = if strict {
    self.chain_depths(true)
  } else {
    Array::make(self.count, 1)
  }
  if strict {
    let earliest = self.chain_depths(false)
    let mut independent = true
    for x in 0..<self.count {
      let latest = labels - (tails[x] - 1)
      if latest < earliest[x] {
        return 0L
      }
      for y in 0..<self.count {
        if x != y && self.rel(x, y) && latest >= earliest[y] {
          independent = false
          break
        }
      }
    }
    if independent {
      let mut total = 1L
      for x in 0..<self.count {
        let choices = labels - (tails[x] - 1) - (earliest[x] - 1)
        total = checked_mul(total, choices.to_int64())
      }
      return total
    }
  } else if labels == 1 {
    return 1L
  } else if labels == 2 {
    // The preimage of the lower label is an arbitrary ideal.
    return self.visit_ideals(budget, max_ideals, fn(_) { () }).to_int64()
  }
  let lower = self.minimal()
  if !strict && lower.length() == self.count {
    return label_power(labels, self.count)
  }
  // Leave the two-point chain on the ordinary ideal-budget path.
  if self.count >= 3 {
    let upper = self.maximal()
    if self.complete_layers(lower, upper) {
      // Reversing the order and all labels preserves the count. Put the
      // smaller layer first so stars still start with the largest power.
      let a = lower.length().min(upper.length())
      let b = self.count - a
      let terms = if strict { labels - 1 } else { labels }
      let mut total = 0L
      let mut previous = 0L
      for i in 0..<terms {
        budget.step()
        // The lower layer has maximum label i+1. Each upper vertex
        // independently chooses a label at or above it (above if strict).
        let current = label_power(i + 1, a)
        let ways = checked_mul(current - previous, label_power(terms - i, b))
        total = checked_add(total, ways)
        previous = current
      }
      return total
    }
  }
  let ideals : Array[Ideal] = []
  let count = self.visit_ideals(budget, max_ideals, bits => {
    // Stop as soon as even the pairs seen so far cannot fit. Division
    // avoids overflowing Int32 while checking the quadratic lower bound.
    let n = ideals.length() + 1
    if n > budget.remaining / n {
      raise BudgetExceeded
    }
    ideals.push({ order: self, included: bits.copy(), })
  })
  let predecessors : Array[Array[Int32]] = Array::makei(count, fn(_) { [] })
  let need = Array::make(count, 0)
  let mut empty = -1
  let mut full = -1
  for i in 0..<count {
    if ideals[i].size() == 0 {
      empty = i
    }
    if ideals[i].size() == self.count {
      full = i
    }
    let target = ideals[i].included
    for x in 0..<self.count {
      if !target[x] && tails[x] > need[i] {
        need[i] = tails[x]
      }
    }
    // A strict step may add only maximal elements of its target ideal.
    let required = target.copy()
    if strict {
      for x in ideals[i].removable() {
        required[x] = false
      }
    }
    for j in 0..<count {
      budget.step()
      let source = ideals[j].included
      let mut allowed = true
      for x in 0..<self.count {
        if (source[x] && !target[x]) || (strict && required[x] && !source[x]) {
          allowed = false
          break
        }
      }
      if allowed {
        predecessors[i].push(j)
      }
    }
  }
  let mut previous = Array::make(count, 0L)
  previous[empty] = 1L
  for step in 0..<labels {
    let next = Array::make(count, 0L)
    for i in 0..<count {
      // Every counted prefix can be completed; impossible prefixes can
      // otherwise overflow even when the final answer is just one.
      if need[i] > labels - step - 1 {
        continue
      }
      for j in predecessors[i] {
        budget.step()
        next[i] = checked_add(next[i], previous[j])
      }
    }
    previous = next
  }
  previous[full]
}

///|
fn Poset::complete_layers(
  self : Poset,
  lower : Array[Int32],
  upper : Array[Int32],
) -> Bool {
  if lower.length() + upper.length() != self.count {
    return false
  }
  // The size test alone can hide an isolated point and a middle vertex.
  for x in lower {
    for y in upper {
      if x == y || !self.rel(x, y) {
        return false
      }
    }
  }
  true
}

///|
fn label_power(choices : Int32, vertices : Int32) -> Int64 raise OrderError {
  let mut total = 1L
  for _ in 0..<vertices {
    total = checked_mul(total, choices.to_int64())
  }
  total
}
