//! The captains as they are seen. A captain is one figure of another build, so he is not one of the crowd in `figures`: his acts are keyed poses, blended here and
//! laid over the joint table of assets/models/captains/build.json, as `solve` in tools/captain.gd does it for still pictures. Lengths are in a man's measure,
//! x right, y up, -z ahead. A pose is a row of numbers, so that any two of them mix.
use crate::figures::{J, PARENT, PIVOT};
use godot::prelude::*;
use std::f32::consts::{PI, TAU};
mod agag;
mod nimrod;
mod parley;
mod tubal;

const TORSO: usize = 1;
const CAPE: usize = 3;
const W1: usize = 12;
const ARM: [[usize; 2]; 2] = [[4, 5], [8, 9]];
const LEG: [[usize; 3]; 2] = [[6, 7, 14], [10, 11, 15]];
const PALM: Vector3 = Vector3::new(-0.042, -0.012, 0.0);
const TEXELS: usize = 55;

/// off 0, body 3, torso 6, head 9, cape 12, left foot 15 and right 20 (across, ahead, turned, on the toes, lifted), right hand 25 and where its blade goes 28,
/// the left hand 31 when it is free, how much it holds the shaft 34, how far down the shaft 35, how much the hands go with the torso 36.
const N: usize = 40;
type Pose = [f32; N];
const fn p(
    off: [f32; 3],
    body: [f32; 3],
    torso: [f32; 3],
    head: [f32; 3],
    feet: [[f32; 5]; 2],
    hilt: [f32; 3],
    point: [f32; 3],
    left: [f32; 3],
    grip: f32,
    own: f32,
) -> Pose {
    let [a, b] = feet;
    [
        off[0], off[1], off[2], body[0], body[1], body[2], torso[0], torso[1], torso[2], head[0], head[1], head[2],
        0.12, 0.0, 0.0, a[0], a[1], a[2], a[3], a[4], b[0], b[1], b[2], b[3], b[4], hilt[0], hilt[1], hilt[2],
        point[0], point[1], point[2], left[0], left[1], left[2], grip, -0.6, own, 0.0, 0.0, 0.0,
    ]
}
/// A weapon in the left hand too, pointing there. Without it the left hand holds nothing of its own.
const fn two(mut q: Pose, point: [f32; 3]) -> Pose {
    q[37] = point[0];
    q[38] = point[1];
    q[39] = point[2];
    q
}
const O: [f32; 3] = [0.0, 0.0, 0.0];
const FEET: [[f32; 5]; 2] = [[-0.19, 0.10, 0.35, 0.0, 0.0], [0.17, -0.08, -0.35, 0.0, 0.0]];
const WIDE: [[f32; 5]; 2] = [[-0.24, 0.18, 0.4, 0.0, 0.0], [0.24, -0.20, -0.6, 0.0, 0.0]];
const BRACE: [[f32; 5]; 2] = [[-0.22, 0.34, 0.25, 0.0, 0.0], [0.20, -0.22, -0.4, 0.0, 0.0]];
const FREE: [f32; 3] = [-0.42, 0.80, -0.10];
const STAND: Pose = p(
    [0.02, -0.035, 0.02],
    O,
    [-0.16, 0.05, 0.02],
    [0.10, -0.1, 0.0],
    FEET,
    [0.44, 0.80, -0.16],
    [0.05, 0.86, 0.50],
    FREE,
    0.0,
    1.0,
);
/// The sweep at the knee: he turns his back to the right, the post drags behind him on the floor.
const SW1_W: Pose = p(
    [0.0, -0.16, 0.05],
    [0.0, -0.75, 0.0],
    [-0.30, -0.80, 0.0],
    [0.20, 1.10, 0.0],
    WIDE,
    [0.46, 0.80, 0.02],
    [0.45, -0.85, 0.55],
    FREE,
    1.0,
    1.0,
);
const SW1_H: Pose = p(
    [0.0, -0.22, 0.02],
    [0.0, 0.10, 0.0],
    [-0.50, 0.10, 0.0],
    [0.30, -0.10, 0.0],
    WIDE,
    [0.12, 0.80, -0.52],
    [-0.05, -0.12, -1.0],
    FREE,
    1.0,
    1.0,
);
const SW1_F: Pose = p(
    [0.0, -0.18, 0.02],
    [0.0, 0.55, 0.0],
    [-0.35, 0.70, 0.0],
    [0.20, -0.80, 0.0],
    WIDE,
    [-0.22, 0.86, -0.36],
    [-0.90, -0.30, -0.35],
    FREE,
    1.0,
    1.0,
);
/// The second one back again, at the breast.
const SW2_W: Pose = p(
    [0.0, -0.08, 0.03],
    [0.0, 0.70, 0.0],
    [-0.10, 0.85, 0.0],
    [0.08, -1.10, 0.0],
    WIDE,
    [-0.14, 1.20, -0.18],
    [-0.75, 0.05, 0.65],
    FREE,
    1.0,
    1.0,
);
const SW2_H: Pose = p(
    [0.0, -0.10, 0.02],
    [0.0, -0.05, 0.0],
    [-0.30, -0.05, 0.0],
    [0.18, 0.05, 0.0],
    WIDE,
    [0.10, 1.00, -0.52],
    [0.05, -0.02, -1.0],
    FREE,
    1.0,
    1.0,
);
const SW2_F: Pose = p(
    [0.0, -0.08, 0.02],
    [0.0, -0.60, 0.0],
    [-0.20, -0.65, 0.0],
    [0.10, 0.80, 0.0],
    WIDE,
    [0.40, 1.02, -0.24],
    [0.95, -0.12, -0.10],
    FREE,
    1.0,
    1.0,
);
/// The great blow: up, the post behind his head, and into the earth.
const RAISE: Pose = p(
    [0.0, -0.03, 0.02],
    O,
    [0.08, 0.10, 0.0],
    [-0.05, -0.05, 0.0],
    BRACE,
    [0.36, 1.58, -0.10],
    [0.35, 0.90, 0.20],
    FREE,
    1.0,
    1.0,
);
const HIGH: Pose = p(
    [0.0, 0.0, 0.06],
    O,
    [0.34, 0.05, 0.0],
    [-0.24, 0.0, 0.0],
    BRACE,
    [0.14, 1.88, 0.06],
    [0.08, 0.30, 0.95],
    FREE,
    1.0,
    1.0,
);
const LOW: Pose = p(
    [0.0, -0.18, 0.10],
    O,
    [-0.66, 0.05, 0.0],
    [0.34, -0.05, 0.0],
    BRACE,
    [0.08, 0.78, -0.60],
    [-0.02, -0.86, -1.0],
    FREE,
    1.0,
    0.0,
);
/// The step: a foot high, and down.
const LIFT: Pose = p(
    [-0.07, 0.0, 0.0],
    O,
    [0.14, 0.05, 0.10],
    [-0.05, -0.1, 0.0],
    [[-0.17, 0.02, 0.3, 0.0, 0.0], [0.22, 0.30, -0.3, 0.0, 0.58]],
    [0.55, 0.98, -0.10],
    [0.20, 0.95, 0.25],
    [-0.62, 1.20, -0.15],
    0.0,
    1.0,
);
const DOWN: Pose = p(
    [0.02, -0.17, 0.0],
    O,
    [-0.36, 0.0, -0.04],
    [0.22, 0.0, 0.0],
    [[-0.22, 0.02, 0.4, 0.0, 0.0], [0.26, 0.30, -0.3, 0.0, 0.0]],
    [0.54, 0.80, -0.20],
    [0.20, 0.90, 0.35],
    [-0.56, 0.86, -0.20],
    0.0,
    1.0,
);
/// The hand: off the post, back, and open at whoever guards.
const HAND_W: Pose = p(
    [0.0, -0.05, 0.05],
    [0.0, 0.25, 0.0],
    [-0.05, 0.50, 0.0],
    [0.05, -0.70, 0.0],
    FEET,
    [0.46, 0.82, -0.10],
    [0.10, 0.70, 0.70],
    [-0.62, 1.34, 0.22],
    0.0,
    1.0,
);
const HAND_H: Pose = p(
    [0.0, -0.12, -0.08],
    [0.0, -0.20, 0.0],
    [-0.42, -0.40, 0.0],
    [0.24, 0.55, 0.0],
    [[-0.20, 0.34, 0.2, 0.0, 0.0], [0.19, -0.22, -0.5, 0.0, 0.0]],
    [0.52, 0.84, 0.05],
    [0.20, 0.55, 0.80],
    [-0.12, 0.98, -0.74],
    0.0,
    1.0,
);
const SIT: Pose = p(
    [0.0, -0.40, 0.12],
    O,
    [-0.30, 0.0, 0.0],
    [0.06, 0.0, 0.0],
    [[-0.24, 0.34, 0.25, 0.0, 0.0], [0.22, 0.28, -0.3, 0.0, 0.0]],
    [0.44, 0.98, -0.50],
    [0.10, 0.95, -0.12],
    [-0.30, 0.70, -0.42],
    0.0,
    0.0,
);
const LEAN: Pose = p(
    [0.0, -0.26, -0.02],
    O,
    [-0.55, 0.0, 0.0],
    [0.30, 0.0, 0.0],
    [[-0.24, 0.34, 0.25, 0.0, 0.0], [0.22, -0.06, -0.3, 0.0, 0.0]],
    [0.42, 0.94, -0.52],
    [0.05, 0.98, -0.05],
    [-0.26, 0.62, -0.40],
    0.0,
    0.0,
);
const PULL: Pose = p(
    [0.0, -0.24, 0.16],
    O,
    [-0.40, 0.0, 0.0],
    [0.18, 0.0, 0.0],
    BRACE,
    [0.10, 0.90, -0.46],
    [-0.02, -0.55, -1.0],
    FREE,
    1.0,
    0.0,
);
const UP: Pose = p(
    [0.0, 0.02, 0.0],
    O,
    [0.16, 0.0, 0.0],
    [-0.10, 0.0, 0.0],
    BRACE,
    [0.22, 1.86, -0.18],
    [0.15, 0.80, 0.55],
    FREE,
    1.0,
    1.0,
);
const RAGE: Pose = p(
    [0.0, -0.06, 0.02],
    O,
    [0.26, 0.0, 0.0],
    [0.32, 0.0, 0.0],
    WIDE,
    [0.70, 1.70, -0.05],
    [0.35, 0.95, 0.0],
    [-0.74, 1.62, -0.10],
    0.0,
    1.0,
);
const REEL: Pose = p(
    [0.0, -0.08, 0.15],
    O,
    [0.38, -0.25, 0.14],
    [0.30, 0.35, 0.12],
    [[-0.20, 0.14, 0.35, 0.0, 0.0], [0.26, -0.42, -0.6, 0.0, 0.0]],
    [0.60, 0.94, 0.06],
    [0.60, -0.35, 0.45],
    [-0.68, 1.28, -0.12],
    0.0,
    1.0,
);
const KNEEL: Pose = p(
    [0.0, -0.40, 0.0],
    O,
    [-0.26, 0.0, 0.05],
    [-0.28, 0.0, 0.0],
    [[-0.20, -0.30, 0.1, 1.1, 0.0], [0.22, -0.24, -0.2, 1.1, 0.0]],
    [0.56, 0.72, -0.34],
    [0.12, -0.25, -1.0],
    [-0.44, 0.66, -0.24],
    0.0,
    0.0,
);
const LIE: Pose = p(
    [0.0, -0.72, -0.20],
    [-1.46, 0.0, 0.0],
    [-0.04, 0.0, 0.0],
    [0.50, 0.55, 0.0],
    [[-0.22, -0.98, 0.1, 1.3, 0.0], [0.24, -0.90, -0.3, 1.3, 0.0]],
    [0.66, 0.14, -0.64],
    [0.25, 0.0, -1.0],
    [-0.54, 0.12, -0.96],
    0.0,
    0.0,
);

