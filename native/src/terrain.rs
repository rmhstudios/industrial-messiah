//! Planet surface: 2049 x 2049 heights at 2 m. Same seed, same planet, on every machine.
use crate::caverns::{self, Caverns};
use crate::net::Net;
use crate::clouds::{self, Clouds};
use crate::ice::Ice;
use crate::noise::{lerp, smooth, Noise};
use godot::classes::mesh::ArrayType;
use godot::prelude::*;
use rayon::prelude::*;

pub const N: usize = 2049;
pub const STEP: f32 = 2.0;
pub const HALF: f32 = 2048.0;
/// Half the side of the settled square in the middle, where people build, manna lies, beasts graze and land lives and withers. Beyond it the land is wild.
pub const INNER: f32 = 1024.0;
/// Behind the planet's heights lie those of the caverns, and here begin those of the clouds.
const LOFT: usize = N * N + caverns::SIDE * caverns::SIDE;

struct Erg { c: (f32, f32), r: f32, out: (f32, f32) }
impl Erg { fn all(a: &PackedFloat32Array) -> Vec<Erg> { a.as_slice().chunks(5).map(|c| Erg { c: (c[0], c[1]), r: c[2], out: (c[3], c[4]) }).collect() } }

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTerrain {
    pub seed: i64,
    pub h: Vec<f32>,
    pub rock: std::sync::Arc<Vec<u8>>, // nothing ever changes it, so copies share it
    was: Vec<(usize, f32)>,            // what `level_square` has overwritten, the last at the end
    pub deep: Caverns,
    pub clouds: Clouds,
    pub ice: Ice,
    on: bool,          // it is frozen: what is still bears
    pub froze: u32,    // counts up whenever that changes, see water.rs
    ahead: Option<std::thread::JoinHandle<Land>>,
    base: Base<RefCounted>,
}
type Land = (Vec<f32>, Vec<u8>, Ice);

fn dist(ax: f32, ay: f32, b: (f32, f32)) -> f32 { ((ax - b.0).powi(2) + (ay - b.1).powi(2)).sqrt() }

/// Which point of the land comes before a place, and how far beyond it that is, kept `lo` and `hi` points away from both ends. Counted from the
/// border of the settled square: a sum with `HALF` has a bit less, and nobody there is to stand anywhere else than before the land grew.
fn cell(v: f32, lo: f32, hi: f32) -> (usize, f32) {
    const O: i32 = ((HALF - INNER) / STEP) as i32; let f = ((v + INNER) / STEP).clamp(lo - O as f32, (N as i32 - O) as f32 - hi); let i = f as i32; let i = i - (i as f32 > f) as i32; ((i + O) as usize, f - i as f32)
}
pub fn level(h: &[f32], x: f32, z: f32) -> f32 {
    if caverns::below(x) { return caverns::level(&h[N * N..], caverns::X0, x, z); }
    if clouds::above(x) { return caverns::level(&h[LOFT..], clouds::X0, x, z); }
    let ((i, a), (j, b)) = (cell(x, 0.0, 1.001), cell(z, 0.0, 1.001)); let k = j * N + i;
    lerp(lerp(h[k], h[k + 1], a), lerp(h[k + N], h[k + N + 1], a), b)
}
/// The same land drawn round: a surface without the edges the cells of 2 m have. (height, slope along x, slope along z), which belong together, so
/// whoever is led along it by its slope stays on it.
pub fn round(h: &[f32], x: f32, z: f32) -> (f32, f32, f32) {
    if caverns::below(x) { return caverns::round(&h[N * N..], caverns::X0, x, z); }
    if clouds::above(x) { return caverns::round(&h[LOFT..], clouds::X0, x, z); }
    let part = |v: f32| { let (i, t) = cell(v, 1.0, 2.0); let (i, t) = if t >= 0.5 && i < N - 2 { (i + 1, t - 1.0) } else { (i, t) }; (i, [0.5 * (0.5 - t).powi(2), 0.75 - t * t, 0.5 * (0.5 + t).powi(2)], [(t - 0.5) / STEP, -2.0 * t / STEP, (t + 0.5) / STEP]) };
    let ((i, a, da), (j, b, db)) = (part(x), part(z)); let mut r = (0.0, 0.0, 0.0);
    for v in 0..3 { for u in 0..3 { let y = h[(j + v - 1) * N + i + u - 1]; r.0 += y * a[u] * b[v]; r.1 += y * da[u] * b[v]; r.2 += y * a[u] * db[v]; } } r
}
const WIND: (f32, f32) = (0.86, 0.51);   // the way the big dunes face
fn hollow(h: &[f32], i: i64, j: i64) -> f32 {
    let lim = N as i64 - 1; let at = |i: i64, j: i64| h[(j.clamp(0, lim) * N as i64 + i.clamp(0, lim)) as usize]; (at(i - 3, j) + at(i + 3, j) + at(i, j - 3) + at(i, j + 3)) * 0.25 - at(i, j)
}
/// 0..1: the floor between dunes where dried mud and gravel show. Level ground, in patches as big as a field.
fn bare(h: &[f32], seed: i64, i: i64, j: i64) -> f32 {
    // most of the land has none: it leaves as soon as that is sure, noise never goes beyond 1.05
    let (x, z) = (i as f32 * STEP - HALF, j as f32 * STEP - HALF); let s = (seed as i32).wrapping_mul(31); let n = Noise::new(s + 91, 0.0042, 2).at(x, z); let low = hollow(h, i, j).clamp(-0.4, 0.5) * 0.35; if n + 0.106 + low <= 0.12 { return 0.0; }
    let e = 3.0; let (gx, gz) = ((level(h, x + e, z) - level(h, x - e, z)) / (2.0 * e), (level(h, x, z + e) - level(h, x, z - e)) / (2.0 * e)); let steep = (gx * gx + gz * gz).sqrt() * 1.25; if n + 0.106 + low - steep <= 0.12 { return 0.0; }
    smooth(0.12, 0.40, n + Noise::new(s + 92, 0.05, 2).at(x, z) * 0.10 + low - steep)
}
/// Small random numbers that belong to a place.
struct Dice(u32);
impl Dice {
    fn at(seed: i64, x: i64, z: i64) -> Self { let mut h = (seed as u32).wrapping_mul(0x9e37_79b9) ^ (x as u32).wrapping_mul(0x27d4_eb2d) ^ (z as u32).wrapping_mul(0x1656_67b1); h = (h ^ (h >> 15)).wrapping_mul(0x85eb_ca77); Dice((h ^ (h >> 13)) | 1) }
    fn roll(&mut self) -> f32 { self.0 ^= self.0 << 13; self.0 ^= self.0 >> 17; self.0 ^= self.0 << 5; (self.0 >> 8) as f32 / 16_777_216.0 }
}
pub fn half(v: f32) -> [u8; 2] {
    let b = v.to_bits(); let s = (b >> 16 & 0x8000) as u16; let e = (b >> 23 & 0xff) as i32 - 112; let m = b & 0x7f_ffff;
    (if e <= 0 { s } else { s | (((e as u32) << 10) + ((m + 0x1000) >> 13)).min(0x7bff) as u16 }).to_le_bytes()
}
type Chunk = (Vec<Vector3>, Vec<Vector3>, Vec<Color>);
fn chunk(h: &[f32], rock: &[u8], gx: i64, gz: i64, cells: i64, stride: i64) -> Chunk {
    let n = (cells + 3) as usize; let lim = N as i64 - 1;
    let mut v = Vec::with_capacity(n * n); let mut no = Vec::with_capacity(n * n); let mut co = Vec::with_capacity(n * n);
    let at = |i: i64, j: i64| h[(j.clamp(0, lim) * N as i64 + i.clamp(0, lim)) as usize];
    for j in 0..n as i64 { for i in 0..n as i64 {
        let (ci, cj) = ((i - 1).clamp(0, cells), (j - 1).clamp(0, cells)); let (g, k) = (gx + ci * stride, gz + cj * stride);
        let skirt = i == 0 || j == 0 || i == n as i64 - 1 || j == n as i64 - 1;
        // a neighbour in a coarser level may cut a cliff corner anywhere between its own points: the skirt hangs below all of them
        let low = if skirt { let mut m = at(g, k); for d in 1..=8 { m = m.min(at(g - d, k)).min(at(g + d, k)).min(at(g, k - d)).min(at(g, k + d)); } m - 1.5 * stride as f32 } else { at(g, k) };
        v.push(Vector3::new((ci * stride) as f32 * STEP, low, (cj * stride) as f32 * STEP));
        no.push(Vector3::new(at(g - 1, k) - at(g + 1, k), 2.0 * STEP, at(g, k - 1) - at(g, k + 1)).normalized());
        // concavity: hollows hold shadow and dust, crests catch light
        let l = 4; let cav = (at(g - l, k) + at(g + l, k) + at(g, k - l) + at(g, k + l)) * 0.25 - at(g, k);
        co.push(Color::from_rgba(rock[(k.clamp(0, lim) * N as i64 + g.clamp(0, lim)) as usize] as f32 / 255.0, (0.5 + cav * 0.16).clamp(0.0, 1.0), 0.0, 1.0));
    } }
    (v, no, co)
}

