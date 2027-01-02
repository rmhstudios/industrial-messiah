//! Everyone on two legs. Each figure is one mesh, every vertex knows its joint. Nothing here is a recorded clip:
//!  * feet are planted in the world and legs are solved to reach them (`walk`, `leg`), so nobody slides at any speed,
//!    in any direction, on any slope. Stopping, starting and turning on the spot are steps.
//!  * the upper body has its own pose (`upper`), so people cut, guard, dig and aim while they walk
//!  * torso and head follow the eyes
//!  * a change of action keeps the motion of the old one and lets it fade (`Blend`), so nothing jumps
//!
//! docs/art/people.md, "Movement", explains how to add an action.
use crate::arms::{self, Arm, Hold, Stroke, Trail, ARMS};
use crate::cloth::{Cape, N as POINTS};
use crate::crowd::{HOP, POSES, RATE};
use crate::strokes::{self, Cut};
use crate::tempo;
use crate::terrain::NativeTerrain;
use godot::classes::RenderingServer;
use godot::prelude::*;
use rayon::prelude::*;
use std::f32::consts::{PI, TAU};

pub const J: usize = 16;
pub const PARENT: [usize; J] = [0, 0, 1, 1, 1, 4, 0, 6, 1, 8, 0, 10, 9, 9, 7, 11];
pub const PIVOT: [[f32; 3]; J] = [
    [0.0, 0.95, 0.0],
    [0.0, 1.05, 0.0],
    [0.0, 1.58, 0.0],
    [0.0, 1.5, 0.02],
    [-0.208, 1.44, 0.0],
    [-0.238, 1.16, 0.0],
    [-0.095, 0.95, 0.0],
    [-0.10, 0.52, -0.01],
    [0.208, 1.44, 0.0],
    [0.238, 1.16, 0.0],
    [0.095, 0.95, 0.0],
    [0.10, 0.52, -0.01],
    [0.240, 0.815, -0.045],
    [0.240, 0.815, -0.045],
    [-0.10, 0.10, 0.01],
    [0.10, 0.10, 0.01],
];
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
const W2: usize = 13;
const LEG: [[usize; 3]; 2] = [[LEGL, SHINL, 14], [LEGR, SHINR, 15]];
/// From the middle of the hand to the hollow of the closed fist, where a handle lies. Measured in the models.
const PALM: Vector3 = Vector3::new(-0.042, -0.012, 0.0);
const PALM_L: Vector3 = Vector3::new(0.042, -0.012, 0.0);
const ANKLE: f32 = 0.10; // height of the ankle above the sole
const REACH: f32 = 0.846; // a leg that is almost straight

/// Capes that are simulated at the same time. Row 0 of their texture is one hanging still, for everyone further away.
const CAPES: usize = 24;
const CAPE_NEAR: f32 = 45.0;

const SNEAK: i32 = 3;
const LIGHT: i32 = 4;
const HEAVY: i32 = 5;
const BLOCK: i32 = 6;
const DODGE: i32 = 7;
const MINE: i32 = 8;
const STAGGER: i32 = 9;
const WIND: i32 = 10;
const DEAD: i32 = 11;
const RIDE: i32 = 12;
const FALL: i32 = 13;
const SIT: i32 = 14;
const KNEEL: i32 = 15;
const AIM: i32 = 16;
const PLACE: i32 = 17;
const USE: i32 = 18;
const CARRY: i32 = 19;
const CARRIED: i32 = 20;
const TUMBLE: i32 = 21;
const FLOAT: i32 = 22;
const SMITE: i32 = 23;
const POUND: i32 = 24; // a blow with the fist by somebody who sits
const CLIMB: i32 = 25; // on a ladder
const SWIM: i32 = 26;
const SLIDE: i32 = 27; // on one hip and a bent leg, the other one ahead
const WALL_L: i32 = 28; // running along a wall, this one at the left hand
const WALL_R: i32 = 29;
const VAULT: i32 = 30;
const HANG: i32 = 31; // by both hands from a cord
/// Metres from the feet to the wall somebody runs along, as long as nobody knows better, and to the cord above them.
const BESIDE: f32 = 0.42;
const SOLES: f32 = 0.10;
const HAND: f32 = 1.20; // heights over the feet at which soles and a hand meet a wall
const CORD: f32 = 2.25;
/// Metres of water over the feet of somebody who swims with their face out of it.
const AFLOAT: f32 = 1.15;
/// Not on the wire: what only the weapon in their hands can, while `only` says so.
const ONLY: i32 = 32;
/// What one tells the others without a word, see `mime`. Each is this much above the byte that asks for it, `Figures.WAVE` and on in GDScript.
const WAVE: i32 = 33;
const NOD: i32 = 34;
const BOW: i32 = 35;
const CHEER: i32 = 36;
const CALL: i32 = 37;
const REST: i32 = 38;
const MIME: i32 = 16; // the byte of the first
/// Seconds each of them lasts. REST takes that long to sit down and stays. No more than a clip of the crowd holds, the same as `Data.GESTURES.time`.
pub const LASTS: [f32; 6] = [1.9, 1.4, 1.9, 1.8, 1.8, 1.0];
/// What the hands hold: 0 nothing, 1 blade, 2 pan or carbine, and the player's survey lamp with its slate, rock pick and folded drumstake.
const LAMP: i32 = 3;
const PICK: i32 = 4;
const STAKE: i32 = 5;
const JAWBONE: i32 = 6;
const TABLETS: i32 = 7;
const ARMFUL: i32 = 8; // both arms held out before the belly, for what sits on them. No tool is drawn, the client puts it there
/// What somebody can have on at once: hair, beard, raiment, crown, light, cloak. Each is a model of its own, see `part`. 0 is nothing.
const WORN: usize = 6;
/// Where a part sits: on the head, which nobody sees of themselves, or hanging from the shoulders as simulated cloth.
const ON_HEAD: u8 = 1;
const ON_BACK: u8 = 2;
const SHADELESS: u8 = 4;
/// How many meshes there are of a body, plainer and plainer, the last as a shadow only. Figures.PLAIN has as many.
const LEVELS: usize = 6;
const ROW: usize = (J + 2) * 12 + 4; // joints, then the tool, then the right and the left hand, which turn with what they hold

fn s(a: f32, b: f32, x: f32) -> f32 {
    crate::noise::smooth(a, b, x)
}
fn mix(a: f32, b: f32, k: f32) -> f32 {
    a + (b - a) * k
}
fn wrap(a: f32) -> f32 {
    (a + PI).rem_euclid(TAU) - PI
}
fn v3(a: [f32; 3]) -> Vector3 {
    Vector3::new(a[0], a[1], a[2])
}
fn fwd(yaw: f32) -> Vector3 {
    Vector3::new(-yaw.sin(), 0.0, -yaw.cos())
}
fn right(yaw: f32) -> Vector3 {
    Vector3::new(yaw.cos(), 0.0, -yaw.sin())
}
fn flat(v: Vector3) -> Vector3 {
    Vector3::new(v.x, 0.0, v.z)
}
fn hash(n: u32) -> f32 {
    let x = n.wrapping_mul(747_796_405).wrapping_add(2_891_336_453);
    let y = ((x >> ((x >> 28) + 4)) ^ x).wrapping_mul(277_803_737);
    ((y >> 22) ^ y) as f32 / u32::MAX as f32
}
fn turn(a: [f32; 3]) -> Basis {
    Basis::from_euler(EulerOrder::YXZ, v3(a))
}
/// Rotation as axis times angle, and back.
fn log(b: Basis) -> Vector3 {
    let q = b.get_quaternion();
    let q = if q.w < 0.0 { -q } else { q };
    let v = Vector3::new(q.x, q.y, q.z);
    let l = v.length();
    if l < 1e-6 {
        v * 2.0
    } else {
        v * (2.0 * l.atan2(q.w) / l)
    }
}
fn exp(v: Vector3) -> Basis {
    let l = v.length();
    if l < 1e-6 {
        Basis::IDENTITY
    } else {
        Basis::from_axis_angle(v / l, l)
    }
}

/// Critically damped spring: reaches its target softly from any speed, never overshoots, does not mind the frame rate.
#[derive(Clone, Copy, Default)]
struct Spring {
    x: f32,
    v: f32,
}
impl Spring {
    fn to(&mut self, want: f32, half: f32, dt: f32) -> f32 {
        let y = 0.693 / half;
        let j0 = self.x - want;
        let j1 = self.v + j0 * y;
        let e = (-y * dt).exp();
        self.x = e * (j0 + j1 * dt) + want;
        self.v = e * (self.v - j1 * y * dt);
        self.x
    }
}
/// What is left of the old motion after a change: an offset that starts with the old speed and dies away.
#[derive(Clone, Copy)]
struct Blend {
    off: Vector3,
    vel: Vector3,
    out: Basis,
    spin: Vector3,
}
impl Blend {
    const NEW: Self = Self { off: Vector3::ZERO, vel: Vector3::ZERO, out: Basis::IDENTITY, spin: Vector3::ZERO };
    /// The joint ended up somewhere else: what comes next starts from there. `from` is where it was a moment ago.
    fn hold(&mut self, real: Basis, from: Basis, dt: f32) {
        self.spin = log(real * from.transposed()) / dt.max(1e-4);
        self.out = real;
    }
    fn run(&mut self, pose: Basis, changed: bool, half: f32, dt: f32) -> Basis {
        if changed {
            self.off = log(self.out * pose.transposed());
            self.vel = self.spin.limit_length(Some(14.0));
        }
        let y = 0.693 / half;
        let j1 = self.vel + self.off * y;
        let e = (-y * dt).exp();
        self.off = (self.off + j1 * dt) * e;
        self.vel = (self.vel - j1 * (y * dt)) * e;
        let o = exp(self.off) * pose;
        self.spin = log(o * self.out.transposed()) / dt.max(1e-4);
        self.out = o;
        o
    }
}

/// at: the point on the ground under the ankle. t: how far through a step, 1 is planted. time: length of a step that is
/// not part of the walk cycle.
#[derive(Clone, Copy, Default)]
struct Foot {
    at: Vector3,
    from: Vector3,
    to: Vector3,
    floor: f32,
    t: f32,
    time: f32,
    yaw: f32,
    yaw0: f32,
    turn: f32,
    used: bool,
    pitch: Spring,
    high: f32,
    y: Spring,
    fk: Vector3,
}

/// Where a blade was a moment ago: guard and tip in the world, and how long since.
#[derive(Clone, Copy)]
struct Edge {
    a: Vector3,
    b: Vector3,
    age: f32,
}
const ARC: f32 = 0.20; // how long a stroke stays in the air

#[derive(Clone)]
struct Fig {
    model: u8,
    alive: bool,
    fresh: bool,
    pos: Vector3,
    yaw: f32,
    look: f32,
    anim: i32,
    was: i32,
    weapon: i32,
    speed: f32,
    eye: f32,
    cols: [f32; 3],
    scale: f32,
    hand: Transform3D,
    t: f32,
    life: f32,
    combo: u32,
    seed: u32,
    last: Vector3,
    vel: Vector3,
    acc: Vector3,
    face: Spring,
    phase: f32,
    going: bool,
    foot: [Foot; 2],
    steps: u32,
    ik: f32,
    hip: Spring,
    side: f32,
    head: Spring,
    nod: Spring,
    run: Spring,
    lag: Spring,
    over: Spring,
    drop: Spring,
    lean: [Spring; 2],
    arm: [Spring; 2],
    off: [Spring; 3],
    step_y: Spring,
    cape: [Spring; 2],
    blend: [Blend; J],
    flash: f32,
    fell: f32,
    out: [Transform3D; J],
    eyes: Option<(f32, f32)>,
    hold: Spring,
    sway: [Spring; 2],
    tool: i32,
    stow: f32,
    swing: [Spring; 3],
    jolt: [Spring; 2],
    rung: f32,
    low: i32,
    since: f32,
    pace: f32,
    slant: [Spring; 2],
    dash: Vector3,
    lying: f32,
    dive: Spring,
    under: f32,
    deep: f32,
    leapt: bool,
    aloft: bool,
    gap: f32,
    beside: [Spring; 2],
    edge: Vector3,
    high: f32,
    held: [Basis; J],
    fists: [Transform3D; 2],
    wears: [u8; WORN],
    guise: u16,
    tall: f32,
    broad: f32, // who has hips and legs and for how long, steps along a wall, how the ground lies under a slide, where a dash goes and whether it began in the air, on which hip they slide, how steeply they swim, how much of them is under water and how deep, whether they came out of it with a leap, how far the wall is, the edge under the hands
    /// Which weapon of the armoury and of which tier: chosen, and in the hand by now, for hands change it out of sight. What burns on it, and how strongly.
    has: [u8; 2],
    only: u8,
    now: [u8; 2],
    glow: [u8; 2],
    heat: f32,
    /// Which of its quick blows this is, which one was asked for next, and when the last began.
    stage: usize,
    next: i32,
    struck: f32,
    /// Where on the haft the left and the right hand lie, and what is left of where they lay before. Where the weapon is, in the space of the figure. How far a whole turn has
    /// gone. Which steps of a stroke are taken. For tests: how far the left palm is from the haft, how far both wrists bend.
    slide: [f32; 4],
    blade: Transform3D,
    whirl: f32,
    trod: [f32; 2],
    check: [f32; 3],
    arc: Vec<Edge>,
    squat: Spring,
    lift: Spring,
    grip: Spring,
    grab: f32,
    fade: f32,
    way: f32, // knees that give, clearance above the ground, second hand on the handle, half life of the old motion, which way a fall or a leap goes
}

/// Actions that move the whole body. All others leave the legs to `walk`.
fn whole(a: i32) -> bool {
    matches!(
        a,
        DODGE
            | DEAD
            | FALL
            | SIT
            | POUND
            | KNEEL
            | CARRIED
            | TUMBLE
            | FLOAT
            | CLIMB
            | SWIM
            | SLIDE
            | VAULT
            | HANG
            | REST
    ) || wall(a)
}
fn wall(a: i32) -> bool {
    matches!(a, WALL_L | WALL_R)
}
/// Leave arms and weapon free: whoever strikes, guards or builds meanwhile goes on sliding or running along the wall.
fn free(a: i32) -> bool {
    a == SLIDE || wall(a)
}
/// A sign to the others. It lies over how one stands or walks, REST apart.
fn mimes(a: i32) -> bool {
    (WAVE..=REST).contains(&a)
}
fn arms(a: i32) -> bool {
    matches!(a, ONLY | LIGHT | HEAVY | BLOCK | WIND | SMITE | AIM | PLACE | USE)
}
/// No ground under them to rest on or to be lifted out of.
fn hung(a: i32) -> bool {
    matches!(a, FALL | CARRIED | TUMBLE | FLOAT | CLIMB | SWIM | VAULT | HANG) || wall(a)
}
/// Something else moves them, so its speed is not theirs.
fn borne(a: i32) -> bool {
    matches!(a, RIDE | CARRIED | FLOAT)
}
/// How feet stand during an action: [how low, how wide, how far the left one is in front].
fn stance(a: i32, weapon: i32) -> [f32; 3] {
    match a {
        SNEAK => [0.12, 0.05, 0.10],
        LIGHT => [0.07, 0.06, 0.17],
        HEAVY => [0.11, 0.07, 0.27],
        SMITE => [0.10, 0.09, 0.16],
        BLOCK => [0.08, 0.06, 0.19],
        MINE => {
            if weapon == PICK {
                [0.11, 0.09, 0.24]
            } else {
                [0.24, 0.12, 0.22]
            }
        }
        STAGGER => [0.09, 0.07, -0.20],
        WIND => [0.08, 0.06, 0.21],
        RIDE => [0.15, 0.11, 0.20],
        AIM => [0.05, 0.05, 0.18],
        CARRY => [0.07, 0.05, 0.10],
        _ => {
            if weapon == 1 {
                [0.035, 0.03, 0.09]
            } else {
                [0.025, 0.012, 0.035]
            }
        }
    }
}
/// Half life of the old motion when an action begins.
fn quick(a: i32) -> f32 {
    match a {
        DODGE | VAULT => 0.028,
        LIGHT => 0.030,
        ONLY => 0.040,
        HEAVY => 0.050,
        SMITE | POUND => 0.045,
        STAGGER => 0.035,
        BLOCK | DEAD | FALL | PLACE | TUMBLE => 0.055,
        SLIDE | WALL_L | WALL_R | HANG => 0.060,
        WIND | AIM | USE => 0.075,
        SNEAK | KNEEL | SIT | REST | CARRY | CLIMB => 0.13,
        CARRIED => 0.10,
        FLOAT | SWIM => 0.16,
        _ => 0.095,
    }
}

