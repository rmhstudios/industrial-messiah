//! The walls of the houses' fortresses as the raiders know them: a grid of half metre cells over 70 x 70 m round each banner, baked from the models by
//! tools/forts_plan.gd into assets/forts/plans.txt. '#' is shut and high enough to hide behind, 'o' is shut and low, '.' is free. `NativeFoes` asks it
//! where one may step and what one sees, and the way through the gates is a flow field to whom one is after, kept for the cells asked for last.
//! Everything outside a standing fort is as if there were none. Which stand is the part `strongholds`' to say.
use godot::prelude::*;
use std::cell::RefCell;
use std::rc::Rc;

pub const N: usize = 140;
const CELL: f32 = 0.5;
const HALF: f32 = 35.0;
const NEAR: f32 = 40.0; // metres from the middle within which somebody is at a fort at all
const HOLDS: f32 = 35.0; // and within which a post belongs to it
const BAND: [f32; 3] = [0.35, 1.4, 1.8]; // metres above the ground: what shuts a cell stands between the first and the last, and hides if it is above the second
const FIELDS: usize = 48; // flow fields kept
const FAR: u16 = u16::MAX;
type V = [f32; 2];

struct Plan {
    walk: Vec<bool>,
    tall: Vec<bool>,
    wide: Vec<bool>,
    open: Vec<bool>,
} // wide: walk grown by a cell, by the girth of a raider. open: not wide, and there is a way in from outside
struct Stand {
    id: i64,
    house: usize,
    at: V,
    sin: f32,
    cos: f32,
    leash: f32,
}
impl Stand {
    fn local(&self, p: V) -> V {
        let d = [p[0] - self.at[0], p[1] - self.at[1]];
        [d[0] * self.cos - d[1] * self.sin, d[0] * self.sin + d[1] * self.cos]
    }
    fn out(&self, p: V) -> V {
        [self.at[0] + p[0] * self.cos + p[1] * self.sin, self.at[1] - p[0] * self.sin + p[1] * self.cos]
    }
    /// Does the way from a to b come near it?
    fn crosses(&self, a: V, b: V) -> bool {
        let (d, q) = ([b[0] - a[0], b[1] - a[1]], [self.at[0] - a[0], self.at[1] - a[1]]);
        let l = d[0] * d[0] + d[1] * d[1];
        let k = if l > 0.0 { ((q[0] * d[0] + q[1] * d[1]) / l).clamp(0.0, 1.0) } else { 0.0 };
        (q[0] - d[0] * k).powi(2) + (q[1] - d[1] * k).powi(2) < NEAR * NEAR
    }
}

