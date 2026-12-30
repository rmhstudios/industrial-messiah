//! How vehicles move. Small fixed steps, so the feel does not depend on the frame rate.
//! Crawlers have mass, limited grip and four sprung track units. Flyers carry their momentum through a turn.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;

const H: f32 = 1.0 / 240.0;
const G: f32 = 9.81;
const FEET: [(f32, f32); 4] = [(-3.0, -4.2), (3.0, -4.2), (-3.0, 4.2), (3.0, 4.2)]; // where the track units touch: right, back
const SPRING: f32 = 26.0; // of one unit, per mass
const DAMP: f32 = 2.5;
const SAG: f32 = G / (4.0 * SPRING);
/// On twisted ground a hull stands on two of its feet and may rest anywhere between leaning on the third and on the fourth, so each machine
/// had it come to rest elsewhere. A weak spring, a thirtieth of what the feet have, draws it to the lean of the ground, and there is one
/// place left. CALM: what of its rocking is lost in a second.
const HOME: f32 = 4.0;
const CALM: f32 = 2.0;

/// A body on its springs. `p` leans back, `r` leans to the right.
#[derive(Clone, Copy)]
struct Body { y: f32, vy: f32, p: f32, vp: f32, r: f32, vr: f32, x: f32, z: f32, speed: f32, push: f32, fresh: bool }
impl Body {
    /// At rest there for the first time: leaning as the ground does and no foot deeper in it than its spring gives. On twisted ground
    /// it would else begin with two feet buried and be thrown into the air, whoever stands on it included.
    fn at_rest(g: &[f32; 4], (sx, sz): (f32, f32), at: Vector2) -> Body {
        let (p, r) = ((g[0] + g[1] - g[2] - g[3]) / (16.8 * sz), (g[0] + g[2] - g[1] - g[3]) / (12.0 * sx)); let y = FEET.iter().zip(g).map(|(&(x, z), g)| g + z * sz * p + x * sx * r).fold(f32::MIN, f32::max);
        Body { y: y - SAG, vy: 0.0, p, vp: 0.0, r, vr: 0.0, x: at.x, z: at.y, speed: 0.0, push: 0.0, fresh: true }
    }
    fn step(&mut self, g: &[f32; 4], (sx, sz): (f32, f32), push: f32, side: f32, level: &Body) {
        let (mut f, mut mp, mut mr) = (-G, 0.0, 0.0);
        for (i, &(x, z)) in FEET.iter().enumerate() {
            let (x, z) = (x * sx, z * sz);
            let y = self.y - z * self.p - x * self.r; let v = self.vy - z * self.vp - x * self.vr; let s = g[i] - y; if s < -0.6 { continue; } // hangs in the air
            let k = (SPRING * s - DAMP * v).max(0.0); f += k; mp -= k * z; mr -= k * x;
        }
        self.vy += f * H; self.vp += (mp / (15.0 * sz * sz) + push * 0.16 / sz + (level.p - self.p) * HOME - self.vp * CALM) * H; self.vr += (mr / (8.0 * sx * sx) + side * 0.10 / sx + (level.r - self.r) * HOME - self.vr * CALM) * H; self.y += self.vy * H; self.p += self.vp * H; self.r += self.vr * H;
        // The hull never sinks into the ground, however hard it lands.
        let low = (g[0] + g[1] + g[2] + g[3]) * 0.25 - 0.9; if self.y < low { self.y = low; self.vy = self.vy.max(0.0); }
    }
}

