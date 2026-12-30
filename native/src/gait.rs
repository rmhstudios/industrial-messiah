//! How feet, momentum and gravity make a speed: friction and acceleration of the ground, turns in the air, hops, slides, dashes, slopes one glides
//! along and walls one runs along. It knows no world. Whoever asks says what is touched and what is wished for, and hears the new velocity and which
//! move it is, see `Player`. So it works on the back of the Behemoth as well. Small steps, so that every frame rate gives the same.
use godot::prelude::*;

const H: f32 = 1.0 / 480.0;
const AIR: i64 = 0; const GROUND: i64 = 1; const SLIDE: i64 = 2; const SURF: i64 = 3; const WALL: i64 = 4;
/// What is asked of a step besides the wish.
const LOW: i64 = 1; const HEAVY: i64 = 2; const FLOWN: i64 = 4; // the key for sliding is held, no moves but walking and jumping, thrown by the palm catapult

/// The numbers are in `Data.GAIT`, with what each means.
macro_rules! rules { ($($n:ident),+) => {
    #[derive(Clone, Copy, Default)] struct Rules { $($n: f32),+ }
    impl Rules { fn of(d: &VarDictionary) -> Rules { Rules { $($n: d.get(stringify!($n)).and_then(|v| v.try_to::<f64>().or_else(|_| v.try_to::<i64>().map(|i| i as f64)).ok()).unwrap_or_else(|| { godot_error!("Data.GAIT has no {}", stringify!($n)); 0.0 }) as f32),+ } } }
} }
rules!(fall, friction, stop, accel, crest, crest_from, air, sway, stray, stray_push, thrown, jump, early, late, edge, slide_from, slide_to, slide_push, slide_most, slide_rest, slide_rub, slide_drag, slide_turn,
    breaths, breath, dash, dash_time, dash_ease, dash_least, dash_keep, floor, ramp, surf_least, surf_push, wall_from, wall_time, wall_free, wall_top, wall_push, wall_out, wall_up, wall_jumps, wall_again, wade, wade_drag);

fn flat(v: Vector3) -> Vector3 { Vector3::new(v.x, 0.0, v.z) }
fn sized(v: Vector3, l: f32) -> Vector3 { let n = v.length(); if n > 1e-5 { v * (l / n) } else { Vector3::ZERO } }
/// What is left of a velocity that meets something.
fn clip(v: Vector3, n: Vector3) -> Vector3 { v - n * v.dot(n).min(0.0) }
fn turned(v: Vector3, a: f32) -> Vector3 { let (s, c) = a.sin_cos(); Vector3::new(v.x * c + v.z * s, v.y, v.z * c - v.x * s) }

/// What is touched and wished for, for one step.
#[derive(Clone, Copy, Default)]
struct Ask { wish: Vector3, top: f32, floor: Vector3, wall: Vector3, wade: f32, low: bool, heavy: bool, flown: bool }

#[derive(Default)]
struct Gait {
    r: Rules, mode: i64, breaths: f32,
    wanted: f32, landed: f32, off: f32, leapt: bool,      // seconds a pressed jump still counts, since the feet came down, since they left the ground, and was that a jump
    dash: f32, dashed: bool, over: f32, after: f32,       // seconds left of a dash, was there one in this flight, what it loses in a second at its end and the speed then
    rest: f32, run: f32, last: Vector3, kicks: f32,       // seconds until a slide pushes again, seconds on this wall, the wall last run along, jumps off walls in this flight
    stood: Vector3,
}
impl Gait {
    fn new(r: Rules) -> Gait { Gait { r, mode: AIR, breaths: r.breaths, landed: 9.0, off: 9.0, ..Default::default() } }
    /// Something else had the body: nothing goes on but the breath.
    fn still(&mut self) { let (r, b) = (self.r, self.breaths); *self = Gait { breaths: b, ..Gait::new(r) }; }
    fn breathe(&mut self, dt: f32) { self.breaths = (self.breaths + dt / self.r.breath).min(self.r.breaths); }
    fn fresh(&mut self) { self.kicks = 0.0; self.last = Vector3::ZERO; self.dashed = false; }

