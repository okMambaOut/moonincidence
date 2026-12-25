///|
fn[T] order_failure(
  f : () -> T raise @moonincidence.OrderError,
) -> @moonincidence.OrderError? {
  try {
    let _ = f()
    None
  } catch {
    error => Some(error)
  }
}

///|
/// A relation is the intersection of all total orders that satisfy its edges.
/// Use only raw permutations here: neither closure nor leq is the oracle.
test "three-vertex constraints and complete matrices agree with raw permutations" {
  let edges = [(0, 1), (0, 2), (1, 0), (1, 2), (2, 0), (2, 1)]
  // Indexed by vertex, each permutation gives the position of that vertex.
  let orders = [
    [0, 1, 2],
    [0, 2, 1],
    [1, 0, 2],
    [1, 2, 0],
    [2, 0, 1],
    [2, 1, 0],
  ]
  for mask in 0..<64 {
    let input = []
    let matrix = Array::makei(3, i => Array::makei(3, j => i == j))
    for i in 0..<6 {
      if (mask & (1 << i)) != 0 {
        let (x, y) = edges[i]
        input.push((x, y))
        matrix[x][y] = true
      }
    }
    let valid = orders.filter(pos => {
      input.iter().all(pair => pos[pair.0] < pos[pair.1])
    })
    if valid.is_empty() {
      assert_eq(
        order_failure(() => @moonincidence.Poset::from_relations(3, input)),
        Some(@moonincidence.Cycle),
      )
      assert_eq(
        order_failure(() => @moonincidence.Poset::from_matrix(matrix)),
        Some(@moonincidence.InvalidMatrix),
      )
      continue
    }
    let expected = Array::makei(3, i => {
      Array::makei(3, j => valid.iter().all(pos => pos[i] <= pos[j]))
    })
    let p = @moonincidence.Poset::from_relations(3, input)
    assert_eq(p.matrix(), expected)
    if expected == matrix {
      assert_eq(@moonincidence.Poset::from_matrix(matrix), p)
    } else {
      assert_eq(
        order_failure(() => @moonincidence.Poset::from_matrix(matrix)),
        Some(@moonincidence.InvalidMatrix),
      )
    }
  }
}

///|
test "invalid relations and index maps fail before access" {
  assert_eq(
    order_failure(() => @moonincidence.Poset::from_relations(1, [(0, 0)])),
    Some(@moonincidence.Cycle),
  )
  assert_eq(
    order_failure(() => @moonincidence.Poset::from_relations(1, [(-1, 0)])),
    Some(@moonincidence.InvalidVertex(-1)),
  )
  for bad in [[[false]], [[true, false], [false]]] {
    assert_eq(
      order_failure(() => @moonincidence.Poset::from_matrix(bad)),
      Some(@moonincidence.InvalidMatrix),
    )
  }
  assert_eq(
    order_failure(() => @moonincidence.Poset::divisibility([6, 2, 6])),
    Some(@moonincidence.DuplicateVertex(2)),
  )
  let p = @moonincidence.Poset::chain(2)
  assert_eq(
    order_failure(() => p.relabel([1])),
    Some(@moonincidence.DimensionMismatch),
  )
  assert_eq(
    order_failure(() => p.relabel([0, 0])),
    Some(@moonincidence.DuplicateVertex(0)),
  )
  assert_eq(p.relabel([1, 0]), p.dual())
}

///|
test "kernel matrices reject ragged rows and coefficients outside the order" {
  let p = @moonincidence.Poset::chain(2).dual()
  for bad in [[[1L, 0L]], [[1L, 0L], [2L]]] {
    assert_eq(
      order_failure(() => @moonincidence.Kernel::from_matrix(p, bad)),
      Some(@moonincidence.DimensionMismatch),
    )
  }
  let original = @moonincidence.Kernel::zeta(p)
  let m = original.matrix()
  m[0][1] = -1L
  assert_eq(
    order_failure(() => @moonincidence.Kernel::from_matrix(p, m)),
    Some(@moonincidence.InvalidCoefficient(0, 1)),
  )
  assert_eq(
    order_failure(() => original.with_coefficient(0, 1, 0L)),
    Some(@moonincidence.InvalidCoefficient(0, 1)),
  )
  assert_eq(
    order_failure(() => original.power(-1)),
    Some(@moonincidence.InvalidSubset),
  )
  assert_eq(original.matrix(), [[1L, 0L], [1L, 1L]])
  assert_eq(p.interval_chain_counts(0, 1), [0L, 0L])
  assert_eq(
    order_failure(() => p.reduced_interval_euler(0, 1)),
    Some(@moonincidence.InvalidSubset),
  )
  assert_false(p.is_antichain([1, 0]))
}

///|
test "equal vertex counts do not make ideals compatible" {
  let p = @moonincidence.Poset::chain(3)
  let a = @moonincidence.Ideal::from_vertices(p, [0])
  let b = @moonincidence.Ideal::from_vertices(p.dual(), [2])
  assert_eq(
    order_failure(() => a.join(b)),
    Some(@moonincidence.IncompatibleOrders),
  )
  assert_eq(
    order_failure(() => a.meet(b)),
    Some(@moonincidence.IncompatibleOrders),
  )
  assert_eq(
    order_failure(() => a.is_subset_of(b)),
    Some(@moonincidence.IncompatibleOrders),
  )
  assert_false(a.is_subset_of(@moonincidence.Ideal::empty(p)))
  assert_eq(
    a.join(
      @moonincidence.Ideal::empty(@moonincidence.Poset::from_matrix(p.matrix())),
    ),
    a,
  )
}

///|
test "a complete history search cannot return a successful prefix" {
  let p = @moonincidence.Poset::from_relations(4, [
    (0, 1),
    (0, 2),
    (1, 3),
    (2, 3),
  ])
  // The two histories share only the empty prefix and [0]: 2 + 3 + 3 states.
  for bounds in [(8, 1), (7, 2)] {
    assert_eq(
      order_failure(() => p.enumerate_extensions(bounds.0, bounds.1)),
      Some(@moonincidence.BudgetExceeded),
    )
  }
  let histories = p.enumerate_extensions(8, 2)
  assert_eq(histories, [[0, 1, 2, 3], [0, 2, 1, 3]])
  histories[0][0] = 3
  assert_eq(histories[1], [0, 2, 1, 3])
  assert_eq(p.enumerate_extensions(8, 2)[0], [0, 1, 2, 3])
}

///|
test "ideal and labeling budgets fail atomically and allow a fresh retry" {
  let p = @moonincidence.Poset::chain(2)
  assert_eq(
    order_failure(() => p.ideal_size_counts(5, 0)),
    Some(@moonincidence.InvalidBudget),
  )
  assert_eq(
    order_failure(() => p.order_polynomial(-1, false, 100, 3)),
    Some(@moonincidence.InvalidSubset),
  )
  // Three ideals: 5 search nodes + 9 pairs + 6 + 6 + 3 weak transitions.
  for budget in [5, 13, 28] {
    assert_eq(
      order_failure(() => p.order_polynomial(3, false, budget, 3)),
      Some(@moonincidence.BudgetExceeded),
    )
  }
  assert_eq(p.ideal_size_counts(5, 3), [1L, 1L, 1L])
  assert_eq(p.order_polynomial(3, false, 29, 3), 6L)
}
