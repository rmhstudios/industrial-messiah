//! Capes. A grid of points held together by distances (position based dynamics), hung from the shoulders, pushed out of
//! the body, limbs, pack and ground, and caught by the wind. Runs in world space, so running, turning and falling move it
//! by themselves. The figure shader draws it as a smooth surface through these points (shaders/surf.gdshaderinc).
use godot::prelude::*;

pub const COLS: usize = 17;
pub const ROWS: usize = 21;
pub const N: usize = COLS * ROWS;
pub const LENGTH: f32 = 1.16;
const GAP: f32 = 0.022; // room between body and cloth
pub const STEP: f32 = 1.0 / 120.0; // for the ones close to you, twice as long for the others
thread_local! { static HEM: [Vector3; COLS] = std::array::from_fn(hem); }

/// Joint, ends in the rest pose, radius.
pub type Limb = (usize, [f32; 3], [f32; 3], f32);
pub const LIMBS: [Limb; 18] = [
    (1, [-0.065, 1.38, 0.0], [-0.055, 1.12, 0.0], 0.125),
    (1, [0.065, 1.38, 0.0], [0.055, 1.12, 0.0], 0.125),
    (1, [-0.17, 1.445, 0.0], [0.17, 1.445, 0.0], 0.088),
    (0, [-0.07, 0.98, 0.01], [0.07, 0.98, 0.01], 0.142),
    (1, [-0.055, 1.35, 0.198], [-0.055, 1.17, 0.208], 0.052),
    (1, [0.055, 1.35, 0.198], [0.055, 1.17, 0.208], 0.052),
    (2, [0.0, 1.64, 0.02], [0.0, 1.72, 0.0], 0.135),
    (0, [0.225, 0.95, 0.10], [0.225, 0.90, 0.01], 0.062),
    (4, [-0.208, 1.44, 0.0], [-0.238, 1.16, 0.0], 0.072),
    (8, [0.208, 1.44, 0.0], [0.238, 1.16, 0.0], 0.072),
    (5, [-0.238, 1.16, 0.0], [-0.24, 0.84, -0.03], 0.058),
    (9, [0.238, 1.16, 0.0], [0.24, 0.84, -0.03], 0.058),
    (6, [-0.095, 0.93, 0.0], [-0.10, 0.52, -0.01], 0.092),
    (10, [0.095, 0.93, 0.0], [0.10, 0.52, -0.01], 0.092),
    (7, [-0.10, 0.52, -0.01], [-0.10, 0.12, 0.02], 0.070),
    (11, [0.10, 0.52, -0.01], [0.10, 0.12, 0.02], 0.070),
    (14, [-0.10, 0.06, 0.05], [-0.115, 0.05, -0.15], 0.050),
    (15, [0.10, 0.06, 0.05], [0.115, 0.05, -0.15], 0.050),
];

fn width(row: usize) -> f32 {
    let k = row as f32 / (ROWS - 1) as f32;
    0.62 + 0.46 * k.powf(0.8)
} // cut like a segment of a circle
/// Where the cape is sewn to the shoulders, in the rest pose, resting on them. Column 0 is the left clasp, the middle column the neck.
fn hem(c: usize) -> Vector3 {
    let k = c as f32 / (COLS - 1) as f32 * 2.0 - 1.0;
    let a = k * 1.72;
    let mut p = Vector3::new(a.sin() * 0.195, 1.500 + 0.035 * a.cos().max(0.0), a.cos() * 0.120 + 0.012);
    for _ in 0..3 {
        for &(j, a, b, r) in &LIMBS {
            if j != 1 {
                continue;
            }
            let (a, b) = (Vector3::from_array(a), Vector3::from_array(b));
            let ab = b - a;
            let q = a + ab * ((p - a).dot(ab) / ab.length_squared()).clamp(0.0, 1.0);
            let d = p - q;
            if d.length() < r + GAP {
                p = q + d.normalized() * (r + GAP);
            }
        }
    }
    p
}

