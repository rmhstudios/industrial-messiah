//! Planet surface: 1025 x 1025 heights at 2 m. Same seed, same planet, on every machine.
use crate::noise::{lerp, smooth, Noise};
use godot::classes::mesh::ArrayType;
use godot::prelude::*;
use rayon::prelude::*;

pub const N: usize = 1025;
pub const STEP: f32 = 2.0;
pub const HALF: f32 = 1024.0;

struct Erg { c: (f32, f32), r: f32, out: (f32, f32) }

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTerrain {
    pub h: Vec<f32>,
    pub rock: Vec<u8>,
    base: Base<RefCounted>,
}

fn dist(ax: f32, ay: f32, b: (f32, f32)) -> f32 { ((ax - b.0).powi(2) + (ay - b.1).powi(2)).sqrt() }

fn level(h: &[f32], x: f32, z: f32) -> f32 {
    let fx = ((x + HALF) / STEP).clamp(0.0, N as f32 - 1.001); let fz = ((z + HALF) / STEP).clamp(0.0, N as f32 - 1.001);
    let (i, j) = (fx as usize, fz as usize); let (a, b) = (fx - i as f32, fz - j as f32); let k = j * N + i;
    lerp(lerp(h[k], h[k + 1], a), lerp(h[k + N], h[k + N + 1], a), b)
}
fn half(v: f32) -> [u8; 2] {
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

#[godot_api]
impl NativeTerrain {
    /// ergs: flat [x, z, radius, outpost_x, outpost_z] per erg. The first erg has no outpost.
    #[func]
    fn generate(&mut self, seed: i64, plateau_r: f32, plateau_h: f32, outpost_r: f32, ergs: PackedFloat32Array) {
        let e: Vec<Erg> = ergs.as_slice().chunks(5).map(|c| Erg { c: (c[0], c[1]), r: c[2], out: (c[3], c[4]) }).collect();
        let s = (seed as i32).wrapping_mul(31);
        let warp = Noise::new(s + 1, 0.0021, 2); let ridge = Noise::new(s + 2, 0.011, 2); let dune = Noise::new(s + 3, 0.0034, 2);
        let fine = Noise::new(s + 4, 0.045, 2); let rk = Noise::new(s + 5, 0.012, 4); let mesa = Noise::new(s + 6, 0.0032, 2); let cut = Noise::new(s + 7, 0.017, 3);
        // Water that is long gone cut gullies into every cliff. Hard layers stand out as ledges.
        let gully = |x: f32, z: f32| { let g = 1.0 - cut.at(x, z).abs(); g * g * g * g };
        let ledges = |h: f32, step: f32, k: f32| { let u = h / step; lerp(h, (u.floor() + smooth(0.62, 0.98, u - u.floor())) * step, k) };
        let cliff = |t: f32| 0.24 * smooth(0.0, 0.55, t) + 0.60 * smooth(0.42, 0.70, t) + 0.16 * smooth(0.66, 1.0, t);
        let rows: Vec<(Vec<f32>, Vec<u8>)> = (0..N).into_par_iter().map(|j| {
            let z = j as f32 * STEP - HALF; let mut hs = vec![0f32; N]; let mut rs = vec![0u8; N];
            for i in 0..N {
                let x = i as f32 * STEP - HALF; let d = (x * x + z * z).sqrt();
                // Two crossing dune trains. Long windward slopes, sharp slip faces, crests that wander and fade.
                let w = warp.at(x, z) * 120.0; let mut y = 0.0;
                for (dx, dz, len, amp) in [(0.86f32, 0.51f32, 112.0f32, 1.0f32), (0.98, -0.19, 47.0, 0.30)] {
                    let u = (x * dx + z * dz + w * (0.6 + amp * 0.4)) / len; let f = u - u.floor();
                    let c = if f < 0.74 { f / 0.74 } else { (1.0 - f) / 0.26 };
                    let c = if f < 0.74 { c * c * (3.0 - 2.0 * c) * 0.55 + c * 0.45 } else { c * c * (3.0 - 2.0 * c) };
                    let fade = 0.25 + 0.75 * smooth(-0.55, 0.35, dune.at(x * 1.7 + 300.0 * amp, z * 1.7));
                    y += c * amp * fade * 13.0;
                }
                y *= lerp(0.45, 1.25, smooth(150.0, 700.0, d));
                y += dune.at(x + 900.0, z) * 9.0 + ridge.at(x, z) * 0.9;
                let mut rm = 0f32;
                let m = mesa.at(x + 5000.0, z - 3000.0);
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
                let edge = x.abs().max(z.abs());
                if edge > 890.0 {
                    let wl = ((edge + rk.at(x, z) * 45.0 - gully(x, z) * 34.0 - 928.0) / 72.0).clamp(0.0, 1.0);
                    let mut hh = 80.0 + 48.0 * rk.at(x * 0.7, z * 0.7); hh += gully(x * 0.6 + 40.0, z * 0.6) * -22.0;
                    y += ledges(cliff(wl) * hh, 8.5, 0.70) - wl * gully(x * 2.1, z * 2.1) * 5.0; rm = rm.max(smooth(0.03, 0.3, wl));
                }
                let mut flat = 0f32;
                if d < plateau_r + 32.0 {
                    let pn = rk.at(x * 1.4, z * 1.4) * 10.0; flat = 1.0 - smooth(plateau_r - 22.0, plateau_r + 14.0, d + pn);
                }
                for (k, g) in e.iter().enumerate() {
                    if k == 0 { continue; }
                    let od = dist(x, z, g.out);
                    if od < outpost_r + 30.0 { let pn = rk.at(x * 1.4, z * 1.4) * 5.0; flat = flat.max(1.0 - smooth(outpost_r - 6.0, outpost_r + 18.0, od + pn)); }
                }
                if flat > 0.0 { y = lerp(y, plateau_h, flat); rm = rm.max(smooth(0.25, 0.6, flat)); }
                y += fine.at(x, z) * 0.16 * (1.0 - flat);
                hs[i] = y; rs[i] = (rm.clamp(0.0, 1.0) * 255.0) as u8;
            }
            (hs, rs)
        }).collect();
        self.h = Vec::with_capacity(N * N); self.rock = Vec::with_capacity(N * N);
        for (a, b) in rows { self.h.extend(a); self.rock.extend(b); }
    }

    #[func]
    pub fn height(&self, x: f32, z: f32) -> f32 {
        level(&self.h, x, z)
    }
    #[func]
    pub fn normal(&self, x: f32, z: f32) -> Vector3 {
        Vector3::new(self.height(x - 1.5, z) - self.height(x + 1.5, z), 3.0, self.height(x, z - 1.5) - self.height(x, z + 1.5)).normalized()
    }
    #[func]
    pub fn is_rock(&self, x: f32, z: f32) -> bool { self.rock_at(x, z) > 110 }
    pub fn rock_at(&self, x: f32, z: f32) -> u8 {
        let i = ((x + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; let j = ((z + HALF) / STEP + 0.5).clamp(0.0, N as f32 - 1.0) as usize; self.rock[j * N + i]
    }
    #[func]
    fn peak(&self) -> Vector2 {
        let mut b = (-1e9f32, 0, 0);
        for j in (80..N - 80).step_by(3) { for i in (80..N - 80).step_by(3) { if self.h[j * N + i] > b.0 { b = (self.h[j * N + i], i, j); } } }
        Vector2::new(b.1 as f32 * STEP - HALF, b.2 as f32 * STEP - HALF)
    }
    #[func]
    fn heights_bytes(&self) -> PackedByteArray { let v: Vec<u8> = self.h.iter().flat_map(|f| f.to_le_bytes()).collect(); PackedByteArray::from(v) }
    #[func]
    fn rock_bytes(&self) -> PackedByteArray { PackedByteArray::from(self.rock.clone()) }
    /// What the desert shader knows about the ground, 1024 x 1024 at 2 m, so that shading stays sharp where the mesh is coarse.
    /// Four half floats: normal x and z, how hollow it is in metres, and for rock its height above the sand at its foot in units of 16 m.
    #[func]
    fn ground(&self) -> PackedByteArray {
        let (h, rock) = (&self.h[..], &self.rock[..]); let lim = N as i64 - 1; let at = |i: i64, j: i64| h[(j.clamp(0, lim) * N as i64 + i.clamp(0, lim)) as usize];
        let mut foot: Vec<f32> = (0..N * N).map(|k| if rock[k] < 60 { h[k] } else { f32::MAX }).collect();
        for _ in 0..6 { let old = foot.clone(); foot.par_chunks_mut(N).enumerate().for_each(|(j, row)| for (i, v) in row.iter_mut().enumerate() { if *v == f32::MAX {
            for b in j.max(1) - 1..=(j + 1).min(N - 1) { for a in i.max(1) - 1..=(i + 1).min(N - 1) { *v = v.min(old[b * N + a]); } }
        } }); }
        let rows: Vec<Vec<u8>> = (0..N as i64 - 1).into_par_iter().map(|j| (0..N as i64 - 1).flat_map(|i| {
            let n = Vector3::new(at(i - 1, j) - at(i + 1, j), 2.0 * STEP, at(i, j - 1) - at(i, j + 1)).normalized(); let l = 3; let cav = (at(i - l, j) + at(i + l, j) + at(i, j - l) + at(i, j + l)) * 0.25 - at(i, j);
            let above = ((at(i, j) - foot[j as usize * N + i as usize]) / 16.0).clamp(0.0, 1.0); [half(n.x), half(n.z), half(cav), half(above)].concat()
        }).collect()).collect();
        PackedByteArray::from(rows.concat())
    }
    /// When the sun reaches each spot and when it leaves, 512 x 512, two bytes from sunrise 0 to sunset 255. Long shadows for the
    /// whole planet at the price of one texture read. The sun's way is Data.sun_dir.
    #[func]
    fn sunlit(&self) -> PackedByteArray {
        let hs = &self.h[..]; let top = hs.iter().fold(0f32, |a, b| a.max(*b)); let half_day = std::f32::consts::FRAC_PI_2; const K: usize = 24;
        let way: Vec<Vector3> = (0..=K * 8).map(|i| { let a = i as f32 / (K * 8) as f32 * half_day; Vector3::new(a.cos() * 0.92, a.sin() * 0.86, 0.42 + 0.10 * a.sin()).normalized() }).collect();
        let sees = |x: f32, y: f32, z: f32, i: usize, side: f32| { let d = way[i]; let (mut t, mut step) = (5.0f32, 4.0f32); loop {
            let (px, py, pz) = (x + d.x * side * t, y + d.y * t, z + d.z * t); if py > top || px.abs() > HALF || pz.abs() > HALF { return true; }
            if level(hs, px, pz) > py { return false; } t += step; step = (step * 1.05).min(12.0);
        } };
        let rows: Vec<Vec<u8>> = (0..512usize).into_par_iter().map(|j| (0..512usize).flat_map(|i| {
            let (x, z) = (i as f32 * 4.0 - HALF + 2.0, j as f32 * 4.0 - HALF + 2.0); let y = level(hs, x, z) + 0.6;
            let first = |side: f32| { let mut b = 1; while b < K && !sees(x, y, z, b * 8, side) { b += 1; } let (mut lo, mut hi) = ((b - 1) * 8, b * 8); while hi - lo > 1 { let m = (lo + hi) / 2; if sees(x, y, z, m, side) { hi = m } else { lo = m } } hi as f32 / (K * 16) as f32 };
            [(first(1.0) * 255.0) as u8, ((1.0 - first(-1.0)) * 255.0) as u8]
        }).collect()).collect();
        PackedByteArray::from(rows.concat())
    }
    /// Highest minus lowest point of every chunk, see `chunks`: cliffs keep their outline further away than dunes.
    #[func]
    fn relief(&self, at: PackedInt32Array, cells: i64) -> PackedFloat32Array {
        PackedFloat32Array::from(at.as_slice().chunks(2).map(|c| { let (mut a, mut b) = (f32::MAX, f32::MIN); for j in 0..=cells { for i in 0..=cells { let v = self.h[((c[1] as i64 + j) * N as i64 + c[0] as i64 + i) as usize]; a = a.min(v); b = b.max(v); } } b - a }).collect::<Vec<_>>())
    }
    /// Whole planet as one triangle mesh for ray tracing: [positions f32x3, normals f32x3, indices u32].
    /// Rock is marked by a half length normal, so the hit shader needs no extra buffer.
    #[func]
    fn rt_mesh(&self, stride: i64) -> VarArray {
        let st = stride.max(1) as usize; let n = (N - 1) / st + 1; let (mut v, mut no, mut ix) = (Vec::<f32>::with_capacity(n * n * 3), Vec::<f32>::with_capacity(n * n * 3), Vec::<u32>::with_capacity(n * n * 6));
        for j in 0..n { for i in 0..n {
            let (x, z) = (i as f32 * st as f32 * STEP - HALF, j as f32 * st as f32 * STEP - HALF); let q = self.normal(x, z) * if self.rock_at(x, z) > 110 { 0.5 } else { 1.0 };
            v.extend([x, self.h[(j * st) * N + i * st], z]); no.extend([q.x, q.y, q.z]);
            if i + 1 < n && j + 1 < n { let a = (j * n + i) as u32; let b = a + n as u32; ix.extend([a, a + 1, b, a + 1, b + 1, b]); }
        } }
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
            let (x, z) = (i as f32 * k * STEP - HALF, j as f32 * k * STEP - HALF); let d = self.normal(x, z).dot(Vector3::new(-0.62, 0.5, -0.6)).max(0.0); let r = self.rock_at(x, z) as f32 / 255.0; let l = 0.42 + d * 1.05;
            for c in [lerp(0.50, 0.29, r), lerp(0.385, 0.20, r), lerp(0.275, 0.14, r)] { v.push((c * l * 255.0).clamp(0.0, 255.0) as u8); }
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
        made.into_iter().map(|(v, no, co)| {
            let mut r = VarArray::new(); r.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
            r.set(ArrayType::VERTEX.ord() as usize, &PackedVector3Array::from(v).to_variant()); r.set(ArrayType::NORMAL.ord() as usize, &PackedVector3Array::from(no).to_variant());
            r.set(ArrayType::COLOR.ord() as usize, &PackedColorArray::from(co).to_variant()); r.set(ArrayType::INDEX.ord() as usize, &ix); r.to_variant()
        }).collect()
    }
    /// First point where a ray meets the ground, or an all-INF vector.
    #[func]
    fn raycast(&self, o: Vector3, d: Vector3, max: f32) -> Vector3 {
        let mut t = 0.0; let mut last = 0.0;
        while t < max {
            let p = o + d * t; let g = p.y - self.height(p.x, p.z);
            if g <= 0.0 { let (mut a, mut b) = (last, t); for _ in 0..12 { let m = (a + b) * 0.5; let q = o + d * m; if q.y > self.height(q.x, q.z) { a = m } else { b = m } } return o + d * b; }
            last = t; t += (g * 0.5).clamp(0.25, 12.0);
        }
        Vector3::new(f32::INFINITY, f32::INFINITY, f32::INFINITY)
    }
}
