//! Fish: where a shoal stands in the rivers and lakes of a planet, and how its fish swim there. The places are made from the heights alone, so host and
//! guests have the same. How many fish are left in one is the host's to say, see scripts/sim/parts/fish.gd.
use crate::noise::smooth;
use crate::terrain::{level, NativeTerrain, HALF, N, STEP};
use godot::prelude::*;

const CELL: usize = 16; // points of the land to a side of the square that has one shoal at most
const EDGE: f32 = 960.0; // metres from the middle beyond which nobody goes
const APART: f32 = 18.0; // metres between two shoals
const SHALLOW: f32 = 0.9; // metres of water a fish needs
pub const MOST: i32 = 8; // fish one can see of a shoal
/// Shoals of the deep are told of by their square and so much more, which is above every square.
const DEEP: i32 = 4096;
/// And the great one is told of by its square and this. There is one in every garden with deep water, where it is deepest.
const GREAT: i32 = 8192;
const LOW: f32 = 4.0; // metres of water they need
const OUT: f32 = 18.0; // metres from any bank, further than a line goes
const WIDE: f32 = 40.0; // metres between two of them
const FLED: (f32, f32) = (6.0, 8.5); // seconds after which they come back, and are back

#[derive(Clone, Copy, Debug, PartialEq)]
struct Shoal {
    cell: i32,
    at: Vector2,
    depth: f32,
    shore: f32,
    own: f32,
    n: i32,
    fled: f32,
}

