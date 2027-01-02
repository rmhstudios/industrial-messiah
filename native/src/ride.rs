//! How vehicles move. Small fixed steps, so the feel does not depend on the frame rate.
//! Crawlers have mass, limited grip and four sprung track units. Flyers carry their momentum through a turn. Birds have to win their height and speed.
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
struct Body {
    y: f32,
    vy: f32,
    p: f32,
    vp: f32,
    r: f32,
    vr: f32,
    x: f32,
    z: f32,
    speed: f32,
    push: f32,
    fresh: bool,
}
impl Body {
    /// At rest there for the first time: leaning as the ground does and no foot deeper in it than its spring gives. On twisted ground
    /// it would else begin with two feet buried and be thrown into the air, whoever stands on it included.
    fn at_rest(g: &[f32; 4], (sx, sz): (f32, f32), at: Vector2) -> Body {
        let (p, r) = ((g[0] + g[1] - g[2] - g[3]) / (16.8 * sz), (g[0] + g[2] - g[1] - g[3]) / (12.0 * sx));
        let y = FEET.iter().zip(g).map(|(&(x, z), g)| g + z * sz * p + x * sx * r).fold(f32::MIN, f32::max);
        Body { y: y - SAG, vy: 0.0, p, vp: 0.0, r, vr: 0.0, x: at.x, z: at.y, speed: 0.0, push: 0.0, fresh: true }
    }
    fn step(&mut self, g: &[f32; 4], (sx, sz): (f32, f32), push: f32, side: f32, level: &Body) {
        let (mut f, mut mp, mut mr) = (-G, 0.0, 0.0);
        for (i, &(x, z)) in FEET.iter().enumerate() {
            let (x, z) = (x * sx, z * sz);
            let y = self.y - z * self.p - x * self.r;
            let v = self.vy - z * self.vp - x * self.vr;
            let s = g[i] - y;
            if s < -0.6 {
                continue;
            } // hangs in the air
            let k = (SPRING * s - DAMP * v).max(0.0);
            f += k;
            mp -= k * z;
            mr -= k * x;
        }
        self.vy += f * H;
        self.vp += (mp / (15.0 * sz * sz) + push * 0.16 / sz + (level.p - self.p) * HOME - self.vp * CALM) * H;
        self.vr += (mr / (8.0 * sx * sx) + side * 0.10 / sx + (level.r - self.r) * HOME - self.vr * CALM) * H;
        self.y += self.vy * H;
        self.p += self.vp * H;
        self.r += self.vr * H;
        // The hull never sinks into the ground, however hard it lands.
        let low = (g[0] + g[1] + g[2] + g[3]) * 0.25 - 0.9;
        if self.y < low {
            self.y = low;
            self.vy = self.vy.max(0.0);
        }
    }
}

/// One picture of a hull that hung like `b` in the last one and now stands `at` there, looking to `yaw`. `half`: from its middle to a track
/// unit, right and back. A long one feels the ground all along its side.
fn hang(b: Option<Body>, height: impl Fn(f32, f32) -> f32, at: Vector2, yaw: f32, half: Vector2, dt: f32) -> Body {
    let (sx, sz) = (half.x / 3.0, half.y / 4.2);
    let along: &[f32] = if sz > 2.0 { &[1.0, 0.66, 0.33] } else { &[1.0] };
    let far = sz;
    let sz = sz * along.iter().sum::<f32>() / along.len() as f32;
    let on = (sx, sz);
    let (s, c) = yaw.sin_cos();
    let g = FEET.map(|(x, z)| {
        along
            .iter()
            .map(|k| {
                let (x, z) = (x * sx, z * far * k);
                height(at.x + c * x + s * z, at.y - s * x + c * z)
            })
            .sum::<f32>()
            / along.len() as f32
    });
    let level = Body::at_rest(&g, on, at);
    let mut b =
        b.filter(|b| Vector2::new(b.x, b.z).distance_to(at) <= 4.0 + 30.0 * dt && b.y.is_finite()).unwrap_or(level);
    if dt > 0.0 {
        let v = ((at.x - b.x) * -s + (at.y - b.z) * -c) / dt;
        let a = if b.fresh { 0.0 } else { ((v - b.speed) / dt).clamp(-8.0, 8.0) };
        b.push += (a - b.push) * (1.0 - (-dt * 8.0).exp());
        b.speed = v;
        b.fresh = false;
        (b.x, b.z) = (at.x, at.y);
        let n = (dt / H).round().max(1.0) as i32;
        let push = b.push;
        for _ in 0..n {
            b.step(&g, on, push, 0.0, &level);
        }
    }
    b
}
/// As it is drawn there.
fn drawn(b: &Body, at: Vector2, yaw: f32) -> Transform3D {
    let (p, r) = (b.p.clamp(-0.7, 0.7), b.r.clamp(-0.7, 0.7));
    Transform3D::new(
        Basis::from_axis_angle(Vector3::UP, yaw)
            * Basis::from_axis_angle(Vector3::RIGHT, p)
            * Basis::from_axis_angle(Vector3::BACK, -r),
        Vector3::new(at.x, b.y + SAG, at.y),
    )
}

/// A boat on its keel: `at`, where it looks, m/s and how fast it turns. `half`: from its middle to its side and to its bow.
struct Hull {
    x: f32,
    z: f32,
    yaw: f32,
    vx: f32,
    vz: f32,
    spin: f32,
}
impl Hull {
    /// One step under oars. It glides on for long, turns best at some speed, and hardly goes sideways. Where the water is shallower than `draft` the bottom holds the end that
    /// is over it and the rest swings round. `free`: nothing built ahead.
    fn step(
        &mut self,
        throttle: f32,
        steer: f32,
        top: f32,
        draft: f32,
        half: Vector2,
        free: bool,
        deep: &impl Fn(f32, f32) -> f32,
    ) {
        let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos());
        let (rx, rz) = (-fz, fx);
        let (mut v, mut s) = (self.vx * fx + self.vz * fz, self.vx * rx + self.vz * rz);
        let push = if throttle < 0.0 { throttle * 0.5 } else { throttle };
        v += (push * 2.0 - 2.0 * v * v.abs() / (top * top) - v * 0.12) * H;
        s -= s * 1.8 * H;
        if !free && v * throttle >= 0.0 {
            v = 0.0;
        }
        let turn = steer * (0.35 + 0.45 * (v.abs() / 3.0).min(1.0)) * if v < -0.3 { -1.0 } else { 1.0 };
        self.spin += (turn - self.spin) * 2.2 * H;
        (self.vx, self.vz) = (fx * v + rx * s, fz * v + rz * s);
        for (a, b) in [(0.0, 1.0), (0.0, -1.0), (1.0, 0.45), (-1.0, 0.45), (1.0, -0.45), (-1.0, -0.45)] {
            let (ox, oz) = (rx * a * half.x + fx * b * half.y, rz * a * half.x + fz * b * half.y);
            let (px, pz) = (self.x + ox, self.z + oz);
            let short = draft - deep(px, pz);
            if short <= 0.0 {
                continue;
            }
            let (gx, gz) = (deep(px + 1.0, pz) - deep(px - 1.0, pz), deep(px, pz + 1.0) - deep(px, pz - 1.0));
            let l = gx.hypot(gz);
            let (nx, nz) = if l > 1e-3 { (gx / l, gz / l) } else { (-ox / ox.hypot(oz), -oz / ox.hypot(oz)) }; // to where it is deeper
            let into = self.vx * nx + self.vz * nz;
            if into < 0.0 {
                self.vx -= nx * into * 1.15;
                self.vz -= nz * into * 1.15;
            }
            let off = (short * 3.0).min(2.0) * H;
            self.x += nx * off;
            self.z += nz * off;
            self.spin += (oz * nx - ox * nz) * (short.min(0.5) * 1.5 * H);
            self.spin -= self.spin * 3.0 * H;
        }
        self.yaw += self.spin * H;
        self.x = (self.x + self.vx * H).clamp(-920.0, 920.0);
        self.z = (self.z + self.vz * H).clamp(-920.0, 920.0);
    }
}

