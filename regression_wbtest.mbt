///|
test "strict polynomial counts only prefixes that can reach the full ideal" {
  for (n, answer) in [(66, 67L), (67, 1L), (68, 0L)] {
    let p = Poset::chain(n)
    assert_eq(p.order_polynomial(67, true, 100000, 100), answer)
    assert_eq(p.dual().order_polynomial(67, true, 100000, 100), answer)
  }
  let q = Poset::chain(67).disjoint_sum(Poset::chain(1))
  assert_eq(q.order_polynomial(67, true, 200000, 136), 67L)
  // The free two-chain keeps the generic DP path active.
  let r = Poset::chain(67).disjoint_sum(Poset::chain(2))
  assert_eq(r.order_polynomial(67, true, 200000, 204), 2211L)
}

///|
test "zero and two labels avoid the quadratic ideal table" {
  let a = Poset::antichain(16)
  assert_eq(a.order_polynomial(0, false, 1, 1), 0L)
  assert_eq(a.order_polynomial(1, false, 1, 1), 1L)
  let star = Poset::from_relations(17, Array::makei(16, fn(i) { (0, i + 1) }))
  assert_eq(star.order_polynomial(2, true, 100, 1), 1L)
  assert_eq(star.dual().order_polynomial(2, true, 100, 1), 1L)
  assert_eq(
    star.disjoint_sum(Poset::antichain(3)).order_polynomial(2, true, 100, 1),
    8L,
  )
  assert_eq(a.order_polynomial(2, false, 131071, 65536), 65536L)
  for (states, ideals) in [(0, 1), (1, 0)] {
    let bad = try {
      let _ = a.order_polynomial(0, true, states, ideals)
      false
    } catch {
      InvalidBudget => true
      _ => false
    }
    assert_true(bad)
  }
}

///|
test "signed vector transforms and solves are independent of numbering" {
  let p = Poset::from_relations(4, [(1, 0), (2, 0), (3, 0)])
  let h = 5000000000000000000L
  for v in [[0L, -h, h, h], [0L, h, -h, h], [0L, h, h, -h]] {
    let totals = [h, v[1], v[2], v[3]]
    let z = Kernel::zeta(p)
    let mu = Kernel::mobius(p)
    assert_eq(z.apply_lower(v), totals)
    assert_eq(z.solve_lower(totals), v)
    assert_eq(mu.apply_lower(totals), v)
    assert_eq(z.dual().apply_upper(v), totals)
    assert_eq(z.dual().solve_upper(totals), v)
    assert_eq(mu.dual().apply_upper(totals), v)
  }
  let c = Poset::chain(2)
  assert_eq(Kernel::mobius(c).apply_lower([I64_MIN, I64_MIN]), [I64_MIN, 0L])
}

///|
test "representable extreme inverse and direct left and right solves" {
  let p = Poset::from_relations(3, [(0, 2), (2, 1)])
  let a = Kernel::from_matrix(p, [
    [1L, 1L, I64_MAX],
    [0L, 1L, 0L],
    [0L, -1L, 1L],
  ])
  let b = Kernel::from_matrix(p, [
    [1L, I64_MIN, -I64_MAX],
    [0L, 1L, 0L],
    [0L, 1L, 1L],
  ])
  let id = Kernel::delta(p)
  assert_eq(a.convolve(b), id)
  assert_eq(b.convolve(a), id)
  assert_eq(a.inverse(), b)
  assert_eq(b.inverse(), a)
  assert_eq(a.solve_right(id), b)
  assert_eq(a.solve_left(id), b)
}

