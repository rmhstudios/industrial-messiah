//! Capes. A grid of points held together by distances (position based dynamics), hung from the shoulders, pushed out of
//! the body, limbs, pack and ground, and caught by the wind. Runs in world space, so running, turning and falling move it
//! by themselves. The figure shader draws it as a smooth surface through these points (shaders/surf.gdshaderinc).
use godot::prelude::*;

pub const COLS: usize = 17;
pub const ROWS: usize = 21;
pub const N: usize = COLS * ROWS;
pub const LENGTH: f32 = 1.16;
const GAP: f32 = 0.022; // room between body and cloth
const STEP: f32 = 1.0 / 150.0;
thread_local! { static HEM: [Vector3; COLS] = std::array::from_fn(hem); }

/// Joint, ends in the rest pose, radius.
pub type Limb = (usize, [f32; 3], [f32; 3], f32);
pub const LIMBS: [Limb; 18] = [
    (1, [-0.065, 1.38, 0.0], [-0.055, 1.12, 0.0], 0.125), (1, [0.065, 1.38, 0.0], [0.055, 1.12, 0.0], 0.125), (1, [-0.17, 1.445, 0.0], [0.17, 1.445, 0.0], 0.088), (0, [-0.07, 0.98, 0.01], [0.07, 0.98, 0.01], 0.142),
    (1, [-0.055, 1.35, 0.198], [-0.055, 1.17, 0.208], 0.052), (1, [0.055, 1.35, 0.198], [0.055, 1.17, 0.208], 0.052), (2, [0.0, 1.64, 0.02], [0.0, 1.72, 0.0], 0.135), (0, [0.225, 0.95, 0.10], [0.225, 0.90, 0.01], 0.062),
    (4, [-0.208, 1.44, 0.0], [-0.238, 1.16, 0.0], 0.072), (8, [0.208, 1.44, 0.0], [0.238, 1.16, 0.0], 0.072), (5, [-0.238, 1.16, 0.0], [-0.24, 0.84, -0.03], 0.058), (9, [0.238, 1.16, 0.0], [0.24, 0.84, -0.03], 0.058),
    (6, [-0.095, 0.93, 0.0], [-0.10, 0.52, -0.01], 0.092), (10, [0.095, 0.93, 0.0], [0.10, 0.52, -0.01], 0.092), (7, [-0.10, 0.52, -0.01], [-0.10, 0.12, 0.02], 0.070), (11, [0.10, 0.52, -0.01], [0.10, 0.12, 0.02], 0.070),
    (14, [-0.10, 0.06, 0.05], [-0.115, 0.05, -0.15], 0.050), (15, [0.10, 0.06, 0.05], [0.115, 0.05, -0.15], 0.050),
];

fn width(row: usize) -> f32 { let k = row as f32 / (ROWS - 1) as f32; 0.62 + 0.46 * k.powf(0.8) } // cut like a segment of a circle
/// Where the cape is sewn to the shoulders, in the rest pose, resting on them. Column 0 is the left clasp, the middle column the neck.
fn hem(c: usize) -> Vector3 {
    let k = c as f32 / (COLS - 1) as f32 * 2.0 - 1.0; let a = k * 1.72; let mut p = Vector3::new(a.sin() * 0.195, 1.500 + 0.035 * a.cos().max(0.0), a.cos() * 0.120 + 0.012);
    for _ in 0..3 { for &(j, a, b, r) in &LIMBS { if j != 1 { continue; } let (a, b) = (Vector3::from_array(a), Vector3::from_array(b)); let ab = b - a; let q = a + ab * ((p - a).dot(ab) / ab.length_squared()).clamp(0.0, 1.0); let d = p - q; if d.length() < r + GAP { p = q + d.normalized() * (r + GAP); } } }
    p
}

