//! Plays back something that moves on another machine. Every position carries the time at which it was true on the sender's clock, so it is shown at
//! that pace however unevenly the packets arrive. Asked for every creature and person in every frame. See docs/networking/trust.md.
use godot::prelude::*;
use std::{collections::VecDeque, f64::consts::TAU};

pub fn turn(a: f64, b: f64) -> f64 {
    let d = (b - a) % TAU;
    (2.0 * d) % TAU - d
}
fn mix(a: f64, b: f64, k: f64) -> f64 {
    a + (b - a) * k
}
/// The head of a word from the host, which rows of `row` bytes follow: its stamp in ms, and `time`, the seconds the host has been speaking, moved on with it.
/// None: not a whole word, or one that comes late. true: another host speaks, so forget all there was.
pub fn head(b: &[u8], row: usize, last: u32, time: &mut f64) -> Option<(u32, bool)> {
    if b.len() < 4 + row || !(b.len() - 4).is_multiple_of(row) {
        return None;
    }
    let ms = u32::from_le_bytes([b[0], b[1], b[2], b[3]]);
    let by = ms.wrapping_sub(last) as i32;
    let mut anew = false;
    if *time < 0.0 {
        *time = 0.0;
    } else if by > 0 {
        *time += by as f64 * 0.001;
    } else if by > -1000 {
        return None;
    } else {
        *time = 0.0;
        anew = true;
    }
    Some((ms, anew))
}

