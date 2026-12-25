///|
/// Fixed-width accumulator for a single output coefficient, not an unbounded
/// integer. A dot has at most 256 products plus one right-hand side. In radix
/// 2^26 even the middle column sums < 3*257*2^52 < 2^62 in absolute value.
priv struct Dot {
  mut a : Int64
  mut b : Int64
  mut c : Int64
  mut d : Int64
  mut e : Int64
}

///|
const RADIX : Int64 = 67108864L

///|
fn Dot::new() -> Dot {
  { a: 0L, b: 0L, c: 0L, d: 0L, e: 0L, }
}

///|
fn Dot::product(self : Dot, x : Int64, y : Int64) -> Unit {
  if x == 0L || y == 0L {
    return
  }
  if x > -RADIX && x < RADIX && y > -RADIX && y < RADIX {
    self.a += x * y
    return
  }
  // Signed remainders keep even Int64.MIN decomposable without negating it.
  let x0 = x % RADIX
  let x1 = x / RADIX % RADIX
  let x2 = x / (RADIX * RADIX)
  let y0 = y % RADIX
  let y1 = y / RADIX % RADIX
  let y2 = y / (RADIX * RADIX)
  self.a += x0 * y0
  self.b += x0 * y1 + x1 * y0
  self.c += x0 * y2 + x1 * y1 + x2 * y0
  self.d += x1 * y2 + x2 * y1
  self.e += x2 * y2
}

///|
/// Carry by arithmetic shift so that all low digits are nonnegative, even
/// for negative sums. The final narrowing accepts exactly [-2^63,2^63-1].
fn Dot::finish(self : Dot, negate : Bool) -> Int64 raise OrderError {
  if self.b == 0L && self.c == 0L && self.d == 0L && self.e == 0L {
    return if negate { checked_neg(self.a) } else { self.a }
  }
  let sign = if negate { -1L } else { 1L }
  let a = self.a * sign
  let b = self.b * sign + (a >> 26)
  let c = self.c * sign + (b >> 26)
  let d = self.d * sign + (c >> 26)
  let e = self.e * sign + (d >> 26)
  if e != 0L && e != -1L {
    raise ArithmeticOverflow
  }
  let mask = RADIX - 1L
  let high = (e * RADIX + (d & mask)) * RADIX + (c & mask)
  if high < -2048L || high >= 2048L {
    raise ArithmeticOverflow
  }
  (high * RADIX + (b & mask)) * RADIX + (a & mask)
}
