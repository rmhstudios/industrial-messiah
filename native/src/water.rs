//! Living water round the viewer: shallow water on a grid. The streams of the factory and the rivers bring the current, the grid carries what disturbs
//! it. Legs, hands, blades, vehicles and goods stand in the way or push: water heaps up before them, waves run out, bounce off the banks and are swept
//! downstream, eddies turn behind. What the shaders need of it goes out as one texture, see shaders/pool.gdshaderinc.
//! The grid is worked on beside the game: `step` takes in what the last one began and begins the next. So the water is one picture late, which nobody
//! sees, and costs the main thread next to nothing.
use crate::{
    belts::{NativeBeltView, V},
    garden::NativeGarden,
    terrain::NativeTerrain,
};
use godot::prelude::*;
use rayon::prelude::*;
use rustc_hash::FxHashMap;
use std::sync::{mpsc::Receiver, Arc};

pub const N: usize = 320;
const D: f32 = 0.125; // cells along a side, metres each
const HOP: i32 = 16; // cells the window moves at a time, and the side of a block that is worked on or left alone
const M: usize = N / HOP as usize;
const H: f32 = 1.0 / 60.0;
const G: f32 = 9.81;
/// So much of the river's current is left where the water stands that deep, as in shaders/river.gdshader. A flood stands still.
fn still(deep: f32) -> f32 {
    1.0 - crate::noise::smooth(3.0, 5.0, deep)
}
const ROWS: i32 = 32; // of cells gone over again in one picture while the water rises
const WADE: f32 = 0.8; // metres of depth that count: deeper water would need finer steps

/// What the land and the factory say about a cell. deep: metres of water, 0 on land.
#[derive(Clone, Copy, Default)]
struct Bed {
    deep: f32,
    level: f32,
    flow: [f32; 2],
    stream: bool,
}
/// What disturbs it: height, speed across the two near faces of the cell, foam, and how far the surface has been carried from where the current alone would have it.
type Cell = [f32; 6];
#[derive(Clone, Copy)]
struct Body {
    at: Vector3,
    under: f32,
    wet: f32,
    seen: bool,
}
/// A body for one picture: where, how thick, how fast, how far under, how suddenly, where from.
type Act = (Vector3, f32, [f32; 2], f32, f32, Vector3);

