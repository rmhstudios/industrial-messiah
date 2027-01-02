//! A tree of boxes for tracing without Apple's: only for Macs that cannot trace, so far the virtual ones that test the game.
#![cfg_attr(not(any(target_os = "macos", test)), allow(dead_code))]

/// As mac_rays.metal reads it. count 0: two children at first and first + 1. Else items first .. first + count.
#[repr(C)]
#[derive(Clone, Copy, Debug)]
pub struct Node {
    pub lo: [f32; 3],
    pub first: u32,
    pub hi: [f32; 3],
    pub count: u32,
}
pub type Bounds = [[f32; 3]; 2];
pub const NOTHING: Bounds = [[f32::INFINITY; 3], [f32::NEG_INFINITY; 3]];
pub fn grow(a: Bounds, b: Bounds) -> Bounds {
    [std::array::from_fn(|i| a[0][i].min(b[0][i])), std::array::from_fn(|i| a[1][i].max(b[1][i]))]
}
/// Adds a tree over `boxes` to `nodes` and the order of its items to `order`. Answers the root.
pub fn plant(boxes: &[Bounds], nodes: &mut Vec<Node>, order: &mut Vec<u32>) -> u32 {
    let base = order.len();
    order.extend(0..boxes.len() as u32);
    let root = nodes.len();
    nodes.push(Node { lo: [0.0; 3], first: 0, hi: [0.0; 3], count: 0 });
    let mut todo = vec![(root, base, order.len())];
    while let Some((at, a, b)) = todo.pop() {
        let items = &mut order[a..b];
        let all = items.iter().fold(NOTHING, |x, &i| grow(x, boxes[i as usize]));
        let mid = |i: u32| -> [f32; 3] { std::array::from_fn(|k| boxes[i as usize][0][k] + boxes[i as usize][1][k]) };
        let c = items.iter().fold(NOTHING, |x, &i| grow(x, [mid(i), mid(i)]));
        let axis = (0..3).max_by(|&i, &j| (c[1][i] - c[0][i]).total_cmp(&(c[1][j] - c[0][j]))).unwrap();
        nodes[at] = Node { lo: all[0], first: a as u32, hi: all[1], count: (b - a) as u32 };
        if b - a <= 4 {
            continue;
        }
        let half = items.len() / 2;
        items.select_nth_unstable_by(half, |&i, &j| mid(i)[axis].total_cmp(&mid(j)[axis]));
        let kids = nodes.len();
        nodes[at].first = kids as u32;
        nodes[at].count = 0;
        nodes.extend([Node { lo: [0.0; 3], first: 0, hi: [0.0; 3], count: 0 }; 2]);
        todo.push((kids, a, a + half));
        todo.push((kids + 1, a + half, b));
    }
    root as u32
}
/// The way back from the world into a mesh. m: x, y, z axis and origin.
pub fn invert(m: &[f32]) -> [f32; 12] {
    let (x, y, z) = ([m[0], m[1], m[2]], [m[3], m[4], m[5]], [m[6], m[7], m[8]]);
    let cross =
        |a: [f32; 3], b: [f32; 3]| [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
    let dot = |a: [f32; 3], b: [f32; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let rows = [cross(y, z), cross(z, x), cross(x, y)];
    let k = 1.0 / dot(x, rows[0]);
    let o = [m[9], m[10], m[11]];
    let mut r = [0.0; 12];
    for (i, row) in rows.iter().enumerate() {
        for c in 0..3 {
            r[c * 3 + i] = row[c] * k;
        }
        r[9 + i] = -dot(*row, o) * k;
    }
    r
}
/// The box around a box that was moved.
pub fn moved(b: Bounds, m: &[f32]) -> Bounds {
    (0..8).fold(NOTHING, |r, c| {
        let p: [f32; 3] = std::array::from_fn(|k| b[c >> k & 1][k]);
        let q: [f32; 3] = std::array::from_fn(|k| m[k] * p[0] + m[3 + k] * p[1] + m[6 + k] * p[2] + m[9 + k]);
        grow(r, [q, q])
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn every_item_is_in_the_tree_once() {
        let mut s = 7u32;
        let mut r = || {
            s = s.wrapping_mul(747796405).wrapping_add(2891336453);
            (s >> 16) as f32 / 65536.0 * 90.0
        };
        let boxes: Vec<Bounds> = (0..1000)
            .map(|_| {
                let p = [r(), r(), r()];
                [p, p.map(|x| x + 1.0)]
            })
            .collect();
        let (mut n, mut o) = (vec![], vec![9, 9]);
        let root = plant(&boxes, &mut n, &mut o);
        let (mut todo, mut seen) = (vec![root], vec![0; 1000]);
        while let Some(i) = todo.pop() {
            let k = n[i as usize];
            if k.count == 0 {
                for c in [k.first, k.first + 1] {
                    for a in 0..3 {
                        assert!(n[c as usize].lo[a] >= k.lo[a] && n[c as usize].hi[a] <= k.hi[a]);
                    }
                    todo.push(c);
                }
            }
            for j in k.first..k.first + k.count {
                seen[o[j as usize] as usize] += 1;
            }
        }
        assert!(seen.iter().all(|&x| x == 1));
    }
    #[test]
    fn there_and_back() {
        let m = [0.0, 2.0, 0.0, -1.0, 0.0, 0.5, 0.0, 0.3, 3.0, 5.0, 6.0, 7.0];
        let q = moved([[1.0, 2.0, 3.0]; 2], &m)[0];
        let p = moved([q; 2], &invert(&m))[0];
        assert!((0..3).all(|i| (p[i] - [1.0, 2.0, 3.0][i]).abs() < 1e-4), "{p:?}");
    }
}
