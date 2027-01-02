//! The movements of tubal: his poses and how his acts run through them. The solving is in captain.rs.
//! He is a smith: everything goes down on something, out of the hips, both hands on the shaft, the head low.
use super::*;

/// The left hand holds nearer to the right than Og's on his post.
const fn t(mut q: Pose) -> Pose {
    q[35] = -0.45;
    q
}
const SQUAT: [[f32; 5]; 2] = [[-0.26, 0.20, 0.45, 0.0, 0.0], [0.26, -0.16, -0.55, 0.0, 0.0]];
const HANG: [f32; 3] = [-0.44, 0.84, -0.14];
/// The hammer lies on his shoulder, his head low between them.
const IDLE: Pose = t(p(
    [0.0, -0.05, 0.03],
    O,
    [-0.20, 0.10, 0.0],
    [0.14, -0.10, 0.0],
    FEET,
    [0.46, 1.06, -0.30],
    [0.10, 0.92, 0.42],
    HANG,
    0.0,
    1.0,
));
/// From the right and down to the left, and back again.
const R_W: Pose = t(p(
    [0.0, -0.04, 0.03],
    [0.0, -0.45, 0.0],
    [0.14, -0.50, 0.0],
    [-0.05, 0.60, 0.0],
    SQUAT,
    [0.40, 1.55, 0.02],
    [0.45, 0.70, 0.55],
    HANG,
    1.0,
    1.0,
));
const R_H: Pose = t(p(
    [0.0, -0.20, 0.0],
    [0.0, 0.15, 0.0],
    [-0.55, 0.15, 0.0],
    [0.34, -0.15, 0.0],
    SQUAT,
    [0.06, 0.92, -0.56],
    [-0.20, -0.62, -0.75],
    HANG,
    1.0,
    1.0,
));
const L_W: Pose = t(p(
    [0.0, -0.04, 0.03],
    [0.0, 0.45, 0.0],
    [0.14, 0.50, 0.0],
    [-0.05, -0.60, 0.0],
    SQUAT,
    [-0.14, 1.55, -0.04],
    [-0.50, 0.70, 0.50],
    HANG,
    1.0,
    1.0,
));
const L_H: Pose = t(p(
    [0.0, -0.20, 0.0],
    [0.0, -0.15, 0.0],
    [-0.55, -0.15, 0.0],
    [0.34, 0.15, 0.0],
    SQUAT,
    [0.16, 0.92, -0.56],
    [0.22, -0.62, -0.75],
    HANG,
    1.0,
    1.0,
));
/// At the knee, flat.
const LOW_W: Pose = t(p(
    [0.0, -0.22, 0.04],
    [0.0, -0.80, 0.0],
    [-0.30, -0.75, 0.0],
    [0.20, 1.10, 0.0],
    SQUAT,
    [0.46, 0.82, 0.02],
    [0.60, -0.45, 0.60],
    HANG,
    1.0,
    1.0,
));
const LOW_H: Pose = t(p(
    [0.0, -0.30, 0.0],
    [0.0, 0.10, 0.0],
    [-0.55, 0.10, 0.0],
    [0.34, -0.10, 0.0],
    SQUAT,
    [0.10, 0.78, -0.56],
    [-0.05, -0.28, -1.0],
    HANG,
    1.0,
    1.0,
));
const LOW_F: Pose = t(p(
    [0.0, -0.24, 0.0],
    [0.0, 0.85, 0.0],
    [-0.38, 0.75, 0.0],
    [0.22, -0.90, 0.0],
    SQUAT,
    [-0.26, 0.88, -0.34],
    [-0.90, -0.28, -0.20],
    HANG,
    1.0,
    1.0,
));
/// The late one: up over his head, and down.
const TOP: Pose = t(p(
    [0.0, 0.01, 0.05],
    O,
    [0.30, 0.0, 0.0],
    [-0.14, 0.0, 0.0],
    BRACE,
    [0.16, 1.86, 0.04],
    [0.05, 0.45, 0.90],
    HANG,
    1.0,
    1.0,
));
const SLAM: Pose = t(p(
    [0.0, -0.26, 0.08],
    O,
    [-0.72, 0.0, 0.0],
    [0.38, 0.0, 0.0],
    BRACE,
    [0.08, 0.82, -0.62],
    [0.0, -0.66, -0.80],
    HANG,
    1.0,
    0.0,
));
/// Over his shoulder for the tongs, and away with them.
const REACH: Pose = t(p(
    [0.0, -0.05, 0.05],
    [0.0, 0.40, 0.0],
    [0.16, 0.45, 0.0],
    [-0.05, -0.75, 0.0],
    FEET,
    [0.48, 0.90, -0.20],
    [0.20, -0.60, -0.70],
    [-0.22, 1.76, 0.22],
    0.0,
    1.0,
));
const FLING: Pose = t(p(
    [0.0, -0.16, -0.06],
    [0.0, -0.30, 0.0],
    [-0.42, -0.35, 0.0],
    [0.28, 0.55, 0.0],
    BRACE,
    [0.52, 0.90, -0.02],
    [0.30, -0.60, 0.20],
    [-0.14, 1.34, -0.80],
    0.0,
    1.0,
));
/// The charge: the head drags on the floor behind him, then comes through.
const DRAG: Pose = t(p(
    [0.0, -0.20, -0.08],
    [0.0, -0.35, 0.0],
    [-0.55, -0.30, 0.0],
    [0.38, 0.55, 0.0],
    BRACE,
    [0.46, 0.86, 0.04],
    [0.20, -0.55, 0.80],
    HANG,
    1.0,
    1.0,
));
/// At the anvil: bent over it, the head of the hammer in the coals before him.
const FORGE: Pose = t(p(
    [0.0, -0.10, 0.02],
    O,
    [-0.42, 0.0, 0.0],
    [0.20, 0.0, 0.0],
    FEET,
    [0.20, 0.98, -0.50],
    [-0.05, -0.30, -1.0],
    HANG,
    1.0,
    0.0,
));
const TAP: Pose = t(p(
    [0.0, -0.06, 0.02],
    O,
    [-0.24, -0.12, 0.0],
    [0.14, 0.10, 0.0],
    FEET,
    [0.40, 1.30, -0.30],
    [0.0, 0.65, -0.55],
    [-0.24, 0.98, -0.52],
    0.0,
    1.0,
));
const LOOK: Pose = t(p(
    [0.0, -0.02, 0.02],
    O,
    [0.05, 0.0, 0.0],
    [0.20, -0.25, 0.0],
    FEET,
    [0.46, 0.84, -0.10],
    [0.10, -0.90, 0.30],
    [-0.24, 1.66, -0.46],
    0.0,
    1.0,
));
const BREAK: Pose = t(p(
    [0.0, -0.14, 0.0],
    O,
    [-0.35, 0.0, 0.0],
    [0.25, 0.0, 0.0],
    [[-0.22, 0.20, 0.3, 0.0, 0.34], [0.20, -0.10, -0.35, 0.0, 0.0]],
    [0.20, 0.90, -0.46],
    [-0.90, -0.30, -0.2],
    [-0.24, 0.90, -0.46],
    0.0,
    1.0,
));

