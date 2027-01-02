//! The deep places: halls below the rock of home, and what the crew digs between them. They lie beside the planet and not under it: the same tile
//! `ASIDE` further along x. So one place still has one height, and feet, buildings, streams and messages need to know nothing of it.
//! Rock is two heights, a floor that rises and a ceiling that comes down: where they meet there is no room.
use crate::noise::{lerp, smooth, Noise};
use godot::prelude::*;

pub const ASIDE: i32 = 1536; // tiles, Data.DEEP.aside
const TILES: i32 = 128;
pub const SIDE: usize = TILES as usize * 2 + 1; // the square of tiles that has any, and points to a side, one metre apart
pub const X0: f32 = (ASIDE - TILES / 2) as f32 * 2.0;
const Z0: f32 = -(TILES as f32);
const RIM: i32 = 3; // tiles at the edge that nobody digs
const FLOOR: f32 = 120.0; // so high that no water of the planet, nor the flood, counts for who is there
const HALL: f32 = 6.5;
const DUG: f32 = 3.4; // metres to the ceiling
const STEEP: f32 = 5.5; // metres a wall rises within one, gently at its foot
const ROOM: f32 = 0.3; // metres a body keeps from the rock: that of a dug tile begins so far behind its edge
const FIRM: f32 = 3.5; // metres beside a hall in which dug rock needs no pillar
const PART: usize = 32; // metres to a side of a piece of the mesh

/// Is that a place in the caverns?
pub fn below(x: f32) -> bool {
    x > 2048.0
}
/// Where a place lies in a square of SIDE points that begins at x0: the clouds have one too, see clouds.rs.
fn cell(x0: f32, x: f32, z: f32, lo: f32, hi: f32) -> (f32, f32) {
    ((x - x0).clamp(lo, SIDE as f32 - hi), (z - Z0).clamp(lo, SIDE as f32 - hi))
}
pub fn level(h: &[f32], x0: f32, x: f32, z: f32) -> f32 {
    let (fx, fz) = cell(x0, x, z, 0.0, 1.001);
    let (i, j) = (fx as usize, fz as usize);
    let (a, b) = (fx - i as f32, fz - j as f32);
    let k = j * SIDE + i;
    lerp(lerp(h[k], h[k + 1], a), lerp(h[k + SIDE], h[k + SIDE + 1], a), b)
}
/// As `terrain::round`, for points one metre apart.
pub fn round(h: &[f32], x0: f32, x: f32, z: f32) -> (f32, f32, f32) {
    let (fx, fz) = cell(x0, x, z, 1.0, 2.0);
    let part = |f: f32| {
        let i = ((f + 0.5) as usize).min(SIDE - 2);
        let t = f - i as f32;
        (i, [0.5 * (0.5 - t).powi(2), 0.75 - t * t, 0.5 * (0.5 + t).powi(2)], [t - 0.5, -2.0 * t, t + 0.5])
    };
    let ((i, a, da), (j, b, db)) = (part(fx), part(fz));
    let mut r = (0.0, 0.0, 0.0);
    for v in 0..3 {
        for u in 0..3 {
            let y = h[(j + v - 1) * SIDE + i + u - 1];
            r.0 += y * a[u] * b[v];
            r.1 += y * da[u] * b[v];
            r.2 += y * a[u] * db[v];
        }
    }
    r
}

pub struct Roll(pub u32);
impl Roll {
    pub fn next(&mut self) -> f32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 17;
        self.0 ^= self.0 << 5;
        (self.0 >> 8) as f32 / 16_777_216.0
    }
    pub fn to(&mut self, a: f32, b: f32) -> f32 {
        a + (b - a) * self.next()
    }
}

