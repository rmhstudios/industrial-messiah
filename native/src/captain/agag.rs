//! The movements of agag: his poses and how his acts run through them. The solving is in captain.rs. All of him is slow but his hands, he stands on the tips of
//! his feet, and there is a blade in each hand: `two` says where the left one points.
use super::*;

const TOES: [[f32; 5]; 2] = [[-0.045, 0.10, 0.06, 0.0, 0.0], [0.05, -0.08, -0.2, 0.0, 0.0]];
const APART: [[f32; 5]; 2] = [[-0.14, 0.24, 0.2, 0.0, 0.0], [0.14, -0.20, -0.4, 0.0, 0.0]];
const ONE_FOOT: [[f32; 5]; 2] = [[-0.03, 0.02, 0.1, 0.0, 0.0], [0.10, -0.10, -0.3, 0.8, 0.42]];
const STAND: Pose = two(
    p(
        O,
        O,
        [0.05, 0.12, 0.03],
        [-0.04, -0.22, -0.06],
        TOES,
        [0.34, 0.98, -0.18],
        [0.35, -0.75, -0.45],
        [-0.40, 1.15, -0.22],
        0.0,
        1.0,
    ),
    [-0.25, 0.90, -0.30],
);
/// Across, from the right.
const A_W: Pose = two(
    p(
        [0.0, 0.01, 0.0],
        [0.0, -0.3, 0.0],
        [0.04, -0.55, 0.0],
        [0.0, 0.6, 0.0],
        ONE_FOOT,
        [0.58, 1.30, 0.05],
        [0.85, 0.15, 0.50],
        [-0.34, 1.10, -0.30],
        0.0,
        1.0,
    ),
    [-0.2, 0.9, -0.4],
);
const A_H: Pose = two(
    p(
        [0.0, -0.06, -0.05],
        [0.0, 0.2, 0.0],
        [-0.14, 0.35, 0.0],
        [0.05, -0.4, 0.0],
        APART,
        [-0.05, 1.10, -0.55],
        [-0.70, 0.0, -0.70],
        [-0.50, 1.05, -0.05],
        0.0,
        1.0,
    ),
    [-0.5, 0.5, 0.6],
);
/// And back, with the left.
const B_W: Pose = two(
    p(
        [0.0, 0.01, 0.0],
        [0.0, 0.35, 0.0],
        [0.04, 0.60, 0.0],
        [0.0, -0.65, 0.0],
        APART,
        [0.30, 1.00, -0.30],
        [0.2, -0.8, -0.5],
        [-0.60, 1.30, 0.05],
        0.0,
        1.0,
    ),
    [-0.85, 0.15, 0.50],
);
const B_H: Pose = two(
    p(
        [0.0, -0.06, -0.05],
        [0.0, -0.2, 0.0],
        [-0.14, -0.35, 0.0],
        [0.05, 0.4, 0.0],
        APART,
        [0.50, 1.00, -0.05],
        [0.5, -0.5, 0.6],
        [0.05, 1.10, -0.55],
        0.0,
        1.0,
    ),
    [0.70, 0.0, -0.70],
);
/// The turn with both blades: coiled on one foot, and both arms out as he has come round.
const T_W: Pose = two(
    p(
        [0.0, 0.03, 0.0],
        [0.0, -1.1, 0.0],
        [0.05, -0.7, 0.0],
        [0.0, 1.0, 0.0],
        ONE_FOOT,
        [0.25, 1.55, 0.05],
        [0.3, 0.6, 0.7],
        [-0.45, 1.45, 0.0],
        0.0,
        1.0,
    ),
    [-0.3, 0.6, 0.7],
);
const T_H: Pose = two(
    p(
        [0.0, -0.08, 0.0],
        [0.0, 1.3, 0.0],
        [-0.12, 0.5, 0.0],
        [0.05, -0.8, 0.0],
        APART,
        [0.72, 1.18, -0.25],
        [1.0, 0.0, -0.3],
        [-0.72, 1.18, -0.25],
        0.0,
        1.0,
    ),
    [-1.0, 0.0, -0.3],
);
/// He bows, the plumes point at you, and both blades go out ahead.
const BOW: Pose = two(
    p(
        [0.0, -0.12, 0.06],
        O,
        [-0.75, 0.0, 0.0],
        [0.05, 0.0, 0.0],
        APART,
        [0.46, 0.85, 0.20],
        [0.2, -0.3, 0.9],
        [-0.46, 0.85, 0.20],
        0.0,
        1.0,
    ),
    [-0.2, -0.3, 0.9],
);
const STAB: Pose = two(
    p(
        [0.0, -0.28, -0.35],
        O,
        [-0.55, 0.0, 0.0],
        [0.40, 0.0, 0.0],
        [[-0.10, 0.62, 0.0, 0.0, 0.0], [0.10, -0.50, -0.3, 0.9, 0.0]],
        [0.12, 1.02, -0.85],
        [0.0, 0.0, -1.0],
        [-0.12, 1.02, -0.85],
        0.0,
        0.0,
    ),
    [0.0, 0.0, -1.0],
);
/// The answer: the left blade lies along his arm, point down, and then it goes up and across.
const HOLD: Pose = two(
    p(
        O,
        [0.0, 0.3, 0.0],
        [0.02, 0.4, 0.0],
        [0.0, -0.6, 0.0],
        TOES,
        [0.36, 0.95, -0.10],
        [0.3, -0.8, -0.4],
        [-0.22, 1.20, -0.40],
        0.0,
        1.0,
    ),
    [-0.35, -0.90, 0.20],
);
const CUT: Pose = two(
    p(
        [0.0, -0.05, -0.08],
        [0.0, -0.25, 0.0],
        [-0.14, -0.35, 0.0],
        [0.05, 0.45, 0.0],
        APART,
        [0.42, 0.95, 0.0],
        [0.3, -0.7, 0.4],
        [0.02, 1.25, -0.60],
        0.0,
        1.0,
    ),
    [0.55, 0.35, -0.75],
);
/// On one foot, his back half turned: the bangles are silent.
const AWAY: Pose = two(
    p(
        [0.0, -0.02, 0.0],
        [0.0, 2.2, 0.0],
        [-0.10, 0.2, 0.05],
        [0.20, -0.3, 0.0],
        ONE_FOOT,
        [0.55, 0.90, -0.05],
        [0.5, -0.85, 0.0],
        [-0.55, 0.90, -0.05],
        0.0,
        1.0,
    ),
    [-0.5, -0.85, 0.0],
);
const KNEEL: Pose = two(
    p(
        [0.0, -0.42, 0.0],
        O,
        [-0.30, 0.0, 0.05],
        [-0.30, 0.0, 0.0],
        [[-0.10, -0.30, 0.1, 1.1, 0.0], [0.12, -0.24, -0.2, 1.1, 0.0]],
        [0.45, 0.62, -0.30],
        [0.3, -0.4, -0.9],
        [-0.45, 0.62, -0.30],
        0.0,
        0.0,
    ),
    [-0.3, -0.4, -0.9],
);
const LIE: Pose = two(
    p(
        [0.0, -0.74, -0.20],
        [-1.46, 0.0, 0.0],
        [-0.04, 0.0, 0.0],
        [0.50, 0.55, 0.0],
        [[-0.10, -0.98, 0.1, 1.3, 0.0], [0.14, -0.90, -0.3, 1.3, 0.0]],
        [0.55, 0.12, -0.60],
        [0.3, 0.0, -1.0],
        [-0.45, 0.12, -0.90],
        0.0,
        0.0,
    ),
    [-0.3, 0.0, -1.0],
);
/// Coming between the veils and bowing, also what he does at half his health.
const GREET: Pose = two(
    p(
        [0.0, -0.10, 0.05],
        O,
        [-0.62, 0.0, 0.0],
        [-0.15, 0.0, 0.0],
        [[-0.05, 0.22, 0.1, 0.0, 0.0], [0.06, -0.20, -0.5, 0.0, 0.0]],
        [0.55, 0.92, 0.12],
        [0.5, -0.5, 0.7],
        [-0.20, 1.10, -0.32],
        0.0,
        1.0,
    ),
    [0.6, -0.6, -0.3],
);

