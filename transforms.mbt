///|
fn Kernel::vector_size(
  self : Kernel,
  values : Array[Int64],
) -> Unit raise OrderError {
  if values.length() != self.order.count {
    raise DimensionMismatch
  }
}

///|
/// out[y] = sum(x<=y) kernel(x,y) * values[x].
pub fn Kernel::apply_lower(
  self : Kernel,
  values : Array[Int64],
) -> Array[Int64] raise OrderError {
  self.apply_vector(values, true)
}

///|
/// out[x] = sum(x<=y) kernel(x,y) * values[y].
pub fn Kernel::apply_upper(
  self : Kernel,
  values : Array[Int64],
) -> Array[Int64] raise OrderError {
  self.apply_vector(values, false)
}

///|
fn Kernel::apply_vector(
  self : Kernel,
  values : Array[Int64],
  lower : Bool,
) -> Array[Int64] raise OrderError {
  self.vector_size(values)
  let n = self.order.count
  let out = Array::make(n, 0L)
  for i in 0..<n {
    let sum = Dot::new()
    for j in 0..<n {
      let k = if lower { j * n + i } else { i * n + j }
      sum.product(self.coefficients[k], values[j])
    }
    out[i] = sum.finish(false)
  }
  out
}

///|
fn Kernel::check_unit(self : Kernel) -> Unit raise OrderError {
  let n = self.order.count
  for i in 0..<n {
    let d = self.coefficients[i * n + i]
    if d != 1L && d != -1L {
      raise NonUnitDiagonal(i)
    }
  }
}

///|
/// Substitute in topological order (lower) or reverse order (upper).
/// The caller has validated dimensions and the unit diagonal. Entries outside
/// the order are zero by construction. The sign is applied before narrowing.
fn Kernel::substitute(
  self : Kernel,
  totals : Array[Int64],
  lower : Bool,
) -> Array[Int64] raise OrderError {
  let n = self.order.count
  let out = Array::make(n, 0L)
  for step in 0..<n {
    let i = self.order.linear[if lower { step } else { n - 1 - step }]
    let sum = Dot::new()
    sum.product(totals[i], -1L)
    for t in 0..<step {
      let j = self.order.linear[if lower { t } else { n - 1 - t }]
      let k = if lower { j * n + i } else { i * n + j }
      if out[j] != 0L {
        sum.product(self.coefficients[k], out[j])
      }
    }
    out[i] = sum.finish(self.coefficients[i * n + i] == 1L)
  }
  out
}

///|
/// Recover v from apply_lower(v) without materializing an inverse.
pub fn Kernel::solve_lower(
  self : Kernel,
  totals : Array[Int64],
) -> Array[Int64] raise OrderError {
  self.vector_size(totals)
  self.check_unit()
  self.substitute(totals, true)
}

///|
/// Recover v from apply_upper(v) without materializing an inverse.
pub fn Kernel::solve_upper(
  self : Kernel,
  totals : Array[Int64],
) -> Array[Int64] raise OrderError {
  self.vector_size(totals)
  self.check_unit()
  self.substitute(totals, false)
}
