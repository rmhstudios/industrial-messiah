//! Reactive sand. A scrolling height field around the camera that feet, tracks, hulls and worms press into and the
//! wind slowly fills back in, plus a coarse map of the whole planet that remembers where traffic wore the ripples away.
//! Both live in tiles. Only tiles that changed are worked on and uploaded, so untouched desert costs nothing.
use godot::prelude::*;

const T: i32 = 192; // texels per tile side
const B: i32 = T + 2; // with one texel of the neighbours around it, so the graphics card can blend across seams
const FLAT: f32 = 0.002; // metres. Below this a print is gone
const TT: i32 = 128; // same for the traffic map
const TB: i32 = TT + 2;
const TN: i32 = 1024;

#[derive(Default, Clone, Copy)]
struct Tile {
    live: bool,
    dirty: bool,
    age: f32,
}

/// A freshly pressed patch whose edges still slide.
#[derive(Clone, Copy)]
struct Loose {
    i0: i32,
    i1: i32,
    j0: i32,
    j1: i32,
    left: f32,
}
const REPOSE: f32 = 0.60; // tan of the steepest slope dry sand can hold
const SLIDE: f32 = 1.8; // seconds a patch is followed

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeSand {
    n: i32,
    side: i32,
    texel: f32,
    ox: i32,
    oz: i32,
    d: Vec<f32>,
    tiles: Vec<Tile>,
    next: usize,
    all: bool,
    loose: Vec<Loose>,
    flip: bool,
    base: Base<RefCounted>,
}
impl NativeSand {
    fn ix(&self, i: i32, j: i32) -> usize {
        (j.rem_euclid(self.n) * self.n + i.rem_euclid(self.n)) as usize
    }
    fn tile(&self, i: i32, j: i32) -> usize {
        (j.rem_euclid(self.n) / T * self.side + i.rem_euclid(self.n) / T) as usize
    }
    /// Every tile that holds or borders on the texels i0..=i1, j0..=j1.
    fn touch(&mut self, i0: i32, i1: i32, j0: i32, j1: i32) {
        let mut j = j0 - 1;
        loop {
            let mut i = i0 - 1;
            loop {
                let k = self.tile(i, j);
                let t = &mut self.tiles[k];
                if !t.live {
                    t.live = true;
                    t.age = 0.0;
                }
                t.dirty = true;
                if i == i1 + 1 {
                    break;
                }
                i = (i + T).min(i1 + 1);
            }
            if j == j1 + 1 {
                break;
            }
            j = (j + T).min(j1 + 1);
        }
    }
    fn clear(&mut self, is: std::ops::Range<i32>, js: std::ops::Range<i32>) {
        for j in js {
            let mut i = is.start;
            while i < is.end {
                let k = self.tile(i, j);
                let end = (i + T - i.rem_euclid(T)).min(is.end);
                if self.tiles[k].live {
                    for q in i..end {
                        let c = self.ix(q, j);
                        self.d[c] = 0.0;
                    }
                    self.tiles[k].dirty = true;
                }
                i = end;
            }
        }
    }
}
impl NativeSand {
    /// Whatever stands steeper than sand can runs downhill, grain for grain: nothing is lost, walls slump, holes fill from the rim.
    fn slump(&mut self, dt: f32) {
        let hold = REPOSE * self.texel;
        let k = (1.0 - (-dt * 9.0).exp()) * 0.25;
        let mut ls = std::mem::take(&mut self.loose);
        self.flip = !self.flip;
        let n = self.n;
        for l in &mut ls {
            l.left -= dt;
            let (i0, i1, j0, j1) =
                (l.i0.max(self.ox), l.i1.min(self.ox + n - 2), l.j0.max(self.oz), l.j1.min(self.oz + n - 2));
            if i0 > i1 || j0 > j1 {
                l.left = 0.0;
                continue;
            }
            let mut most = 0.0f32;
            for a in j0..=j1 {
                let j = if self.flip { a } else { j0 + j1 - a };
                for b in i0..=i1 {
                    let i = if self.flip { b } else { i0 + i1 - b };
                    let o = self.ix(i, j);
                    for q in [self.ix(i + 1, j), self.ix(i, j + 1)] {
                        let d = self.d[o] - self.d[q];
                        let over = d.abs() - hold;
                        if over > 0.0 {
                            let m = over * k * d.signum();
                            self.d[o] -= m;
                            self.d[q] += m;
                            most = most.max(m.abs());
                        }
                    }
                }
            }
            if most > 0.00025 {
                self.touch(i0, i1 + 1, j0, j1 + 1);
            } else {
                l.left = 0.0;
            }
        }
        ls.retain(|l| l.left > 0.0);
        self.loose = ls;
    }
}
#[godot_api]
impl NativeSand {
    /// n must be a multiple of 192.
    #[func]
    fn setup(&mut self, n: i64, texel: f32) {
        self.n = n as i32;
        self.side = self.n / T;
        self.texel = texel;
        self.d = vec![0.0; (n * n) as usize];
        self.tiles = vec![Tile::default(); (self.side * self.side) as usize];
        self.next = 0;
    }
    #[func]
    fn layers(&self) -> i64 {
        self.tiles.len() as i64
    }
    #[constant]
    const TILE: i32 = B;
    /// Re-centre on the camera. The field wraps around, so only newly exposed strips are cleared.
    #[func]
    fn recenter(&mut self, x: f32, z: f32) {
        let (nx, nz) = ((x / self.texel).floor() as i32 - self.n / 2, (z / self.texel).floor() as i32 - self.n / 2);
        let (mx, mz) = (nx - self.ox, nz - self.oz);
        if mx.abs() < 16 && mz.abs() < 16 {
            return;
        }
        let (ox, oz, n) = (self.ox, self.oz, self.n);
        if mx.abs() >= n || mz.abs() >= n {
            self.d.fill(0.0);
            for t in &mut self.tiles {
                t.dirty |= t.live;
                t.live = false;
            }
            self.all = true;
        } else {
            self.clear(if mx > 0 { ox + n..nx + n } else { nx..ox }, 0..n);
            self.clear(0..n, if mz > 0 { oz + n..nz + n } else { nz..oz });
        }
        self.ox = nx;
        self.oz = nz;
    }
    #[func]
    fn window(&self) -> Vector4 {
        Vector4::new(self.ox as f32 * self.texel, self.oz as f32 * self.texel, self.n as f32 * self.texel, self.texel)
    }
    /// Rings of small waves around something that drums on the ground.
    #[func]
    fn ripple(&mut self, x: f32, z: f32, r: f32, long: f32, high: f32) {
        let q = |v: f32| (v / self.texel).floor() as i32;
        let (j0, j1, i0, i1) = (
            q(z - r).max(self.oz),
            q(z + r).min(self.oz + self.n - 1),
            q(x - r).max(self.ox),
            q(x + r).min(self.ox + self.n - 1),
        );
        if j0 > j1 || i0 > i1 {
            return;
        }
        for j in j0..=j1 {
            for i in i0..=i1 {
                let (dx, dz) = ((i as f32 + 0.5) * self.texel - x, (j as f32 + 0.5) * self.texel - z);
                let e = (dx * dx + dz * dz).sqrt();
                if e >= r {
                    continue;
                }
                let fade = 1.0 - e / r;
                let bend = (dx.atan2(dz) * 3.0 + e).sin() * 0.05 + (dx.atan2(dz) * 7.0 - e * 2.0).sin() * 0.025;
                let want = ((e + bend) / long * std::f32::consts::TAU).cos() * high * fade * fade.sqrt();
                let k = self.ix(i, j);
                self.d[k] += (want - self.d[k]) * 0.45 * fade.sqrt();
            }
        }
        self.touch(i0, i1, j0, j1);
    }
    /// Press an oriented ellipse into the sand, or a straight bar with round ends if it is over three times as wide as long (track plates). depth in metres (negative piles up); displaced sand forms a rim.
    #[func]
    fn stamp(&mut self, x: f32, z: f32, yaw: f32, half_w: f32, half_l: f32, depth: f32, rim: f32) {
        let (s, c) = yaw.sin_cos();
        let r = half_w.max(half_l) * 1.7 + self.texel;
        let q = |v: f32| (v / self.texel).floor() as i32;
        let (j0, j1, i0, i1) = (
            q(z - r).max(self.oz),
            q(z + r).min(self.oz + self.n - 1),
            q(x - r).max(self.ox),
            q(x + r).min(self.ox + self.n - 1),
        );
        if j0 > j1 || i0 > i1 {
            return;
        }
        for j in j0..=j1 {
            for i in i0..=i1 {
                let (dx, dz) = ((i as f32 + 0.5) * self.texel - x, (j as f32 + 0.5) * self.texel - z);
                let (u, b) = (dx * c - dz * s, (dx * s + dz * c) / half_l);
                let a = if half_w > half_l * 3.0 { (u.abs() - half_w + half_l).max(0.0) / half_l } else { u / half_w };
                let e = (a * a + b * b).sqrt();
                if e > 1.7 {
                    continue;
                }
                let k = self.ix(i, j);
                if e < 1.0 {
                    let t = -depth * (1.0 - e.powi(4));
                    self.d[k] = if depth > 0.0 { self.d[k].min(t.max(self.d[k] - depth)) } else { self.d[k].max(t) };
                } else {
                    let t = 1.0 - (e - 1.0) / 0.7;
                    let v = rim * t * (1.0 - t) * 4.0;
                    if self.d[k] < v {
                        self.d[k] += (v - self.d[k]) * 0.6;
                    }
                }
            }
        }
        self.touch(i0, i1, j0, j1);
        if depth.abs() < 0.015 {
            return;
        }
        if self.loose.len() >= 48 {
            self.loose.remove(0);
        }
        self.loose.push(Loose { i0, i1, j0, j1, left: SLIDE });
    }
    /// Wind fills prints, `rate` per second, a few tiles each frame in turn. Returns the tiles to upload, at most `most`.
    #[func]
    fn step(&mut self, dt: f32, rate: f32, most: i64) -> PackedInt32Array {
        self.slump(dt.min(0.05));
        let m = self.tiles.len();
        let mut turns = self.tiles.iter().filter(|t| t.live).count().div_ceil(20);
        for t in &mut self.tiles {
            t.age += dt * rate;
        }
        for _ in 0..m {
            if turns == 0 {
                break;
            }
            let k = self.next;
            self.next = (self.next + 1) % m;
            if !self.tiles[k].live {
                continue;
            }
            turns -= 1;
            if self.tiles[k].age < 0.002 {
                continue;
            }
            let f = (-self.tiles[k].age).exp();
            let (tx, ty) = (k as i32 % self.side * T, k as i32 / self.side * T);
            let mut top = 0.0f32;
            for j in ty..ty + T {
                let o = (j * self.n + tx) as usize;
                for v in &mut self.d[o..o + T as usize] {
                    *v *= f;
                    top = top.max(v.abs());
                }
            }
            if top < FLAT {
                for j in ty..ty + T {
                    let o = (j * self.n + tx) as usize;
                    self.d[o..o + T as usize].fill(0.0);
                }
                self.tiles[k].live = false;
            }
            self.tiles[k].age = 0.0;
            self.tiles[k].dirty = true;
        }
        let most = if std::mem::take(&mut self.all) { m } else { most as usize };
        (0..m).map(|i| (i + self.next) % m).filter(|i| self.tiles[*i].dirty).map(|i| i as i32).take(most).collect()
        // starting somewhere else each time, so none waits forever
    }
    /// One tile with its border. R8: 128 = flat, 1 unit = `range`/127 m.
    #[func]
    fn bytes(&mut self, tile: i64, range: f32) -> PackedByteArray {
        let t = tile as i32;
        self.tiles[tile as usize].dirty = false;
        let k = 127.0 / range;
        let (tx, ty) = (t % self.side * T, t / self.side * T);
        let mut out = Vec::with_capacity((B * B) as usize);
        let px = |v: f32| (v * k + 128.0) as u8;
        for j in ty - 1..=ty + T {
            out.push(px(self.d[self.ix(tx - 1, j)]));
            let o = self.ix(tx, j);
            out.extend(self.d[o..o + T as usize].iter().map(|v| px(*v)));
            out.push(px(self.d[self.ix(tx + T, j)]));
        }
        PackedByteArray::from(out)
    }
}

