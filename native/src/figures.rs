//! GPU posed people. Each figure is one mesh; every vertex knows its joint. We animate 14 joints per figure here with
//! smoothed procedural poses and hand the matrices to the vertex shader through a small float texture.
use godot::classes::RenderingServer;
use godot::prelude::*;

pub const J: usize = 14;
const PARENT: [usize; J] = [0, 0, 1, 1, 1, 4, 0, 6, 1, 8, 0, 10, 9, 9];
const PIVOT: [[f32; 3]; J] = [[0.0, 0.95, 0.0], [0.0, 1.05, 0.0], [0.0, 1.58, 0.0], [0.0, 1.5, 0.02], [-0.225, 1.44, 0.0], [-0.25, 1.16, 0.0], [-0.095, 0.95, 0.0], [-0.10, 0.52, -0.01],
    [0.225, 1.44, 0.0], [0.25, 1.16, 0.0], [0.095, 0.95, 0.0], [0.10, 0.52, -0.01], [0.25, 0.875, -0.012], [0.25, 0.875, -0.012]];
const BODY: usize = 0;
const TORSO: usize = 1;
const HEAD: usize = 2;
const CAPE: usize = 3;
const ARML: usize = 4;
const FOREL: usize = 5;
const LEGL: usize = 6;
const SHINL: usize = 7;
const ARMR: usize = 8;
const FORER: usize = 9;
const LEGR: usize = 10;
const SHINR: usize = 11;
const W1: usize = 12;

#[derive(Clone)]
struct Fig { model: u8, pos: Vector3, yaw: f32, anim: i32, t: f32, phase: f32, speed: f32, pitch: f32, weapon: i32, cols: [f32; 3], rot: [[f32; 3]; J], drop: f32, lean: f32, scale: f32, hand: Transform3D, alive: bool }

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeFigures { f: Vec<Fig>, bufs: [Vec<f32>; 3], tex: Vec<f32>, rows: usize, base: Base<RefCounted> }

