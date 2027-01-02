//! The crooked serpent (Isaiah 27:1): one, three times as large as those of the grass. Its body is not dragged after its head as theirs is (worm.rs): each of
//! the things it does is a line it lies along, so that the host, every machine and a picture of it agree about where it is. Lengths here are in units of the
//! models in tools/blender/serpent.py, which are those of the other serpents, and `unit` makes metres of them.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use std::f32::consts::TAU;

const SIZE: f32 = 1.75; // as in worm.rs: models are built smaller, so that `big` means the same for both
const RINGS: usize = 25;
const PARTS: usize = RINGS + 1; // the neck, then the rings
const NECK: f32 = 1.9; // from where the head is joined to the middle of the neck
const GAP: f32 = 3.1;
const REST: f32 = 2.1; // how high the middle of a ring lies when it rests on the ground
const STEPS: usize = 6; // samples of a line between two of its points

fn s(a: f32, b: f32, x: f32) -> f32 {
    crate::noise::smooth(a, b, x)
}
fn mix(a: f32, b: f32, k: f32) -> f32 {
    a + (b - a) * k
}
/// A zigzag from -1 to 1 once in every 1 of `x`, its corners only just rounded: what makes it crooked.
fn kink(x: f32) -> f32 {
    ((x * TAU).sin() * 0.97).asin() / 0.97f32.asin()
}
/// How thick ring `k` is, against the thickest.
fn taper(k: usize) -> f32 {
    1.0 - 0.60 * ((k as f32 - 12.0) / (PARTS as f32 - 13.0)).clamp(0.0, 1.0).powf(1.3)
}

/// Where each part lies, in units behind the head, and how thick it is there. The last is the tail, whose own middle is its front.
fn places() -> [(f32, f32); PARTS + 1] {
    let mut o = [(0.0, 1.0); PARTS + 1];
    let mut at = NECK;
    for k in 0..PARTS {
        let t = if k == 0 { 0.96 } else { taper(k) };
        o[k] = (at, t);
        at += GAP * mix(t, taper(k + 1), 0.5);
    }
    let t = taper(PARTS - 1);
    o[PARTS] = (at - GAP * t + 3.2 * t, t);
    o
}

/// A line through points, head first, walked by its length. Past the last one it goes straight on.
struct Line {
    p: Vec<Vector3>,
    far: Vec<f32>,
}
impl Line {
    fn through(k: &[Vector3]) -> Line {
        let n = k.len();
        let g = |i: isize| k[i.clamp(0, n as isize - 1) as usize];
        let mut p = Vec::with_capacity(n * STEPS);
        for i in 0..n - 1 {
            let (a, b, c, d) = (g(i as isize - 1), g(i as isize), g(i as isize + 1), g(i as isize + 2));
            for j in 0..STEPS {
                let t = j as f32 / STEPS as f32;
                p.push(
                    (b * 2.0
                        + (c - a) * t
                        + (a * 2.0 - b * 5.0 + c * 4.0 - d) * (t * t)
                        + (b * 3.0 - a - c * 3.0 + d) * (t * t * t))
                        * 0.5,
                );
            }
        }
        p.push(k[n - 1]);
        Line::of(p)
    }
    fn of(p: Vec<Vector3>) -> Line {
        let mut far = vec![0.0];
        for i in 1..p.len() {
            far.push(far[i - 1] + p[i].distance_to(p[i - 1]));
        }
        Line { p, far }
    }
    fn at(&self, x: f32) -> Vector3 {
        let n = self.p.len();
        let i = self.far.partition_point(|&v| v < x);
        if i == 0 {
            return self.p[0] + (self.p[0] - self.p[1]).try_normalized().unwrap_or(Vector3::FORWARD) * -x.min(0.0);
        }
        if i >= n {
            return self.p[n - 1]
                + (self.p[n - 1] - self.p[n - 2]).try_normalized().unwrap_or(Vector3::BACK) * (x - self.far[n - 1]);
        }
        self.p[i - 1].lerp(self.p[i], (x - self.far[i - 1]) / (self.far[i] - self.far[i - 1]).max(1e-5))
    }
}

/// What it does, worked out: the line of its body (x right, y above how it would rest, -z ahead), where its head looks, and how far it has its jaws open and its eyes shut.
struct Pose {
    line: Line,
    look: Vector3,
    jaw: f32,
    shut: f32,
    roll: f32,
}