struct Tie { a: u16, b: u16, len: f32, soft: f32 }
fn ties() -> Vec<Tie> {
    let id = |c: usize, r: usize| (r * COLS + c) as u16; let dy = LENGTH / (ROWS - 1) as f32; let mut t = Vec::new();
    for r in 0..ROWS { for c in 0..COLS {
        let w = width(r) / (COLS - 1) as f32;
        if r + 1 < ROWS { t.push(Tie { a: id(c, r), b: id(c, r + 1), len: dy, soft: 1.0 }); }
        if c + 1 < COLS && r > 0 { t.push(Tie { a: id(c, r), b: id(c + 1, r), len: w, soft: 1.0 }); }
        if c + 1 < COLS && r + 1 < ROWS { let d = (w * w + dy * dy).sqrt(); t.push(Tie { a: id(c, r), b: id(c + 1, r + 1), len: d, soft: 0.35 }); t.push(Tie { a: id(c + 1, r), b: id(c, r + 1), len: d, soft: 0.35 }); }
        if r + 2 < ROWS { t.push(Tie { a: id(c, r), b: id(c, r + 2), len: dy * 2.0, soft: 0.10 }); }
        if c + 2 < COLS && r > 0 { t.push(Tie { a: id(c, r), b: id(c + 2, r), len: w * 2.0, soft: 0.06 }); }
    } }
    t
}
thread_local! { static TIES: Vec<Tie> = ties(); }

