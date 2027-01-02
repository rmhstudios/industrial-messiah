//! The clouds that Jacob's ladder leads to: islands to build on, with nothing between them. Like the caverns they lie beside the planet and not over it,
//! `ASIDE` tiles along x. One height for each place: an island is the round top of a tower, and past its rim the land falls so steeply that nobody stands there.
//! Nothing is dug, so all of it follows from the seed.
use crate::caverns::{Part, Roll, SIDE};
use crate::noise::{lerp, Noise};
use godot::prelude::*;

pub const ASIDE: i32 = -1536; // tiles, Data.CLOUD.aside
const TILES: i32 = 128;
pub const X0: f32 = (ASIDE - TILES / 2) as f32 * 2.0;
const Z0: f32 = -(TILES as f32);
const MID: f32 = TILES as f32; // metres from the corner of the square to its middle
const FLOOR: f32 = 160.0;
const RIM: f32 = 8.0; // metres an island keeps from the edge of the square
const PIECE: usize = 32; // metres to a side of a piece of the mesh

/// Is that a place in the clouds?
pub fn above(x: f32) -> bool {
    x < -2048.0
}
/// Which of the square's tiles that is.
pub fn tile(t: (i32, i32)) -> Option<usize> {
    let (x, y) = (t.0 - ASIDE + TILES / 2, t.1 + TILES / 2);
    (x >= 0 && y >= 0 && x < TILES && y < TILES).then_some((y * TILES + x) as usize)
}
/// Keeps a body in the square, 1 m from its edge.
pub fn hem(p: Vector2) -> Vector2 {
    let end = TILES as f32 * 2.0 - 1.0;
    Vector2::new(p.x.clamp(X0 + 1.0, X0 + end), p.y.clamp(Z0 + 1.0, Z0 + end))
}

/// An island while it is made, in metres from the middle of the square.
struct Isle {
    x: f32,
    z: f32,
    r: f32,
    amp: f32,
}
impl Isle {
    /// How far its rim is from the middle that way: round, but for a wobble of up to `amp`.
    fn reach(&self, n: &Noise, d: Vector2) -> f32 {
        self.r + (n.at(self.x + d.x * self.r, self.z + d.y * self.r) * 2.0).clamp(-1.0, 1.0) * self.amp
    }
    /// Metres to its rim, positive inside. Along every line from the middle it only falls, so no hollow comes of the wobble in which one could stand.
    fn edge(&self, n: &Noise, x: f32, z: f32) -> f32 {
        let d = Vector2::new(x - self.x, z - self.z);
        self.reach(n, d.normalized_or_zero()) - d.length()
    }
    fn outline(&self, n: &Noise, points: usize) -> Vec<Vector2> {
        (0..points)
            .map(|k| {
                let d = Vector2::from_angle(k as f32 / points as f32 * std::f32::consts::TAU);
                Vector2::new(self.x, self.z) + d * self.reach(n, d)
            })
            .collect()
    }
}
/// The least way from one outline to another, and its two ends.
fn gap(a: &[Vector2], b: &[Vector2]) -> (f32, Vector2, Vector2) {
    let mut r = (f32::MAX, Vector2::ZERO, Vector2::ZERO);
    for &p in a {
        for &q in b {
            let d = (p - q).length_squared();
            if d < r.0 {
                r = (d, p, q);
            }
        }
    }
    (r.0.sqrt(), r.1, r.2)
}
/// Metres from a place to a square of 4 m around `c`, below zero inside.
fn to_block(c: (i32, i32), x: f32, z: f32) -> f32 {
    let (a, b) = ((x - c.0 as f32).abs() - 2.0, (z - c.1 as f32).abs() - 2.0);
    a.max(0.0).hypot(b.max(0.0)) + a.max(b).min(0.0)
}
/// How deep below FLOOR the land lies so many metres past the rim.
fn fall(o: f32) -> f32 {
    const WAY: [(f32, f32); 5] = [(0.0, 1.0), (1.0, 2.0), (2.0, 8.0), (3.0, 20.0), (6.0, 70.0)];
    WAY.windows(2).find(|w| o < w[1].0).map_or(70.0, |w| lerp(w[0].1, w[1].1, (o - w[0].0) / (w[1].0 - w[0].0)))
}

