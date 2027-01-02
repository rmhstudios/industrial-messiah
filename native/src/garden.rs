//! What grows in Eden. One number per 8 m cell says how much life is left there, everything else follows from it: plants
//! stand in small fields around the camera, each at the same spot on every machine, and shrink one by one as life leaves.
use crate::dice::Dice;
use crate::land::NativeLand;
use crate::noise::smooth;
use crate::sand::NativeTraffic;
use crate::terrain::{NativeTerrain, HALF, N, STEP};
use godot::prelude::*;
use rayon::prelude::*;
use rustc_hash::{FxHashMap, FxHashSet};

pub const W: usize = 256;
pub const CELL: f32 = 8.0;
const TILES: usize = 1024; // 2 m, the ones buildings stand on

/// What can stand somewhere. The order is that of `Garden.KIND`.
#[derive(Clone, Copy, PartialEq)]
enum K {
    Lily,
    White,
    Sun,
    Olive,
    Cypress,
    Pome,
    Dead,
    OliveFar,
    CypressFar,
    PomeFar,
}
const KINDS: usize = 10;

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeGarden {
    land: Option<Gd<NativeTerrain>>,
    boles: Vec<Vector3>,
    seed: i64,
    life: Vec<f32>,
    shown: Vec<f32>,
    hit: Vec<bool>,
    up: FxHashSet<[i32; 3]>,
    steps: FxHashMap<[i32; 3], (f32, i32)>,
    built: Vec<bool>,
    open: Vec<bool>,
    trod: Vec<u8>,
    room: Vec<u8>,
    flow: Vec<[f32; 3]>,
    clear: Vec<(f32, f32, f32)>,
    bare: Vec<(f32, f32, f32)>,
    fields: Vec<(f32, f32, f32)>,
    #[var]
    pub level: f32, // of the water now. A flood lifts it
    pub road: Option<(Vector2, Vector2, f32)>, // a dry one through the water, from bank to bank, and metres to either side of its middle. See features/wonders.gd
    pub shore: f32, // where the river's own bank is: what grew above it still stands in the flood
    base: Base<RefCounted>,
}
/// Waves that never line up: where one kind of flower ends and the next begins.
fn drift(x: f32, z: f32) -> f32 {
    (x * 0.11).sin() * (z * 0.13 + 1.0).sin() + (x * 0.031 + z * 0.027).sin()
}
/// Where lilies stand close together, and a step around it.
pub fn bed(x: f32, z: f32) -> bool {
    drift(x, z).abs() > 0.62
}
pub fn sample(m: &[f32], x: f32, z: f32) -> f32 {
    let fx = ((x + HALF) / CELL - 0.5).clamp(0.0, W as f32 - 1.001);
    let fz = ((z + HALF) / CELL - 0.5).clamp(0.0, W as f32 - 1.001);
    let (i, j) = (fx as usize, fz as usize);
    let (a, b) = (fx - i as f32, fz - j as f32);
    let k = j * W + i;
    (m[k] * (1.0 - a) + m[k + 1] * a) * (1.0 - b) + (m[k + W] * (1.0 - a) + m[k + W + 1] * a) * b
}
/// How high the water stands when this share of the land is to lie under it. Host and guests must agree on that.
pub fn water_level(t: &NativeTerrain, water: f32) -> f32 {
    level_of(&t.h, &t.rock, water)
}
pub fn level_of(h: &[f32], rock: &[u8], water: f32) -> f32 {
    if water <= 0.0 {
        return -999.0;
    }
    let mut hs: Vec<f32> = (0..N * N)
        .step_by(7)
        .filter(|&k| {
            let (x, z) = ((k % N) as f32 * STEP - HALF, (k / N) as f32 * STEP - HALF);
            x.abs() < 900.0 && z.abs() < 900.0 && rock[k] < 40
        })
        .map(|k| h[k])
        .collect();
    hs.sort_by(f32::total_cmp);
    hs[((hs.len() - 1) as f32 * water) as usize]
}
pub const RIVER: usize = 512; // texels of 4 m
/// Which way the water runs and how deep it is, for every texel. It follows its banks: across the slope of the bed, and always more or less downstream.
pub fn flow(ground: &[f32], level: f32, all_cores: bool) -> Vec<[f32; 3]> {
    let height = |x: f32, z: f32| {
        let fx = ((x + HALF) / STEP).clamp(0.0, N as f32 - 1.001);
        let fz = ((z + HALF) / STEP).clamp(0.0, N as f32 - 1.001);
        let (i, j) = (fx as usize, fz as usize);
        let (a, b) = (fx - i as f32, fz - j as f32);
        let k = j * N + i;
        (ground[k] * (1.0 - a) + ground[k + 1] * a) * (1.0 - b)
            + (ground[k + N] * (1.0 - a) + ground[k + N + 1] * a) * b
    };
    let size = 2.0 * HALF / RIVER as f32;
    let at = |i: usize| (i as f32 + 0.5) * size - HALF;
    let raw = |k: usize| -> [f32; 3] {
        let (x, z) = (at(k % RIVER), at(k / RIVER));
        let deep = level - height(x, z);
        if deep < -3.0 {
            return [0.0, 0.0, 0.0];
        }
        // the way along which the bed changes least, seen from far enough to know both banks
        let (mut a, mut b, mut c) = (0.0, 0.0, 0.0);
        for r in [6.0, 14.0] {
            for i in 0..8 {
                let q = i as f32 * std::f32::consts::FRAC_PI_4;
                let (s, o) = q.sin_cos();
                let (px, pz) = (x + o * r, z + s * r);
                let g = Vector2::new(
                    height(px + 2.0, pz) - height(px - 2.0, pz),
                    height(px, pz + 2.0) - height(px, pz - 2.0),
                );
                a += g.x * g.x;
                b += g.x * g.y;
                c += g.y * g.y;
            }
        }
        let turn = 0.5 * (2.0 * b).atan2(a - c) + std::f32::consts::FRAC_PI_2;
        let sure = (((a - c).powi(2) + 4.0 * b * b).sqrt() / (a + c + 0.02)).min(1.0);
        let d = Vector2::new(turn.cos(), turn.sin());
        let down = Vector2::new(0.83, 0.56);
        let along = d.dot(down);
        let d = (d * along.signum() * sure * smooth(0.0, 0.25, along.abs()) + down * (0.25 * (1.0 - sure)))
            .limit_length(Some(1.0));
        [d.x, d.y, deep]
    };
    let raw: Vec<[f32; 3]> = if all_cores {
        (0..RIVER * RIVER).into_par_iter().map(raw).collect()
    } else {
        (0..RIVER * RIVER).map(raw).collect()
    };
    let even = |k: usize| -> [f32; 3] {
        let (i, j) = ((k % RIVER) as i32, (k / RIVER) as i32);
        let (mut s, mut n) = (Vector2::ZERO, 0.001);
        for b in -2..=2 {
            for a in -2..=2 {
                let q = raw[((j + b).clamp(0, RIVER as i32 - 1) as usize) * RIVER
                    + (i + a).clamp(0, RIVER as i32 - 1) as usize];
                if q[2] > 0.0 {
                    s += Vector2::new(q[0], q[1]);
                    n += 1.0;
                }
            }
        }
        [s.x / n, s.y / n, raw[k][2]]
    };
    if all_cores {
        (0..RIVER * RIVER).into_par_iter().map(even).collect()
    } else {
        (0..RIVER * RIVER).map(even).collect()
    }
}
impl NativeGarden {
    fn stream(&mut self) {
        let Some(l) = &self.land else { return };
        self.flow = if self.level < -900.0 { vec![] } else { flow(&l.bind().h, self.level, true) };
    }
    /// Is that on the dry road?
    pub fn dry(&self, x: f32, z: f32) -> bool {
        self.road.is_some_and(|(a, b, wide)| {
            let d = b - a;
            let l = d.length().max(0.01);
            let p = Vector2::new(x, z) - a;
            let u = p.dot(d) / l;
            u >= 0.0 && u <= l && (p.x * d.y - p.y * d.x).abs() / l <= wide
        })
    }
    /// Metres per second the water carries what floats on it.
    pub fn current(&self, x: f32, z: f32) -> Vector2 {
        let i = ((x + HALF) / 4.0) as i32;
        let j = ((z + HALF) / 4.0) as i32;
        if self.flow.is_empty() || i < 0 || j < 0 || i >= RIVER as i32 || j >= RIVER as i32 {
            return Vector2::new(0.3, 0.2);
        }
        let f = self.flow[j as usize * RIVER + i as usize];
        Vector2::new(f[0], f[1]) * 1.1
    }
    fn free(&self, t: &NativeTerrain, x: f32, z: f32, flat: f32, room: f32, stone: bool) -> Option<f32> {
        if x.abs() > 960.0 || z.abs() > 960.0 || !stone && t.rock_at(x, z) > 60 {
            return None;
        }
        let y = t.bed(x, z);
        if y < self.shore + 0.18 {
            return None;
        }
        let up = t.bed_normal(x, z).y;
        if up < flat || stone && up < 0.95 && t.rock_at(x, z) > 60 {
            return None;
        }
        let r = (room / 2.0).ceil() as i32;
        let (i, j) = (((x + HALF) * 0.5) as i32, ((z + HALF) * 0.5) as i32);
        for b in j - r..=j + r {
            for a in i - r..=i + r {
                if a >= 0
                    && b >= 0
                    && a < TILES as i32
                    && b < TILES as i32
                    && self.built[(b * TILES as i32 + a) as usize]
                {
                    return None;
                }
            }
        }
        if self.clear.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 + room).powi(2)) {
            return None;
        }
        if self.within(x, z, room) {
            return None;
        }
        Some(y)
    }
    /// Within the walls of a keep that stands, or nearer to them than `room`.
    fn within(&self, x: f32, z: f32, room: f32) -> bool {
        self.bare.iter().any(|c| (x - c.0).abs() < c.2 + room && (z - c.1).abs() < c.2 + room)
    }
}
/// How flat the land is, 1 for level ground.
fn up(h: &[f32], x: f32, z: f32) -> f32 {
    let at = |x: f32, z: f32| crate::terrain::level(h, x, z);
    3.0 / ((at(x - 1.5, z) - at(x + 1.5, z)).powi(2) + 9.0 + (at(x, z - 1.5) - at(x, z + 1.5)).powi(2)).sqrt()
}
fn put(v: &mut Vec<f32>, m: (f32, f32), p: Vector3, turn: f32, s: f32, tall: f32) {
    let (a, b) = turn.sin_cos();
    v.extend([b * s, 0.0, a * s, p.x - m.0, 0.0, s * tall, 0.0, p.y, -a * s, 0.0, b * s, p.z - m.1]);
}