fn cell(p: V) -> Option<usize> {
    let (x, y) = (((p[0] + HALF) / CELL).floor(), ((p[1] + HALF) / CELL).floor());
    (x >= 0.0 && y >= 0.0 && x < N as f32 && y < N as f32).then(|| y as usize * N + x as usize)
}
fn mid(i: usize) -> V {
    [(i % N) as f32 * CELL - HALF + CELL * 0.5, (i / N) as f32 * CELL - HALF + CELL * 0.5]
}
fn on(g: &[bool], p: V) -> bool {
    cell(p).is_some_and(|i| g[i])
}
/// Is nothing of the grid on the way from a to b? `trim` metres at both ends do not count: bodies lean on walls.
fn line(g: &[bool], a: V, b: V, trim: f32) -> bool {
    let d = [b[0] - a[0], b[1] - a[1]];
    let l = (d[0] * d[0] + d[1] * d[1]).sqrt();
    if l <= trim * 2.0 {
        return true;
    }
    let n = ((l - trim * 2.0) / 0.1).ceil() as usize;
    (0..=n).all(|i| {
        let k = (trim + (l - trim * 2.0) * i as f32 / n.max(1) as f32) / l;
        !on(g, [a[0] + d[0] * k, a[1] + d[1] * k])
    })
}
/// How far one gets from a towards b: not into what is shut. Whoever is in it already gets out.
fn reaches(g: &[bool], a: V, b: V) -> bool {
    let d = [b[0] - a[0], b[1] - a[1]];
    let n = ((d[0] * d[0] + d[1] * d[1]).sqrt() / 0.1).ceil().max(1.0) as usize;
    let mut within = on(g, a);
    for i in 1..=n {
        let k = i as f32 / n as f32;
        let shut = on(g, [a[0] + d[0] * k, a[1] + d[1] * k]);
        if shut && !within {
            return false;
        }
        within &= shut;
    }
    true
}
/// The eight cells round one, and what a step there costs. Nobody cuts a corner.
fn steps(g: &[bool], i: usize, mut to: impl FnMut(usize, u16)) {
    let (x, y) = ((i % N) as isize, (i / N) as isize);
    let at = |x: isize, y: isize| {
        (x >= 0 && y >= 0 && x < N as isize && y < N as isize).then(|| y as usize * N + x as usize).filter(|j| !g[*j])
    };
    for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
        if let Some(j) = at(x + dx, y + dy) {
            to(j, 10);
        }
    }
    for (dx, dy) in [(1, 1), (-1, 1), (1, -1), (-1, -1)] {
        if let (Some(j), Some(_), Some(_)) = (at(x + dx, y + dy), at(x + dx, y), at(x, y + dy)) {
            to(j, 14);
        }
    }
}
/// How far every cell is from those. Costs are small whole numbers, so a ring of queues sorts them.
fn flow(g: &[bool], from: &[usize]) -> Vec<u16> {
    let mut d = vec![FAR; N * N];
    let mut ring: [Vec<usize>; 16] = Default::default();
    let mut left = 0;
    for &i in from {
        d[i] = 0;
        ring[0].push(i);
        left += 1;
    }
    let mut at = 0u16;
    while left > 0 {
        while let Some(i) = ring[at as usize % 16].pop() {
            left -= 1;
            if d[i] != at {
                continue;
            }
            steps(g, i, |j, c| {
                let q = at + c;
                if q < d[j] {
                    d[j] = q;
                    ring[q as usize % 16].push(j);
                    left += 1;
                }
            });
        }
        at += 1;
    }
    d
}
impl Plan {
    fn new(text: &str) -> Option<Plan> {
        let c: Vec<u8> = text.bytes().filter(|b| matches!(b, b'.' | b'#' | b'o')).collect();
        if c.len() != N * N {
            return None;
        }
        let walk: Vec<bool> = c.iter().map(|b| *b != b'.').collect();
        let tall = c.iter().map(|b| *b == b'#').collect();
        let mut wide = walk.clone();
        for i in 0..N * N {
            if !walk[i] {
                continue;
            }
            let (x, y) = (i % N, i / N);
            for v in y.saturating_sub(1)..(y + 2).min(N) {
                for u in x.saturating_sub(1)..(x + 2).min(N) {
                    wide[v * N + u] = true;
                }
            }
        }
        let edge: Vec<usize> = (0..N * N)
            .filter(|i| (i % N == 0 || i % N == N - 1 || i / N == 0 || i / N == N - 1) && !wide[*i])
            .collect();
        let open = flow(&wide, &edge).iter().map(|q| *q != FAR).collect();
        Some(Plan { walk, tall, wide, open })
    }
    /// The nearest cell to stand on, within three metres.
    fn spot(&self, p: V) -> Option<usize> {
        let q = [p[0].clamp(-HALF + 0.1, HALF - 0.1), p[1].clamp(-HALF + 0.1, HALF - 0.1)];
        let i = cell(q)?;
        if self.open[i] {
            return Some(i);
        }
        let (x, y) = ((i % N) as isize, (i / N) as isize);
        let mut best: Option<(f32, usize)> = None;
        for r in 1..=6isize {
            for dy in -r..=r {
                for dx in -r..=r {
                    if dx.abs() != r && dy.abs() != r {
                        continue;
                    }
                    let (u, v) = (x + dx, y + dy);
                    if u < 0 || v < 0 || u >= N as isize || v >= N as isize {
                        continue;
                    }
                    let j = v as usize * N + u as usize;
                    if !self.open[j] {
                        continue;
                    }
                    let m = mid(j);
                    // rather on this side of whatever stands there
                    let k = (m[0] - p[0]).hypot(m[1] - p[1]) + if line(&self.walk, m, p, 0.3) { 0.0 } else { 10.0 };
                    if best.is_none_or(|b| k < b.0) {
                        best = Some((k, j));
                    }
                }
            }
            if best.is_some_and(|b| b.0 < 10.0) {
                break;
            }
        }
        best.map(|b| b.1)
    }
}