/// Shapes the ground of a named place outside the settled square: the last word on every point of a new planet. `y` is its height in metres and `rock` 0 to 1
/// how much of it is rock (above 0.43 nothing burrows or grows there), both as the plain land has them. What it returns takes their place. Called once for each
/// of the 4 million points on all cores, so whoever adds a place asks for the distance first and returns early. Same seed, same answer, on every machine.
/// It is asked beyond `INNER` only: old worlds stand inside. Water stands wherever the land lies below the level of the settled square's river. The sea is
/// dug before this, see sea.rs, so a place can close it or open it further.
fn region(_seed: i64, _x: f32, _z: f32, y: f32, rock: f32) -> (f32, f32) { (y, rock) }

fn ledges(h: f32, step: f32, k: f32) -> f32 { let u = h / step; lerp(h, (u.floor() + smooth(0.62, 0.98, u - u.floor())) * step, k) }
fn cliff(t: f32) -> f32 { 0.24 * smooth(0.0, 0.55, t) + 0.60 * smooth(0.42, 0.70, t) + 0.16 * smooth(0.66, 1.0, t) }
/// Water that is long gone cut gullies into every cliff.
fn gully(cut: &Noise, x: f32, z: f32) -> f32 { let g = 1.0 - cut.at(x, z).abs(); g * g * g * g }
/// The cliffs that shut in a land `half` metres from its middle to its edge: how much they raise it there, and how much of it is rock.
fn rim(seed: i64, x: f32, z: f32, half: f32) -> Option<(f32, f32)> {
    let edge = x.abs().max(z.abs()); if edge <= half - 134.0 { return None; } let s = (seed as i32).wrapping_mul(31); let (rk, cut) = (Noise::new(s + 5, 0.012, 4), Noise::new(s + 7, 0.017, 3));
    let wl = ((edge + rk.at(x, z) * 45.0 - gully(&cut, x, z) * 34.0 - (half - 96.0)) / 72.0).clamp(0.0, 1.0);
    let mut hh = 80.0 + 48.0 * rk.at(x * 0.7, z * 0.7); hh += gully(&cut, x * 0.6 + 40.0, z * 0.6) * -22.0;
    Some((ledges(cliff(wl) * hh, 8.5, 0.70) - wl * gully(&cut, x * 2.1, z * 2.1) * 5.0, smooth(0.03, 0.3, wl)))
}
/// Height and rock of a point as they were when the world ended at `INNER`.
pub fn was(h: &[f32], rock: &[u8], seed: i64, k: usize, x: f32, z: f32) -> (f32, u8) { rim(seed, x, z, INNER).map_or((h[k], rock[k]), |(up, r)| (h[k] + up, rock[k].max((r * 255.0) as u8))) }
/// The points the world had when it ended at `INNER`, every `step`th of the rows in one line as they lay then: (where in `h`, x, z).
pub fn settled(step: usize) -> impl Iterator<Item = (usize, f32, f32)> {
    const M: usize = 1025; const O: usize = (N - M) / 2; (0..M * M).step_by(step).map(|k| { let (i, j) = (k % M, k / M); ((j + O) * N + i + O, i as f32 * STEP - INNER, j as f32 * STEP - INNER) })
}

fn arrays(v: Vec<Vector3>, n: Vec<Vector3>, c: Vec<Color>, ix: &Variant) -> Variant {
    let mut r = VarArray::new(); r.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
    r.set(ArrayType::VERTEX.ord() as usize, &PackedVector3Array::from(v).to_variant()); r.set(ArrayType::NORMAL.ord() as usize, &PackedVector3Array::from(n).to_variant());
    r.set(ArrayType::COLOR.ord() as usize, &PackedColorArray::from(c).to_variant()); r.set(ArrayType::INDEX.ord() as usize, ix); r.to_variant()
}

/// Heights and rock of a whole planet, and which of its water freezes. water: share of the open ground that lies under it.
fn land(seed: i64, plateau_r: f32, plateau_h: f32, outpost_r: f32, e: &[Erg], water: f32, all_cores: bool) -> Land {
    let s = (seed as i32).wrapping_mul(31);
    let warp = Noise::new(s + 1, 0.0021, 2); let ridge = Noise::new(s + 2, 0.011, 2); let dune = Noise::new(s + 3, 0.0034, 2);
    let fine = Noise::new(s + 4, 0.045, 2); let rk = Noise::new(s + 5, 0.012, 4); let mesa = Noise::new(s + 6, 0.0032, 2); let cut = Noise::new(s + 7, 0.017, 3);
    let gully = |x: f32, z: f32| gully(&cut, x, z);
    // The slow waves: how far the dunes wander, how high both of their trains are, the swell of the land and where its mountains stand. With them the smallest ones. They take most of the
    // time. In the wild land they are only reckoned every 8 m and drawn round between that, which nobody can measure. The settled square stays exact.
    let slow = |x: f32, z: f32| [warp.at(x, z), dune.at(x * 1.7 + 300.0, z * 1.7), dune.at(x * 1.7 + 300.0 * 0.30, z * 1.7), dune.at(x + 900.0, z), mesa.at(x + 5000.0, z - 3000.0), ridge.at(x, z), fine.at(x, z)];
    let deep_in = |x: f32, z: f32| x.abs().max(z.abs()) < INNER - 40.0; let net = Net::new(all_cores, |x, z| if deep_in(x, z) { [0.0; 7] } else { slow(x, z) });
    let row = |j: usize| -> (Vec<f32>, Vec<u8>) {
        let z = j as f32 * STEP - HALF; let mut hs = vec![0f32; N]; let mut rs = vec![0u8; N];
        let across = net.row(j);
        for i in 0..N {
            let x = i as f32 * STEP - HALF; let d = (x * x + z * z).sqrt();
            let wild = x.abs().max(z.abs()) > INNER; if wild && crate::sea::open(x, z) { continue; }   // nothing of the land is left there
            let [far, one, two, swell, high, rough, small] = if wild { Net::at(&across, i) } else { slow(x, z) };
            // Two crossing dune trains. Long windward slopes, sharp slip faces, crests that wander and fade.
            let w = far * 120.0; let mut y = 0.0;
            for (dx, dz, len, amp, tall) in [(0.86f32, 0.51f32, 112.0f32, 1.0f32, one), (0.98, -0.19, 47.0, 0.30, two)] {
                let u = (x * dx + z * dz + w * (0.6 + amp * 0.4)) / len; let f = u - u.floor();
                let c = if f < 0.74 { f / 0.74 } else { (1.0 - f) / 0.26 };
                let c = if f < 0.74 { c * c * (3.0 - 2.0 * c) * 0.55 + c * 0.45 } else { c * c * (3.0 - 2.0 * c) };
                let fade = 0.25 + 0.75 * smooth(-0.55, 0.35, tall);
                y += c * amp * fade * 13.0;
            }
            y *= lerp(0.45, 1.25, smooth(150.0, 700.0, d));
            y += swell * 9.0 + rough * 0.9;
            let mut rm = 0f32;
            let m = high;
            if m > 0.28 && d > plateau_r + 25.0 {
                let mut ms = ((m + rk.at(x, z) * 0.12 - gully(x, z) * 0.052 - 0.395) / 0.115).clamp(0.0, 1.0);
                if ms > 0.0 {
                    ms *= smooth(plateau_r + 25.0, plateau_r + 80.0, d);
                    for (k, g) in e.iter().enumerate() {
                        ms *= smooth(g.r * 1.02, g.r * 1.02 + 50.0, dist(x, z, g.c));
                        if k > 0 { ms *= smooth(outpost_r + 10.0, outpost_r + 45.0, dist(x, z, g.out)); }
                    }
                    // terraced sandstone with undercut-looking strata
                    let l = (0.5 + 0.5 * rk.at(x * 0.4, z * 0.4)) * 46.0 + 20.0;
                    y += ledges(cliff(ms) * l + ms * rk.at(x * 3.0, z * 3.0) * 3.0, 5.5, 0.72).max(0.0) - ms * gully(x * 2.1, z * 2.1) * 3.4; rm = rm.max(smooth(0.05, 0.4, ms));
                }
            }
            if let Some((up, r)) = rim(seed, x, z, HALF) { y += up; rm = rm.max(r); }
            let mut flat = 0f32;
            if d < plateau_r + 32.0 {
                let pn = rk.at(x * 1.4, z * 1.4) * 10.0; flat = 1.0 - smooth(plateau_r - 22.0, plateau_r + 14.0, d + pn);
            }
            for (k, g) in e.iter().enumerate() {
                if k == 0 || wild { continue; }
                let od = dist(x, z, g.out);
                if od < outpost_r + 30.0 { let pn = rk.at(x * 1.4, z * 1.4) * 5.0; flat = flat.max(1.0 - smooth(outpost_r - 6.0, outpost_r + 18.0, od + pn)); }
            }
            if flat > 0.0 { y = lerp(y, plateau_h, flat); rm = rm.max(smooth(0.25, 0.6, flat)); }
            y += small * 0.16 * (1.0 - flat);
            hs[i] = y; rs[i] = (rm.clamp(0.0, 1.0) * 255.0) as u8;
        }
        (hs, rs)
    };
    let rows: Vec<(Vec<f32>, Vec<u8>)> = if all_cores { (0..N).into_par_iter().map(row).collect() } else { (0..N).map(row).collect() };
    let mut out: (Vec<f32>, Vec<u8>) = (Vec::with_capacity(N * N), Vec::with_capacity(N * N)); for (a, b) in rows { out.0.extend(a); out.1.extend(b); }
    // How high the water stands is known only now. Then the sea is dug, and the places have the last word.
    let level = crate::garden::water_line(&out.0, &out.1, seed, if water > 0.0 { water } else { crate::land::WATER });
    let sea = crate::sea::Sea::new(seed, level, all_cores);
    let wild = |(j, (hs, rs)): (usize, (&mut [f32], &mut [u8]))| { let z = j as f32 * STEP - HALF; let coast = sea.coast.row(j); for i in 0..N {
        let x = i as f32 * STEP - HALF; if x.abs().max(z.abs()) <= INNER { continue; } let (was, r) = (hs[i], rs[i] as f32 / 255.0);
        let (y, rm) = sea.at(Net::at(&coast, i), x, z, was, r); let (y, rm) = region(seed, x, z, y, rm); if y != was || rm != r { hs[i] = y; rs[i] = (rm.clamp(0.0, 1.0) * 255.0).round() as u8; }
    } };
    if all_cores { out.0.par_chunks_mut(N).zip(out.1.par_chunks_mut(N)).enumerate().for_each(wild); } else { out.0.chunks_mut(N).zip(out.1.chunks_mut(N)).enumerate().for_each(wild); }
    // Sand does not stand up like a wall: what is that steep out there is rock, to look at and to stand on.
    let (h, rock) = &mut out;
    let hard = |(j, rs): (usize, &mut [u8])| { let z = (j as f32 * STEP - HALF).abs(); for i in 0..N {
        if z.max((i as f32 * STEP - HALF).abs()) <= INNER { continue; } let k = j * N + i; let y = h[k];
        if (i > 0 && (h[k - 1] - y).abs() > STEEP) || (i + 1 < N && (h[k + 1] - y).abs() > STEEP) || (j > 0 && (h[k - N] - y).abs() > STEEP) || (j + 1 < N && (h[k + N] - y).abs() > STEEP) { rs[i] = 255; }
    } };
    if all_cores { rock.par_chunks_mut(N).enumerate().for_each(hard); } else { rock.chunks_mut(N).enumerate().for_each(hard); }
    let ice = Ice::new(&out.0, if water > 0.0 { level } else { -999.0 }, seed, all_cores); (out.0, out.1, ice)
}