fn mix(a: &Pose, b: &Pose, k: f32) -> Pose {
    std::array::from_fn(|i| a[i] + (b[i] - a[i]) * k)
}
fn smooth(k: f32) -> f32 {
    let k = k.clamp(0.0, 1.0);
    k * k * (3.0 - 2.0 * k)
}
/// Along the keys: soft from one to the next, and a blow (`true`) faster and faster until it lands.
fn along(k: &[(f32, Pose, bool)], t: f32) -> Pose {
    let mut a = &k[0];
    if t <= a.0 {
        return a.1;
    }
    for b in &k[1..] {
        if t < b.0 {
            let x = (t - a.0) / (b.0 - a.0).max(1e-3);
            return mix(&a.1, &b.1, if b.2 { x * x * x.sqrt() } else { smooth(x) });
        }
        a = b;
    }
    a.1
}
/// Standing, he breathes. Going, each foot stays where it was set while the body passes over it: `far` is how far he has gone, in his own measure.
fn walk(far: f32, t: f32, going: f32) -> Pose {
    let mut q = STAND;
    let step = 0.92;
    let held = 0.6;
    let ph = (far / step).rem_euclid(1.0);
    for i in 0..2 {
        let x = (ph + 0.5 * i as f32).rem_euclid(1.0);
        let at = 15 + 5 * i;
        let half = step * held * 0.5;
        let (ahead, up) = if x < held {
            (half - x * step, 0.0)
        } else {
            let k = (x - held) / (1.0 - held);
            (-half + smooth(k) * 2.0 * half, 0.13 * (PI * k).sin())
        };
        q[at] += (if i == 0 { 0.02 } else { -0.01 } - q[at]) * going;
        q[at + 1] += (ahead - q[at + 1]) * going;
        q[at + 2] *= 1.0 - 0.7 * going;
        q[at + 4] = up * going;
    }
    let sway = (ph * TAU).sin();
    q[0] += 0.045 * sway * going;
    q[1] -= (0.035 - 0.03 * (ph * 2.0 * TAU).cos()) * going + 0.008 * (t * 1.4).sin() * (1.0 - going);
    q[5] += 0.06 * sway * going;
    q[7] += 0.14 * sway * going;
    q[6] += 0.012 * (t * 1.4).sin();
    q[26] += 0.02 * sway * going;
    q
}
/// One act at `t` seconds. `hits`: when its blows land, seconds after its beginning.
fn act(name: &str, t: f32, len: f32, hits: &[f32], far: f32, going: f32) -> Pose {
    let h = hits.first().copied().unwrap_or(len * 0.6);
    let len = len.max(h + 0.3);
    let swing = |w: Pose, hit: Pose, after: Pose| {
        along(
            &[
                (0.0, STAND, false),
                (h * 0.55, w, false),
                (h - 0.22, w, false),
                (h, hit, true),
                (h + 0.18, after, false),
                (h + 0.45, after, false),
                (len.max(h + 0.6), STAND, false),
            ],
            t,
        )
    };
    match name {
        "sweep1" => swing(SW1_W, SW1_H, SW1_F),
        "sweep2" => swing(SW2_W, SW2_H, SW2_F),
        // One breath of stillness with the post behind his head, and it sticks.
        "great" => along(
            &[
                (0.0, STAND, false),
                (h * 0.45, RAISE, false),
                (h - 0.42, HIGH, false),
                (h - 0.16, HIGH, false),
                (h, LOW, true),
            ],
            t,
        ),
        "great3" => {
            let mut k = vec![(0.0, STAND, false), (h * 0.45, RAISE, false)];
            for (i, &at) in hits.iter().enumerate() {
                let mut up = HIGH;
                let mut low = LOW;
                if i % 2 == 1 {
                    for q in [&mut up, &mut low] {
                        q.swap(16, 21);
                    }
                } // the other foot leads: a step nearer each time
                k.push((at - 0.36, up, false));
                k.push((at - 0.14, up, false));
                k.push((at, low, true));
            }
            along(&k, t)
        }
        "stamp" => along(
            &[
                (0.0, STAND, false),
                (h * 0.7, LIFT, false),
                (h - 0.12, LIFT, false),
                (h, DOWN, true),
                (h + 0.35, DOWN, false),
                (len.max(h + 0.6), STAND, false),
            ],
            t,
        ),
        "hand" => along(
            &[
                (0.0, STAND, false),
                (h * 0.6, HAND_W, false),
                (h - 0.2, HAND_W, false),
                (h, HAND_H, true),
                (h + 0.45, HAND_H, false),
                (len.max(h + 0.8), STAND, false),
            ],
            t,
        ),
        "sit" => {
            let mut q = SIT;
            q[6] += 0.02 * (t * 1.1).sin();
            q
        }
        "rise" => {
            along(&[(0.0, SIT, false), (len * 0.4, LEAN, false), (len * 0.75, STAND, false), (len, STAND, false)], t)
        }
        // Both hands on it, his head low, and he tugs.
        "stuck" => {
            let mut q = LOW;
            let w = (t * 4.2).sin().max(0.0);
            q[2] += 0.05 * w;
            q[6] += 0.08 * w;
            q[9] -= 0.04 * w;
            q
        }
        "free" => along(
            &[
                (0.0, LOW, false),
                (len * 0.4, PULL, false),
                (len * 0.55, PULL, false),
                (len * 0.72, UP, true),
                (len * 0.85, UP, false),
                (len, STAND, false),
            ],
            t,
        ),
        "rage" => {
            let mut q = along(
                &[(0.0, STAND, false), (len * 0.3, RAGE, false), (len * 0.82, RAGE, false), (len, STAND, false)],
                t,
            );
            q[7] += 0.05 * (t * 23.0).sin() * smooth(t / len * 3.0) * smooth((len - t) / len * 4.0);
            q
        }
        "stagger" => {
            along(&[(0.0, STAND, false), (0.18, REEL, false), (len * 0.75, REEL, false), (len, STAND, false)], t)
        }
        "fall" => along(
            &[
                (0.0, STAND, false),
                (len * 0.12, REEL, false),
                (len * 0.42, KNEEL, true),
                (len * 0.62, KNEEL, false),
                (len, LIE, true),
            ],
            t,
        ),
        _ => walk(far, t, going),
    }
}