/// Everybody has a way of moving: a number from -1 to 1 for each trait, always the same for the same person.
fn habit(f: &Fig, k: u32) -> f32 {
    hash(f.seed.wrapping_mul(31).wrapping_add(k)) * 2.0 - 1.0
}
/// Upper body for walking, running and standing. The arms answer the legs, so they are right at every speed.
fn calm(f: &Fig, r: &mut [[f32; 3]; J]) {
    let (run, l, q) = (f.run.x, f.arm[0].x, f.arm[1].x);
    let go = (f.vel.length() * 0.5).min(1.0);
    let still = 1.0 - go;
    let (t, sd) = (f.life, f.seed as f32 * 1.7);
    let breath = (t * 1.55 + sd).sin();
    let slow = (t * 0.37 + sd).sin();
    let gain = mix(0.75, 1.95, run) * go * (1.0 + 0.18 * habit(f, 1));
    let rear = 0.30 * run;
    let el = mix(mix(0.20, 0.34, go), 1.32, run) * (1.0 + 0.14 * habit(f, 2));
    r[ARML][0] = 0.02 - rear + l * -gain + breath * 0.016 * still;
    r[ARMR][0] = 0.02 - rear + q * -gain - breath * 0.012 * still;
    r[FOREL][0] = el + (-l).max(-0.2) * 0.55 * go;
    r[FORER][0] = el + 0.06 + (-q).max(-0.2) * 0.55 * go;
    let out = 0.09 + 0.03 * breath * still + 0.05 * run + 0.03 * habit(f, 3);
    r[ARML][2] = -out;
    r[ARMR][2] = out;
    r[ARML][1] = -0.10 - 0.28 * run;
    r[ARMR][1] = 0.10 + 0.28 * run;
    let twist = (l - q) * mix(0.16, 0.30, run) * go;
    r[TORSO][1] = twist;
    r[TORSO][0] = -0.015 - 0.045 * habit(f, 4) + breath * 0.014 * mix(1.0, 0.4, go);
    r[TORSO][2] = slow * 0.018 * still;
    r[HEAD][1] = -twist * 0.8 + still * 0.10 * s(0.55, 0.9, (t * 0.19 + sd).sin()) * (t * 0.31 + sd).sin().signum();
    r[HEAD][0] = 0.03 * habit(f, 4) + breath * -0.010;
    if f.tool == 1 {
        r[W1][0] = -0.35;
        r[ARMR][0] = r[ARMR][0] * 0.55 + 0.10;
        r[FORER][0] = mix(0.42, 1.0, run);
        r[ARMR][2] = 0.16;
    } else {
        r[W1][0] = -0.35;
    }
    if matches!(f.tool, 2 | PICK | JAWBONE) {
        r[W2][0] = -0.30;
        r[ARMR][0] = r[ARMR][0] * 0.6 + 0.08;
    }
    if f.tool == LAMP {
        let b = breath * 0.012;
        r[ARMR] = [0.40 + q * -0.15 + b, 0.05, 0.10];
        r[FORER][0] = 1.05;
        r[W2][0] = -1.25;
        r[ARML] = [0.52 + l * -0.10 - b, -0.30, -0.06];
        r[FOREL][0] = 1.35;
        r[HEAD][0] -= 0.10 * still;
    }
    if f.tool == STAKE {
        r[ARMR] = [0.55, 0.0, 0.10];
        r[FORER][0] = 1.0;
        r[W2][0] = -0.9;
        r[ARML] = [0.75, -0.60, 0.0];
        r[FOREL][0] = 1.0;
    }
    if f.tool == TABLETS {
        let b = breath * 0.012;
        r[ARMR] = [0.38 + b, 0.0, 0.12];
        r[FORER][0] = 1.02;
        r[W2] = [0.06, 0.0, 0.0];
        r[ARML] = [0.38 + b, 0.0, -0.12];
        r[FOREL][0] = 1.02;
    } // before the chest, the face stays free
    if f.tool == ARMFUL {
        let b = breath * 0.014;
        r[ARMR] = [0.16 + b, 0.10, 0.10];
        r[FORER][0] = 1.30;
        r[ARML] = [0.16 - b, -0.10, -0.10];
        r[FOREL][0] = 1.30;
    }
}
/// Pose of the action. Angles are [bend, turn, tilt] in the joint's own space. Forward is a negative bend for the torso and a
/// positive one for limbs. Returns how far the hips move with it.
fn upper(f: &Fig, act: i32, r: &mut [[f32; 3]; J]) -> Vector3 {
    let t = f.t;
    let mut off = Vector3::ZERO;
    let b = (f.life * 1.6).sin();
    let dir = if f.combo.is_multiple_of(2) { 1.0 } else { -1.0 };
    match act {
        SNEAK => {
            let (l, q) = (f.arm[0].x, f.arm[1].x);
            let w = (f.life * 1.9).sin();
            r[ARML] = [0.15 - l * 0.5, -0.1, -0.55 - 0.15 * w];
            r[ARMR] = [0.15 - q * 0.5, 0.1, 0.50 - 0.15 * w];
            r[FOREL][0] = 0.65;
            r[FORER][0] = 0.55;
            r[TORSO][1] = (l - q) * 0.45;
            r[TORSO][0] = -0.16;
            r[TORSO][2] = w * 0.05;
            r[HEAD][1] = -(l - q) * 0.35;
            r[HEAD][0] = 0.10;
        }
        LIGHT => {
            let k = s(0.0, 0.050, t);
            let w = s(0.050, 0.135, t);
            let o = s(0.20, 0.40, t);
            r[TORSO] = [
                0.06 * k - 0.30 * w + 0.10 * o,
                (0.62 * k - 1.30 * w + 0.45 * o) * dir,
                0.12 * dir * (k - 1.6 * w + o),
            ];
            r[BODY] = [-0.05 * w, (0.30 * k - 0.72 * w + 0.30 * o) * dir, 0.0];
            r[ARML] = [0.35 * k - 0.95 * w + 0.4 * o, -0.2, -0.30 - 0.55 * w + 0.4 * o];
            r[FOREL][0] = 1.10 - 0.55 * w;
            r[HEAD] = [0.10 * w, -(r[TORSO][1] + r[BODY][1]) * 0.85, 0.0];
            off = fwd(0.0) * (0.20 * w - 0.05 * k) + Vector3::DOWN * (0.05 * w * (1.0 - o));
        }
        HEAVY => {
            let k = s(0.0, 0.26, t);
            let w = s(0.30, 0.385, t);
            let o = s(0.48, 0.70, t);
            r[TORSO] = [0.30 * k - 0.98 * w + 0.35 * o, 0.30 * k - 0.62 * w + 0.2 * o, 0.0];
            r[BODY] = [0.10 * k - 0.28 * w + 0.14 * o, 0.2 * k - 0.4 * w + 0.1 * o, 0.0];
            r[ARML] = [2.35 * k - 1.55 * w, -0.4, 0.0];
            r[FOREL][0] = 1.05 - 0.3 * w;
            r[HEAD] = [-r[TORSO][0] * 0.65, -(r[TORSO][1] + r[BODY][1]) * 0.8, 0.0];
            off = fwd(0.0) * (0.30 * w - 0.12 * k) + Vector3::DOWN * (0.17 * w * (1.0 - o) - 0.05 * k);
        }
        SMITE => {
            let (k, h, e) = (s(0.0, 0.20, t), s(0.22, 0.285, t), s(0.275, 0.36, t));
            let eyes = f.eyes.is_some(); // flat, from behind the right shoulder to the left hip: whoever is told of it a tenth of a second late still sees it coming
            let at = |j: [[f32; 3]; 4]| {
                let mut o = [0.0; 3];
                for i in 0..3 {
                    o[i] = j[0][i] * (1.0 - k) + j[1][i] * (k - h) + j[2][i] * (h - e) + j[3][i] * e;
                }
                o
            }; // held, drawn back, at whoever stands there, and home
            r[TORSO] = at([[0.0; 3], [0.05, -0.75, 0.0], [-0.14, 0.10, 0.0], [-0.24, 0.80, 0.0]]);
            r[BODY] = at([[0.0; 3], [0.0, -0.28, 0.0], [0.0, 0.05, 0.0], [-0.04, 0.35, 0.0]]);
            r[HEAD][1] = -(r[TORSO][1] + r[BODY][1]) * 0.85;
            off = fwd(0.0) * (0.24 * h - 0.06 * (k - h)) + Vector3::DOWN * (0.05 * h);
            if eyes {
                r[ARMR] = at([[0.55, 0.10, 0.08], [0.83, -0.03, 0.34], [0.69, 0.53, 0.78], [0.37, 1.08, 1.23]]);
                r[FORER] = at([[1.30, 0.0, 0.0], [1.04, 0.0, 0.0], [1.01, 0.13, 0.0], [0.98, 0.09, 0.0]]);
                r[W2] = at([[-0.70, 0.0, 0.0], [-0.78, -0.60, -1.01], [-1.37, -0.63, -1.03], [-1.38, -0.64, -1.05]]);
                r[ARML] = [0.55, -0.35, -0.12];
                r[FOREL][0] = 1.25;
            } else {
                r[ARMR] = at([[0.20, 0.0, 0.05], [0.66, -0.13, -0.11], [0.67, 0.04, 0.22], [0.07, 0.21, 0.55]]);
                r[FORER] = at([[0.35, 0.0, 0.0], [1.41, -0.58, 0.0], [0.72, -0.05, 0.0], [1.03, 0.21, 0.0]]);
                r[W2] = at([[-0.30, 0.0, 0.0], [-0.85, -0.50, 0.11], [-1.21, -0.51, -0.92], [-1.06, -0.51, -0.92]]);
                r[ARML] = at([[0.20, 0.0, -0.05], [0.95, -0.30, -0.35], [0.45, -0.10, -0.55], [-0.35, 0.0, -0.75]]);
                r[FOREL][0] = 0.7;
            }
        }
        BLOCK => {
            let j = b * 0.012;
            r[TORSO] = [-0.09 + j, 0.34, 0.0];
            r[ARMR] = [1.25 + j, 0.55, 0.0];
            r[FORER][0] = 0.85;
            r[W1] = [-0.55, 0.0, 0.95];
            r[ARML] = [0.95 - j, -0.35, 0.0];
            r[FOREL][0] = 1.35;
            r[HEAD][1] = -0.30;
        }
        MINE if f.tool == PICK => {
            let k = (t / 0.6).fract();
            let l = s(0.0, 0.50, k) - s(0.56, 0.72, k);
            let hit = (-((k - 0.72) * 16.0).powi(2)).exp();
            let n = (t / 0.6).floor() * 2.4;
            let j = n.sin() * 0.10; // up slowly, down hard, and never twice on the same spot
            r[TORSO] = [-0.36 + 0.30 * l - 0.05 * hit, 0.16 - 0.22 * l + j, 0.0];
            r[BODY][1] = 0.10 * l;
            r[HEAD] = [0.16 - 0.16 * l, -0.10, 0.0];
            r[ARMR] = [mix(0.62, 1.75, l), j, 0.06];
            r[FORER][0] = mix(0.70, 1.45, l) + 0.10 * hit;
            r[W2] = [mix(-0.95, -0.25, l) + 0.16 * hit, 0.0, 0.0];
            r[ARML] = [mix(0.72, 1.62, l), -0.62, 0.0];
            r[FOREL][0] = mix(0.85, 1.30, l);
            if f.eyes.is_some() {
                r[ARMR] = [mix(0.98, 0.80, l), j * 0.6 - 0.10, 0.04];
                r[FORER][0] = mix(0.62, 1.62, l) + 0.10 * hit;
                r[W2][0] = mix(-1.15, -0.62, l) + 0.18 * hit;
                r[ARML] = [mix(0.92, 0.72, l), -0.62, 0.0];
                r[FOREL][0] = mix(0.72, 1.42, l);
            }
            off = fwd(0.0) * (0.05 - 0.07 * l) + Vector3::DOWN * (0.05 - 0.06 * l);
        }
        PLACE => {
            let k = s(0.0, 0.08, t) - s(0.11, 0.34, t);
            r[ARMR][0] += 0.42 * k;
            r[FORER][0] -= 0.62 * k;
            r[W2][0] += 0.12 * k;
            r[ARML][0] -= 0.05 * k;
            r[TORSO][0] -= 0.05 * k;
            r[TORSO][1] += 0.10 * k;
            r[HEAD][1] -= 0.08 * k;
        }
        USE => {
            let k = s(0.0, 0.15, t) - s(0.22, 0.46, t);
            r[ARML] = [
                mix(r[ARML][0], if f.eyes.is_some() { 1.50 } else { 1.32 }, k),
                mix(r[ARML][1], -0.30, k),
                mix(r[ARML][2], 0.0, k),
            ];
            r[FOREL][0] = mix(r[FOREL][0], 0.42, k) + 0.5 * k * (1.0 - k);
            r[TORSO][0] -= 0.08 * k;
            r[TORSO][1] -= 0.16 * k;
            r[HEAD][1] += 0.12 * k;
        }
        MINE if f.eyes.is_none() => {
            let p = (t / 1.2).fract();
            let go = s(0.10, 0.36, p) - s(0.44, 0.62, p);
            let up = if p < 0.10 { 1.0 - s(-0.08, 0.10, p) } else { s(0.42, 0.62, p) * (1.0 - s(0.92, 1.10, p)) };
            let shake = (s(0.58, 0.66, p) - s(0.88, 0.96, p)) * (p * 1.2 * TAU * 4.0).sin(); // drive the pan through the sand, lift it, shake the grains out
            r[TORSO] = [-0.80 - 0.10 * go + 0.34 * up, -0.46 + 0.20 * go - 0.06 * up + shake * 0.05, shake * 0.02];
            r[BODY] = [-0.12, 0.10 * go + shake * 0.02, 0.0];
            r[HEAD] = [0.24 - 0.10 * up, 0.34 - 0.18 * go, 0.0];
            r[ARMR] = [mix(0.42, 0.98, go) + 0.10 * up, 0.50, 0.04 + shake * 0.07];
            r[FORER][0] = mix(0.75, 0.25, go) + 0.45 * up;
            r[W2] = [mix(-0.90, -0.74, go) - 0.10 * up, shake * 0.10, shake * 0.16];
            r[ARML] = [0.95 + 0.2 * go, -0.45, 0.0];
            r[FOREL][0] = 0.5;
            off = Vector3::new(shake * 0.012, -0.05 * go + 0.05 * up, -0.09 * go);
        }
        MINE => {
            let c = t * 5.2;
            let q = c.sin();
            let z = (c - 0.6).sin();
            r[TORSO] = [-0.52 - z * 0.05, q * 0.26, q * 0.05];
            r[BODY][1] = z * 0.09;
            r[HEAD] = [0.14, -q * 0.18, 0.0];
            r[ARMR] = [0.95 + q * 0.20, 0.0, 0.05];
            r[FORER][0] = 0.38 - z * 0.12;
            r[ARML] = [1.05 + q * 0.20, -0.45, 0.0];
            r[FOREL][0] = 0.28 + z * 0.12;
            r[W2][0] = -0.35 + z * 0.14;
            off = Vector3::new(z * 0.02, q * 0.015, 0.0);
        }
        STAGGER => {
            let k = s(0.0, 0.05, t) * (1.0 - s(0.25, 0.95, t));
            let w = (t * 17.0).sin() * (-t * 5.0).exp();
            r[TORSO] = [0.46 * k + w * 0.10, 0.25 * k * dir, w * 0.08];
            r[BODY][0] = 0.12 * k;
            r[HEAD][0] = -0.40 * k - w * 0.12;
            r[ARML] = [0.3 * k, 0.0, -0.95 * k - 0.1];
            r[ARMR] = [0.2 * k, 0.0, 0.95 * k + 0.1];
            r[FOREL][0] = 0.35 + 0.4 * k;
            r[FORER][0] = 0.35 + 0.3 * k;
            off = fwd(0.0) * (-0.13 * k) + Vector3::DOWN * (0.05 * k);
        }
        WIND => {
            let k = s(0.0, 0.38, t);
            let j = (t * 23.0 + f.seed as f32).sin() * 0.010 * s(0.3, 0.6, t);
            r[TORSO] = [0.09 * k, 0.62 * k + j, 0.0];
            r[BODY][1] = 0.20 * k;
            r[ARMR] = [2.3 * k + j, 0.5, 0.0];
            r[FORER][0] = 1.0;
            r[W1][0] = -0.2;
            r[ARML] = [0.65, 0.0, -0.1];
            r[FOREL][0] = 1.1;
            r[HEAD][1] = -0.65 * k;
            off = fwd(0.0) * (-0.07 * k);
        }
        AIM => {
            r[TORSO] = [-0.10 + b * 0.008, -0.55, 0.03];
            r[ARMR] = [0.82 + b * 0.008, 0.58, 0.10];
            r[FORER][0] = 0.82;
            r[ARML] = [1.20, -0.20, 0.0];
            r[FOREL][0] = 0.45;
            r[HEAD] = [0.04, 0.42, -0.10];
            r[W2] = [-1.56, 0.0, -0.10];
        } // side on, the butt at the shoulder, the other hand under the barrel
        // A dash: whole and upright, the chest into the way, one leg driven out ahead of it and the other trailing long, the feet just over the ground. The hips stay
        // facing where they look. Backwards the weight is on the heels, in the air the legs are tucked. It holds, and at its end gives way towards a run.
        DODGE => {
            let (go, side) = (-f.dash.z, f.dash.x);
            let (ahead, back) = (go.max(0.0).powi(2), go.min(0.0).powi(2));
            let (rt, lf) = (side.max(0.0).powi(2), side.min(0.0).powi(2));
            let aside = rt + lf;
            let k = 1.0 - 0.35 * s(0.40, 0.58, t);
            let air = if f.aloft { 1.0 } else { 0.0 };
            let own = if f.eyes.is_some() { 0.5 } else { 1.0 };
            r[BODY] = [(-0.13 * ahead + 0.07 * back) * k, 0.0, (lf - rt) * 0.27 * k];
            r[TORSO] = [
                (-0.35 * ahead + 0.18 * back - 0.08 * aside) * own * k,
                0.14 * (lf - rt) * k,
                (lf - rt) * 0.19 * own * k,
            ];
            r[HEAD] = [(0.38 * ahead - 0.17 * back + 0.07 * aside) * k, -0.12 * (lf - rt) * k, (rt - lf) * 0.38 * k];
            // Ahead the left leg leads, to a side the leg on that side. The other one stays behind.
            let (lead, long, wide) = (0.28 - 0.20 * air, -0.10 - 0.05 * air, 0.88 - 0.22 * air);
            r[LEGL] = [
                (1.16 - 0.45 * air) * ahead + (0.64 - 0.30 * air) * back + long * rt + lead * lf,
                0.0,
                (-0.42 * rt - wide * lf) * k,
            ];
            r[LEGR] = [
                (-0.68 - 0.05 * air) * ahead + (-0.76 + 0.10 * air) * back + lead * rt + long * lf,
                0.0,
                (wide * rt + 0.42 * lf) * k,
            ];
            let (bent, trail) = (-0.45 - 0.35 * air, -0.38 - 0.45 * air);
            r[SHINL][0] = (-0.92 - 0.30 * air) * ahead + (-0.90 + 0.05 * air) * back + trail * rt + bent * lf;
            r[SHINR][0] = (-0.20 - 0.55 * air) * ahead + (-0.32 - 0.50 * air) * back + bent * rt + trail * lf;
            r[14] = [0.20 * ahead + 0.42 * back - 0.25 * air, 0.0, (0.40 * rt + 0.45 * lf) * (1.0 - air)];
            r[15] = [-0.40 * ahead - 0.10 * back - 0.25 * air, 0.0, (-0.45 * rt - 0.40 * lf) * (1.0 - air)];
            for j in [LEGL, LEGR] {
                r[j][0] *= k;
            }
            for j in [SHINL, SHINR, 14, 15] {
                r[j][0] *= k;
            }
            off.y = -(0.135 * ahead + 0.12 * back + 0.13 * aside) * (1.0 - 0.6 * air) * k;
            r[ARML] = [(-0.95 * ahead + 0.45 * back + 0.10 * aside) * k, 0.0, -0.28 - 0.30 * lf - 0.55 * rt];
            r[ARMR] = [(-0.55 * ahead + 0.35 * back + 0.05 * aside) * k, 0.0, 0.30 + 0.45 * lf + 0.15 * rt];
            r[FOREL][0] = 0.35 + 0.35 * back + 0.20 * aside;
            r[FORER][0] = 0.45 + 0.30 * back + 0.20 * aside;
            if f.tool != 0 {
                r[W1][0] = if f.tool == 1 { 0.45 } else { -0.35 };
                r[W1][1] = if f.tool == 1 { -0.45 } else { 0.0 };
                r[W2][0] = -0.5;
                r[ARMR][0] *= 0.55;
                r[ARMR][2] += 0.12;
                r[FORER][0] = 0.75;
            }
        }
        // Down on the left hip and the leg folded under it, the right one stretched ahead with the heel on the ground. The hand behind keeps the balance. Along a slope they
        // lie on the side of the hill, whichever that is, unless what they hold is in that hand.
        SLIDE => {
            let w = (f.life * 5.3).sin() * 0.6 + (f.life * 8.9).sin() * 0.4;
            let steep = f.slant[0].x;
            r[BODY] = [0.50, -0.10, 0.20];
            r[TORSO] = [0.04 + 0.02 * w - steep * 0.45, 0.16, -0.10];
            r[HEAD] = [-0.38 + steep * 0.12, -0.06, -0.08];
            off = Vector3::new(0.0, -0.67 + 0.006 * w, 0.12);
            r[LEGR] = [1.04 + 0.02 * w, 0.0, 0.02];
            r[SHINR][0] = -0.12 - 0.03 * w;
            r[15][0] = -0.12;
            r[LEGL] = [1.12, 0.62, 0.0];
            r[SHINL][0] = -2.05;
            r[14][0] = -0.5;
            r[ARML] = [-0.52 + 0.04 * w, 0.0, -0.42];
            r[FOREL][0] = 0.22;
            r[ARMR] = [0.62 - 0.05 * w, 0.0, 0.42];
            r[FORER][0] = 0.95;
            r[W1] = [-0.45, 0.0, 0.0];
            r[W2][0] = -0.6;
            if f.lying > 0.0 {
                for (a, b) in [(LEGL, LEGR), (SHINL, SHINR), (14, 15), (ARML, ARMR), (FOREL, FORER)] {
                    if f.tool == 0 || !matches!(a, ARML | FOREL) {
                        r.swap(a, b);
                        for j in [a, b] {
                            r[j][1] *= -1.0;
                            r[j][2] *= -1.0;
                        }
                    }
                }
                for j in [BODY, TORSO, HEAD] {
                    r[j][1] *= -1.0;
                    r[j][2] *= -1.0;
                }
            }
            r[TORSO][2] -= f.slant[1].x * 0.5;
            r[HEAD][2] -= f.slant[1].x * 0.35;
        }
        // The feet on the wall and the head away from it. `on_wall` puts them there, the hand on that side goes along the stones.
        WALL_L | WALL_R => {
            let sd = if act == WALL_L { -1.0 } else { 1.0 };
            let (l, q) = (f.arm[0].x, f.arm[1].x);
            let hop = (f.pace * 2.0 * TAU).cos();
            r[BODY] = [-0.12, (q - l) * 0.20, sd * 0.40];
            r[TORSO] = [-0.14, (l - q) * 0.34, sd * 0.03];
            r[HEAD] = [0.12, (q - l) * 0.12, sd * -0.20];
            off = Vector3::new(sd * -0.05, -0.06 + 0.022 * hop, 0.0);
            for (a, b, e, x) in [(ARML, FOREL, -1.0, l), (ARMR, FORER, 1.0, q)] {
                if e == sd {
                    r[a] = [0.55 - x * 0.3, 0.0, e * 0.75];
                    r[b][0] = 0.55;
                } else {
                    r[a] = [-0.10 - x * 1.0, 0.0, e * 0.52];
                    r[b][0] = 1.05;
                }
            }
            if f.tool != 0 {
                r[ARMR] = [0.28 - q * 0.45, 0.0, 0.26];
                r[FORER][0] = 1.0;
            }
            r[LEGL][0] = 0.5;
            r[LEGR][0] = 0.5;
            r[SHINL][0] = -0.8;
            r[SHINR][0] = -0.8;
            r[W1][0] = -0.5;
            r[W2][0] = -0.6;
        }
        // The hands on the edge, knees up to the chest, and down on the far side. `edge` is where it is, so the body goes round the hands.
        VAULT => {
            let e = f.edge.y;
            let tuck = s(1.45, 0.85, e) * s(-0.10, 0.22, e);
            r[BODY] = [-0.12 - 0.42 * tuck, 0.0, 0.0];
            r[TORSO] = [-0.12 - 0.40 * tuck, 0.0, 0.0];
            r[HEAD][0] = 0.16 + 0.40 * tuck;
            off = Vector3::new(0.0, -0.06 + 0.10 * tuck, 0.04);
            r[LEGL] = [0.42 + 1.55 * tuck, 0.0, -0.10 * tuck];
            r[LEGR] = [0.02 + 1.72 * tuck, 0.0, 0.10 * tuck];
            r[SHINL][0] = -0.55 - 1.35 * tuck;
            r[SHINR][0] = -0.35 - 1.55 * tuck;
            r[14][0] = -0.45;
            r[15][0] = -0.55;
            let a = mix(-0.35, 1.0, s(0.15, 0.80, e));
            r[ARML] = [a, 0.0, -0.20];
            r[ARMR] = [a, 0.0, 0.20];
            r[FOREL][0] = 0.45;
            r[FORER][0] = 0.45;
            r[W1][0] = -0.5;
            r[W2][0] = -0.6;
        }
        // The body is a pendulum under the hands: the faster it goes, the further it trails.
        HANG => {
            let sp = flat(f.vel).length();
            let w = (f.life * 2.3).sin();
            let z = (f.life * 1.6 + 0.9).sin();
            let far =
                -(0.10 + 0.62 * s(2.0, 28.0, sp) + 0.05 * w + (f.acc.dot(fwd(f.face.x)) * 0.012).clamp(-0.25, 0.25));
            let tilt = 0.05 * z - (f.face.v * 0.05).clamp(-0.2, 0.2);
            let deep = 1.05;
            off = Vector3::new(
                deep * tilt.sin() * far.cos(),
                CORD / f.size().1 - deep * far.cos() * tilt.cos() - PIVOT[BODY][1],
                -deep * far.sin(),
            );
            r[BODY] = [far, 0.0, tilt];
            r[TORSO] = [0.10 + far * 0.10, 0.05 * z, 0.0];
            r[HEAD][0] = -far * 0.75 - 0.06;
            r[LEGL] = [-0.16 + 0.12 * w, 0.0, -0.05];
            r[LEGR] = [0.34 - 0.10 * w, 0.0, 0.05];
            r[SHINL][0] = -0.38 - 0.10 * z;
            r[SHINR][0] = -0.86 + 0.10 * z;
            r[14][0] = -0.6;
            r[15][0] = -0.55;
            r[ARML] = [2.9, 0.0, 0.12];
            r[ARMR] = [2.9, 0.0, -0.12];
            r[FOREL][0] = 0.15;
            r[FORER][0] = 0.15;
        }
        DEAD if f.way > 0.0 => {
            let a = s(0.0, 0.32, t);
            let b = s(0.24, 0.66, t);
            let b = b * b;
            let kn = a * (1.0 - b);
            let hit = (t - 0.58).max(0.0);
            let jolt = (hit * 26.0).sin() * (-hit * 9.0).exp() * 0.16; // the knees go, they sit down, fold, and the back and then the head hit the sand
            r[BODY] = [1.50 * b - 0.10 * kn, 0.30 * b, 0.0];
            off = Vector3::new(0.0, 0.0, 0.20 * a + 0.42 * b);
            r[LEGL][0] = 1.75 * kn + 0.62 * b;
            r[LEGR] = [1.60 * kn + 0.06 * b, 0.0, 0.14 * b];
            r[SHINL][0] = -2.15 * kn - 1.05 * b;
            r[SHINR][0] = -2.05 * kn - 0.14 * b;
            r[14][0] = 0.45 * kn - 0.15 * b;
            r[15][0] = 0.45 * kn - 0.40 * b;
            r[TORSO] = [-0.62 * kn + jolt * 0.5, 0.22 * b, 0.0];
            r[HEAD] = [-0.55 * a * (1.0 - s(0.55, 0.72, t)) + jolt, 0.55 * b, 0.0];
            r[ARML] = [0.75 * kn + 0.10 * b, 0.0, -0.30 * a - 0.95 * b];
            r[ARMR] = [0.60 * kn - 0.22 * b, 0.0, 0.25 * a + 0.75 * b];
            r[FOREL][0] = 0.55 + 0.35 * b + jolt;
            r[FORER][0] = mix(0.45, 0.08, b) + jolt * 0.5;
            r[W1] = [mix(-0.4, -1.62, b), 0.0, 0.0];
            r[W2][0] = -1.2 * b;
        }
        DEAD => {
            let a = s(0.0, 0.30, t);
            let b = s(0.24, 0.70, t);
            let b = b * b;
            let kn = a * (1.0 - b);
            let hit = (t - 0.62).max(0.0);
            let jolt = (hit * 24.0).sin() * (-hit * 9.0).exp() * 0.12; // down on the knees, over, and flat on the face
            r[BODY] = [-0.10 * kn - 1.50 * b, 0.0, 0.10 * b];
            off = Vector3::new(0.0, 0.0, -0.36 * a - 0.40 * b);
            r[LEGL][0] = 0.10 * kn - 0.04 * b;
            r[LEGR] = [0.30 * kn + 0.35 * b, 0.0, 0.22 * b];
            r[SHINL][0] = -1.55 * kn - 0.10 * b;
            r[SHINR][0] = -1.75 * kn - 0.75 * b;
            r[14][0] = -0.6 * a - 0.7 * b;
            r[15][0] = -0.6 * a - 0.5 * b;
            r[TORSO] = [-0.45 * kn + 0.06 * b + jolt * 0.5, 0.12 * b, 0.0];
            r[HEAD] = [-0.50 * kn + 0.18 * b + jolt, 0.75 * b, 0.0];
            r[ARML] = [0.35 * a + 1.55 * b, -0.25 * b, -0.15 * a - 0.55 * b];
            r[FOREL][0] = 0.40 + 0.95 * b;
            r[ARMR] = [0.25 * kn - 0.12 * b, 0.0, 0.15 * a + 0.32 * b];
            r[FORER][0] = 0.35 * (1.0 - b) + 0.10;
            r[W1] = [mix(-0.4, -1.65, b), 0.0, 0.0];
            r[W2][0] = -1.5 * b;
        }
        RIDE => {
            let g = (f.life * 3.1).sin() * 0.6 + (f.life * 1.7).sin() * 0.4;
            let (sh, tilt) = ((-f.acc.y * 0.006).clamp(-0.10, 0.12), f.lean[1].x);
            off = Vector3::new(g * 0.02, -0.02 + b * 0.012 - sh, 0.02);
            r[BODY][0] = -0.06;
            r[TORSO] = [-0.24 + b * 0.03 - sh * 0.8, 0.0, g * 0.035 - tilt * 1.2]; // both hands on the lines, knees soft, the back takes the rolling
            let pull = f.face.v.clamp(-1.5, 1.5) * 0.16;
            r[ARML] = [0.92 + b * 0.05 + pull, -0.10, -0.16];
            r[ARMR] = [0.92 - b * 0.05 - pull, 0.10, 0.16];
            r[FOREL][0] = 0.72 - b * 0.05 - pull;
            r[FORER][0] = 0.72 + b * 0.05 + pull;
            r[HEAD][0] = 0.20 + sh;
        }
        FALL => {
            let v = f.vel.y;
            let up = s(0.5, 4.5, v);
            let down = s(-0.5, -6.0, v);
            let top = (1.0 - up) * (1.0 - down);
            let far = flat(f.vel).length();
            let long = s(-10.0, -18.0, v) * s(0.2, 0.6, t);
            let sail = s(10.0, 22.0, far) * s(0.10, 0.45, t) * (1.0 - long);
            let w = f.life * 7.5;
            let g = s(2.0, 6.0, far) * f.way; // push off, gather the legs, reach for the ground
            let tuck = 0.55 * top + 0.38 * down + 0.10 * up;
            let (l, q) = (tuck + 0.12 + g * (0.42 - 0.22 * down), tuck - 0.12 - g * (0.42 - 0.22 * down));
            r[LEGL][0] = l + w.sin() * 0.3 * long;
            r[LEGR][0] = q - w.sin() * 0.3 * long;
            let bend = 0.18 * up + 1.10 * top + 0.62 * down;
            r[SHINL][0] = -bend - (-g).max(0.0) * 0.55 - 0.1;
            r[SHINR][0] = -bend - g.max(0.0) * 0.55 - 0.1;
            r[LEGL][2] = -0.05;
            r[LEGR][2] = 0.05;
            let toe = -0.75 * up - 0.40 * top + 0.06 * down;
            r[14][0] = toe;
            r[15][0] = toe - 0.08;
            let open = 0.35 * up + 0.55 * top + 0.80 * down + 0.4 * long;
            r[ARML] = [
                0.75 * up + 0.35 * top + 0.45 * down - g * 0.45 + w.sin() * 0.3 * long,
                0.0,
                -open + w.cos() * 0.25 * long,
            ];
            r[ARMR] = [
                0.65 * up + 0.35 * top + 0.40 * down + g * 0.45 - w.sin() * 0.3 * long,
                0.0,
                open + w.cos() * 0.25 * long,
            ];
            r[FOREL][0] = 0.95 - 0.35 * down;
            r[FORER][0] = 0.85 - 0.30 * down;
            r[TORSO] = [0.02 * up - 0.16 * top - 0.26 * down, g * 0.16, 0.0];
            r[HEAD][0] = 0.10 * up - 0.12 * down;
            r[BODY][0] = -0.45 * s(16.0, 34.0, far);
            if f.tool != 0 {
                r[W1][0] = -0.55;
                r[W2][0] = -0.7;
            }
            // Out of the water like a fish: along its way, legs together, until the leap turns.
            if f.leapt {
                let k = s(0.95, 0.35, t) * s(-6.0, 2.0, v);
                if k > 0.0 {
                    let steep = v.max(0.0).atan2(far.max(0.35));
                    let mut to = |j: usize, p: [f32; 3]| {
                        for i in 0..3 {
                            r[j][i] = mix(r[j][i], p[i], k);
                        }
                    };
                    to(BODY, [(steep - PI * 0.5) * 0.85, 0.0, 0.0]);
                    to(TORSO, [0.16, 0.0, 0.0]);
                    to(HEAD, [0.35, 0.0, 0.0]);
                    to(ARML, [-0.25, 0.0, -0.22]);
                    to(ARMR, [-0.25, 0.0, 0.22]);
                    to(FOREL, [0.2, 0.0, 0.0]);
                    to(FORER, [0.2, 0.0, 0.0]);
                    to(LEGL, [-0.10, 0.0, -0.05]);
                    to(LEGR, [0.02, 0.0, 0.05]);
                    to(SHINL, [-0.30, 0.0, 0.0]);
                    to(SHINR, [-0.18, 0.0, 0.0]);
                    to(14, [-1.0, 0.0, 0.0]);
                    to(15, [-1.0, 0.0, 0.0]);
                }
            }
            // Fast and far: no more kicking, the body lies on the wind. One knee drawn up, the other leg trails, arms swept back like wings.
            if sail > 0.0 {
                let (y, z) = ((f.life * 2.1).sin(), (f.life * 1.4 + 1.0).sin());
                let (a, b, c, d) = if f.way > 0.0 { (LEGL, SHINL, LEGR, SHINR) } else { (LEGR, SHINR, LEGL, SHINL) };
                let mut to = |j: usize, p: [f32; 3]| {
                    for i in 0..3 {
                        r[j][i] = mix(r[j][i], p[i], sail);
                    }
                };
                let e = if a == LEGL { -1.0 } else { 1.0 };
                to(a, [0.98 + 0.05 * y - 0.25 * down, 0.0, e * 0.06]);
                to(b, [-1.32 + 0.45 * down, 0.0, 0.0]);
                to(c, [-0.22 + 0.04 * z + 0.30 * down, 0.0, e * -0.06]);
                to(d, [-0.42 - 0.05 * y, 0.0, 0.0]);
                to(ARML, [-0.42 + 0.5 * down + 0.05 * z, 0.0, -0.82 - 0.06 * y]);
                to(ARMR, [-0.42 + 0.5 * down - 0.05 * z, 0.0, 0.82 - 0.06 * y]);
                to(FOREL, [0.38, 0.0, 0.0]);
                to(FORER, [0.38 + 0.25 * (f.tool != 0) as i32 as f32, 0.0, 0.0]);
                to(TORSO, [-0.16, 0.05 * z, 0.03 * y]);
                to(HEAD, [0.20, 0.0, 0.0]);
            }
        }
        // Hand over hand, as far as they rise and no further. The hand goes up on the side whose knee is stretched.
        CLIMB => {
            let k = (f.rung * TAU / 0.8).sin();
            r[ARML] = [2.05 + 0.42 * k, 0.0, -0.10];
            r[ARMR] = [2.05 - 0.42 * k, 0.0, 0.10];
            r[FOREL][0] = 0.72 - 0.42 * k;
            r[FORER][0] = 0.72 + 0.42 * k;
            r[LEGL][0] = 0.72 - 0.50 * k;
            r[LEGR][0] = 0.72 + 0.50 * k;
            r[SHINL][0] = -1.05 + 0.62 * k;
            r[SHINR][0] = -1.05 - 0.62 * k;
            r[14][0] = 0.25;
            r[15][0] = 0.25;
            r[TORSO] = [-0.10, 0.0, 0.05 * k];
            r[HEAD][0] = 0.22;
            off = Vector3::new(0.03 * k, 0.04, 0.0);
            if f.eyes.is_some() {
                r[ARML] = [1.35 + 0.24 * k, -0.18, 0.0];
                r[ARMR] = [1.35 - 0.24 * k, 0.18, 0.0];
                r[FOREL][0] = 1.10 - 0.10 * k;
                r[FORER][0] = 1.10 + 0.10 * k;
            }
        } // lower and further ahead through one's own eyes, or the hands would be above the picture
        SIT | POUND => {
            off.y = -0.5;
            r[LEGL][0] = 1.45;
            r[LEGR][0] = 1.45;
            r[SHINL][0] = -1.3;
            r[SHINR][0] = -1.3;
            r[ARML][0] = 0.8;
            r[ARMR][0] = 0.8;
            r[FOREL][0] = 0.6;
            r[FORER][0] = 0.6;
            r[TORSO][0] = b * 0.02;
            if f.anim == POUND {
                let k = s(0.0, 0.10, t);
                let h = s(0.10, 0.17, t);
                let o = s(0.24, 0.50, t);
                let (k, h) = (k * (1.0 - h), h * (1.0 - o));
                r[TORSO] = [0.06 * k - 0.22 * h, 0.55 * h - 0.50 * k, 0.0];
                r[HEAD][1] = -(r[TORSO][1]) * 0.8;
                r[ARMR] = [0.8 - 0.55 * k + 0.95 * h, 0.0, 0.10 + 0.35 * k];
                r[FORER][0] = 0.6 + 1.30 * k - 0.50 * h;
            }
        }
        KNEEL => {
            off.y = -0.47;
            r[LEGL][0] = 0.12;
            r[SHINL][0] = -1.72;
            r[14][0] = -0.2;
            r[LEGR][0] = 1.45;
            r[SHINR][0] = -1.45;
            r[15][0] = 0.0;
            r[TORSO][0] = -0.33 + b * 0.015;
            r[HEAD][0] = -0.35;
            r[ARML] = [1.0, -0.5, 0.0];
            r[ARMR] = [1.0, 0.5, 0.0];
            r[FOREL][0] = 1.2;
            r[FORER][0] = 1.2;
            if f.tool == STAKE {
                let k = s(0.10, 0.34, t);
                let p = s(0.40, 0.60, t);
                let w = (t * 34.0).sin() * 0.02 * p;
                let p = if f.eyes.is_some() { p * 0.62 } else { p };
                r[TORSO][0] = -0.30 - 0.22 * p;
                r[ARMR] = [mix(0.9, 1.45, k) - 0.55 * p, 0.10 + w, 0.0];
                r[FORER][0] = mix(1.0, 0.75, k) - 0.35 * p;
                r[W2][0] = mix(-0.9, -0.61, k) + 0.85 * p;
                r[ARML] = [mix(0.9, 1.45, k) - 0.55 * p, -0.62, 0.0];
                r[FOREL][0] = mix(1.0, 0.75, k) - 0.35 * p;
            }
        }
        CARRY => {
            r[TORSO][0] = -0.10 + b * 0.012;
            r[TORSO][1] *= 0.5;
            r[TORSO][2] -= 0.06;
            r[HEAD][2] = -0.10;
            r[ARML] = [-0.15 + b * 0.012, -0.94, -0.98];
            r[FOREL] = [1.74, 0.0, 0.0];
        } // one arm round their knees, the back against the weight
        CARRIED => {
            let k = s(0.0, 0.05, t) - s(0.10, 0.35, t);
            let w = (f.life * 3.1).sin() * 0.12;
            off.y = -0.92;
            r[BODY] = [-1.80, 0.0, 0.12 * k * dir];
            r[TORSO] = [-0.55 + b * 0.02 + 0.20 * k, 0.0, 0.0];
            r[HEAD][0] = -0.10 + 0.30 * k; // folded over a shoulder, and kicking. The fold is shared by hips and waist: all in the waist tears the cloth open
            r[ARML] = [2.45 + w, 0.0, -0.12];
            r[ARMR] = [2.45 - w * 0.7, 0.0, 0.12];
            r[FOREL][0] = 0.18;
            r[FORER][0] = 0.18;
            for (j, h) in [(LEGL, SHINL), (LEGR, SHINR)] {
                r[j][0] = 1.35;
                r[h][0] = -0.06 - 1.10 * k;
            }
        }
        TUMBLE => {
            let w = (t * 11.0).sin();
            let z = (t * 11.0 + 1.7).sin();
            r[BODY] = [-t * 6.5, (t * 2.1).sin() * 0.5, 0.0];
            r[TORSO][0] = -0.12;
            r[ARML] = [0.35 * z, 0.0, -1.5 + 0.35 * w];
            r[ARMR] = [-0.35 * w, 0.0, 1.5 + 0.35 * z];
            r[FOREL][0] = 0.35;
            r[FORER][0] = 0.35;
            let q = 0.5 + 0.5 * (t * 7.0 * dir).sin();
            r[LEGL] = [mix(-0.2, 0.5, q), 0.0, -0.33];
            r[LEGR] = [mix(0.5, -0.2, q), 0.0, 0.33];
            r[SHINL][0] = -0.35 - 0.5 * (1.0 - q);
            r[SHINR][0] = -0.35 - 0.5 * q;
            r[14][0] = -0.4;
            r[15][0] = -0.4;
        }
        FLOAT => {
            let w = (f.life * 0.9).sin() * 0.12;
            off.y = -0.86 + b * 0.02;
            r[BODY] = [1.50, 0.0, b * 0.02];
            r[TORSO] = [0.04, 0.0, 0.0];
            r[HEAD][0] = -0.10;
            r[ARML] = [0.0, 0.0, -1.15 + w];
            r[ARMR] = [0.0, 0.0, 1.15 + w];
            r[FOREL][0] = 0.12;
            r[FORER][0] = 0.12;
            r[LEGL] = [0.04 + w * 0.3, 0.0, -0.16];
            r[LEGR] = [0.04 - w * 0.3, 0.0, 0.16];
            r[SHINL][0] = -0.10;
            r[SHINR][0] = -0.10;
        }
        // Breast stroke, face over the water: the hands go out ahead, sweep wide and gather under the chest, then the legs snap shut and drive on. Whoever stays where they are treads water, upright.
        // Under it the body lies along its way, head first, and hangs from the neck, so that the eyes stay where they are however steep it goes. Very fast it only glides, arms at the sides.
        SWIM => {
            let sp = f.vel.length();
            let go = s(0.3, 1.8, sp);
            let p = f.pace;
            let pull = s(0.0, 0.34, p) - s(0.46, 0.66, p);
            let bent = s(0.28, 0.50, p) - s(0.60, 0.74, p);
            let kick = s(0.60, 0.74, p) - s(0.76, 0.96, p);
            let rise = (p * TAU - 1.6).sin();
            let (d, steep) = (f.under, f.dive.x);
            let glide = d * s(5.8, 8.0, sp);
            r[BODY] = [mix(mix(-0.42, -1.05, go), mix(-0.75, steep - PI * 0.5 + 0.05, go), d), 0.0, b * 0.03];
            r[TORSO] = [mix(mix(0.06, 0.20, go), 0.02, d) + 0.12 * pull * (1.0 - glide), 0.0, 0.0];
            r[HEAD][0] = mix(mix(0.26, 0.74, go), 0.40, d) - 0.08 * pull;
            off = Vector3::new(0.0, mix(-0.10, -0.06, go) + 0.035 * rise, mix(0.05, 0.30, go));
            if d > 0.0 {
                let x = |a: f32| Basis::from_axis_angle(Vector3::RIGHT, a);
                let neck = |a: f32, b: f32| x(a) * (Vector3::new(0.0, 0.10, 0.0) + x(b) * Vector3::new(0.0, 0.53, 0.0));
                let above = off + neck(mix(-0.42, -1.05, go), mix(0.06, 0.20, go));
                off = above.lerp(Vector3::new(0.0, 1.32 + 0.012 * rise - PIVOT[BODY][1], -0.22), d)
                    - neck(r[BODY][0], r[TORSO][0]);
            }
            let (up, wide, fore) = (
                mix(mix(1.05, 2.45, go), mix(0.85, 1.35, go), pull) + 0.35 * d * go * (1.0 - pull),
                mix(0.30, 0.12, go) + 0.95 * s(0.0, 0.22, p) * (1.0 - s(0.34, 0.54, p)),
                mix(0.55, 0.12, go) + 1.35 * (s(0.24, 0.42, p) - s(0.50, 0.68, p)),
            );
            let (up, wide, fore) = (mix(up, -0.12, glide), mix(wide, 0.10, glide), mix(fore, 0.14, glide));
            r[ARML] = [up, 0.0, -wide];
            r[ARMR] = [up, 0.0, wide];
            r[FOREL][0] = fore;
            r[FORER][0] = fore;
            let (hip, knee, out) = (0.06 + 0.95 * bent, -0.12 - 1.65 * bent, 0.08 + 0.34 * bent + 0.42 * kick);
            let w = (f.life * 9.0).sin();
            let leg = |sd: f32| [mix(hip, 0.02 + 0.16 * w * sd, glide), 0.0, sd * mix(out, 0.04, glide)];
            r[LEGL] = leg(-1.0);
            r[LEGR] = leg(1.0);
            r[SHINL][0] = mix(knee, -0.16 - 0.10 * w, glide);
            r[SHINR][0] = mix(knee, -0.16 + 0.10 * w, glide);
            let toe = mix(-0.9 * (1.0 - bent) - 0.1, -1.1, glide);
            r[14][0] = toe;
            r[15][0] = toe;
        }
        WAVE..=REST => off = mime(f, act, r),
        _ => {}
    }
    off
}