/// Where traffic has worn the wind ripples away. One byte per 2 m, whole planet, 8 x 8 tiles.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTraffic {
    #[init(val = vec![0; (TN * TN) as usize])]
    d: Vec<u8>,
    #[init(val = [false; 64])]
    dirty: [bool; 64],
    base: Base<RefCounted>,
}
impl NativeTraffic {
    /// 0..1: how worn the ground is here.
    pub fn worn(&self, x: f32, z: f32) -> f32 {
        let i = (((x + 1024.0) * 0.5) as i32).clamp(0, TN - 1);
        let j = (((z + 1024.0) * 0.5) as i32).clamp(0, TN - 1);
        self.d[(j * TN + i) as usize] as f32 / 255.0
    }
}
#[godot_api]
impl NativeTraffic {
    #[constant]
    const TILE: i32 = TB;
    #[func]
    fn scuff(&mut self, x: f32, z: f32, r: f32, k: f32) {
        let (cx, cy, n) = (((x + 1024.0) * 0.5) as i32, ((z + 1024.0) * 0.5) as i32, (r * 0.5).ceil() as i32);
        for j in (cy - n).max(0)..=(cy + n).min(TN - 1) {
            for i in (cx - n).max(0)..=(cx + n).min(TN - 1) {
                let f = 1.0 - (((i - cx).pow(2) + (j - cy).pow(2)) as f32).sqrt() / (n as f32 + 1.0);
                let o = (j * TN + i) as usize;
                let v = (self.d[o] as i32 + (255.0 * k * f).max(0.0) as i32).min(255) as u8;
                if v == self.d[o] {
                    continue;
                }
                self.d[o] = v;
                for (a, b) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] {
                    let (p, q) = ((i + a).clamp(0, TN - 1) / TT, (j + b).clamp(0, TN - 1) / TT);
                    self.dirty[(q * 8 + p) as usize] = true;
                }
            }
        }
    }
    /// One changed tile, or -1.
    #[func]
    fn changed(&self) -> i64 {
        self.dirty.iter().position(|d| *d).map_or(-1, |i| i as i64)
    }
    #[func]
    fn bytes(&mut self, tile: i64) -> PackedByteArray {
        self.dirty[tile as usize] = false;
        let (tx, ty) = (tile as i32 % 8 * TT, tile as i32 / 8 * TT);
        let mut out = Vec::with_capacity((TB * TB) as usize);
        for j in ty - 1..=ty + TT {
            for i in tx - 1..=tx + TT {
                out.push(self.d[(j.clamp(0, TN - 1) * TN + i.clamp(0, TN - 1)) as usize]);
            }
        }
        PackedByteArray::from(out)
    }
}