/// Points as one list per axis, so the processor moves four to eight of them at once.
#[derive(Clone)]
struct Pts {
    x: [f32; N],
    y: [f32; N],
    z: [f32; N],
}
impl Pts {
    fn new() -> Self {
        Self { x: [0.0; N], y: [0.0; N], z: [0.0; N] }
    }
    fn at(&self, i: usize) -> Vector3 {
        Vector3::new(self.x[i], self.y[i], self.z[i])
    }
    fn set(&mut self, i: usize, v: Vector3) {
        self.x[i] = v.x;
        self.y[i] = v.y;
        self.z[i] = v.z;
    }
    fn fine(&self) -> bool {
        self.x.iter().chain(&self.y).chain(&self.z).fold(0.0f32, |a, v| a + v * 0.0) == 0.0
    }
}
/// Pulls point k + da of row a and k + db of row b, `rows` further down, towards their distance. No two of these ties share a point.
#[inline(always)]
fn tie(p: &mut Pts, a: usize, da: usize, rows: usize, db: usize, n: usize, len: f32, soft: f32) {
    let (wa, wb) = if a == 0 { (0.0, soft) } else { (soft * 0.5, soft * 0.5) };
    let cut = (a + rows) * COLS;
    let s = a * COLS + da;
    let e = db;
    let (ax, bx) = p.x.split_at_mut(cut);
    let (ay, by) = p.y.split_at_mut(cut);
    let (az, bz) = p.z.split_at_mut(cut);
    let (ax, ay, az, bx, by, bz) = (
        &mut ax[s..s + n],
        &mut ay[s..s + n],
        &mut az[s..s + n],
        &mut bx[e..e + n],
        &mut by[e..e + n],
        &mut bz[e..e + n],
    );
    for i in 0..n {
        let (x, y, z) = (bx[i] - ax[i], by[i] - ay[i], bz[i] - az[i]);
        let l = (x * x + y * y + z * z + 1e-12).sqrt();
        let k = (l - len) / l;
        let (u, v) = (k * wa, k * wb);
        ax[i] += x * u;
        ay[i] += y * u;
        az[i] += z * u;
        bx[i] -= x * v;
        by[i] -= y * v;
        bz[i] -= z * v;
    }
}
/// Ties along a row to the neighbour `gap` columns on: first every other one, then the rest.
#[inline(always)]
fn along(p: &mut Pts, r: usize, gap: usize, len: f32, soft: f32, both: bool) {
    let s = r * COLS;
    let n = COLS - gap;
    for turn in 0..if both { 2 } else { 1 } {
        let (x, y, z) = (&mut p.x[s..s + COLS], &mut p.y[s..s + COLS], &mut p.z[s..s + COLS]);
        let (mut mx, mut my, mut mz) = ([0f32; COLS + 2], [0f32; COLS + 2], [0f32; COLS + 2]);
        for c in 0..n {
            let (a, b, d) = (x[c + gap] - x[c], y[c + gap] - y[c], z[c + gap] - z[c]);
            let l = (a * a + b * b + d * d + 1e-12).sqrt();
            let on = if !both || c & 1 == turn { 0.5 } else { 0.0 };
            let k = (l - len) / l * soft * on;
            mx[c + gap] = a * k;
            my[c + gap] = b * k;
            mz[c + gap] = d * k;
        }
        for c in 0..n {
            x[c] += mx[c + gap];
            y[c] += my[c + gap];
            z[c] += mz[c + gap];
        }
        for c in gap..COLS {
            x[c] -= mx[c];
            y[c] -= my[c];
            z[c] -= mz[c];
        }
    }
}
/// Good to a thousandth, and works on many numbers at once.
#[inline(always)]
fn wave(x: f32) -> f32 {
    let k = x * (0.5 / std::f32::consts::PI);
    let k = k - ((k + 12_582_912.0) - 12_582_912.0);
    let y = k * (8.0 - 16.0 * k.abs());
    y * (0.775 + 0.225 * y.abs())
}