fn v(q: &Pose, i: usize) -> Vector3 {
    Vector3::new(q[i], q[i + 1], q[i + 2])
}
fn turn(a: Vector3) -> Basis {
    Basis::from_euler(EulerOrder::YXZ, a)
}
fn pin(b: Basis, p: Vector3, to: Vector3) -> Transform3D {
    Transform3D::new(b, to - b * p)
}
/// Two bones from a to c, bent towards `pole`: where the knee is.
fn knee(a: Vector3, c: Vector3, l1: f32, l2: f32, pole: Vector3) -> Vector3 {
    let d = (c - a).length().clamp((l1 - l2).abs() + 0.01, l1 + l2 - 0.002);
    let x = (c - a).normalized();
    let y = (pole - x * pole.dot(x)).normalized();
    let k = ((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)).clamp(-1.0, 1.0);
    a + (x * k + y * (1.0 - k * k).sqrt()) * l1
}
fn swing(b: Basis, from: Vector3, to: Vector3) -> Basis {
    let (x, y) = ((b * from).normalized(), to.normalized());
    let ax = x.cross(y);
    let l = ax.length();
    if l > 1e-5 {
        Basis::from_axis_angle(ax / l, l.atan2(x.dot(y))) * b
    } else {
        b
    }
}
/// A hand that holds a shaft pointing there: its back stays in line with the arm.
fn edge(hand: Vector3, elbow: Vector3, point: Vector3) -> Basis {
    let z = -point.normalized();
    let y = elbow - hand;
    let y = (y - z * y.dot(z)).normalized();
    Basis::from_cols(y.cross(z), y, z)
}
/// How a weapon lies in the fist: a quarter turn, edge down.
fn fist() -> Basis {
    Basis::from_cols(Vector3::UP, Vector3::LEFT, Vector3::BACK)
}

