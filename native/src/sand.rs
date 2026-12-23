//! Reactive sand. A scrolling height field around the camera that feet, tracks, hulls and worms press into and the
//! wind slowly fills back in. Sampled by the terrain shader for displacement, normals and darker damp sand.
use godot::prelude::*;
use rayon::prelude::*;

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeSand {
    n: i32, texel: f32, ox: i32, oz: i32, d: Vec<f32>, #[var] dirty: bool, quiet: f32,
    base: Base<RefCounted>,
}
impl NativeSand { fn ix(&self, i: i32, j: i32) -> usize { (j.rem_euclid(self.n) * self.n + i.rem_euclid(self.n)) as usize } }
#[godot_api]
impl NativeSand {
    #[func] fn setup(&mut self, n: i64, texel: f32) { self.n = n as i32; self.texel = texel; self.d = vec![0.0; (n * n) as usize]; self.dirty = true; self.quiet = 1e9; }
    /// Re-centre on the camera. The texture is toroidal, so only newly exposed rows are cleared.
    #[func]
    fn recenter(&mut self, x: f32, z: f32) {
        let (nx, nz) = ((x / self.texel).floor() as i32 - self.n / 2, (z / self.texel).floor() as i32 - self.n / 2); let (mx, mz) = (nx - self.ox, nz - self.oz); if mx.abs() < 16 && mz.abs() < 16 { return; }
        if mx.abs() >= self.n || mz.abs() >= self.n { self.d.iter_mut().for_each(|v| *v = 0.0); } else {
            let xs = if mx > 0 { self.ox + self.n..nx + self.n } else { nx..self.ox }; for i in xs { for j in 0..self.n { let k = self.ix(i, j); self.d[k] = 0.0; } }
            let zs = if mz > 0 { self.oz + self.n..nz + self.n } else { nz..self.oz }; for j in zs { for i in 0..self.n { let k = self.ix(i, j); self.d[k] = 0.0; } }
        }
        self.ox = nx; self.oz = nz; self.dirty = true;
    }
    #[func] fn window(&self) -> Vector4 { Vector4::new(self.ox as f32 * self.texel, self.oz as f32 * self.texel, self.n as f32 * self.texel, self.texel) }
    /// Press an oriented ellipse into the sand. depth in metres (negative piles up); displaced sand forms a rim.
    #[func]
    fn stamp(&mut self, x: f32, z: f32, yaw: f32, half_w: f32, half_l: f32, depth: f32, rim: f32) {
        let (s, c) = yaw.sin_cos(); let r = half_w.max(half_l) * 1.7 + self.texel; let q = |v: f32| (v / self.texel).floor() as i32;
        for j in q(z - r).max(self.oz)..=q(z + r).min(self.oz + self.n - 1) { for i in q(x - r).max(self.ox)..=q(x + r).min(self.ox + self.n - 1) {
            let (dx, dz) = ((i as f32 + 0.5) * self.texel - x, (j as f32 + 0.5) * self.texel - z); let (a, b) = ((dx * c - dz * s) / half_w, (dx * s + dz * c) / half_l); let e = (a * a + b * b).sqrt(); if e > 1.7 { continue; }
            let k = self.ix(i, j);
            if e < 1.0 { let t = -depth * (1.0 - e.powi(4)); self.d[k] = if depth > 0.0 { self.d[k].min(t.max(self.d[k] - depth)) } else { self.d[k].max(t) }; }
            else { let t = 1.0 - (e - 1.0) / 0.7; let v = rim * t * (1.0 - t) * 4.0; if self.d[k] < v { self.d[k] += (v - self.d[k]) * 0.6; } }
        } }
        self.dirty = true; self.quiet = 0.0;
    }
    /// Wind fills prints. `rate` 1/s, `shake` 0..1 levels loose sand faster near machinery.
    #[func]
    fn relax(&mut self, dt: f32, rate: f32) {
        self.quiet += dt; if self.quiet > 6.0 / rate.max(1e-3) { return; }
        let k = (-dt * rate).exp(); self.d.par_chunks_mut(16384).for_each(|c| for v in c { *v *= k; }); self.dirty = true;
    }
    /// R8: 128 = flat, 1 unit = `range`/127 m.
    #[func]
    fn bytes(&mut self, range: f32) -> PackedByteArray { self.dirty = false; let k = 127.0 / range; let mut out = vec![0u8; self.d.len()]; out.par_chunks_mut(16384).zip(self.d.par_chunks(16384)).for_each(|(o, d)| for (a, b) in o.iter_mut().zip(d) { *a = (b * k + 128.0) as u8; }); PackedByteArray::from(out) }
    #[func] fn depth_at(&self, x: f32, z: f32) -> f32 { let (i, j) = ((x / self.texel).floor() as i32, (z / self.texel).floor() as i32); if i < self.ox || j < self.oz || i >= self.ox + self.n || j >= self.oz + self.n { 0.0 } else { self.d[self.ix(i, j)] } }
}