/// The plans and the forts that stand. Plain Rust, so that the tests run without the engine.
#[derive(Default)]
pub struct Walls {
    plans: [Option<Plan>; 4],
    stands: Vec<Stand>,
    fields: RefCell<Vec<(usize, Rc<Vec<u16>>)>>,
}
impl Walls {
    pub fn plan(&mut self, house: usize, text: &str) -> bool {
        let Some(slot) = self.plans.get_mut(house) else { return false };
        *slot = Plan::new(text);
        self.fields.borrow_mut().clear();
        slot.is_some()
    }
    pub fn put(&mut self, id: i64, house: usize, at: V, heading: f32, leash: f32) {
        self.drop_(id);
        if self.plans.get(house).is_some_and(|p| p.is_some()) {
            let (sin, cos) = heading.sin_cos();
            self.stands.push(Stand { id, house, at, sin, cos, leash });
        }
    }
    pub fn drop_(&mut self, id: i64) {
        self.stands.retain(|s| s.id != id);
    }
    pub fn clear(&mut self) {
        self.stands.clear();
    }
    pub fn none(&self) -> bool {
        self.stands.is_empty()
    }
    fn each(&self, a: V, b: V) -> impl Iterator<Item = (&Stand, &Plan)> {
        self.stands.iter().filter(move |s| s.crosses(a, b)).filter_map(|s| self.plans[s.house].as_ref().map(|p| (s, p)))
    }
    pub fn near(&self, p: V) -> bool {
        self.each(p, p).next().is_some()
    }
    /// The fort that somebody's post belongs to: its middle, and how far from it its guards follow once they are all called.
    pub fn home(&self, p: V) -> Option<(V, f32)> {
        self.stands.iter().find(|s| (p[0] - s.at[0]).hypot(p[1] - s.at[1]) < HOLDS).map(|s| (s.at, s.leash))
    }
    /// Is there nothing to stand on in that spot?
    pub fn shut(&self, p: V) -> bool {
        self.each(p, p).any(|(s, q)| on(&q.walk, s.local(p)))
    }
    pub fn sees(&self, a: V, b: V) -> bool {
        self.each(a, b).all(|(s, q)| line(&q.tall, s.local(a), s.local(b), 0.4))
    }
    /// Is the straight way from a to b one that a body gets along?
    pub fn clear_way(&self, a: V, b: V) -> bool {
        self.each(a, b).all(|(s, q)| {
            let (a, b) = (s.local(a), s.local(b));
            line(&q.wide, a, b, 0.7) && line(&q.walk, a, b, 0.25)
        })
    }
    /// Where a step from a to b ends: along the wall if it does not go through.
    pub fn step(&self, a: V, b: V) -> V {
        let mut b = b;
        for (s, q) in self.each(a, b) {
            let (u, v) = (s.local(a), s.local(b));
            if reaches(&q.walk, u, v) {
                continue;
            }
            let w = [[v[0], u[1]], [u[0], v[1]]];
            let first = if (v[0] - u[0]).abs() >= (v[1] - u[1]).abs() { [0, 1] } else { [1, 0] };
            b = first
                .iter()
                .map(|k| w[*k])
                .find(|w| (w[0] - u[0]).hypot(w[1] - u[1]) > 0.005 && reaches(&q.walk, u, *w))
                .map_or(a, |w| s.out(w));
        }
        b
    }
    /// Out of a wall, for whoever was put into one.
    pub fn out_of(&self, p: V) -> V {
        self.each(p, p)
            .find(|(s, q)| on(&q.walk, s.local(p)))
            .and_then(|(s, q)| q.spot(s.local(p)).map(|i| s.out(mid(i))))
            .unwrap_or(p)
    }
    fn field(&self, house: usize, to: usize) -> Rc<Vec<u16>> {
        let key = house * N * N + to;
        let mut kept = self.fields.borrow_mut();
        if let Some(i) = kept.iter().position(|q| q.0 == key) {
            let q = kept.remove(i);
            let f = q.1.clone();
            kept.push(q);
            return f;
        }
        let f = Rc::new(flow(&self.plans[house].as_ref().unwrap().wide, &[to]));
        if kept.len() >= FIELDS {
            kept.remove(0);
        }
        kept.push((key, f.clone()));
        f
    }
    /// Where to walk now to get from a to b: b itself, or the farthest point of the way there that one walks straight to.
    pub fn next(&self, a: V, b: V) -> V {
        if self.clear_way(a, b) {
            return b;
        }
        let Some((s, q)) = self.each(a, b).next() else { return b };
        let (u, v) = (s.local(a), s.local(b));
        let (Some(mut i), Some(t)) = (q.spot(u), q.spot(v)) else { return b };
        let f = self.field(s.house, t);
        if f[i] == FAR {
            return b;
        }
        let mut best = mid(i);
        let mut seen = (best[0] - u[0]).hypot(best[1] - u[1]) > 0.4;
        for _ in 0..40 {
            if i == t {
                break;
            }
            let mut to = i;
            steps(&q.wide, i, |j, _| {
                if f[j] < f[to] {
                    to = j;
                }
            });
            if to == i {
                break;
            }
            i = to;
            let m = mid(i);
            if seen && !(line(&q.wide, u, m, 0.7) && line(&q.walk, u, m, 0.0)) {
                break;
            }
            best = m;
            seen |= (m[0] - u[0]).hypot(m[1] - u[1]) > 0.4;
        }
        s.out(best)
    }
    /// Is there a way at all?
    pub fn connected(&self, a: V, b: V) -> bool {
        let Some((s, q)) = self.each(a, b).next() else { return true };
        match (q.spot(s.local(a)), q.spot(s.local(b))) {
            (Some(i), Some(t)) => self.field(s.house, t)[i] != FAR,
            _ => false,
        }
    }
}

