///|
/// Zero-based lexicographic rank, comparing the original integer vertex labels.
/// Only smaller branches need exact counts; the total need not fit Int64.
pub fn Poset::rank_extension(
  self : Poset,
  history : Array[Int32],
  max_states : Int32,
) -> Int64 raise OrderError {
  if !self.is_extension(history) {
    raise NotExtension
  }
  let counter = self.extension_counter(max_states, -1L)
  let mut mask = 0
  let mut rank = 0L
  for target in history {
    if counter.memo.get(mask) is None {
      counter.budget.step()
    }
    for x in 0..<target {
      if counter.ready(mask, x) {
        rank = checked_add(rank, counter.count(mask | (1 << x)))
      }
    }
    mask = mask | (1 << target)
  }
  if counter.memo.get(mask) is None {
    counter.budget.step()
  }
  rank
}

///|
/// Inverse of rank_extension; rank must satisfy 0 <= rank < total histories.
pub fn Poset::unrank_extension(
  self : Poset,
  rank : Int64,
  max_states : Int32,
) -> Array[Int32] raise OrderError {
  if rank < 0L {
    raise RankOutOfRange
  }
  let counter = self.extension_counter(max_states, rank)
  let total = counter.count(0)
  if total >= 0L {
    raise RankOutOfRange
  }
  let out : Array[Int32] = []
  let mut remaining = rank
  let mut mask = 0
  while mask != counter.full {
    let mut selected = -1
    for x in 0..<self.count {
      if counter.ready(mask, x) {
        let ways = counter.count(mask | (1 << x))
        if ways < 0L || remaining < ways {
          selected = x
          break
        }
        remaining = checked_sub(remaining, ways)
      }
    }
    if selected < 0 {
      raise RankOutOfRange
    }
    out.push(selected)
    mask = mask | (1 << selected)
  }
  out
}

///|
/// Replay only with the recorded closure and the same ordered, unique IDs.
/// Save a snapshot of the IDs, not a mutable alias of the current array.
pub fn Poset::replay_extension(
  self : Poset,
  rank : Int64,
  recorded_order : Poset,
  recorded_ids : Array[String],
  current_ids : Array[String],
  max_states : Int32,
) -> Array[Int32] raise OrderError {
  if self != recorded_order {
    raise IncompatibleOrders
  }
  if recorded_ids.length() != self.count || current_ids.length() != self.count {
    raise DimensionMismatch
  }
  for i in 0..<self.count {
    if current_ids[i] != recorded_ids[i] {
      raise IncompatibleOrders
    }
    if current_ids[i] == "" {
      raise InvalidSubset
    }
    for j in 0..<i {
      if current_ids[i] == current_ids[j] {
        raise DuplicateVertex(i)
      }
    }
  }
  self.unrank_extension(rank, max_states)
}