/// One picture of a hull that hung like `b` in the last one and now stands `at` there, looking to `yaw`. `half`: from its middle to a track
/// unit, right and back. A long one feels the ground all along its side.
fn hang(b: Option<Body>, height: impl Fn(f32, f32) -> f32, at: Vector2, yaw: f32, half: Vector2, dt: f32) -> Body {
    let (sx, sz) = (half.x / 3.0, half.y / 4.2); let along: &[f32] = if sz > 2.0 { &[1.0, 0.66, 0.33] } else { &[1.0] }; let far = sz; let sz = sz * along.iter().sum::<f32>() / along.len() as f32; let on = (sx, sz);
    let (s, c) = yaw.sin_cos(); let g = FEET.map(|(x, z)| along.iter().map(|k| { let (x, z) = (x * sx, z * far * k); height(at.x + c * x + s * z, at.y - s * x + c * z) }).sum::<f32>() / along.len() as f32); let level = Body::at_rest(&g, on, at);
    let mut b = b.filter(|b| Vector2::new(b.x, b.z).distance_to(at) <= 4.0 + 30.0 * dt && b.y.is_finite()).unwrap_or(level);
    if dt > 0.0 {
        let v = ((at.x - b.x) * -s + (at.y - b.z) * -c) / dt; let a = if b.fresh { 0.0 } else { ((v - b.speed) / dt).clamp(-8.0, 8.0) }; b.push += (a - b.push) * (1.0 - (-dt * 8.0).exp()); b.speed = v; b.fresh = false; (b.x, b.z) = (at.x, at.y);
        let n = (dt / H).round().max(1.0) as i32; let push = b.push; for _ in 0..n { b.step(&g, on, push, 0.0, &level); }
    }
    b
}
/// As it is drawn there.
fn drawn(b: &Body, at: Vector2, yaw: f32) -> Transform3D {
    let (p, r) = (b.p.clamp(-0.7, 0.7), b.r.clamp(-0.7, 0.7));
    Transform3D::new(Basis::from_axis_angle(Vector3::UP, yaw) * Basis::from_axis_angle(Vector3::RIGHT, p) * Basis::from_axis_angle(Vector3::BACK, -r), Vector3::new(at.x, b.y + SAG, at.y))
}