/// `ring`: of a coil, in units.
fn pose_of(what: &str, t: f32, ring: f32) -> Pose {
    let v = |x: f32, y: f32, z: f32| Vector3::new(x, y, z);
    let sway = (t * 0.9).sin();
    let breath = (t * 1.6).sin();
    // What lies behind, on the ground, in sharp bends.
    let behind = |mut front: Vec<Vector3>, z: f32| -> Vec<Vector3> {
        for (x, dz) in [
            (-4.5, 2.0),
            (-8.5, 6.0),
            (-4.0, 10.0),
            (4.5, 9.5),
            (9.5, 14.0),
            (5.0, 19.0),
            (-4.0, 18.0),
            (-9.0, 23.0),
            (-3.0, 27.0),
            (6.0, 28.0),
            (11.0, 33.0),
            (5.0, 38.0),
            (-5.0, 37.0),
            (-9.0, 43.0),
        ] {
            front.push(v(x + 0.5 * (t * 0.7 + dz * 0.3).sin(), 0.0, z + dz));
        }
        front
    };
    let (pts, look, jaw, shut, roll): (Vec<Vector3>, Vector3, f32, f32, f32) = match what {
        "rear" => (
            behind(
                vec![
                    v(sway, 17.0 + breath * 0.3, -4.0),
                    v(sway * 0.7, 17.0, 0.0),
                    v(-1.2, 14.0, 4.0),
                    v(0.3, 10.0, 2.0),
                    v(1.6, 6.0, -1.5),
                    v(1.0, 1.8, -0.5),
                    v(0.3, 0.0, 4.0),
                    v(0.0, 0.0, 9.0),
                ],
                9.0,
            ),
            v(sway * 0.12, -0.28, -1.0),
            0.42 + 0.05 * breath,
            0.0,
            0.0,
        ),
        "strike" => (
            behind(
                vec![
                    v(0.0, -0.1, -13.0),
                    v(0.0, 1.0, -9.5),
                    v(0.4, 5.0, -6.0),
                    v(0.9, 7.8, -1.5),
                    v(0.3, 6.5, 2.5),
                    v(-0.5, 2.5, 5.0),
                    v(0.0, 0.0, 8.0),
                ],
                8.0,
            ),
            v(0.05, -0.07, -1.0),
            0.07,
            0.25,
            0.09,
        ),
        "breathe" => (
            behind(
                vec![
                    v(sway * 0.8, 3.6 + breath * 0.2, -9.0),
                    v(sway * 0.4, 5.0, -5.5),
                    v(-0.6, 8.6, -1.5),
                    v(0.8, 8.0, 2.5),
                    v(1.0, 3.2, 5.0),
                    v(0.0, 0.0, 8.0),
                ],
                8.0,
            ),
            v(sway * 0.22, -0.13, -1.0),
            0.66 + 0.04 * (t * 7.0).sin(),
            0.15,
            0.0,
        ),
        "lay" => (
            vec![
                v(0.0, -0.25, -13.0),
                v(0.0, 0.0, -9.0),
                v(1.0, 0.7 + breath * 0.1, -5.0),
                v(4.5, 0.2, -2.0),
                v(9.5, 0.0, -2.5),
                v(12.5, 0.0, 2.5),
                v(8.5, 0.0, 6.5),
                v(1.5, 0.0, 5.0),
                v(-5.0, 0.0, 7.5),
                v(-8.0, 0.0, 13.0),
                v(-3.0, 0.0, 17.0),
                v(5.0, 0.0, 16.0),
                v(12.0, 0.0, 19.0),
                v(14.0, 0.0, 26.0),
                v(8.0, 0.0, 31.0),
                v(-2.0, 0.0, 29.0),
                v(-10.0, 0.0, 33.0),
            ],
            v(-0.04, -0.03, -1.0),
            0.0,
            0.55 + 0.45 * s(2.0, 6.0, t),
            0.14,
        ),
        "coil" => {
            // round the middle of the place, head low and turned in. What is left over when the ring is closed but for its gap lies outside.
            let r = ring.max(6.0);
            let most = TAU - 1.0;
            let mut p = Vec::with_capacity(140);
            for i in 0..140 {
                let d = i as f32 * 0.6;
                let a = d / r;
                let out = (a - most).max(0.0) * 7.0;
                let q = r + out + 1.9 * kink(d / 14.0 - t * 0.12) * s(6.0, 14.0, d);
                p.push(v(q * a.cos(), 4.2 * (1.0 - s(0.0, 11.0, d)), q * a.sin()));
            }
            let line = Line::of(p);
            let ahead = (line.at(0.0) - line.at(5.0)).normalized();
            let in_ = -line.at(0.0).normalized();
            let look = (ahead * 0.55 + in_ * 0.8 + Vector3::UP * -0.18).normalized();
            return Pose { line, look, jaw: 0.34 + 0.06 * breath, shut: 0.0, roll: 0.0 };
        }
        "swim" => {
            // under the ground, with the crown, the back and the saw on it showing. It goes straight but for its bends
            let p = (0..120)
                .map(|i| {
                    let d = i as f32;
                    let u = t * 5.0 - d;
                    v(
                        2.7 * kink(u / 19.0) * s(0.0, 9.0, d),
                        mix(-2.3, -3.9 + 1.7 * (u * TAU / 17.0).sin().max(0.0), s(2.0, 8.0, d)),
                        d - 12.0,
                    )
                })
                .collect();
            return Pose {
                line: Line::of(p),
                look: v(-0.1 * (t * 5.0 * TAU / 19.0).cos(), 0.07, -1.0).normalized(),
                jaw: 0.0,
                shut: 0.1,
                roll: 0.0,
            };
        }
        _ => {
            // circle: round and round with all of it out of the ground, its bends rising in arches one after another
            let r = 17.0f32;
            let gone = t * 4.0;
            let p = (0..170)
                .map(|i| {
                    let d = i as f32 * 0.6;
                    let u = gone - d;
                    let a = u / r;
                    let q = r + 2.3 * kink(u / 17.0) * s(0.0, 8.0, d);
                    let arch = (u * TAU / 27.0 + 1.2).sin().max(0.0).powf(1.5) * 9.5 * (1.0 - s(44.0, 64.0, d));
                    v(q * a.cos(), mix(8.0 + 0.4 * breath, arch, s(2.0, 15.0, d)), q * a.sin())
                })
                .collect();
            let line = Line::of(p);
            let ahead = (line.at(0.0) - line.at(7.0)).normalized();
            let flat = Vector3::new(ahead.x, 0.0, ahead.z).normalized();
            return Pose {
                line,
                look: (flat + Vector3::UP * -0.1).normalized(),
                jaw: 0.16 + 0.1 * (t * 0.8).sin().max(0.0),
                shut: 0.0,
                roll: 0.0,
            };
        }
    };
    Pose { line: Line::through(&pts), look: look.normalized(), jaw, shut, roll }
}

/// Which side is its back where it goes along `d`, having `f` as the way it is heading: upright, the back looks away from what it faces.
fn frame(d: Vector3, f: Vector3, roll: f32) -> Basis {
    let up = Vector3::UP * d.dot(f) - f * d.y;
    let up = (up - d * up.dot(d))
        .try_normalized()
        .unwrap_or_else(|| Vector3::UP.cross(d).cross(d).try_normalized().unwrap_or(-f));
    let x = d.cross(up).normalized();
    let up = (up + x * roll).normalized();
    Basis::from_cols(d.cross(up).normalized(), up, -d)
}

/// Everything about it in one frame of one machine, in metres, with the ground at 0 under it: the head, the parts behind it and the tail.
struct Shape {
    head: Transform3D,
    part: [Transform3D; PARTS + 1],
    jaw: f32,
    shut: f32,
}
fn shape(what: &str, t: f32, big: f32, ring: f32) -> Shape {
    let unit = SIZE * big;
    let pose = pose_of(what, t, ring / unit);
    let places = places();
    let ahead = Vector3::FORWARD;
    let at = |d: f32, thick: f32| -> Vector3 {
        let q = pose.line.at(d);
        Vector3::new(q.x, q.y + REST * thick, q.z) * unit
    };
    let flat = |d: Vector3| -> Vector3 {
        let q = Vector3::new(d.x, 0.0, d.z);
        let k = s(0.3, 0.75, q.length());
        ahead.lerp(q.try_normalized().unwrap_or(ahead), k).try_normalized().unwrap_or(ahead)
    };
    let head = at(0.0, 1.0);
    let b = frame(pose.look, flat(pose.look), pose.roll);
    let mut part = [Transform3D::IDENTITY; PARTS + 1];
    for (k, &(d, thick)) in places.iter().enumerate() {
        let way = (at(d - 1.6 * thick, thick) - at(d + 1.6 * thick, thick)).try_normalized().unwrap_or(ahead);
        let q = if k == 0 { at(d, thick).lerp(head - pose.look * (d * unit), 0.35) } else { at(d, thick) }; // the neck goes on where the skull ends
        let way = if k == 0 { way.lerp(pose.look, 0.5).normalized() } else { way };
        let b = frame(way, flat(way), if k < PARTS && k > 0 { 0.11 * (k as f32 * 2.4).sin() } else { 0.0 }); // no two plates of its back stand quite alike
        part[k] = Transform3D::new(b * Basis::from_scale(Vector3::splat(unit * thick)), q);
    }
    Shape {
        head: Transform3D::new(b * Basis::from_scale(Vector3::splat(unit)), head),
        part,
        jaw: pose.jaw,
        shut: pose.shut,
    }
}

// ---------------------------------------------------------------- the fight
// In the fight it lies as a ring on the ground round the middle of its place, and only its front rises from there and acts towards `to`. All lengths here are
// metres on the ground, y above how it would rest. Every moment of an act is a line it lies along; what moves it from one to the next is a top speed, so
// that nothing of it that can be seen ever jumps.
const NECK_BACK: f32 = 16.0; // metres behind its base from where the front rises
const LONG: f32 = 220.0; // metres of it that lie out, the rest is under the ground
const MOST: f32 = 119.0; // metres a second that any part of it that can be seen moves at the most
const MID: f32 = 3.5; // units from the joint of the head to its middle