pub struct Cape { p: Vec<Vector3>, q: Vec<Vector3>, pins: [Vector3; COLS], limb: Vec<(Vector3, Vector3)>, fresh: bool, t: f32, rest: f32 }
impl Cape {
    pub fn new() -> Self { Self { p: vec![Vector3::ZERO; N], q: vec![Vector3::ZERO; N], pins: [Vector3::ZERO; COLS], limb: vec![(Vector3::ZERO, Vector3::ZERO); LIMBS.len()], fresh: true, t: 0.0, rest: 0.0 } }
    /// joints: rest pose to model space. root: model space to world. Moves the cape on by dt.
    pub fn step(&mut self, joints: &[Transform3D], root: Transform3D, scale: f32, wind: Vector3, floor: &dyn Fn(f32, f32) -> f32, dt: f32) {
        let mut pins = [Vector3::ZERO; COLS]; for (c, x) in pins.iter_mut().enumerate() { *x = root * (joints[1] * HEM.with(|h| h[c])); }
        let limb: Vec<(Vector3, Vector3)> = LIMBS.iter().map(|&(j, a, b, _)| (root * (joints[j] * Vector3::from_array(a)), root * (joints[j] * Vector3::from_array(b)))).collect();
        let moved = pins[COLS / 2].distance_to(self.pins[COLS / 2]); let back_in = (root * joints[1]).affine_inverse();
        // Set down somewhere else, or the body passed through the cloth and wears it like an apron: hang it anew.
        let jump = moved > 0.35 + 32.0 * dt * scale || !self.p.iter().all(|v| v.is_finite()) || [5, 8, 11].iter().all(|r| (back_in * self.p[r * COLS + COLS / 2]).z < 0.0);
        if self.fresh || jump {
            let back = (root.basis * Vector3::BACK).normalized();
            for r in 0..ROWS { for c in 0..COLS { let k = r as f32 / (ROWS - 1) as f32; let out = pins[c] - root * (joints[1] * Vector3::new(0.0, 1.5, 0.0)); let out = Vector3::new(out.x, 0.0, out.z); self.p[r * COLS + c] = pins[c] + (Vector3::DOWN * (LENGTH * k) + out * (k * 0.5) + back * (0.12 * k)) * scale; } }
            self.q.copy_from_slice(&self.p); self.pins = pins; self.limb.copy_from_slice(&limb); self.fresh = false; for _ in 0..60 { self.sub(&pins, &limb, scale, Vector3::ZERO, floor, STEP); }
        }
        let (from, old) = (self.pins, self.limb.clone()); self.rest += dt; let n = ((self.rest / STEP) as i32).clamp(0, 8); self.rest = (self.rest - n as f32 * STEP).clamp(0.0, STEP);
        for i in 0..n {
            let k = (i + 1) as f32 / n as f32; let mut now = pins; for c in 0..COLS { now[c] = from[c].lerp(pins[c], k); } let l: Vec<_> = old.iter().zip(&limb).map(|(a, b)| (a.0.lerp(b.0, k), a.1.lerp(b.1, k))).collect();
            self.sub(&now, &l, scale, wind, floor, STEP);
        }
        if n > 0 { self.pins = pins; self.limb = limb; } else { for c in 0..COLS { self.p[c] = pins[c]; } }
    }
    fn sub(&mut self, pins: &[Vector3; COLS], limb: &[(Vector3, Vector3)], scale: f32, wind: Vector3, floor: &dyn Fn(f32, f32) -> f32, h: f32) {
        self.t += h; let t = self.t; let keep = (-1.1 * h).exp();
        for r in 1..ROWS { for c in 0..COLS {
            let i = r * COLS + c; let p = self.p[i]; let v = (p - self.q[i]) / h;
            // Air pushes on the side of the cloth it meets.
            let l = self.p[r * COLS + c.max(1) - 1]; let rr = self.p[r * COLS + (c + 1).min(COLS - 1)]; let u = self.p[i - COLS]; let d = self.p[(r + 1).min(ROWS - 1) * COLS + c]; let n = (rr - l).cross(d - u).normalized_or_zero();
            let gust = 1.0 + 0.55 * (t * 1.9 + p.x * 0.7 + p.z * 0.5).sin() + 0.30 * (t * 5.3 + p.y * 2.3 - p.x * 1.7).sin(); let air = wind * gust - v; let a = Vector3::new(0.0, -9.81, 0.0) + n * (n.dot(air) * 2.6).clamp(-55.0, 55.0);
            self.q[i] = p; self.p[i] = p + v * (keep * h) + a * (h * h);
        } }
        self.p[..COLS].copy_from_slice(pins); self.q[..COLS].copy_from_slice(pins);
        TIES.with(|ties| for round in 0..4 {
            for q in ties {
                let (a, b) = (q.a as usize, q.b as usize); let d = self.p[b] - self.p[a]; let l = d.length(); if l < 1e-6 { continue; } let (wa, wb) = ((a >= COLS) as i32 as f32, (b >= COLS) as i32 as f32); if wa + wb == 0.0 { continue; }
                let m = d * ((l - q.len * scale) / l * q.soft / (wa + wb)); self.p[a] += m * wa; self.p[b] -= m * wb;
            }
            // Never longer than it was cut.
            for i in COLS..N { let top = pins[i % COLS]; let far = LENGTH * scale * 1.02 * (i / COLS) as f32 / (ROWS - 1) as f32; let d = self.p[i] - top; let l = d.length(); if l > far { self.p[i] = top + d * (far / l); } }
            if round != 0 { self.push(limb, scale, floor); }
        });
    }
    fn push(&mut self, limb: &[(Vector3, Vector3)], scale: f32, floor: &dyn Fn(f32, f32) -> f32) {
        for (k, (a, b)) in limb.iter().enumerate() {
            let r = (LIMBS[k].3 + GAP) * scale; let ab = *b - *a; let l2 = ab.length_squared().max(1e-9); let mid = (*a + *b) * 0.5; let reach = l2.sqrt() * 0.5 + r; let r2 = reach * reach;
            for i in COLS..N {
                let p = self.p[i]; if (p - mid).length_squared() > r2 { continue; } let c = *a + ab * ((p - *a).dot(ab) / l2).clamp(0.0, 1.0); let d = p - c; let l = d.length();
                if l < r && l > 1e-6 { let n = d / l; self.p[i] = c + n * r; let slide = self.p[i] - self.q[i]; let slide = slide - n * slide.dot(n); self.q[i] += slide * 0.25; }
            }
        }
        for i in COLS * (ROWS / 2)..N { let p = self.p[i]; let y = floor(p.x, p.z) + 0.02; if p.y < y { self.p[i].y = y; self.q[i] = self.q[i].lerp(self.p[i], 0.5); } }
    }
    /// Points in model space, as RGBA texels.
    pub fn write(&self, root: Transform3D, out: &mut [f32]) { let inv = root.affine_inverse(); for (i, p) in self.p.iter().enumerate() { let v = inv * *p; out[i * 4] = v.x; out[i * 4 + 1] = v.y; out[i * 4 + 2] = v.z; out[i * 4 + 3] = 1.0; } }
    /// Deepest any point is inside the body in metres, and the longest thread compared with its cut. For tests.
    pub fn inside(&self, scale: f32) -> (f32, usize, usize) {
        let mut w = (0f32, 0, 0); for (k, (a, b)) in self.limb.iter().enumerate() { let ab = *b - *a; for (i, p) in self.p.iter().enumerate().skip(COLS) { let c = *a + ab * ((*p - *a).dot(ab) / ab.length_squared().max(1e-9)).clamp(0.0, 1.0); let d = LIMBS[k].3 * scale - (*p - c).length(); if d > w.0 { w = (d, k, i); } } } w
    }
    pub fn stretch(&self, scale: f32) -> (f32, usize) { let mut w = (1f32, 0); for i in 0..N - COLS { let l = (self.p[i] - self.p[i + COLS]).length() / (LENGTH / (ROWS - 1) as f32 * scale); if l > w.0 { w = (l, i); } } w }
}