fn s(a: f32, b: f32, x: f32) -> f32 { crate::noise::smooth(a, b, x) }
fn pose(f: &Fig) -> ([[f32; 3]; J], f32, f32) {
    let mut r = [[0f32; 3]; J]; let (mut drop, mut rate) = (0.0, 12.0); let (p, t) = (f.phase, f.t); let (sn, cs) = p.sin_cos(); let b = (f.t * 1.6).sin();
    let gait = |r: &mut [[f32; 3]; J], leg: f32, knee: f32, arm: f32, elbow: f32| {
        r[LEGL][0] = sn * leg; r[LEGR][0] = -sn * leg; r[SHINL][0] = -(0.12 + knee * (cs * 0.5 + 0.5)); r[SHINR][0] = -(0.12 + knee * (0.5 - cs * 0.5));
        r[ARML][0] = -sn * arm; r[ARMR][0] = sn * arm; r[FOREL][0] = elbow; r[FORER][0] = elbow; r[TORSO][1] = -sn * leg * 0.22; r[BODY][1] = sn * leg * 0.12; r[ARML][2] = -0.10; r[ARMR][2] = 0.10;
    };
    let still = f.speed < 0.25;
    let loco = |r: &mut [[f32; 3]; J]| -> f32 { if still { r[ARML][2] = -0.12; r[ARMR][2] = 0.12; r[FOREL][0] = 0.22; r[FORER][0] = 0.30; r[TORSO][0] = -0.02 + b * 0.015; r[ARML][0] = 0.03 + b * 0.02; r[ARMR][0] = 0.03 - b * 0.02; r[LEGL][2] = -0.05; r[LEGR][2] = 0.05; 0.0 } else if f.speed < 4.0 { gait(r, 0.55, 0.65, 0.42, 0.28); r[TORSO][0] = -0.06; cs.abs() * 0.022 } else { gait(r, 0.95, 1.35, 0.85, 1.05); r[TORSO][0] = -0.22; r[HEAD][0] = 0.12; sn.abs() * 0.05 } };
    match f.anim {
        3 => { drop = -0.10; r[LEGL][0] = sn * 0.5 + 0.2; r[LEGR][0] = -sn * 0.35 + 0.15; r[LEGL][2] = -0.12 - cs * 0.14; r[LEGR][2] = 0.10 + sn * 0.10; r[SHINL][0] = -0.45 - 0.3 * cs; r[SHINR][0] = -0.40 + 0.3 * cs; r[ARML][2] = -0.55 - 0.18 * sn; r[ARMR][2] = 0.5 - 0.18 * sn; r[FOREL][0] = 0.6; r[FORER][0] = 0.5; r[TORSO][1] = sn * 0.32; r[TORSO][0] = -0.10; r[HEAD][1] = -sn * 0.25; rate = 7.0; }
        4 => { drop = loco(&mut r) - 0.05; let k = s(0.0, 0.05, t); let w = s(0.05, 0.17, t); let dir = if (f.phase as i32) % 2 == 0 { 1.0 } else { -1.0 }; r[TORSO][1] = (0.85 * k - 1.75 * w) * dir; r[ARMR][0] = 1.35; r[ARMR][1] = (0.5 - 1.1 * w) * dir; r[FORER][0] = 0.45 - 0.35 * w; r[W1][0] = -0.5 - 0.9 * w; r[W1][2] = -1.1 * dir; r[ARML][0] = -0.3; r[FOREL][0] = 0.9; r[TORSO][0] = -0.16; rate = 34.0; }
        5 => { drop = loco(&mut r) - 0.06; let k = s(0.0, 0.26, t); let w = s(0.30, 0.42, t); r[TORSO][1] = 0.45 * k - 0.9 * w; r[TORSO][0] = 0.16 * k - 0.52 * w; r[ARMR][0] = 2.75 * k - 1.9 * w; r[FORER][0] = 0.9 * k - 0.7 * w; r[ARML][0] = 2.3 * k - 1.5 * w; r[ARML][1] = -0.4; r[FOREL][0] = 1.0; r[W1][0] = -0.2 - 1.0 * w; r[LEGR][0] = -0.35; r[LEGL][0] = 0.5 * w; rate = 26.0; }
        6 => { drop = loco(&mut r) - 0.06; r[TORSO][1] = 0.35; r[TORSO][0] = -0.08; r[ARMR][0] = 1.25; r[ARMR][1] = 0.55; r[FORER][0] = 0.85; r[W1][2] = 0.95; r[W1][0] = -0.55; r[ARML][0] = 0.95; r[ARML][1] = -0.35; r[FOREL][0] = 1.35; r[HEAD][1] = -0.3; rate = 24.0; }
        7 => { let k = (t / 0.42).min(1.0); r[BODY][0] = -k * std::f32::consts::TAU; r[LEGL][0] = 1.7; r[LEGR][0] = 1.5; r[SHINL][0] = -2.0; r[SHINR][0] = -1.9; r[TORSO][0] = -0.7; r[ARML][0] = 1.2; r[ARMR][0] = 1.2; r[FOREL][0] = 1.6; r[FORER][0] = 1.6; drop = -0.42; rate = 60.0; }
        8 => { drop = -0.20 + (t * 5.2).sin() * 0.02; let q = (t * 5.2).sin(); r[TORSO][0] = -0.55; r[TORSO][1] = q * 0.25; r[HEAD][0] = 0.12; r[ARMR][0] = 0.95 + q * 0.18; r[FORER][0] = 0.35; r[ARML][0] = 1.05 + q * 0.18; r[ARML][1] = -0.45; r[FOREL][0] = 0.25; r[13][0] = -0.35 + q * 0.12; r[LEGL][0] = 0.62; r[LEGR][0] = 0.2; r[SHINL][0] = -0.7; r[SHINR][0] = -0.6; }
        9 => { let k = 1.0 - s(0.2, 0.9, t); r[TORSO][0] = 0.5 * k; r[HEAD][0] = -0.35 * k; r[ARML][2] = -0.9 * k; r[ARMR][2] = 0.9 * k; r[LEGL][0] = -0.4 * k; r[LEGR][0] = 0.35 * k; r[SHINL][0] = -0.6 * k; drop = -0.06 * k; rate = 20.0; }
        10 => { let k = s(0.0, 0.4, t); r[TORSO][1] = 0.6 * k; r[TORSO][0] = 0.08; r[ARMR][0] = 2.3 * k; r[ARMR][1] = 0.5; r[FORER][0] = 1.0; r[W1][0] = -0.2; r[ARML][0] = 0.6; r[FOREL][0] = 1.1; r[LEGL][0] = 0.4; r[LEGR][0] = -0.4; r[SHINR][0] = -0.3; drop = -0.06; }
        11 => { let k = s(0.0, 0.7, t); r[BODY][0] = 1.52 * k; drop = -0.80 * k; r[ARML][2] = -1.0 * k; r[ARMR][2] = 0.8 * k; r[LEGL][0] = 0.25 * k; r[SHINL][0] = -0.5 * k; r[HEAD][1] = 0.5 * k; rate = 20.0; }
        12 => { drop = -0.14; r[LEGL][0] = 0.5; r[LEGR][0] = 0.12; r[LEGL][2] = -0.22; r[LEGR][2] = 0.22; r[SHINL][0] = -0.75; r[SHINR][0] = -0.45; r[TORSO][0] = -0.2 + b * 0.05; r[ARML][0] = 1.15 + b * 0.06; r[ARMR][0] = 1.15 - b * 0.06; r[FOREL][0] = 0.35; r[FORER][0] = 0.35; r[HEAD][0] = 0.15; }
        13 => { r[LEGL][0] = 0.5; r[LEGR][0] = -0.15; r[SHINL][0] = -0.9; r[SHINR][0] = -0.5; r[ARML][2] = -0.9; r[ARMR][2] = 0.9; r[ARML][0] = 0.3; r[ARMR][0] = 0.3; r[FOREL][0] = 0.4; r[FORER][0] = 0.4; r[TORSO][0] = -0.12; }
        14 => { drop = -0.5; r[LEGL][0] = 1.45; r[LEGR][0] = 1.45; r[SHINL][0] = -1.3; r[SHINR][0] = -1.3; r[ARML][0] = 0.8; r[ARMR][0] = 0.8; r[FOREL][0] = 0.6; r[FORER][0] = 0.6; }
        15 => { drop = -0.46; r[LEGL][0] = 0.15; r[SHINL][0] = -1.75; r[LEGR][0] = 1.45; r[SHINR][0] = -1.5; r[TORSO][0] = -0.35; r[HEAD][0] = -0.4; r[ARML][0] = 1.0; r[ARMR][0] = 1.0; r[ARML][1] = -0.5; r[ARMR][1] = 0.5; r[FOREL][0] = 1.2; r[FORER][0] = 1.2; rate = 5.0; }
        16 => { loco(&mut r); r[TORSO][1] = 0.5; r[ARMR][0] = 1.45; r[FORER][0] = 0.1; r[ARML][0] = 1.35; r[ARML][1] = -0.55; r[FOREL][0] = 0.25; r[HEAD][1] = -0.4; r[13][0] = -1.5; rate = 18.0; }
        _ => { drop = loco(&mut r); r[W1][0] = -0.35; r[13][0] = -0.3; }
    }
    if f.anim != 7 && f.anim != 11 { r[HEAD][0] += f.pitch * 0.55; }
    (r, drop, rate)
}
fn basis(a: [f32; 3]) -> Basis { Basis::from_euler(EulerOrder::YXZ, Vector3::new(a[0], a[1], a[2])) }