/// What Data.SERPENT says of the acts. These are the same numbers, for tests; `rules` hands in what data.gd holds.
#[derive(Clone, Copy)]
pub struct Times {
    ring: f32,
    wake: f32,
    strike: f32,
    down: [f32; 2],
    sweep: [f32; 2],
    reach: f32,
    half: f32,
    breathe: [f32; 2],
    turn: f32,
    burst: f32,
    lies: [f32; 2],
    caught: [f32; 2],
    swim: f32,
    coil: f32,
    shut_to: f32,
    gap: f32,
    aim: f32,
    over: f32,
    pace: f32,
}
impl Default for Times {
    fn default() -> Times {
        Times {
            ring: 62.0,
            wake: 6.0,
            strike: 1.8,
            down: [1.8, 3.3],
            sweep: [1.2, 2.2],
            reach: 56.0,
            half: 1.2,
            breathe: [1.3, 3.3],
            turn: 0.45,
            burst: 1.8,
            lies: [2.5, 4.5],
            caught: [0.5, 4.5],
            swim: 2.5,
            coil: 9.0,
            shut_to: 24.0,
            gap: 1.0,
            aim: 0.7,
            over: 8.0,
            pace: 13.0,
        }
    }
}

/// What one moment of an act asks for: the middle of its head, where it looks, and the line from the head back.
struct Want {
    line: Line,
    look: Vector3,
    jaw: f32,
    shut: f32,
    sink: f32,
    swims: f32,
}

fn flat3(v: Vector2, y: f32) -> Vector3 {
    Vector3::new(v.x, y, v.y)
}
fn level(v: Vector3) -> Vector3 {
    Vector3::new(v.x, 0.0, v.z).try_normalized().unwrap_or(Vector3::FORWARD)
}
/// From 0 to 1 at an even pace, only its ends rounded: what travels far keeps its top speed low.
fn even(a: f32, b: f32, x: f32) -> f32 {
    let k = ((x - a) / (b - a)).clamp(0.0, 1.0);
    let e = 0.15;
    let v = 1.0 / (1.0 - e);
    if k < e {
        v * k * k / (2.0 * e)
    } else if k > 1.0 - e {
        1.0 - v * (1.0 - k) * (1.0 - k) / (2.0 * e)
    } else {
        v * (k - e * 0.5)
    }
}

/// The ring it lies on, `s` metres along it.
fn on_ring(mid: Vector2, big_r: f32, s: f32) -> Vector2 {
    mid + Vector2::from_angle(s / big_r) * big_r
}
/// The ring behind `from`, in its sharp bends, appended to `p`. `already`: metres of it in front of there.
fn lie(p: &mut Vec<Vector3>, mid: Vector2, big_r: f32, from: f32, already: f32) {
    let most = (TAU * big_r - NECK_BACK - 60.0).min(LONG - already).max(30.0);
    let mut d = 4.0f32;
    while d < 330.0 {
        let s_ = from - d;
        let r = big_r + 4.5 * kink(s_ / 64.0) * s(0.0, 20.0, d);
        let under = (d - most).max(0.0) * 0.55;
        p.push(flat3(mid + Vector2::from_angle(s_ / big_r) * r, -under.min(45.0)));
        d += 4.0;
    }
}
/// The front rising from its base to the joint of the head at `j`, and the ring behind it. `arch`: how high the neck stands between.
fn stands(mid: Vector2, big_r: f32, gone: f32, j: Vector3, look: Vector3, arch: f32) -> Line {
    let back = gone - NECK_BACK;
    let a = flat3(on_ring(mid, big_r, back), 0.0);
    let ahead = flat3(Vector2::from_angle(back / big_r).orthogonal() * -1.0, 0.0);
    let chord = Vector2::new(j.x - a.x, j.z - a.z).length().max(6.0);
    let k = (chord * 0.3).min(22.0);
    let behind = j - look * k;
    let over = Vector3::new((behind.x + a.x) * 0.5, j.y * 0.55 + arch, (behind.z + a.z) * 0.5);
    let knots = [j, Vector3::new(behind.x, mix(j.y, over.y, 0.4), behind.z), over, a + ahead * k * 0.5, a];
    let mut p = Line::through(&knots).p;
    let so_far = Line::of(p.clone()).far.last().copied().unwrap_or(0.0);
    lie(&mut p, mid, big_r, back, so_far);
    Line::of(p)
}

/// A coil is round `to` with its head on the side of its base, and its gap just behind the head. The angle of the head.
fn coil_head(mid: Vector2, big_r: f32, gone: f32, to: Vector2) -> f32 {
    let d = on_ring(mid, big_r, gone) - to;
    if d.length() > 0.5 {
        d.angle()
    } else {
        0.0
    }
}
/// The angle of the middle of the gap of a coil.
#[cfg(test)]
fn gap_at(tm: &Times, mid: Vector2, gone: f32, to: Vector2) -> f32 {
    coil_head(mid, tm.ring, gone, to) - tm.gap * 0.5
}

