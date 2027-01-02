//! How fast time runs in a fight. A blow that lands stops the world for a blink, lets it crawl while the eye takes it in, and then
//! throws it forward again, a little faster than before. Counted in real seconds, so slowing the world does not slow this down.
use godot::prelude::*;

/// stop: nothing moves. low: how slow it gets, keep: for how long. back: the way to full speed. rush: how far it overshoots.
struct Beat {
    stop: f32,
    low: f32,
    keep: f32,
    back: f32,
    rush: f32,
}
const fn b(stop: f32, low: f32, keep: f32, back: f32, rush: f32) -> Beat {
    Beat { stop, low, keep, back, rush }
}
/// In the order of Tempo.gd callers: a quick cut lands, a heavy one, somebody falls, a parry, you are hit, a heavy blow is raised. Then what lands with a
/// weapon of its own weight, see `land`: sword of Gideon quick and heavy, spear quick and heavy, breaker quick and heavy, a riposte, somebody runs into a braced spear.
const KINDS: [Beat; 16] = [
    b(0.045, 0.32, 0.05, 0.16, 0.22),
    b(0.075, 0.16, 0.15, 0.28, 0.35),
    b(0.085, 0.12, 0.26, 0.42, 0.30),
    b(0.090, 0.14, 0.34, 0.36, 0.40),
    b(0.050, 0.42, 0.04, 0.16, 0.10),
    b(0.0, 0.50, 0.05, 0.05, 0.85),
    b(0.055, 0.26, 0.06, 0.18, 0.25),
    b(0.090, 0.14, 0.16, 0.30, 0.35),
    b(0.035, 0.36, 0.04, 0.14, 0.18),
    b(0.070, 0.18, 0.12, 0.24, 0.35),
    b(0.075, 0.20, 0.08, 0.22, 0.28),
    b(0.105, 0.10, 0.18, 0.34, 0.30),
    b(0.080, 0.14, 0.16, 0.26, 0.40),
    b(0.085, 0.14, 0.18, 0.28, 0.30),
    b(0.015, 0.55, 0.02, 0.10, 0.12),
    b(0.045, 0.30, 0.05, 0.16, 0.25),
];

