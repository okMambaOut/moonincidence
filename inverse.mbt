///|
/// The inverse over Z exists exactly when every diagonal entry is +1 or -1.
/// The complete inverse must be representable, unlike a single system's solution.
pub fn Kernel::inverse(self : Kernel) -> Kernel raise OrderError {
  self.solve_right(Kernel::delta(self.order))
}

///|
pub fn Kernel::mobius(order : Poset) -> Kernel raise OrderError {
  Kernel::zeta(order).inverse()
}

///|
/// Solve a*x=b by column substitution, without constructing the inverse of a.
pub fn Kernel::solve_right(
  self : Kernel,
  rhs : Kernel,
) -> Kernel raise OrderError {
  self.solve_matrix(rhs, false)
}

///|
/// Solve x*a=b by row substitution. Multiplication need not commute.
pub fn Kernel::solve_left(
  self : Kernel,
  rhs : Kernel,
) -> Kernel raise OrderError {
  self.solve_matrix(rhs, true)
}

///|
fn Kernel::solve_matrix(
  self : Kernel,
  rhs : Kernel,
  left : Bool,
) -> Kernel raise OrderError {
  self.compatible(rhs)
  self.check_unit()
  let n = self.order.count
  let coefficients = Array::make(n * n, 0L)
  let vector = Array::make(n, 0L)
  for i in 0..<n {
    for j in 0..<n {
      vector[j] = rhs.coefficients[if left { i * n + j } else { j * n + i }]
    }
    let solution = self.substitute(vector, left)
    for j in 0..<n {
      coefficients[if left { i * n + j } else { j * n + i }] = solution[j]
    }
  }
  { order: self.order, coefficients, }
}