    /// The feet leave the ground by a jump.
    fn leap(&mut self, v: Vector3, wade: f32, top: f32) -> Vector3 {
        let r = self.r; let mut l = flat(v).length();
        if self.dash > 0.0 { l = l.min(if self.breaths >= 1.0 { self.breaths -= 1.0; (l * r.dash_keep).max(self.after) } else { self.after }); self.dash = 0.0; }
        if wade > r.wade { l = l.min(top.max(0.0)); }
        self.wanted = 0.0; self.off = 0.0; self.leapt = true; self.mode = AIR; self.stood = Vector3::ZERO; sized(flat(v), l) + Vector3::UP * r.jump
    }
    /// Off a wall, outwards and up, and on the way one was going.
    fn kick(&mut self, v: Vector3, n: Vector3) -> Option<Vector3> {
        let r = self.r; if self.mode != WALL { if self.kicks >= r.wall_jumps { return None; } self.kicks += 1.0; }
        self.mode = AIR; self.last = n; self.wanted = 0.0; self.leapt = true; self.off = 9.0; let h = flat(v); Some(h - n * h.dot(n).min(0.0) + n * r.wall_out + Vector3::UP * r.wall_up)
    }
    fn may_dash(&self, stands: bool) -> bool { self.breaths >= 1.0 && self.dash <= 0.0 && (stands || !self.dashed) }
    fn start(&mut self, v: Vector3, way: Vector3, stands: bool) -> Vector3 {
        let r = self.r; let was = flat(v).length(); let l = was.max(r.dash); self.breaths -= 1.0; self.dash = r.dash_time; self.after = was.max(r.dash_least); self.over = (l - self.after) / r.dash_ease; self.dashed |= !stands; if self.mode != SURF { self.mode = if stands { GROUND } else { AIR }; }
        sized(flat(way), l) + Vector3::UP * if stands { 0.0 } else { v.y.max(0.0) * 0.4 }
    }
    /// The feet come down on a floor. What goes on is what went along it, and for whoever slides also what the slope makes of the fall.
    fn touch(&mut self, v: Vector3, n: Vector3, a: &Ask) -> Vector3 {
        let r = self.r; if self.off > 0.05 || self.leapt { self.landed = 0.0; self.stood = Vector3::UP; } self.fresh(); self.mode = GROUND; self.leapt = false; self.off = 0.0;
        if a.low && !a.heavy && n.y >= r.floor && flat(v).length() > r.slide_from { flat(clip(v, n)) } else { flat(v) }
    }
    /// Steep land is met: a ramp is glided along, a wall leads along itself, and whoever has hardly any speed left stands there as one always could,
    /// if the land is near under the feet.
    fn meet(&mut self, v: Vector3, n: Vector3, near: bool) -> Vector3 {
        let r = self.r; let c = clip(v, n); if near && c.length() < r.surf_least && self.dash <= 0.0 { self.fresh(); self.mode = GROUND; self.leapt = false; self.off = 0.0; self.stood = Vector3::ZERO; return flat(c); }
        if n.y >= r.ramp { self.fresh(); if self.mode != SURF { self.mode = SURF; self.leapt = false; } self.off = 9.0; } else if self.mode != WALL { self.mode = AIR; self.off = self.off.max(r.edge); } c
    }

    /// The ground under the feet changes its slope: up into it costs speed, over a crest one flies on.
    fn follow(&mut self, dt: f32, v: Vector3, a: &Ask) -> Vector3 {
        let r = self.r; let (s, n) = (self.stood, a.floor); self.stood = n; let l = flat(v).length(); if s.y < r.floor || n.y < r.floor || l <= a.top { return v; }
        let t = Vector3::new(v.x, -(s.x * v.x + s.z * v.z) / s.y, v.z); let into = t.dot(n);
        if into < 0.0 { let c = flat(clip(t, n)); return if c.length() > a.top { c } else { sized(flat(v), a.top) }; }
        if l > r.crest_from && into > r.crest * r.fall * dt { self.mode = AIR; self.off = 0.0; self.leapt = false; self.stood = Vector3::ZERO; return t; } v
    }
    /// Speeds up along the wish until that much goes along it, as Quake has it: whoever already goes elsewhere keeps that, so a turn in the air gains.
    fn push(v: Vector3, wish: Vector3, to: f32, by: f32) -> Vector3 { let l = wish.length(); if l < 1e-3 { return v; } let w = wish / l; let add = to - v.dot(w); if add <= 0.0 { v } else { v + w * add.min(by) } }