/// Og's mantle reaches the floor where he stands. When he sits, kneels or bows it is laid back from his shoulders until its hem is clear of the ground:
/// `lift` is its turn as the pose has it, and it is turned further only as far as the hem needs.
fn trail(torso: Transform3D, at: Vector3, lift: f32) -> Transform3D {
    let turned = |a: f32| torso * pin(turn(Vector3::new(a, 0.0, 0.0)), at, at);
    let hem = Vector3::new(at.x, 0.0, at.z + 0.43);
    let low = |a: f32| (turned(a) * hem).y < 0.04;
    if !low(lift) {
        return turned(lift);
    }
    let (mut a, mut b) = (lift, lift - 1.9);
    for _ in 0..10 {
        let m = (a + b) * 0.5;
        if low(m) {
            a = m
        } else {
            b = m
        }
    }
    turned(b)
}

struct Body {
    m: [Transform3D; J],
    p: [Vector3; J],
}
impl Body {
    /// The arm reaches for a place with the hand turned as `hand`. s: 0 left, 1 right. What the hand is moved by.
    fn arm(&mut self, s: usize, to: Vector3, hand: Basis, pole: Vector3) -> Transform3D {
        let [a, f] = ARM[s];
        let p = &self.p;
        let h = p[W1] * Vector3::new(if s == 1 { 1.0 } else { -1.0 }, 1.0, 1.0);
        let sh = self.m[TORSO] * p[a];
        let (l1, l2) = ((p[f] - p[a]).length(), (h - p[f]).length());
        let e = knee(sh, to, l1, l2, self.m[TORSO].basis * pole);
        let ub = swing(self.m[TORSO].basis, p[f] - p[a], e - sh);
        self.m[a] = pin(ub, p[a], sh);
        let dir = (to - e).normalized();
        let mut fb = swing(ub, h - p[f], dir);
        let x = hand.col_a() - dir * hand.col_a().dot(dir);
        let y = fb.col_a() - dir * fb.col_a().dot(dir);
        if x.length() > 0.2 && y.length() > 0.2 {
            let c = y.cross(x);
            let ang = c.length().atan2(y.dot(x)) * if c.dot(dir) < 0.0 { -1.0 } else { 1.0 };
            fb = Basis::from_axis_angle(dir, ang.clamp(-1.6, 1.6) * 0.7) * fb;
        } // the forearm turns with the wrist
        self.m[f] = pin(fb, p[f], e);
        pin(hand, h, e + dir * l2)
    }
    /// A hand so placed that the hollow of the fist lies at `at` with the shaft pointing to `to`.
    fn grasp(&mut self, s: usize, at: Vector3, to: Vector3, pole: Vector3) -> (Basis, Transform3D) {
        let [a, f] = ARM[s];
        let palm = PALM * Vector3::new(if s == 1 { 1.0 } else { -1.0 }, 1.0, 1.0);
        let mut b = Basis::IDENTITY;
        let mut hand = at;
        for _ in 0..4 {
            let sh = self.m[TORSO] * self.p[a];
            let e = knee(
                sh,
                hand,
                (self.p[f] - self.p[a]).length(),
                (self.p[W1] - self.p[ARM[1][1]]).length(),
                self.m[TORSO].basis * pole,
            );
            b = edge(hand, e, to);
            hand = at - b * palm;
        }
        (b, self.arm(s, hand, b, pole))
    }
    /// The joints of a pose -> what the right and the left hand are moved by, and the weapon. `c`: how many times a man he is.
    /// `lefty`: the weapon lies in the left fist. The hilt, the point and the pole of the pose are then the left hand's, the free hand is the right one, and `grip`
    /// does not lay it on a shaft but lifts its elbow, as one draws a string.
    fn solve(p: [Vector3; J], q: &Pose, c: f32, lefty: bool) -> (Self, [Transform3D; 2], Transform3D, Transform3D) {
        let mut o = Self { m: [Transform3D::IDENTITY; J], p };
        let hips = Vector3::new(PIVOT[0][0], PIVOT[0][1], PIVOT[0][2]) + v(q, 0);
        o.m[0] = pin(turn(v(q, 3)), p[0], hips);
        let turns = |j: usize| match j {
            TORSO => v(q, 6),
            2 => v(q, 9),
            _ => Vector3::ZERO,
        };
        for j in 1..J {
            o.m[j] = o.m[PARENT[j]] * pin(turn(turns(j)), p[j], p[j]);
        }
        for s in 0..2 {
            let at = 15 + 5 * s;
            let (across, ahead, turned, toes, lift) = (q[at], q[at + 1], q[at + 2], q[at + 3], q[at + 4]);
            let yaw = Basis::from_axis_angle(Vector3::UP, turned);
            let foot = yaw * Basis::from_axis_angle(Vector3::RIGHT, -toes);
            let ank = Vector3::new(across, 0.10 * toes.cos() + 0.13 * toes.sin().max(0.0) + lift, -ahead)
                + yaw
                    * Vector3::new(
                        0.0,
                        0.0,
                        if toes > 0.0 { -(0.13 - 0.13 * toes.cos() + 0.10 * toes.sin()) } else { 0.0 },
                    );
            let [a, k, e] = LEG[s];
            let h = o.m[0] * p[a];
            let kn = knee(
                h,
                ank,
                (p[k] - p[a]).length(),
                (p[e] - p[k]).length(),
                yaw * Vector3::new(p[a].x.signum() * 0.12, 0.0, -1.0),
            );
            let tb = swing(o.m[0].basis, p[k] - p[a], kn - h);
            o.m[a] = pin(tb, p[a], h);
            let sb = swing(tb, p[e] - p[k], ank - kn);
            o.m[k] = pin(sb, p[k], kn);
            o.m[e] = pin(foot, p[e], ank);
        }
        o.m[CAPE] = o.m[TORSO] * pin(turn(v(q, 12)), p[CAPE], p[CAPE]);
        let t = o.m[TORSO];
        let own = q[36].clamp(0.0, 1.0);
        let with = |at: Vector3| at.lerp(t * p[TORSO] + t.basis * (at - p[TORSO]), own);
        let to = v(q, 28).normalized();
        let to = to.lerp(t.basis * to, own).normalized();
        let (w, free) = if lefty { (0, 1) } else { (1, 0) };
        let side = |s: usize| Vector3::new(if s == 1 { 1.0 } else { -1.0 }, 1.0, 1.0);
        let (b, held) = o.grasp(w, with(v(q, 25)), to, Vector3::new(0.60, -0.75, 0.35) * side(w));
        let weapon = Transform3D::new(b * fist(), held * ((p[W1] + PALM) * side(w)));
        let draw = if lefty { smooth(q[34]) } else { 0.0 };
        let grip = if lefty { 0.0 } else { smooth(q[34]) };
        let shaft = weapon * Vector3::new(0.0, 0.0, -q[35] / c);
        let at = with(v(q, 31)).lerp(shaft, grip);
        let down = t.basis * Vector3::new(0.0, -0.2, -1.0);
        let to2 = down.lerp(-weapon.basis.col_c(), grip).normalized();
        let own2 = v(q, 37);
        let to2 = if own2.length() > 0.1 {
            let d = own2.normalized();
            d.lerp(t.basis * d, own).normalized()
        } else {
            to2
        };
        let (b2, other) = o.grasp(
            free,
            at,
            to2,
            Vector3::new(0.60 + 0.30 * draw, -0.75 + 0.85 * draw, 0.35 + 0.05 * draw) * side(free),
        );
        let second = Transform3D::new(b2 * fist(), other * ((p[W1] + PALM) * side(free)));
        let hands = if lefty { [other, held] } else { [held, other] };
        (o, hands, weapon, second)
    }
}