pub type Part = (Vec<Vector3>, Vec<Vector3>, Vec<Color>, Vec<i32>);
#[derive(Default)]
pub struct Caverns {
    pub floor: Vec<f32>,
    pub top: Vec<f32>,
    pub halls: Vec<(f32, f32, f32)>,
    free: Vec<f32>, // metres from each point to the wall of what was there before anybody came, below zero in the rock
    bump: Vec<(f32, f32, f32)>, // of each point: the lie of the floor, that of the ceiling, how rough a dug wall is
    dug: Vec<bool>,
    known: Vec<bool>,
    fresh: Vec<bool>, // tiles one can walk to from a shaft, and pieces of the mesh in which that became another
    gap: Vec<f32>,    // `free` with what was dug: where a body may be
}
impl Caverns {
    pub fn new(seed: i64) -> Self {
        let s = (seed as i32).wrapping_mul(37);
        let mut r = Roll((seed as u32).wrapping_mul(0x9e37_79b9) | 1);
        for _ in 0..8 {
            r.next();
        }
        // Halls apart from each other, and winding ways between some of them: the rest is for the crew to find
        let mut halls: Vec<(f32, f32, f32)> = vec![];
        for _ in 0..4000 {
            if halls.len() == 9 {
                break;
            }
            let (a, d, size) = (r.to(0.0, std::f32::consts::TAU), 98.0 * r.next().sqrt(), r.to(8.0, 17.0));
            let q = (a.cos() * d, a.sin() * d, size);
            if halls.iter().all(|h| (h.0 - q.0).hypot(h.1 - q.1) > h.2 + size + 11.0) {
                halls.push(q);
            }
        }
        let mut ways = vec![];
        for i in 0..halls.len() {
            if i % 3 == 2 {
                continue;
            }
            let near = (0..halls.len()).filter(|&k| k > i).min_by(|&a, &b| {
                let d = |k: usize| (halls[k].0 - halls[i].0).hypot(halls[k].1 - halls[i].1);
                d(a).total_cmp(&d(b))
            });
            if let Some(k) = near {
                ways.push((i, k, r.to(1.8, 2.8)));
            }
        }
        let (edge, wind, lie, roof, rough) = (
            Noise::new(s + 1, 0.055, 3),
            Noise::new(s + 2, 0.022, 2),
            Noise::new(s + 3, 0.012, 2),
            Noise::new(s + 4, 0.07, 3),
            Noise::new(s + 5, 0.31, 2),
        );
        let at = |k: usize| ((k % SIDE) as f32 - TILES as f32, (k / SIDE) as f32 - TILES as f32);
        let free: Vec<f32> = (0..SIDE * SIDE)
            .map(|k| {
                let (x, z) = at(k);
                let e = edge.at(x, z);
                let mut d = f32::MIN;
                for h in &halls {
                    d = d.max(h.2 - (x - h.0).hypot(z - h.1) + e * 5.0);
                }
                let (wx, wz) = (x + wind.at(x, z) * 14.0, z + wind.at(x + 300.0, z) * 14.0);
                for w in &ways {
                    let (a, b) = (halls[w.0], halls[w.1]);
                    let (dx, dz) = (b.0 - a.0, b.1 - a.1);
                    let t = (((wx - a.0) * dx + (wz - a.1) * dz) / (dx * dx + dz * dz)).clamp(0.0, 1.0);
                    d = d.max(w.2 - (wx - a.0 - dx * t).hypot(wz - a.1 - dz * t) + e * 1.2);
                }
                d.min(TILES as f32 - RIM as f32 * 2.0 - x.abs().max(z.abs()))
            })
            .collect();
        let bump = (0..SIDE * SIDE)
            .map(|k| {
                let (x, z) = at(k);
                (
                    lie.at(x, z) * 1.6 + rough.at(x, z) * 0.05,
                    roof.at(x, z) * 1.3 + rough.at(x, z) * 0.25,
                    rough.at(x + 70.0, z) * 0.35,
                )
            })
            .collect();
        let mut c = Caverns {
            floor: vec![0.0; SIDE * SIDE],
            top: vec![0.0; SIDE * SIDE],
            halls: halls.iter().map(|h| (h.0 + ASIDE as f32 * 2.0, h.1, h.2)).collect(),
            gap: vec![0.0; SIDE * SIDE],
            free,
            bump,
            dug: vec![false; (TILES * TILES) as usize],
            known: vec![false; (TILES * TILES) as usize],
            fresh: vec![false; 64],
        };
        for k in 0..SIDE * SIDE {
            c.shape(k);
        }
        c
    }
    fn tile(t: (i32, i32)) -> Option<usize> {
        let (x, y) = (t.0 - ASIDE + TILES / 2, t.1 + TILES / 2);
        (x >= 0 && y >= 0 && x < TILES && y < TILES).then_some((y * TILES + x) as usize)
    }
    pub fn inside(&self, t: (i32, i32)) -> bool {
        let (x, y) = (t.0 - ASIDE + TILES / 2, t.1 + TILES / 2);
        x >= RIM && y >= RIM && x < TILES - RIM && y < TILES - RIM
    }
    /// So close to a hall that was always there that the rock holds by itself.
    pub fn firm(&self, t: (i32, i32)) -> bool {
        Self::tile(t).is_some_and(|k| {
            let (x, y) = (k % TILES as usize * 2 + 1, k / TILES as usize * 2 + 1);
            self.free[y * SIDE + x] > -FIRM
        })
    }
    pub fn open(&self, t: (i32, i32)) -> bool {
        Self::tile(t).is_some_and(|k| {
            self.dug[k] || {
                let (x, y) = (k % TILES as usize * 2 + 1, k / TILES as usize * 2 + 1);
                self.free[y * SIDE + x] > 0.4
            }
        })
    }
    /// Floor and ceiling of one point, after the rock that is near it.
    fn shape(&mut self, k: usize) {
        let (i, j) = ((k % SIDE) as i32, (k / SIDE) as i32);
        let (lie, roof, rough) = self.bump[k];
        let was = self.free[k];
        let mut dug = f32::MIN;
        for b in (j - 4).div_euclid(2)..=(j + 3).div_euclid(2) {
            for a in (i - 4).div_euclid(2)..=(i + 3).div_euclid(2) {
                if a < 0 || b < 0 || a >= TILES || b >= TILES || !self.dug[(b * TILES + a) as usize] {
                    continue;
                }
                let (dx, dz) = (((i - a * 2 - 1).abs() - 1).max(0) as f32, ((j - b * 2 - 1).abs() - 1).max(0) as f32);
                dug = dug.max(ROOM - dx.hypot(dz));
            }
        }
        if dug < 0.0 && dug > -9.0 {
            dug = (dug + rough).min(-0.05);
        }
        let d = was.max(dug);
        self.gap[k] = d.min(0.5);
        let high = (if was > dug - 0.5 {
            lerp(DUG, HALL, smooth(0.5, 7.0, was)) + roof * smooth(1.0, 6.0, was)
        } else {
            DUG + rough
        })
        .max(3.6);
        let deep = (-d).max(0.0);
        self.floor[k] = FLOOR + lie + deep * if deep < 1.0 { lerp(0.25, 1.0, deep) } else { 1.0 } * STEEP;
        self.top[k] = FLOOR + lie + high - deep;
    }
    fn mark(&mut self, t: (i32, i32), on: bool) -> bool {
        match Self::tile(t) {
            Some(k) if self.inside(t) && self.dug[k] != on => {
                self.dug[k] = on;
                true
            }
            _ => false,
        }
    }
    /// -> the points that changed.
    pub fn dig(&mut self, t: (i32, i32), on: bool) -> Vec<usize> {
        if !self.mark(t, on) {
            return vec![];
        }
        let (x, y) = ((t.0 - ASIDE + TILES / 2) * 2, (t.1 + TILES / 2) * 2);
        let n = SIDE as i32 - 1;
        let mut r = vec![];
        for j in (y - 4).max(0)..=(y + 6).min(n) {
            for i in (x - 4).max(0)..=(x + 6).min(n) {
                let k = j as usize * SIDE + i as usize;
                self.shape(k);
                r.push(k);
            }
        }
        r
    }
    /// Where somebody ends up who comes to p: out of the rock, sliding along it.
    pub fn hem(&self, p: Vector2) -> Vector2 {
        let mut q: Vector2 = p;
        let mut best = (f32::MAX, p);
        for _ in 0..12 {
            let (fx, fz) = cell(X0, q.x, q.y, 0.0, 1.001);
            let (i, j) = (fx as usize, fz as usize);
            let (a, b) = (fx - i as f32, fz - j as f32);
            let k = j * SIDE + i;
            let g: &[f32] = &self.gap;
            let (c, d, e, f) = (g[k], g[k + 1], g[k + SIDE], g[k + SIDE + 1]);
            let deep = ROOM - lerp(lerp(c, d, a), lerp(e, f, a), b);
            if deep < best.0 {
                best = (deep, q);
            }
            if deep <= 0.001 {
                break;
            }
            let way = Vector2::new(lerp(d - c, f - e, b), lerp(e - c, f - d, a));
            let steep: f32 = way.length_squared();
            if steep < 1e-4 {
                break;
            }
            q += way * (deep / steep).min(0.25 / steep.sqrt());
        }
        best.1
    }
    pub fn dig_all(&mut self, l: &[i32]) {
        self.dug.fill(false);
        for q in l.as_chunks::<2>().0 {
            self.mark((q[0], q[1]), true);
        }
        for k in 0..SIDE * SIDE {
            self.shape(k);
        }
    }
    /// The caverns as a map has them, height for height a point a metre: hollow is low and rock is high. Only what one can walk to from the tiles `from` is on it.
    pub fn chart(&mut self, from: &[i32]) -> Vec<f32> {
        let was = std::mem::replace(&mut self.known, vec![false; (TILES * TILES) as usize]);
        let mut l: Vec<(i32, i32)> = from.as_chunks::<2>().0.iter().map(|q| (q[0], q[1])).collect();
        while let Some(t) = l.pop() {
            let Some(k) = Self::tile(t) else { continue };
            if self.known[k] || !self.gapes(k) {
                continue;
            }
            self.known[k] = true;
            l.extend([(t.0 + 1, t.1), (t.0 - 1, t.1), (t.0, t.1 + 1), (t.0, t.1 - 1)]);
        }
        let (n, per) = (TILES - 1, PART as i32 / 2);
        for k in (0..was.len()).filter(|&k| was[k] != self.known[k]) {
            let (x, y) = (k as i32 % TILES, k as i32 / TILES);
            for b in [-1, 1] {
                for a in [-1, 1] {
                    self.fresh[(((y + b).clamp(0, n) / per) * 8 + (x + a).clamp(0, n) / per) as usize] = true;
                }
            }
        }
        (0..SIDE * SIDE)
            .map(|k| {
                let (i, j) = ((k % SIDE) as i32, (k / SIDE) as i32);
                let near = (-1..=1).any(|b| {
                    (-1..=1).any(|a| {
                        self.known[(((j + b * 2) / 2).clamp(0, n) * TILES + ((i + a * 2) / 2).clamp(0, n)) as usize]
                    })
                });
                if near {
                    (-self.gap[k] * 8.0).clamp(0.0, 20.0)
                } else {
                    20.0
                }
            })
            .collect()
    }
    /// The pieces that have to be drawn anew since somebody last asked, column + 8 rows.
    pub fn fresh(&mut self) -> Vec<i32> {
        let l = std::mem::replace(&mut self.fresh, vec![false; 64]);
        (0..64).filter(|&i| l[i as usize]).collect()
    }
    /// Is there any room over that tile, be it a crack?
    fn gapes(&self, k: usize) -> bool {
        let o = k / TILES as usize * 2 * SIDE + k % TILES as usize * 2;
        (0..9).any(|i| {
            let q = o + i / 3 * SIDE + i % 3;
            self.top[q] > self.floor[q]
        })
    }
    pub fn known(&self, t: (i32, i32)) -> bool {
        Self::tile(t).is_some_and(|k| self.known.get(k) == Some(&true))
    }
    /// Metres of rock between a tile and the nearest hall that was always there, about.
    pub fn depth(&self, t: (i32, i32)) -> f32 {
        Self::tile(t).map_or(99.0, |k| -self.free[(k / TILES as usize * 2 + 1) * SIDE + k % TILES as usize * 2 + 1])
    }
    pub fn dug(&self) -> Vec<i32> {
        (0..self.dug.len())
            .filter(|&k| self.dug[k])
            .flat_map(|k| [k as i32 % TILES + ASIDE - TILES / 2, k as i32 / TILES - TILES / 2])
            .collect()
    }
    /// Floor and ceiling of the piece in column i and row j, in metres from the corner of the whole. Nothing where all is rock, or where nobody can get to yet.
    pub fn mesh(&self, i: usize, j: usize) -> Vec<Part> {
        let (x0, z0) = (i * PART, j * PART);
        if x0 + PART >= SIDE || z0 + PART >= SIDE {
            return vec![];
        }
        let n = PART + 1;
        let room = |k: usize| self.top[k] - self.floor[k];
        let near = |v: &[f32], x: i32, z: i32| {
            v[z.clamp(0, SIDE as i32 - 1) as usize * SIDE + x.clamp(0, SIDE as i32 - 1) as usize]
        };
        let seen = |x: i32, y: i32| {
            (-1..=1).any(|b| {
                (-1..=1)
                    .any(|a| self.known[((y + b).clamp(0, TILES - 1) * TILES + (x + a).clamp(0, TILES - 1)) as usize])
            })
        };
        let mut ix = vec![];
        for b in 0..PART {
            for a in 0..PART {
                let k = (z0 + b) * SIDE + x0 + a;
                if [k, k + 1, k + SIDE, k + SIDE + 1].iter().all(|&q| room(q) < 0.0)
                    || !seen((x0 + a) as i32 / 2, (z0 + b) as i32 / 2)
                {
                    continue;
                }
                let q = (b * n + a) as i32;
                let w = q + n as i32;
                ix.extend([q, q + 1, w, q + 1, w + 1, w]);
            }
        }
        if ix.is_empty() {
            return vec![];
        }
        [(&self.floor, 1.0f32), (&self.top, -1.0)]
            .into_iter()
            .map(|(h, up)| {
                let (mut v, mut no, mut co) =
                    (Vec::with_capacity(n * n), Vec::with_capacity(n * n), Vec::with_capacity(n * n));
                for b in 0..n {
                    for a in 0..n {
                        let (x, z) = ((x0 + a) as i32, (z0 + b) as i32);
                        let k = z as usize * SIDE + x as usize;
                        v.push(Vector3::new(
                            x as f32,
                            if up > 0.0 { h[k].min(self.top[k] + 1.2) } else { h[k] },
                            z as f32,
                        ));
                        let s = Vector3::new(
                            near(h, x - 1, z) - near(h, x + 1, z),
                            2.0,
                            near(h, x, z - 1) - near(h, x, z + 1),
                        )
                        .normalized()
                            * up;
                        no.push(s);
                        let shade = 0.35 + 0.65 * smooth(0.0, 4.0, room(k));
                        co.push(Color::from_rgba(shade, 0.0, 0.0, 1.0));
                    }
                }
                let ix = if up > 0.0 {
                    ix.clone()
                } else {
                    ix.as_chunks::<3>().0.iter().flat_map(|t| [t[0], t[2], t[1]]).collect()
                };
                (v, no, co, ix)
            })
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn dug_tiles_are_level_and_come_back() {
        for seed in 1..30 {
            let mut c = Caverns::new(seed);
            assert!(c.halls.len() >= 6, "{seed}: {}", c.halls.len());
            let before = (c.floor.clone(), c.top.clone());
            let t = (ASIDE..ASIDE + 50)
                .map(|x| (x, 7))
                .find(|&t| {
                    c.free[(t.1 + TILES / 2) as usize * 2 * SIDE + SIDE + ((t.0 - ASIDE + TILES / 2) * 2 + 1) as usize]
                        < -1.5
                })
                .unwrap();
            let mid = ((t.0 * 2 + 1) as f32, 15.0);
            assert!(level(&c.top, X0, mid.0, mid.1) < level(&c.floor, X0, mid.0, mid.1) + 1.7);
            c.dig(t, true);
            assert!(c.open(t));
            assert!(level(&c.top, X0, mid.0, mid.1) > level(&c.floor, X0, mid.0, mid.1) + 2.2);
            let l = c.dug();
            assert_eq!(l, vec![t.0, t.1]);
            let mut o = Caverns::new(seed);
            o.dig_all(&l);
            assert!(o.floor == c.floor && o.top == c.top);
            c.dig(t, false);
            assert!(c.floor == before.0 && c.top == before.1);
        }
    }
    #[test]
    fn nobody_gets_into_the_rock() {
        for seed in 1..12 {
            let mut c = Caverns::new(seed);
            let h = c.halls[0];
            let mut t = ((h.0 / 2.0) as i32, (h.1 / 2.0).floor() as i32);
            for _ in 0..30 {
                t.0 += 1;
                c.dig(t, true);
            }
            for i in 0..16 {
                let a = i as f32 * std::f32::consts::FRAC_PI_8;
                let mut p = Vector2::new(h.0, h.1);
                for _ in 0..1500 {
                    p = c.hem(p + Vector2::new(a.cos(), a.sin()) * 0.08);
                    let head = level(&c.top, X0, p.x, p.y) - level(&c.floor, X0, p.x, p.y);
                    assert!(head > 1.75, "{seed} {a} {p:?} {head}");
                }
            }
            let mut p = Vector2::new(h.0, t.1 as f32 * 2.0 + 1.0);
            for _ in 0..2000 {
                p = c.hem(p + Vector2::new(0.05, 0.0));
            }
            let end = t.0.min(ASIDE + TILES / 2 - RIM - 1);
            assert!(p.x > end as f32 * 2.0 - 1.0, "{seed}: a dug way is walked to its end, {} of {}", p.x, t.0 * 2);
        }
    }
}