/// One sender's clock. Follows it at a small delay that grows with the unevenness of the line and shrinks again.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeBeat {
    /// The moment being shown, on the sender's clock, and how far that is behind the newest.
    #[var]
    pub t: f64,
    #[var]
    pub lag: f64,
    /// It never comes nearer than this. For senders that speak seldom.
    pub least: f64,
    now: f64,
    gap: f64,
    last: f64,
    first: f64,
    seen: VecDeque<(f64, f64)>,
    n: u64,
    pace: f64,
    base: Base<RefCounted>,
}
#[godot_api]
impl IRefCounted for NativeBeat {
    fn init(base: Base<RefCounted>) -> Self {
        Self {
            t: -1.0,
            lag: 0.12,
            least: 0.0,
            now: 0.0,
            gap: 0.05,
            last: -1.0,
            first: 0.0,
            seen: VecDeque::new(),
            n: 0,
            pace: 0.0,
            base,
        }
    }
}
#[godot_api]
impl NativeBeat {
    #[func]
    pub fn heard(&mut self, stamp: f64) {
        if !stamp.is_finite() {
            return;
        }
        if stamp < self.last - 1.0 {
            self.last = -1.0;
            self.seen.clear();
        } // the sender started over
        if stamp <= self.last {
            return;
        }
        if self.last >= 0.0 {
            self.gap = mix(self.gap, (stamp - self.last).clamp(0.01, 0.3), 0.1);
        }
        self.last = stamp;
        self.seen.push_back((self.now, self.now - stamp));
        while self.seen.len() > 64 || self.seen[0].0 < self.now - 4.0 {
            self.seen.pop_front();
        }
        self.n += 1;
        if !self.n.is_multiple_of(4) && self.n > 8 {
            return;
        }
        let mut off: Vec<f64> = self.seen.iter().map(|s| s.1).collect();
        off.sort_by(f64::total_cmp);
        self.first = off[0];
        let late = off[((off.len() - 1) as f64 * 0.95) as usize] - off[0];
        self.lag = mix(self.lag, (self.gap * 1.15 + late + 0.01).clamp(0.03, 0.4).max(self.least), 0.25);
    }
    #[func]
    pub fn step(&mut self, dt: f64) {
        self.now += dt;
        if self.seen.is_empty() {
            return;
        }
        let want = self.now - self.first - self.lag;
        if self.t < 0.0 || (want - self.t).abs() > 0.6 {
            self.t = want;
            return;
        }
        self.pace = mix(self.pace, ((want - self.t - dt) * 3.0).clamp(-0.08, 0.08), 1.0 - (-dt * 6.0).exp());
        self.t += dt + self.pace * dt; // speed up or slow down by at most 8 %, and gently: a jet at full speed shows a sudden change
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTrack {
    #[var]
    beat: Option<Gd<NativeBeat>>,
    #[var]
    pos: Vector3,
    #[var]
    yaw: f64,
    way: Way,
    err: Vector3,
    guess: bool,
    fix: bool,
    vel: Vector3,
    base: Base<RefCounted>,
}
type Way = VecDeque<(f64, Vector3, f64)>;
/// So much more in a second between two messages is a blow or a jump off a wall, no curve.
const SHARP: f32 = 8.0;
/// How fast it goes by at the i-th place. Round a sharp corner no faster than on either side of it, or the curve would swing out through the wall.
fn slope(w: &Way, i: usize) -> Vector3 {
    let (a, b) = (i.saturating_sub(1), (i + 1).min(w.len() - 1));
    if a == b {
        return Vector3::ZERO;
    }
    let pace = |a: usize, b: usize| (w[b].1 - w[a].1) / (w[b].0 - w[a].0).max(0.001) as f32;
    if a < i && i < b {
        let (p, q) = (pace(a, i), pace(i, b));
        if p.distance_to(q) > SHARP {
            let less = |p: f32, q: f32| if p * q <= 0.0 { 0.0 } else { 2.0 * p * q / (p + q) };
            return Vector3::new(less(p.x, q.x), less(p.y, q.y), less(p.z, q.z));
        }
    }
    pace(a, b)
}
/// Where it was at t, between the places i and i + 1.
fn between(w: &Way, i: usize, t: f64) -> Vector3 {
    let h = w[i + 1].0 - w[i].0;
    let k = (t - w[i].0) / h;
    let (k2, k3) = (k * k, k * k * k);
    w[i].1 * (2.0 * k3 - 3.0 * k2 + 1.0) as f32
        + slope(w, i) * (h * (k3 - 2.0 * k2 + k)) as f32
        + w[i + 1].1 * (3.0 * k2 - 2.0 * k3) as f32
        + slope(w, i + 1) * (h * (k3 - k2)) as f32
}
/// Has it been put there, by a respawn or a leap to another place? Nobody runs so far in that time, though somebody fast does get far while the line is silent.
fn put(from: &(f64, Vector3, f64), stamp: f64, at: Vector3) -> bool {
    at.distance_to(from.1) > 60.0_f32.max(100.0 * (stamp - from.0).min(1.5) as f32)
}
#[godot_api]
impl NativeTrack {
    /// Start following another clock (someone took the wheel, or let go) from where it is shown right now.
    #[func]
    fn follow(&mut self, b: Gd<NativeBeat>, at: Vector3, yaw: f64) {
        if self.beat.as_ref() != Some(&b) {
            self.seat(b, at, yaw);
        }
    }
    #[func]
    fn seat(&mut self, b: Gd<NativeBeat>, at: Vector3, yaw: f64) {
        let t = b.bind().t;
        self.beat = Some(b);
        self.pos = at;
        self.yaw = yaw;
        self.way.clear();
        self.err = Vector3::ZERO;
        self.guess = false;
        self.fix = false;
        if t >= 0.0 {
            self.way.push_back((t, at, yaw));
        }
    }
    /// The same onto something that moves, where they were seen `at` one spot and say `to`: each machine has the hull at another moment of its way. They
    /// slide over, a leap of half a metre in one picture would be seen.
    #[func]
    fn enter(&mut self, b: Gd<NativeBeat>, at: Vector3, to: Vector3, yaw: f64) {
        self.seat(b, to, yaw);
        self.err = at - to;
        self.pos = at;
    }
    #[func]
    fn push(&mut self, stamp: f64, at: Vector3, yaw: f64) {
        if !stamp.is_finite() || !at.is_finite() || !yaw.is_finite() {
            return;
        }
        if self.way.back().is_some_and(|l| stamp <= l.0) {
            return;
        }
        if self.way.back().is_some_and(|l| put(l, stamp, at)) {
            self.way.clear();
            self.guess = false;
        } // do not slide there
        if self.guess {
            self.fix = true;
        }
        let yaw = self.way.back().map_or(yaw, |l| l.2 + turn(l.2, yaw));
        self.way.push_back((stamp, at, yaw));
        if self.way.len() > 15 {
            self.way.pop_front();
        }
    }
    /// One picture further. Where it is now, and which way it looks.
    #[func]
    fn play(&mut self, dt: f64) -> Vector4 {
        let n = self.way.len();
        let (Some(b), true) = (&self.beat, n > 0) else {
            return Vector4::new(self.pos.x, self.pos.y, self.pos.z, self.yaw as f32);
        };
        let t = b.bind().t;
        let w = &self.way;
        let mut i = n - 1;
        let mut p = w[i].1;
        self.guess = false;
        self.yaw = w[i].2;
        if n > 1 && t >= w[i].0 {
            // nothing newer yet: carry on for a moment
            let h = (w[i].0 - w[i - 1].0).max(0.001);
            let over = (t - w[i].0).min(0.25);
            p += slope(w, i) * over as f32;
            self.yaw += (w[i].2 - w[i - 1].2) / h * over.min(0.1);
            self.guess = true;
        } else if n > 1 && t > w[0].0 {
            while w[i].0 > t {
                i -= 1;
            }
            p = between(w, i, t);
            self.yaw = mix(w[i].2, w[i + 1].2, (t - w[i].0) / (w[i + 1].0 - w[i].0));
        } else if n > 1 {
            p = w[0].1;
            self.yaw = w[0].2;
        }
        if self.fix {
            self.err = self.pos + self.vel * dt as f32 - p;
            self.fix = false;
        } // the guess was a little off: slide to the truth, do not jump
        self.err *= (-dt * 9.0).exp() as f32;
        if self.err.length() > 10.0 + self.vel.length().min(80.0) * 0.25 {
            self.err = Vector3::ZERO;
        }
        let now = p + self.err;
        self.vel = (now - self.pos) / dt.max(0.001) as f32;
        self.pos = now;
        Vector4::new(now.x, now.y, now.z, self.yaw as f32)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn way(gap: f64, f: impl Fn(f64) -> Vector3) -> Way {
        (0..15)
            .map(|i| {
                let t = i as f64 * gap;
                (t, f(t), 0.0)
            })
            .collect()
    }
    fn most(w: &Way, f: impl Fn(Vector3) -> f32) -> f32 {
        let mut m = f32::MIN;
        for i in 0..14 {
            for k in 0..20 {
                m = m.max(f(between(w, i, w[i].0 + (w[i + 1].0 - w[i].0) * k as f64 / 20.0)));
            }
        }
        m
    }
    #[test]
    fn nobody_is_drawn_through_a_wall() {
        for v in [10.0f32, 30.0, 60.0] {
            for gap in [0.0333, 0.1, 0.2] {
                // into a wall at x = 0, and off it by a jump
                let hit = 5.0 * gap;
                let stop = way(gap, |t| Vector3::new((t - hit).min(0.0) as f32 * v, 0.0, 0.0));
                assert!(most(&stop, |p| p.x) < 0.01, "{v} m/s, {gap} s: {}", most(&stop, |p| p.x));
                let off = way(gap, |t| Vector3::new(-((t - hit).abs() as f32) * v, 0.0, t as f32 * 20.0));
                assert!(most(&off, |p| p.x) < 0.01, "off it: {}", most(&off, |p| p.x));
            }
        }
    }
    #[test]
    fn curves_stay_round() {
        // 30 m/s round a bend of 20 m, seen every 33 ms
        let f = |t: f64| {
            let a = t * 1.5;
            Vector3::new(a.cos() as f32, 0.0, a.sin() as f32) * 20.0
        };
        let w = way(0.0333, f);
        for i in 1..13 {
            let t = w[i].0 + 0.0166;
            assert!(between(&w, i, t).distance_to(f(t)) < 0.01);
        }
    }
    #[test]
    fn fast_is_not_far_away() {
        let at = |x: f32| Vector3::new(x, 0.0, 0.0);
        assert!(!put(&(0.0, at(0.0), 0.0), 1.2, at(72.0)), "60 m/s through a silence of 1.2 s");
        assert!(put(&(0.0, at(0.0), 0.0), 0.033, at(61.0)), "a respawn");
        assert!(put(&(0.0, at(0.0), 0.0), 5.0, at(400.0)));
    }
}