/// `from`: where the middle of its head was when this act began. `ring`: metres a coil closes to.
fn want(
    tm: &Times,
    what: &str,
    t: f32,
    clock: f32,
    gone: f32,
    mid: Vector2,
    ring: f32,
    to: Vector2,
    from: Vector3,
    unit: f32,
) -> Want {
    let big_r = tm.ring;
    let base = on_ring(mid, big_r, gone);
    let inward = level(flat3(mid - base, 0.0));
    let tan = flat3(Vector2::from_angle(gone / big_r).orthogonal() * -1.0, 0.0);
    let breath = (clock * 1.6).sin();
    let goal = flat3(to, 0.0);
    let towards = level(goal - flat3(base, 0.0));
    let rest_h = flat3(base, 9.0 + 1.2 * breath);
    let rest_look = (tan * 0.9 + inward * 0.35 + Vector3::UP * -0.08).normalized();
    let pitch = |d: Vector3, y: f32| -> Vector3 { (level(d) + Vector3::UP * y).normalized() };
    let (h, look, arch, jaw, shut, sink): (Vector3, Vector3, f32, f32, f32, f32) = match what {
        "wake" => {
            let up = s(tm.wake * 0.5, tm.wake * 0.9, t);
            (
                flat3(base, 0.0) + inward * 14.0 * up + Vector3::UP * 40.0 * up,
                pitch(inward, -0.2),
                14.0 * up,
                0.6 * s(tm.wake * 0.65, tm.wake * 0.8, t),
                1.0 - up,
                40.0 * (1.0 - s(0.3, tm.wake * 0.75, t)),
            )
        }
        "strike" => {
            // rears towards the middle first, which tells nothing, then comes down on `to` and a little beyond, see Serpent.head
            let dir = (to - base).try_normalized().unwrap_or(Vector2::new(inward.x, inward.z));
            let end = flat3(to + dir * tm.over, 0.0);
            let high = flat3(base, 30.0) + inward * 24.0;
            let k = even(tm.aim - 0.45, tm.strike - 0.03, t);
            let back = even(tm.down[1], tm.down[1] + 1.4, t);
            let h = from.lerp(high, even(0.0, 0.5, t)).lerp(end, k).lerp(rest_h, back);
            let look = pitch(level(end - flat3(base, 0.0)), mix(0.1, -0.06, k));
            let look = if t < tm.aim - 0.3 { pitch(inward, 0.15) } else { look };
            (
                h,
                look.lerp(rest_look, back).normalized(),
                mix(20.0, 2.0, s(tm.strike - 0.4, tm.strike, t)),
                0.5 * s(0.2, 0.7, t) * (1.0 - s(tm.strike - 0.2, tm.strike, t)),
                0.25 * s(tm.strike, tm.strike + 0.2, t) * (1.0 - back),
                0.0,
            )
        }
        "sweep" => {
            // low along the ground at an even pace, as Serpent.meets goes
            let mid_a = Vector2::new(towards.x, towards.z).angle();
            let a = mid_a - tm.half + 2.0 * tm.half * ((t - tm.sweep[0]) / (tm.sweep[1] - tm.sweep[0])).clamp(0.0, 1.0);
            let arm = |a: f32| -> Vector3 { flat3(base + Vector2::from_angle(a) * tm.reach * 0.88, -3.0) };
            let back = even(tm.sweep[1] + 0.05, tm.sweep[1] + 1.15, t);
            let h = from.lerp(arm(a), even(0.0, tm.sweep[0] - 0.05, t)).lerp(rest_h, back);
            let look = pitch(flat3(Vector2::from_angle(a + 0.6), 0.0), -0.03);
            (h, look.lerp(rest_look, back).normalized(), -1.0, 0.35, 0.2 * (1.0 - back), 0.0)
        }
        "breathe" => {
            let k = even(0.0, tm.breathe[0] - 0.1, t);
            let back = even(tm.breathe[1] + 0.3, tm.breathe[1] + 1.5, t);
            let turn = -tm.turn + 2.0 * tm.turn * even(tm.breathe[0], tm.breathe[1], t);
            let way = towards.rotated(Vector3::UP, -turn);
            let h = from.lerp(flat3(base, 8.0 + breath * 0.5) + way * 4.0, k).lerp(rest_h, back);
            let open = s(tm.breathe[0] - 0.4, tm.breathe[0], t) * (1.0 - s(tm.breathe[1], tm.breathe[1] + 0.3, t));
            (
                h,
                pitch(way, mix(0.22, -0.16, s(tm.breathe[0] - 0.4, tm.breathe[0], t)))
                    .lerp(rest_look, back)
                    .normalized(),
                9.0,
                0.68 * open + 0.1,
                0.15 * open,
                0.0,
            )
        }
        "burst" => {
            let up = s(tm.burst - 0.6, tm.burst + 0.05, t);
            let down = even(tm.burst + 0.05, tm.lies[0], t);
            let back = even(tm.lies[1], tm.lies[1] + 1.0, t);
            let h = goal + Vector3::UP * 34.0 * up * (1.0 - down);
            let h = h.lerp(rest_h, back);
            (
                h,
                pitch(towards, mix(0.55, -0.06, down)).lerp(rest_look, back).normalized(),
                mix(20.0, 3.0, down),
                0.6 * up * (1.0 - down),
                0.3 * down * (1.0 - back),
                46.0 * (1.0 - up),
            )
        }
        "caught" => {
            let fall = even(0.0, tm.caught[0], t);
            let back = even(tm.caught[1], tm.caught[1] + 0.5, t);
            let h = goal + Vector3::UP * 16.0 * (1.0 - fall) + tan * (clock * 9.0).sin() * 1.2 * (1.0 - back);
            (
                h.lerp(rest_h, back),
                pitch(towards, -0.04).lerp(rest_look, back).normalized(),
                2.0,
                0.3 + 0.12 * breath,
                0.55 * (1.0 - back),
                0.0,
            )
        }
        "lay" => {
            let k = even(0.0, 2.0, t);
            (
                from.lerp(goal, k),
                rest_look.lerp(pitch(flat3(mid - to, 0.0), -0.05), k).normalized(),
                2.0,
                0.0,
                0.55 + 0.45 * s(2.0, 6.0, t),
                0.0,
            )
        }
        "coil" => {
            // round `to`, drawing tight. Its head is at one side of the gap, its body goes round to the other, and what is left over winds outward
            let r = mix(ring + 22.0, ring, s(1.5, tm.coil, t));
            let first = coil_head(mid, big_r, gone, to) + 0.1;
            let most = TAU - tm.gap - 0.2;
            let mut p = Vec::with_capacity(90);
            let mut a = 0.0f32;
            let mut long = 0.0f32;
            while long < LONG + 60.0 {
                let out = (a - most).max(0.0);
                let q = r + out * 45.0 + 1.5 * kink(a * r / 40.0 - clock * 0.12) * s(8.0, 20.0, a * r);
                let under = (long - LONG).max(0.0) * 0.55;
                p.push(flat3(to + Vector2::from_angle(first + a) * q, 18.0 * (1.0 - s(8.0, 36.0, long)) - under));
                a += 4.0 / q;
                long += 4.0;
            }
            let line = Line::of(p);
            let ahead = level(line.at(0.0) - line.at(9.0));
            let in_ = level(goal - line.at(0.0));
            return Want {
                look: (ahead * 0.25 + in_ * 0.95 + Vector3::UP * -0.2).normalized(),
                line,
                jaw: 0.34 + 0.06 * breath,
                shut: 0.0,
                sink: 0.0,
                swims: 0.0,
            };
        }
        _ => (rest_h, rest_look, 3.0 + breath, 0.14 + 0.1 * (clock * 0.8).sin().max(0.0), 0.0, 0.0),
    };
    let joint = h - look * (MID * unit);
    let mut line = stands(mid, big_r, gone, joint, look, arch);
    // the head end of the line is the joint of the head
    line.p[0] = joint;
    Want { line, look, jaw, shut, sink, swims: 0.0 }
}

/// How it is in the fight, from frame to frame.
#[derive(Default)]
struct Fight {
    act: std::string::String,
    t: f32,
    clock: f32,
    from: Vector3, // where the middle of its head was when this act began
    from_look: Vector3,
    path: Vec<Vector3>,       // the line it lay along, head first: what it swims along
    at: [Vector3; PARTS + 2], // the joint of the head, then the parts
    look: Vector3,
    jaw: f32,
    shut: f32,
    deep: f32, // 1: it swims, all of it under the ground but the back
    live: bool,
}

