//! Sandworms: the head follows what the worm does, the body follows the way the head went, ring by ring.
//! One call per worm and frame. The rings of all worms end up in one buffer for one MultiMesh.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::collections::VecDeque;
use std::f32::consts::PI;

const RINGS: usize = 24;
const MAX: usize = RINGS * 8; // rings in the buffer
const W: usize = 16; // numbers per ring: a 3x4 matrix and four for the shader
const SIZE: f32 = 1.75; // models are built smaller
const R: f32 = 3.05 * SIZE;
const BACK: f32 = 3.14 * SIZE; // from the middle of a ring to the top of its plates, where a rider stands
const NECK: f32 = 5.0 * SIZE; // head to first ring
const GAP: f32 = 3.3 * SIZE * 0.98;
const RIDER: usize = 2; // the ring people stand on
const STEP: f32 = 1.0; // between two remembered points of the way

fn s(a: f32, b: f32, x: f32) -> f32 { crate::noise::smooth(a, b, x) }
fn mix(a: f32, b: f32, k: f32) -> f32 { a + (b - a) * k }
fn near(half: f32, dt: f32) -> f32 { 1.0 - (-dt * half).exp() }
/// Upright as far as the direction allows, else like the ring before.
fn frame(dir: Vector3, last: Vector3) -> (Vector3, Vector3) {
    let free = (Vector3::UP - dir * dir.y) + last * 0.02; let up = free - dir * free.dot(dir); let up = if up.length() > 0.05 { up.normalized() } else { (last - dir * last.dot(dir)).try_normalized().unwrap_or(Vector3::BACK) };
    (dir.cross(up).normalized(), up)
}

#[derive(Clone, Copy, PartialEq)]
enum Does { Come, Burst, Circle, Carry, Go }

struct Worm { way: VecDeque<Vector3>, high: f32, look: Vector3, head: Vector3, ring: [Vector3; RINGS], up: [Vector3; RINGS], wave: f32, last: Vector2, ahead: f32, big: f32 }

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeWorms { land: Option<Gd<NativeTerrain>>, w: FxHashMap<i64, Worm>, xf: Vec<Transform3D>, buf: Vec<f32> }