/// How well tracks hold sideways for this step, and `loose` runs down.
fn grip(loose: &mut f32, rock: bool) -> f32 {
    if *loose > 0.0 {
        *loose = (*loose - H).max(0.0);
        1.2
    } else if rock {
        9.0
    } else {
        5.0
    }
}

// ---------------------------------------------------------------- birds that beat their wings
const CEIL: f32 = 260.0;
const EDGE: f32 = 985.0;
const STEEP: f32 = 1.35; // radians: no path goes straight up or down
const FALL: f32 = 4.0; // m/s it sinks at most below its slowest speed, wings spread

fn fine(x: f32, or: f32) -> f32 {
    if x.is_finite() {
        x
    } else {
        or
    }
}
fn mix(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t.clamp(0.0, 1.0)
}

/// `Data.wings(kind)`, see there.
#[derive(Clone, Copy)]
struct Wings {
    glide: f32,
    stoop: f32,
    slow: f32,
    sink: f32,
    push: f32,
    climb: f32,
    breath: f32,
    rest: f32,
    turn: f32,
    walk: f32,
}
impl Wings {
    fn of(w: &[f32]) -> Option<Wings> {
        let &[glide, stoop, slow, sink, push, climb, breath, rest, turn, walk] = w else { return None };
        if w.iter().any(|x| !(0.01..1000.0).contains(x)) {
            return None;
        }
        (FALL < slow && slow < glide && glide < stoop && sink < 3.0).then_some(Wings {
            glide,
            stoop,
            slow,
            sink,
            push,
            climb,
            breath,
            rest,
            turn,
            walk,
        })
    }
    /// What the air takes from it, m/s². In a glide it sinks slowest at `glide`, and 3 m/s at `slow`. Above that spread wings are held back, most of all
    /// in a dive, and folded ones hardly until shortly before `stoop`.
    fn drag(&self, v: f32, path: f32, fold: f32) -> f32 {
        let off = (v - self.glide) / if v < self.glide { self.glide - self.slow } else { self.glide };
        let loss = self.sink + if v < self.glide { 3.0 - self.sink } else { self.sink } * (off * off).min(1.0);
        let (fast, far) = ((v - self.glide).max(0.0), self.stoop - self.glide);
        let spread = (0.35 + 0.65 * (-path.sin()).max(0.0)) * (2.0 * fast / far).powi(2).min(1.3);
        G * (loss * (v / self.slow).min(1.0).powi(2) / v.max(self.slow * 0.5) + mix(spread, (fast / far).powi(6), fold))
    }
}

/// `Data.UPDRAFT`, and the fires near the pilot: x, z, m/s.
#[derive(Default)]
struct Air {
    wind: (f32, f32),
    slope: f32,
    most: f32,
    over: f32,
    wide: f32,
    high: f32,
    rest: f32,
    fires: Vec<[f32; 3]>,
}
impl Air {
    /// m/s it goes up there. Fires side by side share the air they draw, so all of them lift at most half as much again as the hottest.
    fn rise(&self, ground: &impl Fn(f32, f32) -> f32, x: f32, z: f32, y: f32) -> f32 {
        let high = (y - ground(x, z)).max(0.0);
        let (mut hot, mut sum, mut up) = (0.0f32, 0.0, 0.0);
        let fade = |far: f32| (1.0 - far * far).max(0.0); // strong for most of the way, then soon gone
        if high < self.over {
            let hill = (ground(x + 10.0, z) - ground(x - 10.0, z)) * self.wind.0
                + (ground(x, z + 10.0) - ground(x, z - 10.0)) * self.wind.1;
            up = (hill / 20.0 * self.slope).clamp(0.0, self.most) * fade(high / self.over);
        }
        if high < self.high {
            for f in &self.fires {
                let d = ((x - f[0]).powi(2) + (z - f[1]).powi(2)) / (self.wide * self.wide);
                if d < 1.0 {
                    let m = f[2] * fade(d);
                    hot = hot.max(m);
                    sum += m;
                }
            }
        }
        up + sum.min(hot * 1.5) * fade(high / self.high.max(1.0))
    }
}

/// What the pilot asks of it, as `soar` takes it.
#[derive(Clone, Copy)]
struct Reins {
    beat: f32,
    light: f32,
    fold: f32,
    brake: f32,
    bank: f32,
    yaw: f32,
    pitch: f32,
    floor: f32,
}
impl Reins {
    /// Whatever was asked, as numbers one can fly by. `ahead`: where it looks now.
    fn of([beat, light, fold, brake, bank, yaw, pitch, floor]: [f32; 8], ahead: f32) -> Reins {
        let one = |x: f32| fine(x, 0.0).clamp(0.0, 1.0);
        Reins {
            beat: one(beat),
            light: one(light),
            fold: one(fold),
            brake: one(brake),
            bank: fine(bank, 0.0).clamp(-1.0, 1.0),
            yaw: fine(yaw, ahead),
            pitch: fine(pitch, 0.0).clamp(-STEEP, STEEP),
            floor: fine(floor, f32::NEG_INFINITY),
        }
    }
}