/// One moment: where the joint of its head and each of its parts are, ground at 0, and how it looks. `dt` 0: there at once.
fn fight_step(
    f: &mut Fight,
    tm: &Times,
    what: &str,
    t: f32,
    gone: f32,
    mid: Vector2,
    ring: f32,
    to: Vector2,
    dt: f32,
    big: f32,
    ground: &dyn Fn(f32, f32) -> f32,
) -> Shape {
    let unit = SIZE * big;
    let places = places();
    let snap = dt <= 0.0 || !f.live;
    let ring = if ring > 0.0 && what == "coil" { ring } else { tm.shut_to };
    if f.act != what || t < f.t - 0.05 {
        let new_dive = what == "swim" && f.act != "swim";
        f.from = if f.live { f.at[0] + f.look * (MID * unit) } else { flat3(on_ring(mid, tm.ring, gone), 9.0) };
        f.from_look = if f.live { f.look } else { Vector3::FORWARD };
        if new_dive && f.path.is_empty() {
            f.path = want(tm, "circle", 0.0, 0.0, gone, mid, ring, to, f.from, unit).line.p;
        }
        f.act = what.into();
    }
    f.t = t;
    f.clock += dt.max(0.0);
    let mut w = if what == "swim" {
        // after `to` along its own track: the body goes where the head went
        if !f.live && f.path.is_empty() {
            f.path = want(tm, "circle", 0.0, 0.0, gone, mid, ring, to, f.from, unit).line.p;
        }
        let head = f.path[0];
        let base = on_ring(mid, tm.ring, gone);
        let dir = (to - base).try_normalized().unwrap_or(Vector2::RIGHT);
        let at = to - dir * tm.pace * (tm.swim - t.clamp(0.0, tm.swim));
        let d = Vector2::new(at.x - head.x, at.y - head.z);
        let far = d.length();
        if dt > 0.0 && far > 0.05 {
            let way = d / far;
            let go = far.min(MOST * 0.6 * dt);
            let next = Vector3::new(head.x + way.x * go, 0.0, head.z + way.y * go);
            if f.path.len() < 2 || f.path[1].distance_to(next) > 4.0 {
                f.path.insert(0, next);
            } else {
                f.path[0] = next;
            }
        }
        let line = Line::of(f.path.clone());
        let keep = line.far.partition_point(|&v| v < 420.0).max(2).min(line.p.len());
        f.path.truncate(keep);
        let look = {
            let a = line.at(0.0);
            let b = line.at(14.0);
            let l = Vector3::new(a.x - b.x, 0.0, a.z - b.z).try_normalized().unwrap_or(f.from_look);
            (l + Vector3::UP * 0.07).normalized()
        };
        Want { line, look, jaw: 0.0, shut: 0.1, sink: 0.0, swims: 1.0 }
    } else {
        want(tm, what, t, f.clock, gone, mid, ring, to, f.from, unit)
    };
    f.deep = if snap { w.swims } else { (f.deep + (w.swims * 2.0 - 1.0) * dt * 0.9).clamp(0.0, 1.0) };
    let deep = s(0.0, 1.0, f.deep);
    if what != "swim" {
        f.path = w.line.p.clone();
    }
    // swimming, only the crown of its head, its back and the saw on it show, heaving
    let swim_y = |d: f32| -> f32 {
        let u = d / unit;
        (mix(-2.3, -3.9 + 1.7 * ((f.clock * 5.0 - u) * TAU / 17.0).sin().max(0.0), s(2.0, 8.0, u))) * unit
    };
    let look = if snap {
        w.look
    } else {
        let turn = (dt * 9.0).min(1.0);
        f.look.lerp(w.look, turn).try_normalized().unwrap_or(w.look)
    };
    let mut aim = [Vector3::ZERO; PARTS + 2];
    let put = |d: f32, thick: f32, q: Vector3| -> Vector3 {
        let y = mix(q.y, swim_y(d), deep) - w.sink;
        Vector3::new(q.x, ground(q.x, q.z) + REST * thick * unit + y, q.z)
    };
    aim[0] = put(0.0, 1.0, w.line.at(0.0));
    for (k, &(d, thick)) in places.iter().enumerate() {
        let q = put(d * unit, thick, w.line.at(d * unit));
        // the neck goes on where the skull ends
        aim[k + 1] = if k == 0 { q.lerp(aim[0] - look * (d * unit), 0.35) } else { q };
    }
    for (k, goal) in aim.iter().enumerate() {
        let thick = if k == 0 { 1.0 } else { places[k - 1].1 };
        let r = REST * thick * unit;
        let under = |q: Vector3| q.y + r < ground(q.x, q.z);
        let step = goal.distance_to(f.at[k]);
        f.at[k] = if snap || under(*goal) && under(f.at[k]) || step <= MOST * dt {
            *goal
        } else {
            f.at[k].lerp(*goal, MOST * dt / step)
        };
    }
    let ease = if snap { 1.0 } else { (dt * 10.0).min(1.0) };
    f.look = look;
    f.jaw = mix(f.jaw, w.jaw, ease);
    f.shut = mix(f.shut, w.shut, ease);
    f.live = true;
    w.line.p.clear();
    // Each part points along the line to its neighbours.
    let flat = |d: Vector3| -> Vector3 {
        let q = Vector3::new(d.x, 0.0, d.z);
        let k = s(0.3, 0.75, q.length());
        Vector3::FORWARD
            .lerp(q.try_normalized().unwrap_or(Vector3::FORWARD), k)
            .try_normalized()
            .unwrap_or(Vector3::FORWARD)
    };
    let b = frame(f.look, flat(f.look), 0.0);
    let mut part = [Transform3D::IDENTITY; PARTS + 1];
    for (k, &(_, thick)) in places.iter().enumerate() {
        let ahead = f.at[k];
        let behind = f.at[(k + 2).min(PARTS + 1)];
        let here = f.at[k + 1];
        let way =
            (ahead - behind).try_normalized().unwrap_or((ahead - here).try_normalized().unwrap_or(Vector3::FORWARD));
        let way = if k == 0 { way.lerp(f.look, 0.5).normalized() } else { way };
        let b = frame(way, flat(way), if k < PARTS && k > 0 { 0.11 * (k as f32 * 2.4).sin() } else { 0.0 });
        part[k] = Transform3D::new(b * Basis::from_scale(Vector3::splat(unit * thick)), here);
    }
    Shape {
        head: Transform3D::new(b * Basis::from_scale(Vector3::splat(unit)), f.at[0]),
        part,
        jaw: f.jaw,
        shut: f.shut,
    }
}