/// Everything one picture of water needs, so that it can go to another core.
struct Grid {
    bed: Arc<Vec<Bed>>,
    q: Vec<Cell>,
    next: Vec<Cell>,
    live: Vec<bool>,
    ox: i32,
    oz: i32,
    any: bool,
    tex: Vec<u8>,
    drawn: bool,
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeWater {
    /// The water as it is shown, in a window that starts at ox, oz. Nobody changes it while the next one is made from it.
    q: Arc<Vec<Cell>>,
    bed: Arc<Vec<Bed>>,
    ox: i32,
    oz: i32,
    set: bool,
    any: bool,
    live: Vec<bool>,
    lines: FxHashMap<(i32, i32), V>,
    /// How high the water stood when the cells were last worked out, and the row up to which they are being gone over again because it has risen.
    tide: f32,
    froze: u32,
    row: i32,
    road: Option<(Vector2, Vector2, f32)>,
    /// The next one, on its way, and what it is made in, handed back and forth.
    way: Option<Receiver<Grid>>,
    spare: [Vec<Cell>; 2],
    /// The picture of it: when it was made the window may have been elsewhere.
    tex: Vec<u8>,
    frame: [f32; 3],
    fresh: bool,
    drawn: bool,
    rest: f32,
    bodies: FxHashMap<i64, Body>,
    stand: Vec<[f32; 3]>,
    out: Vec<f32>,
    dice: u32,
    base: Base<RefCounted>,
}
fn half(v: f32) -> u16 {
    let b = v.to_bits();
    let s = ((b >> 16) & 0x8000) as u16;
    let e = ((b >> 23) & 0xff) as i32 - 112;
    if e <= 0 {
        s
    } else if e > 30 {
        s | 0x7bff
    } else {
        s | ((e as u16) << 10) | ((b >> 13) & 0x3ff) as u16
    }
}
fn cubic(t: f32) -> [f32; 4] {
    let (a, b) = (t * t, t * t * t);
    [0.5 * (-b + 2.0 * a - t), 0.5 * (3.0 * b - 5.0 * a + 2.0), 0.5 * (-3.0 * b + 4.0 * a + t), 0.5 * (b - a)]
}

impl NativeWater {
    fn k(i: i32, j: i32) -> usize {
        j as usize * N + i as usize
    }
    fn cell(&self, x: f32, z: f32) -> Option<usize> {
        let (i, j) = ((x / D).floor() as i32 - self.ox, (z / D).floor() as i32 - self.oz);
        if self.set && i >= 0 && j >= 0 && i < N as i32 && j < N as i32 {
            Some(Self::k(i, j))
        } else {
            None
        }
    }
    /// Height over the calm surface and its slope, for what floats there.
    pub fn lift(&self, x: f32, z: f32) -> (f32, f32, f32) {
        let (fx, fz) = (x / D - 0.5 - self.ox as f32, z / D - 0.5 - self.oz as f32);
        if !self.any || fx < 1.0 || fz < 1.0 || fx > N as f32 - 3.0 || fz > N as f32 - 3.0 {
            return (0.0, 0.0, 0.0);
        }
        let (i, j) = (fx as i32, fz as i32);
        let (a, b) = (fx.fract(), fz.fract());
        let q = |i, j| self.q[Self::k(i, j)][0];
        let (p, r, s, t) = (q(i, j), q(i + 1, j), q(i, j + 1), q(i + 1, j + 1));
        (
            (p * (1.0 - a) + r * a) * (1.0 - b) + (s * (1.0 - a) + t * a) * b,
            ((r - p) * (1.0 - b) + (t - s) * b) / D,
            ((s - p) * (1.0 - a) + (t - r) * a) / D,
        )
    }
    /// How far to the side, along `right`, a leaf must float to get past whoever stands in its way. `now` is how far it already is, `ahead` how many metres it sees.
    pub fn around(&self, x: f32, z: f32, right: [f32; 2], now: f32, ahead: f32) -> f32 {
        let (mut a, mut b, mut near) = (f32::MAX, f32::MIN, 0f32);
        for s in &self.stand {
            let (dx, dz) = (s[0] - x, s[1] - z);
            let along = (dx * right[1] - dz * right[0]).abs();
            let side = dx * right[0] + dz * right[1];
            let r = s[2] + 0.34;
            if along < ahead && side.abs() < 0.9 {
                a = a.min(side - r);
                b = b.max(side + r);
                near = near.max(((ahead - along) / 0.4).min(1.0));
            }
        }
        if near == 0.0 {
            return 0.0;
        }
        let to = if (a + b) * 0.5 - now * 0.5 >= 0.0 { a } else { b };
        (if to < 0.0 && a >= 0.0 || to > 0.0 && b <= 0.0 { 0.0 } else { to }).clamp(-0.42, 0.42) * near
    }
    /// Works out the cells from i0, j0 to before i1, j1.
    fn fill(&mut self, land: &NativeTerrain, garden: &NativeGarden, i0: i32, i1: i32, j0: i32, j1: i32) {
        let (ox, oz, level, lines) = (self.ox, self.oz, garden.level, &self.lines);
        let risen = level > garden.shore + 0.01;
        let (i0, i1, j0, j1) = (i0.max(0), i1.min(N as i32), j0.max(0), j1.min(N as i32));
        if i0 >= i1 || j0 >= j1 {
            return;
        }
        Arc::make_mut(&mut self.bed).chunks_mut(N).enumerate().skip(j0 as usize).take((j1 - j0) as usize).for_each(
            |(j, row)| {
                for i in i0..i1 {
                    let (x, z) = ((ox + i) as f32 * D + D * 0.5, (oz + j as i32) as f32 * D + D * 0.5);
                    row[i as usize] = if let Some(c) =
                        lines.get(&((x * 0.5).floor() as i32, (z * 0.5).floor() as i32)).filter(|c| c.c[1] > level)
                    {
                        let (dx, dz) = (x - c.c[0], z - c.c[2]);
                        let turn = (c.a[0] * c.b[0] + c.a[2] * c.b[2]).abs() < 0.3;
                        let (side, d) = if turn {
                            let (qx, qz) = (dx - c.a[0] - c.b[0], dz - c.a[2] - c.b[2]);
                            let r = qx.hypot(qz).max(0.05);
                            let (tx, tz) = (-qz / r, qx / r);
                            let s = if tx * (c.b[0] - c.a[0]) + tz * (c.b[2] - c.a[2]) < 0.0 { -1.0 } else { 1.0 };
                            (r - 1.0, [tx * s, tz * s])
                        } else {
                            (dx * -c.b[2] + dz * c.b[0], [c.b[0], c.b[2]])
                        };
                        if side.abs() < 0.73 {
                            let s = dx * d[0] + dz * d[1];
                            let v = c.speed * 2.0;
                            Bed {
                                deep: 0.18,
                                level: c.c[1] - 0.0575 + if s < 0.0 { -s * c.a[1] } else { s * c.b[1] },
                                flow: [d[0] * v, d[1] * v],
                                stream: true,
                            }
                        } else {
                            Bed::default()
                        }
                    } else {
                        let deep = level - land.height(x, z);
                        if deep > 0.02 && level > -90.0 && !garden.dry(x, z) {
                            let f = garden.current(x, z) * if risen { still(deep) } else { 1.0 };
                            Bed { deep, level, flow: [f.x, f.y], stream: false }
                        } else {
                            Bed::default()
                        }
                    };
                }
            },
        );
    }
    /// Something was built or taken away: only its tiles are worked out again.
    fn rebuilt(&mut self, land: &NativeTerrain, garden: &NativeGarden, belts: &NativeBeltView) {
        let was = std::mem::replace(
            &mut self.lines,
            belts.channels(self.ox as f32 * D - 2.0, self.oz as f32 * D - 2.0, (N as f32) * D + 4.0),
        );
        let same = |a: &V, b: &V| a.c == b.c && a.a == b.a && a.b == b.b && a.speed == b.speed;
        let mut to: Vec<(i32, i32)> = was.keys().filter(|k| !self.lines.contains_key(k)).copied().collect();
        to.extend(self.lines.iter().filter(|(k, v)| was.get(k).is_none_or(|o| !same(o, v))).map(|(k, _)| *k));
        let side = (2.0 / D) as i32;
        for (x, z) in to {
            let (i, j) = (x * side - self.ox, z * side - self.oz);
            self.fill(land, garden, i, i + side, j, j + side);
        }
    }
    fn shift(&mut self, dx: i32, dz: i32) {
        let n = N as i32;
        let (from, to, wide) = (dx.max(0) as usize, (-dx).max(0) as usize, (n - dx.abs()) as usize);
        let [a, _] = &mut self.spare;
        let mut q = std::mem::take(a);
        q.clear();
        q.resize(N * N, [0.0; 6]);
        let mut bed = vec![Bed::default(); N * N];
        for j in 0..n {
            let o = j + dz;
            if o < 0 || o >= n {
                continue;
            }
            let (o, j) = (o as usize * N + from, j as usize * N + to);
            q[j..j + wide].copy_from_slice(&self.q[o..o + wide]);
            bed[j..j + wide].copy_from_slice(&self.bed[o..o + wide]);
        }
        if let Ok(old) = Arc::try_unwrap(std::mem::replace(&mut self.q, Arc::new(q))) {
            self.spare[0] = old;
        }
        self.bed = Arc::new(bed);
        let (m, a, b) = (M as i32, dx / HOP, dz / HOP);
        self.live = (0..m * m)
            .map(|k| {
                let (i, j) = (k % m + a, k / m + b);
                i >= 0 && j >= 0 && i < m && j < m && self.live[(j * m + i) as usize]
            })
            .collect();
    }
    /// Takes in what is on its way, and waits for it if need be.
    fn join(&mut self) {
        let Some(g) = self.way.take().and_then(|w| w.recv().ok()) else { return };
        let old = std::mem::replace(&mut self.q, Arc::new(g.q));
        self.spare = [Arc::try_unwrap(old).unwrap_or_default(), g.next];
        self.live = g.live;
        self.any = g.any;
        self.fresh = g.drawn || self.drawn;
        self.drawn = g.drawn;
        self.tex = g.tex;
        self.frame = [g.ox as f32 * D, g.oz as f32 * D, if g.any { 1.0 } else { 0.0 }];
    }
    fn roll(&mut self) -> f32 {
        self.dice = self.dice.wrapping_mul(1664525).wrapping_add(1013904223);
        (self.dice >> 8) as f32 / 16_777_216.0
    }
}

impl Grid {
    /// One body for one step. p: where, r: how thick, v: how fast, firm: how much of the water in it goes its way.
    fn push(&mut self, x: f32, z: f32, r: f32, v: [f32; 2], firm: f32, heave: f32, froth: f32) {
        let reach = r + D * 1.5;
        let (a, b) = (((x - reach) / D).floor() as i32 - self.ox, ((x + reach) / D).ceil() as i32 - self.ox);
        let (c, d) = (((z - reach) / D).floor() as i32 - self.oz, ((z + reach) / D).ceil() as i32 - self.oz);
        for j in c.max(1)..d.min(N as i32 - 1) {
            for i in a.max(1)..b.min(N as i32 - 1) {
                let k = NativeWater::k(i, j);
                let bed = self.bed[k];
                if bed.deep <= 0.0 {
                    continue;
                }
                let (cx, cz) = ((self.ox + i) as f32 * D, (self.oz + j) as f32 * D);
                let within = |x_: f32, z_: f32| ((r + D * 0.5 - (x_ - x).hypot(z_ - z)) / D).clamp(0.0, 1.0) * firm;
                let mut t = [v[0] - bed.flow[0], v[1] - bed.flow[1]];
                let l = t[0].hypot(t[1]);
                if l > 2.6 {
                    t = [t[0] / l * 2.6, t[1] / l * 2.6];
                }
                let (wu, wv, wh) =
                    (within(cx, cz + D * 0.5), within(cx + D * 0.5, cz), within(cx + D * 0.5, cz + D * 0.5));
                let ring = ((r + D * 1.5 - (cx + D * 0.5 - x).hypot(cz + D * 0.5 - z)) / D).clamp(0.0, 1.0);
                let q = &mut self.q[k];
                q[1] += (t[0] - q[1]) * wu;
                q[2] += (t[1] - q[2]) * wv;
                q[0] += heave * ring;
                q[3] = (q[3] + ring * (froth + wh * l.min(3.0) * 0.95 * H)).min(1.3);
                self.live[j as usize / HOP as usize * M + i as usize / HOP as usize] = true;
            }
        }
    }
    /// One step of the water itself.
    fn go(&mut self) {
        // awake: every block with something going on, and those round it
        let m = M as i32;
        let awake: Vec<bool> = (0..m * m)
            .map(|k| {
                (-1..=1).any(|b| {
                    (-1..=1).any(|a| {
                        let (i, j) = (k % m + a, k / m + b);
                        i >= 0 && j >= 0 && i < m && j < m && self.live[(j * m + i) as usize]
                    })
                })
            })
            .collect();
        let hop = HOP as usize;
        let bed = &self.bed;
        let q = &self.q;
        let n = N as i32;
        let on = |i: usize, j: usize| awake[j / hop * M + i / hop];
        // carried along by all the water that moves, sampled with a curve so that small waves live on
        self.next.par_chunks_mut(N).enumerate().for_each(|(j, row)| {
            for i in 0..N {
                let k = j * N + i;
                if !on(i, j) || bed[k].deep <= 0.0 {
                    row[i] = [0.0; 6];
                    continue;
                }
                let c = q[k];
                let (u, v) = (bed[k].flow[0] + c[1], bed[k].flow[1] + c[2]);
                let (x, z) = (
                    (i as f32 - u * H / D).clamp(1.0, N as f32 - 2.01),
                    (j as f32 - v * H / D).clamp(1.0, N as f32 - 2.01),
                );
                let (a, b) = (x as i32, z as i32);
                let (cx, cz) = (cubic(x - a as f32), cubic(z - b as f32));
                let (mut s, mut lo, mut hi) = ([0.0f32; 6], [f32::MAX; 6], [f32::MIN; 6]);
                for y in 0..4 {
                    let z_ = (b + y as i32 - 1).clamp(0, n - 1);
                    for w in 0..4 {
                        let e = &q[NativeWater::k((a + w as i32 - 1).clamp(0, n - 1), z_)];
                        let f = cx[w] * cz[y];
                        for g in 0..6 {
                            s[g] += e[g] * f;
                        }
                        if (w == 1 || w == 2) && (y == 1 || y == 2) {
                            for g in 0..6 {
                                lo[g] = lo[g].min(e[g]);
                                hi[g] = hi[g].max(e[g]);
                            }
                        }
                    }
                }
                for g in 0..6 {
                    s[g] = s[g].clamp(lo[g], hi[g]);
                }
                row[i] = s;
            }
        });
        // it falls from high to low
        let old = &self.next;
        let q = &mut self.q;
        q.par_chunks_mut(N).enumerate().for_each(|(j, row)| {
            for i in 0..N {
                let k = j * N + i;
                let mut c = old[k];
                if !on(i, j) || bed[k].deep <= 0.0 || i == 0 || j == 0 {
                    row[i] = [0.0; 6];
                    continue;
                }
                let drag = 1.0 - H * (0.35 + 0.12 / bed[k].deep.min(WADE));
                c[1] = if bed[k - 1].deep > 0.0 { (c[1] - G * H / D * (c[0] - old[k - 1][0])) * drag } else { 0.0 };
                c[2] = if bed[k - N].deep > 0.0 { (c[2] - G * H / D * (c[0] - old[k - N][0])) * drag } else { 0.0 };
                row[i] = c;
            }
        });
        let old = &self.q;
        let next = &mut self.next;
        next.par_chunks_mut(N).enumerate().for_each(|(j, row)| {
            for i in 0..N {
                let k = j * N + i;
                let mut c = old[k];
                if !on(i, j) || bed[k].deep <= 0.0 || i + 1 >= N || j + 1 >= N {
                    row[i] = [0.0; 6];
                    continue;
                }
                let (r, d) = (
                    if bed[k + 1].deep > 0.0 { old[k + 1][1] } else { 0.0 },
                    if bed[k + N].deep > 0.0 { old[k + N][2] } else { 0.0 },
                );
                let div = (r - c[1] + d - c[2]) / D;
                let top = if bed[k].stream { 0.13 } else { 0.32 };
                c[0] = ((c[0] - H * div * bed[k].deep.min(WADE)) * (1.0 - 0.5 * H)).clamp(-top, top);
                let edge = (i.min(j).min(N - 1 - i).min(N - 1 - j) as f32 / 12.0).min(1.0);
                let calm = 0.90 + 0.10 * edge;
                c[0] *= calm;
                c[1] *= calm;
                c[2] *= calm;
                c[3] = ((c[3] + H * ((-div - 1.2).max(0.0) * 0.35)) * (1.0 - H * 1.1)).min(1.3);
                let l = (c[4] * c[4] + c[5] * c[5]).sqrt();
                let hold = (1.0 - H * (0.8 + l * 1.2)).max(0.0);
                c[4] = (c[4] + 0.5 * (c[1] + r) * H) * hold;
                c[5] = (c[5] + 0.5 * (c[2] + d) * H) * hold;
                row[i] = c;
            }
        });
        std::mem::swap(&mut self.q, &mut self.next);
        let q = &self.q;
        self.live = (0..M * M)
            .into_par_iter()
            .map(|b| {
                let (bi, bj) = (b % M * hop, b / M * hop);
                awake[b]
                    && (0..hop).any(|j| {
                        q[(bj + j) * N + bi..(bj + j) * N + bi + hop].iter().any(|c| {
                            c[0].abs() > 0.0012
                                || c[1].abs() + c[2].abs() > 0.02
                                || c[3] > 0.03
                                || c[4].abs() + c[5].abs() > 0.02
                        })
                    })
            })
            .collect();
        self.any = self.live.iter().any(|l| *l);
    }
    fn run(mut self, shown: Arc<Vec<Cell>>, steps: i32, act: &[Act], boats: &[[f32; 4]]) -> Self {
        self.q.resize(N * N, [0.0; 6]);
        self.next.resize(N * N, [0.0; 6]);
        self.q.copy_from_slice(&shown);
        drop(shown);
        for s in 0..steps {
            let t = (s + 1) as f32 / steps as f32;
            for (p, r, v, under, rush, from) in act {
                let q = *from + (*p - *from) * t;
                self.push(
                    q.x,
                    q.z,
                    r.max(D * 0.9),
                    *v,
                    0.85 * under.min(0.7) / 0.7,
                    rush / steps as f32 * r.min(0.5) * 1.1,
                    rush.abs() * 0.35 / steps as f32,
                );
            }
            for b in boats {
                let (i, j) = ((b[0] / D).floor() as i32 - self.ox, (b[1] / D).floor() as i32 - self.oz);
                if i >= 0 && j >= 0 && i < N as i32 && j < N as i32 {
                    let f = self.bed[NativeWater::k(i, j)].flow;
                    if (f[0] - b[2]).hypot(f[1] - b[3]) > 0.8 {
                        self.push(b[0], b[1], 0.42, [b[2], b[3]], 0.30, 0.0, 0.0);
                    }
                }
            }
            if self.any || !act.is_empty() || self.live.iter().any(|l| *l) {
                self.go();
            }
        }
        self.drawn = self.any;
        if self.any {
            self.paint();
        }
        self
    }
    /// For the shaders, half floats: height, foam, carried along x and z.
    fn paint(&mut self) {
        self.tex.resize(N * N * 8, 0);
        let (q, live, bed) = (&self.q, &self.live, &self.bed);
        let hop = HOP as usize;
        self.tex.par_chunks_mut(N * 8).enumerate().for_each(|(j, row)| {
            for b in 0..M {
                let near = (-1..=1i32).any(|y| {
                    (-1..=1i32).any(|x| {
                        let (i, j) = (b as i32 + x, (j / hop) as i32 + y);
                        i >= 0 && j >= 0 && i < M as i32 && j < M as i32 && live[j as usize * M + i as usize]
                    })
                });
                let part = &mut row[b * hop * 8..(b + 1) * hop * 8];
                if !near {
                    part.fill(0);
                    continue;
                }
                for (w, o) in part.as_chunks_mut::<8>().0.iter_mut().enumerate() {
                    let k = j * N + b * hop + w;
                    let mut c = q[k];
                    if bed[k].deep <= 0.0 {
                        let (mut s, mut n) = ([0.0f32; 6], 0.0f32);
                        for e in [k.wrapping_sub(1), k + 1, k.wrapping_sub(N), k + N] {
                            if e < N * N && bed[e].deep > 0.0 {
                                for g in 0..6 {
                                    s[g] += q[e][g];
                                }
                                n += 1.0;
                            }
                        }
                        if n > 0.0 {
                            for g in 0..6 {
                                c[g] = s[g] / n;
                            }
                        }
                    } // the bank keeps what stands beside it, or every edge would look like a slope
                    for (g, v) in [c[0], c[3], c[4], c[5]].iter().enumerate() {
                        o[g * 2..g * 2 + 2].copy_from_slice(&half(*v).to_le_bytes());
                    }
                }
            }
        });
    }
}

/// Nothing of it may still run when the library is unloaded.
impl Drop for NativeWater {
    fn drop(&mut self) {
        self.join();
    }
}

#[godot_api]
impl NativeWater {
    /// One picture further. mid: the middle of the window. bodies: [key, x, y, z, radius] each, whatever may be in the water; what drips has a key with 4096 set.
    /// fresh: something was built. -> what to show and to hear: [x, y, z, how hard] each, below zero for a drip.
    #[func]
    fn step(
        &mut self,
        dt: f32,
        mid: Vector3,
        bodies: PackedFloat32Array,
        land: Gd<NativeTerrain>,
        garden: Gd<NativeGarden>,
        belts: Gd<NativeBeltView>,
        fresh: bool,
    ) -> PackedFloat32Array {
        let (land, garden, belts) = (land.bind(), garden.bind(), belts.bind());
        let n = N as i32;
        self.out.clear();
        self.join();
        let want = |v: f32| ((v / D / HOP as f32).round() as i32) * HOP - n / 2;
        let (wx, wz) = (want(mid.x), want(mid.z));
        let (dx, dz) = (wx - self.ox, wz - self.oz);
        let whole = !self.set || dx.abs() >= n || dz.abs() >= n;
        if whole {
            self.q = Arc::new(vec![[0.0; 6]; N * N]);
            self.live = vec![false; M * M];
            self.bed = Arc::new(vec![Bed::default(); N * N]);
            self.any = false;
            self.ox = wx;
            self.oz = wz;
            self.set = true;
            self.tide = garden.level;
            self.froze = land.froze;
            self.road = garden.road;
            self.row = n;
            self.lines = belts.channels(wx as f32 * D - 2.0, wz as f32 * D - 2.0, (N as f32) * D + 4.0);
            self.fill(&land, &garden, 0, n, 0, n);
        } else if (dx != 0 || dz != 0)
            && (fresh
                || (mid.x / D - (self.ox + n / 2) as f32).abs().max((mid.z / D - (self.oz + n / 2) as f32).abs())
                    > HOP as f32 * 0.7)
        {
            self.shift(dx, dz);
            if self.row < n {
                self.row = 0;
            }
            self.ox = wx;
            self.oz = wz;
            self.rebuilt(&land, &garden, &belts);
            let (i0, i1) = if dx > 0 { (n - dx, n) } else { (0, -dx) };
            let (j0, j1) = if dz > 0 { (n - dz, n) } else { (0, -dz) };
            if dx != 0 {
                self.fill(&land, &garden, i0, i1, 0, n);
            }
            if dz != 0 {
                self.fill(&land, &garden, 0, n, j0, j1);
            }
        } else if fresh {
            self.rebuilt(&land, &garden, &belts);
        }
        if !whole
            && self.row >= n
            && ((garden.level - self.tide).abs() > 0.015 || garden.road != self.road || land.froze != self.froze)
        {
            self.froze = land.froze;
            self.tide = garden.level;
            self.road = garden.road;
            self.row = 0;
        }
        if self.row < n {
            let j = self.row;
            self.row += ROWS;
            self.fill(&land, &garden, 0, n, j, j + ROWS);
        }
        if dt <= 0.0 {
            return PackedFloat32Array::new();
        }
        self.rest = (self.rest + dt).min(H * 6.0);
        let steps = (self.rest / H) as i32;
        self.rest -= steps as f32 * H;
        let mut act: Vec<Act> = vec![];
        for b in self.bodies.values_mut() {
            b.seen = false;
        }
        self.stand.clear();
        for c in bodies.as_slice().as_chunks::<5>().0 {
            let (key, p, r) = (c[0] as i64, Vector3::new(c[1], c[2], c[3]), c[4]);
            let bed = self.cell(p.x, p.z).map(|k| self.bed[k]).unwrap_or_default();
            let under = if bed.deep > 0.0 {
                ((bed.level + self.lift(p.x, p.z).0 - p.y + r) / (2.0 * r)).clamp(0.0, 1.0)
            } else {
                0.0
            };
            let was = self.bodies.get(&key).copied().unwrap_or(Body { at: p, under, wet: 0.0, seen: true });
            let v = (p - was.at) / dt;
            let far = v.length() > 45.0;
            let v = if far { Vector3::ZERO } else { v };
            let rush = if far { 0.0 } else { under - was.under };
            let wet = if under > 0.05 { 1.0 } else { (was.wet - dt * 0.45).max(0.0) };
            self.bodies.insert(key, Body { at: p, under, wet, seen: true });
            if under > 0.3 && r >= 0.1 && bed.stream {
                self.stand.push([p.x, p.z, r]);
            }
            if under > 0.0 && steps > 0 {
                let d = [v.x - bed.flow[0], v.z - bed.flow[1]];
                let speed = d[0].hypot(d[1]);
                act.push((p, r, [v.x, v.z], under, rush, was.at));
                if self.roll() < dt * (speed.min(6.0) - 1.2).max(0.0) * 1.6 {
                    self.out.extend_from_slice(&[p.x, bed.level + 0.02, p.z, (speed * 0.05).min(0.35)]);
                }
            }
            if rush > 0.0 && was.under < 0.25 && under >= 0.25 && -v.y + v.x.hypot(v.z) * 0.3 > 0.5 {
                self.out.extend_from_slice(&[
                    p.x,
                    bed.level + 0.03,
                    p.z,
                    ((-v.y).max(0.0) * 0.25 + v.x.hypot(v.z) * 0.08 + r).clamp(0.3, 1.0),
                ]);
            }
            if key & 4096 != 0 && under == 0.0 && wet > 0.0 && self.roll() < dt * 16.0 * wet {
                self.out.extend_from_slice(&[p.x, p.y - r * 0.5, p.z, -wet]);
            }
        }
        self.bodies.retain(|_, b| b.seen);
        let boats = belts.afloat(mid, 18.0);
        if steps > 0 && (self.any || !act.is_empty() || !boats.is_empty() || self.live.iter().any(|l| *l)) {
            let [q, next] = std::mem::take(&mut self.spare);
            let grid = Grid {
                bed: self.bed.clone(),
                q,
                next,
                live: self.live.clone(),
                ox: self.ox,
                oz: self.oz,
                any: self.any,
                tex: std::mem::take(&mut self.tex),
                drawn: false,
            };
            let shown = self.q.clone();
            let (to, way) = std::sync::mpsc::channel();
            self.way = Some(way);
            rayon::spawn(move || {
                let _ = to.send(grid.run(shown, steps, &act, &boats));
            });
        }
        PackedFloat32Array::from(self.out.as_slice())
    }
    /// The picture for the shaders, see Grid::paint. Empty while nothing has changed.
    #[func]
    fn picture(&mut self) -> PackedByteArray {
        if !std::mem::take(&mut self.fresh) {
            return PackedByteArray::new();
        }
        if !self.drawn || self.tex.is_empty() {
            let mut b = PackedByteArray::new();
            b.resize(N * N * 8);
            b.fill(0);
            return b;
        }
        PackedByteArray::from(self.tex.as_slice())
    }
    #[func]
    fn size() -> i64 {
        N as i64
    }
    /// Where the window starts, and one over how many metres it covers.
    #[func]
    fn window(&self) -> Vector4 {
        Vector4::new(self.frame[0], self.frame[1], 1.0 / (N as f32 * D), self.frame[2])
    }
    /// How deep it is there and how high it stands: 0 on land and beyond the window.
    #[func]
    fn deep(&self, p: Vector3) -> Vector2 {
        self.cell(p.x, p.z).map_or(Vector2::ZERO, |k| {
            let b = self.bed[k];
            Vector2::new(b.deep, b.level)
        })
    }
    /// [height, along x, along z, foam] there, for tests.
    #[func]
    fn look(&mut self, p: Vector3) -> Vector4 {
        self.join();
        self.cell(p.x, p.z).map_or(Vector4::ZERO, |k| {
            let q = self.q[k];
            Vector4::new(q[0], q[1], q[2], q[3])
        })
    }
    #[func]
    fn busy(&mut self) -> i64 {
        self.join();
        self.live.iter().filter(|l| **l).count() as i64
    }
}