/// Shoulder and elbow for an upper arm that points along `up` and a forearm along `fore`, both in the space of the chest, with the palm towards `palm`. sd: -1 left, 1 right.
fn limb(up: Vector3, fore: Vector3, palm: Vector3, sd: f32) -> (Basis, Basis) {
    let (u, v) = (up.normalized(), fore.normalized());
    let bend = v - u * v.dot(u);
    let p = if bend.length() > 0.02 {
        bend.normalized()
    } else {
        let q = Vector3::FORWARD - u * u.dot(Vector3::FORWARD);
        if q.length() > 0.02 {
            q.normalized()
        } else {
            Vector3::UP
        }
    };
    let shoulder = Basis::from_cols(u.cross(p), -u, -p);
    let elbow = Basis::from_axis_angle(Vector3::RIGHT, u.dot(v).clamp(-1.0, 1.0).acos());
    let m = (shoulder * elbow).transposed() * palm;
    let twist = if sd > 0.0 { m.z.atan2(-m.x) } else { (-m.z).atan2(m.x) };
    (shoulder, elbow * Basis::from_axis_angle(Vector3::UP, twist.clamp(-2.0, 2.0)))
}
fn angles(b: Basis) -> [f32; 3] {
    let e = b.get_euler_with(EulerOrder::YXZ);
    [e.x, e.y, e.z]
}
/// `k` of the way from the angles a joint has to another turn.
fn toward(r: &mut [f32; 3], to: Basis, k: f32) {
    *r = angles(Basis::from_quaternion(
        turn(*r).get_quaternion().slerp(to.orthonormalized().get_quaternion(), k.clamp(0.0, 1.0)),
    ));
}
/// An arm on its way from hanging down, past `mid`, to `end`. Each a direction of the upper arm and one of the forearm, x out to its own side.
fn raise(r: &mut [[f32; 3]; J], sd: f32, mid: [Vector3; 2], end: [Vector3; 2], palm: Vector3, k: f32) {
    let out = |v: Vector3| Vector3::new(v.x * sd, v.y, v.z);
    let way = |a: Vector3, b: Vector3, c: Vector3| {
        out(a * ((1.0 - k) * (1.0 - k)) + b * (2.0 * k * (1.0 - k)) + c * (k * k)).normalized()
    };
    let (a, b) = limb(
        way(Vector3::new(0.1, -1.0, 0.0), mid[0], end[0]),
        way(Vector3::new(0.05, -1.0, -0.2), mid[1], end[1]),
        out(palm),
        sd,
    );
    let (u, l) = if sd < 0.0 { (ARML, FOREL) } else { (ARMR, FORER) };
    let w = s(0.0, 0.35, k);
    toward(&mut r[u], a, w);
    toward(&mut r[l], b, w);
}
/// Once up and down again, smoothly, from `a` to `b`.
fn swell(a: f32, b: f32, t: f32) -> f32 {
    if t <= a || t >= b {
        0.0
    } else {
        let q = ((t - a) / (b - a) * PI).sin();
        q * q
    }
}
/// The signs of the wheel, over the calm pose in `r`. Each begins and ends in it, with a little the other way first and something that follows late.
fn mime(f: &Fig, act: i32, r: &mut [[f32; 3]; J]) -> Vector3 {
    let (t, mut off, own) = (f.t, Vector3::ZERO, f.eyes.is_some());
    let end = LASTS[(act - WAVE) as usize];
    let v = Vector3::new;
    let held = |a: f32, b: f32, t: f32| s(a, b, t) * (1.0 - s(end - 0.45, end - 0.05, t));
    match act {
        // The right hand up beside the head, the forearm swings three times. The head leans to it, the chest a little away.
        WAVE => {
            let k = held(0.10, 0.48, t);
            let w = swell(0.0, 0.22, t);
            let go = s(0.42, 0.55, t) * (1.0 - s(1.38, 1.55, t));
            let sw = ((t - 0.45) * TAU * 3.0 / 1.05).sin() * go;
            r[ARMR][0] -= 0.22 * w;
            r[TORSO][0] -= 0.04 * w;
            if own {
                raise(
                    r,
                    1.0,
                    [v(0.3, -0.7, -0.65), v(0.1, 0.2, -1.0)],
                    [v(0.24, -0.28, -0.93), v(sw * 0.44 + 0.02, 0.85, -0.5)],
                    v(0.0, 0.0, -1.0),
                    k,
                );
            } else {
                raise(
                    r,
                    1.0,
                    [v(0.35, -0.7, -0.65), v(0.4, 0.1, -0.9)],
                    [v(0.46, 0.04, -0.89), v(sw * 0.66 + 0.24, 0.95, -0.12)],
                    v(0.0, 0.0, -1.0),
                    k,
                );
            }
            r[TORSO][1] += 0.10 * k;
            r[TORSO][2] += 0.05 * k + sw * 0.025;
            r[HEAD][2] -= 0.13 * k + sw * 0.02;
            r[HEAD][1] -= 0.08 * k;
            off.x = -0.015 * k;
        }
        // Two clear nods, the chin up first and the chest going a moment after the head.
        NOD => {
            let head = |t: f32| {
                0.16 * swell(0.0, 0.26, t) - 0.62 * swell(0.16, 0.66, t) - 0.50 * swell(0.62, 1.12, t)
                    + 0.05 * swell(1.10, 1.36, t)
            };
            r[HEAD][0] += head(t);
            r[TORSO][0] += head(t - 0.07) * 0.28;
            r[BODY][0] += head(t - 0.12) * 0.06;
            off.y = 0.02 * head(t - 0.1);
            r[ARML][0] -= head(t - 0.14) * 0.12;
            r[ARMR][0] -= head(t - 0.14) * 0.12;
        }
        // From the hips, deep, an arm across the belly and the other a little back. The head follows, held a moment.
        BOW => {
            let k = held(0.12, 0.70, t);
            let late = s(0.28, 0.90, t) * (1.0 - s(end - 0.40, end - 0.02, t));
            let w = swell(0.0, 0.24, t);
            r[TORSO][0] += 0.09 * w - 0.70 * k;
            r[BODY][0] += 0.03 * w - 0.36 * k;
            r[HEAD][0] += -0.22 * late + 0.10 * swell(end - 0.5, end - 0.05, t);
            off = v(0.0, -0.035 * k, 0.13 * k);
            raise(
                r,
                1.0,
                [v(0.45, -0.9, -0.15), v(-0.2, -0.6, -0.8)],
                [v(0.28, -0.95, -0.12), v(-0.92, -0.12, -0.38)],
                v(0.0, 0.0, 1.0),
                k,
            );
            toward(&mut r[ARML], turn([0.62, 0.0, -0.36]), late);
            toward(&mut r[FOREL], turn([0.20, 0.0, 0.0]), late);
            r[TORSO][1] += 0.06 * k;
        }
        // Down a little, and then both fists up, with two bounces of the knees and the head thrown back.
        CHEER => {
            let k = held(0.16, 0.50, t);
            let w = swell(0.0, 0.34, t);
            let hop = swell(0.52, 0.94, t) + swell(0.94, 1.36, t);
            off.y = -0.11 * w - 0.085 * hop + 0.015 * k * (1.0 - hop);
            r[TORSO][0] += -0.16 * w + 0.11 * k - 0.07 * hop;
            r[HEAD][0] += -0.08 * w + 0.24 * k - 0.10 * hop;
            for sd in [-1.0f32, 1.0] {
                let (a, b) = if sd < 0.0 { (ARML, FOREL) } else { (ARMR, FORER) };
                r[a][0] -= 0.45 * w;
                r[b][0] += 0.55 * w;
                let pump = (swell(0.55, 0.98, t - 0.03 * sd) + swell(0.97, 1.40, t - 0.03 * sd)).min(1.0);
                if own {
                    raise(
                        r,
                        sd,
                        [v(0.3, -0.3, -0.9), v(0.0, 0.7, -0.7)],
                        [v(0.34, -0.12 - 0.26 * pump, -0.93), v(0.02, 0.80, -0.62)],
                        v(0.0, 0.0, -1.0),
                        k,
                    );
                } else {
                    raise(
                        r,
                        sd,
                        [v(0.2, -0.2, -0.96), v(0.1, 0.8, -0.6)],
                        [v(0.24, 0.72 - 0.60 * pump, -0.66), v(0.30 - 0.12 * pump, 1.0, -0.08 - 0.20 * pump)],
                        v(0.0, 0.0, -1.0),
                        k,
                    );
                }
            }
        }
        // The arm ahead with the palm up, and the forearm draws in twice. The chest turns with it and the head says come.
        CALL => {
            let k = held(0.06, 0.45, t);
            let draw = swell(0.45, 0.93, t) + swell(0.93, 1.41, t);
            let c = draw.min(1.0);
            let fore = v(0.04, 0.02, -1.0).lerp(v(-0.22, 1.0, 0.12), c);
            let palm = v(0.0, 1.0 - 0.8 * c, c);
            if own {
                raise(
                    r,
                    1.0,
                    [v(0.3, -0.75, -0.6), v(0.0, -0.1, -1.0)],
                    [v(0.16, -0.34, -0.93), v(0.0, 0.2, -1.0).lerp(v(-0.14, 1.0, -0.6), c)],
                    palm,
                    k,
                );
            } else {
                raise(
                    r,
                    1.0,
                    [v(0.3, -0.85, -0.4), v(0.1, -0.4, -0.9)],
                    [v(0.16, -0.50 - 0.32 * c, -0.85 + 0.40 * c), fore],
                    palm,
                    k,
                );
            }
            r[TORSO][1] += 0.20 * k - 0.10 * c;
            r[TORSO][0] += -0.07 * k + 0.08 * c;
            r[HEAD][1] -= 0.14 * k - 0.06 * c;
            r[HEAD][0] -= 0.16 * swell(0.55, 1.0, t) + 0.14 * swell(1.02, 1.48, t);
        }
        // Down to sit cross-legged, as the crowd does it (`bake`), the back leaning into it, and stays.
        _ => {
            let k = s(0.0, 0.9, t);
            let lean = swell(0.0, 1.05, t);
            let b = (f.life * 1.6).sin();
            let about = |a: f32| Basis::from_axis_angle(Vector3::UP, a);
            toward(&mut r[BODY], turn([0.10, 0.0, 0.0]), k);
            toward(&mut r[TORSO], turn([-0.22 + 0.012 * b, 0.0, 0.0]), k);
            toward(&mut r[HEAD], turn([0.06, 0.0, 0.0]), k);
            r[TORSO][0] -= 0.34 * lean;
            r[HEAD][0] += 0.14 * lean;
            for (j, sd) in [(LEGL, 1.0f32), (LEGR, -1.0)] {
                toward(&mut r[j], turn([1.42, 0.75 * sd, 0.0]) * about(1.42 * sd), s(0.0, 0.75, t));
            }
            for j in [SHINL, SHINR] {
                toward(&mut r[j], turn([-2.15, 0.0, 0.0]), s(0.0, 0.7, t));
            }
            for j in [14, 15] {
                toward(&mut r[j], turn([-0.5, 0.0, 0.0]), k);
            }
            // The hands come to rest in the lap.
            for sd in [-1.0f32, 1.0] {
                let (a, b_) = if sd < 0.0 { (ARML, FOREL) } else { (ARMR, FORER) };
                let (up, fore) = limb(v(0.12 * sd, -0.95, -0.22), v(-0.55 * sd, -0.34, -0.76), v(0.0, 1.0, 0.0), sd);
                toward(&mut r[a], up, k);
                toward(&mut r[b_], fore, k);
                r[a][0] += 0.45 * lean;
            }
            // The seat goes down as far as the folding legs let it, so the soles stay on the ground.
            let far = |l: usize, k: usize, f: usize| {
                let (a, b) = (turn(r[l]), v3(PIVOT[k]) - v3(PIVOT[l]));
                let c = a * turn(r[k]);
                -(a * b + c * (v3(PIVOT[f]) - v3(PIVOT[k]))).y
            };
            let stand = PIVOT[LEGL][1] - PIVOT[14][1];
            let rise = stand - far(LEGL, SHINL, 14).max(far(LEGR, SHINR, 15));
            off = v(0.0, -rise.clamp(0.0, 0.775), 0.05 * lean);
        }
    }
    off
}

type Ground<'a> = &'a dyn Fn(f32, f32) -> f32;