/// The joint and the snout of a head, and how thick it is.
fn skull(h: Transform3D) -> (Vector3, Vector3, f32) {
    let ahead = -h.basis.col_c();
    (h.origin, h.origin + ahead * 6.0, h.basis.col_c().length() * 2.0)
}
/// 0 none, 1 its head, 2 its body, 3 its back where it swims: what somebody at `p` reaches who reaches `reach` metres.
fn part_of(q: &Shape, swims: bool, p: Vector3, reach: f32, ground: f32) -> i64 {
    let flat = |a: Vector3| Vector2::new(a.x, a.z);
    let pp = flat(p);
    let touches = |c: Vector3, r: f32| {
        flat(c).distance_to(pp) < r + reach && p.y < c.y + r + 2.0 && p.y > c.y - r - 2.5 && c.y + r > ground + 0.6
    };
    let (a, b, r) = skull(q.head);
    let along = {
        let d = flat(b) - flat(a);
        let k = ((pp - flat(a)).dot(d) / d.length_squared().max(1e-3)).clamp(0.0, 1.0);
        a.lerp(b, k)
    };
    if swims {
        return if q.part.iter().any(|x| touches(x.origin, x.basis.col_c().length() * 1.6)) || touches(along, r) {
            3
        } else {
            0
        };
    }
    if touches(along, r) {
        return 1;
    }
    if q.part.iter().any(|x| touches(x.origin, x.basis.col_c().length() * 1.8)) {
        2
    } else {
        0
    }
}
/// Pushed out of what of it lies on the ground.
fn out_of(q: &Shape, mut p: Vector2, r: f32, ground: &dyn Fn(f32, f32) -> f32) -> Vector2 {
    let (a, b, thick) = skull(q.head);
    let blocks = q.part.iter().map(|x| (x.origin, x.basis.col_c().length() * 1.7)).chain([
        (a, thick),
        (a.lerp(b, 0.5), thick),
        (b, thick * 0.6),
    ]);
    for (c, rad) in blocks {
        let g = ground(c.x, c.z);
        if c.y - rad > g + 1.6 || c.y + rad * 0.35 < g {
            continue;
        }
        let at = Vector2::new(c.x, c.z);
        let d = p - at;
        let want = rad + r;
        let far = d.length();
        if far < want {
            p = at + if far > 0.01 { d / far } else { Vector2::RIGHT } * want;
        }
    }
    p
}