#[godot_api]
impl NativeFigures {
    #[func] fn setup(&mut self, rows: i64) { self.rows = rows as usize; self.tex = vec![0.0; self.rows * J * 12]; }
    /// Reserve a figure. model: 0 worker, 1 trooper, 2 champion. Returns its slot, or -1 when full.
    #[func]
    fn spawn(&mut self, model: i64, scale: f32) -> i64 {
        let n = Fig { model: model as u8, pos: Vector3::ZERO, yaw: 0.0, anim: 0, t: 0.0, phase: 0.0, speed: 0.0, pitch: 0.0, weapon: 1, cols: [0.0; 3], rot: [[0.0; 3]; J], drop: 0.0, lean: 0.0, scale, hand: Transform3D::IDENTITY, alive: true };
        if let Some(i) = self.f.iter().position(|f| !f.alive) { self.f[i] = n; return i as i64; }
        if self.f.len() >= self.rows { return -1; } self.f.push(n); self.f.len() as i64 - 1
    }
    #[func] fn release(&mut self, i: i64) { if let Some(f) = self.f.get_mut(i as usize) { f.alive = false; } }
    /// speed in m/s drives the walk cycle. weapon: 0 none, 1 blade, 2 tool or gun. house and flash go to the shader.
    #[func]
    fn put(&mut self, i: i64, pos: Vector3, yaw: f32, anim: i64, speed: f32, pitch: f32, weapon: i64, house: f32, flash: f32) {
        let Some(f) = self.f.get_mut(i as usize) else { return }; let anim = anim as i32; if anim != f.anim { f.anim = anim; f.t = 0.0; if anim == 4 { f.phase += 1.0; } if anim == 7 { f.rot[BODY][0] = 0.0; } }
        f.lean += (((yaw - f.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU) - std::f32::consts::PI).clamp(-0.3, 0.3) - f.lean) * 0.1; f.pos = pos; f.yaw = yaw; f.speed = speed; f.pitch = pitch; f.weapon = weapon as i32; f.cols = [house, flash, speed];
    }
    #[func] fn restart(&mut self, i: i64) { if let Some(f) = self.f.get_mut(i as usize) { f.t = 0.0; f.phase += 1.0; } }
    #[func] fn hand(&self, i: i64) -> Transform3D { self.f.get(i as usize).map_or(Transform3D::IDENTITY, |f| f.hand) }
    /// Animate everyone near the camera, upload instance buffers, and return the joint texture data.
    #[func]
    fn update(&mut self, dt: f32, cam: Vector3, radius: f32, meshes: Array<Rid>, capacity: i64) -> PackedByteArray {
        let cap = capacity as usize; for b in &mut self.bufs { b.clear(); } let r2 = radius * radius; let mut row = 0usize;
        for f in &mut self.f {
            if !f.alive || (f.pos - cam).length_squared() > r2 { continue; }
            f.t += dt; f.phase += dt * if f.anim == 3 { 3.4 } else if f.speed > 4.0 { 5.2 + f.speed * 0.75 } else { f.speed * 3.1 };
            let (target, drop, rate) = pose(f); let k = 1.0 - (-dt * rate).exp();
            for j in 0..J { for a in 0..3 { f.rot[j][a] += (target[j][a] - f.rot[j][a]) * k; } } f.drop += (drop - f.drop) * k; if f.anim != 7 && f.rot[BODY][0] < -3.2 { f.rot[BODY][0] += std::f32::consts::TAU; }
            let mut cape = f.rot; let sway = (f.t * 2.3).sin() * 0.05; cape[CAPE][0] = -(f.speed * 0.085).min(0.75) + sway - f.rot[TORSO][0]; cape[CAPE][2] = f.lean * 1.4;
            let mut m = [Transform3D::IDENTITY; J]; let base = &mut self.tex[row * J * 12..(row + 1) * J * 12];
            for j in 0..J {
                let p = Vector3::new(PIVOT[j][0], PIVOT[j][1], PIVOT[j][2]); let r = basis(cape[j]); let local = Transform3D::new(r, p - r * p);
                m[j] = if j == 0 { Transform3D::new(Basis::IDENTITY, Vector3::new(0.0, f.drop, 0.0)) * local } else { m[PARENT[j]] * local };
                let mut o = m[j]; if (j == 12 && f.weapon != 1) || (j == 13 && f.weapon != 2) { o.basis = Basis::from_scale(Vector3::ZERO); }
                let q = &mut base[j * 12..j * 12 + 12]; for a in 0..3 { let w = o.basis.rows[a]; q[a * 4] = w.x; q[a * 4 + 1] = w.y; q[a * 4 + 2] = w.z; q[a * 4 + 3] = [o.origin.x, o.origin.y, o.origin.z][a]; }
            }
            let (sy, cy) = f.yaw.sin_cos(); let c = f.scale; let world = Transform3D::new(Basis::from_axis_angle(Vector3::UP, f.yaw) * Basis::from_scale(Vector3::new(c, c, c)), f.pos);
            f.hand = world * m[12] * Transform3D::new(Basis::IDENTITY, Vector3::new(PIVOT[12][0], PIVOT[12][1], PIVOT[12][2]));
            let b = &mut self.bufs[f.model as usize]; if b.len() < cap * 16 { b.extend_from_slice(&[cy * c, 0.0, sy * c, f.pos.x, 0.0, c, 0.0, f.pos.y, -sy * c, 0.0, cy * c, f.pos.z, row as f32, f.cols[0], f.cols[1], f.cols[2]]); }
            row += 1; if row >= self.rows { break; }
        }
        let mut rs = RenderingServer::singleton();
        for (k, b) in self.bufs.iter_mut().enumerate() { let c = (b.len() / 16) as i32; b.resize(cap * 16, 0.0); let id = meshes.at(k); rs.multimesh_set_buffer(id, &PackedFloat32Array::from(b.as_slice())); rs.multimesh_set_visible_instances(id, c); }
        let bytes: Vec<u8> = self.tex.iter().flat_map(|v| v.to_le_bytes()).collect(); PackedByteArray::from(bytes)
    }
}