/// His act out of his own file, or else the one that all share.
fn of(who: &str, name: &str, t: f32, len: f32, hits: &[f32], far: f32, going: f32) -> Pose {
    let own = match who {
        "agag" => agag::act(name, t, len, hits, far, going),
        "nimrod" => nimrod::act(name, t, len, hits, far, going),
        "tubal" => tubal::act(name, t, len, hits, far, going),
        _ => None,
    };
    own.unwrap_or_else(|| act(name, t, len, hits, far, going))
}

/// One captain. `pose` once a frame, then where his joints and his weapon are, in his own measure and about his own feet.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeCaptain {
    p: [Vector3; J],
    c: f32,
    who: GString,
    name: GString,
    from: Option<Pose>,
    last: Option<Pose>,
    since: f32,
    m: [Transform3D; J],
    weapon: Transform3D,
    second: Transform3D,
    fists: [Vector3; 2],
    base: Base<RefCounted>,
}

#[godot_api]
impl NativeCaptain {
    /// who: whose movements, those of Og for a name without any. pivots: where the sixteen joints of his build sit. c: how many times a man he is.
    #[func]
    fn setup(&mut self, who: GString, pivots: PackedVector3Array, c: f32) {
        self.who = who;
        for (j, p) in self.p.iter_mut().enumerate() {
            *p = pivots.get(j).unwrap_or(Vector3::new(PIVOT[j][0], PIVOT[j][1], PIVOT[j][2]));
        }
        self.c = c.max(0.1);
        self.last = None;
    }
    /// The act `name` at `t` seconds, or one of the table's: hear, speak, yes, no, threat. `again`: it has begun anew, so what he did before is led over into it. far: metres he has gone, going: 0 standing to 1 walking.
    /// Returns the texels of his joints and his two hands, one row, as figures.rs lays them out.
    #[func]
    fn pose(
        &mut self,
        name: GString,
        t: f32,
        len: f32,
        hits: PackedFloat32Array,
        far: f32,
        going: f32,
        dt: f32,
        again: bool,
    ) -> PackedByteArray {
        if again || name != self.name {
            self.from = self.last;
            self.since = 0.0;
            self.name = name.clone();
        }
        let (n, t, far, going) = (name.to_string(), t.max(0.0), far / self.c, going.clamp(0.0, 1.0));
        // At the table `hits` holds the turn that brings his eyes to you, see captain/parley.rs.
        let who = self.who.to_string();
        let mut q = if parley::is(&n) {
            parley::act(&n, t, len, hits.get(0).unwrap_or(0.0), of(&who, "walk", t, 1.0, &[], 0.0, 0.0))
        } else {
            of(&who, &n, t, len, hits.as_slice(), far, going)
        };
        self.since += dt.max(0.0);
        if let Some(from) = &self.from {
            if self.since < 0.3 {
                q = mix(from, &q, smooth(self.since / 0.3));
            }
        }
        self.last = Some(q);
        let lefty = self.who == "nimrod"; // his bow is in the left hand
        let (body, hands, weapon, second) = Body::solve(self.p, &q, self.c, lefty);
        self.m = body.m;
        if self.who == "og" {
            self.m[CAPE] = trail(self.m[TORSO], self.p[CAPE], q[12]);
        }
        self.weapon = weapon;
        self.second = second;
        let palm = self.p[W1] + PALM;
        self.fists = [hands[0] * palm, hands[1] * (palm * Vector3::new(-1.0, 1.0, 1.0))];
        let mut tex = vec![0f32; TEXELS * 4];
        for (at, x) in self.m.iter().enumerate().map(|(j, x)| (j * 3, *x)).chain([(49, hands[0]), (52, hands[1])]) {
            for a in 0..3 {
                let r = x.basis.rows[a];
                tex[(at + a) * 4..(at + a) * 4 + 4].copy_from_slice(&[
                    r.x,
                    r.y,
                    r.z,
                    [x.origin.x, x.origin.y, x.origin.z][a],
                ]);
            }
        }
        PackedByteArray::from(tex.iter().flat_map(|v| v.to_le_bytes()).collect::<Vec<u8>>())
    }
    #[func]
    fn joint(&self, j: i64) -> Transform3D {
        let j = (j.max(0) as usize).min(J - 1);
        Transform3D::new(self.m[j].basis, self.m[j] * self.p[j])
    }
    #[func]
    fn weapon(&self) -> Transform3D {
        self.weapon
    }
    /// Where the hollow of a fist is.
    #[func]
    fn fist(&self, right: bool) -> Vector3 {
        self.fists[if right { 0 } else { 1 }]
    }
    /// What lies in the left hand, for who carries two.
    #[func]
    fn second(&self) -> Transform3D {
        self.second
    }
}
