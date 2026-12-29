//! Plays back something that moves on another machine. Every position carries the time at which it was true on the sender's clock, so it is shown at
//! that pace however unevenly the packets arrive. Asked for every creature and person in every frame. See docs/NETWORKING.md.
use godot::prelude::*;
use std::{collections::VecDeque, f64::consts::TAU};

pub fn turn(a: f64, b: f64) -> f64 { let d = (b - a) % TAU; (2.0 * d) % TAU - d }
fn mix(a: f64, b: f64, k: f64) -> f64 { a + (b - a) * k }

/// One sender's clock. Follows it at a small delay that grows with the unevenness of the line and shrinks again.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeBeat {
    /// The moment being shown, on the sender's clock, and how far that is behind the newest.
    #[var] pub t: f64, #[var] pub lag: f64,
    /// It never comes nearer than this. For senders that speak seldom.
    pub least: f64,
    now: f64, gap: f64, last: f64, first: f64, seen: VecDeque<(f64, f64)>, n: u64, pace: f64, base: Base<RefCounted>,
}
#[godot_api]
impl IRefCounted for NativeBeat { fn init(base: Base<RefCounted>) -> Self { Self { t: -1.0, lag: 0.12, least: 0.0, now: 0.0, gap: 0.05, last: -1.0, first: 0.0, seen: VecDeque::new(), n: 0, pace: 0.0, base } } }
#[godot_api]
impl NativeBeat {
    #[func]
    pub fn heard(&mut self, stamp: f64) {
        if !stamp.is_finite() { return; } if stamp < self.last - 1.0 { self.last = -1.0; self.seen.clear(); } // the sender started over
        if stamp <= self.last { return; }
        if self.last >= 0.0 { self.gap = mix(self.gap, (stamp - self.last).clamp(0.01, 0.3), 0.1); }
        self.last = stamp; self.seen.push_back((self.now, self.now - stamp)); while self.seen.len() > 64 || self.seen[0].0 < self.now - 4.0 { self.seen.pop_front(); }
        self.n += 1; if self.n % 4 != 0 && self.n > 8 { return; }
        let mut off: Vec<f64> = self.seen.iter().map(|s| s.1).collect(); off.sort_by(f64::total_cmp); self.first = off[0]; let late = off[((off.len() - 1) as f64 * 0.95) as usize] - off[0]; self.lag = mix(self.lag, (self.gap * 1.15 + late + 0.01).clamp(0.03, 0.4).max(self.least), 0.25);
    }
    #[func]
    pub fn step(&mut self, dt: f64) {
        self.now += dt; if self.seen.is_empty() { return; }
        let want = self.now - self.first - self.lag; if self.t < 0.0 || (want - self.t).abs() > 0.6 { self.t = want; return; }
        self.pace = mix(self.pace, ((want - self.t - dt) * 3.0).clamp(-0.08, 0.08), 1.0 - (-dt * 6.0).exp()); self.t += dt + self.pace * dt; // speed up or slow down by at most 8 %, and gently: a jet at full speed shows a sudden change
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTrack {
    #[var] beat: Option<Gd<NativeBeat>>, #[var] pos: Vector3, #[var] yaw: f64,
    way: VecDeque<(f64, Vector3, f64)>, err: Vector3, guess: bool, fix: bool, vel: Vector3, base: Base<RefCounted>,
}
impl NativeTrack {
    fn slope(&self, i: usize) -> Vector3 { let (a, b) = (i.saturating_sub(1), (i + 1).min(self.way.len() - 1)); if a == b { return Vector3::ZERO; } (self.way[b].1 - self.way[a].1) / (self.way[b].0 - self.way[a].0).max(0.001) as f32 }
}
#[godot_api]
impl NativeTrack {
    /// Start following another clock (someone took the wheel, or let go) from where it is shown right now.
    #[func] fn follow(&mut self, b: Gd<NativeBeat>, at: Vector3, yaw: f64) { if self.beat.as_ref() != Some(&b) { self.seat(b, at, yaw); } }
    #[func]
    fn seat(&mut self, b: Gd<NativeBeat>, at: Vector3, yaw: f64) { let t = b.bind().t; self.beat = Some(b); self.pos = at; self.yaw = yaw; self.way.clear(); self.err = Vector3::ZERO; self.guess = false; self.fix = false; if t >= 0.0 { self.way.push_back((t, at, yaw)); } }
    /// The same onto something that moves, where they were seen `at` one spot and say `to`: each machine has the hull at another moment of its way. They
    /// slide over, a leap of half a metre in one picture would be seen.
    #[func] fn enter(&mut self, b: Gd<NativeBeat>, at: Vector3, to: Vector3, yaw: f64) { self.seat(b, to, yaw); self.err = at - to; self.pos = at; }
    #[func]
    fn push(&mut self, stamp: f64, at: Vector3, yaw: f64) {
        if !stamp.is_finite() || !at.is_finite() || !yaw.is_finite() { return; } if self.way.back().is_some_and(|l| stamp <= l.0) { return; }
        if self.way.back().is_some_and(|l| at.distance_to(l.1) > 60.0) { self.way.clear(); self.guess = false; } // respawn or teleport: do not slide there
        if self.guess { self.fix = true; }
        let yaw = self.way.back().map_or(yaw, |l| l.2 + turn(l.2, yaw)); self.way.push_back((stamp, at, yaw)); if self.way.len() > 15 { self.way.pop_front(); }
    }
    /// One picture further. Where it is now, and which way it looks.
    #[func]
    fn play(&mut self, dt: f64) -> Vector4 {
        let n = self.way.len(); let (Some(b), true) = (&self.beat, n > 0) else { return Vector4::new(self.pos.x, self.pos.y, self.pos.z, self.yaw as f32) };
        let t = b.bind().t; let w = &self.way; let mut i = n - 1; let mut p = w[i].1; self.guess = false; self.yaw = w[i].2;
        if n > 1 && t >= w[i].0 { // nothing newer yet: carry on for a moment
            let h = (w[i].0 - w[i - 1].0).max(0.001); let over = (t - w[i].0).min(0.25); p += self.slope(i) * over as f32; self.yaw += (w[i].2 - w[i - 1].2) / h * over.min(0.1); self.guess = true;
        } else if n > 1 && t > w[0].0 {
            while w[i].0 > t { i -= 1; } let h = w[i + 1].0 - w[i].0; let k = (t - w[i].0) / h; let (k2, k3) = (k * k, k * k * k);
            p = w[i].1 * (2.0 * k3 - 3.0 * k2 + 1.0) as f32 + self.slope(i) * (h * (k3 - 2.0 * k2 + k)) as f32 + w[i + 1].1 * (3.0 * k2 - 2.0 * k3) as f32 + self.slope(i + 1) * (h * (k3 - k2)) as f32; self.yaw = mix(w[i].2, w[i + 1].2, k);
        } else if n > 1 { p = w[0].1; self.yaw = w[0].2; }
        if self.fix { self.err = self.pos + self.vel * dt as f32 - p; self.fix = false; } // the guess was a little off: slide to the truth, do not jump
        self.err *= (-dt * 9.0).exp() as f32; if self.err.length_squared() > 100.0 { self.err = Vector3::ZERO; }
        let now = p + self.err; self.vel = (now - self.pos) / dt.max(0.001) as f32; self.pos = now; Vector4::new(now.x, now.y, now.z, self.yaw as f32)
    }
}