impl Fig {
    fn new(model: u8, scale: f32, seed: u32, wears: [u8; WORN]) -> Self {
        let z = Spring::default();
        Self {
            model,
            alive: true,
            fresh: true,
            pos: Vector3::ZERO,
            yaw: 0.0,
            look: 0.0,
            anim: 0,
            was: 0,
            weapon: 1,
            speed: 0.0,
            eye: 0.0,
            cols: [0.0; 3],
            scale,
            hand: Transform3D::IDENTITY,
            t: 0.0,
            life: hash(seed) * 40.0,
            combo: 0,
            seed,
            last: Vector3::ZERO,
            vel: Vector3::ZERO,
            acc: Vector3::ZERO,
            face: z,
            phase: 0.0,
            going: false,
            foot: [Foot::default(); 2],
            steps: 0,
            ik: 1.0,
            hip: z,
            side: 1.0,
            head: z,
            nod: z,
            run: z,
            lag: z,
            over: z,
            drop: z,
            lean: [z; 2],
            arm: [z; 2],
            off: [z; 3],
            step_y: z,
            cape: [z; 2],
            blend: [Blend::NEW; J],
            flash: 0.0,
            fell: 0.0,
            out: [Transform3D::IDENTITY; J],
            eyes: None,
            hold: z,
            sway: [z; 2],
            tool: 1,
            stow: 0.0,
            swing: [z; 3],
            jolt: [z; 2],
            rung: 0.0,
            low: 0,
            since: 0.0,
            pace: 0.0,
            slant: [z; 2],
            dash: Vector3::FORWARD,
            lying: -1.0,
            dive: z,
            under: 0.0,
            deep: 0.0,
            leapt: false,
            aloft: false,
            gap: 0.0,
            beside: [Spring { x: BESIDE, v: 0.0 }; 2],
            edge: Vector3::ZERO,
            high: 0.0,
            held: [Basis::IDENTITY; J],
            fists: [Transform3D::IDENTITY; 2],
            wears,
            guise: 0,
            tall: 1.0,
            broad: 1.0,
            only: 0,
            has: [0; 2],
            now: [0; 2],
            glow: [0; 2],
            heat: 0.0,
            stage: 0,
            next: -1,
            struck: -9.0,
            slide: [0.0; 4],
            blade: Transform3D::IDENTITY,
            whirl: 0.0,
            trod: [-1.0; 2],
            check: [0.0; 3],
            arc: Vec::new(),
            squat: z,
            lift: z,
            grip: z,
            grab: 0.0,
            fade: 0.05,
            way: 1.0,
        }
    }
    /// Forgets all motion and stands up again where it is.
    fn reset(&mut self) {
        let z = Spring::default();
        self.fresh = true;
        self.phase = 0.0;
        self.going = false;
        self.hip = z;
        self.head = z;
        self.nod = z;
        self.run = z;
        self.lag = z;
        self.over = z;
        self.drop = z;
        self.lean = [z; 2];
        self.arm = [z; 2];
        self.off = [z; 3];
        self.cape = [z; 2];
        self.swing = [z; 3];
        self.jolt = [z; 2];
        self.tool = self.weapon;
        self.now = self.has;
        self.whirl = 0.0;
        self.stow = 0.0;
        self.blend = [Blend::NEW; J];
        self.fell = 0.0;
        self.side = 1.0;
        self.squat = z;
        self.lift = z;
        self.grip = z;
        self.slant = [z; 2];
        self.foot = [Foot { t: 1.0, ..Foot::default() }; 2];
    }
    /// Puts both feet under the body, for someone who just appeared.
    fn stand(&mut self) {
        self.last = self.pos;
        self.vel = Vector3::ZERO;
        self.acc = Vector3::ZERO;
        self.face = Spring { x: self.yaw, v: 0.0 };
        self.step_y = Spring::default();
        self.fresh = false;
        self.tool = self.weapon;
        self.now = self.has;
        self.whirl = 0.0;
        self.stow = 0.0;
        self.ik = if whole(self.anim) { 0.0 } else { 1.0 };
        for i in 0..2 {
            self.foot[i] = Foot {
                t: 1.0,
                yaw: self.yaw,
                at: self.rest(i, 0.0),
                floor: self.pos.y,
                y: Spring { x: self.pos.y, v: 0.0 },
                ..Foot::default()
            };
        }
    }
    /// Where a foot belongs when nobody is walking.
    fn rest(&self, i: usize, move_: f32) -> Vector3 {
        let [_, wide, ahead] = self.stance();
        let sd = if i == 0 { -1.0 } else { 1.0 };
        let c = self.scale;
        let x = (mix(0.10 + wide, 0.075, self.run.x)) * sd * c;
        let z = ahead * -sd * c * (1.0 - move_);
        self.pos + right(self.face.x) * x + fwd(self.face.x) * z
    }
    /// The weapon of the armoury in their hands.
    fn armed(&self) -> Option<&'static Arm> {
        if self.tool == 1 && self.now[0] > 0 {
            Some(&ARMS[self.now[0] as usize - 1])
        } else {
            None
        }
    }
    fn stroke(&self) -> Option<&'static Stroke> {
        let a = self.armed()?;
        match self.anim {
            LIGHT => Some(if self.stage < 3 {
                &a.blows[self.stage]
            } else {
                &a.more[(self.stage - 3).min(a.more.len() - 1)]
            }),
            HEAVY => Some(&a.blows[arms::HEAVY]),
            ONLY => Some(&a.blows[arms::ONLY]),
            _ => None,
        }
    }
    fn stance(&self) -> [f32; 3] {
        match self.armed() {
            Some(_) if matches!(self.anim, LIGHT | HEAVY | ONLY) => [0.03, 0.05, 0.16],
            Some(a) if matches!(self.anim, 0 | PLACE | USE) => a.stance,
            _ => stance(self.anim, self.weapon),
        }
    }
    /// How the weapon is held at this moment, in the space of the chest or of the view. None: the arms are posed by their angles, as with any other tool.
    fn held_so(&self, r: &[[f32; 3]; J], off: Vector3) -> Option<Hold> {
        let a = self.armed()?;
        let (t, view, u) = (self.t, self.eyes.is_some(), self.run.x.clamp(0.0, 1.0));
        if let Some(st) = self.stroke() {
            let mut h = st.hold(t, view);
            // Through one's own eyes a blow is lifted into the picture, but not at its two ends, where it has to meet the weapon at rest.
            if view {
                let end = st.view[st.view.len() - 1][0];
                h.at += Vector3::new(0.0, 0.05, -0.04) * (s(0.0, 0.06, t) * (1.0 - s(end - 0.14, end, t)));
            }
            if view || st.chest {
                return Some(h);
            }
            // Drawn from the ground between the feet: into the chest, wherever this blow has turned and bent it.
            let (qb, qt) = (turn(r[BODY]), turn(r[TORSO]));
            let (pb, pt) = (v3(PIVOT[BODY]), v3(PIVOT[TORSO]));
            let hips = pb + off - Vector3::UP * self.stance()[0];
            let q = (qb * qt).transposed();
            h.at = pt + qt.transposed() * (qb.transposed() * (h.at - hips) + pb - pt);
            h.tip = q * h.tip;
            h.edge = q * h.edge;
            return Some(h);
        }
        match self.anim {
            BLOCK => return Some(if view { Hold::of(&a.guard_view) } else { Hold::of(&arms::curve(&a.guard, t)) }),
            WIND if !view => return Some(Hold::of(&arms::curve(&a.wind, t))),
            _ => {}
        }
        if !(a.two || a.carried || view)
            || matches!(self.anim, DEAD | CARRY | CARRIED | TUMBLE | FLOAT | CLIMB | VAULT | HANG)
            || self.anim == SWIM && !view
        {
            return None;
        } // through one's own eyes a swimmer keeps the weapon still, or it flails across the picture
        let br = (self.life * 1.55).sin();
        let mut h = if view {
            Hold::mix(&a.view[0], &a.view[1], if matches!(self.anim, DODGE | STAGGER) { 1.0 } else { u })
        } else {
            match self.anim {
                DODGE => Hold::of(&a.dash),
                STAGGER => Hold::of(&arms::curve(&a.stagger, t)),
                SNEAK => Hold::of(&a.sneak),
                SLIDE if a.carried => Hold::of(&a.sneak),
                _ => Hold::mix(&a.stand, &a.run, u),
            }
        };
        if !matches!(self.anim, DODGE | STAGGER) {
            let go = s(0.2, 2.0, flat(self.vel).length());
            h.at += Vector3::new(0.0, br * 0.007 * (1.0 - go), 0.0)
                + if view {
                    Vector3::ZERO
                } else {
                    Vector3::new(0.0, 0.0, (self.arm[0].x - self.arm[1].x) * 0.045 * go)
                };
            h.tip = (h.tip + Vector3::new(0.0, br * 0.012, 0.0)).normalized();
        }
        Some(h)
    }
    fn walk(&mut self, dt: f32, turned: f32, ground: Ground, steps: &mut Vec<f32>) {
        let c = self.scale;
        let hv = flat(self.vel);
        let sp = hv.length() / c;
        let dir = if sp > 0.05 { hv.normalized() } else { fwd(self.face.x) };
        let sneak = self.anim == SNEAK;
        // Hips turn towards the way they go. Walking backwards they turn away from it.
        let mut d = wrap((-dir.x).atan2(-dir.z) - self.face.x);
        let back = if self.side < 0.0 { d.abs() > 1.35 } else { d.abs() > 1.85 };
        self.side = if back { -1.0 } else { 1.0 };
        if back {
            d = wrap(d + PI);
        }
        // A stroke has steps of its own, as long as nobody runs.
        let plan = if sp < 4.5 { self.stroke().filter(|s| !s.steps.is_empty()) } else { None };
        let go = if plan.is_some() { 0.0 } else { s(0.25, 1.2, sp) };
        let hip = self.hip.to(d.clamp(-0.85, 0.85) * 0.85 * go, 0.09, dt);
        let yaw = self.face.x + hip;
        let across = 1.0 - 0.25 * (dir.dot(fwd(yaw)).abs() < 0.8) as i32 as f32;
        let far = (if sp < 1.6 { mix(0.42, 0.70, sp / 1.6) } else { mix(0.70, 0.96, s(1.6, 7.6, sp)) })
            * across
            * (1.0 + 0.07 * habit(self, 0));
        let duty = (if sp < 1.6 { 0.62 } else { mix(0.62, 0.25, s(0.4, 6.4, sp).powf(0.8)) }).clamp(0.24, 0.62);
        let moving = plan.is_none() && sp > if self.going { 0.30 } else { 0.45 };
        if moving && !self.going {
            // begin with the foot that is further behind
            let b = |i: usize| dir.dot(self.foot[i].at - self.pos);
            let i = if self.foot[0].t < 1.0 {
                1
            } else if self.foot[1].t < 1.0 {
                0
            } else if (b(1) - b(0)).abs() < 0.03 {
                (self.seed & 1) as usize
            } else {
                (b(1) < b(0)) as usize
            };
            self.phase = (duty + 1.0 - i as f32 * 0.5).fract();
            for f in &mut self.foot {
                f.used = false;
            }
        }
        self.going = moving;
        let mut rate = if moving { sp * duty / far } else { 0.0 };
        if sneak {
            rate *= 1.0 + 0.45 * (self.life * 2.7 + 2.0 * (self.life * 1.13).sin()).sin();
        } // no rhythm on purpose
        self.phase = (self.phase + rate * dt).fract();
        // Feet follow the sand, or the floor the body stands on when that is above it.
        let hips = self.pos;
        let above = hips.y - ground(hips.x, hips.z) > 0.06 * c;
        let floor = |x: f32, z: f32| {
            let g = ground(x, z);
            if above || (g - hips.y).abs() > 0.55 * c {
                hips.y
            } else {
                g
            }
        };
        let mut worst = (0usize, 0.0f32);
        for i in 0..2 {
            let sd = if i == 0 { -1.0 } else { 1.0 };
            let p = (self.phase + i as f32 * 0.5).fract();
            let rest = self.rest(i, go);
            let other = self.foot[1 - i].t;
            let id = self.steps.wrapping_mul(2).wrapping_add(i as u32).wrapping_add(self.seed);
            let mut f = self.foot[i];
            let mut rest = rest;
            let mut toe = yaw - sd * mix(0.13, 0.03, self.run.x);
            let mut round = false;
            if let Some(st) = plan {
                let whole = st.whirl[2] != 0.0 && self.eyes.is_none();
                let t = self.t;
                if let Some(e) = st.steps.iter().rev().find(|e| e.foot == i && t >= e.t0) {
                    let a = self.face.x + if whole { st.turned(e.t1) - st.turned(t) } else { 0.0 };
                    rest = hips + right(a) * (e.x * c) + fwd(a) * (e.ahead * c);
                    toe = a - sd * e.out;
                    round = whole;
                    if self.trod[i] != e.t0 && t < e.t1 {
                        self.trod[i] = e.t0;
                        f.from = f.at;
                        f.yaw0 = f.yaw;
                        f.t = 0.0;
                        f.time = (e.t1 - t).max(0.05);
                    }
                } else if f.t >= 1.0 && other >= 1.0 && flat(f.at - hips).length() > 0.85 * c {
                    f.from = f.at;
                    f.yaw0 = f.yaw;
                    f.t = 0.0;
                    f.time = 0.13;
                }
                if f.t >= 1.0 && turned != 0.0 {
                    let ball = f.at + fwd(f.yaw) * (0.13 * c);
                    f.yaw += turned;
                    f.at = ball - fwd(f.yaw) * (0.13 * c);
                } // round on the ball of the foot
            }
            let gone = flat(f.at - hips).length() / c;
            if gone > 2.2 {
                f = Foot {
                    t: 1.0,
                    at: Vector3::new(rest.x, hips.y, rest.z),
                    floor: hips.y,
                    y: Spring { x: hips.y, v: 0.0 },
                    yaw,
                    ..Foot::default()
                };
            }
            if moving {
                if p < duty {
                    f.used = false;
                }
                let far_off = (gone > 0.72 || wrap(f.yaw - yaw).abs() > 1.5) && f.t >= 1.0 && other >= 1.0;
                if f.t >= 1.0 && !f.used && p >= duty || far_off {
                    f.from = f.at;
                    f.yaw0 = f.yaw;
                    f.t = 0.0;
                    f.used = true;
                    f.time = if far_off && p < duty { 0.20 } else { 0.0 };
                }
            }
            if f.t < 1.0 {
                let q = if f.time > 0.0 {
                    f.t + dt / f.time
                } else if moving {
                    if p >= duty {
                        f.t.max((p - duty) / (1.0 - duty))
                    } else {
                        1.0
                    }
                } else {
                    f.t + dt / 0.24
                };
                let first = f.t == 0.0;
                f.t = q.min(f.t + dt / mix(0.13, 0.09, self.run.x)).min(1.0); // out of step: hurry, but do not jump
                let left = if moving && f.time == 0.0 {
                    (1.0 - f.t) * (1.0 - duty) / rate.max(0.1)
                } else {
                    (1.0 - f.t) * f.time.max(0.24)
                };
                let mut to = rest + hv * left + if moving { dir * (0.42 * far * c) } else { Vector3::ZERO };
                if sneak && moving {
                    to += right(yaw) * ((hash(id) - 0.5) * 0.22) + dir * ((hash(id + 77) - 0.5) * 0.20);
                }
                f.to = if first { to } else { f.to + (to - f.to) * (1.0 - (-dt * 18.0).exp()) };
                let to = f.to;
                let e = f.t * f.t * (3.0 - 2.0 * f.t);
                let arc = (f.t * PI).sin().max(0.0);
                let goal = if round {
                    let (a, b) = (flat(f.from - hips), flat(to - hips));
                    let (p, q) = (a.x.atan2(a.z), b.x.atan2(b.z));
                    let way = p + (q - p).rem_euclid(TAU) * e;
                    let far = mix(a.length(), b.length(), e).max(0.16 * c);
                    Vector3::new(hips.x + way.sin() * far, f.from.y, hips.z + way.cos() * far)
                } else {
                    f.from.lerp(to, e)
                } + if sneak { right(yaw) * (sd * 0.13 * arc) } else { Vector3::ZERO };
                f.at += (goal - f.at).limit_length(Some((9.0 + 1.4 * sp) * c * dt));
                let turn = wrap(toe - f.yaw0);
                let turn = if round { (toe - f.yaw0).rem_euclid(TAU) } else { turn };
                f.turn = if first || round { turn } else { f.turn + wrap(turn - f.turn) };
                f.yaw = f.yaw0 + f.turn * e; // the same way round for the whole step
                let long = flat(to - f.from).length();
                f.high = arc.powf(1.3)
                    * (if sneak { 0.035 } else { mix(mix(0.055, 0.13, s(0.1, 1.6, long)), 0.27, self.run.x) })
                    * c;
                if f.t >= 1.0 {
                    f.high = 0.0;
                    self.steps = self.steps.wrapping_add(1);
                    steps.extend_from_slice(&[f.at.x, self.pos.y, f.at.z, f.yaw, sp, if sneak { 1.0 } else { 0.0 }]);
                }
            } else if !moving && plan.is_none() {
                let e = flat(f.at - rest).length() / c + wrap(f.yaw - yaw).abs() * 0.22;
                if e > worst.1 {
                    worst = (i, e);
                }
            }
            // Bend at the ball of the foot when it trails, land on the heel when it leads.
            let trail = dir_len(hips - f.at, f.yaw) / c;
            let swing = f.t < 1.0;
            let want = if swing {
                mix(mix(0.55, 1.15, self.run.x) * (1.0 - s(0.15, 0.75, f.t)), -0.24 * go, s(0.4, 0.95, f.t))
            } else if trail > 0.0 {
                s(0.10, 0.58, trail) * 0.85
            } else {
                -s(0.12, 0.5, -trail) * 0.30
            };
            f.pitch.to(want, 0.022, dt);
            if swing || self.ik < 1.0 || (f.floor - hips.y).abs() > 0.62 * c {
                f.floor = floor(f.at.x, f.at.z);
            }
            if (f.y.x - f.floor).abs() > 1.2 {
                f.y = Spring { x: f.floor, v: 0.0 };
            }
            f.y.to(f.floor, if above { 0.030 } else { 0.014 }, dt);
            f.at.y = f.y.x;
            self.foot[i] = f;
        }
        if !moving && self.foot[0].t >= 1.0 && self.foot[1].t >= 1.0 && worst.1 > 0.085 {
            let f = &mut self.foot[worst.0];
            f.from = f.at;
            f.yaw0 = f.yaw;
            f.t = 0.0;
            f.time = mix(0.34, 0.20, s(0.1, 0.5, worst.1));
        }
    }

    fn animate(&mut self, dt: f32, drawn: bool, ground: Ground, steps: &mut Vec<f32>) {
        let c = self.scale;
        self.t += dt
            * if self.anim == HEAVY
                && self.now[1] >= 2
                && self.t < tempo::BLOWS[(self.now[0].max(1) - 1) as usize][arms::HEAVY].raise
            {
                tempo::HASTE
            } else {
                1.0
            };
        self.life += dt;
        let mut moved = self.pos - self.last;
        if self.fresh || moved.length() > 4.0 {
            let rose = self.was == DEAD && self.anim != DEAD;
            self.stand();
            self.squat = Spring { x: if rose { 0.44 } else { 0.0 }, v: 0.0 };
            if rose {
                self.blend = [Blend::NEW; J];
            }
            moved = Vector3::ZERO;
        } // a jump across the map is not a step
        self.last = self.pos;
        self.rung = (self.rung + (moved.y + if self.anim == CLIMB { moved.dot(right(self.yaw)) } else { 0.0 }) / c)
            .rem_euclid(0.8);
        let low = if arms(self.anim) && free(self.low) && self.goes_on() { self.low } else { self.anim };
        let hill = if low == SLIDE { self.hill(ground) } else { 0.0 };
        let over = low == SLIDE
            && if self.low == SLIDE {
                hill * self.lying < -0.45 && self.since > 0.3
            } else {
                (hill > 0.25) != (self.lying > 0.0)
            };
        if over {
            self.lying = -self.lying;
        }
        let other = low != self.low || over;
        let from = self.low;
        let slid = other && self.low == SLIDE && low != SLIDE;
        self.low = low;
        self.since = if other { 0.0 } else { self.since + dt };
        let full = whole(low);
        // Another tool: the hands go down with the old one and come up with the new one, faster if it is needed at once.
        let hurry = if matches!(self.anim, LIGHT | HEAVY | BLOCK | MINE | SMITE | ONLY) { 2.2 } else { 1.0 };
        if self.tool != 1 || self.now[0] == self.has[0] {
            self.now = self.has;
        }
        if self.tool != self.weapon || self.now[0] != self.has[0] {
            self.stow = if self.tool == 0 && self.stow < 0.01 { 1.0 } else { (self.stow + dt * hurry / 0.13).min(1.0) };
            if self.stow >= 1.0 {
                self.tool = self.weapon;
                self.now = self.has;
                self.was = -1;
            }
        } else {
            self.stow = (self.stow - dt * hurry / 0.24).max(0.0);
        }
        let changed = self.anim != self.was || other;
        // Motion of the body, as smooth values.
        let raw = moved / dt.max(1e-4);
        let hop = changed && (borne(self.anim) || borne(self.was)) && moved.length() > 0.3;
        let raw = if hop || raw.length() > 120.0 { Vector3::ZERO } else { raw };
        let carried = self.speed < 0.15 && !full && flat(raw).length() > 0.3 && flat(raw).length() < 14.0;
        if carried || borne(self.anim) {
            for f in &mut self.foot {
                f.at += flat(moved);
                f.from += flat(moved);
                f.to += flat(moved);
                f.floor += moved.y;
                f.y.x += moved.y;
            }
        }
        let v0 = self.vel;
        let aim = if carried || borne(self.anim) { Vector3::new(0.0, raw.y, 0.0) } else { raw };
        self.vel += (aim - self.vel) * (1.0 - (-dt * 18.0).exp());
        self.acc += ((self.vel - v0) / dt.max(1e-4) - self.acc) * (1.0 - (-dt * 12.0).exp());
        if !full && moved.y.abs() > (7.5 * dt).max(0.14) && !changed && self.anim != RIDE {
            self.step_y.x -= moved.y;
        }
        self.step_y.to(0.0, 0.06, dt);
        // Round with the whole body: the turn lies on top of where they face. Cut off halfway, it is left to the spring.
        let far = if self.eyes.is_none() { self.stroke().map_or(0.0, |s| s.turned(self.t)) } else { 0.0 };
        let turned = if far > 0.0 { far - self.whirl } else { 0.0 };
        if far > 0.0 {
            self.face.x -= self.whirl;
        }
        self.whirl = far;
        self.face.x = self.yaw - wrap(self.yaw - self.face.x);
        {
            let from = self.face.x;
            let quick = matches!(self.anim, LIGHT | HEAVY | DODGE | BLOCK | SMITE | ONLY);
            self.face.to(self.yaw, if quick { 0.03 } else { 0.06 }, dt);
            if !quick {
                let most = 11.0;
                let turned = self.face.x - from;
                if turned.abs() > most * dt {
                    self.face.x = from + turned.signum() * most * dt;
                    self.face.v = self.face.v.clamp(-most, most);
                }
            }
        } // same way round, and nobody spins like a top
        self.face.x += self.whirl;
        if changed {
            self.trod = [-1.0; 2];
        }
        let spin = self.face.v;
        let sp = flat(self.vel).length() / c;
        self.run.to(s(2.4, 6.6, sp), 0.10, dt);
        if matches!(self.anim, FALL | TUMBLE) {
            self.fell = self.fell.min(self.vel.y);
        }
        if changed {
            if hop {
                let (sy, cy) = self.face.x.sin_cos();
                for (o, d) in
                    self.off.iter_mut().zip([moved.x * cy - moved.z * sy, moved.y, moved.x * sy + moved.z * cy])
                {
                    o.x -= d / c;
                }
            } // lifted or set down: the body starts from where it was
            if !full || hung(low) || low == SLIDE {
                self.off[1].x += self.lift.x;
                self.lift = Spring::default();
            }
            self.fade = if self.was == DEAD { 0.10 } else { quick(self.anim) };
            let ahead = |i: usize| dir_len(self.foot[i].at - self.pos, self.face.x);
            if self.anim == DEAD {
                let v = dir_len(self.vel, self.face.x);
                self.way = if v > 2.5 {
                    -1.0
                } else if v < -1.0 || hash(self.seed.wrapping_add(self.steps)) > 0.45 {
                    1.0
                } else {
                    -1.0
                };
            } // running they fall on their face
            if self.anim == FALL {
                self.way = if ahead(0) > ahead(1) { 1.0 } else { -1.0 };
            }
            if other && self.anim == FALL {
                self.leapt = self.was == SWIM;
            }
            if slid && !full {
                self.squat = Spring { x: 0.46, v: 0.0 };
                self.fade = self.fade.min(0.06);
            }
            if self.was == DEAD && !full {
                self.squat = Spring { x: 0.60, v: 0.0 };
            }
            if self.was == REST && !full {
                self.squat = Spring { x: 0.34, v: 0.0 };
                self.fade = 0.16;
            }
            if full {
                self.off[1].x -= self.drop.x * self.ik;
                self.drop = Spring::default();
            }
            if matches!(self.was, FALL | TUMBLE) && !full {
                let f = -self.fell;
                self.squat.v += (0.30 * f + 0.016 * f * f).clamp(0.0, 7.0);
                self.lean[0].v += if self.eyes.is_some() { 0.0 } else { (self.fell * 0.10).max(-1.4) };
            } // the knees take the landing
        }
        let slow = if self.squat.x > 0.30 { 0.16 } else { 0.10 };
        self.squat.to(0.0, slow, dt);
        if !matches!(self.anim, FALL | TUMBLE) {
            self.fell = 0.0;
        }
        self.walk(dt, turned, ground, steps);
        let ik_to = if full { 0.0 } else { 1.0 };
        let st = dt / 0.17;
        self.ik = if full { 0.0 } else { (self.ik + (ik_to - self.ik).clamp(-st, st)).clamp(0.0, 1.0) };
        let ik = self.ik * self.ik * (3.0 - 2.0 * self.ik);
        // Eyes: as far as a neck and a spine go. What is behind you, you do not stare at.
        let l = wrap(self.look - self.face.x);
        let see = 1.0 - s(1.9, 2.6, l.abs());
        let look =
            self.head.to(if matches!(self.anim, DEAD | TUMBLE) { 0.0 } else { l.clamp(-1.25, 1.25) * see }, 0.075, dt);
        let nod = self.nod.to(
            if matches!(self.anim, DEAD | TUMBLE) {
                0.0
            } else {
                self.eye * mix(0.35, 1.0, see) * if low == SWIM { 1.0 - self.under } else { 1.0 }
            },
            0.05,
            dt,
        );
        let (sy, cy) = self.face.x.sin_cos();
        let local = |v: Vector3| Vector3::new(v.x * cy - v.z * sy, v.y, v.x * sy + v.z * cy);
        let a = local(self.acc);
        let lv = local(self.vel);
        // Who looks out of this body stays upright: the view hangs from its neck, and a head that swings with every start and stop makes people sick.
        let own = if self.eyes.is_some() { 0.12 } else { 1.0 };
        self.lean[0].to((lv.z * 0.037 + a.z.clamp(-18.0, 18.0) * 0.011).clamp(-0.46, 0.30) * own, 0.07, dt);
        self.lean[1].to(
            (-lv.x * 0.010 - a.x.clamp(-18.0, 18.0) * 0.011 + spin.clamp(-6.0, 6.0) * lv.z * -0.0035)
                .clamp(-0.28, 0.28)
                * own,
            0.07,
            dt,
        );
        for i in 0..2 {
            let ahead = -local(self.foot[i].at - self.pos).z / c;
            let a = &mut self.arm[i];
            let from = a.x;
            a.to(ahead.clamp(-0.6, 0.6), 0.030, dt);
            let most = 6.5;
            if (a.x - from).abs() > most * dt {
                a.x = from + (a.x - from).signum() * most * dt;
                a.v = a.v.clamp(-most, most);
            }
        }

        if other {
            match low {
                DODGE => {
                    let v = flat(local(raw));
                    self.dash = if v.length() > 1.0 { v.normalized() } else { Vector3::FORWARD };
                    self.aloft =
                        from == FALL || raw.y.abs() > 1.5 && self.pos.y - ground(self.pos.x, self.pos.z) > 0.1 * c;
                }
                VAULT => self.edge = Vector3::new(0.0, 0.9, -0.60),
                _ => {}
            }
        }
        if low == DODGE && self.since > 0.0 && self.since < 0.10 {
            let v = flat(lv);
            if v.length() > 2.0 {
                self.dash = self.dash.lerp(v.normalized(), 0.35);
                if self.dash.length() > 0.1 {
                    self.dash = self.dash.normalized();
                }
            }
        }
        if low == VAULT {
            let v = local(moved) / c;
            self.edge.x += moved.y / c;
            if self.since < 0.05 {
                let up = (raw.y / c).clamp(0.0, 6.0);
                self.high = if other { 0.0 } else { self.high }.max(0.19 * up / (1.0 - 0.108 * up));
            }
            self.edge.y = if self.gap != 0.0 { self.gap / c } else { self.high.max(0.45) - self.edge.x };
            self.edge.z = (self.edge.z - v.z).min(0.5);
        } // as high as the pace says: 0.25 s for a crate, 0.45 for more than a man
        self.lie(low, self.pos.y - moved.y, dt, ground);

        // Pose of the upper body, then what the legs and eyes add to it.
        let mut r = [[0f32; 3]; J];
        calm(self, &mut r);
        if self.eyes.is_some() {
            self.ready(&mut r);
        }
        if self.anim > 2 && !mimes(self.anim) {
            let keep = [r[TORSO], r[HEAD]];
            if !matches!(self.anim, SNEAK | PLACE | USE | CARRY) {
                r = [[0f32; 3]; J];
                r[TORSO][0] = keep[0][0] * 0.5;
            }
        }
        let mut off = upper(self, low, &mut r);
        if low != self.anim {
            let mut a = [[0f32; 3]; J];
            if matches!(self.anim, PLACE | USE) {
                calm(self, &mut a);
                if self.eyes.is_some() {
                    self.ready(&mut a);
                }
            }
            upper(self, self.anim, &mut a);
            for j in [ARML, FOREL, ARMR, FORER, W1, W2] {
                r[j] = a[j];
            }
            for i in 0..3 {
                r[TORSO][i] += a[TORSO][i] * 0.8;
                r[HEAD][i] += a[HEAD][i] * 0.8;
            }
        }
        let armed = self.armed();
        let two = armed.is_some_and(|a| a.two);
        let stroke = self.stroke();
        if let Some(st) = stroke {
            let (h, b, o) = st.pose(self.t);
            r[BODY] = h;
            r[TORSO] = b;
            r[HEAD] = [-(h[0] + b[0]) * 0.62, -(h[1] + b[1]) * 0.85, -(h[2] + b[2]) * 0.6];
            off = o;
            if self.anim == ONLY && !two {
                let k = s(0.04, 0.12, self.t) * (1.0 - s(0.26, 0.46, self.t));
                r[ARML] = [mix(0.35, -0.55, k), 0.0, mix(-0.12, -0.75, k)];
                r[FOREL][0] = 0.6;
            }
        } else if let Some(a) = armed.filter(|a| a.two) {
            match self.anim {
                WIND => {
                    let k = s(0.0, 0.36, self.t);
                    let j = (self.t * 23.0 + self.seed as f32).sin() * 0.010 * s(0.3, 0.6, self.t);
                    r[BODY] = [0.02 * k, -0.20 * k, 0.0];
                    r[TORSO] = [0.10 * k, a.turned - 0.24 * k + j, 0.0];
                    r[HEAD] = [-0.06 * k, 0.40 * k - a.turned * 0.85, 0.0];
                    off = fwd(0.0) * (-0.08 * k) + Vector3::DOWN * (0.04 * k);
                }
                BLOCK => {
                    r[TORSO][1] = if a.turned < -0.4 { -0.34 } else { 0.05 };
                    r[HEAD][1] = -r[TORSO][1] * 0.85;
                }
                0 | SNEAK | PLACE | USE | FALL | AIM | KNEEL => {
                    r[TORSO][1] += a.turned * 0.72;
                    r[BODY][1] += a.turned * 0.28;
                    r[HEAD][1] -= a.turned * 0.85;
                }
                _ => {}
            }
        }
        let hold = self.held_so(&r, off);
        let both = free(self.anim) && matches!(self.tool, LAMP | STAKE | TABLETS | ARMFUL);
        if both && self.eyes.is_none() {
            let mut a = [[0f32; 3]; J];
            calm(self, &mut a);
            for j in [ARML, FOREL, ARMR, FORER, W1, W2] {
                r[j] = a[j];
            }
        }
        if self.eyes.is_some()
            && (matches!(self.anim, SNEAK | FALL | DODGE | VAULT) || free(self.anim))
            && self.tool != 0
        {
            let mut a = [[0f32; 3]; J];
            calm(self, &mut a);
            self.ready(&mut a);
            let k = match self.anim {
                FALL => 0.22,
                DODGE => -0.06,
                VAULT => -0.45,
                _ => -0.05,
            };
            for j in [ARML, FOREL, ARMR, FORER, W1, W2] {
                r[j] = a[j];
            }
            r[ARMR][0] += k;
            r[ARML][0] += k;
        }
        if self.eyes.is_some()
            && (matches!(self.anim, HEAVY | ONLY) || self.anim == BLOCK && armed.is_some_and(|a| !a.two))
        {
            r[ARML] = [0.55, -0.35, -0.12];
            r[FOREL][0] = 1.25;
        } // the other arm stays out of the picture
        let sway = if full { 0.0 } else { 1.0 };
        let (l, q) = (self.arm[0].x, self.arm[1].x);
        let steady = if matches!(self.anim, 0 | SNEAK | PLACE | USE) { 1.0 } else { 0.35 };
        if !full {
            let down = [self.foot[0].t >= 1.0, self.foot[1].t >= 1.0];
            let u = self.run.x;
            let low = self.stance()[0] + 0.035 * u * own;
            let air = !down[0] && !down[1];
            let x = match down {
                [true, false] => -1.0,
                [false, true] => 1.0,
                _ => 0.0,
            };
            let x = self.over.to(x * own, 0.028, dt);
            off.y +=
                -low - 0.018 + (if air { 0.045 * u + 0.018 } else { mix(0.0, mix(0.030, -0.017, u), x.abs()) }) * own;
            off.x += x * mix(0.030, 0.012, u)
                + (self.life * 0.37 + self.seed as f32 * 1.7).sin() * 0.016 * own * (1.0 - s(0.1, 0.8, sp));
            off.z += self.lean[0].x * 0.10;
            let feet = (wrap(self.foot[0].yaw - self.face.x) + wrap(self.foot[1].yaw - self.face.x)) * 0.5;
            let lag = self.lag.to(if self.going { 0.0 } else { feet.clamp(-0.6, 0.6) * 0.45 }, 0.05, dt);
            let give = self.squat.x * own.max(0.5);
            off.y -= give;
            r[TORSO][0] -= give * 1.5;
            r[HEAD][0] += give * 1.0;
            r[ARML][2] -= give * 1.3 * steady;
            r[ARMR][2] += give * 1.3 * steady;
            r[ARML][0] += give * 0.9 * steady;
            r[ARMR][0] += give * 0.7 * steady;
            r[BODY][1] += self.hip.x + lag - (l - q) * mix(0.14, 0.22, u) * sway;
            r[BODY][2] += x * mix(-0.045, -0.03, u) + self.lean[1].x * 0.4;
            r[BODY][0] += self.lean[0].x * 0.35;
            r[TORSO][1] += -(self.hip.x + lag) * 0.9 + (l - q) * 0.10 * steady;
            r[TORSO][2] += self.lean[1].x * 0.6 + x * mix(0.045, 0.03, u);
            r[TORSO][0] += self.lean[0].x * 0.65;
            r[HEAD][0] -= self.lean[0].x * 0.75;
            r[HEAD][2] -= self.lean[1].x * 0.7;
        }
        if !matches!(self.anim, DEAD | TUMBLE) {
            let body = if matches!(self.anim, BLOCK | AIM | WIND) {
                0.5
            } else if matches!(self.anim, CARRIED | FLOAT) {
                0.0
            } else {
                0.30
            };
            r[TORSO][1] += look * body * mix(1.0, 0.6, self.run.x);
            r[HEAD][1] += look * (1.0 - body * mix(1.0, 0.6, self.run.x));
            r[TORSO][0] += nod * 0.22;
            r[HEAD][0] += nod * 0.50;
        }
        r[HEAD][1] = r[HEAD][1].clamp(-1.2, 1.2);
        let (aim, half) = (off, self.fade);
        if changed {
            self.was = self.anim;
        }
        if self.cols[1] > 0.85 && self.flash < 0.5 {
            let k = hash(self.combo.wrapping_add(self.steps));
            self.blend[TORSO].vel += Vector3::new(3.2, (k - 0.5) * 7.0, (k - 0.5) * 3.0);
            self.blend[HEAD].vel += Vector3::new(-4.0, 0.0, (0.5 - k) * 5.0);
        }
        self.flash = self.cols[1];
        for (i, w) in [off.x, off.y, off.z].into_iter().enumerate() {
            self.off[i].to(
                w,
                if self.anim == DODGE {
                    0.022
                } else if self.anim == REST {
                    0.008
                } else if borne(self.anim) {
                    half
                } else if full {
                    half.min(0.05)
                } else {
                    mix(0.055, 0.035, self.run.x)
                },
                dt,
            );
        }
        let off = Vector3::new(self.off[0].x, self.off[1].x, self.off[2].x);
        let legs = LEG.map(|l| l.map(|j| self.blend[j].out));
        let had = [ARML, FOREL, ARMR, FORER].map(|j| self.blend[j].out);
        let mut q = [Basis::IDENTITY; J];
        let mut goal = r.map(turn);
        if let Some(h) = &hold {
            let [a, b, w] = h.arm(self.eyes.is_some(), two);
            goal[ARMR] = a;
            goal[FORER] = b;
            goal[W1] = w;
        } else if self.tool == 1 && armed.is_none() {
            let cut = match self.anim {
                LIGHT => Some(Cut::Light(self.combo.is_multiple_of(2))),
                HEAVY => Some(Cut::Heavy),
                WIND => Some(Cut::Wind),
                BLOCK => Some(Cut::Block),
                _ => None,
            };
            if let Some(c) = cut {
                let [a, b, w] = strokes::arm(c, self.t, self.eyes.is_some());
                goal[ARMR] = a;
                goal[FORER] = b;
                goal[W1] = w;
            }
        }
        for j in 0..J {
            if j != CAPE {
                q[j] = self.blend[j].run(goal[j], changed, half, dt);
            }
        }
        // Drawn on twos: a pose stands for a twelfth of a second. The way through the world, the feet on it and the view never
        // wait, and a blow is drawn on ones, or it would have no weight.
        let ones = if let Some(s) = stroke {
            self.t > s.ones[0] && self.t < s.ones[1]
        } else {
            match self.anim {
                LIGHT | POUND => self.t < 0.20,
                HEAVY => self.t > 0.26 && self.t < 0.42,
                SMITE => self.t > 0.20 && self.t < 0.38,
                DODGE | TUMBLE | VAULT => true,
                SWIM => self.since < 0.35,
                FALL => self.leapt && self.t < 0.40,
                STAGGER => self.t < 0.08,
                DEAD => self.t < 0.05,
                _ => false,
            }
        };
        if !drawn && !ones && !changed {
            for j in 0..J {
                if full || !LEG.iter().flatten().any(|&l| l == j) {
                    q[j] = self.held[j];
                }
            }
        } else if two {
            let want = hold.map_or([self.slide[0], self.slide[1]], |h| [h.left, h.right]);
            if changed {
                for i in 0..2 {
                    self.slide[i + 2] = self.slide[i] - want[i];
                }
            }
            let k = (-0.693 / half.max(0.04) * dt).exp();
            for i in 0..2 {
                self.slide[i + 2] *= k;
                self.slide[i] = want[i] + self.slide[i + 2];
            }
        }
        self.held = q;

        // Whoever swims hangs from the neck, as it is drawn and not as it is meant, so that the eyes go evenly while the body swings round them.
        let off = if low == SWIM {
            let nape = |b: Basis, t: Basis| b * (Vector3::new(0.0, 0.10, 0.0) + t * Vector3::new(0.0, 0.53, 0.0));
            let to =
                off.lerp(aim + nape(turn(r[BODY]), turn(r[TORSO])) - nape(q[BODY], q[TORSO]), s(0.0, 0.35, self.since));
            for (z, x) in self.off.iter_mut().zip([to.x, to.y, to.z]) {
                *z = Spring { x, v: 0.0 };
            }
            to
        } else {
            off
        };
        // Hips no higher than both planted feet can reach.
        let rot = Basis::from_axis_angle(Vector3::UP, self.face.x);
        let root = self.pos + Vector3::UP * self.step_y.x;
        let inv = rot.transposed();
        let to_model = |w: Vector3| inv * (w - root) / c;
        let mut ankle = [Vector3::ZERO; 2];
        let mut sole = [Basis::IDENTITY; 2];
        let hips = v3(PIVOT[BODY]) + off;
        let mut top = hips.y;
        for i in 0..2 {
            let f = &self.foot[i];
            let th = f.pitch.x;
            let (sn, cs) = th.sin_cos();
            let (z, y) = if th > 0.0 {
                (0.13 - 0.13 * cs + ANKLE * sn, ANKLE * cs + 0.13 * sn)
            } else {
                (-0.09 + 0.09 * cs + ANKLE * sn, ANKLE * cs - 0.09 * sn)
            };
            let g = |x: f32, z: f32| ground(x, z);
            let e = 0.18;
            let near = (f.at.y - g(f.at.x, f.at.z)).abs() < 0.05;
            let n = if near {
                Vector3::new(
                    g(f.at.x - e, f.at.z) - g(f.at.x + e, f.at.z),
                    2.0 * e,
                    g(f.at.x, f.at.z - e) - g(f.at.x, f.at.z + e),
                )
                .normalized()
            } else {
                Vector3::UP
            };
            ankle[i] = to_model(f.at + fwd(f.yaw) * (z * c) + Vector3::UP * (y * c + f.high));
            let n = inv * n;
            let tilt = Vector3::UP.cross(n);
            let slope = if tilt.length() > 1e-4 {
                Basis::from_axis_angle(tilt.normalized(), tilt.length().asin() * if f.t < 1.0 { 0.4 } else { 1.0 })
            } else {
                Basis::IDENTITY
            };
            sole[i] = slope
                * Basis::from_axis_angle(Vector3::UP, wrap(f.yaw - self.face.x))
                * Basis::from_axis_angle(Vector3::RIGHT, -th);
            if f.t >= 1.0 && !full {
                let h = Vector3::new(ankle[i].x - hips.x - PIVOT[LEG[i][0]][0], 0.0, ankle[i].z - hips.z).length();
                top = top.min(ankle[i].y + (REACH * REACH - h * h).max(0.16).sqrt());
            }
        }
        let drop = self.drop.to((hips.y - top).max(0.0), 0.022, dt);
        let hips = Vector3::new(hips.x, hips.y - drop * ik, hips.z);

        // Joints from the hips outwards.
        let mut m = [Transform3D::IDENTITY; J];
        m[BODY] = Transform3D::new(q[BODY], hips - q[BODY] * v3(PIVOT[BODY]));
        for j in 1..J {
            if j == CAPE {
                continue;
            }
            let p = v3(PIVOT[j]);
            m[j] = m[PARENT[j]] * Transform3D::new(q[j], p - q[j] * p);
        }
        if self.eyes.is_none() {
            if two {
                let above = |p: Vector3| {
                    let w = root + rot * (p * c);
                    (w.y - ground(w.x, w.z)) / c
                };
                self.wield(&mut m, stroke, hold.is_some() && !matches!(self.anim, USE), Some(&above), dt);
            } else {
                self.second_hand(&mut m, dt);
            }
        }
        // The dead rest on whatever is lowest: skull, back, seat, knees or feet. Nobody else goes under the ground with any of them.
        let rest = if low == DEAD { s(0.0, 0.12, self.t) } else { 0.0 };
        {
            let lowest = [
                (HEAD, [0.0, 1.84, 0.0]),
                (HEAD, [0.0, 1.70, 0.13]),
                (TORSO, [0.0, 1.45, 0.24]),
                (TORSO, [0.0, 1.18, 0.26]),
                (BODY, [0.0, 0.92, 0.15]),
                (BODY, [0.0, 0.86, 0.0]),
                (SHINL, [-0.1, 0.52, -0.07]),
                (SHINR, [0.1, 0.52, -0.07]),
                (14, [-0.1, 0.0, -0.15]),
                (15, [0.1, 0.0, -0.15]),
                (14, [-0.1, 0.0, 0.09]),
                (15, [0.1, 0.0, 0.09]),
            ]
            .iter()
            .map(|(j, p)| (m[*j] * v3(*p)).y)
            .fold(f32::MAX, f32::min)
                + if self.anim == DEAD { 0.06 * s(0.5, 0.9, self.t) } else { 0.0 }; // the dead sink into the sand a little
            let lift = (-lowest * rest).max(-lowest.min(0.0) * (1.0 - ik));
            let lift = if rest > 0.0 && lowest > 0.0 {
                -lowest * rest
            } else if hung(low) || low == SLIDE || rest == 0.0 && ik > 0.999 {
                0.0
            } else {
                lift
            };
            let lift = if rest >= 1.0 {
                self.lift = Spring { x: lift, v: 0.0 };
                lift
            } else {
                self.lift.to(lift, 0.010, dt)
            };
            for x in &mut m {
                x.origin.y += lift;
            }
        }
        let steep = turn([self.slant[0].x, 0.0, self.slant[1].x]);
        if self.slant.iter().any(|z| z.x.abs() > 1e-3) {
            for x in &mut m {
                *x = Transform3D::new(steep, Vector3::ZERO) * *x;
            }
        }
        if self.eyes.is_none() {
            self.hold_on(&mut m, low, had, dt);
        }
        let mut poles = [None; 2];
        let step = if wall(low) {
            (ankle, sole) = self.on_wall(low, lv, dt, ground);
            s(0.0, 0.12, self.since)
        } else if low == SLIDE {
            // heel ahead on the ground, the other shin flat under it
            let w = (self.life * 7.1).sin() * 0.008;
            let sd = self.lying;
            let (bent, long) = if sd < 0.0 { (0, 1) } else { (1, 0) };
            ankle[bent] = steep * Vector3::new(-0.08 * sd, 0.155, -0.24);
            ankle[long] = steep * Vector3::new(-0.13 * sd, 0.13 + w.max(0.0), -0.70);
            sole[long] = steep * turn([0.85, 0.12 * sd, 0.0]);
            poles[bent] = Some(steep * Vector3::new(0.90 * sd, -0.10, -0.42));
            poles[long] = Some(steep * Vector3::new(-0.12 * sd, 1.0, 0.0));
            let k = s(0.0, 0.14, self.since);
            ankle[bent].y += 0.12 * k * (1.0 - k);
            k // over the ground on the way there
        } else {
            ik
        };
        if let Some((yaw, pitch)) = self.eyes {
            self.arms_in_view(&mut m, &r, &q, yaw, pitch, dt);
            if self.tool == TABLETS {
                self.second_hand(&mut m, dt);
            }
            if two {
                self.wield(&mut m, stroke, hold.is_some() && !matches!(self.anim, USE), None, dt);
            }
        }
        for i in 0..2 {
            let [a, b, e] = LEG[i];
            let (h, kn, an) = (m[a] * v3(PIVOT[a]), m[b] * v3(PIVOT[b]), m[e] * v3(PIVOT[e]));
            self.foot[i].fk = rot * (an * c) + root;
            if step < 0.001 {
                continue;
            }
            let ik = step;
            let goal = an.lerp(ankle[i], ik);
            let front = m[BODY].basis * Vector3::FORWARD;
            let toe = {
                let (sn, cs) = (wrap(self.foot[i].yaw - self.face.x - self.hip.x).sin() * 0.55).sin_cos();
                let f = flat(front);
                Vector3::new(f.x * cs + f.z * sn, 0.0, f.z * cs - f.x * sn)
            };
            let free = kn - h.lerp(an, 0.5);
            let free = if free.length() > 0.02 { free.normalized() } else { front };
            let pole = free.lerp(poles[i].unwrap_or(toe.normalized_or_zero()), ik);
            let (thigh, shin, knee, end) = leg(h, goal, pole, i);
            m[a] = Transform3D::new(thigh, h - thigh * v3(PIVOT[a]));
            m[b] = Transform3D::new(shin, knee - shin * v3(PIVOT[b]));
            if low == SLIDE && (i == 0) == (self.lying < 0.0) {
                sole[i] = shin * turn([-0.65, 0.0, 0.0]);
            }
            let foot = exp(log(sole[i] * m[e].basis.transposed()) * ik) * m[e].basis;
            m[e] = Transform3D::new(foot, end - foot * v3(PIVOT[e]));
            let real = [
                m[BODY].basis.transposed() * m[a].basis,
                m[a].basis.transposed() * m[b].basis,
                m[b].basis.transposed() * m[e].basis,
            ];
            for k in 0..3 {
                self.blend[LEG[i][k]].hold(real[k], legs[i][k], dt);
            }
        }
        // On the way down into a slide or a dash no foot goes through the ground.
        if matches!(low, SLIDE | DODGE) && self.since < 0.4 {
            let land = (ground(self.pos.x, self.pos.z) - self.pos.y).abs() < 0.45 * c; // else a roof, a deck, or the air
            for i in 0..2 {
                let [a, b, e] = LEG[i];
                let x = if i == 0 { -0.1 } else { 0.1 };
                let up = [-0.15, 0.09]
                    .iter()
                    .map(|z| {
                        let p = rot * (m[e] * Vector3::new(x, 0.0, *z) * c) + root;
                        (if land { ground(p.x, p.z) } else { self.pos.y }) - p.y
                    })
                    .fold(0.0, f32::max)
                    / c;
                if up < 0.002 {
                    continue;
                }
                let (h, kn, an) = (m[a] * v3(PIVOT[a]), m[b] * v3(PIVOT[b]), m[e] * v3(PIVOT[e]));
                let pole = (kn - h.lerp(an, 0.5)).try_normalized().unwrap_or(Vector3::FORWARD);
                let (thigh, shin, knee, end) = leg(h, an + Vector3::UP * up, pole, i);
                m[a] = Transform3D::new(thigh, h - thigh * v3(PIVOT[a]));
                m[b] = Transform3D::new(shin, knee - shin * v3(PIVOT[b]));
                m[e].origin = end - m[e].basis * v3(PIVOT[e]);
            }
        }
        if full {
            for f in &mut self.foot {
                let fk = f.fk;
                *f = Foot {
                    at: Vector3::new(fk.x, self.pos.y, fk.z),
                    t: 1.0,
                    yaw: self.face.x,
                    floor: self.pos.y,
                    y: Spring { x: self.pos.y, v: 0.0 },
                    fk,
                    used: true,
                    ..Foot::default()
                };
            }
            self.going = false;
        }

        // Cloth: hangs, trails, swings on, and stays clear of the leg behind.
        let heel = (0..2).map(|i| (m[LEG[i][1]] * v3(PIVOT[LEG[i][2]])).z).fold(0.0, f32::max);
        let up = m[TORSO].basis;
        let pitch = (up * Vector3::UP).z.atan2((up * Vector3::UP).y);
        let roll = -(up * Vector3::UP).x.atan2((up * Vector3::UP).y);
        let gust = (self.life * 2.3 + self.seed as f32).sin() * 0.030 + (self.life * 5.1).sin() * 0.012;
        let fall = (-self.vel.y * 0.05).clamp(-0.2, 0.7) * matches!(low, FALL | HANG) as i32 as f32;
        let trail = (-(lv.z * -0.085).clamp(-0.12, 0.80)).min(-(heel - 0.22).max(0.0) * 0.55) - fall + gust;
        for (k, w) in [trail, (-lv.x * 0.05 + spin * 0.045).clamp(-0.5, 0.5)].into_iter().enumerate() {
            let n = (dt / 0.012).ceil().clamp(1.0, 8.0);
            let h = dt / n;
            for _ in 0..n as i32 {
                let z = &mut self.cape[k];
                z.v += ((w - z.x) * 85.0 - z.v * 10.0) * h;
                z.x += z.v * h;
            }
        }
        let hang = if matches!(self.anim, DEAD | TUMBLE) {
            [self.cape[0].x * 0.3, 0.0, 0.0]
        } else {
            [
                if low == SWIM {
                    mix(self.cape[0].x - pitch, self.cape[0].x * 0.4, self.under)
                } else {
                    self.cape[0].x - pitch
                }
                .clamp(-1.2, 0.35),
                0.0,
                (self.cape[1].x - roll).clamp(-0.5, 0.5),
            ]
        };
        let p = v3(PIVOT[CAPE]);
        let k = turn(hang);
        m[CAPE] = m[TORSO] * Transform3D::new(k, p - k * p);
        self.out = m;
        // Fists turn with what they hold. An empty one trails a little behind the arm.
        if !two {
            let hold = |m: &[Transform3D; J], at: usize, tool: usize, k: f32| {
                let p = v3(PIVOT[tool]);
                let q = m[at].basis.get_quaternion().slerp(m[tool].basis.orthonormalized().get_quaternion(), k);
                let b = Basis::from_quaternion(q);
                (b, m[tool] * p)
            };
            let k = if self.tool == 0 { 0.0 } else { 1.0 - self.stow * self.stow };
            let (b, at) = hold(&m, FORER, if self.tool == 1 { W1 } else { W2 }, k);
            self.fists[0] = Transform3D::new(b, at - b * v3(PIVOT[W1]));
            let g = self.grip.x.clamp(0.0, 1.0);
            let left = Vector3::new(-0.240, 0.815, -0.045);
            let (b, _) = hold(&m, FOREL, if self.tool == 1 { W1 } else { W2 }, g);
            let at = m[FOREL] * left;
            self.fists[1] = Transform3D::new(b, at - b * left);
        }
        // The model lies flat along the haft, a hand holds an edge down. What is not in the hand hangs on the back.
        if armed.is_some() {
            if !two {
                let b = m[W1].basis.orthonormalized();
                self.blade = Transform3D::new(b * edge_down(), m[W1] * v3(PIVOT[W1]) + b * PALM);
            }
        } else if self.now[0] > 0 {
            let [at, tip, side] = ARMS[self.now[0] as usize - 1].back.map(v3);
            let z = -tip.normalized();
            let x = side.cross(z).normalized();
            self.blade = m[TORSO] * Transform3D::new(Basis::from_cols(x, z.cross(x), z), at);
        }
        // A blade in one hand does not go through the ground either: it is turned up about the grip until its end is clear of it.
        if self.eyes.is_none() && !two && self.anim != DEAD {
            if let Some(a) = armed {
                for _ in 0..2 {
                    let w = self.drawn(1.0);
                    let (grip, end) = (w.origin, w * Vector3::new(0.0, 0.0, -a.edge[1]));
                    let under = ground(end.x, end.z) + 0.14 - end.y;
                    if under <= 0.0 {
                        break;
                    }
                    let v = self.blade.basis * Vector3::FORWARD;
                    let ax = v.cross(Vector3::UP);
                    if ax.length() < 1e-3 {
                        break;
                    }
                    self.blade.basis =
                        Basis::from_axis_angle(ax.normalized(), (under / (end - grip).length().max(0.1)).min(1.2))
                            * self.blade.basis;
                }
            }
        }
        let full_world = Transform3D::new(rot * Basis::from_scale(Vector3::new(c, c, c)), root);
        for e in &mut self.arc {
            e.age += dt;
        }
        self.arc.retain(|e| e.age < ARC);
        if let (Some(a), Some(st)) = (armed, stroke) {
            let small = a.carried && !a.two && self.eyes.is_none();
            if self.t > st.cut[0] - if small { 0.02 } else { 0.0 }
                && self.t < st.cut[1] + if small { 0.04 } else { 0.0 }
            {
                let w = self.drawn(1.0);
                let [n, f] = a.edge;
                let f = if small { f + 0.22 } else { f };
                let (p, q) = match st.trail {
                    Trail::Edge => (Vector3::new(0.0, 0.0, -n), Vector3::new(0.0, 0.0, -f)),
                    Trail::Face => (Vector3::new(a.wide, 0.0, -n + 0.16), Vector3::new(a.wide, 0.0, -f)),
                    Trail::Point => (Vector3::new(-a.wide, 0.0, 0.10 - f), Vector3::new(a.wide, 0.0, 0.10 - f)),
                    Trail::Shaft => (Vector3::new(0.0, 0.0, -0.5 * n), Vector3::new(0.0, 0.0, -f)),
                };
                self.arc.push(Edge { a: w * p, b: w * q, age: 0.0 });
            }
        }
        let cutting = self.tool == 1
            && armed.is_none()
            && match self.anim {
                LIGHT => self.t > 0.045 && self.t < 0.21,
                HEAVY => self.t > 0.295 && self.t < 0.43,
                _ => false,
            };
        if cutting {
            let w = full_world * m[W1];
            let p = v3(PIVOT[W1]);
            self.arc.push(Edge {
                a: w * (p + Vector3::new(0.0, 0.0, -0.22)),
                b: w * (p + Vector3::new(0.0, 0.0, if self.model == 0 { -0.66 } else { -0.92 })),
                age: 0.0,
            });
        }
        self.hand = if armed.is_some() {
            self.drawn(1.0)
        } else {
            Transform3D::new(rot * Basis::from_scale(Vector3::new(c, c, c)), root)
                * m[W1]
                * Transform3D::new(Basis::IDENTITY, v3(PIVOT[W1]))
        };
    }
}
impl Fig {
    /// A blow begins: which of the quick ones it is.
    fn blow(&mut self) {
        if self.anim != LIGHT {
            if matches!(self.anim, HEAVY | STAGGER | DEAD | ONLY) {
                self.struck = -9.0;
            }
            return;
        }
        if self.has[0] == 0 {
            return;
        }
        let k = self.has[0] as usize - 1;
        let n = ARMS[k].quick;
        self.stage = if self.next >= 0 {
            self.next as usize % n
        } else if self.life - self.struck < tempo::BLOWS[k][of_stage(self.stage)].next + 0.5 {
            (self.stage + 1) % n
        } else {
            0
        };
        self.next = -1;
        self.struck = self.life;
    }
    /// How wide and how high the model is drawn. Pilgrims are slimmer and taller than modelled, but not through their own eyes.
    fn size(&self) -> (f32, f32) {
        if self.model != 0 {
            return (self.scale, self.scale);
        }
        let (tall, broad) = if self.eyes.is_some() { (1.0, 1.0) } else { (self.tall, self.broad) };
        (self.scale * 0.86 * broad, self.scale * 1.05 * tall)
    }
    /// The weapon in the world, `k` times its size. A pilgrim is drawn slimmer and taller than modelled, and a haft that lies in both hands leans with them. It keeps its length.
    fn drawn(&self, k: f32) -> Transform3D {
        let (w, up) = self.size();
        let sz = Vector3::new(w, up, w);
        let b = self.blade.basis;
        let z = (b * Vector3::BACK * sz).normalized();
        let y = b * Vector3::UP * sz;
        let x = y.cross(z).normalized();
        let rot = Basis::from_axis_angle(Vector3::UP, self.face.x);
        let k = self.scale * k * if self.now[0] == 5 && self.eyes.is_none() { 1.55 } else { 1.0 };
        Transform3D::new(
            rot * Basis::from_cols(x * k, z.cross(x) * k, z * k),
            self.pos + Vector3::UP * self.step_y.x + rot * (self.blade.origin * sz),
        )
    }
    /// A weapon for two hands. The right arm has brought it here. Now each hand is laid round the haft as its own forearm comes, the left arm is solved to its place on it, and
    /// slides along it rather than let go. above: how high a point is over the ground, None through one's own eyes, where nothing of the ground is minded.
    fn wield(
        &mut self,
        m: &mut [Transform3D; J],
        st: Option<&Stroke>,
        on: bool,
        above: Option<&dyn Fn(Vector3) -> f32>,
        dt: f32,
    ) {
        let a = &ARMS[self.now[0] as usize - 1];
        let wrist = m[W1] * v3(PIVOT[W1]);
        let elbow = m[FORER] * v3(PIVOT[FORER]);
        let mut b = m[W1].basis.orthonormalized();
        let [left, slip, ..] = self.slide;
        if let Some(above) = above {
            // It does not go through the ground, and what is brought down on it stays there.
            let tip = b * Vector3::FORWARD;
            let palm = wrist + strokes::grasp(tip, elbow - wrist) * PALM;
            let far = a.edge[1] + slip;
            let back = a.butt - slip;
            let face = if st.is_some_and(|s| s.trail == Trail::Face) { a.wide } else { 0.0 };
            let flat_ = Vector3::new(tip.x, 0.0, tip.z).length().max(0.2);
            let (reach, low) = if face > 0.0 {
                (far, above(palm + tip * far + b * Vector3::DOWN * face) - 0.04)
            } else {
                (far, above(palm + tip * far))
            };
            let butt = above(palm - tip * back);
            let hold = st.map_or(0.0, |s| {
                crate::noise::smooth(s.down[0] - 0.03, s.down[0], self.t)
                    * (1.0 - crate::noise::smooth(s.down[1] - 0.05, s.down[1], self.t))
            });
            let brace = hold > 0.0 && a.edge[1] > 1.5;
            let most = if self.low == SLIDE { 1.2 } else { 0.45 };
            let lift = |h: f32, r: f32, k: f32| ((-h) / (r * flat_)).clamp(-most, most) * k;
            let mut by = 0.0;
            if brace {
                by = -lift(butt, back, hold);
            } else {
                if hold > 0.0 {
                    by = lift(low, reach, if low < 0.0 { 1.0 } else { hold });
                } else if low < 0.03 && self.anim != DEAD {
                    by = lift(low - 0.03, reach, 1.0);
                }
                if butt < 0.0 && by == 0.0 {
                    by = -lift(butt, back, 1.0);
                }
            }
            if by != 0.0 {
                let ax = tip.cross(Vector3::UP);
                if ax.length() > 1e-3 {
                    let q = Basis::from_axis_angle(ax.normalized(), by);
                    b = q * b;
                    m[W1].basis = q * m[W1].basis;
                    m[W1].origin = wrist - m[W1].basis * v3(PIVOT[W1]);
                }
            }
        }
        let tip = b * Vector3::FORWARD;
        let hand = strokes::grasp(tip, elbow - wrist);
        let at = wrist + hand * PALM + tip * slip;
        // Through one's own eyes the other hand holds further up the haft, or it would never be in the picture.
        let left = if above.is_none() { left.min(slip - 0.24) } else { left };
        self.blade = Transform3D::new(b * edge_down(), at);
        self.fists[0] = Transform3D::new(hand, wrist - hand * v3(PIVOT[W1]));
        self.check[1] = (hand * Vector3::UP).angle_to(elbow - wrist);
        let (p0, p1, p2) = (v3(PIVOT[ARML]), v3(PIVOT[FOREL]), Vector3::new(-0.240, 0.815, -0.045));
        let g = self.grip.to(on as i32 as f32, 0.045, dt).clamp(0.0, 1.0);
        let rest = m[FOREL].basis;
        self.fists[1] = Transform3D::new(rest, m[FOREL] * p2 - rest * p2);
        self.check[0] = 0.0;
        self.check[2] = 0.0;
        if g < 0.002 {
            return;
        }
        let (sh, wr) = (m[ARML] * p0, m[FOREL] * p2);
        let (l1, l2) = ((p1 - p0).length(), (p2 - p1).length());
        let most = l1 + l2 - 0.012;
        let out = m[TORSO].basis * Vector3::new(-0.60, -0.75, 0.30);
        let mut el = m[FOREL] * p1;
        let mut place = at - tip * left;
        let mut lay = hand;
        let mut end = wr;
        for _ in 0..4 {
            lay = strokes::grasp(tip, el - end);
            let goal = place - lay * PALM_L;
            let o = goal - sh;
            let along = o.dot(tip);
            let half = (most * most - (o.length_squared() - along * along)).max(0.0).sqrt();
            let slid = along.clamp(-half, half) - along;
            place += tip * slid;
            let goal = wr.lerp(goal + tip * slid, g);
            let v = goal - sh;
            let d = v.length().clamp(0.12, most);
            let dir = if v.length() > 1e-3 { v.normalized() } else { Vector3::DOWN };
            let side = out - dir * out.dot(dir);
            let side = if side.length() > 1e-3 { side.normalized() } else { Vector3::DOWN };
            let cs = ((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)).clamp(-1.0, 1.0);
            el = sh + (dir * cs + side * (1.0 - cs * cs).sqrt()) * l1;
            end = sh + dir * d;
        }
        let swing = |now: Basis, from: Vector3, to: Vector3| {
            let (a, b) = (from.normalized(), to.normalized());
            let ax = a.cross(b);
            let l = ax.length();
            if l > 1e-5 {
                Basis::from_axis_angle(ax / l, l.atan2(a.dot(b))) * now
            } else {
                now
            }
        };
        let now = swing(m[ARML].basis, m[ARML].basis * (p1 - p0), el - sh).orthonormalized();
        m[ARML] = Transform3D::new(now, sh - now * p0);
        // The forearm carries two thirds of the turn of the hand, or the skin is wrung at the wrist.
        let now = swing(m[FOREL].basis, m[FOREL].basis * (p2 - p1), end - el).orthonormalized();
        let twist = (now.transposed() * lay).get_euler_with(EulerOrder::YXZ).y.clamp(-2.2, 2.2);
        let now = now * Basis::from_axis_angle((p1 - p2).normalized(), twist * 0.65 * g);
        m[FOREL] = Transform3D::new(now, el - now * p1);
        let fist = Basis::from_quaternion(now.get_quaternion().slerp(lay.orthonormalized().get_quaternion(), g));
        self.fists[1] = Transform3D::new(fist, end - fist * p2);
        let palm = end + fist * PALM_L - at;
        self.check[0] = (palm - tip * palm.dot(tip)).length();
        self.check[2] = (fist * Vector3::UP).angle_to(el - end);
    }
    /// The left hand holds on to whatever the right one swings: the arm is solved to reach a place on the handle.
    fn second_hand(&mut self, m: &mut [Transform3D; J], dt: f32) {
        let (at, on) = match (self.anim, self.tool) {
            (MINE, PICK) => (0.09, 1.0),
            (MINE, 2) => (-0.24, 1.0),
            (HEAVY, 1) if self.now[0] != 5 => (if self.now[0] == 1 { 0.088 } else { 0.055 }, 1.0),
            (AIM, 2) => (-0.20, 1.0),
            (KNEEL, STAKE) => (0.12, 1.0),
            (_, TABLETS) => (0.0, 1.0),
            _ => (0.0, 0.0),
        };
        let g = self.grip.to(on, 0.045, dt).clamp(0.0, 1.0);
        if g < 0.002 || on == 0.0 && self.grip.x < 0.01 {
            return;
        }
        if on > 0.0 {
            self.grab = at;
        }
        let tool = if self.tool == 1 { W1 } else { W2 };
        let hand = Vector3::new(
            0.240 + 2.0 * PALM.x - if self.tool == TABLETS { 0.24 } else { 0.0 },
            0.815,
            -0.045 + self.grab,
        );
        let wr = m[FOREL] * PALMS[0];
        let goal = wr.lerp(m[tool] * hand, g);
        reach(m, 0, goal);
    }
    /// Still what it was, though the hands do something else meanwhile? Nobody says so but the way they go: a slide has left the ground or has no way left, a wall was jumped off.
    fn goes_on(&self) -> bool {
        let v = self.vel;
        let (sy, cy) = self.face.x.sin_cos();
        let side = v.x * cy - v.z * sy;
        let sd = if self.low == WALL_L { -1.0 } else { 1.0 };
        if self.low == SLIDE {
            flat(v).length() > 4.0 && v.y < 3.0
        } else {
            flat(v).length() > 3.0 && side * sd > -1.8 && v.y < 5.5
        }
    }
    /// How steeply the ground goes up at the right hand, down is below nought.
    fn hill(&self, ground: Ground) -> f32 {
        let (p, r) = (self.pos, right(self.face.x) * 0.4);
        if (ground(p.x, p.z) - p.y).abs() > 0.45 * self.scale {
            return 0.0;
        }
        ((ground(p.x + r.x, p.z + r.z) - ground(p.x - r.x, p.z - r.z)) / 0.8).atan()
    }
    /// How the ground lies under somebody who slides over it, how a swimmer lies in the water, and how far the wall is beside whoever runs along it. was: how high they were.
    fn lie(&mut self, low: i32, was: f32, dt: f32, ground: Ground) {
        let (p, c) = (self.pos, self.scale);
        let f = fwd(self.face.x);
        let g = |v: Vector3| ground(p.x + v.x, p.z + v.z);
        let on = low == SLIDE && (g(Vector3::ZERO) - p.y).abs() < 0.45 * c;
        let want = if on {
            [((g(f * 0.4) - g(f * -0.4)) / 0.8).atan().clamp(-1.0, 1.0), self.hill(ground).clamp(-0.9, 0.9)]
        } else {
            [0.0; 2]
        };
        for (z, w) in self.slant.iter_mut().zip(want) {
            z.to(w, 0.045, dt);
        }
        if low == SWIM {
            // Nobody says how deep: as far down as they have come since the highest place, which is taken for the surface
            let v = self.vel;
            let far = flat(v).length();
            if self.since == 0.0 {
                self.pace = 0.0;
                self.deep = 0.0;
                self.under = 0.0;
                self.dive = Spring { x: 1.2, v: 0.0 };
            } else {
                self.deep = if self.gap > 0.0 { self.gap / c - AFLOAT } else { (self.deep - (p.y - was) / c).max(0.0) };
            }
            let steep = v.y.atan2(far.max(0.35)) * s(0.3, 1.2, v.length());
            let steep = if self.since < 0.4 { steep.max(-s(1.5, 6.0, far)) } else { steep };
            self.dive.to(steep.clamp(-1.45, 1.45), 0.10, dt); // who jumps in goes in with the feet
            let want = s(0.25, 0.85, self.deep)
                .max(s(0.45, 0.95, self.dive.x.abs()) * s(0.8, 2.0, v.length()) * (self.since > 0.25) as i32 as f32);
            self.under += (want - self.under) * (1.0 - (-dt * 7.0).exp());
            let sp = v.length();
            self.pace = (self.pace
                + dt / if sp < 1.8 { mix(2.3, 1.45, s(0.3, 1.8, sp)) } else { mix(1.45, 1.0, s(2.6, 5.0, sp)) })
            .fract();
        }
        if wall(low) {
            let sd = if low == WALL_L { -1.0 } else { 1.0 }; // A cliff leans: what is known is how far it is at the hip, the feet meet it sooner and the hand later.
            let (low, high) = (self.rock(sd, 0.0, SOLES, ground), self.rock(sd, 0.30, HAND, ground));
            let gap = if self.gap > 0.0 { self.gap / c } else { low.unwrap_or(BESIDE) };
            let rock = low.is_some_and(|x| x < gap + 0.05);
            let want = match low {
                Some(x) if rock => [x, high.unwrap_or(x + 0.3).clamp(x, x + 0.6)],
                _ => [gap; 2],
            };
            for (z, w) in self.beside.iter_mut().zip(want) {
                let w = w.clamp(0.14, 0.9);
                if self.since == 0.0 {
                    *z = Spring { x: w, v: 0.0 };
                }
                z.to(w, if rock { 0.012 } else { 0.06 }, dt);
            }
        }
    }
    /// How far a cliff is on that side: metres ahead of the body, at this height over the feet. None within a metre: something built, or nothing.
    fn rock(&self, sd: f32, ahead: f32, h: f32, ground: Ground) -> Option<f32> {
        let c = self.scale;
        let q = self.pos + fwd(self.face.x) * (ahead * c);
        let r = right(self.face.x) * (sd * c);
        let deep = |x: f32| ground(q.x + r.x * x, q.z + r.z * x) > q.y + h * c;
        (1..=20).map(|k| k as f32 * 0.05).find(|x| deep(*x)).map(|b| {
            let (mut a, mut b) = (b - 0.05, b);
            for _ in 0..4 {
                let m = (a + b) * 0.5;
                if deep(m) {
                    b = m;
                } else {
                    a = m;
                }
            }
            b
        })
    }
    /// How far the wall is at that height over the feet.
    fn wall_at(&self, y: f32) -> f32 {
        let [a, b] = [self.beside[0].x, self.beside[1].x];
        a + (b - a) * (y - SOLES) / (HAND - SOLES)
    }
    /// Steps on a wall. A foot that is set down stays at its place on the stones until it is lifted, as fast as they go: beyond 10 m/s the leaps get longer, not the steps quicker.
    fn on_wall(&mut self, low: i32, lv: Vector3, dt: f32, ground: Ground) -> ([Vector3; 2], [Basis; 2]) {
        let sd = if low == WALL_L { -1.0 } else { 1.0 };
        let c = self.scale;
        let way = Vector3::new(0.0, lv.y, lv.z) / c;
        let sp = way.length();
        let way = if sp > 0.5 { way / sp } else { Vector3::FORWARD };
        let far = mix(0.60, 1.02, s(2.0, 9.0, sp));
        let rate = (sp * 0.30 / far).min(3.0);
        let duty = (rate * far / sp.max(0.1)).clamp(0.02, 0.30);
        self.pace = (self.pace + rate * dt).fract();
        let climb = way.y.atan2(-way.z).clamp(-0.7, 0.7);
        let mut a = [Vector3::ZERO; 2];
        let mut b = [Basis::IDENTITY; 2];
        for i in 0..2 {
            let p = (self.pace + i as f32 * 0.5).fract();
            let near = (i == 0) == (sd < 0.0);
            let (u, out, th) = if p < duty {
                let k = p / duty;
                (0.42 - k, 0.0, mix(-0.12, 0.70, k * k))
            } else {
                let k = (p - duty) / (1.0 - duty);
                let e = k - (k * TAU).sin() * 0.11;
                (
                    e - 0.58,
                    (k * PI).sin().max(0.0).powf(1.2),
                    mix(1.05 * (1.0 - s(0.10, 0.60, k)), -0.12, s(0.5, 1.0, k)),
                )
            };
            let (sn, cs) = th.sin_cos();
            let (z, y) = if th > 0.0 {
                (0.13 - 0.13 * cs + ANKLE * sn, ANKLE * cs + 0.13 * sn)
            } else {
                (-0.09 + 0.09 * cs + ANKLE * sn, ANKLE * cs - 0.09 * sn)
            };
            let roll = sd * mix(1.05, 0.45, out);
            let up = Vector3::new(-roll.sin(), roll.cos(), 0.0);
            let rise = if near { 0.06 } else { 0.14 } + 0.22 * out;
            let at = way * (u * far + z) + up * y;
            let low = rise + at.y - y * roll.cos();
            let low = low.clamp(-0.4, 1.4);
            let wide = self.wall_at(low);
            let wide = self.rock(sd, -at.z, low, ground).filter(|x| (x - wide).abs() < 0.3).unwrap_or(wide);
            a[i] = Vector3::new(sd * (wide - 0.02 - out * if near { 0.12 } else { 0.24 }), rise, 0.0) + at;
            b[i] = Basis::from_axis_angle(Vector3::BACK, roll) * Basis::from_axis_angle(Vector3::RIGHT, climb - th);
        }
        (a, b)
    }
    /// Hands that hold on to something outside of the body: a cord, an edge, or a wall that they brush along.
    fn hold_on(&mut self, m: &mut [Transform3D; J], low: i32, had: [Basis; 4], dt: f32) {
        let k = s(
            0.0,
            match low {
                VAULT => 0.05,
                HANG => 0.13,
                _ => 0.09,
            },
            self.since,
        );
        let empty = self.tool == 0;
        let mut at = [None; 2];
        match low {
            HANG => {
                let y = CORD / self.size().1;
                at = [Some((Vector3::new(-0.02, y, -0.13), k)), Some((Vector3::new(0.02, y, 0.11), k))];
            }
            VAULT => {
                let e = self.edge;
                let g = k * s(-0.15, 0.12, e.y) * s(0.42, 0.15, e.z);
                for (i, a) in at.iter_mut().enumerate() {
                    if i == 0 || empty {
                        *a = Some((Vector3::new(if i == 0 { -0.23 } else { 0.23 }, e.y + 0.05, e.z), g));
                    }
                }
            }
            WALL_L | WALL_R if low == self.anim => {
                let i = (low == WALL_R) as usize;
                if empty || i == 0 && matches!(self.tool, 1 | 2 | PICK | JAWBONE) {
                    let sway = (self.pace * TAU).sin();
                    at[i] = Some((
                        Vector3::new(
                            (self.wall_at(HAND) - 0.02) * if i == 0 { -1.0 } else { 1.0 },
                            1.20 + 0.05 * sway,
                            -0.26 - 0.07 * sway,
                        ),
                        k * 0.95,
                    ));
                }
            }
            _ => {}
        }
        for (i, a) in at.into_iter().enumerate() {
            let Some((to, g)) = a else { continue };
            let [u, l] = [[ARML, FOREL], [ARMR, FORER]][i];
            let wr = m[l] * PALMS[i];
            reach(m, i, round(m[u] * v3(PIVOT[u]), wr, to, g));
            let real = [m[TORSO].basis.transposed() * m[u].basis, m[u].basis.transposed() * m[l].basis];
            for (n, j) in [u, l].into_iter().enumerate() {
                self.blend[j].hold(real[n], had[i * 2 + n], dt);
            }
        }
    }
    /// How tools are carried when you look past them yourself: ready, and lower while running.
    fn ready(&self, r: &mut [[f32; 3]; J]) {
        let u = self.run.x;
        let br = (self.life * 1.55).sin() * 0.012;
        match self.tool {
            1 => {
                r[ARMR] = [mix(0.62, 0.35, u) + br, mix(0.10, 0.45, u), 0.10];
                r[FORER][0] = mix(1.32, 1.55, u);
                r[W1] = [mix(-0.62, -0.95, u), 0.0, mix(0.10, 0.75, u)];
                r[ARML] = [0.55 - br, -0.35, -0.1];
                r[FOREL][0] = mix(1.25, 1.5, u);
            }
            2 | JAWBONE => {
                r[ARMR] = [mix(0.60, 0.40, u) + br, 0.10, 0.08];
                r[FORER][0] = 1.30;
                r[W2] = [if self.tool == 2 { -0.55 } else { -0.70 }, 0.0, 0.0];
                r[ARML] = [0.75 - br, -0.45, 0.0];
                r[FOREL][0] = 1.15;
            }
            LAMP => {
                r[ARMR] = [mix(0.68, 0.56, u) + br, 0.02, 0.10];
                r[FORER][0] = mix(1.22, 1.42, u);
                r[W2] = [mix(-1.62, -1.30, u), 0.06, 0.0];
                r[ARML] = [mix(0.86, 0.72, u) - br, -0.10, -0.02];
                r[FOREL][0] = mix(1.28, 1.40, u);
            }
            PICK => {
                r[ARMR] = [mix(0.62, 0.42, u) + br, 0.06, 0.08];
                r[FORER][0] = 1.30;
                r[W2] = [-0.75, 0.0, mix(0.0, 0.35, u)];
                r[ARML] = [0.72 - br, -0.50, 0.0];
                r[FOREL][0] = 1.15;
            }
            STAKE => {
                r[ARMR] = [0.70 + br, 0.0, 0.08];
                r[FORER][0] = 1.15;
                r[W2] = [-1.0, 0.0, 0.25];
                r[ARML] = [0.85 - br, -0.60, 0.0];
                r[FOREL][0] = 1.05;
            }
            TABLETS => {
                let a = mix(0.75, 0.65, u) + br;
                r[ARMR] = [a, 0.0, 0.12];
                r[FORER][0] = 1.0;
                r[W2] = [-0.80, 0.0, 0.0];
                r[ARML] = [a, 0.0, -0.12];
                r[FOREL][0] = 1.0;
            } // like an open book, and the middle of the picture stays free
            ARMFUL => {
                let a = mix(0.62, 0.52, u) + br;
                r[ARMR] = [a, 0.0, 0.16];
                r[FORER][0] = 1.12;
                r[ARML] = [a - br * 2.0, 0.0, -0.16];
                r[FOREL][0] = 1.12;
            }
            _ => {}
        }
    }
    /// Seen through your own eyes, whatever the hands hold follows the view: the arms hang from a neck that looks where you
    /// look. Empty hands stay with the body, and those that climb.
    fn arms_in_view(
        &mut self,
        m: &mut [Transform3D; J],
        r: &[[f32; 3]; J],
        q: &[Basis; J],
        yaw: f32,
        pitch: f32,
        dt: f32,
    ) {
        let busy = matches!(self.anim, LIGHT | HEAVY | BLOCK | MINE | PLACE | USE | SMITE | WAVE | CHEER | CALL)
            || self.tool != 0;
        let hold = if matches!(self.anim, DEAD | CLIMB) || !busy { 0.0 } else { 1.0 };
        let hold = self.hold.to(hold, if hold > 0.5 { 0.045 } else { 0.08 }, dt).clamp(0.0, 1.0);
        let want = wrap(yaw - self.face.x);
        self.sway[0].x = want - wrap(want - self.sway[0].x);
        self.sway[0].to(want, 0.022, dt);
        self.sway[1].to(pitch, 0.022, dt);
        // Swings keep a part of the turn of the body, else the blade would leave the picture.
        let own = if self.now[0] > 0 && self.tool == 1 {
            0.10
        } else {
            match self.anim {
                LIGHT => 0.22,
                HEAVY => 0.25,
                SMITE => 0.50,
                _ => 0.0,
            }
        };
        for (k, w) in
            [r[TORSO][0] * own * 0.5, (r[TORSO][1] + r[BODY][1]) * own, r[TORSO][2] * own].into_iter().enumerate()
        {
            self.swing[k].to(w, 0.014, dt);
        }
        self.jolt[0].to((-self.acc.y * 0.0015).clamp(-0.03, 0.025), 0.055, dt);
        self.jolt[1].to((flat(self.acc).dot(fwd(yaw)) * 0.0005).clamp(-0.01, 0.01), 0.07, dt);
        if hold < 0.002 {
            return;
        }
        let late = ((self.sway[0].x - want) * 0.5).clamp(-0.06, 0.06);
        let down = self.stow * self.stow * (3.0 - 2.0 * self.stow);
        let (ya, pi) =
            (want + late, pitch.clamp(-0.95, 1.1) + ((self.sway[1].x - pitch) * 0.5).clamp(-0.05, 0.05) - down * 0.55);
        let view = Basis::from_axis_angle(Vector3::UP, ya)
            * Basis::from_axis_angle(Vector3::RIGHT, pi)
            * Basis::from_axis_angle(Vector3::BACK, late * -0.5)
            * turn([self.swing[0].x, self.swing[1].x, self.swing[2].x]);
        let neck = v3(PIVOT[HEAD]);
        let at = m[TORSO] * neck;
        let body = m[TORSO].basis.orthonormalized().get_quaternion();
        let b = Basis::from_quaternion(body.slerp(view.orthonormalized().get_quaternion(), hold));
        let bob = (self.phase * TAU).sin() * 0.006 * s(0.5, 4.0, flat(self.vel).length());
        let up =
            Vector3::new(bob * 0.8, 0.055 + bob.abs() + self.jolt[0].x - down * 0.34, -0.05 + self.jolt[1].x) * hold;
        let frame = Transform3D::new(b, at + b * up - b * neck);
        for j in [ARML, FOREL, ARMR, FORER, W1, W2] {
            let p = v3(PIVOT[j]);
            let up = PARENT[j];
            m[j] = if up == TORSO { frame } else { m[up] } * Transform3D::new(q[j], p - q[j] * p);
        }
    }
}
/// The middle of each hand, in the rest pose.
const PALMS: [Vector3; 2] = [Vector3::new(-0.240, 0.815, -0.045), Vector3::new(0.240, 0.815, -0.045)];
/// From `a` to `b` around `c`, as a hand goes around its shoulder and never through it.
fn round(c: Vector3, a: Vector3, b: Vector3, k: f32) -> Vector3 {
    let (u, v) = (a - c, b - c);
    let (l, n) = (u.length().max(1e-3), v.length().max(1e-3));
    let ax = u.cross(v);
    let sn = ax.length() / (l * n);
    let by = sn.atan2(u.dot(v) / (l * n));
    let ax = if sn > 1e-3 { ax.normalized() } else { Vector3::RIGHT };
    c + Basis::from_axis_angle(ax, by * k) * (u / l) * mix(l, n, k)
}
/// Bends an arm so that its hand is at `goal`, or as near as it gets, elbow out and down. What it holds goes with it.
fn reach(m: &mut [Transform3D; J], i: usize, goal: Vector3) {
    let (a, b) = [(ARML, FOREL), (ARMR, FORER)][i];
    let sd = if i == 0 { -1.0 } else { 1.0 };
    let (p0, p1, p2) = (v3(PIVOT[a]), v3(PIVOT[b]), PALMS[i]);
    let held = [W1, W2].map(|j| m[b].affine_inverse() * m[j]);
    let (sh, el) = (m[a] * p0, m[b] * p1);
    let (l1, l2) = ((p1 - p0).length(), (p2 - p1).length());
    let v = goal - sh;
    let d = v.length().clamp(0.12, l1 + l2 - 0.012);
    let dir = if v.length() > 1e-3 { v.normalized() } else { Vector3::DOWN };
    let out = m[TORSO].basis * Vector3::new(0.60 * sd, -0.75, 0.30);
    let side = out - dir * out.dot(dir);
    let side = if side.length() > 1e-3 { side.normalized() } else { return };
    let cs = ((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)).clamp(-1.0, 1.0);
    let knee = sh + (dir * cs + side * (1.0 - cs * cs).sqrt()) * l1;
    let swing = |j: usize, from: Vector3, to: Vector3, m: &mut [Transform3D; J], at: Vector3| {
        let (x, y) = (from.normalized(), to.normalized());
        let ax = x.cross(y);
        let l = ax.length();
        if l > 1e-5 {
            m[j].basis = Basis::from_axis_angle(ax / l, l.atan2(x.dot(y))) * m[j].basis;
        }
        let now = m[j].basis.orthonormalized();
        m[j] = Transform3D::new(now, at - now * v3(PIVOT[j]));
    };
    swing(a, el - sh, knee - sh, m, sh);
    let bent = m[b].basis;
    swing(b, bent * (p2 - p1), sh + dir * d - knee, m, knee);
    if i == 1 {
        for (j, h) in [W1, W2].into_iter().zip(held) {
            m[j] = m[b] * h;
        }
    }
}
/// From the frame of a hand, where the edge looks down, to that of a model, where it looks to the right.
fn edge_down() -> Basis {
    Basis::from_axis_angle(Vector3::BACK, -PI * 0.5)
}
/// Where the beats of a quick blow stand in `tempo`: the fourth and fifth come after the heavy one and the special.
pub fn of_stage(stage: usize) -> usize {
    if stage < 3 {
        stage
    } else {
        stage + 2
    }
}
fn dir_len(v: Vector3, yaw: f32) -> f32 {
    v.dot(fwd(yaw))
}
/// Two bones from hip `h` to ankle `a`, knee towards `pole`. Returns both rotations, the knee and where the ankle ends up.
fn leg(h: Vector3, a: Vector3, pole: Vector3, i: usize) -> (Basis, Basis, Vector3, Vector3) {
    let (p0, p1, p2) = (v3(PIVOT[LEG[i][0]]), v3(PIVOT[LEG[i][1]]), v3(PIVOT[LEG[i][2]]));
    let (l1, l2) = ((p1 - p0).length(), (p2 - p1).length());
    let v = a - h;
    let full = l1 + l2 - 0.001;
    let soft = 0.028;
    let d = v.length().max(0.16);
    let d = if d > full - soft { full - soft * (-(d - full + soft) / soft).exp() } else { d }; // a leg eases into full stretch, so the knee never snaps
    let dir = if v.length() > 1e-4 { v.normalized() } else { Vector3::DOWN };
    let side = pole - dir * pole.dot(dir);
    let side = if side.length() > 1e-3 {
        side.normalized()
    } else {
        let z = Vector3::FORWARD - dir * Vector3::FORWARD.dot(dir);
        z.normalized()
    };
    let cs = ((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)).clamp(-1.0, 1.0);
    let sn = (1.0 - cs * cs).sqrt();
    let knee = h + (dir * cs + side * sn) * l1;
    let end = h + dir * d;
    let frame = |y: Vector3, f: Vector3| -> Basis {
        let y = y.normalized();
        let x = y.cross(f).normalized();
        Basis::from_cols(x, y, x.cross(y))
    };
    (
        frame(h - knee, side) * frame(p0 - p1, Vector3::FORWARD).transposed(),
        frame(knee - end, side) * frame(p1 - p2, Vector3::FORWARD).transposed(),
        knee,
        end,
    )
}