/// Ground as a plane: a point on it (x, z, height) and how much it rises along x and z.
pub type Floor = [f32; 5];
/// wet: how much of it is under water, 0 to 1. There it weighs next to nothing and no wind blows.
pub struct Cape {
    p: Pts,
    q: Pts,
    pins: [Vector3; COLS],
    limb: [(Vector3, Vector3); LIMBS.len()],
    fresh: bool,
    leapt: bool,
    t: f32,
    rest: f32,
    pub wet: f32,
}
impl Cape {
    pub fn new() -> Self {
        let z = Vector3::ZERO;
        Self {
            p: Pts::new(),
            q: Pts::new(),
            pins: [z; COLS],
            limb: [(z, z); LIMBS.len()],
            fresh: true,
            leapt: false,
            t: 0.0,
            rest: 0.0,
            wet: 0.0,
        }
    }
    /// The ground under whoever wears it moved, see NativeFigures.carry.
    pub fn carry(&mut self, by: Transform3D) {
        for i in 0..N {
            self.p.set(i, by * self.p.at(i));
            self.q.set(i, by * self.q.at(i));
        }
        for v in &mut self.pins {
            *v = by * *v;
        }
        for (a, b) in &mut self.limb {
            *a = by * *a;
            *b = by * *b;
        }
    }
    /// joints: rest pose to model space. root: model space to world. Moves the cape on by dt, in steps of `h`.
    pub fn step(
        &mut self,
        joints: &[Transform3D],
        root: Transform3D,
        scale: f32,
        wind: Vector3,
        floor: Floor,
        dt: f32,
        h: f32,
    ) {
        let mut pins = [Vector3::ZERO; COLS];
        for (c, x) in pins.iter_mut().enumerate() {
            *x = root * (joints[1] * HEM.with(|h| h[c]));
        }
        let limb = LIMBS.map(|(j, a, b, _)| {
            (root * (joints[j] * Vector3::from_array(a)), root * (joints[j] * Vector3::from_array(b)))
        });
        let moved = pins[COLS / 2].distance_to(self.pins[COLS / 2]);
        let back_in = (root * joints[1]).affine_inverse();
        // Set down somewhere else, or the body passed through the cloth and wears it like an apron: hang it anew.
        // Faster than any cloth could follow, shot from a catapult for example: carry it along for the part it cannot do.
        let most = 0.35 + 32.0 * dt * scale;
        if !self.fresh && moved > most && moved < 4.0 {
            let d = (pins[COLS / 2] - self.pins[COLS / 2]) * (1.0 - most * 0.5 / moved);
            for g in [&mut self.p, &mut self.q] {
                for v in &mut g.x {
                    *v += d.x;
                }
                for v in &mut g.y {
                    *v += d.y;
                }
                for v in &mut g.z {
                    *v += d.z;
                }
            }
            for v in &mut self.pins {
                *v += d;
            }
            for l in &mut self.limb {
                l.0 += d;
                l.1 += d;
            }
        }
        let jump = moved >= 4.0
            || !self.p.fine()
            || [5, 8, 11].iter().all(|r| (back_in * self.p.at(r * COLS + COLS / 2)).z < 0.0);
        if self.fresh || jump {
            let back = (root.basis * Vector3::BACK).normalized();
            let down = Vector3::DOWN.lerp((root.basis * joints[1].basis * Vector3::DOWN).normalized(), self.wet);
            for r in 0..ROWS {
                for c in 0..COLS {
                    let k = r as f32 / (ROWS - 1) as f32;
                    let out = pins[c] - root * (joints[1] * Vector3::new(0.0, 1.5, 0.0));
                    let out = Vector3::new(out.x, 0.0, out.z);
                    self.p.set(
                        r * COLS + c,
                        pins[c] + (down * (LENGTH * k) + out * (k * 0.5) + back * (0.12 * k)) * scale,
                    );
                }
            }
            self.q = self.p.clone();
            self.pins = pins;
            self.limb = limb;
            self.fresh = false;
            for _ in 0..if self.leapt { 4 } else { 40 } {
                self.sub(&pins, &limb, scale, Vector3::ZERO, floor, STEP);
            }
        }
        self.leapt = jump; // carried off faster than cloth can follow, it is hung anew every picture: no use letting it come to rest each time
        let (from, old) = (self.pins, self.limb);
        self.rest += dt;
        let n = ((self.rest / h) as i32).clamp(0, 8);
        self.rest = (self.rest - n as f32 * h).clamp(0.0, h);
        for i in 0..n {
            let k = (i + 1) as f32 / n as f32;
            let mut now = pins;
            for c in 0..COLS {
                now[c] = from[c].lerp(pins[c], k);
            }
            let mut l = limb;
            for (l, (a, b)) in l.iter_mut().zip(old.iter().zip(&limb)) {
                *l = (a.0.lerp(b.0, k), a.1.lerp(b.1, k));
            }
            self.sub(&now, &l, scale, wind, floor, h);
        }
        if n > 0 {
            self.pins = pins;
            self.limb = limb;
        } else {
            for (c, v) in pins.iter().enumerate() {
                self.p.set(c, *v);
            }
        }
    }
    #[allow(clippy::manual_clamp)] // clamp keeps a NaN, max and min turn it into a bound
    fn sub(
        &mut self,
        pins: &[Vector3; COLS],
        limb: &[(Vector3, Vector3)],
        scale: f32,
        wind: Vector3,
        floor: Floor,
        h: f32,
    ) {
        self.t += h;
        let t = self.t;
        let keep = (-1.1 * h).exp() * h;
        let ih = 1.0 / h;
        let hh = h * h;
        let heavy = 9.81 * hh * (1.0 - 0.94 * self.wet);
        let wind = wind * (1.0 - self.wet);
        let o = self.p.clone();
        for r in 1..ROWS {
            let s = r * COLS;
            let under = (r + 1).min(ROWS - 1) * COLS;
            // Neighbours to the left and right, above and below give the side of the cloth, and air pushes on the side it meets.
            let row = |v: &[f32; N]| -> ([f32; COLS], [f32; COLS], [f32; COLS]) {
                let mut a = [0f32; COLS + 2];
                a[1..=COLS].copy_from_slice(&v[s..s + COLS]);
                a[0] = a[1];
                a[COLS + 1] = a[COLS];
                let (mut m, mut w, mut u) = ([0f32; COLS], [0f32; COLS], [0f32; COLS]);
                let (up, dn) = (&v[s - COLS..s], &v[under..under + COLS]);
                for c in 0..COLS {
                    m[c] = a[c + 1];
                    w[c] = a[c + 2] - a[c];
                    u[c] = dn[c] - up[c];
                }
                (m, w, u)
            };
            let ((px, ax, bx), (py, ay, by), (pz, az, bz)) = (row(&o.x), row(&o.y), row(&o.z));
            let (x, y, z) = (&mut self.p.x[s..s + COLS], &mut self.p.y[s..s + COLS], &mut self.p.z[s..s + COLS]);
            let (qx, qy, qz) = (&mut self.q.x[s..s + COLS], &mut self.q.y[s..s + COLS], &mut self.q.z[s..s + COLS]);
            for c in 0..COLS {
                let (vx, vy, vz) = ((px[c] - qx[c]) * ih, (py[c] - qy[c]) * ih, (pz[c] - qz[c]) * ih);
                let (nx, ny, nz) =
                    (ay[c] * bz[c] - az[c] * by[c], az[c] * bx[c] - ax[c] * bz[c], ax[c] * by[c] - ay[c] * bx[c]);
                let il = 1.0 / (nx * nx + ny * ny + nz * nz + 1e-12).sqrt();
                let gust = 1.0
                    + 0.55 * wave(t * 1.9 + px[c] * 0.7 + pz[c] * 0.5)
                    + 0.30 * wave(t * 5.3 + py[c] * 2.3 - px[c] * 1.7);
                let f =
                    ((nx * (wind.x * gust - vx) + ny * (wind.y * gust - vy) + nz * (wind.z * gust - vz)) * il * 2.6)
                        .max(-55.0)
                        .min(55.0)
                        * il
                        * hh;
                qx[c] = px[c];
                qy[c] = py[c];
                qz[c] = pz[c];
                x[c] = px[c] + vx * keep + nx * f;
                y[c] = py[c] + vy * keep + ny * f - heavy;
                z[c] = pz[c] + vz * keep + nz * f;
            }
        }
        for (c, v) in pins.iter().enumerate() {
            self.p.set(c, *v);
            self.q.set(c, *v);
        }
        let near = self.reach(limb, scale);
        let dy = LENGTH / (ROWS - 1) as f32 * scale;
        let p = &mut self.p;
        for round in 0..4 {
            for r in 0..ROWS {
                let w = width(r) / (COLS - 1) as f32 * scale;
                if r > 0 {
                    along(p, r, 1, w, 1.0, true);
                    along(p, r, 2, w * 2.0, 0.06, false);
                }
                if r + 1 < ROWS {
                    let d = (w * w + dy * dy).sqrt();
                    tie(p, r, 0, 1, 0, COLS, dy, 1.0);
                    tie(p, r, 0, 1, 1, COLS - 1, d, 0.35);
                    tie(p, r, 1, 1, 0, COLS - 1, d, 0.35);
                }
                if r + 2 < ROWS {
                    tie(p, r, 0, 2, 0, COLS, dy * 2.0, 0.10);
                }
            }
            // Never longer than it was cut.
            let (tx, ty, tz) = (pins.map(|v| v.x), pins.map(|v| v.y), pins.map(|v| v.z));
            for r in 1..ROWS {
                let far = dy * 1.02 * r as f32;
                let s = r * COLS;
                let (x, y, z) = (&mut p.x[s..s + COLS], &mut p.y[s..s + COLS], &mut p.z[s..s + COLS]);
                for c in 0..COLS {
                    let (a, b, d) = (x[c] - tx[c], y[c] - ty[c], z[c] - tz[c]);
                    let k = (far / (a * a + b * b + d * d + 1e-12).sqrt()).min(1.0);
                    x[c] = tx[c] + a * k;
                    y[c] = ty[c] + b * k;
                    z[c] = tz[c] + d * k;
                }
            }
            if round != 0 {
                push(p, &mut self.q, limb, &near, scale, floor);
            }
        }
    }
    /// Which rows each limb could touch during this step.
    fn reach(&self, limb: &[(Vector3, Vector3)], scale: f32) -> [u32; LIMBS.len()] {
        let mut ball = [(Vector3::ZERO, 0f32); ROWS];
        for (r, b) in ball.iter_mut().enumerate() {
            let m = self.p.at(r * COLS + COLS / 2);
            b.0 = m;
            for c in 0..COLS {
                b.1 = b.1.max((self.p.at(r * COLS + c) - m).length_squared());
            }
            b.1 = b.1.sqrt();
        }
        let mut out = [0; LIMBS.len()];
        for (k, (a, b)) in limb.iter().enumerate() {
            let ab = *b - *a;
            let l2 = ab.length_squared().max(1e-9);
            let r = (LIMBS[k].3 + GAP + 0.09) * scale;
            for (i, (m, w)) in ball.iter().enumerate().skip(1) {
                let c = *a + ab * ((*m - *a).dot(ab) / l2).clamp(0.0, 1.0);
                if (*m - c).length() < r + w {
                    out[k] |= 1 << i;
                }
            }
        }
        out
    }
    /// Where something sewn to the middle of it at that row sits in the world: x across the cloth, y up along it, z out of its back.
    pub fn sewn(&self, row: usize, scale: f32) -> Transform3D {
        let i = row.clamp(1, ROWS - 2) * COLS + COLS / 2;
        let x = (self.p.at(i + 2) - self.p.at(i - 2)).try_normalized().unwrap_or(Vector3::RIGHT);
        let z = x.cross(self.p.at(i - COLS) - self.p.at(i + COLS)).try_normalized().unwrap_or(Vector3::BACK);
        Transform3D::new(Basis::from_cols(x, z.cross(x), z) * Basis::from_scale(Vector3::ONE * scale), self.p.at(i))
    }
    /// Points in model space, as RGBA texels.
    pub fn write(&self, root: Transform3D, out: &mut [f32]) {
        let inv = root.affine_inverse();
        for i in 0..N {
            let v = inv * self.p.at(i);
            out[i * 4] = v.x;
            out[i * 4 + 1] = v.y;
            out[i * 4 + 2] = v.z;
            out[i * 4 + 3] = 1.0;
        }
    }
    /// Deepest any point is inside the body in metres, and the longest thread compared with its cut. For tests.
    pub fn inside(&self, scale: f32) -> (f32, usize, usize) {
        let mut w = (0f32, 0, 0);
        for (k, (a, b)) in self.limb.iter().enumerate() {
            let ab = *b - *a;
            for i in COLS..N {
                let p = self.p.at(i);
                let c = *a + ab * ((p - *a).dot(ab) / ab.length_squared().max(1e-9)).clamp(0.0, 1.0);
                let d = LIMBS[k].3 * scale - (p - c).length();
                if d > w.0 {
                    w = (d, k, i);
                }
            }
        }
        w
    }
    pub fn stretch(&self, scale: f32) -> (f32, usize) {
        let mut w = (1f32, 0);
        for i in 0..N - COLS {
            let l = (self.p.at(i) - self.p.at(i + COLS)).length() / (LENGTH / (ROWS - 1) as f32 * scale);
            if l > w.0 {
                w = (l, i);
            }
        }
        w
    }
}
/// Out of the limbs, which hold the cloth a little, and off the ground.
#[allow(clippy::manual_clamp)] // clamp keeps a NaN, max and min turn it into a bound
fn push(p: &mut Pts, q: &mut Pts, limb: &[(Vector3, Vector3)], near: &[u32], scale: f32, g: Floor) {
    for r in 1..ROWS {
        let s = r * COLS;
        let (x, y, z) = (&mut p.x[s..s + COLS], &mut p.y[s..s + COLS], &mut p.z[s..s + COLS]);
        let (qx, qy, qz) = (&mut q.x[s..s + COLS], &mut q.y[s..s + COLS], &mut q.z[s..s + COLS]);
        for (k, (a, b)) in limb.iter().enumerate() {
            if near[k] >> r & 1 == 0 {
                continue;
            }
            let rad = (LIMBS[k].3 + GAP) * scale;
            let ab = *b - *a;
            let u = ab / ab.length_squared().max(1e-9);
            for c in 0..COLS {
                let (dx, dy, dz) = (x[c] - a.x, y[c] - a.y, z[c] - a.z);
                let t = (dx * u.x + dy * u.y + dz * u.z).max(0.0).min(1.0);
                let (dx, dy, dz) = (dx - ab.x * t, dy - ab.y * t, dz - ab.z * t);
                let l = (dx * dx + dy * dy + dz * dz + 1e-12).sqrt();
                let il = 1.0 / l;
                let m = (rad - l).max(0.0) * il;
                let hold = if l < rad { 0.25 } else { 0.0 };
                x[c] += dx * m;
                y[c] += dy * m;
                z[c] += dz * m;
                let (sx, sy, sz) = (x[c] - qx[c], y[c] - qy[c], z[c] - qz[c]);
                let n = (sx * dx + sy * dy + sz * dz) * il * il;
                qx[c] += (sx - dx * n) * hold;
                qy[c] += (sy - dy * n) * hold;
                qz[c] += (sz - dz * n) * hold;
            }
        }
        if r < ROWS / 2 {
            continue;
        }
        for c in 0..COLS {
            let f = g[2] + (x[c] - g[0]) * g[3] + (z[c] - g[1]) * g[4] + 0.02;
            let on = if y[c] < f { 0.5 } else { 0.0 };
            y[c] = y[c].max(f);
            qx[c] += (x[c] - qx[c]) * on;
            qy[c] += (y[c] - qy[c]) * on;
            qz[c] += (z[c] - qz[c]) * on;
        }
    }
}