    fn sway(&self, h: f32, v: Vector3, a: &Ask) -> Vector3 { let w = a.wish.length().min(1.0); Self::push(v, a.wish, self.r.sway * w, self.r.air * a.top * w * h) }
    fn on_ground(&mut self, h: f32, v: Vector3, a: &Ask) -> Vector3 {
        let r = self.r; let mut v = flat(v); let l = v.length(); self.off = 0.0; self.landed += h;
        if self.dash > 0.0 { self.dash -= h; self.landed = 9.0; self.mode = GROUND; if self.dash < r.dash_ease && l > self.after { v = sized(v, (l - self.over * h).max(self.after)); } return v; }
        let may = a.low && !a.heavy && a.floor.y >= r.floor;
        if self.mode != SLIDE && may && l > r.slide_from { self.mode = SLIDE; if self.rest <= 0.0 && l < r.slide_most { self.rest = r.slide_rest; v = sized(v, (l + r.slide_push).min(r.slide_most)); } }
        if self.mode == SLIDE && (!may || l < r.slide_to) { self.mode = GROUND; }
        if self.mode == SLIDE {
            let n = a.floor; v += Vector3::new(n.x, 0.0, n.z) * (n.y * r.fall * h); let l = v.length(); let drag = r.slide_drag + if a.wade > r.wade { r.wade_drag * a.wade } else { 0.0 };
            if a.wish.length_squared() > 1e-4 && l > 0.1 { let side = v.cross(a.wish).y; v = turned(v, (side / l).clamp(-1.0, 1.0) * r.slide_turn * h); }
            return sized(v, (l - (r.slide_rub + drag * l) * h).max(0.0));
        }
        self.mode = GROUND; if self.landed < r.late && l > a.top && a.wade <= r.wade && !a.heavy { return self.sway(h, v, a); } // so long a hop still costs nothing, it is as if in the air
        let w = a.wish.length().min(1.0); let stop = if w > 0.0 { r.stop.min(a.top * w) } else { r.stop }; // steep land, a heavy load: slow legs still get going
        let l2 = if l > stop { l * (-r.friction * h).exp() } else { (l - stop * r.friction * h).max(0.0) }; v = sized(v, l2); Self::push(v, a.wish, a.top * w, r.accel * a.top * w * h)
    }
    fn on_ramp(&mut self, h: f32, v: Vector3, a: &Ask) -> Vector3 {
        let r = self.r; let mut v = v - Vector3::UP * (r.fall * h);
        if self.dash > 0.0 { self.dash -= h; let l = v.length(); if self.dash < r.dash_ease && l > self.after { v = sized(v, (l - self.over * h).max(self.after)); } }
        if a.heavy { v *= (-r.friction * h).exp(); } else { v = Self::push(v, a.wish, r.sway, r.surf_push * a.wish.length().min(1.0) * h); }
        v = clip(v, a.floor); if v.length() < r.surf_least * 0.8 && self.dash <= 0.0 { self.mode = GROUND; self.stood = Vector3::ZERO; return flat(v); } v
    }
    fn in_air(&mut self, h: f32, v: Vector3, a: &Ask) -> Vector3 {
        let r = self.r; let n = a.wall; self.off += h; let hv = flat(v); let mut up = v.y;
        if self.mode != WALL { self.mode = AIR; }
        if n != Vector3::ZERO && !a.heavy && !a.flown && self.dash <= 0.0 {
            let along = hv - n * hv.dot(n); let l = along.length(); let on = self.mode == WALL; let way = if l > 0.1 { a.wish.dot(along) / l } else { 0.0 }; let away = a.wish.dot(n);
            let goes = l >= r.wall_from * if on { 0.7 } else { 1.0 } && away < 0.25 && (way > 0.2 || away < -0.5); let new = self.last == Vector3::ZERO || self.last.dot(n) < r.wall_again;
            if !on && goes && new { self.mode = WALL; self.run = 0.0; self.off = 9.0; } else if on && (!goes || self.run >= r.wall_time) { self.mode = AIR; }
            if self.mode == WALL {
                self.run += h; self.last = n; let l = if way > 0.2 && l < r.wall_top { (l + r.wall_push * h).min(r.wall_top) } else { l };
                if self.run < r.wall_free { up *= (-7.0 * h).exp(); } else { up -= r.fall * h * ((self.run - r.wall_free) / (r.wall_time - r.wall_free)).min(1.0); }
                return sized(along, l) + Vector3::UP * up;
            }
        } else { self.mode = AIR; }
        if self.dash > 0.0 {
            self.dash -= h; let l = hv.length(); let hv = if self.dash < r.dash_ease && l > self.after { sized(hv, (l - self.over * h).max(self.after)) } else { hv };
            return hv + Vector3::UP * (up - r.fall * 0.25 * h);
        }
        up -= r.fall * h; let mut hv = hv; let l = hv.length(); let w = a.wish.length().min(1.0);
        if a.flown { hv += a.wish * (r.thrown * h); return hv + Vector3::UP * up; }
        if a.heavy { if l > a.top { hv = sized(hv, (l * (-r.friction * h).exp()).max(a.top)); } } else { hv = self.sway(h, hv, a); }
        let low = r.stray.min(a.top) * w; if hv.length() < r.stray { let most = hv.length().max(low); hv = Self::push(hv, a.wish, low, r.stray_push * w * h); if hv.length() > most { hv = sized(hv, most); } }
        hv + Vector3::UP * up
    }