/// A bird in the air is where it is, how fast it goes and how steeply: `v` along its `path`. Height and speed are the same purse, only wings and rising air
/// put something in, and the air always takes. `fold`, `stroke`, `lift`: its wings and the air under it, which do not change at once.
struct Bird {
    x: f32,
    z: f32,
    y: f32,
    yaw: f32,
    spin: f32,
    v: f32,
    path: f32,
    stands: bool,
    fold: f32,
    stroke: f32,
    lift: f32,
    breath: f32,
    rest: f32,
}
impl Default for Bird {
    fn default() -> Self {
        Bird {
            x: 0.0,
            z: 0.0,
            y: 0.0,
            yaw: 0.0,
            spin: 0.0,
            v: 0.0,
            path: 0.0,
            stands: false,
            fold: 0.0,
            stroke: 0.0,
            lift: 0.0,
            breath: 1.0,
            rest: 0.0,
        }
    }
}
impl Bird {
    /// Set down there. Its breath it keeps.
    fn at(&mut self, x: f32, z: f32, yaw: f32, y: f32) {
        *self = Bird {
            x: fine(x, 0.0),
            z: fine(z, 0.0),
            y: fine(y, 0.0),
            yaw: fine(yaw, 0.0),
            breath: self.breath,
            ..Default::default()
        };
    }
    fn soar(&mut self, w: &Wings, r: &Reins, ground: &impl Fn(f32, f32) -> f32, air: &Air, dt: f32) -> [f32; 12] {
        self.rest += fine(dt, 0.0).clamp(0.0, 0.1);
        while self.rest >= H {
            self.rest -= H;
            self.step(w, r, ground, air);
        }
        // Drawn where it is by now and not at the last step: at 75 m/s one step more or less in a picture would be seen as a tremble.
        let (t, (s, c)) = (self.rest, self.yaw.sin_cos());
        let on = self.v * self.path.cos();
        let x = (self.x - s * on * t).clamp(-EDGE, EDGE);
        let z = (self.z - c * on * t).clamp(-EDGE, EDGE);
        let y = if self.stands {
            self.y
        } else {
            (self.y + (self.v * self.path.sin() + self.lift) * t).clamp(ground(x, z).max(r.floor).min(CEIL), CEIL)
        };
        let up = if self.stands { 0.0 } else { 1.0 };
        let raise = 0.2 * ((w.glide - self.v) / (w.glide - w.slow)).clamp(0.0, 1.0) * (1.0 - self.fold); // slow, it holds its breast against the air
        [
            x,
            z,
            self.yaw + self.spin * t,
            on,
            y,
            (self.v * self.spin / G).atan().clamp(-1.1, 1.1) * up,
            -(self.path + raise) * up,
            self.breath,
            self.lift,
            1.0 - up,
            self.stroke,
            self.v,
        ]
    }
    fn step(&mut self, w: &Wings, r: &Reins, ground: &impl Fn(f32, f32) -> f32, air: &Air) {
        let under = |x: f32, z: f32| ground(x, z).max(r.floor).min(CEIL);
        let work = r.beat.max(r.light / 3.0 * if self.stands { 0.0 } else { 1.0 }) * (1.0 - self.fold);
        let force = mix(1.0 / 3.0, 1.0, self.breath * 25.0); // the last strokes grow weak, not all at once
        self.stroke += (work * force - self.stroke) * 8.0 * H;
        self.fold += (r.fold - self.fold) * 8.0 * H;
        let gain = if work > 0.02 {
            -work / w.breath
        } else {
            (if self.stands { 4.0 } else { 1.0 + (air.rest - 1.0).max(0.0) * self.lift.min(1.0) }) / w.rest
        };
        self.breath = (self.breath + gain * H).clamp(0.0, 1.0);
        let most = w.turn * (1.0 + 0.5 * r.bank.abs());
        let off = (r.yaw - self.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU) - std::f32::consts::PI;
        self.spin += ((off * 3.0 + r.bank * w.turn * 0.8).clamp(-most, most) - self.spin) * 6.0 * H;
        self.yaw += self.spin * H;
        let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos());
        let was = self.v;
        if self.stands {
            // On its feet. Beating it runs until the wings carry it, sooner the stronger they beat, and the ground bears it for so long.
            if r.beat > 0.1 {
                self.v += r.beat * if self.v < w.slow * 0.5 { w.slow * 2.0 } else { w.push * force } * H;
                if self.v > w.slow * (1.25 - 0.75 * force) {
                    self.stands = false;
                    self.path = 0.6 * force;
                }
            } else {
                let want = w.walk * r.light * (1.0 - r.brake);
                if self.v > want {
                    self.v = (self.v - (4.0 + self.v * (0.8 + r.brake)) * H).max(want);
                } else {
                    self.v = (self.v + 5.0 * H).min(want);
                }
                if r.pitch > 0.15 && r.brake < 0.1 && self.v > w.slow * 1.3 {
                    self.stands = false;
                }
            }
        } else {
            let high = (self.y - under(self.x, self.z)).max(0.0);
            let open = 1.0 - self.fold;
            let v = self.v;
            // The wings: a full beat is worth `climb` m/s up at any speed, a light one a third and no more than it takes to stay so high and so fast.
            let worth = G * (w.climb + w.sink) / v.max(1.0);
            let near = 0.4 + 0.6 * (high / 8.0).min(1.0);
            let drag = w.drag(v, self.path, self.fold) * if v < w.glide { near } else { 1.0 };
            let hold = (drag + G * self.path.sin() + (w.glide - v).max(0.0)).clamp(0.0, worth.min(w.push) / 3.0);
            let push = (worth.min(w.push) * r.beat).max(hold * r.light) * open * force;
            // Where the path goes: after the eyes. With level ones as steeply as the wings bear it, and less until it has the speed that carries furthest,
            // most of all when they beat with all they have: first away, then up. Folded it goes down, and slow wings point up no more.
            let fast = ((v - w.slow) / (w.glide - w.slow)).clamp(0.0, 1.0);
            let off = (v - w.glide) / w.glide;
            let (u, d, trim) = if off > 0.0 {
                (w.glide, G * w.sink / w.glide, (0.35 * off).min(w.sink / w.glide))
            } else {
                (v, drag, (0.2 + 0.5 * r.beat * (force - 1.0 / 3.0)) * off)
            };
            let full = (G * (w.climb + w.sink) / u.max(1.0)).min(w.push) * force;
            let bears = ((full * r.beat).max((full / 3.0).min(d) * r.light) - d) / G;
            let to = mix(r.pitch + bears.clamp(-1.0, 1.0).asin() + trim - 1.2 * r.brake, r.pitch.min(-0.6), self.fold);
            let stall = (FALL / v.max(FALL)).asin();
            let low = mix(-stall, -STEEP, ((v / w.slow - 1.0) * 2.0).max(self.fold));
            let top = mix(-(3.5 / v.max(w.slow)).asin(), STEEP, fast * fast * (3.0 - 2.0 * fast))
                + (r.beat * 0.9 + r.light * 0.2) * force * open;
            self.path += ((to.min(top).max(mix(low, -stall, r.brake * open)) - self.path) * 5.0).clamp(-1.8, 1.8) * H;
            let soft = (0.8 + 1.2 * high) / v.max(0.1); // air dammed up under spread wings, before the ground
            self.path = self
                .path
                .max(low)
                .max(if soft < 1.0 && self.fold < 0.5 && (v < w.slow * 1.5 || r.brake > 0.5) {
                    -soft.asin()
                } else {
                    -STEEP
                })
                .min(STEEP);
            let tight = (v * self.spin).abs() * (self.spin / w.turn).abs() * w.sink / w.glide;
            self.v = (v
                + (push - drag - tight - r.brake * open * 7.0 * (v / w.slow).min(1.0) - G * self.path.sin()) * H)
                .max(0.0);
            // Air that rises takes along what spreads its wings on it.
            let rise =
                air.rise(ground, self.x, self.z, self.y) * (1.0 - 0.8 * r.brake.max(self.fold)) * (high / 4.0).min(1.0);
            self.lift += (rise - self.lift) * 4.0 * H;
            self.y += ((was + self.v) * 0.5 * self.path.sin() + self.lift) * H;
        }
        let on = (was + self.v) * 0.5 * if self.stands { 1.0 } else { self.path.cos() };
        self.x = (self.x + fx * on * H).clamp(-EDGE, EDGE);
        self.z = (self.z + fz * on * H).clamp(-EDGE, EDGE);
        let g = under(self.x, self.z);
        if self.y > CEIL {
            self.y = CEIL;
            self.path = self.path.min(0.0);
        }
        if self.stands {
            if self.y > g + 0.5 {
                self.stands = false;
                self.path = 0.0;
            } else {
                self.y = g;
                self.lift = 0.0;
            }
        } else if self.y < g || self.y < g + 0.01 && (self.path <= 0.0 || self.v < w.slow * 0.5) {
            // Whatever it had downwards the ground keeps, and what the ground lifts it is paid from its speed. Beating, it only brushes the grass.
            let hill = ((under(self.x + fx, self.z + fz) - under(self.x - fx, self.z - fz)) * 0.5).atan();
            self.v = ((self.v * (self.path - hill).cos().max(0.0)).powi(2) - 2.0 * G * (g - self.y)).max(0.0).sqrt();
            self.y = g;
            self.path = self.path.max(hill);
            self.stands = r.brake > 0.5 || r.beat.max(r.light) < 0.1 || self.v < w.slow * 0.5;
            if self.stands {
                self.path = 0.0;
                self.lift = 0.0;
            }
        }
    }
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeRide {
    land: Option<Gd<NativeTerrain>>,
    seen: FxHashMap<i64, Body>,
    x: f32,
    z: f32,
    yaw: f32,
    vx: f32,
    vz: f32,
    spin: f32,
    rest: f32,
    up: f32,
    y: f32,
    loose: f32,
    #[init(val = f32::NEG_INFINITY)]
    sea: f32,
    bird: Bird,
    air: Air,
}