/// Where it goes through the ground the earth is heaved up.
fn heave(mounds: &mut Vec<Transform3D>, now: &Shape, unit: f32, ground: &dyn Fn(Vector3) -> f32) {
    mounds.clear();
    let places = places();
    for (p, &(_, thick)) in now.part.iter().zip(places.iter()) {
        let u = unit * thick;
        let over = p.origin.y - ground(p.origin);
        if over > u * 1.3 || over < -u * 3.5 {
            continue;
        }
        let d = -p.basis.col_c();
        let way = Vector3::new(d.x, 0.0, d.z).try_normalized().unwrap_or(Vector3::FORWARD);
        for o in [-0.5f32, 0.5] {
            let q = p.origin + way * (GAP * u * o) + way.cross(Vector3::UP) * (u * 3.1 * o.signum());
            let b = Basis::from_axis_angle(Vector3::UP, (-way.x).atan2(-way.z) + o * 0.3);
            mounds.push(Transform3D::new(
                b * Basis::from_scale(Vector3::new(u * 1.35, u * (0.85 + 0.3 * o), u)),
                Vector3::new(q.x, ground(q) - u * 0.12, q.z),
            ));
        } // thrown up to either side
    }
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeCrooked {
    land: Option<Gd<NativeTerrain>>,
    last: Option<Shape>,
    mounds: Vec<Transform3D>,
    unit: f32,
    times: Times,
    fought: Fight,
}

#[godot_api]
impl NativeCrooked {
    #[constant]
    const PARTS: i64 = PARTS as i64;
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>) {
        self.land = Some(land);
    }
    /// Lays it out. `what`: "circle", "rear", "strike", "coil", "swim", "breathe" or "lay", `t` for how long it has been doing that. `at` and `yaw`: the middle of its
    /// place and which way it faces there. `big`: times the size of a serpent of the grass, 3 for this one. `ring`: metres round the middle, for a coil. `dt` above 0:
    /// it goes over from how it lay a moment ago, at 0 it is there at once. Returns where the head is, scaled.
    #[func]
    fn pose(&mut self, what: GString, t: f32, at: Vector2, yaw: f32, big: f32, ring: f32, dt: f32) -> Transform3D {
        let mut now = shape(&what.to_string(), t, big, ring);
        self.unit = SIZE * big;
        let land = self.land.as_ref().map(|l| l.bind());
        let ground = |q: Vector3| land.as_ref().map_or(0.0, |l| l.height(q.x, q.z));
        // Into the world, and onto the ground: each part by the height under it, the head by that under its middle.
        let turn = Transform3D::new(Basis::from_axis_angle(Vector3::UP, yaw), Vector3::new(at.x, 0.0, at.y));
        let set = |x: Transform3D, over: Vector3| -> Transform3D {
            let mut x = turn * x;
            x.origin.y += ground(turn * over);
            x
        };
        let reach = now.head.basis.col_c().normalized() * (-4.0 * self.unit);
        now.head = set(now.head, now.head.origin + reach);
        for p in now.part.iter_mut() {
            *p = set(*p, p.origin);
        }
        if dt > 0.0 {
            if let Some(old) = &self.last {
                let k = 1.0 - (-dt * 6.0).exp();
                now.head = old.head.interpolate_with(&now.head, k);
                for (p, o) in now.part.iter_mut().zip(old.part) {
                    *p = o.interpolate_with(p, k);
                }
                now.jaw = mix(old.jaw, now.jaw, k);
                now.shut = mix(old.shut, now.shut, k);
            }
        }
        heave(&mut self.mounds, &now, self.unit, &ground);
        let head = now.head;
        drop(land);
        self.last = Some(now);
        head
    }
    /// What Data.SERPENT holds of the fight, once.
    #[func]
    fn rules(&mut self, d: VarDictionary) {
        let t = &mut self.times;
        let num = |d: &VarDictionary, k: &str, or: f32| {
            d.get(k)
                .and_then(|v| {
                    v.try_to::<f64>().ok().map(|x| x as f32).or_else(|| v.try_to::<i64>().ok().map(|x| x as f32))
                })
                .unwrap_or(or)
        };
        let two = |d: &VarDictionary, k: &str, or: [f32; 2]| {
            d.get(k).and_then(|v| v.try_to::<VarArray>().ok()).map_or(or, |a| {
                let x: Vec<f32> = a.iter_shared().map(|v| v.to::<f64>() as f32).collect();
                match x.len() {
                    0 => or,
                    1 => [x[0], x[0]],
                    _ => [x[0], x[1]],
                }
            })
        };
        let sub =
            |d: &VarDictionary, k: &str| d.get(k).and_then(|v| v.try_to::<VarDictionary>().ok()).unwrap_or_default();
        t.ring = num(&d, "ring", t.ring);
        let acts = sub(&d, "acts");
        t.wake = num(&sub(&acts, "wake"), "len", t.wake);
        t.swim = num(&sub(&acts, "swim"), "len", t.swim);
        t.pace = num(&sub(&acts, "swim"), "pace", t.pace);
        let a = sub(&acts, "strike");
        t.strike = two(&a, "hit", [t.strike; 2])[0];
        t.down = two(&a, "lies", t.down);
        t.aim = num(&a, "aim", t.aim);
        t.over = num(&a, "over", t.over);
        let a = sub(&acts, "sweep");
        t.sweep = two(&a, "hit", t.sweep);
        let sh = a.get("shape").and_then(|v| v.try_to::<VarArray>().ok());
        if let Some(sh) = sh {
            if sh.len() > 2 {
                t.reach = sh.at(1).to::<f64>() as f32;
                t.half = sh.at(2).to::<f64>() as f32;
            }
        }
        let a = sub(&acts, "breathe");
        t.breathe = two(&a, "hit", t.breathe);
        t.turn = num(&a, "turn", t.turn);
        let a = sub(&acts, "burst");
        t.burst = two(&a, "hit", [t.burst; 2])[0];
        t.lies = two(&a, "lies", t.lies);
        t.caught = two(&sub(&acts, "caught"), "lies", t.caught);
        let a = sub(&acts, "coil");
        t.coil = two(&a, "hit", [t.coil; 2])[0];
        t.shut_to = num(&a, "ring", t.shut_to);
        t.gap = num(&a, "gap", t.gap);
    }
    /// Lays it out in the fight. `what`: a key of Data.SERPENT.acts, `t` for how long it has been doing that. `gone`, `mid`, `ring` and `to` as the host says
    /// them, see the plan. `dt` above 0: it moves over from how it lay a moment ago, at 0 it is there at once. Returns where the head is joined, scaled.
    #[func]
    fn fight(
        &mut self,
        what: GString,
        t: f32,
        gone: f32,
        mid: Vector2,
        ring: f32,
        to: Vector2,
        dt: f32,
    ) -> Transform3D {
        let big = if self.unit > 0.0 { self.unit / SIZE } else { 2.2 };
        self.unit = SIZE * big;
        let land = self.land.as_ref().map(|l| l.bind());
        let ground = |x: f32, z: f32| land.as_ref().map_or(0.0, |l| l.height(x, z));
        let now =
            fight_step(&mut self.fought, &self.times, &what.to_string(), t, gone, mid, ring, to, dt, big, &ground);
        heave(&mut self.mounds, &now, self.unit, &|q: Vector3| ground(q.x, q.z));
        let head = now.head;
        drop(land);
        self.last = Some(now);
        head
    }
    /// Times the size of a serpent of the grass, for `fight`.
    #[func]
    fn sized(&mut self, big: f32) {
        self.unit = SIZE * big;
    }
    /// It sleeps: nothing is left of how it lay.
    #[func]
    fn forget(&mut self) {
        self.fought = Fight::default();
        self.last = None;
        self.mounds.clear();
    }
    /// The middle of its head.
    #[func]
    fn brow(&self) -> Vector3 {
        self.last
            .as_ref()
            .map_or(Vector3::ZERO, |q| q.head.origin - q.head.basis.col_c().normalized() * (MID * self.unit))
    }
    /// 0 none, 1 head, 2 body, 3 back where it swims: what of it somebody at `p` reaches.
    #[func]
    fn part_at(&self, p: Vector3, reach: f32) -> i64 {
        let g = self.land.as_ref().map_or(0.0, |l| l.bind().height(p.x, p.z));
        self.last.as_ref().map_or(0, |q| part_of(q, self.fought.act == "swim", p, reach, g))
    }
    /// Somebody of radius `r` who comes to `p`: pushed out of what lies on the ground.
    #[func]
    fn aside(&self, p: Vector2, r: f32) -> Vector2 {
        let land = self.land.as_ref().map(|l| l.bind());
        let ground = |x: f32, z: f32| land.as_ref().map_or(0.0, |l| l.height(x, z));
        self.last.as_ref().map_or(p, |q| if self.fought.act == "swim" { p } else { out_of(q, p, r, &ground) })
    }
    /// The neck and then the rings, from the head back. Scaled.
    #[func]
    fn body(&self) -> Array<Transform3D> {
        self.last.as_ref().map_or_else(Array::new, |q| q.part[..PARTS].iter().copied().collect())
    }
    #[func]
    fn tail(&self) -> Transform3D {
        self.last.as_ref().map_or(Transform3D::IDENTITY, |q| q.part[PARTS])
    }
    /// Where the earth is heaved up, for the mound of serpent.py.
    #[func]
    fn mounds(&self) -> Array<Transform3D> {
        self.mounds.iter().copied().collect()
    }
    /// How the lower jaw hangs, for the part "jaw" of the head.
    #[func]
    fn jaw(&self) -> Basis {
        Basis::from_axis_angle(Vector3::RIGHT, -self.last.as_ref().map_or(0.0, |q| q.jaw))
    }
    /// The parts "lid0" to "lid3" of the head: left and right above, left and right below.
    #[func]
    fn lid(&self, i: i64) -> Basis {
        let side = if i % 2 == 0 { -1.0 } else { 1.0 };
        let shut = self.last.as_ref().map_or(0.0, |q| q.shut.clamp(0.0, 1.0));
        let n = Vector3::new(side * 0.90, 0.16, -0.40).normalized();
        let (to, far) = if i < 2 { (Vector3::DOWN, 0.95) } else { (Vector3::UP, 0.55) };
        Basis::from_axis_angle(n.cross(to).normalized(), shut * far)
    }
    /// Where its breath comes out, -Z the way it goes.
    #[func]
    fn mouth(&self) -> Transform3D {
        self.last.as_ref().map_or(Transform3D::IDENTITY, |q| {
            let h = q.head;
            let b = h.basis.orthonormalized() * Basis::from_axis_angle(Vector3::RIGHT, -q.jaw * 0.5);
            Transform3D::new(b, h * Vector3::new(0.0, -0.55, -7.2))
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const DOES: [&str; 7] = ["circle", "rear", "strike", "coil", "swim", "breathe", "lay"];
    const M: f32 = SIZE * 3.0;
    fn lying() -> f32 {
        REST * M
    }
    /// No pose pulls it apart or folds it into itself: each part is about one ring from the next.
    #[test]
    fn whole_in_every_pose() {
        for what in DOES {
            for t in [0.0, 1.3, 7.0, 40.0] {
                let q = shape(what, t, 3.0, 60.0);
                for k in 1..PARTS {
                    let d = q.part[k - 1].origin.distance_to(q.part[k].origin) / M;
                    let want = places()[k].0 - places()[k - 1].0;
                    assert!(
                        d < want * 1.2 && d > want * 0.55,
                        "{what} {t}: ring {k} is {d} from the one before, not {want}"
                    );
                }
                assert!(q.head.origin.distance_to(q.part[0].origin) < 3.5 * M, "{what} {t}: the head is off");
            }
        }
    }
    /// Reared it stands high above what it does otherwise, struck down and laid down its head is on the ground.
    #[test]
    fn head_up_and_down() {
        assert!(shape("rear", 0.0, 3.0, 0.0).head.origin.y > 80.0);
        for what in ["strike", "lay"] {
            let y = shape(what, 0.0, 3.0, 0.0).head.origin.y;
            assert!((y - lying()).abs() < 4.0, "{what}: {y}");
        }
    }
    /// A coil is a ring of the size asked for, with a way out between head and body.
    #[test]
    fn coil_round_the_middle() {
        let q = shape("coil", 0.0, 3.0, 60.0);
        for k in 2..12 {
            let o = q.part[k].origin;
            let r = Vector2::new(o.x, o.z).length();
            assert!((50.0..70.0).contains(&r), "ring {k} at {r}");
        }
        let way = (0..=PARTS).map(|k| q.part[k].origin).all(|o| {
            let a = o.z.atan2(o.x).rem_euclid(TAU);
            !(TAU - 0.8..TAU - 0.3).contains(&a) || Vector2::new(o.x, o.z).length() > 80.0
        });
        assert!(way, "no gap");
    }
    /// Swimming, only its back shows. Circling, all of it is out of the ground, arches and all.
    #[test]
    fn under_and_over() {
        let q = shape("swim", 3.0, 3.0, 0.0);
        assert!(q.part.iter().all(|p| p.origin.y < M * 1.5) && q.part.iter().any(|p| p.origin.y > -M * 0.5));
        let q = shape("circle", 3.0, 3.0, 0.0);
        assert!(q.part[..PARTS].iter().all(|p| p.origin.y > 0.5 * M));
        assert!(q.part.iter().any(|p| p.origin.y > 6.0 * M), "no arch");
    }

    const ACTS: [&str; 10] = ["wake", "circle", "strike", "sweep", "swim", "burst", "caught", "breathe", "coil", "lay"];
    const MID_: Vector2 = Vector2::new(40.0, -30.0);
    const BIG: f32 = 2.2;
    const U: f32 = SIZE * BIG;
    fn flat0(_: f32, _: f32) -> f32 {
        0.0
    }
    fn target(i: usize) -> Vector2 {
        MID_ + Vector2::from_angle(i as f32 * 2.3) * (8.0 + 9.0 * (i % 5) as f32)
    }
    fn whole(q: &Shape, what: &str, t: f32, lo: f32, hi: f32) {
        let shows = |k: usize| q.part[k].origin.y > 0.0;
        for k in 1..PARTS {
            if !shows(k - 1) || !shows(k) {
                continue;
            }
            let d = q.part[k - 1].origin.distance_to(q.part[k].origin) / U;
            let want = places()[k].0 - places()[k - 1].0;
            assert!(d < want * hi && d > want * lo, "{what} {t}: ring {k} is {d} from the one before, not {want}");
        }
        assert!(
            q.head.origin.y < 0.0 || q.part[0].origin.y < 0.0 || q.head.origin.distance_to(q.part[0].origin) < 4.0 * U,
            "{what} {t}: the head is off"
        );
    }
    fn brow(q: &Shape) -> Vector3 {
        q.head.origin - q.head.basis.col_c().normalized() * (MID * U)
    }
    /// At every moment of every act it is in one piece.
    #[test]
    fn whole_in_the_fight() {
        let tm = Times::default();
        for (i, what) in ACTS.iter().enumerate() {
            for t in [0.0, 0.3, 1.0, 1.4, 2.2, 3.4, 4.3, 6.0, 9.0, 10.0] {
                for gone in [0.0, 130.0, 333.0] {
                    let mut f = Fight::default();
                    let q = fight_step(&mut f, &tm, what, t, gone, MID_, 24.0, target(i), 0.0, BIG, &flat0);
                    whole(&q, what, t, 0.2, 1.3);
                }
            }
        }
    }
    /// Run through its acts one after another at 60 frames a second: nothing of it that shows jumps, it stays in one piece, and its head is where it was aimed when it strikes.
    #[test]
    fn no_jumps_and_it_hits() {
        let tm = Times::default();
        let mut f = Fight::default();
        let dt = 1.0 / 60.0;
        let mut gone = 0.0;
        let mut old: Option<Shape> = None;
        let lens = [
            ("wake", 6.0),
            ("circle", 5.0),
            ("strike", 4.8),
            ("circle", 2.0),
            ("sweep", 3.4),
            ("swim", 2.5),
            ("swim", 2.5),
            ("swim", 2.5),
            ("burst", 5.5),
            ("strike", 4.8),
            ("swim", 2.5),
            ("caught", 5.0),
            ("breathe", 5.0),
            ("coil", 10.0),
            ("circle", 5.0),
            ("strike", 4.8),
            ("lay", 5.0),
        ];
        for (i, &(what, len)) in lens.iter().enumerate() {
            let to = if what == "coil" { MID_ } else { target(i) };
            let mut t = 0.0f32;
            while t < len {
                if what == "circle" {
                    gone += 14.0 * dt;
                }
                let q = fight_step(&mut f, &tm, what, t, gone, MID_, 24.0, to, dt, BIG, &flat0);
                if let Some(o) = &old {
                    let shows = |x: &Transform3D, thick: f32| x.origin.y > -REST * thick * U * 0.7;
                    for k in 0..=PARTS {
                        let thick = places()[k].1;
                        if shows(&o.part[k], thick) && shows(&q.part[k], thick) {
                            let d = o.part[k].origin.distance_to(q.part[k].origin);
                            assert!(d <= 2.0, "{what} {t}: part {k} jumps {d}");
                        }
                    }
                    if shows(&o.head, 1.0) && shows(&q.head, 1.0) {
                        let d = o.head.origin.distance_to(q.head.origin);
                        assert!(d <= 2.0, "{what} {t}: the head jumps {d}");
                    }
                }
                if i > 0 {
                    whole(&q, what, t, 0.08, 1.9);
                }
                let hit = match what {
                    "strike" => Some(1.8),
                    "burst" => Some(2.7),
                    "caught" => Some(1.0),
                    _ => None,
                };
                if let Some(h) = hit {
                    if t >= h && t < h + dt {
                        let b = brow(&q);
                        let base = on_ring(MID_, tm.ring, gone);
                        let aim = if what == "strike" { to + (to - base).normalized() * tm.over } else { to };
                        let d = Vector2::new(b.x, b.z).distance_to(aim);
                        assert!(d < 6.0 && b.y < 16.0, "{what}: the head is {d} off and {} up", b.y);
                    }
                }
                old = Some(q);
                t += dt;
            }
        }
    }
    /// A coil closes round the middle and leaves its gap.
    #[test]
    fn coil_leaves_a_gap() {
        let tm = Times::default();
        let mut f = Fight::default();
        let to = MID_ + Vector2::new(10.0, 5.0);
        let q = fight_step(&mut f, &tm, "coil", 9.5, 90.0, MID_, 24.0, to, 0.0, BIG, &flat0);
        let gap = gap_at(&tm, MID_, 90.0, to);
        let r = |o: Vector3| Vector2::new(o.x, o.z).distance_to(to);
        assert!(q.part[..9].iter().all(|x| (18.0..32.0).contains(&r(x.origin))), "not round");
        for (k, x) in q.part.iter().enumerate() {
            let a = (Vector2::new(x.origin.x, x.origin.z) - to).angle();
            let off = (a - gap).rem_euclid(TAU);
            let off = off.min(TAU - off);
            assert!(off > 0.3 || r(x.origin) > 34.0, "the gap is shut at {} {} by {k}", off, r(x.origin));
        }
        let p = to + Vector2::from_angle(gap) * 24.0;
        assert!(out_of(&q, p, 0.4, &flat0).distance_to(p) < 0.01, "no way through");
        let at = q.part[6].origin;
        assert!(
            out_of(&q, Vector2::new(at.x + 0.5, at.z), 0.4, &flat0).distance_to(Vector2::new(at.x, at.z)) > 5.0,
            "walked through"
        );
        assert_eq!(part_of(&q, false, Vector3::new(at.x, 1.2, at.z), 2.0, 0.0), 2);
    }
}
