///|
test "order polynomial evaluations agree with elementary formulas" {
  let c = Poset::chain(3)
  assert_eq(c.order_polynomial(3, false, 1000, 4), 10L)
  assert_eq(c.order_polynomial(3, true, 1000, 4), 1L)
  assert_eq(c.order_polynomial(2, true, 1000, 4), 0L)
  assert_eq(Poset::antichain(3).order_polynomial(3, true, 2000, 8), 27L)
  assert_eq(Poset::chain(0).order_polynomial(0, false, 10, 1), 1L)
  assert_eq(c.order_polynomial(0, false, 1000, 4), 0L)
}

///|
test "order polynomial charges work after enumeration" {
  let exhausted = try {
    let _ = Poset::chain(3).order_polynomial(100000, false, 100, 8)
    false
  } catch {
    BudgetExceeded => true
    _ => false
  }
  assert_true(exhausted)
}

///|
test "independent weak labels do not require the ideal lattice" {
  let a = Poset::antichain(16)
  for strict in [false, true] {
    assert_eq(a.order_polynomial(3, strict, 1, 1), 43046721L)
  }
  assert_eq(
    Poset::antichain(3).order_polynomial(100000, false, 100, 8),
    1000000000000000L,
  )
  assert_eq(
    Poset::antichain(39).order_polynomial(3, false, 1, 1),
    4052555153018976267L,
  )
  let overflow = try {
    let _ = Poset::antichain(40).order_polynomial(3, false, 1, 1)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
}

///|
test "star label counts use one state per nonzero center choice in either orientation" {
  let p = Poset::from_relations(
    17,
    Array::makei(16, i => (8, if i < 8 { i } else { i + 1 })),
  )
  for star in [p, p.dual()] {
    assert_eq(star.order_polynomial(3, true, 2, 1), 65537L)
    assert_eq(star.order_polynomial(3, false, 3, 1), 43112258L)
    for strict in [false, true] {
      let short = try {
        let _ = star.order_polynomial(3, strict, if strict { 1 } else { 2 }, 1)
        false
      } catch {
        BudgetExceeded => true
        _ => false
      }
      assert_true(short)
    }
  }
}

///|
test "direct counts validate both budgets and detect overflow in a star sum" {
  let a = Poset::antichain(3)
  let star = Poset::chain(1).ordinal_sum(a)
  for p in [a, star] {
    for pair in [(0, 1), (1, 0)] {
      let invalid = try {
        let _ = p.order_polynomial(3, false, pair.0, pair.1)
        false
      } catch {
        InvalidBudget => true
        _ => false
      }
      assert_true(invalid)
    }
  }
  // Every cube fits, but (80000 * 80001 / 2)^2 does not.
  let overflow = try {
    let _ = star.order_polynomial(80000, false, 80000, 1)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
}

///|
test "a disconnected vertex or a comparable pair of leaves prevents the star shortcut" {
  let isolated = Poset::from_relations(4, [(0, 1), (0, 2)])
  let extra = Poset::from_relations(4, [(0, 1), (1, 2), (0, 3)])
  for p in [isolated, isolated.dual()] {
    assert_eq(p.order_polynomial(3, false, 2000, 16), 42L)
    assert_eq(p.order_polynomial(3, true, 2000, 16), 15L)
  }
  for p in [extra, extra.dual()] {
    assert_eq(p.order_polynomial(4, false, 2000, 16), 65L)
    assert_eq(p.order_polynomial(4, true, 2000, 16), 11L)
    let limited = try {
      let _ = p.order_polynomial(4, false, 2000, 1)
      false
    } catch {
      BudgetExceeded => true
      _ => false
    }
    assert_true(limited)
  }
}

///|
test "shared prerequisites count by the lower maximum, without 65539 ideals" {
  let p = Poset::antichain(2).ordinal_sum(Poset::antichain(16))
  for order in [p, p.dual()] {
    // Weak: 3^16 + 3 * 2^16 + 5. Strict: 2^16 + 3.
    assert_eq(order.order_polynomial(3, false, 3, 1), 43243334L)
    assert_eq(order.order_polynomial(3, true, 2, 1), 65539L)
    for strict in [false, true] {
      let short = try {
        let _ = order.order_polynomial(3, strict, if strict { 1 } else { 2 }, 1)
        false
      } catch {
        BudgetExceeded => true
        _ => false
      }
      assert_true(short)
    }
  }
}

///|
test "incomplete layers and hidden middle vertices must use general counting" {
  let missing = Poset::from_relations(4, [(0, 2), (0, 3), (1, 3)])
  assert_eq(missing.order_polynomial(3, false, 2000, 16), 31L)
  assert_eq(missing.order_polynomial(3, true, 2000, 16), 8L)
  let middle = Poset::chain(3).disjoint_sum(Poset::antichain(1))
  assert_eq(middle.order_polynomial(3, false, 2000, 16), 30L)
  assert_eq(middle.order_polynomial(3, true, 2000, 16), 3L)
}

///|
test "complete layers report overflow when a single weighted term exceeds Int64" {
  // The first term fits (3^39); the second term is (2^25 - 1) * 2^39.
  let p = Poset::antichain(25).ordinal_sum(Poset::antichain(39))
  let overflow = try {
    let _ = p.order_polynomial(3, false, 2, 1)
    false
  } catch {
    ArithmeticOverflow => true
    _ => false
  }
  assert_true(overflow)
}