fn hash(k: u32) -> f32 {
    let mut h = k.wrapping_mul(0x9e37_79b9);
    h = (h ^ (h >> 15)).wrapping_mul(0x85eb_ca77);
    h ^= h >> 13;
    (h >> 8) as f32 / 16_777_216.0
}
/// Metres from every point of the land to the nearest dry one. Along the grid and across it, which is near enough.
fn shores(h: &[f32], sea: f32) -> Vec<f32> {
    let mut d: Vec<f32> = h[..N * N].iter().map(|&y| if y < sea - 0.05 { 1e6 } else { 0.0 }).collect();
    let far = STEP * std::f32::consts::SQRT_2;
    for j in 0..N {
        for i in 0..N {
            let k = j * N + i;
            if d[k] == 0.0 {
                continue;
            }
            let mut m = d[k];
            if i > 0 {
                m = m.min(d[k - 1] + STEP);
            }
            if j > 0 {
                m = m.min(d[k - N] + STEP);
                if i > 0 {
                    m = m.min(d[k - N - 1] + far);
                }
                if i + 1 < N {
                    m = m.min(d[k - N + 1] + far);
                }
            }
            d[k] = m;
        }
    }
    for j in (0..N).rev() {
        for i in (0..N).rev() {
            let k = j * N + i;
            if d[k] == 0.0 {
                continue;
            }
            let mut m = d[k];
            if i + 1 < N {
                m = m.min(d[k + 1] + STEP);
            }
            if j + 1 < N {
                m = m.min(d[k + N] + STEP);
                if i + 1 < N {
                    m = m.min(d[k + N + 1] + far);
                }
                if i > 0 {
                    m = m.min(d[k + N - 1] + far);
                }
            }
            d[k] = m;
        }
    }
    d
}
/// In every square with enough water one shoal: where it is about two metres deep, some of them close to the bank and some further out. After them those of the deep.
fn survey(h: &[f32], sea: f32) -> Vec<Shoal> {
    let d = shores(h, sea);
    let side = N / CELL;
    let mut r: Vec<Shoal> = vec![];
    for cj in 0..side {
        for ci in 0..side {
            let cell = (cj * side + ci) as i32;
            let own = hash(cell as u32 + 7);
            let like = 4.0 + 7.0 * own;
            let mut best: Option<(f32, Shoal)> = None;
            for j in cj * CELL..(cj + 1) * CELL {
                for i in ci * CELL..(ci + 1) * CELL {
                    let k = j * N + i;
                    let depth = sea - h[k];
                    if depth < SHALLOW || d[k] < 3.0 {
                        continue;
                    }
                    let at = Vector2::new(i as f32 * STEP - HALF, j as f32 * STEP - HALF);
                    if at.x.abs() > EDGE || at.y.abs() > EDGE {
                        continue;
                    }
                    let v = (depth - 2.0).abs() + (d[k] - like).abs() * 0.35;
                    if best.as_ref().is_some_and(|b| b.0 <= v)
                        || r.iter().any(|s| s.at.distance_squared_to(at) < APART * APART)
                    {
                        continue;
                    }
                    best = Some((v, Shoal { cell, at, depth, shore: d[k], own, n: 0, fled: 99.0 }));
                }
            }
            if let Some(b) = best {
                r.push(b.1);
            }
        }
    }
    let few = r.len();
    for cj in 0..side {
        for ci in 0..side {
            let mut best: Option<Shoal> = None;
            for j in cj * CELL..(cj + 1) * CELL {
                for i in ci * CELL..(ci + 1) * CELL {
                    let k = j * N + i;
                    let depth = sea - h[k];
                    if depth < LOW || d[k] < OUT || best.is_some_and(|b| b.depth >= depth) {
                        continue;
                    }
                    let at = Vector2::new(i as f32 * STEP - HALF, j as f32 * STEP - HALF);
                    if at.x.abs() > EDGE || at.y.abs() > EDGE {
                        continue;
                    }
                    if r[few..].iter().any(|s| s.at.distance_squared_to(at) < WIDE * WIDE) {
                        continue;
                    }
                    let cell = (cj * side + ci) as i32;
                    best = Some(Shoal {
                        cell: cell + DEEP,
                        at,
                        depth,
                        shore: d[k],
                        own: hash(cell as u32 + 99),
                        n: 0,
                        fled: 99.0,
                    });
                }
            }
            if let Some(b) = best {
                r.push(b);
            }
        }
    }
    // the first of the deepest, so that every machine finds the same one
    let mut top: Option<usize> = None;
    for i in few..r.len() {
        if top.is_none_or(|t| r[i].depth > r[t].depth) {
            top = Some(i);
        }
    }
    if let Some(i) = top {
        let mut g = r.remove(i);
        g.cell += GREAT - DEEP;
        r.push(g);
    }
    r
}
impl Shoal {
    /// Where fish `k` is after t seconds, from the middle of its shoal. All of them go round together, each a little by itself, and whoever was frightened is off to the side.
    fn swims(&self, k: i32, t: f32, fled: f32) -> Vector2 {
        let own = self.own * 40.0;
        let q = k as f32;
        let room = (self.shore - 1.6).clamp(0.6, if self.cell >= GREAT { 8.0 } else { 3.0 });
        let a = t * 0.16 + own;
        let off = smooth(0.0, 0.5, fled) * (1.0 - smooth(FLED.0, FLED.1, fled)) * room * 2.0;
        let b = q * 2.4 + own;
        Vector2::new(
            a.cos() * 0.5 + (t * 0.31 + q * 2.4 + own).sin() * 0.45,
            a.sin() * 0.5 + (t * 0.27 + q * 1.7).cos() * 0.45,
        ) * room
            + Vector2::new(b.cos(), b.sin()) * off
    }
    fn seen(&self) -> f32 {
        1.0 - smooth(0.05, 0.5, self.fled) * (1.0 - smooth(FLED.0, FLED.1, self.fled))
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeFish {
    v: Vec<Shoal>,
    sea: f32,
    t: f32,
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeFish {
    /// `sea`: how high the water stands. Its order is the same everywhere, but a shoal is told of by its square, see `cell`.
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>, sea: f32) {
        self.v = survey(&land.bind().h, sea);
        self.sea = sea;
    }
    #[func]
    fn len(&self) -> i64 {
        self.v.len() as i64
    }
    #[func]
    fn cell(&self, i: i64) -> i64 {
        self.v[i as usize].cell as i64
    }
    #[func]
    fn at(&self, i: i64) -> Vector2 {
        self.v[i as usize].at
    }
    /// Its place in the list, or -1.
    #[func]
    fn find(&self, cell: i64) -> i64 {
        self.v.binary_search_by_key(&(cell as i32), |s| s.cell).map_or(-1, |i| i as i64)
    }
    /// Is it one of the deep, that only a boat reaches?
    #[func]
    fn deep(cell: i64) -> bool {
        cell >= DEEP as i64
    }
    /// Is it the one great fish?
    #[func]
    fn great(cell: i64) -> bool {
        cell >= GREAT as i64
    }
    /// Metres of water, and to the bank.
    #[func]
    fn lies(&self, i: i64) -> Vector2 {
        let s = &self.v[i as usize];
        Vector2::new(s.depth, s.shore)
    }
    /// All within r metres, by their places in the list.
    #[func]
    fn near(&self, p: Vector2, r: f32) -> PackedInt32Array {
        self.v.iter().enumerate().filter(|(_, s)| s.at.distance_squared_to(p) < r * r).map(|(i, _)| i as i32).collect()
    }
    /// How many fish are left there to be seen.
    #[func]
    fn fill(&mut self, i: i64, n: i32) {
        self.v[i as usize].n = n.clamp(0, MOST);
    }
    #[func]
    fn count(&self, i: i64) -> i32 {
        self.v[i as usize].n
    }
    /// Off they go. Those who have fled already stay away the longer.
    #[func]
    fn scare(&mut self, i: i64) {
        let s = &mut self.v[i as usize];
        s.fled = if s.fled < FLED.0 { s.fled.min(0.5) } else { 0.0 };
    }
    #[func]
    fn away(&self, i: i64) -> bool {
        self.v[i as usize].fled < FLED.1 - 0.5
    }
    /// Where one of them is, just under the water.
    #[func]
    fn fish(&self, i: i64, k: i32) -> Vector2 {
        let s = &self.v[i as usize];
        s.at + s.swims(k, self.t, s.fled)
    }
    /// How many of that shoal are within r metres of p.
    #[func]
    fn under(&self, i: i64, p: Vector2, r: f32) -> i32 {
        let s = &self.v[i as usize];
        if self.away(i) {
            0
        } else {
            (0..s.n).filter(|&k| (s.at + s.swims(k, self.t, s.fled)).distance_to(p) < r).count() as i32
        }
    }
    /// Moves them on and writes those within `far` metres of the eye into a multimesh with a transform and four numbers each: its own, how fast it goes, 0..1 how much is
    /// seen of it, and how far down it is. Returns how many.
    #[func]
    fn swim(&mut self, dt: f32, eye: Vector3, far: f32, most: i64, land: Gd<NativeTerrain>, mesh: Rid) -> i64 {
        self.t += dt;
        let land = land.bind();
        let mut b: Vec<f32> = Vec::with_capacity(most as usize * 16);
        let e = Vector2::new(eye.x, eye.z);
        for s in &mut self.v {
            s.fled = (s.fled + dt).min(99.0);
            let d = s.at.distance_to(e);
            if d > far || s.n == 0 {
                continue;
            }
            let seen = s.seen() * (1.0 - smooth(far * 0.8, far, d));
            if seen <= 0.01 {
                continue;
            }
            for k in 0..s.n {
                if b.len() / 16 >= most as usize {
                    break;
                }
                let p = s.at + s.swims(k, self.t, s.fled);
                let v = (p - s.at - s.swims(k, self.t - 0.05, (s.fled - 0.05).max(0.0))) / 0.05;
                let q = v.length();
                let f = if q > 1e-3 { v / q } else { Vector2::RIGHT };
                let deep = self.sea - level(&land.h, p.x, p.y);
                if deep < 0.25 {
                    continue;
                }
                let own = hash(s.cell as u32 * 8 + k as u32);
                let big = s.cell >= DEEP;
                let z = (0.8 + 0.45 * own)
                    * if s.cell >= GREAT {
                        7.5
                    } else if big {
                        1.9
                    } else {
                        1.0
                    };
                let down = if s.cell >= GREAT {
                    1.1
                } else if big {
                    0.5 + own
                } else {
                    (deep * (0.25 + 0.45 * own)).min(deep - 0.15)
                };
                // the fish looks along x, its back is up
                b.extend_from_slice(&[
                    f.x * z,
                    0.0,
                    -f.y * z,
                    p.x,
                    0.0,
                    z,
                    0.0,
                    self.sea - down,
                    f.y * z,
                    0.0,
                    f.x * z,
                    p.y,
                    own,
                    q,
                    seen,
                    down,
                ]);
            }
        }
        let n = b.len() / 16;
        b.resize(most as usize * 16, 0.0);
        let mut rs = godot::classes::RenderingServer::singleton();
        if n > 0 {
            rs.multimesh_set_buffer(mesh, &PackedFloat32Array::from(b));
        }
        rs.multimesh_set_visible_instances(mesh, n as i32);
        n as i64
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// A lake of 60 m across in flat land, five metres deep in the middle.
    fn lake() -> Vec<f32> {
        (0..N * N)
            .map(|k| {
                let (x, z) = ((k % N) as f32 * STEP - HALF, (k / N) as f32 * STEP - HALF);
                let d = ((x - 100.0).powi(2) + (z - 40.0).powi(2)).sqrt();
                if d < 30.0 {
                    5.0 - (30.0 - d) / 6.0
                } else {
                    8.0
                }
            })
            .collect()
    }
    #[test]
    fn stand_in_water_and_apart() {
        let mut v = survey(&lake(), 5.0);
        assert!(v.len() >= 2, "{}", v.len());
        assert!(v.windows(2).all(|w| w[0].cell < w[1].cell));
        let deep: Vec<_> = v.iter().filter(|s| s.cell >= DEEP).copied().collect();
        assert!(
            deep.iter().filter(|s| s.cell >= GREAT).count() == 1
                && deep.iter().all(|s| s.depth <= deep.last().unwrap().depth)
                && deep.iter().all(|s| s.depth >= LOW && s.shore >= OUT),
            "{deep:?}"
        );
        v.retain(|s| s.cell < DEEP);
        for (i, s) in v.iter().enumerate() {
            assert!(
                s.depth >= SHALLOW && s.shore >= 3.0 && s.at.distance_to(Vector2::new(100.0, 40.0)) < 30.0,
                "{s:?}"
            );
            assert!(v[..i].iter().all(|o| o.cell < s.cell && o.at.distance_to(s.at) >= APART), "{s:?}");
        }
        assert!(survey(&vec![8.0; N * N], 5.0).is_empty() && survey(&lake(), -999.0).is_empty());
    }
    #[test]
    fn shore_is_as_far_as_it_is() {
        let d = shores(&lake(), 5.0);
        let k = ((40.0 + HALF) / STEP) as usize * N + ((100.0 + HALF) / STEP) as usize;
        assert!((d[k] - 30.0).abs() < 3.5, "{}", d[k]);
        assert_eq!(d[0], 0.0);
    }
    #[test]
    fn swim_near_and_flee() {
        let s = Shoal { cell: 9, at: Vector2::ZERO, depth: 2.0, shore: 6.0, own: 0.3, n: 8, fled: 99.0 };
        let room = 3.0;
        for i in 0..400 {
            let t = i as f32 * 0.37;
            for k in 0..MOST {
                assert!(s.swims(k, t, 99.0).length() < room * 1.2);
                assert!(s.swims(k, t + 0.05, 99.0).distance_to(s.swims(k, t, 99.0)) < 0.1);
            }
        }
        assert!((0..MOST).all(|k| s.swims(k, 3.0, 2.0).length() > room * 0.8));
        assert_eq!(s.seen(), 1.0);
        assert_eq!(Shoal { fled: 2.0, ..s }.seen(), 0.0);
    }
}