/// None: he does as Og does.
pub fn act(name: &str, t: f32, len: f32, hits: &[f32], far: f32, going: f32) -> Option<Pose> {
    let h = hits.first().copied().unwrap_or(len * 0.6);
    let len = len.max(h + 0.3);
    // Out of the body first, then it waits a moment at the top, then it falls.
    let swing = |w: Pose, hit: Pose, after: Pose| {
        along(
            &[
                (0.0, IDLE, false),
                (h * 0.55, w, false),
                (h - 0.2, w, false),
                (h, hit, true),
                (h + 0.22, after, false),
                (h + 0.45, after, false),
                (len.max(h + 0.6), IDLE, false),
            ],
            t,
        )
    };
    Some(match name {
        "beat1" | "hot1" => swing(R_W, R_H, R_H),
        "beat2" | "hot2" => swing(L_W, L_H, L_H),
        "beat3" | "hot3" => swing(LOW_W, LOW_H, LOW_F),
        "beat4" | "hot4" => swing(TOP, SLAM, SLAM),
        "spin" => swing(LOW_W, LOW_H, LOW_F),
        "tongs" => swing(REACH, FLING, FLING),
        "charge" => along(
            &[
                (0.0, IDLE, false),
                (h * 0.5, DRAG, false),
                (h - 0.2, DRAG, false),
                (h, LOW_H, true),
                (h + 0.8, SLAM, false),
                (h + 1.0, SLAM, false),
                (len.max(h + 1.3), IDLE, false),
            ],
            t,
        ),
        "walk" | "fetch" => {
            let mut q = walk(far, t, going);
            for i in (0..15).chain(25..N) {
                q[i] += IDLE[i] - STAND[i];
            }
            q
        }
        "heat" => {
            let mut q =
                along(&[(0.0, IDLE, false), (0.7, FORGE, false), (len - 0.5, FORGE, false), (len, IDLE, false)], t);
            q[6] += 0.03 * (t * 6.0).sin() * smooth(t - 0.6);
            q
        }
        // He holds his arms: the shaft shakes in them.
        "rung" => {
            let mut q = along(
                &[
                    (0.0, SLAM, false),
                    (0.25, REEL, false),
                    (0.7, FORGE, false),
                    (len - 0.4, FORGE, false),
                    (len, IDLE, false),
                ],
                t,
            );
            let k = (t * 31.0).sin() * smooth((len - t) / len);
            q[25] += 0.03 * k;
            q[26] += 0.04 * k;
            q
        }
        // At the blade he is making: short blows, and he does not look up.
        "sit" => {
            let u = (t / 0.9).fract();
            mix(&FORGE, &TAP, if u < 0.8 { smooth(u / 0.8) } else { 1.0 - (u - 0.8) / 0.2 })
        }
        "rise" => along(
            &[
                (0.0, FORGE, false),
                (len * 0.28, LOOK, false),
                (len * 0.45, LOOK, false),
                (len * 0.6, BREAK, true),
                (len * 0.72, BREAK, false),
                (len, IDLE, false),
            ],
            t,
        ),
        "rage" => along(
            &[
                (0.0, IDLE, false),
                (len * 0.4, TOP, false),
                (len * 0.68, TOP, false),
                (len * 0.8, SLAM, true),
                (len * 0.9, SLAM, false),
                (len, IDLE, false),
            ],
            t,
        ),
        "stagger" => {
            along(&[(0.0, IDLE, false), (0.18, REEL, false), (len * 0.75, REEL, false), (len, IDLE, false)], t)
        }
        "fall" => along(
            &[
                (0.0, IDLE, false),
                (len * 0.12, REEL, false),
                (len * 0.42, KNEEL, true),
                (len * 0.62, KNEEL, false),
                (len, LIE, true),
            ],
            t,
        ),
        _ => return None,
    })
}