/// The part of a triangle between two heights.
fn cut(t: &[Vector3], low: f32, high: f32) -> Vec<Vector3> {
    let mut p = t.to_vec();
    for (y, up) in [(low, 1.0f32), (high, -1.0)] {
        let mut out = vec![];
        for i in 0..p.len() {
            let (a, b) = (p[i], p[(i + 1) % p.len()]);
            let (ia, ib) = ((a.y - y) * up >= 0.0, (b.y - y) * up >= 0.0);
            if ia {
                out.push(a);
            }
            if ia != ib {
                out.push(a + (b - a) * ((y - a.y) / (b.y - a.y)));
            }
        }
        p = out;
    }
    p
}
/// Marks every cell under it: along its edges, and whose middle it covers.
fn cover(g: &mut [u8], p: &[Vector3], with: u8) {
    if p.is_empty() {
        return;
    }
    let mut mark = |q: V| {
        if let Some(i) = cell(q) {
            g[i] = g[i].max(with);
        }
    };
    let (mut lo, mut hi) = ([f32::MAX; 2], [f32::MIN; 2]);
    for i in 0..p.len() {
        let (a, b) = (p[i], p[(i + 1) % p.len()]);
        let n = ((b.x - a.x).hypot(b.z - a.z) / 0.1).ceil().max(1.0) as usize;
        for k in 0..=n {
            let q = a + (b - a) * (k as f32 / n as f32);
            mark([q.x, q.z]);
        }
        lo = [lo[0].min(a.x), lo[1].min(a.z)];
        hi = [hi[0].max(a.x), hi[1].max(a.z)];
    }
    let mut y = ((lo[1] + HALF) / CELL).floor() * CELL - HALF + CELL * 0.5;
    while y <= hi[1] {
        let mut x = ((lo[0] + HALF) / CELL).floor() * CELL - HALF + CELL * 0.5;
        while x <= hi[0] {
            let side = (0..p.len()).map(|i| {
                let (a, b) = (p[i], p[(i + 1) % p.len()]);
                (b.x - a.x) * (y - a.z) - (b.z - a.z) * (x - a.x)
            });
            let (mut pos, mut neg) = (false, false);
            for s in side {
                pos |= s > 1e-6;
                neg |= s < -1e-6;
            }
            if pos != neg {
                mark([x, y]);
            }
            x += CELL;
        }
        y += CELL;
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeFort {
    pub walls: Walls,
    base: Base<RefCounted>,
}
fn v(p: Vector2) -> V {
    [p.x, p.y]
}
fn g(p: V) -> Vector2 {
    Vector2::new(p[0], p[1])
}
#[godot_api]
impl NativeFort {
    /// The plan of that house, as `tools/forts_plan.gd` writes it. False if it is none.
    #[func]
    fn plan(&mut self, house: i64, text: GString) -> bool {
        self.walls.plan(house.max(0) as usize, &text.to_string())
    }
    /// A fort stands: its number, house, banner and heading, and how far from the banner its guards follow.
    #[func]
    fn put(&mut self, id: i64, house: i64, at: Vector2, heading: f32, leash: f32) {
        self.walls.put(id, house.max(0) as usize, v(at), heading, leash);
    }
    #[func]
    fn drop_(&mut self, id: i64) {
        self.walls.drop_(id);
    }
    #[func]
    fn clear(&mut self) {
        self.walls.clear();
    }
    #[func]
    fn standing(&self) -> PackedInt64Array {
        self.walls.stands.iter().map(|s| s.id).collect()
    }
    #[func]
    fn shut(&self, p: Vector2) -> bool {
        self.walls.shut(v(p))
    }
    #[func]
    fn sees(&self, a: Vector2, b: Vector2) -> bool {
        self.walls.sees(v(a), v(b))
    }
    #[func]
    fn way(&self, a: Vector2, b: Vector2) -> Vector2 {
        g(self.walls.next(v(a), v(b)))
    }
    #[func]
    fn connected(&self, a: Vector2, b: Vector2) -> bool {
        self.walls.connected(v(a), v(b))
    }
    /// For the baking: three corners for each triangle of the models, in the fortress's own frame, onto what is baked so far (empty: nothing): one byte
    /// for each cell, 0 free, 1 shut and low, 2 shut and high.
    #[func]
    fn bake(tris: PackedVector3Array, grid: PackedByteArray) -> PackedByteArray {
        let mut out = grid.to_vec();
        out.resize(N * N, 0);
        for t in tris.as_slice().as_chunks::<3>().0 {
            cover(&mut out, &cut(t, BAND[0], BAND[2]), 1);
            cover(&mut out, &cut(t, BAND[1], BAND[2]), 2);
        }
        PackedByteArray::from(out)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// A square of walls with a gate to -z, and a hut in the middle.
    fn square() -> String {
        let mut s = String::new();
        for y in 0..N {
            for x in 0..N {
                let m = mid(y * N + x);
                let r = m[0].abs().max(m[1].abs());
                s.push(
                    if (19.0..20.0).contains(&r) && !(m[1] < 0.0 && m[0].abs() < 2.0)
                        || m[0].abs() < 3.0 && (4.0..8.0).contains(&m[1])
                    {
                        '#'
                    } else {
                        '.'
                    },
                );
            }
            s.push('\n');
        }
        s
    }
    #[test]
    fn walls_stop_and_the_gate_leads_in() {
        let mut w = Walls::default();
        assert!(w.plan(1, &square()));
        w.put(4, 1, [100.0, 50.0], 0.7, 45.0);
        let s = &w.stands[0];
        let (inside, behind) = (s.out([0.0, 0.0]), s.out([0.0, 30.0]));
        assert!(
            !w.sees(inside, behind)
                && w.sees(inside, s.out([0.0, -30.0]))
                && !w.clear_way(behind, inside)
                && w.connected(behind, inside)
        );
        let mut p = behind;
        let mut t = 0;
        while (p[0] - inside[0]).hypot(p[1] - inside[1]) > 1.0 && t < 4000 {
            let q = w.next(p, inside);
            let d = [q[0] - p[0], q[1] - p[1]];
            let l = d[0].hypot(d[1]).max(1e-6);
            let to = w.step(p, [p[0] + d[0] / l * 0.23, p[1] + d[1] / l * 0.23]);
            assert!(!w.shut(to));
            p = to;
            t += 1;
        }
        assert!(t < 600, "got there in {t} steps");
        let a = s.out([10.0, 17.0]);
        let b = w.step(a, s.out([10.0, 22.0]));
        assert!(!w.shut(b) && w.sees(a, b), "thrown against a wall");
    }
    #[test]
    fn bench_24_raiders() {
        let mut w = Walls::default();
        w.plan(1, &square());
        w.put(4, 1, [0.0, 0.0], 0.0, 45.0);
        let mut at: Vec<V> = (0..24).map(|i| [-22.0 + i as f32 * 1.9, 30.0]).collect();
        let t0 = std::time::Instant::now();
        for tick in 0..600 {
            let foe = [(tick as f32 * 0.02).sin() * 12.0, -8.0];
            for p in at.iter_mut() {
                w.sees(*p, foe);
                let q = w.next(*p, foe);
                let d = [q[0] - p[0], q[1] - p[1]];
                let l = d[0].hypot(d[1]).max(1e-6);
                *p = w.step(*p, [p[0] + d[0] / l * 0.23, p[1] + d[1] / l * 0.23]);
                assert!(!w.shut(*p));
            }
        }
        println!("24 raiders: {:?} a tick", t0.elapsed() / 600);
    }
}