/// How well tracks hold sideways for this step, and `loose` runs down.
fn grip(loose: &mut f32, rock: bool) -> f32 {
    if *loose > 0.0 { *loose = (*loose - H).max(0.0); 1.2 } else if rock { 9.0 } else { 5.0 }
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeRide { land: Option<Gd<NativeTerrain>>, seen: FxHashMap<i64, Body>, x: f32, z: f32, yaw: f32, vx: f32, vz: f32, spin: f32, rest: f32, up: f32, y: f32, loose: f32, #[init(val = f32::NEG_INFINITY)] sea: f32 }

#[godot_api]
impl NativeRide {
    #[func] fn setup(&mut self, land: Gd<NativeTerrain>) { self.land = Some(land); }
    /// What flies comes down no lower than that. -INF: no flood.
    #[func] fn sea(&mut self, y: f32) { self.sea = y; }
    #[func] fn take(&mut self, at: Vector2, yaw: f32, y: f32) { (self.x, self.z, self.yaw, self.y) = (at.x, at.y, yaw, y); (self.vx, self.vz, self.spin, self.rest, self.up, self.loose) = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0); }
    /// Something heavy ran into it. For `loose` seconds the tracks slide sideways as if on ice.
    #[func] fn shove(&mut self, by: Vector2, loose: f32) { self.vx += by.x; self.vz += by.y; self.loose = loose.max(self.loose); }
    /// A flier that is turned aside: it is there now, and what of its way led on into where it may not is gone.
    #[func] fn nudge(&mut self, at: Vector2, y: f32) {
        let (nx, nz) = (at.x - self.x, at.y - self.z); let l = nx.hypot(nz); if l > 1e-4 { let into = (self.vx * nx + self.vz * nz) / l; if into < 0.0 { self.vx -= nx / l * into; self.vz -= nz / l * into; } }
        if y > self.y + 1e-3 { self.up = self.up.max(0.0); } (self.x, self.z, self.y) = (at.x, at.y, y);
    }
    /// A crawler for one frame. Returns [x, z, yaw, speed]. `free`: nothing built ahead, `reach`: how far ahead its nose is, 5 for a harvester. Longer ones are slower to gather speed and to turn.
    #[func] fn crawl(&mut self, throttle: f32, steer: f32, top: f32, free: bool, reach: f32, dt: f32) -> PackedFloat32Array {
        let Some(l) = &self.land else { return PackedFloat32Array::new() }; let l = l.bind(); self.rest += dt.clamp(0.0, 0.1); let small = 5.0 / reach.max(5.0); let steep = 5.5f32.max(reach * 0.33);
        while self.rest >= H {
            self.rest -= H; let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos()); let (rx, rz) = (-fz, fx); let (mut v, mut s) = (self.vx * fx + self.vz * fz, self.vx * rx + self.vz * rz);
            let rise = |x: f32, z: f32| (l.height(self.x + x * 2.0, self.z + z * 2.0) - l.height(self.x - x * 2.0, self.z - z * 2.0)) / 4.0;
            let (hill, lean) = (rise(fx, fz), rise(rx, rz)); let grip = grip(&mut self.loose, l.rock_at(self.x, self.z) > 110);
            let want = throttle * top * if throttle > 0.0 { 1.0 - 0.45 * hill.clamp(0.0, 0.9) } else { 0.5 };
            // The engine gives less the faster it turns, brakes and tracks hold more than it can push.
            let pull = 5.2 * (1.0 - 0.35 * (v / top.max(1.0)).abs().min(1.0)); let hold = if throttle == 0.0 { 5.0 } else { pull } * small.max(0.3); v += ((want - v) * 6.0).clamp(-hold, hold) * H; if throttle == 0.0 && v.abs() < 0.02 { v = 0.0; }
            s -= lean * G * 0.35 * H; s -= s * (grip * H).min(1.0);
            let turn = steer * 0.75 * small * (v.abs() * 0.4 + 0.25).min(1.0) * if v < -0.3 { -1.0 } else { 1.0 }; self.spin += (turn - self.spin) * (4.5 * H); self.yaw += self.spin * H;
            // Too steep or built up: stop before it, leaving the way back open.
            let ahead = v.signum() * reach; let climb = l.height(self.x + fx * ahead, self.z + fz * ahead) - l.height(self.x, self.z); if (!free || climb > steep) && v * throttle >= 0.0 { v = 0.0; }
            self.vx = fx * v + rx * s; self.vz = fz * v + rz * s; self.x = (self.x + self.vx * H).clamp(-920.0, 920.0); self.z = (self.z + self.vz * H).clamp(-920.0, 920.0);
        }
        PackedFloat32Array::from(&[self.x, self.z, self.yaw, self.vx * -self.yaw.sin() + self.vz * -self.yaw.cos()][..])
    }
    /// A wheel of eyes for one frame. Returns [x, z, yaw, forward speed, height, bank, nose].
    /// load: 0 a wheel of eyes, 1 the empty airlifter, 2 with a giant under it. Heavier is slower to start, to stop and to turn.
    #[func] fn fly(&mut self, throttle: f32, slide: f32, lift: f32, yaw: f32, pitch: f32, load: f32, dt: f32) -> PackedFloat32Array {
        let k = 1.0 / (1.0 + load * 0.8); let top = 46.0 - 8.0 * load;
        let Some(l) = &self.land else { return PackedFloat32Array::new() }; let l = l.bind(); self.rest += dt.clamp(0.0, 0.1); let (mut bank, mut nose) = (0.0, 0.0);
        while self.rest >= H {
            self.rest -= H; let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos()); let (rx, rz) = (-fz, fx); let (mut v, mut s) = (self.vx * fx + self.vz * fz, self.vx * rx + self.vz * rz);
            let g = l.height(self.x, self.z).max(self.sea); let high = self.y - g; let air = high > 0.6;
            let a = if !air { -v * 6.0 } else if throttle > 0.0 { k * (24.0 - 24.0 / (top * top) * v * v.abs()) } else if throttle < 0.0 { if v > 0.0 { -20.0 * k } else { k * (-14.0 - 14.0 / 256.0 * v * v.abs()) } } else { -v * 0.55 * k.sqrt() }; v += a * H;
            let b = slide * 26.0 * k - s * if air { 2.3 * k.sqrt() } else { 8.0 }; s += b * H;
            let turn = ((yaw - self.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU) - std::f32::consts::PI) * 2.2 * k; self.spin += (turn.clamp(-1.6 * k, 1.6 * k) - self.spin) * (5.0 * k * H); self.yaw += self.spin * H;
            let climb = lift * (15.0 - 2.5 * load) + if v > 8.0 { pitch * v * 0.55 * k } else { 0.0 }; self.up += (climb - self.up) * (2.4 * k.sqrt() * H);
            if self.up < 0.0 { self.up = self.up.max(-high * 1.6 - 0.7); } // the cushion of air under the wings
            self.y = (self.y + self.up * H).clamp(g, 260.0); if self.y <= g { self.up = self.up.max(0.0); }
            (self.vx, self.vz) = (fx * v + rx * s, fz * v + rz * s); self.x = (self.x + self.vx * H).clamp(-985.0, 985.0); self.z = (self.z + self.vz * H).clamp(-985.0, 985.0);
            if air { bank = ((v * self.spin - b * 0.6) / G).atan().clamp(-0.9, 0.9); nose = (a / G * 0.28).clamp(-0.35, 0.35); }
        }
        PackedFloat32Array::from(&[self.x, self.z, self.yaw, self.vx * -self.yaw.sin() + self.vz * -self.yaw.cos(), self.y, bank, nose][..])
    }
    /// Where the hull of a crawler hangs over the ground it stands on. For every one in view, whoever drives it. `half`: see `hang`.
    #[func] fn sit(&mut self, id: i64, at: Vector2, yaw: f32, half: Vector2, dt: f32) -> Transform3D {
        let Some(l) = &self.land else { return Transform3D::IDENTITY }; let l = l.bind();
        let b = hang(self.seen.get(&id).copied(), |x, z| l.height(x, z), at, yaw, half, dt.clamp(0.0, 0.1)); self.seen.insert(id, b); drawn(&b, at, yaw)
    }
    #[func] fn forget(&mut self, id: i64) { self.seen.remove(&id); }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// A Behemoth where the ground is twisted: it settles and does not jump.
    #[test] fn stands_still_on_twisted_ground() {
        for twist in [0.0f32, 1.0, 4.0, 9.0] { for lean in [0.0f32, 6.0] {
            let g = [twist + lean, -twist + lean, -twist, twist]; let on = (13.75 / 3.0, 26.25 / 4.2 * 0.663); let level = Body::at_rest(&g, on, Vector2::ZERO); let mut b = level; let from = b.y; let (mut high, mut late) = (from, 0.0f32);
            for i in 0..240 * 12 { b.step(&g, on, 0.0, 0.0, &level); high = high.max(b.y); if i > 240 * 10 { late = late.max(b.vy.abs()); } }
            assert!(high - from < 0.5, "twist {twist} lean {lean}: thrown {} m up", high - from); assert!(late < 0.05, "twist {twist} lean {lean}: still going at {late} m/s");
        } }
    }
    /// However a Behemoth came there, in coarse steps or fine ones, all the way or only just seen, five seconds later it hangs at one place.
    #[test] fn the_way_there_does_not_matter() {
        let hills = |x: f32, z: f32| 4.0 * (x / 31.0).sin() * (z / 27.0).cos() + 2.5 * (x / 13.0 + z / 47.0).sin() + 1.5 * (z / 9.0 - x / 21.0).cos(); let half = Vector2::new(13.75, 26.25); let foot = Vector3::new(2.6, -6.0, 38.6); let (mut most, mut far) = (0.0f32, 0.0f32);
        for k in 0..300 {
            let (yaw, turn, from) = (k as f32 * 2.4, ((k % 7) as f32 - 3.0) * 0.03, Vector2::new((k % 20) as f32 * 41.0, (k / 20) as f32 * 53.0));
            let way = |t: f32| { let t = t.min(10.0); let (mut at, n) = (from, (t * 20.0) as i32); for i in 0..n { let y = yaw + turn * i as f32 / 20.0; at += Vector2::new(-y.sin(), -y.cos()) * 0.18; } let y = yaw + turn * t; (at + Vector2::new(-y.sin(), -y.cos()) * 3.6 * (t - n as f32 / 20.0), y) };
            let see = |dt: f32, start: f32, still: (f32, f32)| { let (mut b, mut t) = (None, start); while t < 15.0 { if t < still.0 || t > still.1 { let (at, y) = way(t); b = Some(hang(b, hills, at, y, half, if b.is_none() { 0.0 } else { dt })); } t += dt; } let (at, y) = way(15.0); drawn(&b.unwrap(), at, y) * foot };
            let own = see(1.0 / 60.0, 0.0, (99.0, 99.0)); for other in [see(0.1, 0.0, (99.0, 99.0)), see(1.0 / 30.0, 0.0, (99.0, 99.0)), see(1.0 / 60.0, 14.0, (99.0, 99.0)), see(0.1, 0.0, (6.0, 8.5))] { most = most.max(own.distance_to(other)); }
            let (at, y) = way(15.0); far = far.max((drawn(&hang(None, |_, _| hills(at.x, at.y), at, y, half, 0.0), at, y) * foot).distance_to(own));
        }
        assert!(far > 5.0, "too flat a test: {far}"); assert!(most < 0.3, "at the foot of its ladder two machines have it {most} m apart");
    }
    /// How far something parked slides that is pushed sideways with `v`.
    fn slide(mut v: f32, mut loose: f32, rock: bool) -> f32 {
        let mut x = 0.0;
        for _ in 0..(3.0 / H) as usize { v -= v * (grip(&mut loose, rock) * H).min(1.0); x += v * H; }
        x
    }
    #[test]
    fn a_shoved_one_slides_until_its_tracks_hold_again() {
        assert!((2.5..4.0).contains(&slide(5.85, 0.8, false)), "{}", slide(5.85, 0.8, false));
        assert!(slide(5.85, 0.0, false) < 1.5);
        assert!(slide(5.85, 0.0, true) < 1.0);
        let mut l = 0.8; for _ in 0..192 { assert_eq!(grip(&mut l, true), 1.2); } assert!(l < 0.01, "{l}");
    }
}
