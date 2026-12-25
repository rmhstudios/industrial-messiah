//! What grows in Eden. One number per 8 m cell says how much life is left there, everything else follows from it: plants
//! stand in small fields around the camera, each at the same spot on every machine, and shrink one by one as life leaves.
use crate::noise::{smooth, Noise};
use crate::sand::NativeTraffic;
use crate::spice::NativeSpice;
use crate::terrain::{NativeTerrain, HALF, N, STEP};
use godot::prelude::*;
use rayon::prelude::*;

const W: usize = 256;
const CELL: f32 = 8.0;
const TILES: usize = 1024; // 2 m, the ones buildings stand on

/// What can stand somewhere. The order is that of `Garden.KIND`.
#[derive(Clone, Copy, PartialEq)]
enum K { Tuft, Blade, Lily, White, Sun, Dot, Olive, Cypress, Pome, Dead, OliveFar, CypressFar, PomeFar }
const KINDS: usize = 13;

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeGarden {
    land: Option<Gd<NativeTerrain>>, seed: i64, life: Vec<f32>, shown: Vec<f32>, built: Vec<bool>, flow: Vec<[f32; 3]>, clear: Vec<(f32, f32, f32)>, fields: Vec<(f32, f32, f32)>,
    #[var] pub level: f32,
    base: Base<RefCounted>,
}
struct Dice(u32);
impl Dice {
    fn at(seed: i64, x: i64, z: i64) -> Self { let mut h = (seed as u32).wrapping_mul(0x9e37_79b9) ^ (x as u32).wrapping_mul(0x27d4_eb2d) ^ (z as u32).wrapping_mul(0x1656_67b1); h = (h ^ (h >> 15)).wrapping_mul(0x85eb_ca77); Dice((h ^ (h >> 13)) | 1) }
    fn roll(&mut self) -> f32 { self.0 ^= self.0 << 13; self.0 ^= self.0 >> 17; self.0 ^= self.0 << 5; (self.0 >> 8) as f32 / 16_777_216.0 }
}
/// Waves that never line up: where one kind of flower ends and the next begins.
fn drift(x: f32, z: f32) -> f32 { (x * 0.11).sin() * (z * 0.13 + 1.0).sin() + (x * 0.031 + z * 0.027).sin() }
fn sample(m: &[f32], x: f32, z: f32) -> f32 {
    let fx = ((x + HALF) / CELL - 0.5).clamp(0.0, W as f32 - 1.001); let fz = ((z + HALF) / CELL - 0.5).clamp(0.0, W as f32 - 1.001); let (i, j) = (fx as usize, fz as usize); let (a, b) = (fx - i as f32, fz - j as f32); let k = j * W + i;
    (m[k] * (1.0 - a) + m[k + 1] * a) * (1.0 - b) + (m[k + W] * (1.0 - a) + m[k + W + 1] * a) * b
}
const RIVER: usize = 512; // texels of 4 m
impl NativeGarden {
    /// Which way the water runs and how deep it is. It follows its banks: across the slope of the bed, and always more or less downstream.
    fn stream(&mut self) {
        let Some(l) = &self.land else { return }; let t = l.bind(); let ground = &t.h; let height = |x: f32, z: f32| { let fx = ((x + HALF) / STEP).clamp(0.0, N as f32 - 1.001); let fz = ((z + HALF) / STEP).clamp(0.0, N as f32 - 1.001); let (i, j) = (fx as usize, fz as usize); let (a, b) = (fx - i as f32, fz - j as f32); let k = j * N + i; (ground[k] * (1.0 - a) + ground[k + 1] * a) * (1.0 - b) + (ground[k + N] * (1.0 - a) + ground[k + N + 1] * a) * b }; let level = self.level; let size = 2.0 * HALF / RIVER as f32; let at = |i: usize| (i as f32 + 0.5) * size - HALF;
        if level < -900.0 { self.flow = vec![]; return; }
        let raw: Vec<[f32; 3]> = (0..RIVER * RIVER).into_par_iter().map(|k| {
            let (x, z) = (at(k % RIVER), at(k / RIVER)); let deep = level - height(x, z); if deep < -3.0 { return [0.0, 0.0, 0.0]; }
            // the way along which the bed changes least, seen from far enough to know both banks
            let (mut a, mut b, mut c) = (0.0, 0.0, 0.0); for r in [6.0, 14.0] { for i in 0..8 { let q = i as f32 * std::f32::consts::FRAC_PI_4; let (s, o) = q.sin_cos(); let (px, pz) = (x + o * r, z + s * r); let g = Vector2::new(height(px + 2.0, pz) - height(px - 2.0, pz), height(px, pz + 2.0) - height(px, pz - 2.0)); a += g.x * g.x; b += g.x * g.y; c += g.y * g.y; } }
            let turn = 0.5 * (2.0 * b).atan2(a - c) + std::f32::consts::FRAC_PI_2; let sure = (((a - c).powi(2) + 4.0 * b * b).sqrt() / (a + c + 0.02)).min(1.0); let d = Vector2::new(turn.cos(), turn.sin()); let down = Vector2::new(0.83, 0.56); let along = d.dot(down); let d = (d * along.signum() * sure * smooth(0.0, 0.25, along.abs()) + down * (0.25 * (1.0 - sure))).limit_length(Some(1.0)); [d.x, d.y, deep]
        }).collect();
        self.flow = (0..RIVER * RIVER).into_par_iter().map(|k| { let (i, j) = ((k % RIVER) as i32, (k / RIVER) as i32); let (mut s, mut n) = (Vector2::ZERO, 0.001); for b in -2..=2 { for a in -2..=2 { let q = raw[((j + b).clamp(0, RIVER as i32 - 1) as usize) * RIVER + (i + a).clamp(0, RIVER as i32 - 1) as usize]; if q[2] > 0.0 { s += Vector2::new(q[0], q[1]); n += 1.0; } } } [s.x / n, s.y / n, raw[k][2]] }).collect();
    }
    /// Metres per second the water carries what floats on it.
    pub fn current(&self, x: f32, z: f32) -> Vector2 { let i = ((x + HALF) / 4.0) as i32; let j = ((z + HALF) / 4.0) as i32; if self.flow.is_empty() || i < 0 || j < 0 || i >= RIVER as i32 || j >= RIVER as i32 { return Vector2::new(0.3, 0.2); } let f = self.flow[j as usize * RIVER + i as usize]; Vector2::new(f[0], f[1]) * 1.1 }
    fn free(&self, t: &NativeTerrain, x: f32, z: f32, flat: f32, room: f32, stone: bool) -> Option<f32> {
        if x.abs() > 960.0 || z.abs() > 960.0 || !stone && t.rock_at(x, z) > 60 { return None; }
        let y = t.height(x, z); if y < self.level + 0.18 { return None; } let up = t.normal(x, z).y; if up < flat || stone && up < 0.95 && t.rock_at(x, z) > 60 { return None; }
        let r = (room / 2.0).ceil() as i32; let (i, j) = (((x + HALF) * 0.5) as i32, ((z + HALF) * 0.5) as i32);
        for b in j - r..=j + r { for a in i - r..=i + r { if a >= 0 && b >= 0 && a < TILES as i32 && b < TILES as i32 && self.built[(b * TILES as i32 + a) as usize] { return None; } } }
        if self.clear.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 + room).powi(2)) { return None; }
        Some(y)
    }
}
fn put(v: &mut Vec<f32>, m: (f32, f32), p: Vector3, turn: f32, s: f32, tall: f32) { let (a, b) = turn.sin_cos(); v.extend([b * s, 0.0, a * s, p.x - m.0, 0.0, s * tall, 0.0, p.y, -a * s, 0.0, b * s, p.z - m.1]); }