/// The islands, the one in the middle first, and the middles of the squares of 2 x 2 tiles of which the necks between some of them are made, so that one can build all along them.
fn lay(seed: i64, wob: &Noise) -> (Vec<Isle>, Vec<(i32, i32)>) {
    let mut roll = Roll((seed as u32).wrapping_mul(0x85eb_ca6b) | 1);
    for _ in 0..8 {
        roll.next();
    }
    let mut isles =
        vec![Isle { x: roll.to(-4.0, 4.0), z: roll.to(-4.0, 4.0), r: roll.to(30.0, 34.0), amp: roll.to(1.5, 2.0) }];
    let mut lines = vec![isles[0].outline(wob, 180)];
    let count = 7 + (roll.next() * 3.0) as usize;
    for _ in 0..40_000 {
        if isles.len() >= count {
            break;
        }
        let j = ((roll.next() * isles.len() as f32) as usize).min(isles.len() - 1);
        let (r, amp, a) = (roll.to(13.0, 22.0), roll.to(1.5, 2.0), roll.to(0.0, std::f32::consts::TAU));
        let far = isles[j].r + r + roll.to(9.5, 12.0);
        let q = Isle { x: isles[j].x + a.cos() * far, z: isles[j].z + a.sin() * far, r, amp };
        if q.x.abs().max(q.z.abs()) + r + amp > MID - RIM
            || isles.iter().any(|o| (o.x - q.x).hypot(o.z - q.z) - o.r - r < 5.0)
        {
            continue;
        }
        let line = q.outline(wob, 180); // only those nearby can be the nearest, and to look at all of them costs
        let least = isles
            .iter()
            .zip(&lines)
            .filter(|(o, _)| (o.x - q.x).hypot(o.z - q.z) - o.r - r < 17.0)
            .fold(f32::MAX, |a, (_, l)| a.min(gap(l, &line).0));
        if !(9.35..=12.75).contains(&least) {
            continue;
        }
        isles.push(q);
        lines.push(line);
    }
    // Every second one hangs by a neck on the nearest that was there before it
    let mut necks = vec![];
    for i in (1..isles.len()).step_by(2) {
        let Some((j, (_, p, q))) =
            (0..i).map(|j| (j, gap(&lines[j], &lines[i]))).min_by(|a, b| a.1 .0.total_cmp(&b.1 .0))
        else {
            continue;
        };
        let u = (q - p).normalized();
        let (a, b) = (p - u * 4.0, q + u * 4.0);
        let side = Vector2::new(-u.y, u.x) * roll.to(-2.0, 2.0);
        let steps = ((b - a).length() * 2.0).ceil() as i32;
        let neck: Vec<(i32, i32)> = (0..=steps)
            .map(|k| {
                let t = k as f32 / steps as f32;
                let m = a + (b - a) * t + side * (4.0 * t * (1.0 - t));
                (((m.x - 2.0) * 0.5).round() as i32 * 2 + 2, ((m.y - 2.0) * 0.5).round() as i32 * 2 + 2)
            })
            .collect();
        // none that comes close to a third island: it would close off a hollow in which one could stand
        if neck.iter().any(|&c| {
            lines.iter().enumerate().any(|(k, l)| k != i && k != j && l.iter().any(|o| to_block(c, o.x, o.y) < 9.5))
        }) {
            continue;
        }
        necks.extend(neck);
    }
    necks.sort_unstable();
    necks.dedup();
    (isles, necks)
}