    /// One step of a body that touches what `a` says. `turn`: how far the wish turned meanwhile. -> its velocity, and the way it went.
    fn step(&mut self, dt: f32, v: Vector3, a: Ask, turn: f32) -> (Vector3, Vector3) {
        let (mut v, mut way) = (v, Vector3::ZERO); let dt = dt.clamp(0.0, 0.25); if dt <= 0.0 || !v.is_finite() { return (if v.is_finite() { v } else { Vector3::ZERO }, way); }
        let mut stands = a.floor != Vector3::ZERO; if stands && self.mode == SURF { let out = v.dot(a.floor); if out > (a.floor.y * self.r.fall).max(1.0) * dt { stands = false; } else { v -= a.floor * out; } } else if stands { if self.mode == AIR || self.mode == WALL { self.mode = GROUND; } if self.wanted <= 0.0 { v = self.follow(dt, v, &a); stands = self.mode != AIR; } }
        let n = (dt / H - 0.01).ceil().max(1.0) as i32; let h = dt / n as f32;
        for i in 0..n {
            let mut a = a; a.wish = turned(a.wish, -turn * (1.0 - (i as f32 + 0.5) / n as f32)); self.rest = (self.rest - h).max(0.0); self.breathe(h);
            if stands && self.mode != SURF && self.wanted > 0.0 { v = self.leap(v, a.wade, a.top); stands = false; }
            let was = v; v = if !stands { self.in_air(h, v, &a) } else if self.mode == SURF { self.on_ramp(h, v, &a) } else { self.on_ground(h, v, &a) }; way += (was + v) * (0.5 * h); self.wanted = (self.wanted - h).max(0.0);
        }
        (v, way)
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeGait { g: Gait, way: Vector3, base: Base<RefCounted> }
#[godot_api]
impl NativeGait {
    #[constant] const AIR: i64 = AIR; #[constant] const GROUND: i64 = GROUND; #[constant] const SLIDE: i64 = SLIDE; #[constant] const SURF: i64 = SURF; #[constant] const WALL: i64 = WALL;
    #[constant] const LOW: i64 = LOW; #[constant] const HEAVY: i64 = HEAVY; #[constant] const FLOWN: i64 = FLOWN;
    /// `Data.GAIT`.
    #[func] fn setup(&mut self, d: VarDictionary) { self.g = Gait::new(Rules::of(&d)); }
    /// Something else had the body: nothing goes on but the breath.
    #[func] fn still(&mut self) { self.g.still(); }
    /// Time goes by in which nothing asks for a step: in a saddle, in the water, in somebody's arms.
    #[func] fn rest(&mut self, dt: f32) { self.g.breathe(dt); }
    /// Which move it is: AIR, GROUND, SLIDE, SURF or WALL.
    #[func] fn mode(&self) -> i64 { self.g.mode }
    /// Breaths left for a dash, 2.4: the third is not quite back. `most`: how many there are.
    #[func] fn breaths(&self) -> f32 { self.g.breaths }
    #[func] fn most(&self) -> f32 { self.g.r.breaths }
    #[func] fn spend(&mut self, n: f32) { self.g.breaths = (self.g.breaths - n).clamp(0.0, self.g.r.breaths); }
    /// The way of the last step, to be gone by whoever asked. Better than velocity times time: it is the same at every frame rate.
    #[func] fn way(&self) -> Vector3 { self.way }
    /// Seconds since the feet were on the ground, 0 on it.
    #[func] fn aloft(&self) -> f32 { self.g.off }
    /// One step. `floor`: the way out of what the feet are on, `wall`: of a wall beside a body in the air, both ZERO for nothing. `ask`: LOW, HEAVY, FLOWN together.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn step(&mut self, dt: f32, v: Vector3, wish: Vector3, turn: f32, top: f32, floor: Vector3, wall: Vector3, wade: f32, ask: i64) -> Vector3 {
        let a = Ask { wish: flat(wish), top, floor, wall, wade, low: ask & LOW != 0, heavy: ask & HEAVY != 0, flown: ask & FLOWN != 0 }; let (v, way) = self.g.step(dt, v, a, turn); self.way = way; v
    }
    /// A jump is pressed and counts until the feet come down soon.
    #[func] fn want(&mut self) { self.g.wanted = self.g.r.early; }
    #[func] fn forget(&mut self) { self.g.wanted = 0.0; }
    /// May one jump as if from the ground, just past its edge?
    #[func] fn late(&self) -> bool { !self.g.leapt && self.g.off <= self.g.r.edge && matches!(self.g.mode, AIR | GROUND | SLIDE) }
    #[func] fn leap(&mut self, v: Vector3, wade: f32, top: f32) -> Vector3 { self.g.leap(v, wade, top) }
    /// Off the wall whose way out is `n`. The same velocity comes back when there were too many of them.
    #[func] fn kick(&mut self, v: Vector3, n: Vector3) -> Vector3 { self.g.kick(v, n).unwrap_or(v) }
    #[func] fn may_dash(&self, stands: bool) -> bool { self.g.may_dash(stands) }
    #[func] fn dash(&mut self, v: Vector3, way: Vector3, stands: bool) -> Vector3 { self.g.start(v, way, stands) }
    /// The feet come down on a floor with the way out `n`.
    #[func] fn touch(&mut self, v: Vector3, n: Vector3, ask: i64) -> Vector3 { self.g.touch(v, n, &Ask { low: ask & LOW != 0, heavy: ask & HEAVY != 0, ..Default::default() }) }
    /// The body meets land too steep to stand on. The mode says what becomes of it: SURF, AIR along a wall, GROUND when it is so slow that it stays.
    #[func] fn meet(&mut self, v: Vector3, n: Vector3, near: bool) -> Vector3 { self.g.meet(v, n, near) }
}

#[cfg(test)]
mod tests {
    use super::*;
    const UP: Vector3 = Vector3::UP; const FWD: Vector3 = Vector3::FORWARD;
    /// As in `Data.GAIT`, tests/gait_test.gd compares.
    fn rules() -> Rules { Rules { fall: 19.0, friction: 6.5, stop: 2.0, accel: 11.0, crest: 1.6, crest_from: 10.0, air: 5.0, sway: 0.7, stray: 4.6, stray_push: 14.0, thrown: 6.0, jump: 6.8, early: 0.10, late: 0.06, edge: 0.10, slide_from: 6.0, slide_to: 4.0, slide_push: 2.0, slide_most: 11.0, slide_rest: 1.5, slide_rub: 1.0, slide_drag: 0.25, slide_turn: 0.9,
        breaths: 3.0, breath: 4.5, dash: 13.0, dash_time: 0.42, dash_ease: 0.12, dash_least: 8.2, dash_keep: 0.85, floor: 0.70, ramp: 0.38, surf_least: 3.5, surf_push: 48.0, wall_from: 5.0, wall_time: 1.75, wall_free: 0.8, wall_top: 9.5, wall_push: 12.0, wall_out: 5.0, wall_up: 6.8, wall_jumps: 3.0, wall_again: 0.8, wade: 0.25, wade_drag: 4.0 } }
    fn ask(wish: Vector3) -> Ask { Ask { wish, top: 8.2, floor: UP, ..Default::default() } }
    /// Hops over level ground, pressed `off` seconds after the feet come down (before, if below 0). side: strafes, turning so many rad/s.
    fn hops(n: i32, fps: f32, off: f32, side: f32) -> f32 {
        let mut g = Gait::new(rules()); let (mut v, mut y, mut t, mut yaw) = (FWD * 8.2, 0.0f32, 0.0f32, 0.0f32); let dt = 1.0 / fps; let mut left = n; v = g.leap(v, 0.0, 8.2); let mut down = -1.0f32;
        loop {
            let turn = side * dt; yaw += turn; t += dt; let wish = if side == 0.0 { turned(FWD, yaw) } else { turned(Vector3::LEFT * side.signum(), yaw) };
            let floor = y <= 0.0 && v.y <= 0.0; if floor && down < 0.0 { v = g.touch(v, UP, &ask(wish)); down = t; if off < 0.0 { left -= 1; if left == 0 { return flat(v).length(); } g.wanted = 0.05; } }
            if down >= 0.0 && off >= 0.0 && t - down >= off - 1e-4 { left -= 1; if left == 0 { return flat(v).length(); } v = g.leap(v, 0.0, 8.2); y = 0.0; down = -1.0; continue; }
            let mut a = ask(wish); if !(floor || down >= 0.0) { a.floor = Vector3::ZERO; } let (w, way) = g.step(dt, v, a, turn); v = w; y = if g.mode == AIR { down = -1.0; y.max(0.0) + way.y } else { 0.0 }; assert!(t < 60.0);
        }
    }
    #[test] fn counter_strafe_stops_at_once() {
        for fps in [30.0, 60.0, 144.0, 240.0] {
            let stop = |wish: Vector3| { let mut g = Gait::new(rules()); let (mut v, mut t) = (FWD * 8.2, 0.0); while v.dot(FWD) > 0.05 { v = g.step(1.0 / fps, v, ask(wish), 0.0).0; t += 1.0 / fps; } t };
            let (back, free) = (stop(-FWD), stop(Vector3::ZERO)); assert!(back <= 0.12, "{back} s at {fps}"); assert!(free > back * 2.0 && free < 0.6, "let go: {free} s");
        }
        let mut g = Gait::new(rules()); let (mut v, mut t) = (Vector3::ZERO, 0.0); while v.length() < 8.1 { v = g.step(0.01, v, ask(FWD), 0.0).0; t += 0.01; } assert!(t < 0.2, "{t} s to full speed"); for _ in 0..200 { v = g.step(0.01, v, ask(FWD), 0.0).0; } assert!((v.length() - 8.2).abs() < 1e-3);
        for top in [0.3, 1.0, 2.1] { let mut a = ask(FWD); a.top = top; let mut v = Vector3::ZERO; for _ in 0..60 { v = g.step(1.0 / 60.0, v, a, 0.0).0; } assert!((v.length() - top).abs() < 1e-2, "slow legs get going: {v} of {top}"); }
    }
    #[test] fn hops_gain_by_turning_alone() {
        let turn = hops(1, 60.0, -1.0, 2.5); println!("one hop at 2.5 rad/s: {:.2} m/s more, ten: {:.1}", turn - 8.2, hops(10, 60.0, -1.0, 2.5)); assert!(turn > 8.8 && turn < 10.0, "{turn}"); assert!((hops(6, 60.0, -1.0, 0.0) - 8.2).abs() < 0.05, "straight on: {}", hops(6, 60.0, -1.0, 0.0));
        let just = hops(6, 240.0, 0.05, 2.5); let late = hops(6, 240.0, 0.20, 2.5); let soon = hops(6, 240.0, -1.0, 2.5); assert!(just > soon * 0.93, "just in time {just} of {soon}"); assert!(late < soon - 1.5 && late < 10.5, "too late: {late}");
        for fps in [30.0, 60.0, 144.0] { let q = hops(8, fps, -1.0, 2.5) / hops(8, 240.0, -1.0, 2.5); assert!((q - 1.0).abs() < 0.05, "{fps}: {q}"); }
    }
    fn slide(slope: f32, from: f32, fps: f32, long: f32) -> (f32, f32, bool) { // downhill is ahead
        let mut g = Gait::new(rules()); let n = Vector3::new(0.0, slope.cos(), -slope.sin()); let (mut v, mut x, mut t) = (FWD * from, 0.0, 0.0); let mut a = ask(Vector3::ZERO); a.floor = n; a.low = true; a.top = 2.1; g.stood = n; let mut slid = false;
        while t < long - 1e-4 { let (w, way) = g.step(1.0 / fps, v, a, 0.0); v = w; x += way.length(); t += 1.0 / fps; if g.mode == SLIDE { slid = true; } else if slid { return (v.length(), t, false); } } (v.length(), x, slid)
    }
    #[test] fn slides() {
        let (v, t, on) = slide(0.0, 8.2, 60.0, 9.0); assert!(!on && t > 1.2 && t < 3.0, "on level ground it ends after {t} s at {v}"); let (v, _, on) = slide(0.35, 8.2, 60.0, 3.0); assert!(on && v > 14.0, "20 degrees down: {v}"); let (_, t, on) = slide(-0.35, 8.2, 60.0, 9.0); assert!(!on && t < 1.0, "up: {t} s");
        assert!(!slide(0.0, 5.5, 60.0, 0.5).2, "too slow for one"); for fps in [30.0, 144.0, 240.0] { let q = slide(0.35, 8.2, fps, 2.0).1 / slide(0.35, 8.2, 60.0, 2.0).1; assert!((q - 1.0).abs() < 0.02, "{fps}: {q}"); }
        // no speed is made by letting go and pressing again
        let mut g = Gait::new(rules()); let mut v = FWD * 8.2; let mut most = 0.0f32; for i in 0..240 { let mut a = ask(FWD); a.low = i % 6 < 3; v = g.step(1.0 / 60.0, v, a, 0.0).0; most = most.max(v.length()); } assert!(most <= 11.0, "{most}");
    }
    #[test] fn breath() {
        let mut g = Gait::new(rules()); let mut v = FWD * 4.0; let mut n = 0; let mut t = 0.0;
        while t < 2.0 { if g.may_dash(true) { v = g.start(v, Vector3::RIGHT, true); n += 1; assert!((v.length() - 13.0).abs() < 1e-3); } v = g.step(0.01, v, ask(FWD), 0.0).0; t += 0.01; } assert_eq!(n, 3, "three breaths"); assert!(g.breaths < 1.0);
        while t < 4.6 { g.step(0.01, v, ask(FWD), 0.0); t += 0.01; } assert!(g.may_dash(true), "one is back"); while t < 13.6 { g.step(0.01, v, ask(FWD), 0.0); t += 0.01; } assert!((g.breaths - 3.0).abs() < 1e-3);
        // as fast as before after it, or as a run, and only one in the air
        let after = |from: f32| { let mut g = Gait::new(rules()); let mut v = g.start(FWD * from, FWD, true); for _ in 0..42 { v = g.step(0.01, v, ask(FWD), 0.0).0; } v.length() }; assert!((after(2.0) - 8.2).abs() < 0.2, "{}", after(2.0)); assert!((after(20.0) - 20.0).abs() < 0.5, "{}", after(20.0));
        let mut g = Gait::new(rules()); assert!(g.may_dash(false)); let v = g.start(Vector3::new(0.0, -9.0, 0.0), FWD, false); assert!(v.y >= 0.0); g.dash = 0.0; assert!(!g.may_dash(false)); g.touch(v, UP, &ask(FWD)); assert!(g.may_dash(false));
        let mut g = Gait::new(rules()); let v = g.start(FWD * 8.2, FWD, true); let j = g.leap(v, 0.0, 8.2); assert!((flat(j).length() - 13.0 * 0.85).abs() < 1e-3 && (g.breaths - 1.0).abs() < 1e-3, "a jump out of it costs one more");
    }
    #[test] fn ramps() {
        let n = Vector3::new(0.0, 0.5, 0.866); let mut g = Gait::new(rules()); let mut v = g.meet(Vector3::new(8.0, -4.0, 0.0), n, true); assert_eq!(g.mode, SURF); let from = v.length(); let mut a = ask(Vector3::ZERO); a.floor = n; let mut y = 0.0; for _ in 0..60 { let (w, way) = g.step(1.0 / 60.0, v, a, 0.0); v = w; y += way.y; assert!(v.dot(n).abs() < 1e-3); } // nothing is lost but height
        let want = (from * from - 2.0 * 19.0 * y).sqrt(); assert!((v.length() - want).abs() < 0.1, "{} of {want}", v.length());
        // the key towards the ramp holds one up on it
        let hold = |wish: Vector3| { let mut g = Gait::new(rules()); let mut v = g.meet(Vector3::new(15.0, 0.0, 0.0), n, true); let mut a = ask(wish); a.floor = n; let mut y = 0.0; for _ in 0..90 { let (w, way) = g.step(1.0 / 60.0, v, a, 0.0); v = w; y += way.y; } y }; assert!(hold(FWD) > -1.0 && hold(FWD) < 4.0 && hold(Vector3::ZERO) < -12.0, "{} and {}", hold(FWD), hold(Vector3::ZERO));
        let mut g = Gait::new(rules()); g.meet(Vector3::new(1.0, -1.0, 0.0), n, true); assert_eq!(g.mode, GROUND, "slow feet stand");
    }
    /// A dash onto a ramp runs out as gently there as on level ground, and to the same speed.
    #[test] fn a_dash_on_a_ramp() {
        let n = Vector3::new(0.8, 0.6, 0.0); let mut ends = vec![]; for fps in [30.0f32, 60.0, 240.0] {
            let mut g = Gait::new(rules()); let mut v = g.start(Vector3::ZERO, FWD, false); v = g.meet(v, n, true); assert_eq!(g.mode, SURF); let mut a = ask(Vector3::ZERO); a.floor = n; let mut last = v.length(); let mut t = 0.0;
            while t < 0.42 { v = g.step(1.0 / fps, v, a, 0.0).0; t += 1.0 / fps; assert!(last - v.length() < 60.0 / fps, "at once {last} to {}", v.length()); last = v.length(); } ends.push(v.dot(FWD));
        }
        println!("ends {ends:?}"); assert!(ends.iter().all(|e| (6.0..9.2).contains(e)), "{ends:?}");
    }
    #[test] fn walls() {
        let n = Vector3::RIGHT; let mut a = ask(FWD); a.floor = Vector3::ZERO; a.wall = n; let run = |v: Vector3, fps: f32, a: Ask, g: &mut Gait| { let (mut v, mut t, mut y) = (v, 0.0, 0.0); loop { let (w, way) = g.step(1.0 / fps, v, a, 0.0); if g.mode != WALL { return (v, t, y); } v = w; y += way.y; t += 1.0 / fps; } };
        let mut g = Gait::new(rules()); g.leap(FWD * 8.2, 0.0, 8.2); let (v, t, y) = run(FWD * 8.2 + UP * 2.0, 60.0, a, &mut g); assert!((t - 1.75).abs() < 0.04, "{t} s"); assert!((flat(v).length() - 9.5).abs() < 0.01); assert!(y < 0.3 && y > -4.0, "{y}"); assert_eq!(run(FWD * 8.2, 60.0, a, &mut g).1, 0.0, "not the same one again");
        let mut b = a; b.wall = -n; assert!(run(FWD * 8.2, 60.0, b, &mut g).1 > 1.0, "but another"); assert!(run(FWD * 8.2, 60.0, a, &mut g).1 > 1.0, "and then the first");
        let fast = run(FWD * 25.0, 60.0, a, &mut Gait::new(rules())).0; assert!((flat(fast).length() - 25.0).abs() < 0.01, "nobody is slowed"); assert_eq!(run(FWD * 4.0, 60.0, a, &mut Gait::new(rules())).1, 0.0, "too slow"); let mut c = a; c.wish = n; assert_eq!(run(FWD * 9.0, 60.0, c, &mut Gait::new(rules())).1, 0.0, "wishing away");
        let mut c = a; c.heavy = true; assert_eq!(run(FWD * 9.0, 60.0, c, &mut Gait::new(rules())).1, 0.0, "heavy"); for fps in [30.0, 144.0, 240.0] { let y2 = run(FWD * 8.2 + UP * 2.0, fps, a, &mut Gait::new(rules())).2; assert!((y2 - y).abs() < 0.4, "{fps}: {y2} and {y}"); }
        let mut g = Gait::new(rules()); let mut m = 0; while let Some(v) = g.kick(FWD * 8.0 - n * 3.0, n) { m += 1; assert!(v.x == 5.0 && v.y == 6.8 && v.z == -8.0); } assert_eq!(m, 3);
    }
    #[test] fn heavy_and_thrown() {
        let mut g = Gait::new(rules()); g.leap(FWD * 8.2, 0.0, 8.2); let mut a = ask(FWD); a.floor = Vector3::ZERO; a.heavy = true; a.top = 3.0; let mut v = FWD * 20.0; for _ in 0..60 { v = g.step(1.0 / 60.0, v, a, 0.0).0; } assert!((flat(v).length() - 3.0).abs() < 0.1, "it wears off: {v}");
        a.heavy = false; a.flown = true; a.wish = Vector3::ZERO; let (w, _) = g.step(1.0, FWD * 40.0 + UP * 26.0, a, 0.0); let _ = w; let mut v = FWD * 40.0 + UP * 26.0; let mut z = 0.0; for _ in 0..60 { let (w, way) = g.step(1.0 / 60.0, v, a, 0.0); v = w; z += way.z; } assert!((z + 40.0).abs() < 0.01 && (v.y - 7.0).abs() < 0.01, "as thrown: {z} {v}");
    }
    #[test] fn hills() { // up into one costs, over a crest one flies, whoever walks notices nothing
        let up = Vector3::new(0.0, 0.8, 0.6); let go = |l: f32, from: Vector3, to: Vector3| { let mut g = Gait::new(rules()); g.mode = GROUND; g.stood = from; let mut a = ask(FWD); a.floor = to; let v = g.follow(1.0 / 60.0, FWD * l, &a); (v, g.mode) };
        let (v, m) = go(30.0, UP, up); assert!(m == GROUND && flat(v).length() < 22.0 && flat(v).length() > 15.0, "{v}"); assert_eq!(go(8.0, UP, up).0, FWD * 8.0); let (v, m) = go(30.0, up, UP); assert!(m == AIR && v.y > 20.0, "{v}"); assert_eq!(go(8.0, up, UP).1, GROUND);
    }
}