#[godot_api]
impl NativeWorms {
    #[constant] const RINGS: i64 = MAX as i64;
    #[func] fn setup(&mut self, land: Gd<NativeTerrain>) { self.land = Some(land); self.buf = vec![0.0; MAX * W]; }
    /// Before the first worm of a frame.
    #[func] fn begin(&mut self) { self.xf.clear(); }
    /// Moves one worm on. `state` is what the simulation says it does and `t` for how long, `big` how many times the usual size. Returns where the head is.
    #[func] fn step(&mut self, id: i64, state: GString, t: f32, at: Vector2, yaw: f32, big: f32, now: f32, dt: f32) -> Transform3D {
        let (unit, thick, neck) = (SIZE * big, R * big, NECK * big); let long = neck + GAP * big * RINGS as f32 + 4.0;
        let Some(l) = &self.land else { return Transform3D::IDENTITY }; let l = l.bind(); let dt = dt.clamp(0.0, 0.1);
        let does = match state.to_string().as_str() { "emerge" => Does::Burst, "circle" => Does::Circle, "ride" => Does::Carry, "leave" => Does::Go, _ => Does::Come };
        let f = Vector3::new(-yaw.sin(), 0.0, -yaw.cos()); let mut p = Vector3::new(at.x, 0.0, at.y); let beat = now * 0.9 + id as f32; let mut ahead = 0.0;
        let (y, look) = match does {
            Does::Come => (-thick * 1.55, f),
            Does::Burst if t < 1.4 => (mix(-30.0 * big, 21.0 * big, 1.0 - (1.0 - t / 1.4).max(0.0).powf(2.2)), Vector3::UP * 3.0 + f * 0.25),
            Does::Burst if t < 3.2 => { let q = (t - 1.4) / 1.8; ahead = s(0.0, 1.0, q) * 9.0; (21.0 * big + (q * PI).sin() * 2.0, Vector3::UP * mix(1.6, -0.25, s(0.0, 0.7, q)) + f) }
            Does::Burst => { let q = ((t - 3.2) / 1.6).clamp(0.0, 1.0); ahead = 9.0 + q * 7.0; (mix(21.0 * big, thick * 0.45, q * q), f + Vector3::UP * mix(-0.25, -0.75, (q * PI * 0.9).sin())) }
            Does::Circle | Does::Carry => (thick * if does == Does::Circle { 0.55 } else { 0.62 } + beat.sin() * 0.8, f + Vector3::UP * (beat.cos() * 0.06)),
            Does::Go => (thick * 0.5 - t * 3.2, f - Vector3::UP * 0.35),
        };
        let look = look.normalized();
        let w = self.w.entry(id).or_insert_with(|| Worm { way: VecDeque::new(), high: y, look, head: Vector3::ZERO, ring: [Vector3::ZERO; RINGS], up: [Vector3::UP; RINGS], wave: 0.0, last: at, ahead, big });
        // The leap carries it further than the simulation knows. It gives that back slowly while it travels.
        w.ahead = if does == Does::Burst { ahead } else { (w.ahead - dt * if does == Does::Carry { 6.0 } else { 3.5 }).max(0.0) }; p += f * w.ahead; let g = l.height(p.x, p.z);
        w.high += (y - w.high) * near(if does == Does::Burst { 9.0 } else { 3.0 }, dt); w.look = w.look.lerp(look, near(5.0, dt)).try_normalized().unwrap_or(look); w.wave += w.last.distance_to(at).min(3.0) * 0.16 + dt * 0.8; w.last = at;
        p.y = g + w.high; w.head = p;
        // The way: a new worm has one that lies straight behind it, or straight below it if it is coming up.
        let jumped = w.way.front().is_some_and(|q| q.distance_to(p) > 40.0);
        if w.way.is_empty() || jumped {
            w.way.clear(); let mut q = p; let back = if does == Does::Burst { Vector3::DOWN } else { -f };
            for _ in 0..(long / STEP) as usize { w.way.push_back(q); q += back * STEP; if does != Does::Burst { q.y = l.height(q.x, q.z) + w.high; } }
        }
        let from = w.way[0]; let gone = p - from; let n = (gone.length() / STEP).floor(); if n >= 1.0 { let d = gone.normalized() * STEP; for i in 1..=n as usize { w.way.push_front(from + d * i as f32); } }
        // What still hangs in the air from the leap comes down and lies on the sand.
        if does != Does::Burst { let k = near(1.5, dt); let fast = 13.0 * dt; for q in w.way.iter_mut().skip(2) { let rest = l.height(q.x, q.z) + thick * 0.62; if q.y > rest { q.y -= ((q.y - rest) * k).min(fast); } } }
        let mut far = 0.0; let mut end = w.way.len(); for i in 1..w.way.len() { far += w.way[i].distance_to(w.way[i - 1]); if far > long { end = i + 1; break; } } w.way.truncate(end.min(900));
        // Rings at equal distances along it, moved by a wave that runs from the head to the tail.
        let mut need = neck; let mut c = [Vector3::ZERO; RINGS]; let mut size = [unit; RINGS]; let mut far = Vec::with_capacity(w.way.len()); let mut sum = 0.0; let mut prev = p; for &q in &w.way { sum += prev.distance_to(q); far.push(sum); prev = q; }
        let on = |x: f32| -> Vector3 { let i = far.partition_point(|&v| v < x); if i >= far.len() { let n = far.len(); let e = w.way[n - 1]; return e + (e - w.way[n.max(4) - 4]).try_normalized().unwrap_or(-f) * (x - sum); } let (a, u) = if i == 0 { (p, 0.0) } else { (w.way[i - 1], far[i - 1]) }; a.lerp(w.way[i], (x - u) / (far[i] - u).max(1e-4)) };
        for k in 0..RINGS {
            c[k] = on(need) * 0.4 + (on(need - 1.6) + on(need + 1.6)) * 0.2 + (on(need - 3.2) + on(need + 3.2)) * 0.1;   // a body bends less sharply than a line
            size[k] = (1.0 - 0.72 * ((k as f32 - RINGS as f32 * 0.45) / (RINGS as f32 * 0.55)).max(0.0).powf(1.5)) * unit; need += GAP * size[k] / SIZE;
        }
        for (k, stiff) in [(0, 0.60), (1, 0.22)] { let line = p - w.look * (neck + GAP * big * k as f32); c[k] = c[k].lerp(line, stiff); }   // the neck goes on where the skull ends
        for k in 0..RINGS {
            let a = c[k.max(1) - 1]; let b = c[(k + 1).min(RINGS - 1)]; let d = if k == 0 { p - b } else { a - b }.try_normalized().unwrap_or(f); let side = d.cross(Vector3::UP).try_normalized().unwrap_or(Vector3::RIGHT);
            let soft = (k as f32 * 0.16).min(1.0); let ph = k as f32 * 0.55 - w.wave * 1.7; let mut q = c[k] + side * (ph * 0.5).sin() * 0.55 * soft + Vector3::UP * ph.sin() * 0.55 * soft;
            if does != Does::Come { q.y = q.y.max(l.height(q.x, q.z) - thick * 1.2); } w.ring[k] = q;   // an older body settles into the sand, half of it shows
        }
        let mut last = w.up[0];
        for k in 0..RINGS {
            let a = if k == 0 { p } else { w.ring[k - 1] }; let b = w.ring[(k + 1).min(RINGS - 1)]; let d = (a - b).try_normalized().unwrap_or(f); let (x, up) = frame(d, last); last = up; w.up[k] = up;
            if self.xf.len() < MAX { let fat = size[k] * (1.0 + 0.025 * (k as f32 * 0.55 - w.wave * 1.7).cos()); self.xf.push(Transform3D::new(Basis::from_cols(x * fat, up * fat, -d * size[k]), w.ring[k])); }
        }
        let (x, up) = frame(w.look, w.up[0]); Transform3D::new(Basis::from_cols(x * unit, up * unit, -w.look * unit), p)
    }
    /// Where a rider stands. Follows from the ring, so nobody slides over it.
    #[func] fn seat(&self, id: i64) -> Vector3 { self.w.get(&id).map_or(Vector3::ZERO, |w| w.ring[RIDER] + w.up[RIDER] * BACK * w.big) }
    #[func] fn known(&self, id: i64) -> bool { self.w.contains_key(&id) }
    #[func] fn head(&self, id: i64) -> Vector3 { self.w.get(&id).map_or(Vector3::ZERO, |w| w.head) }
    #[func] fn count(&self) -> i64 { self.xf.len() as i64 }
    #[func] fn buffer(&mut self) -> PackedFloat32Array {
        for (m, o) in self.xf.iter().zip(self.buf.chunks_exact_mut(W)) { let (b, p) = (m.basis.rows, m.origin); o[..12].copy_from_slice(&[b[0].x, b[0].y, b[0].z, p.x, b[1].x, b[1].y, b[1].z, p.y, b[2].x, b[2].y, b[2].z, p.z]); }
        PackedFloat32Array::from(&self.buf[..])
    }
    #[func] fn rings(&self) -> Array<Transform3D> { self.xf.iter().copied().collect() }
    /// Every third ring that touches the surface, with the direction it moves in: these push the sand aside.
    #[func] fn rubs(&self, id: i64) -> PackedVector4Array {
        let (Some(l), Some(w)) = (&self.land, self.w.get(&id)) else { return PackedVector4Array::new() }; let l = l.bind();
        (0..RINGS - 1).step_by(3).filter(|&k| (w.ring[k].y - l.height(w.ring[k].x, w.ring[k].z)).abs() < R * w.big).map(|k| { let (q, d) = (w.ring[k], w.ring[k] - w.ring[k + 1]); Vector4::new(q.x, q.y, q.z, (-d.x).atan2(-d.z)) }).collect()
    }
    /// The nearest point to `p` that is at least `room` away from every hide. For the camera.
    #[func] fn clear(&self, p: Vector3, room: f32) -> Vector3 {
        let mut p = p;
        for w in self.w.values() { let r = R * w.big + room; if w.head.distance_to(p) > 190.0 * w.big { continue; } for _ in 0..2 {
            let mut a = w.head; for (k, &b) in w.ring.iter().enumerate() {
                let v = b - a; let t = ((p - a).dot(v) / v.length_squared().max(1e-4)).clamp(0.0, 1.0); let q = a + v * t; let d = p - q; let far = d.length();
                if far < r { p = q + (d + w.up[k] * 0.05).try_normalized().unwrap_or(Vector3::UP) * r; } a = b;
            } } }
        p
    }
    #[func] fn forget(&mut self, id: i64) { self.w.remove(&id); }
}