/// Everything the crowd does, see `crowd`: 24 drawings of every joint for each act, in the space of whoever does it. The movements are those above, done by one figure
/// on level ground; only what nobody else does is written here, as angles. Every clip runs in a circle. Also how many metres a clip of walking, running and sneaking goes.
pub fn bake() -> (Vec<[[Transform3D; J]; POSES]>, [f32; 3]) {
    const FINE: usize = 5;
    let dt = 1.0 / (RATE * FINE as f32);
    let level = |_: f32, _: f32| 0.0;
    let mut no = vec![];
    // A drawing taken apart: where the hips are and how every joint is turned against the one it hangs from. Only so can two of them be mixed without tearing.
    let apart = |m: &[Transform3D; J]| -> (Vector3, [Basis; J]) {
        (
            m[BODY] * v3(PIVOT[BODY]),
            std::array::from_fn(|j| if j == BODY { m[j].basis } else { m[PARENT[j]].basis.transposed() * m[j].basis }),
        )
    };
    let joined = |at: Vector3, q: &[Basis; J]| -> [Transform3D; J] {
        let mut m = [Transform3D::new(q[BODY], at - q[BODY] * v3(PIVOT[BODY])); J];
        for j in 1..J {
            let p = v3(PIVOT[j]);
            m[j] = m[PARENT[j]] * Transform3D::new(q[j], p - q[j] * p);
        }
        m
    };
    let between = |a: &[Transform3D; J], b: &[Transform3D; J], k: f32| {
        let ((a, q), (b, w)) = (apart(a), apart(b));
        joined(a.lerp(b, k), &std::array::from_fn(|j| exp(log(w[j] * q[j].transposed()) * k) * q[j]))
    };
    let someone = |anim: i32, v: f32| {
        let mut f = Fig::new(0, 1.0, 0, [0; WORN]);
        f.weapon = 0;
        f.tool = 0;
        f.life = 0.0;
        f.anim = anim;
        f.was = anim;
        f.speed = v;
        f
    };
    // From one set down of the left foot to another, the two within two seconds that are most alike. What is left between them is led back a little in every drawing.
    let mut goes = |anim: i32, v: f32| {
        let mut f = someone(anim, v);
        let mut all = vec![];
        let mut down = vec![];
        for _ in 0..(12.0 / dt) as usize {
            let was = f.foot[0].t;
            f.pos.z -= v * dt;
            f.animate(dt, true, &level, &mut no);
            if all.is_empty() && f.life < 2.0 {
                continue;
            }
            all.push(f.out);
            if was < 1.0 && f.foot[0].t >= 1.0 {
                down.push(all.len() - 1);
            }
        }
        let unlike = |a: usize, b: usize| {
            let ((h, q), (i, w)) = (apart(&all[a]), apart(&all[b]));
            (h - i).length() + (0..J).map(|j| log(q[j] * w[j].transposed()).length()).sum::<f32>()
        };
        let (mut a, mut b, mut least) = (0, 1, f32::MAX);
        for &x in &down {
            for &y in &down {
                let t = y.saturating_sub(x) as f32 * dt;
                if (1.2..=2.0).contains(&t) && unlike(x, y) < least {
                    (a, b, least) = (x, y, unlike(x, y));
                }
            }
        }
        let ((h0, q0), (h1, q1)) = (apart(&all[a]), apart(&all[b]));
        let clip: [[Transform3D; J]; POSES] = std::array::from_fn(|k| {
            let k = k as f32 / POSES as f32;
            let x = a as f32 + k * (b - a) as f32;
            let i = x as usize;
            let (h, q) = apart(&between(&all[i], &all[i + 1], x.fract()));
            joined(h + (h0 - h1) * k, &std::array::from_fn(|j| exp(log(q0[j] * q1[j].transposed()) * k) * q[j]))
        });
        (clip, (b - a) as f32 * dt * v)
    };
    let ((walk, w0), (run, w1), (sneak, w2)) = (goes(0, 1.3), goes(0, 5.0), goes(SNEAK, 1.0));
    let round = |mut c: [[Transform3D; J]; POSES]| {
        for i in 0..4 {
            let k = POSES - 4 + i;
            c[k] = between(&c[k], &c[0], (i + 1) as f32 / 5.0);
        }
        c
    };
    let mut stays = |anim: i32| {
        let mut f = someone(anim, 0.0);
        for _ in 0..FINE * 12 {
            f.animate(dt, true, &level, &mut no);
        }
        round(std::array::from_fn(|_| {
            let o = f.out;
            for _ in 0..FINE {
                f.animate(dt, true, &level, &mut no);
            }
            o
        }))
    };
    let (stand, kneel) = (stays(0), stays(KNEEL));
    // Up, and down again as high as `Person::high` throws them, and the knees take it.
    let jump = {
        let mut f = someone(0, 0.0);
        let mut n = vec![];
        for _ in 0..FINE * 12 {
            f.animate(dt, true, &level, &mut n);
        }
        round(std::array::from_fn(|k| {
            for i in 0..if k == 0 { 1 } else { FINE } {
                let t = if k == 0 { 0.0 } else { ((k - 1) * FINE + i + 1) as f32 * dt };
                let air = t < HOP;
                if (f.anim == FALL) != air {
                    f.anim = if air { FALL } else { 0 };
                    f.t = 0.0;
                }
                f.pos.y = if air { 4.9 * t * (HOP - t) } else { 0.0 };
                f.animate(dt, true, &level, &mut n);
            }
            f.out
        }))
    };
    // Other angles for some joints, the rest as in that clip. `hips`: how they lie and how far from where they are when somebody stands.
    let with = |c: &[[Transform3D; J]; POSES],
                hips: Option<([f32; 3], Vector3)>,
                a: &dyn Fn(f32) -> Vec<(usize, Basis)>|
     -> [[Transform3D; J]; POSES] {
        std::array::from_fn(|k| {
            let (mut at, mut q) = apart(&c[k]);
            if let Some((a, off)) = hips {
                at = v3(PIVOT[BODY]) + off;
                q[BODY] = turn(a);
            }
            for (j, b) in a((k as f32 / POSES as f32 * TAU).sin()) {
                q[j] = b;
            }
            joined(at, &q)
        })
    };
    let t = turn;
    let about = |a: f32| Basis::from_axis_angle(Vector3::UP, a);
    let sit = with(&stand, Some(([0.10, 0.0, 0.0], Vector3::new(0.0, -0.80, 0.0))), &|w| {
        vec![
            (TORSO, t([-0.22 + 0.012 * w, 0.0, 0.0])),
            (HEAD, t([0.06, 0.0, 0.0])),
            (LEGL, t([1.42, 0.75, 0.0]) * about(1.42)),
            (LEGR, t([1.42, -0.75, 0.0]) * about(-1.42)),
            (SHINL, t([-2.15, 0.0, 0.0])),
            (SHINR, t([-2.15, 0.0, 0.0])),
            (14, t([-0.5, 0.0, 0.0])),
            (15, t([-0.5, 0.0, 0.0])),
            (ARML, t([0.55, 0.20, -0.20])),
            (ARMR, t([0.55, -0.20, 0.20])),
            (FOREL, t([0.62, -0.3, 0.0])),
            (FORER, t([0.62, 0.3, 0.0])),
        ]
    });
    let lie = with(&stand, Some(([1.52, 0.0, 0.0], Vector3::new(0.0, -0.80, 0.0))), &|w| {
        vec![
            (TORSO, t([0.02 + 0.012 * w, 0.0, 0.0])),
            (HEAD, t([-0.12, 0.0, 0.0])),
            (LEGL, t([0.04, 0.0, -0.10])),
            (LEGR, t([0.42, 0.0, 0.08])),
            (SHINL, t([-0.04, 0.0, 0.0])),
            (SHINR, t([-0.86, 0.0, 0.0])),
            (14, t([-0.35, 0.0, 0.0])),
            (15, t([-0.05, 0.0, 0.0])),
            (ARML, t([0.12, 0.0, -0.30])),
            (ARMR, t([0.12, 0.0, 0.30])),
            (FOREL, t([1.25, -0.9, 0.0])),
            (FORER, t([1.25, 0.9, 0.0])),
        ]
    });
    let talk = with(&stand, None, &|w| {
        let z = 2.0 * w * w - 1.0;
        vec![
            (TORSO, t([-0.05, 0.08 * w, 0.0])),
            (HEAD, t([0.02 - 0.05 * z, -0.05 * w, 0.03 * w])),
            (ARMR, t([0.42 + 0.14 * w, 0.0, 0.14 + 0.06 * z])),
            (FORER, t([1.30 - 0.28 * w, 0.25 * z, 0.0])),
            (ARML, t([0.16, 0.0, -0.10])),
            (FOREL, t([0.95 + 0.05 * z, -0.45, 0.0])),
        ]
    });
    let hands = with(&stand, None, &|w| {
        vec![
            (TORSO, t([0.10 + 0.02 * w, 0.0, 0.03 * w])),
            (HEAD, t([0.22, 0.0, 0.0])),
            (ARML, t([2.65 + 0.06 * w, 0.0, -0.52 + 0.07 * w])),
            (ARMR, t([2.65 - 0.06 * w, 0.0, 0.52 + 0.07 * w])),
            (FOREL, t([0.28, 0.0, 0.0])),
            (FORER, t([0.28, 0.0, 0.0])),
        ]
    });
    let sing = with(&stand, None, &|w| {
        vec![
            (TORSO, t([0.03, 0.03 * w, 0.045 * w])),
            (HEAD, t([0.10 + 0.03 * w, 0.0, -0.02 * w])),
            (ARML, t([0.52 + 0.04 * w, 0.18, -0.16])),
            (ARMR, t([0.52 + 0.04 * w, -0.18, 0.16])),
            (FOREL, t([1.55, 0.0, 0.0])),
            (FORER, t([1.55, 0.0, 0.0])),
        ]
    });
    let carry = with(&walk, None, &|_| {
        vec![
            (ARML, t([0.50, -0.10, -0.16])),
            (ARMR, t([0.50, 0.10, 0.16])),
            (FOREL, t([1.02, -0.35, 0.0])),
            (FORER, t([1.02, 0.35, 0.0])),
        ]
    });
    // Signs, the whole of each from its first drawing on. Whoever has made it stands as before.
    let signs = |k: i32| {
        let mut f = someone(0, 0.0);
        let mut n = vec![];
        for _ in 0..FINE * 12 {
            f.animate(dt, true, &level, &mut n);
        }
        f.anim = WAVE + k;
        std::array::from_fn(|i| {
            for _ in 0..if i == 0 { 1 } else { FINE } {
                f.animate(if i == 0 { 1e-3 } else { dt }, true, &level, &mut n);
            }
            f.out
        })
    };
    let mut clips = vec![stand, walk, run, sit, talk, kneel, lie, jump, sneak, hands, sing, carry];
    for k in 0..5 {
        clips.push(signs(k));
    }
    (clips, [w0, w1, w2])
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeFigures {
    f: Vec<Fig>,
    bufs: Vec<Vec<f32>>,
    live: Vec<bool>,
    turned: Vec<i32>,
    parts: Vec<u8>,
    usual: [u8; WORN],
    view: (Vector3, f32, [f32; LEVELS - 2]),
    tex: Vec<f32>,
    rows: usize,
    born: u32,
    land: Option<Gd<NativeTerrain>>,
    steps: Vec<f32>,
    capes: Vec<Option<Box<Cape>>>,
    sheet: Vec<f32>,
    wind: Vector3,
    clock: f32,
    drawn: bool,
    arms: Vec<Rid>,
    racks: Vec<Vec<f32>>,
    hung: Vec<bool>,
    base: Base<RefCounted>,
}

#[godot_api]
impl NativeFigures {
    #[func]
    fn setup(&mut self, rows: i64) {
        self.drawn = true;
        self.parts = vec![0, 0, ON_BACK];
        self.bufs = vec![Vec::new(); 3 * LEVELS];
        self.live = vec![false; 3 * LEVELS];
        self.rows = rows as usize;
        self.tex = vec![0.0; self.rows * ROW];
        self.sheet = vec![0.0; (CAPES + 1) * POINTS * 4];
        let still = [Transform3D::IDENTITY; J];
        let mut c = Cape::new();
        for _ in 0..90 {
            c.step(&still, Transform3D::IDENTITY, 1.0, Vector3::ZERO, [0.0; 5], 1.0 / 60.0, crate::cloth::STEP);
        }
        c.write(Transform3D::IDENTITY, &mut self.sheet[..POINTS * 4]);
    }
    /// One more thing to wear -> its number. The meshes for `update` are LEVELS a number, in this order. flags: ON_HEAD, ON_BACK, SHADELESS.
    #[func]
    fn part(&mut self, flags: i64) -> i64 {
        if self.parts.len() > 250 {
            return 0;
        }
        self.parts.push(flags as u8);
        self.bufs.extend((0..LEVELS).map(|_| Vec::new()));
        self.live.extend([false; LEVELS]);
        self.parts.len() as i64 - 1
    }
    /// What every pilgrim has on who was not told otherwise.
    #[func]
    fn usual(&mut self, wears: PackedInt32Array) {
        self.usual = self.worn(&wears);
    }
    /// wears: up to six numbers from `part`. guise: row of the colours and proportions in Mats.guise. tall and broad: 1 is the common measure.
    #[func]
    fn dress(&mut self, i: i64, wears: PackedInt32Array, guise: i64, tall: f32, broad: f32) {
        let w = self.worn(&wears);
        let Some(f) = self.f.get_mut(i as usize) else { return };
        let ok = |v: f32| if v.is_finite() { v.clamp(0.8, 1.25) } else { 1.0 };
        f.wears = w;
        f.guise = guise.clamp(0, 255) as u16;
        f.tall = ok(tall);
        f.broad = ok(broad);
    }
    /// Is this frame a new drawing? `rate`: drawings a second, 0 for as many as there are frames. Takes real time, so poses change as
    /// often when the world is slowed down.
    #[func]
    fn draw(&mut self, real: f32, rate: f32) {
        self.clock += real;
        if rate <= 0.0 {
            self.drawn = true;
            return;
        }
        self.drawn = self.clock * rate >= 1.0;
        if self.drawn {
            self.clock = (self.clock - 1.0 / rate).clamp(0.0, 1.0 / rate);
        }
    }
    /// What the blades leave in the air: points, uv (x: age, y: from the guard to the tip), colour (r: 1 for a house's knight, b: what is set into the weapon, a fifteenth for each number of Data.IMBUE) and
    /// triangles. Empty when nobody cuts.
    #[func]
    fn arcs(&self) -> VarArray {
        let (mut p, mut u, mut c, mut idx) = (Vec::new(), Vec::new(), Vec::new(), Vec::new());
        for f in &self.f {
            let n = f.arc.len();
            if !f.alive || n < 2 {
                continue;
            }
            let col = Color::from_rgba(
                (f.model != 0) as i32 as f32,
                (f.anim == HEAVY) as i32 as f32,
                (if f.now[0] > 0 && f.heat > 0.0 && f.glow[0] > 0 {
                    if f.glow[1] > 0 {
                        f.glow[1]
                    } else {
                        f.glow[0]
                    }
                } else {
                    (f.cols[0].fract() > 0.1) as u8
                }) as f32
                    / 15.0,
                1.0,
            );
            let at = |i: i32| f.arc[i.clamp(0, n as i32 - 1) as usize];
            let first = p.len() as i32;
            let mut rows = 0;
            let cr = |a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: f32| {
                (b * 2.0
                    + (c - a) * t
                    + (a * 2.0 - b * 5.0 + c * 4.0 - d) * (t * t)
                    + (b * 3.0 - a - c * 3.0 + d) * (t * t * t))
                    * 0.5
            };
            for i in 0..n as i32 - 1 {
                let (e0, e1, e2, e3) = (at(i - 1), at(i), at(i + 1), at(i + 2));
                let last = i == n as i32 - 2;
                for k in 0..if last { 7 } else { 6 } {
                    let t = k as f32 / 6.0;
                    let (a, b) = (cr(e0.a, e1.a, e2.a, e3.a, t), cr(e0.b, e1.b, e2.b, e3.b, t));
                    let age = mix(e1.age, e2.age, t) / ARC;
                    p.push(a);
                    p.push(b);
                    u.push(Vector2::new(age, 0.0));
                    u.push(Vector2::new(age, 1.0));
                    c.push(col);
                    c.push(col);
                    rows += 1;
                }
            }
            for r in 0..rows - 1 {
                let i = first + r * 2;
                idx.extend_from_slice(&[i, i + 1, i + 2, i + 1, i + 3, i + 2]);
            }
        }
        let mut o = VarArray::new();
        if p.is_empty() {
            return o;
        }
        o.push(&PackedVector3Array::from(p.as_slice()).to_variant());
        o.push(&PackedVector2Array::from(u.as_slice()).to_variant());
        o.push(&PackedColorArray::from(c.as_slice()).to_variant());
        o.push(&PackedInt32Array::from(idx.as_slice()).to_variant());
        o
    }
    /// The clips of the crowd as a picture of half floats: a row for each drawing, three texels for each joint, the rows of its matrix. See `bake` above.
    #[func]
    fn bake() -> PackedByteArray {
        let b: Vec<u8> = bake()
            .0
            .iter()
            .flatten()
            .flatten()
            .flat_map(|m| {
                let (r, o) = (m.basis.rows, m.origin);
                [[r[0].x, r[0].y, r[0].z, o.x], [r[1].x, r[1].y, r[1].z, o.y], [r[2].x, r[2].y, r[2].z, o.z]]
            })
            .flatten()
            .flat_map(crate::terrain::half)
            .collect();
        PackedByteArray::from(b)
    }
    /// How many metres a clip of walking, running and sneaking goes. The crowd is reckoned with `crowd::WAY`, so for tests.
    #[func]
    fn paces() -> Vector3 {
        v3(bake().1)
    }
    #[func]
    fn lasts() -> PackedFloat32Array {
        PackedFloat32Array::from(LASTS.as_slice())
    }
    #[func]
    fn reckoned() -> Vector3 {
        v3(crate::crowd::WAY)
    }
    #[func]
    fn blow(&mut self, wind: Vector3) {
        self.wind = wind;
    }
    /// Cape points for the shader, one row of texels per cape.
    #[func]
    fn capes(&self) -> PackedByteArray {
        let b: Vec<u8> = self.sheet.iter().flat_map(|v| v.to_le_bytes()).collect();
        PackedByteArray::from(b)
    }
    /// How deep the cape of figure i is inside its body, and how far it is stretched. For tests.
    #[func]
    fn cape_state(&self, i: i64) -> Vector4 {
        match (self.capes.get(i as usize), self.f.get(i as usize)) {
            (Some(Some(c)), Some(f)) => {
                let (a, b) = (c.inside(f.scale), c.stretch(f.scale));
                Vector4::new(a.0, b.0, (a.1 * 1000 + a.2) as f32, b.1 as f32)
            }
            _ => Vector4::ZERO,
        }
    }
    /// A place on the cape of figure i, see `Cape::sewn`, or on its girdle where no cape hangs.
    #[func]
    fn behind(&self, i: i64) -> Transform3D {
        let Some(f) = self.f.get(i as usize) else { return Transform3D::IDENTITY };
        if let Some(Some(c)) = self.capes.get(i as usize) {
            return c.sewn(7, f.scale) * Transform3D::new(Basis::IDENTITY, Vector3::new(0.0, 0.0, 0.03));
        }
        self.joint(i, 1) * Transform3D::new(Basis::IDENTITY, Vector3::new(0.0, 0.06, 0.155))
    }
    /// The batches that draw weapons: three for each in the order of `arms::ARMS`, the whole model, the plain one, and the plain one as a shadow.
    #[func]
    fn armoury(&mut self, meshes: Array<Rid>) {
        self.arms = meshes.iter_shared().collect();
        self.racks = vec![Vec::new(); self.arms.len()];
        self.hung = vec![false; self.arms.len()];
    }
    /// Gives somebody a weapon: 0 none, then 1 sword, 2 Gideon's, 3 Abishai's spear, 4 rock breaker, 5 Rahab's Fang, tier 1 to 5. It is drawn in the hand while `put` says 1, else on the back.
    #[func]
    fn bear(&mut self, i: i64, weapon: i64, tier: i64) {
        if let Some(f) = self.f.get_mut(i as usize) {
            let w = weapon.clamp(0, ARMS.len() as i64) as u8;
            f.has = [w, tier.clamp(1, 5) as u8];
        }
    }
    /// What is put into it, 0 for nothing, see shaders/arm.gdshader, and how strongly it shows, 0 to 1.
    /// What only this weapon can is going on: its kind, 0 for nothing. Call before `put`.
    #[func]
    fn only(&mut self, i: i64, kind: i64) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.only = kind.clamp(0, 255) as u8;
        }
    }
    #[func]
    fn imbue(&mut self, i: i64, first: i64, second: i64, strength: f32) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.glow = [first.clamp(0, 15) as u8, second.clamp(0, 15) as u8];
            f.heat = if strength.is_finite() { strength.clamp(0.0, 1.0) } else { 0.0 };
        }
    }
    /// Which quick blow of the weapon they are in or were last: 0, 1, 2, with the fang up to 4. Counted here, from how soon one follows the other.
    #[func]
    fn stage(&self, i: i64) -> i64 {
        self.f.get(i as usize).map_or(0, |f| f.stage as i64)
    }
    /// The next quick blow is this one, whatever came before.
    #[func]
    fn lead(&mut self, i: i64, stage: i64) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.next = stage as i32;
        }
    }
    /// Where the edge of their weapon begins and ends in the world, as it is drawn. Empty without one.
    #[func]
    fn edge(&self, i: i64) -> PackedVector3Array {
        let mut o = PackedVector3Array::new();
        if let Some(f) = self.f.get(i as usize) {
            if f.now[0] > 0 {
                let [a, b] = ARMS[f.now[0] as usize - 1].edge;
                let w = f.drawn(1.0);
                o.push(w * Vector3::new(0.0, 0.0, -a));
                o.push(w * Vector3::new(0.0, 0.0, -b));
            }
        }
        o
    }
    /// The light round a blade: guard, tip, half its width as an arrow, and how far its middle is bowed out. A hammer's is the face that strikes.
    #[func]
    fn blade(&self, i: i64) -> PackedVector3Array {
        let mut o = PackedVector3Array::new();
        let Some(f) = self.f.get(i as usize) else { return o };
        if f.now[0] == 0 {
            return o;
        }
        let k = f.now[0] as usize - 1;
        let ([a, b], (x0, x1, half)) = (
            ARMS[k].edge,
            [(0.0, 0.0, 0.042), (0.0, 0.0, 0.050), (0.0, 0.0, 0.044), (0.165, 0.165, 0.055), (-0.004, 0.066, 0.020)][k],
        );
        let w = f.drawn(1.0);
        o.push(w * Vector3::new(x0, 0.0, -a));
        o.push(w * Vector3::new(x1, 0.0, -b));
        o.push(w.basis * Vector3::new(half, 0.0, 0.0));
        o.push(w.basis * Vector3::new(if k == 4 { -0.031 } else { 0.0 }, 0.0, 0.0));
        o
    }
    /// How far the left palm is from the haft in metres, and how far the right and the left wrist are bent. For tests.
    #[func]
    fn grips(&self, i: i64) -> Vector3 {
        self.f.get(i as usize).map_or(Vector3::ZERO, |f| Vector3::new(f.check[0], f.check[1], f.check[2]))
    }
    #[func]
    fn walk_on(&mut self, land: Gd<NativeTerrain>) {
        self.land = Some(land);
    }
    /// Reserve a figure. model: 0 worker, 1 trooper, 2 champion. Returns its slot, or -1 when full.
    #[func]
    fn spawn(&mut self, model: i64, scale: f32) -> i64 {
        self.born = self.born.wrapping_add(1);
        let n = Fig::new(model as u8, scale, self.born, if model == 0 { self.usual } else { [0; WORN] });
        if let Some(i) = self.f.iter().position(|f| !f.alive) {
            self.f[i] = n;
            if let Some(c) = self.capes.get_mut(i) {
                *c = None;
            }
            return i as i64;
        }
        if self.f.len() >= self.rows {
            return -1;
        }
        self.f.push(n);
        self.f.len() as i64 - 1
    }
    fn worn(&self, wears: &PackedInt32Array) -> [u8; WORN] {
        let mut w = [0; WORN];
        for (o, &p) in w.iter_mut().zip(wears.as_slice()) {
            *o = if p > 2 && (p as usize) < self.parts.len() { p as u8 } else { 0 };
        }
        w
    }
    #[func]
    fn release(&mut self, i: i64) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.alive = false;
        }
    }
    /// Take over someone's body and motion, for the moment they fall.
    #[func]
    fn adopt(&mut self, i: i64, from: i64) {
        let Some(o) = self.f.get(from as usize).cloned() else { return };
        let Some(f) = self.f.get_mut(i as usize) else { return };
        let (seed, alive) = (f.seed, f.alive);
        *f = o;
        f.seed = seed;
        f.alive = alive;
    }
    /// What they stand on has moved like this since the last frame and took them along: planted feet, cloak and the trail of a blade keep
    /// their place on it. Before `put`, whose place is where they are now.
    #[func]
    fn carry(&mut self, i: i64, by: Transform3D) {
        let Some(f) = self.f.get_mut(i as usize) else { return };
        if !by.is_finite() {
            return;
        }
        let z = by.basis * Vector3::BACK;
        let turn = z.x.atan2(z.z);
        f.pos = by * f.pos;
        f.last = by * f.last;
        f.vel = by.basis * f.vel;
        f.acc = by.basis * f.acc;
        f.yaw += turn;
        f.face.x += turn;
        for e in &mut f.arc {
            e.a = by * e.a;
            e.b = by * e.b;
        }
        for o in &mut f.foot {
            let y = o.at.y;
            o.at = by * o.at;
            o.from = by * o.from;
            o.to = by * o.to;
            o.yaw += turn;
            o.yaw0 += turn;
            let up = o.at.y - y;
            o.floor += up;
            o.y.x += up;
        }
        if let Some(Some(c)) = self.capes.get_mut(i as usize) {
            c.carry(by);
        }
    }
    /// yaw: where the body faces. look: where the eyes go. speed 0 while the ground moves means being carried.
    /// weapon: 0 none, 1 blade, 2 tool or gun. house and flash go to the shader, a quarter more on the house sets the blade on fire.
    #[func]
    fn put(
        &mut self,
        i: i64,
        pos: Vector3,
        yaw: f32,
        look: f32,
        anim: i64,
        speed: f32,
        pitch: f32,
        weapon: i64,
        house: f32,
        flash: f32,
    ) {
        let Some(f) = self.f.get_mut(i as usize) else { return };
        let anim = anim as i32;
        let ok = |v: f32, old: f32| if v.is_finite() { v } else { old };
        let pos = if pos.is_finite() { pos } else { f.pos };
        let (yaw, look, speed, pitch, flash) =
            (ok(yaw, f.yaw), ok(look, f.look), ok(speed, 0.0), ok(pitch, 0.0), ok(flash, 0.0)); // one bad number, and somebody would vanish
                                                                                                // What only the weapon can is no action of its own: it lies over whatever they do, as long as the second byte says so.
        let sign = f.only as i32 - MIME;
        let anim = if (0..LASTS.len() as i32).contains(&sign) {
            if anim == 0 {
                WAVE + sign
            } else {
                anim
            }
        } else if f.only > 0 && f.has[0] > 0 && !matches!(anim, DEAD | STAGGER) {
            ONLY
        } else {
            anim
        };
        if anim != f.anim {
            if !arms(anim) {
                f.gap = 0.0;
            }
            f.anim = anim;
            f.t = if anim == CARRIED { 1.0 } else { 0.0 };
            if anim == LIGHT || anim == STAGGER {
                f.combo += 1;
            }
            f.blow();
        }
        f.pos = pos;
        f.yaw = yaw;
        f.look = look;
        f.speed = speed;
        f.eye = pitch;
        f.weapon = weapon as i32;
        f.cols = [house, flash, speed];
    }
    /// How far it is to what they hold on to, for whoever knows, after `put`: metres from the feet sideways to the wall they run along, or up to the edge they vault
    /// over, at this moment. For a swimmer the metres from the feet up to the water. Without it a cliff is found by itself, a wall is taken to be near, an edge as high as they
    /// rise, and the surface where a swimmer was highest.
    #[func]
    fn meet(&mut self, i: i64, gap: f32) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.gap = if gap.is_finite() { gap } else { 0.0 };
        }
    }
    /// Seen through this one's own eyes: where they look. Call every frame, `on` false for everybody else.
    #[func]
    fn eyes(&mut self, i: i64, on: bool, yaw: f32, pitch: f32) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.eyes = if on && yaw.is_finite() && pitch.is_finite() { Some((yaw, pitch)) } else { None };
            if !on {
                f.hold = Spring::default();
            }
        }
    }
    /// From the feet to the base of the skull, as last posed.
    #[func]
    fn neck(&self, i: i64) -> Vector3 {
        self.f.get(i as usize).map_or(Vector3::UP * 1.58, |f| {
            Basis::from_axis_angle(Vector3::UP, f.face.x) * (f.out[TORSO] * v3(PIVOT[HEAD])) * f.scale
                + Vector3::UP * f.step_y.x
        })
    }
    /// Your own eye goes after the neck, up and down more slowly than aside: steps are not for the stomach.
    #[func]
    fn head(eye: Vector3, neck: Vector3, dt: f32) -> Vector3 {
        let k = 1.0 - (-dt * 11.0).exp();
        let d = neck - eye;
        let up = 1.0 - (-dt * if d.y.abs() < 0.12 { 4.0 } else { 9.0 }).exp();
        eye + Vector3::new(d.x * k, d.y * up, d.z * k)
    }
    /// The same action again, from the start. Whoever is carried kicks.
    #[func]
    fn restart(&mut self, i: i64) {
        if let Some(f) = self.f.get_mut(i as usize) {
            f.t = 0.0;
            f.combo += 1;
            f.was = -1;
            f.blow();
        }
    }
    /// Seconds from the start of a quick and of a heavy cut until the edge meets what stands before you.
    #[func]
    fn meets() -> Vector2 {
        Vector2::new(strokes::LIGHT_HIT, strokes::HEAVY_HIT)
    }
    /// Whatever of them could reach into water: [key, x, y, z, radius] for feet, shins, hands and the blade of everyone within `reach`. The key tells limbs apart from picture to picture.
    #[func]
    fn limbs(&self, p: Vector3, reach: f32) -> PackedFloat32Array {
        let mut r = vec![];
        for (i, f) in self.f.iter().enumerate() {
            if !f.alive
                || borne(f.anim)
                || matches!(f.anim, SIT | POUND)
                || (f.pos - p).length_squared() > reach * reach
            {
                continue;
            }
            let w = Transform3D::new(
                Basis::from_axis_angle(Vector3::UP, f.face.x)
                    * Basis::from_scale(Vector3::new(f.scale, f.scale, f.scale)),
                f.pos + Vector3::UP * f.step_y.x,
            );
            let mut add = |j: usize, p: Vector3, wide: f32| {
                r.extend_from_slice(&[(i * 16 + j) as f32 + if j >= 6 { 4096.0 } else { 0.0 }, p.x, p.y, p.z, wide])
            };
            for (n, (shin, foot)) in [(SHINL, 14), (SHINR, 15)].into_iter().enumerate() {
                let (a, b) = (w * (f.out[shin] * v3(PIVOT[shin])), w * (f.out[foot] * v3(PIVOT[foot])));
                add(n, b, 0.10);
                add(n + 2, a.lerp(b, 0.5), 0.09);
            }
            add(4, w * (f.out[TORSO] * Vector3::new(0.0, 1.0, 0.0)), 0.20);
            for (n, (j, x)) in [(FOREL, -0.24), (FORER, 0.24)].into_iter().enumerate() {
                add(6 + n, w * (f.out[j] * Vector3::new(x, 0.84, -0.03)), 0.08);
            }
            if f.tool == 1 && f.now[0] > 0 {
                let [a, b] = ARMS[f.now[0] as usize - 1].edge;
                for n in 0..3 {
                    add(8 + n, f.hand * Vector3::new(0.0, 0.0, -mix(a, b, 0.2 + n as f32 * 0.4)), 0.05);
                }
            } else if f.weapon == 1 && f.hand.is_finite() {
                for (n, l) in [0.28f32, 0.47, 0.66].into_iter().enumerate() {
                    add(8 + n, f.hand * Vector3::new(0.0, 0.0, -l), 0.05);
                }
            }
        }
        PackedFloat32Array::from(r)
    }
    #[func]
    fn hand(&self, i: i64) -> Transform3D {
        self.f.get(i as usize).map_or(Transform3D::IDENTITY, |f| f.hand)
    }
    /// Joint `j` in the world, for tests.
    #[func]
    fn joint(&self, i: i64, j: i64) -> Transform3D {
        let f = &self.f[i as usize];
        let c = f.scale;
        let w = Transform3D::new(
            Basis::from_axis_angle(Vector3::UP, f.face.x) * Basis::from_scale(Vector3::new(c, c, c)),
            f.pos + Vector3::UP * f.step_y.x,
        );
        let m = f.out[j as usize];
        w * Transform3D::new(m.basis, m * v3(PIVOT[j as usize]))
    }
    /// Joint `j` as it is drawn, in the proportions of whoever it is: for what sits on it.
    #[func]
    fn shown(&self, i: i64, j: i64) -> Transform3D {
        let Some(f) = self.f.get(i as usize) else { return Transform3D::IDENTITY };
        let (c, up) = f.size();
        let j = (j as usize).min(J - 1);
        let m = f.out[j];
        Transform3D::new(
            Basis::from_axis_angle(Vector3::UP, f.face.x) * Basis::from_scale(Vector3::new(c, up, c)),
            f.pos + Vector3::UP * f.step_y.x,
        ) * Transform3D::new(m.basis, m * v3(PIVOT[j]))
    }
    /// Every foot set down in the last update: slot, x, y, z, direction, speed, 1 if sneaking.
    #[func]
    fn landed(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(self.steps.as_slice())
    }
    /// Who is drawn how. ahead: where the camera looks, wide: tangent of half its view, corners included. to: metres up to which
    /// each of the meshes is drawn, the finest first, the last but one from there on. The very last only casts shadows.
    #[func]
    fn watch(&mut self, ahead: Vector3, wide: f32, to: PackedFloat32Array) {
        self.view = (ahead, wide, std::array::from_fn(|k| to.get(k).map_or(0.0, |m| m * m)));
    }
    /// Which meshes somebody wears since the last time this was asked and nobody did before, or the other way round: the numbers as in `update`, or -1 - the number in
    /// `armoury`. Each name turns one from shown to hidden and back. Godot draws an empty MultiMesh all the same, once for each surface and each shadow.
    #[func]
    fn turned(&mut self) -> PackedInt32Array {
        PackedInt32Array::from(std::mem::take(&mut self.turned))
    }
    /// Animate everyone near the camera, upload instance buffers, and return the joint texture data.
    #[func]
    fn update(&mut self, dt: f32, cam: Vector3, radius: f32, meshes: Array<Rid>, capacity: i64) -> PackedByteArray {
        let cap = capacity as usize;
        for b in &mut self.bufs {
            b.clear();
        }
        for b in &mut self.racks {
            b.clear();
        }
        let r2 = radius * radius;
        let mut row = 0usize;
        self.steps.clear();
        let mut made = Vec::new();
        if self.capes.len() < self.f.len() {
            self.capes.resize_with(self.f.len(), || None);
        }
        let mut hang: Vec<(usize, usize, Transform3D)> = Vec::new();
        let drawn = self.drawn;
        let parts = std::mem::take(&mut self.parts);
        let land = self.land.as_ref().map(|l| l.bind());
        let ground = |x: f32, z: f32| land.as_ref().map_or(0.0, |l| l.height(x, z));
        for (i, f) in self.f.iter_mut().enumerate() {
            if !f.alive {
                continue;
            }
            let away = (f.pos - cam).length_squared();
            if away > r2 {
                f.fresh = true;
                self.capes[i] = None;
                continue;
            }
            made.clear();
            f.animate(dt.clamp(1e-4, 0.1), drawn, &ground, &mut made);
            if !f.out.iter().all(|m| m.is_finite()) || !f.face.x.is_finite() {
                f.reset();
                made.clear();
                f.animate(1e-3, true, &ground, &mut made);
            } // must not happen, but nobody disappears for good
            for s in made.chunks(6) {
                self.steps.push(i as f32);
                self.steps.extend_from_slice(s);
            }
            let base = &mut self.tex[row * ROW..(row + 1) * ROW];
            base[J * 12] = if f.armed().is_some() { 0.0 } else { f.tool as f32 };
            base[J * 12 + 1] = if f.eyes.is_none() {
                0.0
            } else if matches!(f.anim, CLIMB | WAVE | CHEER | CALL) {
                2.0
            } else {
                f.armed().is_some() as i32 as f32
            };
            for j in 0..J {
                let mut o = f.out[j];
                if (j == W1 || j == W2) && f.eyes.is_none() {
                    let k = 1.0 - f.stow.powi(3);
                    o = o * Transform3D::new(Basis::from_scale(Vector3::new(k, k, k)), v3(PIVOT[j]) * (1.0 - k));
                }
                if j == W1 || j == W2 {
                    o = o * Transform3D::new(Basis::IDENTITY, PALM);
                }
                if j == W1 {
                    let p = v3(PIVOT[W1]);
                    let z = Basis::from_axis_angle(Vector3::BACK, PI * 0.5);
                    o = o * Transform3D::new(z, p - z * p);
                } // the model lies flat in the fist, a hand holds a blade edge down
                let q = &mut base[j * 12..j * 12 + 12];
                for a in 0..3 {
                    let w = o.basis.rows[a];
                    q[a * 4] = w.x;
                    q[a * 4 + 1] = w.y;
                    q[a * 4 + 2] = w.z;
                    q[a * 4 + 3] = [o.origin.x, o.origin.y, o.origin.z][a];
                }
            }
            for (n, o) in f.fists.iter().enumerate() {
                let at = J * 12 + 4 + n * 12;
                let q = &mut base[at..at + 12];
                for a in 0..3 {
                    let w = o.basis.rows[a];
                    q[a * 4] = w.x;
                    q[a * 4 + 1] = w.y;
                    q[a * 4 + 2] = w.z;
                    q[a * 4 + 3] = [o.origin.x, o.origin.y, o.origin.z][a];
                }
            }
            let (ahead, wide, to) = self.view;
            let d = f.pos + Vector3::UP * f.scale - cam;
            let along = d.dot(ahead);
            let seen = wide <= 0.0
                || along > -3.0
                    && (d.length_squared() - along * along).max(0.0).sqrt()
                        < along.max(0.0) * wide + 3.0 * (1.0 + wide);
            let (sy, cy) = f.face.x.sin_cos();
            let (c, up) = f.size();
            let y = f.pos.y + f.step_y.x;
            let mut slot = 0;
            let cloaked =
                parts[f.model as usize] & ON_BACK != 0 || f.wears.iter().any(|&w| parts[w as usize] & ON_BACK != 0);
            if cloaked && away < CAPE_NEAR * CAPE_NEAR && (seen || away < 144.0) && hang.len() < CAPES {
                slot = hang.len() + 1;
                hang.push((
                    i,
                    slot,
                    Transform3D::new(
                        Basis::from_axis_angle(Vector3::UP, f.face.x) * Basis::from_scale(Vector3::new(c, up, c)),
                        Vector3::new(f.pos.x, y, f.pos.z),
                    ),
                ));
            } else {
                self.capes[i] = None;
            }
            let me = [
                cy * c,
                0.0,
                sy * c,
                f.pos.x,
                0.0,
                up,
                0.0,
                y,
                -sy * c,
                0.0,
                cy * c,
                f.pos.z,
                row as f32,
                f.cols[0] + (slot * 8 + f.guise as usize * 256) as f32,
                f.cols[1],
                if f.anim == DEAD && f.model != 0 { -1.0 - (f.t - 0.25).max(0.0) } else { f.cols[2] },
            ];
            let level = if wide <= 0.0 { 0 } else { to.iter().position(|&m| away < m).unwrap_or(LEVELS - 2) };
            if f.now[0] > 0
                && !self.racks.is_empty()
                && (f.tool == 1 || f.eyes.is_none() && !matches!(f.anim, SIT | POUND | REST))
            {
                let k = (f.now[0] as usize - 1) * 3;
                let w = f.drawn(if f.eyes.is_some() { 1.0 } else { 1.0 - f.stow.powi(3) });
                let o = w.origin;
                let r = w.basis.rows;
                let one = [
                    r[0].x,
                    r[0].y,
                    r[0].z,
                    o.x,
                    r[1].x,
                    r[1].y,
                    r[1].z,
                    o.y,
                    r[2].x,
                    r[2].y,
                    r[2].z,
                    o.z,
                    f.now[1] as f32,
                    (f.glow[0] + f.glow[1] * 16) as f32,
                    f.heat,
                    f.cols[1],
                ];
                if one.iter().all(|v| v.is_finite()) {
                    for n in [
                        if !seen {
                            9
                        } else if level <= 1 {
                            0
                        } else {
                            1
                        },
                        2,
                    ] {
                        if n < 3 && self.racks[k + n].len() < cap * 16 {
                            self.racks[k + n].extend_from_slice(&one);
                        }
                    }
                }
            }
            for m in std::iter::once(f.model).chain(f.wears.iter().copied().filter(|&w| w > 0)) {
                let flags = parts[m as usize];
                let mut put = |k: usize| {
                    let b = &mut self.bufs[m as usize * LEVELS + k];
                    if b.len() < cap * 16 {
                        b.extend_from_slice(&me);
                    }
                };
                if seen && !(f.eyes.is_some() && flags & ON_HEAD != 0) {
                    put(level);
                }
                if flags & SHADELESS == 0 {
                    put(LEVELS - 1);
                }
            }
            row += 1;
            if row >= self.rows {
                break;
            }
        }
        self.parts = parts;
        // Capes hang from the finished pose. The ground under each one is taken as a plane, so they can run side by side.
        let mut work: Vec<_> = hang
            .iter()
            .map(|&(i, slot, root)| {
                let p = root.origin;
                let (a, b, c) = (ground(p.x, p.z), ground(p.x + 0.6, p.z), ground(p.x, p.z + 0.6));
                let (a, b, c) = if a > p.y + 3.0 { (p.y - 1.5, p.y - 1.5, p.y - 1.5) } else { (a, b, c) }; // down there, in the belly of a serpent, the ground is a ceiling
                (
                    i,
                    slot,
                    root,
                    [p.x, p.z, a, (b - a) / 0.6, (c - a) / 0.6],
                    self.capes[i].take().unwrap_or_else(|| Box::new(Cape::new())),
                )
            })
            .collect();
        for w in &mut work {
            let f = &self.f[w.0];
            w.4.wet = if f.low == SWIM { f.under } else { 0.0 };
        }
        let figs: Vec<([Transform3D; J], f32)> = work.iter().map(|w| (self.f[w.0].out, self.f[w.0].scale)).collect();
        let wind = self.wind;
        let dt = dt.clamp(0.0, 0.1);
        let mut rows: Vec<&mut [f32]> = self.sheet[POINTS * 4..].chunks_mut(POINTS * 4).take(work.len()).collect();
        work.par_iter_mut().zip(figs.par_iter()).zip(rows.par_iter_mut()).for_each(|((w, f), row)| {
            let h =
                if (w.2.origin - cam).length_squared() < 100.0 { crate::cloth::STEP } else { crate::cloth::STEP * 2.0 };
            w.4.step(&f.0, w.2, f.1, wind, w.3, dt, h);
            w.4.write(w.2, row);
        });
        for w in work {
            self.capes[w.0] = Some(w.4);
        }
        let mut rs = RenderingServer::singleton();
        for (k, b) in self.bufs.iter_mut().enumerate() {
            let c = (b.len() / 16) as i32;
            if k >= meshes.len() || (c == 0 && !self.live[k]) {
                continue;
            }
            if self.live[k] != (c > 0) {
                self.turned.push(k as i32);
            }
            self.live[k] = c > 0;
            let id = meshes.at(k);
            rs.multimesh_set_visible_instances(id, c);
            if c > 0 {
                b.resize(cap * 16, 0.0);
                rs.multimesh_set_buffer(id, &PackedFloat32Array::from(b.as_slice()));
            }
        }
        for (k, b) in self.racks.iter_mut().enumerate() {
            let c = (b.len() / 16) as i32;
            if c == 0 && !self.hung[k] {
                continue;
            }
            if self.hung[k] != (c > 0) {
                self.turned.push(-1 - k as i32);
            }
            self.hung[k] = c > 0;
            let id = self.arms[k];
            rs.multimesh_set_visible_instances(id, c);
            if c > 0 {
                b.resize(cap * 16, 0.0);
                rs.multimesh_set_buffer(id, &PackedFloat32Array::from(b.as_slice()));
            }
        }
        let bytes: Vec<u8> = self.tex.iter().flat_map(|v| v.to_le_bytes()).collect();
        PackedByteArray::from(bytes)
    }
}
