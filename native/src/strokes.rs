//! How a sword is swung. A stroke is a line the fist draws through the air and the way the blade points along it, in the
//! space of the chest. The arm is then solved to put the fist there, and the wrist gets what is left: blade, hand and
//! forearm always belong together, because nothing here is an angle somebody chose for the sword alone.
use godot::prelude::*;

/// A moment of a stroke: when, where the fist is, where the blade points, where its edge looks.
pub struct Key {
    t: f32,
    at: [f32; 3],
    blade: [f32; 3],
    edge: [f32; 3],
}
const fn k(t: f32, at: [f32; 3], blade: [f32; 3], edge: [f32; 3]) -> Key {
    Key { t, at, blade, edge }
}
/// How long the parts of a blow take: raised until, through until. The rest is follow through and recovery.
pub const LIGHT_HIT: f32 = 0.095;
pub const HEAVY_HIT: f32 = 0.345;

/// From high on the right down to low on the left.
const DOWN: [Key; 7] = [
    k(0.000, [0.34, 1.36, -0.18], [0.20, 0.90, 0.10], [0.0, 0.1, -1.0]),
    k(0.050, [0.46, 1.62, 0.06], [0.42, 0.42, 0.80], [0.1, 0.9, -0.4]),
    k(0.095, [0.17, 1.38, -0.50], [0.30, 0.32, -0.90], [-0.75, -0.62, -0.2]),
    k(0.130, [-0.16, 1.16, -0.46], [-0.72, -0.18, -0.66], [-0.45, -0.70, 0.55]),
    k(0.175, [-0.34, 1.00, -0.22], [-0.78, -0.48, 0.40], [0.30, -0.55, 0.78]),
    k(0.270, [-0.36, 1.00, -0.16], [-0.62, -0.46, 0.62], [0.40, -0.60, 0.65]),
    k(0.420, [0.18, 1.12, -0.32], [0.05, 0.62, -0.78], [0.0, -0.78, -0.62]),
];
/// Back again: from the left hip up to the right.
const UP: [Key; 7] = [
    k(0.000, [-0.28, 1.08, -0.20], [-0.72, -0.10, 0.55], [0.2, 0.9, 0.3]),
    k(0.050, [-0.36, 1.06, -0.10], [-0.62, -0.30, 0.72], [-0.6, 0.6, -0.4]),
    k(0.095, [0.04, 1.26, -0.56], [-0.30, 0.10, -0.95], [0.85, 0.45, -0.2]),
    k(0.130, [0.34, 1.42, -0.46], [0.66, 0.38, -0.64], [0.55, 0.45, 0.70]),
    k(0.175, [0.54, 1.58, -0.18], [0.80, 0.55, 0.24], [-0.1, 0.45, 0.88]),
    k(0.270, [0.55, 1.60, -0.10], [0.66, 0.60, 0.44], [-0.2, 0.55, 0.80]),
    k(0.420, [0.28, 1.20, -0.32], [0.05, 0.66, -0.74], [0.0, -0.74, -0.66]),
];
/// The light cuts for whoever strikes them: the same blows at the same moments, but the fist stays ahead of the eye and the blade
/// lies across the picture at both ends, or the sword would be gone for half a second after every blow.
const DOWN_VIEW: [Key; 7] = [
    k(0.000, [0.30, 1.42, -0.32], [0.10, 0.90, -0.35], [0.0, -0.35, -0.90]),
    k(0.050, [0.38, 1.56, -0.36], [0.42, 0.62, -0.55], [0.1, -0.60, -0.70]),
    k(0.095, [0.17, 1.50, -0.56], [0.22, 0.30, -0.93], [-0.75, -0.62, -0.2]),
    k(0.130, [-0.12, 1.34, -0.52], [-0.58, -0.10, -0.80], [-0.45, -0.80, 0.30]),
    k(0.175, [-0.20, 1.28, -0.46], [-0.72, -0.04, -0.69], [-0.30, -0.85, 0.30]),
    k(0.270, [-0.18, 1.27, -0.45], [-0.62, 0.14, -0.77], [-0.25, -0.90, 0.10]),
    k(0.420, [0.20, 1.24, -0.38], [0.05, 0.64, -0.77], [0.0, -0.77, -0.64]),
];
const UP_VIEW: [Key; 7] = [
    k(0.000, [-0.16, 1.28, -0.44], [-0.72, 0.00, -0.69], [0.2, 0.9, 0.3]),
    k(0.050, [-0.22, 1.24, -0.44], [-0.80, -0.16, -0.58], [-0.6, 0.6, -0.4]),
    k(0.095, [0.04, 1.40, -0.58], [-0.25, 0.14, -0.96], [0.85, 0.45, -0.2]),
    k(0.130, [0.28, 1.48, -0.52], [0.58, 0.30, -0.76], [0.55, 0.45, 0.70]),
    k(0.175, [0.36, 1.52, -0.45], [0.76, 0.36, -0.54], [0.35, 0.45, 0.80]),
    k(0.270, [0.34, 1.48, -0.43], [0.62, 0.48, -0.62], [0.20, 0.55, 0.75]),
    k(0.420, [0.26, 1.30, -0.38], [0.05, 0.66, -0.75], [0.0, -0.75, -0.66]),
];
/// Both hands, over the head, held for a breath, and down through everything.
const OVER: [Key; 8] = [
    k(0.000, [0.22, 1.34, -0.34], [0.02, 0.92, -0.38], [0.0, -0.38, -0.92]),
    k(0.170, [0.12, 1.86, 0.00], [0.02, 0.50, 0.86], [0.0, 0.86, -0.50]),
    k(0.280, [0.10, 1.90, 0.10], [0.02, -0.25, 0.97], [0.0, 0.97, 0.25]),
    k(0.320, [0.09, 1.82, -0.28], [0.00, 0.90, 0.40], [0.0, 0.40, -0.90]),
    k(0.345, [0.06, 1.48, -0.54], [0.00, 0.52, -0.85], [0.0, -0.85, -0.52]),
    k(0.390, [0.03, 1.00, -0.48], [0.00, -0.42, -0.91], [0.0, -0.91, 0.42]),
    k(0.520, [0.02, 0.96, -0.42], [0.00, -0.55, -0.83], [0.0, -0.83, 0.55]),
    k(0.720, [0.18, 1.12, -0.32], [0.05, 0.62, -0.78], [0.0, -0.78, -0.62]),
];
/// The same blow for whoever looks along it: over the right shoulder, so that no sleeve hides who it is meant for.
const OVER_VIEW: [Key; 8] = [
    k(0.000, [0.26, 1.34, -0.34], [0.02, 0.92, -0.38], [0.0, -0.38, -0.92]),
    k(0.170, [0.27, 1.45, -0.44], [0.14, 0.86, -0.50], [0.1, -0.50, -0.86]),
    k(0.280, [0.28, 1.50, -0.42], [0.20, 0.90, -0.40], [0.1, -0.40, -0.90]),
    k(0.320, [0.25, 1.56, -0.48], [0.14, 0.80, -0.58], [-0.3, -0.58, -0.75]),
    k(0.345, [0.14, 1.56, -0.55], [-0.02, 0.38, -0.92], [-0.45, -0.82, -0.35]),
    k(0.390, [-0.04, 1.45, -0.55], [-0.40, -0.16, -0.90], [-0.55, -0.70, 0.35]),
    k(0.520, [-0.08, 1.43, -0.52], [-0.46, -0.20, -0.86], [-0.45, -0.75, 0.40]),
    k(0.720, [0.22, 1.24, -0.38], [0.05, 0.70, -0.71], [0.0, -0.71, -0.70]),
];
/// Drawn back over the shoulder, and it stays there.
const RAISED: [Key; 2] = [
    k(0.0, [0.26, 1.24, -0.30], [0.10, 0.88, -0.45], [0.0, -0.45, -0.88]),
    k(0.40, [0.40, 1.68, 0.06], [0.28, 0.66, 0.70], [0.0, 0.72, -0.68]),
];
const GUARD: [Key; 2] = [
    k(0.0, [0.20, 1.18, -0.36], [-0.40, 0.90, -0.20], [0.0, 0.2, -1.0]),
    k(0.05, [0.16, 1.30, -0.44], [-0.80, 0.58, -0.12], [-0.1, 0.0, -1.0]),
];

