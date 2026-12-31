//! The way of a servant of clay over the tiles between buildings, see scripts/sim/parts/servants.gd. What stands where is known to
//! factory.rs, which asks here with three questions: what a step onto a tile costs, whether a wall bars the edge between two, and where to.
use rustc_hash::FxHashMap;
use std::collections::BinaryHeap;

type T = (i32, i32);
const MOST: usize = 6000; // tiles looked at before it counts as no way
const SIDES: [(i32, i32); 8] = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, 1), (-1, -1), (1, -1)];

/// Metres from `t` to the nearest tile that touches the square at `to` with `size` tiles a side, in tenths of a tile. Never too much.
fn left(t: T, to: T, size: i32) -> i32 {
    let o = |a: i32, b: i32| (b - 1 - a).max(a - b - size).max(0); let (x, y) = (o(t.0, to.0), o(t.1, to.1)); 10 * x.max(y) + 4 * x.min(y)
}
/// Beside it: next to one of its sides, not only at a corner.
fn beside(t: T, to: T, size: i32) -> bool {
    let (x, y) = (t.0 - to.0, t.1 - to.1); let (ix, iy) = ((0..size).contains(&x), (0..size).contains(&y)); ix && (y == -1 || y == size) || iy && (x == -1 || x == size) || ix && iy && size == 1
}
/// Tiles from the one after `from` to one beside the square, None if there is no way. cost: tenths for a step onto a tile, 0 where nobody can go. barred: a wall between two neighbours.
/// The tile one stands on may be anything, so that nobody is stuck in what was built round them.
pub fn way(from: T, to: T, size: i32, reach: i32, cost: impl Fn(T) -> i32, barred: impl Fn(T, T) -> bool) -> Option<Vec<T>> {
    if beside(from, to, size) && cost(from) > 0 { return Some(vec![]); }
    let mut far: FxHashMap<T, (i32, T)> = FxHashMap::default(); let mut heap = BinaryHeap::new(); far.insert(from, (0, from)); heap.push((-left(from, to, size), 0, from));
    while let Some((_, gone, t)) = heap.pop() {
        let gone = -gone; if far[&t].0 < gone { continue; }
        if t != from && beside(t, to, size) {
            let mut r = vec![t]; let mut at = t; while far[&at].1 != from { at = far[&at].1; r.push(at); } r.reverse(); return Some(r);
        }
        if far.len() > MOST { return None; }
        for (i, d) in SIDES.iter().enumerate() {
            let n = (t.0 + d.0, t.1 + d.1); if (n.0 - from.0).abs().max((n.1 - from.1).abs()) > reach { continue; } let c = cost(n); if c == 0 { continue; }
            if i < 4 { if barred(t, n) { continue; } } else {
                let (a, b) = ((n.0, t.1), (t.0, n.1)); if cost(a) == 0 || cost(b) == 0 || barred(t, a) || barred(a, n) || barred(t, b) || barred(b, n) { continue; }
            }
            let g = gone + if i < 4 { c } else { c * 14 / 10 }; if far.get(&n).is_none_or(|q| g < q.0) { far.insert(n, (g, t)); heap.push((-(g + left(n, to, size)), -g, n)); }
        }
    }
    None
}
/// The corners of such a way: what lies in a straight line of plain ground between two of them is left out.
pub fn corners(from: T, tiles: &[T], cost: impl Fn(T) -> i32, barred: impl Fn(T, T) -> bool) -> Vec<T> {
    let straight = |a: T, b: T| {
        let (dx, dy) = (b.0 - a.0, b.1 - a.1); let n = dx.abs().max(dy.abs()) * 4; let mut last = a;
        (1..=n).all(|i| {
            let f = i as f32 / n as f32; let p = (a.0 as f32 + dx as f32 * f, a.1 as f32 + dy as f32 * f);
            for o in [(-0.2, -0.2), (0.2, -0.2), (-0.2, 0.2), (0.2, 0.2)] { if cost(((p.0 + o.0).round() as i32, (p.1 + o.1).round() as i32)) != 10 { return false; } }
            let t = (p.0.round() as i32, p.1.round() as i32); let ok = t == last || (t.0 == last.0 || t.1 == last.1) && !barred(last, t) || { let (u, v) = ((t.0, last.1), (last.0, t.1)); !barred(last, u) && !barred(u, t) && !barred(last, v) && !barred(v, t) }; last = t; ok
        })
    };
    let mut r = vec![]; let mut at = from; let mut i = 0;
    while i < tiles.len() { let mut j = i; while j + 1 < tiles.len() && straight(at, tiles[j + 1]) { j += 1; } at = tiles[j]; r.push(at); i = j + 1; }
    r
}

#[cfg(test)]
mod tests {
    use super::*;
    fn open(_: T) -> i32 { 10 }
    #[test]
    fn over_a_plain_it_is_one_corner() {
        let w = way((0, 0), (10, 4), 2, 40, open, |_, _| false).unwrap(); assert!(beside(*w.last().unwrap(), (10, 4), 2)); assert_eq!(corners((0, 0), &w, open, |_, _| false).len(), 1);
        assert!(way((9, 4), (10, 4), 2, 40, open, |_, _| false).unwrap().is_empty(), "there already");
    }
    #[test]
    fn round_a_house_and_never_through_it() {
        let house = |t: T| if (3..6).contains(&t.0) && (-5..6).contains(&t.1) { 0 } else { 10 }; let w = way((0, 0), (9, 0), 1, 40, house, |_, _| false).unwrap(); assert!(w.iter().all(|t| house(*t) > 0));
        let c = corners((0, 0), &w, house, |_, _| false); assert!(c.len() > 1 && c.len() < 7, "{c:?}"); assert_eq!(c.last(), w.last());
    }
    #[test]
    fn walls_bar_and_doors_do_not() {
        let wall = |a: T, b: T| a.0.min(b.0) == 4 && a.0 != b.0 && a.1 != 7; let w = way((0, 0), (9, 0), 1, 40, open, wall).unwrap(); assert!(w.contains(&(4, 7)) && w.contains(&(5, 7)));
        assert!(way((0, 0), (9, 0), 1, 20, open, |a, b| a.0.min(b.0) == 4 && a.0 != b.0).is_none(), "no way at all");
    }
    #[test]
    fn whoever_is_built_in_gets_out() { let w = way((0, 0), (6, 0), 1, 20, |t| if t.0.abs() < 1 && t.1.abs() < 1 { 0 } else { 10 }, |_, _| false); assert!(w.is_some()); }
}