/// When things happen in a blow, in seconds from its start. lands: it meets what stands there. next: another blow may begin. done: the weapon is held still again. bound,
/// free: between these two the weapon has you, and neither a roll nor a raised guard cuts it short. push, speed: when it pulls you on, and how fast in m/s.
/// raise: until then it is drawn back, which a better weapon does a fifth sooner.
pub struct Blow {
    pub lands: f32,
    pub next: f32,
    pub done: f32,
    pub bound: f32,
    pub free: f32,
    pub push: f32,
    pub speed: f32,
    pub raise: f32,
}
const fn o(lands: f32, next: f32, done: f32, bound: f32, free: f32, push: f32, speed: f32, raise: f32) -> Blow {
    Blow { lands, next, done, bound, free, push, speed, raise }
}
/// For each weapon in the order of `arms::ARMS`: three quick blows, the heavy one, what only it can. The strokes in `arms` are drawn to these.
/// Places 5 and 6 are the fourth and fifth quick blow, which only the fang has.
pub const BLOWS: [[Blow; 7]; 5] = [
    [
        o(0.095, 0.34, 0.36, 0.0, 0.0, 0.0, 3.4, 0.0),
        o(0.095, 0.34, 0.36, 0.0, 0.0, 0.0, 3.4, 0.0),
        o(0.128, 0.36, 0.40, 0.0, 0.0, 0.03, 3.8, 0.0),
        o(0.345, 0.62, 0.62, 0.30, 0.42, 0.27, 6.0, 0.28),
        o(0.120, 0.42, 0.48, 0.0, 0.0, 0.04, 5.0, 0.0),
        o(0.095, 0.34, 0.36, 0.0, 0.0, 0.0, 3.4, 0.0),
        o(0.095, 0.34, 0.36, 0.0, 0.0, 0.0, 3.4, 0.0),
    ],
    [
        o(0.150, 0.42, 0.66, 0.08, 0.26, 0.06, 4.2, 0.0),
        o(0.150, 0.42, 0.66, 0.08, 0.26, 0.06, 4.2, 0.0),
        o(0.200, 0.50, 0.82, 0.05, 0.46, 0.08, 4.6, 0.0),
        o(0.430, 0.84, 1.00, 0.36, 0.64, 0.33, 6.0, 0.33),
        o(0.430, 0.84, 1.00, 0.36, 0.64, 0.33, 6.0, 0.33),
        o(0.150, 0.42, 0.66, 0.08, 0.26, 0.06, 4.2, 0.0),
        o(0.150, 0.42, 0.66, 0.08, 0.26, 0.06, 4.2, 0.0),
    ],
    [
        o(0.125, 0.55, 0.62, 0.08, 0.17, 0.05, 3.0, 0.0),
        o(0.140, 0.55, 0.62, 0.09, 0.19, 0.06, 3.0, 0.0),
        o(0.225, 0.55, 0.74, 0.14, 0.32, 0.10, 2.4, 0.0),
        o(0.400, 0.80, 0.96, 0.30, 0.50, 0.26, 9.0, 0.24),
        o(0.300, 0.30, 0.40, 0.0, 0.0, 0.0, 0.0, 0.0),
        o(0.125, 0.55, 0.62, 0.08, 0.17, 0.05, 3.0, 0.0),
        o(0.140, 0.55, 0.62, 0.09, 0.19, 0.06, 3.0, 0.0),
    ],
    [
        o(0.440, 0.95, 1.20, 0.33, 0.60, 0.33, 3.6, 0.0),
        o(0.440, 0.95, 1.20, 0.34, 0.60, 0.34, 3.6, 0.0),
        o(0.440, 0.95, 1.20, 0.33, 0.60, 0.33, 3.6, 0.0),
        o(0.530, 1.10, 1.32, 0.42, 0.88, 0.42, 4.5, 0.40),
        o(0.530, 1.10, 1.32, 0.42, 0.88, 0.42, 4.5, 0.40),
        o(0.440, 0.95, 1.20, 0.33, 0.60, 0.33, 3.6, 0.0),
        o(0.440, 0.95, 1.20, 0.34, 0.60, 0.34, 3.6, 0.0),
    ],
    [
        o(0.085, 0.30, 0.36, 0.00, 0.00, 0.04, 3.2, 0.00),
        o(0.080, 0.28, 0.34, 0.00, 0.00, 0.04, 3.2, 0.00),
        o(0.075, 0.26, 0.32, 0.00, 0.00, 0.04, 3.2, 0.00),
        o(0.260, 0.52, 0.62, 0.18, 0.30, 0.20, 6.0, 0.20),
        o(0.150, 0.45, 0.52, 0.00, 0.00, 0.04, 8.0, 0.00),
        o(0.070, 0.24, 0.30, 0.00, 0.00, 0.04, 3.2, 0.00),
        o(0.110, 0.46, 0.50, 0.00, 0.00, 0.04, 3.2, 0.00),
    ],
];
/// From the second tier on the heavy blow is raised a fifth sooner: how fast its time runs until then, and by how much everything after it comes earlier.
pub const HASTE: f32 = 1.25;
/// -> the eight numbers of `Blow`, as they are for this tier.
pub fn beat(weapon: usize, blow: usize, tier: i32) -> [f32; 8] {
    let b = &BLOWS[weapon.clamp(1, 5) - 1][blow.min(6)];
    let early = if blow == 3 && tier >= 2 { b.raise * (1.0 - 1.0 / HASTE) } else { 0.0 };
    let e = |t: f32| if t >= b.raise { t - early } else { t / if early > 0.0 { HASTE } else { 1.0 } };
    [e(b.lands), e(b.next), e(b.done), e(b.bound), e(b.free), e(b.push), b.speed, e(b.raise)]
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTempo {
    t: f32,
    now: usize,
    long: f32,
    #[init(val = 1.0)]
    scale: f32,
    tired: f32,
    heat: f32,
    on: bool,
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeTempo {
    /// A blow of this kind lands. Blows that follow each other quickly count for less, or a brawl would never move.
    #[func]
    fn strike(&mut self, kind: i64) {
        let k = (kind.max(0) as usize).min(KINDS.len() - 1);
        let long = 1.0 / (1.0 + self.tired);
        let left = if self.on {
            let n = &KINDS[self.now];
            (n.stop + n.keep) * self.long - self.t
        } else {
            0.0
        };
        if (KINDS[k].stop + KINDS[k].keep) * long < left {
            return;
        }
        self.now = k;
        self.t = 0.0;
        self.long = long;
        self.on = true;
        if k != 5 {
            self.tired += if matches!(k, 0 | 6 | 8 | 14) { 0.45 } else { 0.30 };
        }
    }
    /// A blow of this weapon (0 the old blade, then as in Figures.ARMS) meets somebody. blow: 0 to 2 quick, 3 heavy, 4 what only this weapon can.
    #[func]
    fn land(&mut self, weapon: i64, blow: i64) {
        let heavy = (blow >= 3) as i64;
        self.strike(match (weapon, blow) {
            (1, 4) => 12,
            (3, 4) => 13,
            (5, _) => 14 + heavy,
            (2..=4, _) => 4 + (weapon - 1) * 2 + heavy,
            _ => heavy,
        });
    }
    /// -> [lands, next, done, bound, free, push, speed, raise] of a blow, see `Blow`. For whoever strikes, and for the rules.
    #[func]
    fn beats(weapon: i64, blow: i64, tier: i64) -> PackedFloat32Array {
        PackedFloat32Array::from(beat(weapon.clamp(1, 5) as usize, blow.clamp(0, 6) as usize, tier as i32))
    }
    /// -> how fast the world runs now, 1 is as always.
    #[func]
    fn step(&mut self, real: f32) -> f32 {
        let real = real.clamp(0.0, 0.1);
        self.tired = (self.tired - real * 0.55).max(0.0);
        let mut want = 1.0;
        if self.on {
            self.t += real;
            let n = &KINDS[self.now];
            let l = self.long;
            let (a, c, d) = (n.stop * l, (n.stop + n.keep) * l, (n.stop + n.keep) * l + n.back);
            let x = self.t;
            want = if x < a {
                0.02
            } else if x < c {
                n.low
            } else if x < d {
                let k = (x - c) / n.back;
                n.low + (1.0 + n.rush - n.low) * k * k * (3.0 - 2.0 * k)
            } else {
                let k = (x - d) / 0.14;
                if k >= 1.0 {
                    self.on = false;
                    1.0
                } else {
                    1.0 + n.rush * (1.0 - k)
                }
            };
        }
        self.scale = want;
        let hot = ((1.0 - want) * 1.25).clamp(0.0, 1.0);
        self.heat += (hot - self.heat) * (1.0 - (-real * if hot > self.heat { 40.0 } else { 7.0 }).exp());
        want
    }
    #[func]
    fn scale(&self) -> f32 {
        self.scale
    }
    /// 0 to 1: how much of the moment is left in the picture. For the lens and the brush.
    #[func]
    fn heat(&self) -> f32 {
        self.heat
    }
}