/// On the tips of his feet, small quick steps under a body that hardly moves.
fn gait(far: f32, t: f32, going: f32) -> Pose {
    let mut q = STAND;
    let step = 0.74;
    let held = 0.55;
    let ph = (far / step).rem_euclid(1.0);
    for i in 0..2 {
        let x = (ph + 0.5 * i as f32).rem_euclid(1.0);
        let at = 15 + 5 * i;
        let half = step * held * 0.5;
        let (ahead, up) = if x < held {
            (half - x * step, 0.0)
        } else {
            let k = (x - held) / (1.0 - held);
            (-half + smooth(k) * 2.0 * half, 0.16 * (PI * k).sin())
        };
        q[at + 1] += (ahead - q[at + 1]) * going;
        q[at + 4] = up * going;
    }
    q[1] -= 0.006 * (t * 1.6).sin() * (1.0 - going) + 0.012 * going * (ph * 2.0 * TAU).cos();
    q[6] += 0.01 * (t * 1.6).sin();
    q
}
pub fn act(name: &str, t: f32, len: f32, hits: &[f32], far: f32, going: f32) -> Option<Pose> {
    let h = hits.first().copied().unwrap_or(len * 0.6);
    let len = len.max(h + 0.3);
    let blow = |w: Pose, hit: Pose| {
        along(
            &[
                (0.0, STAND, false),
                (h * 0.55, w, false),
                (h - 0.14, w, false),
                (h, hit, true),
                (h + 0.2, hit, false),
                (len.max(h + 0.45), STAND, false),
            ],
            t,
        )
    };
    Some(match name {
        "one" => blow(A_W, A_H),
        "two" => blow(B_W, B_H),
        "three" => along(
            &[
                (0.0, STAND, false),
                (h * 0.5, T_W, false),
                (h - 0.18, T_W, false),
                (h, T_H, true),
                (h + 0.2, T_H, false),
                (len.max(h + 0.45), STAND, false),
            ],
            t,
        ),
        "thrust" => along(
            &[
                (0.0, STAND, false),
                (h * 0.4, BOW, false),
                (h - 0.2, BOW, false),
                (h, STAB, true),
                (h + 0.35, STAB, false),
                (len.max(h + 0.7), STAND, false),
            ],
            t,
        ),
        "answer" | "shade" => blow(HOLD, CUT),
        "stuck" => along(&[(0.0, T_H, false), (0.3, AWAY, false), (len, AWAY, false)], t),
        "free" => along(&[(0.0, AWAY, false), (len, STAND, false)], t),
        "sit" => {
            let mut q = GREET;
            q[6] += 0.015 * (t * 1.1).sin();
            q
        }
        "rise" => along(
            &[(0.0, GREET, false), (len * 0.35, GREET, false), (len * 0.75, STAND, false), (len, STAND, false)],
            t,
        ),
        "rage" => {
            along(&[(0.0, STAND, false), (len * 0.3, GREET, false), (len * 0.75, GREET, false), (len, STAND, false)], t)
        }
        "stagger" => {
            along(&[(0.0, STAND, false), (0.18, AWAY, false), (len * 0.75, AWAY, false), (len, STAND, false)], t)
        }
        "fall" => {
            along(&[(0.0, STAND, false), (len * 0.45, KNEEL, true), (len * 0.65, KNEEL, false), (len, LIE, true)], t)
        }
        _ => gait(far, t, going),
    })
}