#[godot_api]
impl NativeGarden {
    /// clear: flat [x, z, radius] where nothing may grow. fields: the same for the meadows where manna falls: flowers, no trees. water: share of the land that lies under it.
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>, seed: i64, clear: PackedFloat32Array, fields: PackedFloat32Array, water: f32) {
        let three = |a: PackedFloat32Array| a.as_slice().chunks(3).map(|c| (c[0], c[1], c[2])).collect::<Vec<_>>(); self.seed = seed; self.clear = three(clear); self.fields = three(fields); self.life = vec![1.0; W * W]; self.shown = vec![1.0; W * W]; self.built = vec![false; TILES * TILES];
        { let t = land.bind(); let mut hs: Vec<f32> = (0..N * N).step_by(7).filter(|&k| { let (x, z) = ((k % N) as f32 * STEP - HALF, (k / N) as f32 * STEP - HALF); x.abs() < 900.0 && z.abs() < 900.0 && t.rock[k] < 40 }).map(|k| t.h[k]).collect(); hs.sort_by(f32::total_cmp); self.level = if water <= 0.0 { -999.0 } else { hs[((hs.len() - 1) as f32 * water) as usize] }; }
        self.land = Some(land);
    }
    /// Only what lies around `mid` decides how high the water stands. For scenes that are staged in one place.
    #[func]
    fn pool(&mut self, mid: Vector2, reach: f32, water: f32) {
        let Some(l) = &self.land else { return }; let t = l.bind(); let mut hs: Vec<f32> = (0..1600).map(|i| { let (a, r) = (i as f32 * 2.39996, (i as f32 / 1600.0).sqrt() * reach); t.height(mid.x + a.cos() * r, mid.y + a.sin() * r) }).collect(); hs.sort_by(f32::total_cmp); let y = if water <= 0.0 { -999.0 } else { hs[(1600.0 * water) as usize] }; drop(t); self.level = y;
    }
    /// Tiles with something built on them: flat [x, z, side] in tiles, counted from the middle of the world.
    #[func]
    fn build(&mut self, at: PackedInt32Array) {
        self.built.iter_mut().for_each(|b| *b = false); let h = TILES as i32 / 2;
        for c in at.as_slice().chunks(3) { for j in c[1]..c[1] + c[2] { for i in c[0]..c[0] + c[2] { let (a, b) = (i + h, j + h); if a >= 0 && b >= 0 && a < TILES as i32 && b < TILES as i32 { self.built[(b * TILES as i32 + a) as usize] = true; } } } }
    }
    /// Life moves towards what is left of it. spent: share of the garden's manna that was ever taken. heat: flat [x, z, reach, strength] of everything that smokes.
    /// Returns the cells of 32 m (numbered row by row, 64 to a row) that look different now.
    #[func]
    fn tend(&mut self, manna: Gd<NativeSpice>, spent: f32, heat: PackedFloat32Array, part: f32) -> PackedInt32Array {
        let left: Vec<Option<f32>> = { let m = manna.bind(); (0..W * W).map(|k| m.ratio(k)).collect() }; let n = Noise::new(self.seed as i32 + 411, 0.0062, 3); let hot: Vec<[f32; 4]> = heat.as_slice().chunks(4).map(|c| [c[0], c[1], c[2], c[3]]).collect(); let s = spent.clamp(0.0, 1.0).powf(0.7);
        self.life.par_iter_mut().enumerate().for_each(|(k, v)| {
            let (x, z) = (((k % W) as f32 + 0.5) * CELL - HALF, ((k / W) as f32 + 0.5) * CELL - HALF); let mut to = smooth(-0.55, 0.05, n.at(x, z) + 0.62 - s * 1.05);
            if let Some(r) = left[k] { to = to.min(0.10 + 0.90 * smooth(0.0, 0.65, r)); }
            for h in &hot { let d = ((x - h[0]).powi(2) + (z - h[1]).powi(2)).sqrt(); if d < h[2] { to *= 1.0 - h[3] * smooth(h[2], h[2] * 0.35, d); } }
            *v += (to - *v).clamp(-part, part);
        });
        self.changed()
    }
    /// The same from a list instead of a game: flat [x, z, reach, border] of land that is used up.
    #[func]
    fn waste(&mut self, at: PackedFloat32Array) {
        let q: Vec<[f32; 4]> = at.as_slice().chunks(4).map(|c| [c[0], c[1], c[2], c[3]]).collect();
        self.life.par_iter_mut().enumerate().for_each(|(k, v)| { let (x, z) = (((k % W) as f32 + 0.5) * CELL - HALF, ((k / W) as f32 + 0.5) * CELL - HALF); *v = q.iter().map(|c| smooth(-0.5, 0.8, (((x - c[0]).powi(2) + (z - c[1]).powi(2)).sqrt() - c[2]) / c[3])).fold(1.0, f32::min); }); let _ = self.changed();
    }
    fn changed(&mut self) -> PackedInt32Array {
        let mut hit = vec![false; 64 * 64]; for k in 0..W * W { if (self.life[k] - self.shown[k]).abs() > 0.055 { self.shown[k] = self.life[k]; hit[(k / W / 4) * 64 + (k % W) / 4] = true; } }
        PackedInt32Array::from(hit.iter().enumerate().filter(|q| *q.1).map(|q| q.0 as i32).collect::<Vec<_>>())
    }
    /// 512 x 512 RGB8: where the water runs (0.5 is still) and how deep it is, 4 m at most.
    #[func] fn flow_bytes(&mut self) -> PackedByteArray { self.stream(); PackedByteArray::from(self.flow.iter().flat_map(|f| [(f[0] * 0.5 + 0.5) * 255.0, (f[1] * 0.5 + 0.5) * 255.0, (f[2] / 4.0).clamp(0.0, 1.0) * 255.0]).map(|v| v as u8).collect::<Vec<_>>()) }
    /// 256 x 256 R8, for the ground and the water.
    #[func] fn map_bytes(&self) -> PackedByteArray { PackedByteArray::from(self.life.iter().map(|v| (v * 255.0) as u8).collect::<Vec<_>>()) }
    #[func] fn stream_at(&self, p: Vector2) -> Vector2 { self.current(p.x, p.y) }
    #[func] pub fn life_at(&self, p: Vector2) -> f32 { sample(&self.life, p.x, p.y) }
    /// Everything that stands in one field. layer 0: thick grass right here. 1: grass. 2: grass far away. 3: flowers. 4: trees with every leaf. 5: the same trees from far away, in larger fields. Returns [kind, 3x4 matrices for a MultiMesh, ...], measured from the middle of the field.
    #[func]
    fn field(&self, layer: i64, i: i64, j: i64, side: f32, thin: f32, paths: Option<Gd<NativeTraffic>>) -> VarArray {
        let mut out: [Vec<f32>; KINDS] = Default::default(); let mut r = VarArray::new(); let Some(l) = &self.land else { return r }; let t = l.bind(); let t = &*t; let p = paths.as_ref().map(|p| p.bind());
        let mid = ((i as f32 + 0.5) * side, (j as f32 + 0.5) * side); if mid.0.abs() > 1000.0 || mid.1.abs() > 1000.0 { return r; }
        let gap = [0.62, 0.80, 1.70, 1.05, 9.0, 9.0][layer as usize]; let n = (side / gap).round() as i64; let gap = side / n as f32; let walked = |x: f32, z: f32| p.as_ref().map_or(0.0, |p| p.worn(x, z));
        for b in 0..n { for a in 0..n {
            let mut d = Dice::at(self.seed + 31 * layer.min(4), i * n + a, j * n + b); let (u, v) = (d.roll(), d.roll()); let (x, z) = (mid.0 - side * 0.5 + (a as f32 + u) * gap, mid.1 - side * 0.5 + (b as f32 + v) * gap); let (turn, size, pick, when, tall) = (d.roll() * 6.2832, d.roll(), d.roll(), d.roll(), 0.8 + 0.4 * d.roll());
            if layer < 4 && d.roll() > thin { continue; }
            let g = smooth(0.0, 0.22, sample(&self.life, x, z) - 0.30 - 0.45 * when); if layer < 4 && g < 0.06 { continue; }
            match layer {
                0..=2 => { let g = g * (1.0 - 0.9 * smooth(0.25, 0.8, walked(x, z))); if g < 0.12 { continue; } let Some(y) = self.free(t, x, z, 0.78, 0.0, true) else { continue };
                    let bed = 0.75 + 0.35 * drift(x * 1.7 + 40.0, z * 1.7); let s = (0.62 + 0.42 * size) * g * bed.clamp(0.55, 1.15) * [0.62, 0.66, 1.12][layer as usize]; put(&mut out[if layer == 0 { K::Tuft } else { K::Blade } as usize], mid, Vector3::new(x, y - 0.03, z), turn, s, tall); }
                3 => { let f = drift(x, z); let lush = self.fields.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 * 1.05).powi(2)); let more = if lush { 1.8 } else { 1.0 };
                    let k = if f > 0.70 && pick < 0.30 * more { K::Lily } else if f < -0.72 && pick < 0.28 * more { K::White } else if f.abs() < 0.13 && pick < 0.13 * more { K::Sun } else if pick < 0.010 * more { K::Lily } else { continue };
                    if walked(x, z) > 0.5 { continue; } let Some(y) = self.free(t, x, z, 0.80, 0.0, true) else { continue }; let s = (0.75 + 0.5 * size) * g; let q = Vector3::new(x, y - 0.03, z); put(&mut out[k as usize], mid, q, turn, s, tall); put(&mut out[K::Dot as usize], mid, q, turn, s * if k == K::Sun { 1.7 } else { 1.0 }, tall); }
                _ => { let wood = (x * 0.0093 + 1.3).sin() * (z * 0.0081 - 0.4).sin() + 0.55 * (x * 0.024 - z * 0.019).sin(); if pick > smooth(-0.25, 1.15, wood) * 0.62 + 0.022 { continue; }
                    if self.fields.iter().any(|c| (x - c.0).powi(2) + (z - c.1).powi(2) < (c.2 * 0.98).powi(2)) || walked(x, z) > 0.75 { continue; } let Some(y) = self.free(t, x, z, 0.84, 4.0, false) else { continue }; let y = y - 0.05;
                    let alive = sample(&self.life, x, z) > 0.30 + 0.35 * when; if !alive && size < 0.62 { continue; } let s = 0.70 + 0.62 * size; let q = Vector3::new(x, y, z); let sort = (wood * 3.1 + (x * 0.05).sin() + u * 1.4).rem_euclid(3.0) as i32;
                    let (near, far, s) = if !alive { (K::Dead, K::Dead, s * 1.05) } else if sort == 0 { (K::Cypress, K::CypressFar, s * 1.25) } else if sort == 1 { (K::Olive, K::OliveFar, s * 1.15) } else { (K::Pome, K::PomeFar, s * 1.15) };
                    put(&mut out[if layer == 4 { near } else { far } as usize], mid, q, turn, s, tall); }
            }
        } }
        for (k, v) in out.into_iter().enumerate() { if !v.is_empty() { r.push(&(k as i64).to_variant()); r.push(&PackedFloat32Array::from(v).to_variant()); } } r
    }
    /// Trunks near a spot, as (x, z, thickness): nobody walks through a tree.
    #[func]
    fn trunks(&self, p: Vector2, reach: f32) -> PackedVector3Array {
        let mut r = vec![]; let side = 64.0; for j in ((p.y - reach) / side).floor() as i64..=((p.y + reach) / side).floor() as i64 { for i in ((p.x - reach) / side).floor() as i64..=((p.x + reach) / side).floor() as i64 {
            let f = self.field(4, i, j, side, 1.0, None); let mid = ((i as f32 + 0.5) * side, (j as f32 + 0.5) * side); let mut k = 0; while k + 1 < f.len() { let kind: i64 = f.at(k).to(); if kind < K::OliveFar as i64 { let v: PackedFloat32Array = f.at(k + 1).to(); for m in v.as_slice().chunks(12) { let (x, z) = (m[3] + mid.0, m[11] + mid.1); if (x - p.x).abs() < reach && (z - p.y).abs() < reach { r.push(Vector3::new(x, z, 0.34 * m[5])); } } } k += 2; }
        } } PackedVector3Array::from(r)
    }
}