#[godot_api]
impl NativeRide {
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>) {
        self.land = Some(land);
    }
    /// What flies comes down no lower than that. -INF: no flood.
    #[func]
    fn sea(&mut self, y: f32) {
        self.sea = y;
    }
    #[func]
    fn take(&mut self, at: Vector2, yaw: f32, y: f32) {
        (self.x, self.z, self.yaw, self.y) = (at.x, at.y, yaw, y);
        (self.vx, self.vz, self.spin, self.rest, self.up, self.loose) = (0.0, 0.0, 0.0, 0.0, 0.0, 0.0);
        self.bird.at(at.x, at.y, yaw, y);
    }
    /// A crawler that ran against something: it is there now, and keeps that much of its speed.
    #[func]
    fn bump(&mut self, at: Vector2, yaw: f32, keep: f32) {
        (self.x, self.z) = (at.x, at.y);
        if yaw != self.yaw {
            self.yaw = yaw;
            self.spin = 0.0;
        }
        self.vx *= keep;
        self.vz *= keep;
    }
    /// Something heavy ran into it. For `loose` seconds the tracks slide sideways as if on ice.
    #[func]
    fn shove(&mut self, by: Vector2, loose: f32) {
        self.vx += by.x;
        self.vz += by.y;
        self.loose = loose.max(self.loose);
    }
    /// A flier that is turned aside: it is there now, and what of its way led on into where it may not is gone.
    #[func]
    fn nudge(&mut self, at: Vector2, y: f32) {
        let (nx, nz) = (at.x - self.x, at.y - self.z);
        let l = nx.hypot(nz);
        if l > 1e-4 {
            let into = (self.vx * nx + self.vz * nz) / l;
            if into < 0.0 {
                self.vx -= nx / l * into;
                self.vz -= nz / l * into;
            }
        }
        if y > self.y + 1e-3 {
            self.up = self.up.max(0.0);
        }
        (self.x, self.z, self.y) = (at.x, at.y, y);
    }
    /// A crawler for one frame. Returns [x, z, yaw, speed]. `free`: nothing built ahead, `reach`: how far ahead its nose is, 5 for a harvester. Longer ones are slower to gather speed and to turn.
    #[func]
    fn crawl(&mut self, throttle: f32, steer: f32, top: f32, free: bool, reach: f32, dt: f32) -> PackedFloat32Array {
        let Some(l) = &self.land else { return PackedFloat32Array::new() };
        let l = l.bind();
        self.rest += dt.clamp(0.0, 0.1);
        let small = 5.0 / reach.max(5.0);
        let steep = 5.5f32.max(reach * 0.33);
        while self.rest >= H {
            self.rest -= H;
            let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos());
            let (rx, rz) = (-fz, fx);
            let (mut v, mut s) = (self.vx * fx + self.vz * fz, self.vx * rx + self.vz * rz);
            let rise = |x: f32, z: f32| {
                (l.height(self.x + x * 2.0, self.z + z * 2.0) - l.height(self.x - x * 2.0, self.z - z * 2.0)) / 4.0
            };
            let (hill, lean) = (rise(fx, fz), rise(rx, rz));
            let grip = grip(&mut self.loose, l.rock_at(self.x, self.z) > 110);
            let want = throttle * top * if throttle > 0.0 { 1.0 - 0.45 * hill.clamp(0.0, 0.9) } else { 0.5 };
            // The engine gives less the faster it turns, brakes and tracks hold more than it can push.
            let pull = 5.2 * (1.0 - 0.35 * (v / top.max(1.0)).abs().min(1.0));
            let hold = if throttle == 0.0 { 5.0 } else { pull } * small.max(0.3);
            v += ((want - v) * 6.0).clamp(-hold, hold) * H;
            if throttle == 0.0 && v.abs() < 0.02 {
                v = 0.0;
            }
            s -= lean * G * 0.35 * H;
            s -= s * (grip * H).min(1.0);
            let turn = steer * 0.75 * small * (v.abs() * 0.4 + 0.25).min(1.0) * if v < -0.3 { -1.0 } else { 1.0 };
            self.spin += (turn - self.spin) * (4.5 * H);
            self.yaw += self.spin * H;
            // Too steep or built up: stop before it, leaving the way back open.
            let ahead = v.signum() * reach;
            let climb = l.height(self.x + fx * ahead, self.z + fz * ahead) - l.height(self.x, self.z);
            if (!free || climb > steep) && v * throttle >= 0.0 {
                v = 0.0;
            }
            self.vx = fx * v + rx * s;
            self.vz = fz * v + rz * s;
            self.x = (self.x + self.vx * H).clamp(-920.0, 920.0);
            self.z = (self.z + self.vz * H).clamp(-920.0, 920.0);
        }
        PackedFloat32Array::from(&[self.x, self.z, self.yaw, self.vx * -self.yaw.sin() + self.vz * -self.yaw.cos()][..])
    }
    /// A boat for one frame. Returns [x, z, yaw, speed, how high the water stands]. `lake`: that of rivers and lakes, a flood may stand over it. See `Hull`.
    #[func]
    fn row(
        &mut self,
        throttle: f32,
        steer: f32,
        top: f32,
        draft: f32,
        half: Vector2,
        free: bool,
        lake: f32,
        dt: f32,
    ) -> PackedFloat32Array {
        let Some(l) = &self.land else { return PackedFloat32Array::new() };
        let l = l.bind();
        let sea = lake.max(self.sea);
        self.rest += dt.clamp(0.0, 0.1);
        let mut b = Hull { x: self.x, z: self.z, yaw: self.yaw, vx: self.vx, vz: self.vz, spin: self.spin };
        while self.rest >= H {
            self.rest -= H;
            b.step(throttle, steer, top, draft, half, free, &|x, z| sea - l.height(x, z));
        }
        (self.x, self.z, self.yaw, self.vx, self.vz, self.spin, self.y) = (b.x, b.z, b.yaw, b.vx, b.vz, b.spin, sea);
        PackedFloat32Array::from(
            &[self.x, self.z, self.yaw, self.vx * -self.yaw.sin() + self.vz * -self.yaw.cos(), sea][..],
        )
    }
    /// A wheel of eyes for one frame. Returns [x, z, yaw, forward speed, height, bank, nose].
    /// load: 0 a wheel of eyes, 1 the empty airlifter, 2 with a giant under it. Heavier is slower to start, to stop and to turn.
    #[func]
    fn fly(
        &mut self,
        throttle: f32,
        slide: f32,
        lift: f32,
        yaw: f32,
        pitch: f32,
        load: f32,
        dt: f32,
    ) -> PackedFloat32Array {
        let k = 1.0 / (1.0 + load * 0.8);
        let top = 46.0 - 8.0 * load;
        let Some(l) = &self.land else { return PackedFloat32Array::new() };
        let l = l.bind();
        self.rest += dt.clamp(0.0, 0.1);
        let (mut bank, mut nose) = (0.0, 0.0);
        while self.rest >= H {
            self.rest -= H;
            let (fx, fz) = (-self.yaw.sin(), -self.yaw.cos());
            let (rx, rz) = (-fz, fx);
            let (mut v, mut s) = (self.vx * fx + self.vz * fz, self.vx * rx + self.vz * rz);
            let g = l.height(self.x, self.z).max(self.sea);
            let high = self.y - g;
            let air = high > 0.6;
            let a = if !air {
                -v * 6.0
            } else if throttle > 0.0 {
                k * (24.0 - 24.0 / (top * top) * v * v.abs())
            } else if throttle < 0.0 {
                if v > 0.0 {
                    -20.0 * k
                } else {
                    k * (-14.0 - 14.0 / 256.0 * v * v.abs())
                }
            } else {
                -v * 0.55 * k.sqrt()
            };
            v += a * H;
            let b = slide * 26.0 * k - s * if air { 2.3 * k.sqrt() } else { 8.0 };
            s += b * H;
            let turn = ((yaw - self.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU)
                - std::f32::consts::PI)
                * 2.2
                * k;
            self.spin += (turn.clamp(-1.6 * k, 1.6 * k) - self.spin) * (5.0 * k * H);
            self.yaw += self.spin * H;
            let climb = lift * (15.0 - 2.5 * load) + if v > 8.0 { pitch * v * 0.55 * k } else { 0.0 };
            self.up += (climb - self.up) * (2.4 * k.sqrt() * H);
            if self.up < 0.0 {
                self.up = self.up.max(-high * 1.6 - 0.7);
            } // the cushion of air under the wings
            self.y = (self.y + self.up * H).clamp(g, 260.0);
            if self.y <= g {
                self.up = self.up.max(0.0);
            }
            (self.vx, self.vz) = (fx * v + rx * s, fz * v + rz * s);
            self.x = (self.x + self.vx * H).clamp(-985.0, 985.0);
            self.z = (self.z + self.vz * H).clamp(-985.0, 985.0);
            if air {
                bank = ((v * self.spin - b * 0.6) / G).atan().clamp(-0.9, 0.9);
                nose = (a / G * 0.28).clamp(-0.35, 0.35);
            }
        }
        PackedFloat32Array::from(
            &[self.x, self.z, self.yaw, self.vx * -self.yaw.sin() + self.vz * -self.yaw.cos(), self.y, bank, nose][..],
        )
    }
    /// `Data.UPDRAFT`: where air rises, and how much.
    #[func]
    fn air(&mut self, wind: Vector2, slope: f32, most: f32, over: f32, wide: f32, high: f32, rest: f32) {
        if [wind.x, wind.y, slope, most, over, wide, high, rest].iter().all(|x| x.is_finite()) {
            self.air = Air {
                wind: (wind.x, wind.y),
                slope,
                most: most.max(0.0),
                over,
                wide,
                high,
                rest,
                fires: std::mem::take(&mut self.air.fires),
            };
        }
    }
    /// What burns near the pilot: x, z and m/s over it. Replaces what burned before.
    #[func]
    fn fires(&mut self, at: PackedVector3Array) {
        self.air.fires =
            at.as_slice().iter().filter(|f| f.is_finite()).map(|f| [f.x, f.y, f.z.clamp(0.0, 50.0)]).collect();
    }
    /// m/s the air goes up there. Never below 0.
    #[func]
    fn rise(&self, at: Vector2, y: f32) -> f32 {
        let Some(l) = &self.land else { return 0.0 };
        if !at.is_finite() || !y.is_finite() {
            return 0.0;
        }
        let l = l.bind();
        self.air.rise(&|x, z| l.height(x, z).max(self.sea), at.x, at.y, y)
    }
    /// How much breath the bird has, 0 to 1. `take` leaves it as it is.
    #[func]
    fn breath(&mut self, x: f32) {
        self.bird.breath = fine(x, 1.0).clamp(0.0, 1.0);
    }
    /// A bird for one frame. `wings`: `Data.wings(kind)`. beat, light, fold, brake: 0 to 1. bank: -1 right to 1 left. yaw, pitch: where the pilot looks. floor: height of what is built under it.
    /// Returns [x, z, yaw, m/s over the ground, height, bank, nose (ahead and down, as `fly` has it), breath, m/s of rising air, 1 on its feet, how hard it beats, m/s along its path].
    #[func]
    fn soar(
        &mut self,
        wings: PackedFloat32Array,
        beat: f32,
        light: f32,
        fold: f32,
        brake: f32,
        bank: f32,
        yaw: f32,
        pitch: f32,
        floor: f32,
        dt: f32,
    ) -> PackedFloat32Array {
        let (Some(l), Some(w)) = (&self.land, Wings::of(wings.as_slice())) else { return PackedFloat32Array::new() };
        let l = l.bind();
        let sea = self.sea;
        let r = Reins::of([beat, light, fold, brake, bank, yaw, pitch, floor], self.bird.yaw);
        PackedFloat32Array::from(&self.bird.soar(&w, &r, &|x, z| l.height(x, z).max(sea), &self.air, dt)[..])
    }
    /// Where the hull of a crawler hangs over the ground it stands on. For every one in view, whoever drives it. `half`: see `hang`.
    #[func]
    fn sit(&mut self, id: i64, at: Vector2, yaw: f32, half: Vector2, dt: f32) -> Transform3D {
        let Some(l) = &self.land else { return Transform3D::IDENTITY };
        let l = l.bind();
        let b = hang(self.seen.get(&id).copied(), |x, z| l.height(x, z), at, yaw, half, dt.clamp(0.0, 0.1));
        self.seen.insert(id, b);
        drawn(&b, at, yaw)
    }
    #[func]
    fn forget(&mut self, id: i64) {
        self.seen.remove(&id);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// A round lake of 40 m, two metres deep and flat, with a beach.
    #[test]
    fn a_boat_stays_in_its_lake() {
        let deep = |x: f32, z: f32| (2.0f32).min((40.0 - x.hypot(z)) * 0.3);
        let half = Vector2::new(0.8, 2.6);
        let mut b = Hull { x: 0.0, z: 0.0, yaw: 0.0, vx: 0.0, vz: 0.0, spin: 0.0 };
        let mut fast = 0.0f32;
        for _ in 0..(5.0 / H) as i32 {
            b.step(1.0, 0.0, 6.0, 0.4, half, true, &deep);
            fast = fast.max(b.vx.hypot(b.vz));
        }
        assert!((3.0..6.0).contains(&fast) && b.z < -8.0, "{fast} {}", b.z);
        for i in 0..(120.0 / H) as i32 {
            b.step(1.0, if i % 9000 < 2500 { 1.0 } else { 0.0 }, 6.0, 0.4, half, true, &deep);
            assert!(
                b.x.hypot(b.z) < 40.0 && b.vx.hypot(b.vz) < 6.5 && b.spin.abs() < 1.5,
                "{} {} {}",
                b.x,
                b.z,
                b.spin
            );
        }
        for _ in 0..(20.0 / H) as i32 {
            b.step(-1.0, 0.0, 6.0, 0.4, half, true, &deep);
        }
        let v = b.vx.hypot(b.vz);
        let was = (b.x, b.z);
        for _ in 0..(4.0 / H) as i32 {
            b.step(-1.0, 0.3, 6.0, 0.4, half, true, &deep);
        }
        assert!(v > 0.3 || (b.x - was.0).hypot(b.z - was.1) > 0.5, "stuck at {was:?}");
        for _ in 0..(60.0 / H) as i32 {
            b.step(0.0, 0.0, 6.0, 0.4, half, true, &deep);
        }
        assert!(b.vx.hypot(b.vz) < 0.1);
    }
    /// A Behemoth where the ground is twisted: it settles and does not jump.
    #[test]
    fn stands_still_on_twisted_ground() {
        for twist in [0.0f32, 1.0, 4.0, 9.0] {
            for lean in [0.0f32, 6.0] {
                let g = [twist + lean, -twist + lean, -twist, twist];
                let on = (13.75 / 3.0, 26.25 / 4.2 * 0.663);
                let level = Body::at_rest(&g, on, Vector2::ZERO);
                let mut b = level;
                let from = b.y;
                let (mut high, mut late) = (from, 0.0f32);
                for i in 0..240 * 12 {
                    b.step(&g, on, 0.0, 0.0, &level);
                    high = high.max(b.y);
                    if i > 240 * 10 {
                        late = late.max(b.vy.abs());
                    }
                }
                assert!(high - from < 0.5, "twist {twist} lean {lean}: thrown {} m up", high - from);
                assert!(late < 0.05, "twist {twist} lean {lean}: still going at {late} m/s");
            }
        }
    }
    /// However a Behemoth came there, in coarse steps or fine ones, all the way or only just seen, five seconds later it hangs at one place.
    #[test]
    fn the_way_there_does_not_matter() {
        let hills = |x: f32, z: f32| {
            4.0 * (x / 31.0).sin() * (z / 27.0).cos()
                + 2.5 * (x / 13.0 + z / 47.0).sin()
                + 1.5 * (z / 9.0 - x / 21.0).cos()
        };
        let half = Vector2::new(13.75, 26.25);
        let foot = Vector3::new(2.6, -6.0, 38.6);
        let (mut most, mut far) = (0.0f32, 0.0f32);
        for k in 0..300 {
            let (yaw, turn, from) = (
                k as f32 * 2.4,
                ((k % 7) as f32 - 3.0) * 0.03,
                Vector2::new((k % 20) as f32 * 41.0, (k / 20) as f32 * 53.0),
            );
            let way = |t: f32| {
                let t = t.min(10.0);
                let (mut at, n) = (from, (t * 20.0) as i32);
                for i in 0..n {
                    let y = yaw + turn * i as f32 / 20.0;
                    at += Vector2::new(-y.sin(), -y.cos()) * 0.18;
                }
                let y = yaw + turn * t;
                (at + Vector2::new(-y.sin(), -y.cos()) * 3.6 * (t - n as f32 / 20.0), y)
            };
            let see = |dt: f32, start: f32, still: (f32, f32)| {
                let (mut b, mut t) = (None, start);
                while t < 15.0 {
                    if t < still.0 || t > still.1 {
                        let (at, y) = way(t);
                        b = Some(hang(b, hills, at, y, half, if b.is_none() { 0.0 } else { dt }));
                    }
                    t += dt;
                }
                let (at, y) = way(15.0);
                drawn(&b.unwrap(), at, y) * foot
            };
            let own = see(1.0 / 60.0, 0.0, (99.0, 99.0));
            for other in [
                see(0.1, 0.0, (99.0, 99.0)),
                see(1.0 / 30.0, 0.0, (99.0, 99.0)),
                see(1.0 / 60.0, 14.0, (99.0, 99.0)),
                see(0.1, 0.0, (6.0, 8.5)),
            ] {
                most = most.max(own.distance_to(other));
            }
            let (at, y) = way(15.0);
            far = far
                .max((drawn(&hang(None, |_, _| hills(at.x, at.y), at, y, half, 0.0), at, y) * foot).distance_to(own));
        }
        assert!(far > 5.0, "too flat a test: {far}");
        assert!(most < 0.3, "at the foot of its ladder two machines have it {most} m apart");
    }
    /// How far something parked slides that is pushed sideways with `v`.
    fn slide(mut v: f32, mut loose: f32, rock: bool) -> f32 {
        let mut x = 0.0;
        for _ in 0..(3.0 / H) as usize {
            v -= v * (grip(&mut loose, rock) * H).min(1.0);
            x += v * H;
        }
        x
    }
    #[test]
    fn a_shoved_one_slides_until_its_tracks_hold_again() {
        assert!((2.5..4.0).contains(&slide(5.85, 0.8, false)), "{}", slide(5.85, 0.8, false));
        assert!(slide(5.85, 0.0, false) < 1.5);
        assert!(slide(5.85, 0.0, true) < 1.0);
        let mut l = 0.8;
        for _ in 0..192 {
            assert_eq!(grip(&mut l, true), 1.2);
        }
        assert!(l < 0.01, "{l}");
    }
    /// As in scripts/data/vehicles.gd.
    const DOVE: [f32; 10] = [22.0, 40.0, 8.0, 1.6, 9.0, 7.0, 16.0, 22.0, 1.5, 2.5];
    const EAGLE: [f32; 10] = [34.0, 75.0, 12.0, 1.8, 12.0, 9.0, 20.0, 26.0, 1.1, 3.0];
    const STILL: Reins = Reins {
        beat: 0.0,
        light: 0.0,
        fold: 0.0,
        brake: 0.0,
        bank: 0.0,
        yaw: 0.0,
        pitch: 0.0,
        floor: f32::NEG_INFINITY,
    };
    const DT: f32 = 1.0 / 60.0;
    fn both() -> [Wings; 2] {
        [Wings::of(&DOVE).unwrap(), Wings::of(&EAGLE).unwrap()]
    }
    fn up_there(v: f32, y: f32) -> Bird {
        let mut b = Bird::default();
        b.at(0.0, 0.0, 0.0, y);
        b.v = v;
        b
    }
    fn updraft(fires: Vec<[f32; 3]>) -> Air {
        Air { wind: (0.86, 0.34), slope: 14.0, most: 6.0, over: 70.0, wide: 24.0, high: 120.0, rest: 2.0, fires }
    }
    fn flat(_: f32, _: f32) -> f32 {
        0.0
    }
    fn deep(_: f32, _: f32) -> f32 {
        -9000.0
    }
    /// Flies on for so many seconds and says how many m/s it climbed.
    fn fly(b: &mut Bird, w: &Wings, r: Reins, ground: &impl Fn(f32, f32) -> f32, air: &Air, secs: f32) -> f32 {
        let y = b.y;
        for _ in 0..(secs / DT) as i32 {
            b.soar(w, &r, ground, air, DT);
        }
        (b.y - y) / secs
    }
    /// Numbers without any order, always the same ones.
    fn dice(n: &mut u32) -> f32 {
        *n = n.wrapping_mul(1664525).wrapping_add(1013904223);
        (*n >> 8) as f32 / 16777216.0
    }

    #[test]
    fn a_bird_glides_as_the_numbers_say() {
        for w in both() {
            for v in [0.0, w.slow, w.glide, w.stoop] {
                let mut b = up_there(v, 200.0);
                fly(&mut b, &w, STILL, &deep, &Air::default(), 90.0);
                assert!((b.v - w.glide).abs() < 1.0, "from {v} it ends at {} m/s", b.v);
                let s = fly(&mut b, &w, STILL, &deep, &Air::default(), 10.0);
                assert!((s + w.sink).abs() < 0.1, "sinks {s}");
            }
            let mut b = up_there(w.glide, 200.0);
            assert!(fly(&mut b, &w, STILL, &deep, &Air::default(), 5.0) < 0.0);
            let far = b.x.hypot(b.z) / (200.0 - b.y);
            println!("one metre down for {far} ahead");
            let mut b = up_there(w.glide, 100.0);
            let s = fly(&mut b, &w, Reins { light: 1.0, ..STILL }, &flat, &Air::default(), 10.0);
            assert!(s.abs() < 0.1 && (b.v - w.glide).abs() < 1.0, "light beats: {s} m/s up at {}", b.v);
        }
    }
    #[test]
    fn a_slow_bird_never_falls() {
        let mut n = 7;
        for w in both() {
            for from in [0.0, w.slow * 0.5, w.slow, w.glide, w.stoop] {
                let mut worst = 0.0f32;
                for _ in 0..40 {
                    let mut b = up_there(from, 200.0);
                    for _ in 0..12 {
                        let r = Reins {
                            beat: if dice(&mut n) > 0.7 { dice(&mut n) } else { 0.0 },
                            light: if dice(&mut n) > 0.7 { 1.0 } else { 0.0 },
                            brake: if dice(&mut n) > 0.6 { dice(&mut n) } else { 0.0 },
                            bank: dice(&mut n) * 2.0 - 1.0,
                            yaw: dice(&mut n) * 6.0,
                            pitch: dice(&mut n) * 2.7 - 1.35,
                            ..STILL
                        };
                        for _ in 0..60 {
                            let y = b.y;
                            b.step(&w, &r, &deep, &Air::default());
                            if b.v < w.slow {
                                worst = worst.min((b.y - y) / H);
                            }
                        }
                    }
                }
                assert!(worst > -4.5, "{worst} m/s");
            }
            let mut b = up_there(w.glide, 200.0);
            let s = fly(&mut b, &w, Reins { pitch: 1.35, ..STILL }, &deep, &Air::default(), 40.0);
            assert!(s > -4.0 && b.path > -0.5, "eyes up: {s}");
        }
    }
    #[test]
    fn nothing_is_won_by_diving_and_pulling_up() {
        let mut n = 3;
        for w in both() {
            for _ in 0..60 {
                let mut b = up_there(w.slow + dice(&mut n) * w.glide, 200.0);
                let purse = |b: &Bird| G * b.y + b.v * b.v * 0.5;
                let mut had = purse(&b);
                let first = had;
                for _ in 0..10 {
                    let r = Reins {
                        fold: if dice(&mut n) > 0.5 { 1.0 } else { 0.0 },
                        brake: if dice(&mut n) > 0.8 { 1.0 } else { 0.0 },
                        bank: dice(&mut n) * 2.0 - 1.0,
                        yaw: dice(&mut n) * 6.0,
                        pitch: dice(&mut n) * 2.7 - 1.35,
                        ..STILL
                    };
                    for _ in 0..240 {
                        b.step(&w, &r, &flat, &Air::default());
                        assert!(purse(&b) < had + 0.02, "won {}", purse(&b) - had);
                        had = purse(&b);
                    }
                }
                assert!(had < first);
            }
        }
    }
    #[test]
    fn folded_wings_stoop() {
        for w in both() {
            let mut b = up_there(w.glide, 0.0);
            let r = Reins { fold: 1.0, pitch: -1.35, ..STILL };
            fly(&mut b, &w, r, &deep, &Air::default(), 15.0);
            assert!(b.v > w.stoop * 0.97 && b.v <= w.stoop, "{}", b.v);
            let mut b = up_there(w.glide, 0.0);
            while b.v < w.stoop * 0.8 {
                b.soar(&w, &r, &deep, &Air::default(), DT);
            }
            println!("{} m/s after {} m down", b.v, -b.y);
            while b.v < w.stoop * 0.95 {
                b.soar(&w, &r, &deep, &Air::default(), DT);
            }
            println!("{} m/s after {} m down", b.v, -b.y);
            let mut s = up_there(w.glide, 0.0);
            fly(&mut s, &w, Reins { fold: 0.0, ..r }, &deep, &Air::default(), 30.0);
            assert!(s.v < w.stoop * 0.8, "spread wings hold it back: {}", s.v);
        }
    }
    #[test]
    fn breath_runs_out_and_comes_back() {
        for w in both() {
            let hard = Reins { beat: 1.0, ..STILL };
            let mut b = up_there(w.glide, 0.0);
            let s = fly(&mut b, &w, hard, &deep, &Air::default(), w.breath * 0.9);
            assert!((s - w.climb).abs() < 0.5, "climbs {s}");
            assert!((b.breath - 0.1).abs() < 0.01, "{}", b.breath);
            println!("{} m from one breath", b.y / 0.9);
            fly(&mut b, &w, hard, &deep, &Air::default(), w.breath * 0.1 + 6.0);
            assert!(b.breath < 0.001);
            let s = fly(&mut b, &w, hard, &deep, &Air::default(), 5.0);
            assert!(((s + w.sink) * 3.0 - w.climb - w.sink).abs() < 1.0, "empty it climbs {s}");
            fly(&mut b, &w, STILL, &deep, &Air::default(), w.rest * 0.5);
            assert!((b.breath - 0.5).abs() < 0.01, "{}", b.breath);
            fly(&mut b, &w, STILL, &deep, &Air::default(), w.rest * 0.51);
            assert_eq!(b.breath, 1.0);
            fly(&mut b, &w, Reins { light: 1.0, ..STILL }, &deep, &Air::default(), w.breath * 1.5);
            assert!((b.breath - 0.5).abs() < 0.01, "light: {}", b.breath);
            let mut b = up_there(0.0, 0.0);
            b.breath = 0.0;
            fly(&mut b, &w, STILL, &flat, &Air::default(), w.rest / 8.0);
            assert!(b.stands && (b.breath - 0.5).abs() < 0.02, "standing: {}", b.breath);
        }
    }
    #[test]
    fn it_takes_off_even_without_breath() {
        for w in both() {
            for breath in [1.0, 0.0] {
                let mut b = up_there(0.0, 0.0);
                b.breath = breath;
                fly(&mut b, &w, STILL, &flat, &Air::default(), 0.1);
                if breath == 0.0 {
                    b.breath = 0.0;
                }
                assert!(b.stands);
                let mut t = 0.0;
                while b.stands && t < 9.0 {
                    b.soar(&w, &Reins { beat: 1.0, ..STILL }, &flat, &Air::default(), DT);
                    t += DT;
                }
                println!("off after {t} s");
                assert!(t < if breath > 0.0 { 0.5 } else { 2.5 });
                fly(&mut b, &w, Reins { beat: 1.0, ..STILL }, &flat, &Air::default(), 12.0);
                println!("after 12 s {} m up", b.y);
                assert!(b.y > 3.0 && !b.stands);
            }
        }
    }
    #[test]
    fn it_walks_lands_and_stands() {
        for w in both() {
            let mut b = up_there(0.0, 0.0);
            fly(&mut b, &w, Reins { light: 1.0, yaw: 1.0, ..STILL }, &flat, &Air::default(), 4.0);
            assert!(b.stands && (b.v - w.walk).abs() < 0.01 && (b.yaw - 1.0).abs() < 0.02, "{} m/s to {}", b.v, b.yaw);
            fly(&mut b, &w, STILL, &flat, &Air::default(), 2.0);
            assert_eq!(b.v, 0.0);
            let mut b = up_there(w.glide, 20.0);
            let r = Reins { brake: 1.0, ..STILL };
            let (mut was, mut t) = (20.0, 0.0);
            while !b.stands && t < 30.0 {
                was = b.y;
                b.soar(&w, &r, &flat, &Air::default(), DT);
                t += DT;
            }
            assert!(b.stands && (was - b.y) / DT < 1.5, "hits the ground with {}", (was - b.y) / DT);
            println!("{t} s from 20 m to the ground, {} m on, {} m/s", b.z, b.v);
            fly(&mut b, &w, r, &flat, &Air::default(), 1.0);
            assert_eq!(b.v, 0.0);
            // Onto a roof, off it again, and a hillside is paid for with speed.
            let mut b = up_there(0.0, 9.0);
            let roof = Reins { floor: 9.0, ..STILL };
            fly(&mut b, &w, roof, &flat, &Air::default(), 1.0);
            assert!(b.stands && b.y == 9.0);
            fly(&mut b, &w, STILL, &flat, &Air::default(), 0.5);
            assert!(!b.stands && b.y > 6.0);
            let hill = |_: f32, z: f32| (-z).max(0.0) * 0.6;
            let mut b = up_there(w.glide, 1.0);
            for _ in 0..600 {
                b.soar(&w, &Reins { light: 1.0, pitch: 0.0, ..STILL }, &hill, &Air::default(), DT);
                assert!(b.y >= hill(b.x, b.z) - 0.01);
            }
            assert!(
                G * b.y + b.v * b.v * 0.5
                    < G * 1.0 + w.glide * w.glide * 0.5 + G * (w.climb + w.sink) / 3.0 * 10.0 + 1.0
            );
        }
    }
    #[test]
    fn rising_air_lifts() {
        let ridge = |x: f32, _: f32| 30.0 * (1.0 - (x / 100.0).powi(2)).max(0.0);
        let air = updraft(vec![]); // the wind comes from -x
        assert!(air.rise(&ridge, -50.0, 0.0, 40.0) > 2.0);
        assert_eq!(air.rise(&ridge, 50.0, 0.0, 40.0), 0.0);
        assert_eq!(air.rise(&ridge, -50.0, 0.0, 95.0), 0.0);
        assert_eq!(air.rise(&flat, 0.0, 0.0, 20.0), 0.0);
        let hot = updraft(vec![[0.0, 0.0, 4.5]]);
        assert!((hot.rise(&flat, 0.0, 0.0, 0.0) - 4.5).abs() < 0.01);
        assert!(hot.rise(&flat, 12.0, 0.0, 30.0) > 3.0);
        assert_eq!(hot.rise(&flat, 24.1, 0.0, 30.0), 0.0);
        assert_eq!(hot.rise(&flat, 0.0, 0.0, 120.0), 0.0);
        assert!(updraft(vec![[0.0, 0.0, 4.5]; 30]).rise(&flat, 0.0, 0.0, 0.0) < 6.8);
        for w in both() {
            for (x, lifts) in [(-50.0, true), (50.0, false)] {
                let mut b = up_there(w.glide, 50.0);
                b.x = x;
                let s = fly(&mut b, &w, STILL, &ridge, &air, 6.0);
                assert_eq!(s > 0.0, lifts, "at {x} it goes {s} m/s");
            }
            let row = updraft((0..12).map(|i| [0.0, i as f32 * -20.0, 4.5]).collect());
            let mut b = up_there(w.glide, 40.0);
            b.breath = 0.0;
            let s = fly(&mut b, &w, STILL, &flat, &row, 5.0);
            assert!(s > 1.0, "over a row of fires {s}");
            assert!(
                (b.breath * w.rest / 5.0 - 2.0).abs() < 0.15,
                "breath comes back {} times as fast",
                b.breath * w.rest / 5.0
            );
        }
    }
    #[test]
    fn the_same_flight_at_any_frame_rate() {
        let hills = |x: f32, z: f32| 12.0 * (x / 60.0).sin() * (z / 80.0).cos() + 10.0;
        let air = updraft(vec![[0.0, -100.0, 4.5], [10.0, -260.0, 7.0]]);
        for w in both() {
            let way = |fps: i32| {
                let mut b = up_there(0.0, 10.0);
                let mut all = vec![];
                for i in 0..fps * 24 {
                    let r = match i / (fps * 3) {
                        0 => STILL,
                        1 | 2 => Reins { beat: 1.0, pitch: 0.2, ..STILL },
                        3 => Reins { yaw: 1.2, bank: 1.0, ..STILL },
                        4 => Reins { fold: 1.0, pitch: -0.7, yaw: 1.2, ..STILL },
                        5 => Reins { pitch: 0.4, yaw: 0.3, ..STILL },
                        6 => Reins { light: 1.0, yaw: -0.5, ..STILL },
                        _ => Reins { brake: 1.0, yaw: -0.5, ..STILL },
                    };
                    let o = b.soar(&w, &r, &hills, &air, 1.0 / fps as f32);
                    if (i + 1) % fps == 0 {
                        all.push(Vector3::new(o[0], o[4], o[1]));
                    }
                }
                all
            };
            let own = way(60);
            for fps in [30, 144] {
                for (a, b) in way(fps).iter().zip(&own) {
                    let off = (*a - *b).length();
                    assert!(off < 0.5, "{off} m apart at {fps}");
                }
            }
            assert!(own.iter().any(|p| p.y > 40.0));
        }
    }
    #[test]
    fn nothing_breaks_a_bird() {
        for w in both() {
            let mut b = up_there(w.glide, 100.0);
            for _ in 0..60 {
                fly(&mut b, &w, Reins { beat: 1.0, pitch: 0.2, ..STILL }, &flat, &Air::default(), 5.0);
                b.breath = 1.0;
                assert!(b.x.abs() <= EDGE && b.z.abs() <= EDGE && b.y <= CEIL);
            }
            assert_eq!((b.z, b.y), (-EDGE, CEIL));
            let bad = [f32::NAN, f32::INFINITY, f32::NEG_INFINITY, 1e30, -1e30, 0.0, 1.0];
            let mut n = 11;
            let mut b = up_there(f32::NAN, f32::NAN);
            b.at(f32::NAN, f32::INFINITY, f32::NAN, f32::NAN);
            for _ in 0..3000 {
                let mut any = || bad[(dice(&mut n) * 7.0) as usize];
                let r = Reins::of([any(), any(), any(), any(), any(), any(), any(), any()], b.yaw);
                let o = b.soar(&w, &r, &flat, &updraft(vec![]), any());
                assert!(
                    o.iter().all(|x| x.is_finite()) && o[4] <= CEIL && o[0].abs() <= EDGE && o[1].abs() <= EDGE,
                    "{o:?}"
                );
            }
        }
        assert!(
            Wings::of(&[1.0; 10]).is_none() && Wings::of(&[f32::NAN; 10]).is_none() && Wings::of(&DOVE[..9]).is_none()
        );
    }
}