///|
test "equations need not materialize an unrepresentable inverse" {
  let p = Poset::chain(2)
  let a = Kernel::delta(p).with_coefficient(0, 1, I64_MIN)
  let zero = Kernel::zero(p)
  let overflow = try {
    let _ = a.inverse()
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
  assert_eq(a.solve_right(a), Kernel::delta(p))
  assert_eq(a.solve_left(a), Kernel::delta(p))
  assert_eq(a.solve_right(zero), zero)
  assert_eq(a.solve_left(zero), zero)
}

///|
test "Euler characteristic avoids the large intermediate chain histogram" {
  let p = Poset::chain(69)
  assert_eq(p.reduced_interval_euler(0, 68), 0L)
  assert_eq(p.dual().reduced_interval_euler(68, 0), 0L)
}

///|
test "small ranks do not require the total history count to fit" {
  let mut p = Poset::chain(3).disjoint_sum(Poset::chain(3))
  for _ in 0..<9 {
    p = p.disjoint_sum(Poset::chain(2))
  }
  let first = Array::makei(24, fn(i) { i })
  assert_eq(p.rank_extension(first, 25), 0L)
  assert_eq(p.unrank_extension(0L, 25), first)
  assert_eq(p.rank_extension(p.unrank_extension(1L, 100), 100), 1L)
  let beyond = try {
    let _ = p.unrank_extension(0L, 24)
    false
  } catch {
    BudgetExceeded => true
    _ => false
  }
  assert_true(beyond)
}

///|
test "ideal search charges only real choices and results" {
  let p = Poset::from_relations(5, [(0, 2), (0, 3), (1, 4)])
  for order in [p, p.relabel([0, 1, 2, 4, 3])] {
    assert_eq(order.ideal_size_counts(29, 15), [1L, 2L, 4L, 4L, 3L, 1L])
    let short = try {
      let _ = order.enumerate_ideals(28, 15)
      false
    } catch {
      BudgetExceeded => true
      _ => false
    }
    assert_true(short)
  }
}

///|
test "replay checks closure and identity even when counts and legal histories overlap" {
  let p = Poset::from_relations(4, [(0, 1), (0, 2), (1, 3), (2, 3)])
  let q = Poset::from_relations(4, [(0, 1), (1, 3), (2, 1)])
  let ids = ["schema", "import", "index", "verify"]
  let stored = Poset::from_matrix(p.matrix())
  let redundant = Poset::from_relations(4, [
    (0, 3),
    (0, 1),
    (0, 2),
    (1, 3),
    (2, 3),
  ])
  let h = redundant.replay_extension(1L, stored, ids.copy(), ids, 100)
  assert_eq(h, [0, 2, 1, 3])
  assert_eq(q.rank_extension(h, 100), 0L)
  for (model, keys) in [(q, ids), (p, ["schema", "index", "import", "verify"])] {
    let rejected = try {
      let _ = model.replay_extension(1L, stored, ids, keys, 100)
      false
    } catch {
      IncompatibleOrders => true
      _ => false
    }
    assert_true(rejected)
  }
  let dup = ["a", "b", "b", "d"]
  let duplicate = try {
    let _ = p.replay_extension(1L, p, dup, dup, 100)
    false
  } catch {
    DuplicateVertex(2) => true
    _ => false
  }
  assert_true(duplicate)
  let blank = ["a", "b", "c", ""]
  let invalid = try {
    let _ = p.replay_extension(1L, p, blank, blank, 100)
    false
  } catch {
    InvalidSubset => true
    _ => false
  }
  assert_true(invalid)
  let mismatch = try {
    let _ = p.replay_extension(1L, p, ids, [], 100)
    false
  } catch {
    DimensionMismatch => true
    _ => false
  }
  assert_true(mismatch)
}

///|
test "lift into one parent before combining isomorphic views" {
  let p = Poset::from_relations(4, [(0, 1), (0, 2), (1, 3), (2, 3)])
  let a = [0, 1, 3]
  let b = [0, 2, 3]
  let view = Ideal::generated(p.induced(a), [1])
  let left = view.lift(p, a)
  let right = view.lift(p, b)
  assert_eq(left.join(right).vertices(), [0, 1, 2])
  assert_eq(left.meet(right).vertices(), [0])
  let missing = try {
    let _ = Ideal::full(p.induced(a)).lift(p, a)
    false
  } catch {
    NotIdeal => true
    _ => false
  }
  assert_true(missing)
  let wrong = try {
    let _ = view.lift(p, [0, 1, 2])
    false
  } catch {
    IncompatibleOrders => true
    _ => false
  }
  assert_true(wrong)
  let duplicate = try {
    let _ = view.lift(p, [0, 1, 1])
    false
  } catch {
    DuplicateVertex(1) => true
    _ => false
  }
  assert_true(duplicate)
  let out = try {
    let _ = view.lift(p, [0, 1, 4])
    false
  } catch {
    InvalidVertex(4) => true
    _ => false
  }
  assert_true(out)
}

///|
test "wide signed products cancel before checking the individual output" {
  let p = Poset::chain(3)
  let a = Kernel::from_entries(p, [(0, 2, I64_MIN), (1, 2, I64_MIN), (2, 2, 1L)])
  for edge in [I64_MIN, I64_MAX] {
    let v = [I64_MAX, -I64_MAX, edge]
    assert_eq(a.apply_lower(v), [0L, 0L, edge])
    assert_eq(a.dual().apply_upper(v), [0L, 0L, edge])
    let b = Kernel::from_entries(p, [(0, 0, v[0]), (0, 1, v[1]), (0, 2, v[2])])
    assert_eq(b.convolve(a).coefficient(0, 2), edge)
  }
  let overflow = try {
    let _ = a.apply_lower([I64_MIN, I64_MIN, 0L])
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
}

///|
test "a single Euler coefficient may fit when an earlier one does not" {
  let layer = Poset::antichain(4)
  let mut p = Poset::chain(1)
  for _ in 0..<40 {
    p = p.ordinal_sum(layer)
  }
  p = p.ordinal_sum(Poset::chain(2))
  let overflow = try {
    let _ = p.reduced_interval_euler(0, 161)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
  assert_eq(p.reduced_interval_euler(0, 162), 0L)
}

///|
test "independent strict label intervals avoid enumerating entire layers" {
  let p = Poset::antichain(16).bounded()
  assert_eq(p.order_polynomial(3, true, 131075, 65538), 1L)
  assert_eq(p.dual().order_polynomial(3, true, 1, 1), 1L)
  assert_eq(
    p.disjoint_sum(Poset::antichain(2)).order_polynomial(3, true, 1, 1),
    9L,
  )
  assert_eq(
    Poset::chain(1).order_polynomial(2147483647, true, 1, 1),
    2147483647L,
  )
  let too_many = try {
    let _ = Poset::antichain(63).order_polynomial(2, true, 1, 1)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(too_many)
  // Not all strict intervals are independent: a two-element chain has
  // three, not four, maps into a three-label chain.
  assert_eq(Poset::chain(2).order_polynomial(3, true, 100, 3), 3L)
}

///|
test "largest representable rank survives capping but the next rank overflows" {
  // Two 3-chains and nine 2-chains: 24!/(6^2 * 2^9) histories. The
  // expected permutation comes from multinomial counts of remaining lengths.
  let mut p = Poset::chain(3).disjoint_sum(Poset::chain(3))
  for _ in 0..<9 {
    p = p.disjoint_sum(Poset::chain(2))
  }
  let h = [
    6, 7, 14, 20, 16, 8, 22, 17, 3, 10, 12, 0, 18, 1, 21, 9, 15, 2, 4, 5, 13, 11,
    23, 19,
  ]
  assert_eq(p.unrank_extension(I64_MAX, 314928), h)
  assert_eq(p.rank_extension(h, 314928), I64_MAX)
  let next = [
    6, 7, 14, 20, 16, 8, 22, 17, 3, 10, 12, 0, 18, 1, 21, 9, 15, 2, 4, 5, 13, 19,
    11, 23,
  ]
  let overflow = try {
    let _ = p.rank_extension(next, 314928)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
}