#[godot_api]
impl NativeGarden {
    /// clear: flat [x, z, radius] where nothing may grow. fields: the same for the meadows where manna falls: flowers, no trees. water: share of the land that lies under it.
    #[func]
    fn setup(
        &mut self,
        land: Gd<NativeTerrain>,
        seed: i64,
        clear: PackedFloat32Array,
        fields: PackedFloat32Array,
        water: f32,
    ) {
        let three = |a: PackedFloat32Array| a.as_slice().chunks(3).map(|c| (c[0], c[1], c[2])).collect::<Vec<_>>();
        self.seed = seed;
        self.clear = three(clear);
        self.fields = three(fields);
        self.bare.clear();
        self.life = vec![1.0; W * W];
        self.shown = vec![1.0; W * W];
        self.hit = vec![false; 64 * 64];
        self.built = vec![false; TILES * TILES];
        self.level = water_level(&land.bind(), water);
        self.shore = self.level;
        self.land = Some(land);
        self.open.clear();
    }
    /// Only what lies around `mid` decides how high the water stands. For scenes that are staged in one place.
    #[func]
    fn pool(&mut self, mid: Vector2, reach: f32, water: f32) {
        let Some(l) = &self.land else { return };
        let t = l.bind();
        let mut hs: Vec<f32> = (0..1600)
            .map(|i| {
                let (a, r) = (i as f32 * 2.39996, (i as f32 / 1600.0).sqrt() * reach);
                t.bed(mid.x + a.cos() * r, mid.y + a.sin() * r)
            })
            .collect();
        hs.sort_by(f32::total_cmp);
        let y = if water <= 0.0 { -999.0 } else { hs[(1600.0 * water) as usize] };
        drop(t);
        self.level = y;
        self.shore = y;
    }
    /// The ground is another than it was, or walls came or went: flat [x, z, half a side] of the squares in which nothing grows. `room` looks at
    /// the whole land anew after this.
    #[func]
    fn relaid(&mut self, bare: PackedFloat32Array) {
        self.bare = bare.as_slice().chunks(3).map(|c| (c[0], c[1], c[2])).collect();
        self.open.clear();
    }
    /// Tiles with something built on them: flat [x, z, side] in tiles, counted from the middle of the world.
    #[func]
    fn build(&mut self, at: PackedInt32Array) {
        self.built.iter_mut().for_each(|b| *b = false);
        let h = TILES as i32 / 2;
        for c in at.as_slice().chunks(3) {
            for j in c[1]..c[1] + c[2] {
                for i in c[0]..c[0] + c[2] {
                    let (a, b) = (i + h, j + h);
                    if a >= 0 && b >= 0 && a < TILES as i32 && b < TILES as i32 {
                        self.built[(b * TILES as i32 + a) as usize] = true;
                    }
                }
            }
        }
    }
    /// The same for what came and went since: flat [x, z, side, 1 or 0], in the order in which it happened.
    #[func]
    fn rebuild(&mut self, at: PackedInt32Array) {
        let h = TILES as i32 / 2;
        for c in at.as_slice().chunks(4) {
            for j in c[1]..c[1] + c[2] {
                for i in c[0]..c[0] + c[2] {
                    let (a, b) = (i + h, j + h);
                    if a >= 0 && b >= 0 && a < TILES as i32 && b < TILES as i32 {
                        let k = (b * TILES as i32 + a) as usize;
                        self.built[k] = c[3] != 0;
                        if !self.open.is_empty() {
                            self.room[k] = if self.open[k] && !self.built[k] { self.trod[k] } else { 0 };
                        }
                    }
                }
            }
        }
    }
    /// 1024 x 1024 R8, 2 m each: where the graphics card may plant grass. 0: rock, a slope, a building, a place kept clear. Less than 255: trodden down.
    /// Paths are looked at again in piece `piece` of `of` only, buildings everywhere.
    #[func]
    fn room(&mut self, paths: Option<Gd<NativeTraffic>>, piece: i64, of: i64) {
        let Some(l) = &self.land else { return };
        let t = l.bind();
        let mid = |k: usize| ((k % TILES) as f32 * 2.0 + 1.0 - HALF, (k / TILES) as f32 * 2.0 + 1.0 - HALF);
        if self.open.is_empty() {
            // the land changes only under a keep, see `relaid`
            let (clear, h, rock) = (&self.clear, &t.h, &t.rock);
            let bare = &self.bare;
            self.open = (0..TILES * TILES)
                .into_par_iter()
                .map(|k| {
                    let (x, z) = mid(k);
                    x.abs() < 960.0
                        && z.abs() < 960.0
                        && up(h, x, z) >= 0.78
                        && (up(h, x, z) >= 0.95
                            || rock[((z + HALF) / STEP + 0.5) as usize * N + ((x + HALF) / STEP + 0.5) as usize] <= 60)
                        && !clear.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < c.2 * c.2)
                        && !bare.iter().any(|c| (x - c.0).abs() < c.2 && (z - c.1).abs() < c.2)
                })
                .collect();
            self.trod = vec![255; TILES * TILES];
            self.room = vec![0; TILES * TILES];
        }
        let of = of.max(1) as usize;
        let piece = (piece.max(0) as usize).min(of - 1);
        let (a, b) = (TILES * piece / of * TILES, TILES * (piece + 1) / of * TILES);
        if let Some(p) = paths {
            let p = p.bind();
            for k in a..b {
                if self.open[k] {
                    let (x, z) = mid(k);
                    self.trod[k] = (255.0 * (1.0 - 0.9 * smooth(0.25, 0.8, p.worn(x, z)))) as u8;
                }
            }
        }
        for k in a..b {
            self.room[k] = if self.open[k] && !self.built[k] { self.trod[k] } else { 0 };
        }
    }
    #[func]
    fn room_bytes(&self) -> PackedByteArray {
        PackedByteArray::from(&self.room[..])
    }
    /// Life goes after that of the land, by `part` at most, in one go or in pieces 0, 1 .. of - 1. The last one answers whether anything looks different now, `touched` knows where.
    #[func]
    fn follow(
        &mut self,
        land: Gd<NativeLand>,
        #[opt(default = 1.0)] part: f32,
        #[opt(default = 0)] piece: i64,
        #[opt(default = 1)] of: i64,
    ) -> bool {
        let of = of.max(1) as usize;
        let piece = (piece.max(0) as usize).min(of - 1);
        let l = land.bind();
        if !l.known() || self.life.len() != W * W {
            return false;
        }
        for k in W * W * piece / of..W * W * (piece + 1) / of {
            let v = &mut self.life[k];
            *v += (l.life[k] - *v).clamp(-part, part);
        }
        piece + 1 == of && self.changed()
    }
    /// The planted fields on land that has changed. sides: how large the fields of each layer are.
    #[func]
    fn stale(&self, sides: PackedFloat32Array) -> Array<Vector3i> {
        let s = sides.as_slice();
        self.up
            .iter()
            .filter(|k| s.get(k[0] as usize).is_some_and(|&side| self.touched(k[1], k[2], side)))
            .map(|k| Vector3i::new(k[0], k[1], k[2]))
            .collect()
    }
    /// The same from a list instead of a game: flat [x, z, reach, border] of land that is used up.
    #[func]
    fn waste(&mut self, at: PackedFloat32Array) {
        let q: Vec<[f32; 4]> = at.as_slice().chunks(4).map(|c| [c[0], c[1], c[2], c[3]]).collect();
        self.life.par_iter_mut().enumerate().for_each(|(k, v)| {
            let (x, z) = (((k % W) as f32 + 0.5) * CELL - HALF, ((k / W) as f32 + 0.5) * CELL - HALF);
            *v = q
                .iter()
                .map(|c| smooth(-0.5, 0.8, (((x - c[0]).powi(2) + (z - c[1]).powi(2)).sqrt() - c[2]) / c[3]))
                .fold(1.0, f32::min);
        });
        self.changed();
    }
    fn changed(&mut self) -> bool {
        self.hit.fill(false);
        let mut any = false;
        for k in 0..W * W {
            if (self.life[k] - self.shown[k]).abs() > 0.055 {
                self.shown[k] = self.life[k];
                any = true;
                self.hit[(k / W / 4) * 64 + (k % W) / 4] = true;
            }
        }
        any
    }
    /// Which fields belong on screen, seen from `c`. layers: flat [side, reach], a reach below zero leaves the layer out. Returns what has
    /// to go and what is missing, the most urgent last. `forget` first when everything is to be planted anew.
    #[func]
    fn look(&mut self, c: Vector3, layers: PackedFloat32Array, first: i64) -> VarArray {
        let mut keep = FxHashSet::default();
        let mut want: Vec<(f32, [i32; 3])> = vec![];
        for (l, q) in layers.as_slice().chunks(2).enumerate() {
            let (s, r) = (q[0], q[1]);
            if r < 0.0 {
                continue;
            }
            let n = (r / s).ceil() as i32 + 1;
            let (x, z) = ((c.x / s).floor() as i32, (c.z / s).floor() as i32);
            for j in z - n..=z + n {
                for i in x - n..=x + n {
                    let d =
                        (((i as f32 + 0.5) * s - c.x).powi(2) + ((j as f32 + 0.5) * s - c.z).powi(2)).sqrt() - s * 0.75;
                    if d > r + 6.0 {
                        continue;
                    }
                    let k = [l as i32, i, j];
                    keep.insert(k);
                    if !self.up.contains(&k) {
                        want.push((d - if l as i64 >= first { 400.0 } else { 0.0 }, k));
                    }
                }
            }
        }
        want.sort_by(|a, b| b.0.total_cmp(&a.0));
        let all = |v: Vec<[i32; 3]>| Array::from_iter(v.into_iter().map(|k| Vector3i::new(k[0], k[1], k[2])));
        let gone: Vec<_> = self.up.iter().filter(|k| !keep.contains(*k)).copied().collect();
        for k in &gone {
            self.up.remove(k);
            self.steps.remove(k);
        }
        let mut r = VarArray::new();
        r.push(&all(gone).to_variant());
        r.push(&all(want.into_iter().map(|w| w.1).collect()).to_variant());
        r
    }
    #[func]
    fn planted(&mut self, k: Vector3i) {
        self.up.insert([k.x, k.y, k.z]);
        self.steps.remove(&[k.x, k.y, k.z]);
    }
    #[func]
    fn forget(&mut self) {
        self.up.clear();
        self.steps.clear();
    }
    /// Which mesh (see levels.rs) each planted field of trees is drawn with, seen from `c`: what changed, flat [layer, i, j, step]. layers: flat [side, metres from
    /// `c` within which nothing of the layer shows], a side of 0 for those without. from: where each step begins. Never plainer than the nearest tree allows, and 3 m to spare, for a camera that moves on.
    #[func]
    fn step(&mut self, c: Vector3, layers: PackedFloat32Array, from: PackedFloat32Array) -> PackedInt32Array {
        let mut r = vec![];
        let Some(land) = &self.land else { return PackedInt32Array::new() };
        let t = land.bind();
        let q = layers.as_slice();
        for k in &self.up {
            let l = k[0] as usize * 2;
            if l + 1 >= q.len() || q[l] <= 0.0 {
                continue;
            }
            let s = q[l];
            let (x, z) = (k[1] as f32 * s, k[2] as f32 * s);
            let e = self.steps.entry(*k).or_insert_with(|| {
                (
                    (0..25)
                        .map(|i| t.bed(x + (i % 5) as f32 * 0.25 * s, z + (i / 5) as f32 * 0.25 * s))
                        .fold(f32::MIN, f32::max)
                        + s * 0.1,
                    -1,
                )
            });
            let d = Vector3::new(
                (x - c.x).max(c.x - x - s).max(0.0),
                (c.y - e.0).max(0.0),
                (z - c.z).max(c.z - z - s).max(0.0),
            )
            .length()
            .max(q[l + 1])
                - 3.0;
            let step = from.as_slice().iter().rposition(|&f| d >= f).unwrap_or(0) as i32;
            if step != e.1 {
                e.1 = step;
                r.extend([k[0], k[1], k[2], step]);
            }
        }
        PackedInt32Array::from(r)
    }
    /// Does the field (i, j) of this side lie on land that `follow` changed?
    #[func]
    fn touched(&self, i: i32, j: i32, side: f32) -> bool {
        let at = |v: f32| ((v + HALF) / 32.0).clamp(0.0, 63.0) as usize;
        let (x, z) = (i as f32 * side, j as f32 * side);
        (at(z)..=at(z + side - 0.1)).any(|b| (at(x)..=at(x + side - 0.1)).any(|a| self.hit[b * 64 + a]))
    }
    /// 512 x 512 RGBA8: where the water runs (0.5 is still), how deep it is, 4 m at most, and whether it would freeze, see ice.rs.
    #[func]
    fn flow_bytes(&mut self) -> PackedByteArray {
        self.stream();
        let Some(l) = &self.land else { return PackedByteArray::new() };
        let t = l.bind();
        let still = &t.ice.texels;
        PackedByteArray::from(
            self.flow
                .iter()
                .enumerate()
                .flat_map(|(k, f)| {
                    [
                        ((f[0] * 0.5 + 0.5) * 255.0) as u8,
                        ((f[1] * 0.5 + 0.5) * 255.0) as u8,
                        ((f[2] / 4.0).clamp(0.0, 1.0) * 255.0) as u8,
                        still.get(k).copied().unwrap_or(0),
                    ]
                })
                .collect::<Vec<_>>(),
        )
    }
    /// 256 x 256 R8, for the ground and the water.
    #[func]
    fn map_bytes(&self) -> PackedByteArray {
        PackedByteArray::from(self.life.iter().map(|v| (v * 255.0) as u8).collect::<Vec<_>>())
    }
    #[func]
    fn part(&mut self, a: Vector2, b: Vector2, wide: f32) {
        self.road = if wide > 0.0 { Some((a, b, wide)) } else { None };
    }
    #[func]
    fn stream_at(&self, p: Vector2) -> Vector2 {
        self.current(p.x, p.y)
    }
    #[func]
    pub fn life_at(&self, p: Vector2) -> f32 {
        sample(&self.life, p.x, p.y)
    }
    /// Everything that stands in one field. layer 3: flowers. 4: trees with every leaf. 5: the same trees from far away, in larger fields. Grass is planted by shaders/grass.gdshader. Returns [kind, 3x4 matrices for a MultiMesh, ...], measured from the middle of the field.
    #[func]
    #[allow(clippy::approx_constant)] // 6.2832, not TAU: worlds are made from these bits on every machine
    fn field(&self, layer: i64, i: i64, j: i64, side: f32, thin: f32, paths: Option<Gd<NativeTraffic>>) -> VarArray {
        let mut out: [Vec<f32>; KINDS] = Default::default();
        let mut r = VarArray::new();
        let Some(l) = &self.land else { return r };
        let t = l.bind();
        let t = &*t;
        let p = paths.as_ref().map(|p| p.bind());
        let mid = ((i as f32 + 0.5) * side, (j as f32 + 0.5) * side);
        if mid.0.abs() > 1000.0 || mid.1.abs() > 1000.0 {
            return r;
        }
        let gap = if layer == 3 { 1.05 } else { 9.0 };
        let n = (side / gap).round() as i64;
        let gap = side / n as f32;
        let walked = |x: f32, z: f32| p.as_ref().map_or(0.0, |p| p.worn(x, z));
        for b in 0..n {
            for a in 0..n {
                let mut d = Dice::at(self.seed + 31 * layer.min(4), i * n + a, j * n + b);
                let (u, v) = (d.roll(), d.roll());
                let (x, z) = (mid.0 - side * 0.5 + (a as f32 + u) * gap, mid.1 - side * 0.5 + (b as f32 + v) * gap);
                let (turn, size, pick, when, tall) =
                    (d.roll() * 6.2832, d.roll(), d.roll(), d.roll(), 0.8 + 0.4 * d.roll());
                if layer < 4 && d.roll() > thin {
                    continue;
                }
                let g = smooth(0.0, 0.22, sample(&self.life, x, z) - 0.30 - 0.45 * when);
                if layer < 4 && g < 0.06 {
                    continue;
                }
                match layer {
                    3 => {
                        let f = drift(x, z);
                        let lush =
                            self.fields.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 * 1.05).powi(2));
                        let more = if lush { 1.8 } else { 1.0 };
                        let k = if f > 0.70 && pick < 0.30 * more {
                            K::Lily
                        } else if f < -0.72 && pick < 0.28 * more {
                            K::White
                        } else if f.abs() < 0.13 && pick < 0.13 * more {
                            K::Sun
                        } else if pick < 0.010 * more {
                            K::Lily
                        } else {
                            continue;
                        };
                        if walked(x, z) > 0.5 {
                            continue;
                        }
                        let Some(y) = self.free(t, x, z, 0.80, 0.0, true) else { continue };
                        let s = (0.75 + 0.5 * size) * g;
                        let q = Vector3::new(x, y - 0.03, z);
                        put(&mut out[k as usize], mid, q, turn, s, tall);
                    }
                    _ => {
                        let wood =
                            (x * 0.0093 + 1.3).sin() * (z * 0.0081 - 0.4).sin() + 0.55 * (x * 0.024 - z * 0.019).sin();
                        if pick > smooth(-0.25, 1.15, wood) * 0.62 + 0.022 {
                            continue;
                        }
                        if self.fields.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 * 0.98).powi(2))
                            || walked(x, z) > 0.75
                        {
                            continue;
                        }
                        let Some(y) = self.free(t, x, z, 0.84, 4.0, false) else { continue };
                        let y = y - 0.05;
                        let alive = sample(&self.life, x, z) > 0.30 + 0.35 * when;
                        if !alive && size < 0.62 {
                            continue;
                        }
                        let s = 0.70 + 0.62 * size;
                        let q = Vector3::new(x, y, z);
                        let sort = (wood * 3.1 + (x * 0.05).sin() + u * 1.4).rem_euclid(3.0) as i32;
                        let (near, far, s) = if !alive {
                            (K::Dead, K::Dead, s * 1.05)
                        } else if sort == 0 {
                            (K::Cypress, K::CypressFar, s * 1.25)
                        } else if sort == 1 {
                            (K::Olive, K::OliveFar, s * 1.15)
                        } else {
                            (K::Pome, K::PomeFar, s * 1.15)
                        };
                        put(&mut out[if layer == 4 { near } else { far } as usize], mid, q, turn, s, tall);
                    }
                }
            }
        }
        for (k, v) in out.into_iter().enumerate() {
            if !v.is_empty() {
                r.push(&(k as i64).to_variant());
                r.push(&PackedFloat32Array::from(v).to_variant());
            }
        }
        r
    }
    /// Trunks that stand around here: (x, z, thickness).
    #[func]
    fn stand(&mut self, at: PackedVector3Array) {
        self.boles = at.to_vec();
    }
    /// Nobody walks through a tree. Where a body of this size ends up that steps to `p`: it slides round the trunk.
    #[func]
    fn round(&self, p: Vector2, size: f32) -> Vector2 {
        let mut p = p;
        for b in &self.boles {
            let d = p - Vector2::new(b.x, b.y);
            let r = b.z + size;
            let l = d.length();
            if l < r {
                p += if l > 1e-3 { d * ((r - l) / l) } else { Vector2::new(r, 0.0) };
            }
        }
        p
    }
    /// How far it is to water that shows, looking at most `reach` metres around, and where: (x, z, metres). Far away when there is none.
    #[func]
    fn shore(&self, p: Vector2, reach: f32) -> Vector3 {
        let mut best = Vector3::new(p.x, p.y, 9999.0);
        if self.flow.is_empty() {
            return best;
        }
        let n = (reach / 4.0) as i32;
        let (i, j) = (((p.x + HALF) / 4.0) as i32, ((p.y + HALF) / 4.0) as i32);
        for b in j - n..=j + n {
            for a in i - n..=i + n {
                if a < 0
                    || b < 0
                    || a >= RIVER as i32
                    || b >= RIVER as i32
                    || self.flow[b as usize * RIVER + a as usize][2] < 0.05
                {
                    continue;
                }
                let q = Vector2::new((a as f32 + 0.5) * 4.0 - HALF, (b as f32 + 0.5) * 4.0 - HALF);
                if self.land.as_ref().is_some_and(|l| l.bind().frozen(q.x, q.y)) {
                    continue;
                } /* ice does not babble */
                let d = q.distance_to(p);
                if d < best.z {
                    best = Vector3::new(q.x, q.y, d);
                }
            }
        }
        best
    }
}