fn v(a: [f32; 3]) -> Vector3 {
    Vector3::new(a[0], a[1], a[2])
}
/// A curve through the keys that keeps its speed from one to the next.
fn along(keys: &[Key], t: f32) -> (Vector3, Vector3, Vector3) {
    let n = keys.len();
    let t = t.clamp(keys[0].t, keys[n - 1].t);
    let i = (0..n - 1).rfind(|&i| keys[i].t <= t).unwrap_or(0);
    let (a, b) = (&keys[i], &keys[i + 1]);
    let (p, q) = (&keys[i.saturating_sub(1)], &keys[(i + 2).min(n - 1)]);
    let h = b.t - a.t;
    let x = (t - a.t) / h;
    let (x2, x3) = (x * x, x * x * x);
    let run = |f: fn(&Key) -> [f32; 3]| {
        let slope = |l: &Key, r: &Key| (v(f(r)) - v(f(l))) / (r.t - l.t).max(1e-3) * h;
        let (m0, m1) =
            (if i == 0 { Vector3::ZERO } else { slope(p, b) }, if i + 2 >= n { Vector3::ZERO } else { slope(a, q) });
        v(f(a)) * (2.0 * x3 - 3.0 * x2 + 1.0)
            + m0 * (x3 - 2.0 * x2 + x)
            + v(f(b)) * (3.0 * x2 - 2.0 * x3)
            + m1 * (x3 - x2)
    };
    (run(|k| k.at), run(|k| k.blade).normalized(), run(|k| k.edge))
}
pub enum Cut {
    Light(bool),
    Heavy,
    Wind,
    Block,
}
/// Rest pose points of the right arm: shoulder, elbow, fist.
const S: [f32; 3] = [0.208, 1.44, 0.0];
const E: [f32; 3] = [0.238, 1.16, 0.0];
const H: [f32; 3] = [0.240, 0.815, -0.045];
fn frame(y: Vector3, f: Vector3) -> Basis {
    let y = y.normalized();
    let x = y.cross(f).normalized();
    Basis::from_cols(x, y, x.cross(y))
}
/// -> how upper arm, forearm and sword turn in their joints. `view`: seen through one's own eyes, where a blow has to
/// cross the picture instead of passing below it.
pub fn arm(cut: Cut, t: f32, view: bool) -> [Basis; 3] {
    let keys: &[Key] = match cut {
        Cut::Light(true) => {
            if view {
                &DOWN_VIEW
            } else {
                &DOWN
            }
        }
        Cut::Light(false) => {
            if view {
                &UP_VIEW
            } else {
                &UP
            }
        }
        Cut::Heavy => {
            if view {
                &OVER_VIEW
            } else {
                &OVER
            }
        }
        Cut::Wind => &RAISED,
        Cut::Block => &GUARD,
    };
    let (mut at, blade, edge) = along(keys, t);
    if view {
        at += match cut {
            Cut::Light(_) | Cut::Heavy => Vector3::ZERO,
            Cut::Block => Vector3::new(-0.02, 0.04, -0.06),
            _ => Vector3::new(0.0, 0.12, -0.08),
        };
    }
    solve(at, blade, edge, view, false)
}
/// The arm that puts the fist at `at`. free: a wrist does not hold the blade back, because two hands lead it and each lies on the haft as it can, see `grasp`.
pub fn solve(at: Vector3, blade: Vector3, edge: Vector3, view: bool, free: bool) -> [Basis; 3] {
    let (s, e, h) = (v(S), v(E), v(H));
    let (l1, l2) = ((e - s).length(), (h - e).length());
    let to = at - s;
    let d = to.length().clamp(0.20, l1 + l2 - 0.012);
    let dir = to.normalized();
    // The elbow hangs down and out. When the hand is behind the shoulder it goes up and out instead, or the arm would break.
    let high = ((at.y - 1.55) / 0.3).clamp(0.0, 1.0);
    let pole = if view {
        Vector3::new(1.30, -0.85 + high * 0.6, 0.35)
    } else {
        Vector3::new(0.75, -0.85 + high * 0.9, 0.35 - high * 0.75)
    };
    let side = pole - dir * pole.dot(dir);
    let side = if side.length() > 1e-3 { side.normalized() } else { Vector3::DOWN };
    let c = ((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d)).clamp(-1.0, 1.0);
    let elbow = s + (dir * c + side * (1.0 - c * c).sqrt()) * l1;
    let fist = s + dir * d;
    let front = -side;
    let rest = Vector3::FORWARD;
    let upper = frame(s - elbow, front) * frame(s - e, rest).transposed();
    let mut fore = frame(elbow - fist, front) * frame(e - h, rest).transposed();
    let axis = (h - e).normalized() * -1.0;
    let sword = laid(blade, edge);
    if free {
        let twist = (fore.transposed() * grasp(blade, elbow - fist)).get_euler_with(EulerOrder::YXZ).y.clamp(-2.2, 2.2);
        fore = fore * Basis::from_axis_angle(axis, twist * 0.65);
        return [upper, upper.transposed() * fore, (fore.transposed() * sword).orthonormalized()];
    }
    // The sword as it should lie, then what a wrist allows. Turning about its own length is the forearm's work.
    let want = (fore.transposed() * sword).orthonormalized();
    let r = want.get_euler_with(EulerOrder::YXZ);
    let twist = r.y.clamp(-2.2, 2.2);
    let wrist =
        Basis::from_euler(EulerOrder::YXZ, Vector3::new(r.x.clamp(-1.20, 0.55), twist * 0.35, r.z.clamp(-0.75, 0.75)));
    fore = fore * Basis::from_axis_angle(axis, twist * 0.65);
    [upper, upper.transposed() * fore, wrist]
}
/// A blade that points and cuts this way: the tip along -z, the edge along -y.
fn laid(blade: Vector3, edge: Vector3) -> Basis {
    let y = -(edge - blade * edge.dot(blade));
    let y = if y.length() > 1e-3 { y.normalized() } else { Vector3::UP };
    Basis::from_cols(y.cross(-blade).normalized(), (-blade).cross(y.cross(-blade)).normalized(), -blade)
}
/// How a fist lies round a haft that points along `blade`, thumb towards the tip: turned about it as the forearm comes, and slanted across it when that comes from too far
/// along it. So a wrist bends about 40 degrees at most, and the haft lies through the palm at an angle as it does in a real one.
pub fn grasp(blade: Vector3, elbow: Vector3) -> Basis {
    let z = -blade;
    let e = elbow.normalized();
    let y = e - z * e.dot(z);
    let y = if y.length() > 1e-3 { y.normalized() } else { Vector3::UP };
    let b = Basis::from_cols(y.cross(z).normalized(), y, z);
    let bend = e.dot(z).clamp(-1.0, 1.0).asin();
    let more = (bend - bend.clamp(-0.7, 0.7)).clamp(-0.55, 0.55);
    b * Basis::from_axis_angle(Vector3::RIGHT, more)
}