const STEEP: f32 = 4.0;   // metres from one height to the next, 2 m on
/// See `NativeTerrain::level_square`. What was changed: where, and how high it was.
fn flatten(h: &mut [f32], mid: Vector2, half: f32, blend: f32, y: f32) -> Vec<(usize, f32)> {
    let mut was = vec![]; if h.len() < N * N || !(mid.x.is_finite() && mid.y.is_finite() && y.is_finite() && half > 0.0 && blend > 0.0) { return was; }
    let span = |m: f32| (((m - half - blend + HALF) / STEP).max(0.0) as usize, (((m + half + blend + HALF) / STEP).ceil().max(0.0) as usize).min(N - 1));
    let ((i0, i1), (j0, j1)) = (span(mid.x), span(mid.y));
    for j in j0..=j1 { for i in i0..=i1 {
        let d = (((i as f32 * STEP - HALF) - mid.x).abs() - half).max(0.0).hypot((((j as f32 * STEP - HALF) - mid.y).abs() - half).max(0.0));
        if d >= blend { continue; } let k = j * N + i; was.push((k, h[k])); h[k] = lerp(y, h[k], smooth(0.0, blend, d));
    } }
    was
}

/// How much of it is rock at the nearest point of the ground, 0..255. The caverns and the clouds are all rock.
fn rock_of(rock: &[u8], x: f32, z: f32) -> u8 {
    if caverns::below(x) || clouds::above(x) { return 255; }
    let i = ((x + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; let j = ((z + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; rock[j * N + i]
}

/// See `NativeTerrain::berth`.
#[allow(clippy::too_many_arguments)]
fn moor(ground: &[f32], rock: &[u8], from: Vector2i, far: i64, edge: i64, long: i64, wide: i64, slack: f32, low: f32, taken: &[i32]) -> Option<[i32; 3]> {
    let side = 2 * edge + 2; let at = |x: i64, y: i64| ((y + edge) * side + x + edge) as usize; let mut sum = vec![0u32; (side * side) as usize];
    // what must not be under it, counted so that four numbers tell how much of it lies on any stretch
    let mut bad = vec![false; sum.len()];
    for r in taken.chunks_exact(4) {
        let [x, y, w, h] = [r[0] as i64, r[1] as i64, r[2] as i64, r[3] as i64];
        for v in y.max(-edge)..(y + h).min(edge + 1) { for u in x.max(-edge)..(x + w).min(edge + 1) { bad[at(u, v)] = true; } }
    }
    let mid = |t: i64| (t as f32 + 0.5) * 2.0;
    for y in -edge..=edge { let mut row = 0; for x in -edge..=edge {
        row += (bad[at(x, y)] || rock_of(rock, mid(x), mid(y)) <= 110 || level(ground, mid(x), mid(y)) < low) as u32;
        sum[at(x + 1, y + 1)] = sum[at(x + 1, y)] + row;
    } }
    let mut best: Option<(i64, [i32; 3])> = None;
    for dy in (-far..=far).step_by(2) { for dx in (-far..=far).step_by(2) {
        let d = dx * dx + dy * dy; if d > far * far || best.is_some_and(|b| d >= b.0) { continue; }
        for (k, (w, h)) in [(wide, long), (long, wide)].into_iter().enumerate() {
            let (x, y) = (from.x as i64 + dx - w / 2, from.y as i64 + dy - h / 2); if x < -edge || y < -edge || x + w > edge || y + h > edge { continue; }
            if sum[at(x + w, y + h)] + sum[at(x, y)] != sum[at(x, y + h)] + sum[at(x + w, y)] { continue; }
            let (mut lo, mut hi) = (f32::MAX, f32::MIN);
            if (y..y + h).all(|v| (x..x + w).all(|u| { let g = level(ground, mid(u), mid(v)); lo = lo.min(g); hi = hi.max(g); hi - lo <= slack })) { best = Some((d, [x as i32, y as i32, k as i32])); break; }
        }
    } }
    best.map(|b| b.1)
}

#[godot_api]
impl NativeTerrain {
    /// ergs: flat [x, z, radius, outpost_x, outpost_z] per erg. The first erg has no outpost.
    #[func]
    fn generate(&mut self, seed: i64, plateau_r: f32, plateau_h: f32, outpost_r: f32, ergs: PackedFloat32Array, #[opt(default = 0.0)] water: f32) {
        self.seed = seed;
        let made = self.ahead.take().and_then(|a| a.join().ok());
        let (h, rock, ice) = made.unwrap_or_else(|| { let e = Erg::all(&ergs); land(seed, plateau_r, plateau_h, outpost_r, &e, water, true) }); self.h = h; self.rock = rock.into(); self.ice = ice; self.was.clear(); self.on = false;
        self.deep = Caverns::new(seed); self.h.resize(N * N, 0.0); self.h.extend(&self.deep.floor);
        self.clouds = Clouds::new(seed); self.h.extend(&self.clouds.h);
    }
    /// The same land as it was before anything of it was levelled or dug. A copy, which takes a hundredth of the time that making it does.
    #[func]
    fn untouched(&self) -> Gd<NativeTerrain> {
        let deep = Caverns::new(self.seed); let clouds = Clouds::new(self.seed); let mut h = Vec::with_capacity(LOFT + clouds.h.len()); h.extend_from_slice(&self.h[..N * N]); for &(k, y) in self.was.iter().rev() { h[k] = y; } h.extend(&deep.floor); h.extend(&clouds.h);
        let (seed, rock) = (self.seed, self.rock.clone()); Gd::from_init_fn(|base| NativeTerrain { seed, h, rock, ice: self.ice.clone(), on: false, froze: 0, was: vec![], deep, clouds, ahead: None, base })
    }
    /// Begins that on a thread of its own, long before anybody needs it. `generate` with the same arguments then only fetches it. On one core: the
    /// figures and the grass share the others, and a frame must not wait for a mountain.
    #[func]
    fn begin(&mut self, seed: i64, plateau_r: f32, plateau_h: f32, outpost_r: f32, ergs: PackedFloat32Array, #[opt(default = 0.0)] water: f32) {
        let e = Erg::all(&ergs); self.ahead = Some(std::thread::spawn(move || land(seed, plateau_r, plateau_h, outpost_r, &e, water, false)));
    }

    /// Flat at `y` within `half` metres of `mid` to all four sides, and over `blend` metres beyond that back to what it was. What is rock stays as it was: what lies in the ground goes by it.
    #[func]
    fn level_square(&mut self, mid: Vector2, half: f32, blend: f32, y: f32) { self.was.extend(flatten(&mut self.h, mid, half, blend, y)); }
    /// Whether rock was there while the world ended at `INNER`, behind a rim of cliffs that is gone. What is looked for on a planet by its seed
    /// goes by this near the old rim, so that it lies where it always lay.
    #[func]
    fn was_rock(&self, x: f32, z: f32) -> bool {
        let q = |v: f32| ((v.clamp(-INNER, INNER) + HALF) / STEP + 0.5).floor() * STEP - HALF; self.is_rock(x, z) || rim(self.seed, q(x), q(z), INNER).is_some_and(|(_, r)| (r * 255.0) as u8 > 110)
    }
    /// How high the water stands when this share of the open ground of the settled square lies under it.
    #[func] pub fn sea(&self, share: f32) -> f32 { crate::garden::water_level(self, share) }
    /// What one stands on: the land, or the ice on still water while it is frozen. What is made from the land itself asks `bed`.
    #[func]
    pub fn height(&self, x: f32, z: f32) -> f32 {
        let y = level(&self.h, x, z); if self.on && y < self.ice.level && self.ice.by(x, z) { self.ice.level } else { y }
    }
    /// The land itself, under water and ice alike.
    #[func] pub fn bed(&self, x: f32, z: f32) -> f32 { level(&self.h, x, z) }
    pub fn bed_normal(&self, x: f32, z: f32) -> Vector3 {
        Vector3::new(self.bed(x - 1.5, z) - self.bed(x + 1.5, z), 3.0, self.bed(x, z - 1.5) - self.bed(x, z + 1.5)).normalized()
    }
    /// Would it freeze there? Water, of a still body.
    #[func] pub fn still(&self, x: f32, z: f32) -> bool { self.ice.by(x, z) && self.bed(x, z) < self.ice.level }
    /// Is there ice there now?
    #[func] pub fn frozen(&self, x: f32, z: f32) -> bool { self.on && self.still(x, z) }
    #[func] fn freeze(&mut self, on: bool) { if on != self.on { self.on = on; self.froze = self.froze.wrapping_add(1); } }
    /// `round`, with the ice flat on top of it.
    fn rounded(&self, x: f32, z: f32) -> (f32, f32, f32) { let r = round(&self.h, x, z); if self.on && r.0 < self.ice.level && self.ice.by(x, z) { (self.ice.level, 0.0, 0.0) } else { r } }
    #[func]
    pub fn normal(&self, x: f32, z: f32) -> Vector3 {
        Vector3::new(self.height(x - 1.5, z) - self.height(x + 1.5, z), 3.0, self.height(x, z - 1.5) - self.height(x, z + 1.5)).normalized()
    }
    /// What fast feet meet there: the way out of the ground, and how high it stands. Rounded, see `round`.
    #[func]
    pub fn face(&self, x: f32, z: f32) -> Vector4 { let (y, a, b) = self.rounded(x, z); let l = (a * a + 1.0 + b * b).sqrt(); Vector4::new(-a / l, 1.0 / l, -b / l, y) }
    /// How far above that rounded face feet are led that glide along it this way, straight out from it, so that no corner of the real land swallows
    /// them. It rises before the corner comes and is one unbroken line, so nothing rattles.
    #[func]
    pub fn clear(&self, x: f32, z: f32, way: Vector2) -> f32 {
        let d = if way.length() > 1e-4 { way.normalized() } else { Vector2::ZERO }; (-4..=6).map(|k| { let far = k as f32 * 0.25; let (x, z) = (x + d.x * far, z + d.y * far); let f = self.face(x, z); let t = far / if k < 0 { 1.25 } else { 1.75 }; (self.height(x, z) - f.w) * f.y * (1.0 - t * t).powi(2) }).fold(0.0, f32::max)
    }
    /// The nearest wall of rock within `reach` metres of a body whose feet are at `at`: [its way out x, how far it is, its way out z, 1], or zeros. `steep`:
    /// what of its way out points up at most.
    #[func]
    pub fn wall(&self, at: Vector3, reach: f32, steep: f32) -> Vector4 {
        let y = at.y + 0.9; if self.rounded(at.x, at.z).0 > y { return Vector4::ZERO; } // you are in it, that is for whoever moves you
        let look = |d: Vector2| -> Option<(Vector2, f32)> {
            if self.rounded(at.x + d.x * reach, at.z + d.y * reach).0 <= y { return None; }
            let (mut a, mut b) = (0.0, reach); for _ in 0..10 { let m = (a + b) * 0.5; if self.rounded(at.x + d.x * m, at.z + d.y * m).0 > y { b = m; } else { a = m; } }
            let f = self.face(at.x + d.x * b, at.z + d.y * b); let n = Vector2::new(f.x, f.z).normalized_or_zero(); let far = -d.dot(n) * b; (f.y < steep && far > 0.0).then_some((n, far))
        };
        let best = (0..8).filter_map(|k| look(Vector2::from_angle(k as f32 * std::f32::consts::FRAC_PI_4))).min_by(|a, b| a.1.total_cmp(&b.1)); let Some(first) = best else { return Vector4::ZERO };
        let (n, far) = look(-first.0).unwrap_or(first); Vector4::new(n.x, far, n.y, 1.0)
    }
    #[func]
    pub fn is_rock(&self, x: f32, z: f32) -> bool { self.rock_at(x, z) > 110 }
    pub fn rock_at(&self, x: f32, z: f32) -> u8 { rock_of(&self.rock, x, z) }
    // ---- the caverns, see caverns.rs. Tiles are those of the factory
    /// How high the rock over a head is there. INF under the sky.
    #[func] pub fn ceiling(&self, x: f32, z: f32) -> f32 { if caverns::below(x) { caverns::level(&self.deep.top, caverns::X0, x, z) } else { f32::INFINITY } }
    /// Where a body ends up that comes to p: inside the edge of the world, out of the rock of the caverns, or within the square of the clouds, whose own edges one may leap over.
    #[func] fn hem(&self, p: Vector2, edge: f32) -> Vector2 { if caverns::below(p.x) { self.deep.hem(p) } else if clouds::above(p.x) { clouds::hem(p) } else { Vector2::new(p.x.clamp(-edge, edge), p.y.clamp(-edge, edge)) } }
    /// Is that tile free of rock, by itself or because somebody dug it?
    #[func] fn hollow(&self, t: Vector2i) -> bool { self.deep.open((t.x, t.y)) }
    /// Can it be dug: rock, and not the rim that holds everything?
    #[func] fn solid(&self, t: Vector2i) -> bool { self.deep.inside((t.x, t.y)) && !self.deep.open((t.x, t.y)) }
    #[func] fn chart(&mut self, from: PackedInt32Array) -> PackedFloat32Array { self.deep.chart(from.as_slice()).as_slice().into() }
    #[func] fn fresh(&mut self) -> PackedInt32Array { self.deep.fresh().as_slice().into() }
    #[func] fn reached(&self, t: Vector2i) -> bool { self.deep.known((t.x, t.y)) }
    #[func] fn depth(&self, t: Vector2i) -> f32 { self.deep.depth((t.x, t.y)) }
    /// Does the rock over that tile hold without a pillar?
    #[func] fn firm(&self, t: Vector2i) -> bool { self.deep.firm((t.x, t.y)) }
    /// Takes the rock of a tile away, or puts it back where somebody dug.
    #[func] fn dig(&mut self, t: Vector2i, on: bool) { let k = self.deep.dig((t.x, t.y), on); for i in k { self.h[N * N + i] = self.deep.floor[i]; } }
    /// All that is dug, flat [x, y], in place of what was.
    #[func] fn dig_all(&mut self, l: PackedInt32Array) { self.deep.dig_all(l.as_slice()); self.h.truncate(N * N); self.h.extend(&self.deep.floor); self.h.extend(&self.clouds.h); }
    #[func] fn dug(&self) -> PackedInt32Array { PackedInt32Array::from(self.deep.dug()) }
    /// Halls that were there before anybody came: x, metres to the wall, z.
    #[func] fn halls(&self) -> PackedVector3Array { PackedVector3Array::from(self.deep.halls.iter().map(|q| Vector3::new(q.0, q.2, q.1)).collect::<Vec<_>>()) }
    /// Floor and ceiling of a square of the caverns, as mesh arrays, or [] where there is only rock.
    #[func] fn cavern(&self, i: i64, j: i64) -> VarArray { self.deep.mesh(i as usize, j as usize).into_iter().map(|(v, n, c, ix)| arrays(v, n, c, &PackedInt32Array::from(ix).to_variant())).collect() }
    // ---- the clouds, see clouds.rs
    /// May something stand on that tile up there?
    #[func] fn cloud(&self, t: Vector2i) -> bool { self.clouds.cloud((t.x, t.y)) }
    /// The islands: x, radius, z. The one in the middle first.
    #[func] fn islands(&self) -> PackedVector3Array { PackedVector3Array::from(self.clouds.isles.iter().map(|q| Vector3::new(q.0, q.2, q.1)).collect::<Vec<_>>()) }
    /// A square of the clouds as mesh arrays, or [] where there is nothing to see.
    #[func] fn cloud_mesh(&self, i: i64, j: i64) -> VarArray { self.clouds.mesh(i as usize, j as usize).into_iter().map(|(v, n, c, ix)| arrays(v, n, c, &PackedInt32Array::from(ix).to_variant())).collect() }
    #[func] fn cloud_chart(&self) -> PackedFloat32Array { self.clouds.chart().as_slice().into() }
    /// The highest place of the settled square.
    #[func]
    fn peak(&self) -> Vector2 {
        let mut b = (-1e9f32, 0, 0); let o = ((HALF - INNER) / STEP) as usize + 80;
        for j in (o..N - o).step_by(3) { for i in (o..N - o).step_by(3) { if self.h[j * N + i] > b.0 { b = (self.h[j * N + i], i, j); } } }
        Vector2::new(b.1 as f32 * STEP - HALF, b.2 as f32 * STEP - HALF)
    }
    #[func]
    fn heights_bytes(&self) -> PackedByteArray { let v: Vec<u8> = self.h[..N * N].iter().flat_map(|f| f.to_le_bytes()).collect(); PackedByteArray::from(v) }
    #[func]
    fn rock_bytes(&self) -> PackedByteArray { PackedByteArray::from(&self.rock[..]) }
    /// What the desert shader knows about the ground, 2048 x 2048 at 2 m, so that shading stays sharp where the mesh is coarse.
    /// Four half floats: normal x and z, how hollow it is in metres, and for rock its height above the sand at its foot in units of 16 m.
    /// On sand the last one is below zero where the wind has laid the ground bare.
    #[func]
    fn ground(&self, seed: i64) -> PackedByteArray {
        let (h, rock) = (&self.h[..], &self.rock[..]); let lim = N as i64 - 1; let at = |i: i64, j: i64| h[(j.clamp(0, lim) * N as i64 + i.clamp(0, lim)) as usize];
        // only what lies near rock has a foot to look for: squares of 64 m, and those around them
        const B: usize = 32; const C: usize = (N - 1) / B + 1; let own: Vec<bool> = (0..C * C).into_par_iter().map(|b| (b / C * B..((b / C + 1) * B).min(N)).any(|j| (b % C * B..((b % C + 1) * B).min(N)).any(|i| rock[j * N + i] >= 30))).collect();
        let near: Vec<bool> = (0..C * C).map(|b| ((b / C).max(1) - 1..=(b / C + 1).min(C - 1)).any(|v| ((b % C).max(1) - 1..=(b % C + 1).min(C - 1)).any(|u| own[v * C + u]))).collect();
        let mut foot: Vec<f32> = (0..N * N).map(|k| if rock[k] < 60 { h[k] } else { f32::MAX }).collect();
        // so many times over: `of` says from the last time what a point is now. Only the squares near rock are touched
        let mut old = foot.clone(); let mut pass = |foot: &mut Vec<f32>, of: &(dyn Fn(&[f32], usize, usize, f32) -> f32 + Sync)| {
            let spans = |j: usize| { let near = &near; (0..C).filter(move |b| near[j / B * C + b]).map(|b| b * B..((b + 1) * B).min(N)) };
            foot.par_chunks_mut(N).enumerate().for_each(|(j, row)| for r in spans(j) { for i in r { row[i] = of(&old, i, j, row[i]); } }); old.par_chunks_mut(N).enumerate().for_each(|(j, row)| for r in spans(j) { row[r.clone()].copy_from_slice(&foot[j * N..][r]); });
        };
        let round = |i: usize, j: usize| (j.max(1) - 1..=(j + 1).min(N - 1)).flat_map(move |b| (i.max(1) - 1..=(i + 1).min(N - 1)).map(move |a| b * N + a));
        for _ in 0..6 { pass(&mut foot, &|old, i, j, v| if v == f32::MAX { round(i, j).fold(v, |v, k| v.min(old[k])) } else { v }); }
        for _ in 0..3 { pass(&mut foot, &|old, i, j, v| if v < f32::MAX { let (mut a, mut c) = (0f32, 0f32); for k in round(i, j) { let q = old[k]; if q < f32::MAX { a += q; c += 1.0; } } a / c } else { v }); }   // an even foot, or the edge of the sand shows the grid
        let deep = crate::garden::water_level(self, crate::land::WATER) - 5.0; const SIDE: usize = (N - 1) * 8; let mut out = vec![0u8; SIDE * (N - 1)];
        out.par_chunks_mut(SIDE).enumerate().for_each(|(j, row)| for (i, v) in row.chunks_exact_mut(8).enumerate() {
            let k = j * N + i; let (i, j) = (i as i64, j as i64); let n = Vector3::new(at(i - 1, j) - at(i + 1, j), 2.0 * STEP, at(i, j - 1) - at(i, j + 1)).normalized(); let cav = hollow(h, i, j); let wild = i.min(j).min(N as i64 - 1 - i.max(j)) < ((HALF - INNER) / STEP) as i64;
            let above = if rock[k] < 30 { if wild && h[k] < deep { 0.0 } else { -bare(h, seed, i, j) } } else if foot[k] == f32::MAX { 1.0 } else { ((h[k] - foot[k]) / 16.0).clamp(0.0, 1.0) };
            for (o, x) in [n.x, n.z, cav, above].into_iter().enumerate() { v[o * 2..o * 2 + 2].copy_from_slice(&half(x)); }
        });
        PackedByteArray::from(out)
    }
    /// When the sun reaches each spot and when it leaves, 1024 x 1024, two bytes from sunrise 0 to sunset 255. Long shadows for the
    /// whole planet at the price of one texture read. The sun's way is Data.sun_dir.
    #[func]
    fn sunlit(&self) -> PackedByteArray {
        let hs = &self.h[..N * N]; let top = hs.iter().fold(0f32, |a, b| a.max(*b)); let half_day = std::f32::consts::FRAC_PI_2; const K: usize = 24; const SUN: usize = (HALF / 2.0) as usize;
        let way: Vec<Vector3> = (0..=K * 8).map(|i| { let a = i as f32 / (K * 8) as f32 * half_day; Vector3::new(a.cos() * 0.92, a.sin() * 0.86, 0.42 + 0.10 * a.sin()).normalized() }).collect();
        // how high the land reaches around every square of 32 m: over that a ray may take a long step
        const B: usize = 16; const C: usize = (N - 1) / B; let mut own = vec![f32::MIN; C * C];
        for (b, v) in own.iter_mut().enumerate() { for j in b / C * B..=(b / C + 1) * B { for i in b % C * B..=(b % C + 1) * B { *v = v.max(hs[j * N + i]); } } }
        let near: Vec<f32> = (0..C * C).map(|b| { let (i, j) = (b % C, b / C); let mut m = f32::MIN; for v in j.max(1) - 1..=(j + 1).min(C - 1) { for u in i.max(1) - 1..=(i + 1).min(C - 1) { m = m.max(own[v * C + u]); } } m }).collect();
        const D: usize = 4; const E: usize = C / D; let wide: Vec<f32> = { let own: Vec<f32> = (0..E * E).map(|b| (0..D * D).map(|k| own[(b / E * D + k / D) * C + b % E * D + k % D]).fold(f32::MIN, f32::max)).collect(); (0..E * E).map(|b| { let (i, j) = (b % E, b / E); let mut m = f32::MIN; for v in j.max(1) - 1..=(j + 1).min(E - 1) { for u in i.max(1) - 1..=(i + 1).min(E - 1) { m = m.max(own[v * E + u]); } } m }).collect() };
        let sky = |x: f32, z: f32| { let q = |v: f32| (((v + HALF) / ((B * D) as f32 * STEP)) as usize).min(E - 1); wide[q(z) * E + q(x)] };   // the same over squares of 128 m
        let roof = |x: f32, z: f32| { let q = |v: f32| (((v + HALF) / (B as f32 * STEP)) as usize).min(C - 1); near[q(z) * C + q(x)] };
        let sees = |x: f32, y: f32, z: f32, i: usize, side: f32| { let d = way[i]; let (mut t, mut step) = (5.0f32, 4.0f32); loop {
            let (px, py, pz) = (x + d.x * side * t, y + d.y * t, z + d.z * t); if py > top || px.abs() > HALF || pz.abs() > HALF { return true; }
            if py > sky(px, pz) { t += (B * D) as f32 * STEP; continue; }
            if py > roof(px, pz) { t += B as f32 * STEP; continue; }
            if level(hs, px, pz) > py { return false; } t += step; step = (step * 1.05).min(12.0);
        } };
        let spot = |i: usize, j: usize| -> [u8; 2] {
            let (x, z) = (i as f32 * 4.0 - HALF + 2.0, j as f32 * 4.0 - HALF + 2.0); let y = level(hs, x, z) + 0.6;
            let first = |side: f32| { let mut b = 1; while b < K && !sees(x, y, z, b * 8, side) { b += 1; } let (mut lo, mut hi) = ((b - 1) * 8, b * 8); while hi - lo > 1 { let m = (lo + hi) / 2; if sees(x, y, z, m, side) { hi = m } else { lo = m } } hi as f32 / (K * 16) as f32 };
            [(first(1.0) * 255.0) as u8, ((1.0 - first(-1.0)) * 255.0) as u8]
        };
        // every other one, in the wild land every fourth. Those between them only where a shadow has its edge, elsewhere they are the mean of what lies round them
        let inside = |i: usize| (i as f32 * 4.0 - HALF).abs() <= INNER; let wild = |i: usize, j: usize| !(inside(i) && inside(j)); let known = |i: usize, j: usize, g: usize| i % g == 0 && j % g == 0;
        let mut all: Vec<[u8; 2]> = (0..SUN * SUN).into_par_iter().map(|k| { let (i, j) = (k % SUN, k / SUN); if known(i, j, if wild(i, j) { 4 } else { 2 }) { spot(i, j) } else { [0, 0] } }).collect();
        for g in [4usize, 2] { let last = SUN - g; let more: Vec<(usize, [u8; 2])> = (0..SUN * SUN).into_par_iter().filter_map(|k| { let (i, j) = (k % SUN, k / SUN); let out = wild(i, j); if !known(i, j, g / 2) || known(i, j, g) || g == 4 && !out { return None; }
            let (a, b) = (i / g * g, j / g * g); let (c, d) = (((i + g - 1) / g * g).min(last), ((j + g - 1) / g * g).min(last)); let q = [all[b * SUN + a], all[b * SUN + c], all[d * SUN + a], all[d * SUN + c]];
            let apart = |by: u8| (0..2).any(|f| q.iter().map(|q| q[f]).max().unwrap() - q.iter().map(|q| q[f]).min().unwrap() > by); Some((k, if g == 4 && apart(24) || !out && apart(5) { spot(i, j) } else { std::array::from_fn(|f| ((q.iter().map(|q| q[f] as u32).sum::<u32>() + 2) / 4) as u8) })) }).collect(); for (k, v) in more { all[k] = v; } }
        PackedByteArray::from(all.concat())
    }
    /// What lies about: [kind, middle of its field, MultiMesh buffer] for fields of 128 m. 0 stones, 1 dry scrub, 2 ribs, 3 crests that sand blows off.
    /// Only looks: the same for everyone, nothing collides with it. keep: flat [x, z, radius] to stay clear of.
    #[func]
    fn scatter(&self, seed: i64, keep: PackedFloat32Array) -> VarArray {
        const FIELD: i64 = (HALF / 64.0) as i64; const FROM: i64 = -((HALF - INNER) / 128.0) as i64; // dice go by the field, counted as they were in the settled square, or its stones would move
        let (h, rock) = (&self.h[..], &self.rock[..]); let clear: Vec<(f32, f32, f32)> = keep.as_slice().chunks(3).map(|c| (c[0], c[1], c[2])).collect();
        let is_rock = |x: f32, z: f32| { let i = ((x + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; let j = ((z + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; rock[j * N + i] > 40 };
        let put = |v: &mut Vec<f32>, m: (f32, f32), x: f32, z: f32, turn: f32, s: f32, sink: f32, lean: f32| {
            let e = 1.0; let up = Vector3::new((level(h, x - e, z) - level(h, x + e, z)) * lean, 2.0 * e, (level(h, x, z - e) - level(h, x, z + e)) * lean).normalized();
            let f = Vector3::new(turn.sin(), 0.0, turn.cos()); let r = up.cross(f).normalized(); let f = r.cross(up); let y = level(h, x, z) - sink * s;
            v.extend([r.x * s, up.x * s, f.x * s, x - m.0, r.y * s, up.y * s, f.y * s, y, r.z * s, up.z * s, f.z * s, z - m.1, 0.0, 0.0, 0.0, 0.0]);
        };
        let fields: Vec<[Vec<f32>; 4]> = (0..FIELD * FIELD).into_par_iter().map(|q| {
            let (fi, fj) = (q % FIELD + FROM, q / FIELD + FROM); let m = ((fi as f32 + 0.5) * 128.0 - INNER, (fj as f32 + 0.5) * 128.0 - INNER); let mut out: [Vec<f32>; 4] = Default::default();
            for cj in 0..21 { for ci in 0..21 {
                let mut d = Dice::at(seed, fi * 64 + ci, fj * 64 + cj); let (x, z) = (m.0 - 64.0 + (ci as f32 + d.roll()) * 6.0, m.1 - 64.0 + (cj as f32 + d.roll()) * 6.0); if is_rock(x, z) || clear.iter().any(|c| dist(x, z, (c.0, c.1)) < c.2) { continue; }
                let y = level(h, x, z); if [(2.0, 0.0), (-2.0, 0.0), (0.0, 2.0), (0.0, -2.0)].iter().any(|o| (level(h, x + o.0, z + o.1) - y).abs() > 1.6) { continue; }   // half way up a wall
                let foot = [(8.0, 0.0), (-8.0, 0.0), (0.0, 8.0), (0.0, -8.0), (4.0, 4.0), (-4.0, 4.0), (4.0, -4.0), (-4.0, -4.0)].iter().any(|o| is_rock(x + o.0, z + o.1)); let (gi, gj) = (((x + HALF) / STEP) as i64, ((z + HALF) / STEP) as i64); let b = bare(h, seed, gi, gj); let low = hollow(h, gi, gj) > 0.1;
                let stone = if foot { 0.42 } else { b * 0.22 + 0.004 }; let bush = if foot { 0.05 } else { b * 0.07 + if low { 0.012 } else { 0.0 } }; let (r, turn, size) = (d.roll(), d.roll() * 6.2832, d.roll());
                if r < stone { put(&mut out[0], m, x, z, turn, 0.45 + size * size * if foot { 2.6 } else { 1.2 }, 0.06, 1.0); } else if r < stone + bush { put(&mut out[1], m, x, z, turn, 0.6 + size * 0.9, 0.02, 0.4); }
            } }
            let mut d = Dice::at(seed + 5, fi, fj); if d.roll() < 0.10 { for _ in 0..30 { let (x, z) = (m.0 + d.roll() * 100.0 - 50.0, m.1 + d.roll() * 100.0 - 50.0);
                if (-3..=3).any(|a| (-3..=3).any(|b| is_rock(x + a as f32 * 4.0, z + b as f32 * 4.0))) || clear.iter().any(|c| dist(x, z, (c.0, c.1)) < c.2 + 12.0) || (level(h, x + 4.0, z) - level(h, x - 4.0, z)).abs() + (level(h, x, z + 4.0) - level(h, x, z - 4.0)).abs() > 1.6 { continue; }
                put(&mut out[2], m, x, z, d.roll() * 6.2832, 0.9 + d.roll() * 0.9, 0.12, 0.8); break; } }
            for cj in 0..12 { for ci in 0..12 {   // the highest point along the wind, if the ground falls away behind it
                let mut d = Dice::at(seed + 9, fi * 64 + ci, fj * 64 + cj); let (x, z) = (m.0 - 64.0 + (ci as f32 + 0.5) * 10.667, m.1 - 64.0 + (cj as f32 + 0.5) * 10.667); let mut best = (f32::MIN, 0.0); for k in -5..=5 { let t = k as f32 * 1.2; let y = level(h, x + WIND.0 * t, z + WIND.1 * t); if y > best.0 { best = (y, t); } }
                if best.1.abs() > 5.5 { continue; } let (x, z) = (x + WIND.0 * best.1, z + WIND.1 * best.1); if is_rock(x, z) || best.0 - level(h, x + WIND.0 * 10.0, z + WIND.1 * 10.0) < 2.2 { continue; }
                put(&mut out[3], m, x, z, WIND.0.atan2(WIND.1), 0.8 + d.roll() * 0.7, 0.0, 0.0);
            } }
            out
        }).collect();
        let mut r = VarArray::new(); for (q, f) in fields.into_iter().enumerate() { let q = q as i64; let mid = Vector2::new(((q % FIELD) as f32 + 0.5) * 128.0 - HALF, ((q / FIELD) as f32 + 0.5) * 128.0 - HALF);
            for (k, mut v) in f.into_iter().enumerate() { if v.is_empty() { continue; } let n = v.len() / 16; if k == 0 {   // the largest stones first, so that the small ones can be left out from afar
                let big = |q: &[f32]| q[0] * q[0] + q[4] * q[4] + q[8] * q[8]; let mut l: Vec<&[f32]> = v.chunks(16).collect(); l.sort_by(|a, b| big(b).total_cmp(&big(a))); v = l.concat();
            } else { let mut d = Dice::at(seed, (q / FIELD + FROM) * 16 + q % FIELD + FROM, k as i64); for a in (1..n).rev() { let b = (d.roll() * (a + 1) as f32) as usize; for c in 0..16 { v.swap(a * 16 + c, b.min(a) * 16 + c); } } }
            r.push(&varray![k as i64, mid, &PackedFloat32Array::from(v)].to_variant()); } }
        r
    }
    /// For every chunk the metres from which it may be drawn with every 2nd, 4th and 8th height only: where its surface is then nowhere, or all but nowhere,
    /// more than OFF away, seen at 1080p. So cliffs keep their outline for long, and dunes do not. At least as far as NEAREST. See `chunks`.
    #[func]
    fn relief(&self, at: PackedInt32Array, cells: i64) -> PackedFloat32Array {
        const OFF: f32 = 3.0 / 900.0; const NEAREST: [f32; 3] = [90.0, 260.0, 620.0]; let (h, n) = (&self.h[..], cells as usize);
        let made: Vec<[f32; 3]> = at.as_slice().par_chunks(2).map(|c| { let (x, z) = (c[0] as usize, c[1] as usize); let get = |i: usize, j: usize| h[(z + j) * N + x + i]; std::array::from_fn(|k| {
            let s = 2usize << k; let mut off = Vec::with_capacity(n * n);
            for j in 0..n { for i in 0..n {
                let (a, b) = (i / s * s, j / s * s); let (u, v) = ((i - a) as f32 / s as f32, (j - b) as f32 / s as f32); let (p, q, r, t) = (get(a, b), get(a + s, b), get(a, b + s), get(a + s, b + s));
                let (top, low) = (p + (q - p) * u, r + (t - r) * u); let wide = s as f32 * STEP; let (gx, gz) = (((q - p) * (1.0 - v) + (t - r) * v) / wide, (low - top) / wide);
                off.push((top + (low - top) * v - get(i, j)).abs() / (1.0 + gx * gx + gz * gz).sqrt());   // straight out of the surface: a cliff that moves by a step is not as high off as it is tall
            } }
            let m = off.len() * 199 / 200; let (_, e, _) = off.select_nth_unstable_by(m, f32::total_cmp); (*e / OFF).max(NEAREST[k])
        }) }).collect();
        PackedFloat32Array::from(made.concat())
    }
    /// Whole planet as one triangle mesh for ray tracing: [positions f32x3, normals f32x3, indices u32].
    /// Rock is marked by a half length normal, so the hit shader needs no extra buffer.
    #[func]
    fn rt_mesh(&self, stride: i64) -> VarArray {
        let (mut v, mut no, mut ix) = (Vec::<f32>::new(), Vec::<f32>::new(), Vec::<u32>::new());
        // the wild land is far away most of the time: four times as coarse. It runs one cell in under the settled square, a little lower, so that no gap shows
        for (st, from) in [(stride.max(1) as usize, ((HALF - INNER) / STEP) as usize), (stride.max(1) as usize * 4, 0)] {
            let n = (N - 1 - 2 * from) / st + 1; let first = (v.len() / 3) as u32; let far = |k: usize| ((from + k * st) as f32 * STEP - HALF).abs();
            for j in 0..n { for i in 0..n {
                let (a, b) = (from + i * st, from + j * st); let (x, z) = (a as f32 * STEP - HALF, b as f32 * STEP - HALF); let q = self.bed_normal(x, z) * if self.rock_at(x, z) > 110 { 0.5 } else { 1.0 };
                v.extend([x, self.h[b * N + a] - if from == 0 && far(i).max(far(j)) < INNER { 3.0 } else { 0.0 }, z]); no.extend([q.x, q.y, q.z]);
                if i + 1 < n && j + 1 < n && (from > 0 || far(i).max(far(j)).max(far(i + 1)).max(far(j + 1)) >= INNER) { let a = first + (j * n + i) as u32; let b = a + n as u32; ix.extend([a, a + 1, b, a + 1, b + 1, b]); }
            } }
        }
        fn b<T: Copy>(v: &[T]) -> PackedByteArray { let s = unsafe { std::slice::from_raw_parts(v.as_ptr() as *const u8, std::mem::size_of_val(v)) }; PackedByteArray::from(s) }
        varray![&b(&v), &b(&no), &b(&ix)]
    }
    /// Adds `base` to every u32 index, so many meshes can share one vertex buffer.
    #[func]
    fn rebase(idx: PackedByteArray, base: i64) -> PackedByteArray {
        let v: Vec<u8> = idx.as_slice().chunks_exact(4).flat_map(|c| (u32::from_le_bytes([c[0], c[1], c[2], c[3]]) + base as u32).to_le_bytes()).collect(); PackedByteArray::from(v)
    }
    /// Shaded relief for the map screen, RGB8, n x n.
    #[func]
    fn map_rgb(&self, n: i64) -> PackedByteArray {
        let k = (N as f32 - 1.0) / n as f32; let mut v = Vec::with_capacity((n * n * 3) as usize);
        for j in 0..n { for i in 0..n {
            let (x, z) = (i as f32 * k * STEP - HALF, j as f32 * k * STEP - HALF); let d = self.bed_normal(x, z).dot(Vector3::new(-0.62, 0.5, -0.6)).max(0.0); let r = self.rock_at(x, z) as f32 / 255.0; let l = 0.66 + d * 0.50;
            for c in [lerp(0.66, 0.80, r), lerp(0.93, 0.70, r), lerp(0.62, 0.86, r)] { v.push((c * l * 255.0).clamp(0.0, 255.0) as u8); }
        } }
        PackedByteArray::from(v)
    }
    /// Heights for a HeightMapShape3D of n x n samples (2 m apart) starting at grid cell gx, gz.
    #[func]
    fn patch(&self, gx: i64, gz: i64, n: i64) -> PackedFloat32Array {
        let lim = N as i64 - 1; let mut v = Vec::with_capacity((n * n) as usize);
        for j in 0..n { for i in 0..n { v.push(self.h[((gz + j).clamp(0, lim) * N as i64 + (gx + i).clamp(0, lim)) as usize]); } }
        PackedFloat32Array::from(v)
    }
    /// Mesh arrays for square chunks at the corners `at` (x, z, x, z, ...), worked out on all cores: `cells` quads per side,
    /// `stride` heightmap samples per quad, plus a skirt that hides seams between detail levels.
    #[func]
    fn chunks(&self, at: PackedInt32Array, cells: i64, stride: i64) -> VarArray {
        let (h, rock) = (&self.h, &self.rock);
        let made: Vec<Chunk> = at.as_slice().par_chunks(2).map(|c| chunk(h, rock, c[0] as i64, c[1] as i64, cells, stride)).collect();
        let n = (cells + 3) as usize; let mut ix = Vec::with_capacity((n - 1) * (n - 1) * 6);
        for j in 0..n - 1 { for i in 0..n - 1 { let a = (j * n + i) as i32; let b = a + n as i32; ix.extend([a, a + 1, b, a + 1, b + 1, b]); } }
        let ix = PackedInt32Array::from(ix).to_variant();
        made.into_iter().map(|(v, no, co)| arrays(v, no, co, &ix)).collect()
    }
    /// The middle nearest to tile `from`, up to `far` tiles away and within `edge` of the origin, around which `long` x `wide` tiles or
    /// `wide` x `long` are rock, even to `slack` metres, not under `low` and touch none of the rectangles in `taken` (x, y, width, height):
    /// [x, y of the first tile, 1 if it lies along x], or [].
    #[func]
    fn berth(&self, from: Vector2i, far: i64, edge: i64, long: i64, wide: i64, slack: f32, low: f32, taken: PackedInt32Array) -> PackedInt32Array {
        PackedInt32Array::from(moor(&self.h, &self.rock, from, far, edge, long, wide, slack, low, taken.as_slice()).map_or(vec![], |b| b.to_vec()))
    }
    /// First point where a ray meets the ground, or an all-INF vector.
    #[func]
    fn raycast(&self, o: Vector3, d: Vector3, max: f32) -> Vector3 {
        let mut t = 0.0; let mut last = 0.0;
        while t < max {
            let p = o + d * t; if p.y > self.ceiling(p.x, p.z) { break; } let g = p.y - self.height(p.x, p.z);
            if g <= 0.0 { let (mut a, mut b) = (last, t); for _ in 0..12 { let m = (a + b) * 0.5; let q = o + d * m; if q.y > self.height(q.x, q.z) { a = m } else { b = m } } return o + d * b; }
            last = t; t += (g * 0.5).clamp(0.25, 12.0);
        }
        Vector3::new(f32::INFINITY, f32::INFINITY, f32::INFINITY)
    }
}

/// Which of its four shapes every chunk of 128 m wears: plainer with distance, each from where that can't be told, see `relief`.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeChunks { at: Vec<(Vector2, [f32; 3], i32, bool)>, base: Base<RefCounted> }
#[godot_api]
impl NativeChunks {
    /// from: see `relief`, `side` chunks to a row.
    #[func]
    fn setup(&mut self, from: PackedFloat32Array, side: i64) { let n = side.max(1) as usize; self.at = from.as_slice().chunks_exact(3).enumerate().map(|(k, h)| (Vector2::new((k % n) as f32 * 128.0 + 64.0 - HALF, (k / n) as f32 * 128.0 + 64.0 - HALF), [h[0], h[1], h[2]], -1, true)).collect(); }
    /// Those that change, flat [chunk, shape, 1 if it is near enough to be seen].
    #[func]
    fn look(&mut self, cam: Vector3, detail: f32, view: f32) -> PackedInt32Array {
        // from high up one looks over the cliffs that hide where the land ends, so it reaches farther. Out there a piece is 128 triangles
        let view = view + 8.0 * (cam.y - 40.0).max(0.0); let mut r = vec![];
        for (i, c) in self.at.iter_mut().enumerate() {
            let d = (cam.x - c.0.x).abs().max((cam.z - c.0.y).abs()) - 64.0; let want = c.1.iter().rposition(|&from| d >= from * detail).map_or(0, |k| k as i32 + 1); let seen = d < view;
            if want != c.2 || seen != c.3 { c.2 = want; c.3 = seen; r.extend([i as i32, want, seen as i32]); }
        }
        PackedInt32Array::from(r.as_slice())
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::OnceLock;
    // as in Data: the plateau of the hub, and two fields of which the second has an outpost
    const PLATEAU_R: f32 = 135.0; const PLATEAU_H: f32 = 6.0; const OUTPOST_R: f32 = 30.0;
    fn made(seed: i64, all_cores: bool) -> Land {
        let ergs = [Erg { c: (0.0, 235.0), r: 78.0, out: (0.0, 0.0) }, Erg { c: (-258.0, -120.0), r: 95.0, out: (-380.0, -180.0) }];
        land(seed, PLATEAU_R, PLATEAU_H, OUTPOST_R, &ergs, 0.0, all_cores)
    }
    /// A whole planet takes a while to make, so the tests share one.
    fn world() -> &'static Land { static W: OnceLock<Land> = OnceLock::new(); W.get_or_init(|| made(7, true)) }
    fn at(i: usize) -> f32 { i as f32 * STEP - HALF }
    /// Level land everywhere, to carve a case into.
    fn flat(y: f32) -> Vec<f32> { vec![y; N * N] }
    fn set(v: &mut [f32], x: f32, z: f32, y: f32) { v[((z + HALF) / STEP) as usize * N + ((x + HALF) / STEP) as usize] = y; }

    /// Host and guests send each other the seed only. It must not matter who built it on how many cores.
    #[test]
    fn same_seed_same_planet() {
        let (a, b, c) = (world(), made(7, false), made(8, true));
        assert!(a.0.len() == N * N && a.0 == b.0 && a.1 == b.1, "one core and all cores differ");
        let moved = a.0.iter().zip(&c.0).filter(|(p, q)| (*p - *q).abs() > 1.0).count(); assert!(moved > N * N / 4, "seed 8 is the same planet: {moved}");
    }
    #[test]
    fn hub_and_outpost_are_level_rock() {
        let (h, rock, _) = world();
        for (mid, r) in [((0.0f32, 0.0f32), PLATEAU_R - 40.0), ((-380.0, -180.0), OUTPOST_R - 12.0)] {
            let mut n = 0;
            for k in 0..N * N { let (x, z) = (at(k % N), at(k / N)); if dist(x, z, mid) > r { continue; } n += 1; assert!((h[k] - PLATEAU_H).abs() < 0.01 && rock_of(rock, x, z) > 110, "{x} {z}: {} m, rock {}", h[k], rock[k]); }
            assert!(n > 200, "{n}");
        }
    }
    /// The open ground rolls: from one height to the next, 2 m on, it is nearly always a gentle step. Only the slip faces of the long hills are steep, and never a wall.
    /// And at the edge of the world the rock rises far above it all or the sea is deep, but for where the coast runs out.
    #[test]
    fn open_ground_rolls_and_the_edge_is_wall_or_sea() {
        let (h, rock, _) = world(); let (mut all, mut steep, mut most) = (0, 0, 0.0f32);
        for j in 0..N - 1 { for i in 0..N - 1 { let k = j * N + i; for o in [k + 1, k + N] { if rock[k] == 0 && rock[o] == 0 { let d = (h[o] - h[k]).abs(); all += 1; steep += (d > 2.5) as usize; most = most.max(d); } } } }
        assert!(all > N * N && steep * 100 < all && most < 8.0, "{steep} of {all} steeper than 2.5 m, the worst {most} m");
        let sea = crate::garden::water_line(h, rock, 7, crate::land::WATER); let mut low = vec![];
        for i in 0..N { for k in [i * N, i * N + N - 1, i, (N - 1) * N + i] { if h[k] > sea - 4.0 && h[k] < 12.0 { low.push((at(k % N), at(k / N), h[k] - sea)); } } }
        assert!(low.len() * 50 < 4 * N, "neither wall nor deep sea at {} places of the edge: {:?}", low.len(), low.iter().step_by(low.len() / 12 + 1).collect::<Vec<_>>());
    }
    /// What stands on the ground between the heights stands on the straight line between them.
    #[test]
    fn level_runs_straight_between_the_heights() {
        let mut h = flat(1.0); set(&mut h, 2.0, 0.0, 5.0); set(&mut h, 2.0, 2.0, 9.0);
        assert_eq!(level(&h, 2.0, 0.0), 5.0); assert_eq!(level(&h, 1.0, 0.0), 3.0); assert_eq!(level(&h, 2.0, 1.0), 7.0); assert_eq!(level(&h, 1.0, 1.0), 4.0);
        assert_eq!(level(&h, -1500.0, 0.0), 1.0, "past the edge of the world the edge goes on");
    }
    /// Feet are led by the slope of the rounded land, so that slope must belong to its height, and neither may jump.
    #[test]
    fn rounded_land_has_no_edges() {
        let mut h = flat(0.0); for j in 0..N { for i in 0..N { h[j * N + i] = 0.5 * at(i) - 0.25 * at(j); } }
        let (y, a, b) = round(&h, 12.7, -33.1); assert!((y - (6.35 + 8.275)).abs() < 1e-3 && (a - 0.5).abs() < 1e-3 && (b + 0.25).abs() < 1e-3, "on a slope: {y} {a} {b}");
        let h = &world().0; let mut old = round(h, 300.0, 40.0);
        for i in 1..=4000 {
            let (x, z) = (300.0 + i as f32 * 0.05, 40.0 + i as f32 * 0.02); let new = round(h, x, z); let (dy, slope) = (new.0 - old.0, (new.1 + old.1) * 0.5 * 0.05 + (new.2 + old.2) * 0.5 * 0.02);
            assert!((dy - slope).abs() < 0.01, "{x} {z}: rose {dy}, its slope says {slope}"); assert!((new.1 - old.1).abs() < 0.2 && (new.2 - old.2).abs() < 0.2, "{x} {z}: a kink"); old = new;
        }
    }
    /// The floor of a keep: flat where it stands, easing back to the land around, and the land further out left alone.
    #[test]
    fn a_square_is_flattened_and_eased_out() {
        let mut h = flat(10.0); flatten(&mut h, Vector2::new(100.0, -60.0), 20.0, 12.0, 4.0);
        for (dx, dz) in [(0.0, 0.0), (20.0, 20.0), (-20.0, 6.0)] { assert_eq!(level(&h, 100.0 + dx, -60.0 + dz), 4.0, "{dx} {dz}"); }
        let way: Vec<f32> = (10..=16).map(|i| level(&h, 100.0 + i as f32 * 2.0, -60.0)).collect(); assert!(way.windows(2).all(|w| w[1] >= w[0] && w[1] - w[0] < 2.0) && way[0] == 4.0 && way[6] == 10.0, "{way:?}");
        assert_eq!(level(&h, 134.0, -60.0), 10.0); assert_eq!(level(&h, 100.0, -94.0), 10.0);
        let was = h.clone(); flatten(&mut h, Vector2::new(f32::NAN, 0.0), 20.0, 12.0, 0.0); flatten(&mut h, Vector2::ZERO, 20.0, 12.0, f32::INFINITY); assert!(h == was, "nonsense changes nothing");
    }
    /// The gopher ark moors on the nearest rock that holds it: level enough, high enough and free.
    #[test]
    fn the_ark_moors_on_free_level_rock() {
        let mut h = flat(20.0); let mut rock = vec![0u8; N * N];
        // two shelves of rock, tiles of 2 m: 30..40 to the east and -60..-50 to the west
        for j in 0..N { for i in 0..N { let (x, z) = (at(i), at(j)); if (-20.0..=20.0).contains(&z) && ((60.0..=82.0).contains(&x) || (-122.0..=-100.0).contains(&x)) { rock[j * N + i] = 255; } } }
        let find = |h: &[f32], rock: &[u8], taken: &[i32]| moor(h, rock, Vector2i::new(0, 0), 100, 120, 10, 4, 1.0, 10.0, taken);
        let [x, y, along] = find(&h, &rock, &[]).expect("a berth"); let (w, l) = if along == 1 { (10, 4) } else { (4, 10) };
        assert!((30..=41 - w).contains(&x) && y >= -10 && y + l <= 11, "the nearer shelf: {x} {y} {along}"); assert_eq!(x, 30, "and its near side");
        let [x, ..] = find(&h, &rock, &[30, -10, 11, 21]).expect("the other one"); assert!(x < -45, "not onto what stands there: {x}");
        let mut high = h.clone(); for z in (-20..=20).step_by(2) { for x in (60..=82).step_by(2) { set(&mut high, x as f32, z as f32, 20.0 + (x - 60) as f32); } }
        assert!(find(&high, &rock, &[]).expect("level ground")[0] < 0, "not where it slopes");
        for v in &mut h { *v = 5.0; } assert!(find(&h, &rock, &[]).is_none(), "nothing high enough");
    }
}