/// Fills the notches and pockets that are less than twice NOTCH across, where a neck meets an island: one could stand in them. What lies further than NOTCH out says
/// how far each point is from the open sky.
fn fill(edge: &mut [f32]) {
    const NOTCH: f32 = 4.0;
    const NEAR: i32 = 6;
    let around: Vec<(i32, i32, f32)> = (-NEAR..=NEAR)
        .flat_map(|j| (-NEAR..=NEAR).map(move |i| (i, j, (i as f32).hypot(j as f32))))
        .filter(|q| q.2 <= NEAR as f32)
        .collect();
    let was = edge.to_vec();
    let n = SIDE as i32;
    for (k, e) in edge.iter_mut().enumerate() {
        if *e >= 0.0 || *e <= -NOTCH {
            continue;
        }
        let (x, z) = ((k % SIDE) as i32, (k / SIDE) as i32);
        let mut open = f32::MAX;
        for q in &around {
            let (i, j) = (x + q.0, z + q.1);
            if i < 0 || j < 0 || i >= n || j >= n {
                continue;
            }
            let w = was[(j * n + i) as usize];
            if w <= -NOTCH {
                open = open.min(q.2 + w);
            }
        }
        *e = e.max(open.min(0.5));
    }
}

#[derive(Default)]
pub struct Clouds {
    pub h: Vec<f32>,
    edge: Vec<f32>,                  // metres from each point to the rim, positive on cloud
    pub isles: Vec<(f32, f32, f32)>, // world x, z, radius
}
impl Clouds {
    pub fn new(seed: i64) -> Self {
        let s = (seed as i32).wrapping_mul(41);
        let (wob, billow) = (Noise::new(s + 1, 0.045, 2), Noise::new(s + 2, 0.022, 1));
        let (isles, necks) = lay(seed, &wob);
        let at = |k: usize| ((k % SIDE) as f32 - MID, (k / SIDE) as f32 - MID);
        let mut edge: Vec<f32> = (0..SIDE * SIDE)
            .map(|k| {
                let (x, z) = at(k); // Far out all is as deep as it gets, so there the wobble of an island is not asked for
                let mut e = isles.iter().fold(f32::MIN, |a, q| {
                    let d = (x - q.x).hypot(z - q.z);
                    a.max(if d < q.r + q.amp + 8.0 { q.edge(&wob, x, z) } else { q.r - d })
                });
                for &c in &necks {
                    e = e.max(0.95 - to_block(c, x, z));
                }
                e
            })
            .collect();
        fill(&mut edge);
        let h = (0..SIDE * SIDE)
            .map(|k| {
                let (x, z) = at(k);
                let e = edge[k];
                let lie = (billow.at(x, z) * 1.2).clamp(-1.0, 1.0) * 0.4;
                FLOOR
                    + if e >= 0.0 {
                        let t = 1.0 - (e / 1.5).min(1.0);
                        lie - t * t
                    } else {
                        lie * (1.0 + e / 3.0).max(0.0) - fall(-e)
                    }
            })
            .collect();
        Clouds { h, edge, isles: isles.iter().map(|q| (q.x + ASIDE as f32 * 2.0, q.z, q.r)).collect() }
    }
    /// May something stand on that tile: is all of it well inside the rim? Its corners, and what lies between them, for a neck may leave a notch there.
    pub fn cloud(&self, t: (i32, i32)) -> bool {
        tile(t).is_some_and(|k| {
            let o = k / TILES as usize * 2 * SIDE + k % TILES as usize * 2;
            (0..9).all(|i| self.edge.get(o + i / 3 * SIDE + i % 3).is_some_and(|&e| e > 0.8))
        })
    }
    /// `cloud` of all tiles of the square, for who cannot ask the land.
    pub fn tiles(&self) -> Vec<bool> {
        (0..TILES * TILES).map(|k| self.cloud((k % TILES + ASIDE - TILES / 2, k / TILES - TILES / 2))).collect()
    }
    /// The map: 0 on cloud, rising to 20 within 2.5 m past the rim.
    pub fn chart(&self) -> Vec<f32> {
        self.edge.iter().map(|&e| (-e * 8.0).clamp(0.0, 20.0)).collect()
    }
    /// The piece in column i and row j, in metres from the corner of the square. Red: 0 at the rim to 1 from 6 m inside. Green: how far down. Nothing where all lies deep.
    pub fn mesh(&self, i: usize, j: usize) -> Option<Part> {
        if i >= 8 || j >= 8 || self.h.is_empty() {
            return None;
        }
        let (x0, z0) = (i * PIECE, j * PIECE);
        let n = PIECE + 1;
        let mut ix = vec![];
        for b in 0..PIECE {
            for a in 0..PIECE {
                let k = (z0 + b) * SIDE + x0 + a;
                if [k, k + 1, k + SIDE, k + SIDE + 1].iter().all(|&q| self.h[q] < FLOOR - 60.0) {
                    continue;
                }
                let q = (b * n + a) as i32;
                let w = q + n as i32;
                ix.extend([q, q + 1, w, q + 1, w + 1, w]);
            }
        }
        if ix.is_empty() {
            return None;
        }
        let near =
            |x: i32, z: i32| self.h[z.clamp(0, SIDE as i32 - 1) as usize * SIDE + x.clamp(0, SIDE as i32 - 1) as usize];
        let (mut v, mut no, mut co) = (Vec::with_capacity(n * n), Vec::with_capacity(n * n), Vec::with_capacity(n * n));
        for b in 0..n {
            for a in 0..n {
                let (x, z) = ((x0 + a) as i32, (z0 + b) as i32);
                let k = z as usize * SIDE + x as usize;
                v.push(Vector3::new(x as f32, self.h[k], z as f32));
                no.push(
                    Vector3::new(near(x - 1, z) - near(x + 1, z), 2.0, near(x, z - 1) - near(x, z + 1)).normalized(),
                );
                co.push(Color::from_rgba(
                    (self.edge[k] / 6.0).clamp(0.0, 1.0),
                    ((FLOOR - self.h[k]) / 70.0).clamp(0.0, 1.0),
                    0.0,
                    1.0,
                ));
            }
        }
        Some((v, no, co, ix))
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::caverns::level;
    const SEEDS: std::ops::Range<i64> = 0..40;
    fn made(seed: i64) -> (Vec<Isle>, Vec<(i32, i32)>, Noise) {
        let wob = Noise::new((seed as i32).wrapping_mul(41) + 1, 0.045, 2);
        let (a, b) = lay(seed, &wob);
        (a, b, wob)
    }
    #[test]
    fn islands_lie_as_promised() {
        for seed in SEEDS {
            let (l, necks, wob) = made(seed);
            assert!((7..=9).contains(&l.len()), "{seed}: {}", l.len());
            assert!(!necks.is_empty(), "{seed}: no neck");
            assert!(l[0].x.hypot(l[0].z) < 6.0 && (30.0..=34.0).contains(&l[0].r));
            assert!(l[1..].iter().all(|q| (12.0..=22.0).contains(&q.r)));
            let lines: Vec<_> = l.iter().map(|q| q.outline(&wob, 240)).collect();
            for (i, line) in lines.iter().enumerate() {
                assert!(
                    line.iter().all(|p| p.x.abs().max(p.y.abs()) < MID - RIM + 0.1),
                    "{seed}: {i} too near the rim of the square"
                );
                if i == 0 {
                    continue;
                }
                let least = lines[..i].iter().fold(f32::MAX, |a, o| a.min(gap(o, line).0));
                assert!((9.0..=13.0).contains(&least), "{seed}: {i} {least}");
                assert!(
                    lines.iter().enumerate().all(|(k, o)| k == i || gap(o, line).0 >= 9.0),
                    "{seed}: {i} crowds another"
                );
            }
        }
    }
    #[test]
    fn nobody_stands_outside() {
        for seed in SEEDS {
            let c = Clouds::new(seed);
            let mut done = vec![false; SIDE * SIDE]; // from here one falls all the way
            for k in 0..SIDE * SIDE {
                if c.edge[k] >= -1.0 {
                    continue;
                }
                let mut way = vec![];
                let mut at = k;
                while !done[at] && c.h[at] > FLOOR - 30.0 {
                    let (x, z) = ((at % SIDE) as i32, (at / SIDE) as i32);
                    way.push(at);
                    let down = (-1..=1)
                        .flat_map(|b| (-1..=1).map(move |a| (x + a, z + b)))
                        .filter(|q| q.0 >= 0 && q.1 >= 0 && q.0 < SIDE as i32 && q.1 < SIDE as i32)
                        .map(|q| q.1 as usize * SIDE + q.0 as usize)
                        .min_by(|&a, &b| c.h[a].total_cmp(&c.h[b]))
                        .unwrap();
                    assert!(
                        c.h[down] < c.h[at],
                        "{seed}: a place to stand at {} {}, {} under the floor, edge {}",
                        x - 128,
                        z - 128,
                        FLOOR - c.h[at],
                        c.edge[at]
                    );
                    at = down;
                }
                for q in way {
                    done[q] = true;
                }
            }
            assert!(level(&c.h, X0, X0 + 1.0, Z0 + 1.0) < FLOOR - 69.0);
        }
    }
    #[test]
    fn one_can_build_there() {
        let n = TILES as usize;
        for seed in SEEDS {
            let c = Clouds::new(seed);
            let on = c.tiles();
            let free = |x: usize, y: usize, s: usize| (0..s * s).all(|k| on[(y + k / s) * n + x + k % s]);
            for (i, q) in c.isles.iter().enumerate() {
                let (cx, cz, r) = ((q.0 - X0) / 2.0, (q.1 - Z0) / 2.0, q.2 / 2.0);
                let near = |x: usize, y: usize| (x as f32 + 0.5 - cx).hypot(y as f32 + 0.5 - cz) < r;
                if i == 0 {
                    let tiles = (0..n * n).filter(|&k| near(k % n, k / n) && on[k]).count();
                    assert!(tiles >= 60, "{seed}: {tiles}");
                }
                let mut taken: Vec<(usize, usize)> = vec![];
                for y in 0..n - 2 {
                    for x in 0..n - 2 {
                        if near(x + 1, y + 1)
                            && free(x, y, 3)
                            && taken.iter().all(|t| t.0.abs_diff(x) >= 3 || t.1.abs_diff(y) >= 3)
                        {
                            taken.push((x, y));
                        }
                    }
                }
                assert!(taken.len() >= 5, "{seed}: island {i} holds {}", taken.len());
            }
            for y in 0..n - 3 {
                for x in 0..n - 3 {
                    if !free(x, y, 4) {
                        continue;
                    }
                    let (mut lo, mut hi) = (f32::MAX, f32::MIN);
                    for j in 0..=8 {
                        for i in 0..=8 {
                            let v = c.h[(y * 2 + j) * SIDE + x * 2 + i];
                            lo = lo.min(v);
                            hi = hi.max(v);
                        }
                    }
                    assert!(hi - lo < 1.0, "{seed}: {x} {y} {}", hi - lo);
                }
            }
            assert!(c.h.iter().all(|&v| v <= FLOOR + 0.4));
        }
    }
    #[test]
    fn necks_are_two_tiles_wide() {
        for seed in SEEDS {
            let c = Clouds::new(seed);
            let (_, necks, _) = made(seed);
            for &(x, z) in &necks {
                let t = ((x - 2) / 2 + ASIDE, (z - 2) / 2);
                assert!(
                    [(0, 0), (1, 0), (0, 1), (1, 1)].iter().all(|d| c.cloud((t.0 + d.0, t.1 + d.1))),
                    "{seed}: {x} {z}"
                );
            }
        }
    }
    #[test]
    fn the_mesh_leaves_out_the_depths() {
        let c = Clouds::new(3);
        let all: Vec<Part> = (0..64).filter_map(|k| c.mesh(k % 8, k / 8)).collect();
        assert!(all.len() > 8 && c.mesh(8, 0).is_none());
        for (v, no, co, ix) in &all {
            assert!(
                v.len() == 33 * 33
                    && no.len() == v.len()
                    && co.len() == v.len()
                    && ix.iter().all(|&i| (i as usize) < v.len())
            );
        }
        let chart = c.chart();
        assert!(chart.len() == SIDE * SIDE && chart[0] == 20.0 && chart[128 * SIDE + 128] == 0.0);
    }
}
