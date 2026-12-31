//! The movements of nimrod: his poses and how his acts run through them. The solving is in captain.rs.
//! His bow is in the left hand: in his rows the hilt and the point are the bow's, the free hand is the right one, and `grip` lifts its elbow as he draws.
use super::*;

const SIDE: [[f32; 5]; 2] = [[-0.10, 0.34, 0.10, 0.0, 0.0], [0.12, -0.30, -1.30, 0.0, 0.0]];
const KNELT: [[f32; 5]; 2] = [[-0.12, 0.34, 0.10, 0.0, 0.0], [0.16, -0.34, -1.20, 1.1, 0.0]];
const TUCK: [[f32; 5]; 2] = [[-0.18, 0.20, 0.3, 0.5, 0.38], [0.18, -0.14, -0.4, 0.8, 0.30]];
const TURNED: [f32; 3] = [0.0, -1.15, 0.0];
const STAND: Pose = p([0.0, -0.03, 0.0], O, [-0.03, 0.22, 0.0], [0.02, -0.24, 0.0], [[-0.17, 0.10, 0.30, 0.0, 0.0], [0.16, -0.10, -0.45, 0.0, 0.0]], [-0.44, 1.12, -0.24], [0.06, 1.0, -0.06], [0.32, 0.92, -0.18], 0.0, 1.0);
const NOCK: Pose = p([0.0, -0.06, 0.0], TURNED, [-0.06, -0.20, 0.05], [0.04, 1.20, 0.0], SIDE, [-0.08, 1.40, -0.58], [0.10, 1.0, 0.0], [-0.04, 1.40, -0.36], 0.4, 0.0);
const AIM: Pose = p([0.0, -0.07, 0.0], TURNED, [-0.06, -0.20, 0.05], [0.04, 1.25, 0.0], SIDE, [-0.05, 1.50, -0.62], [0.10, 1.0, 0.0], [0.10, 1.52, 0.10], 1.0, 0.0);
const LOOSE: Pose = p([0.0, -0.07, 0.02], TURNED, [-0.04, -0.24, 0.05], [0.04, 1.25, 0.0], SIDE, [-0.08, 1.48, -0.63], [0.30, 0.95, 0.0], [0.34, 1.56, 0.20], 1.0, 0.0);
const MARK: Pose = p([0.0, -0.02, 0.0], O, [0.06, -0.10, 0.0], [-0.08, 0.05, 0.0], FEET, [-0.46, 1.06, -0.20], [0.06, 1.0, -0.06], [0.22, 1.90, -0.45], 0.0, 1.0);
const SKY: Pose = p([0.0, -0.06, 0.02], O, [0.36, 0.0, 0.0], [0.40, 0.0, 0.0], BRACE, [-0.06, 1.95, -0.22], [1.0, 0.05, 0.20], [0.02, 1.50, -0.12], 1.0, 0.0);
/// The long arrow: down on one knee, and the tips of the bow nearly meet.
const KDRAW: Pose = p([0.0, -0.42, 0.0], TURNED, [-0.06, -0.20, 0.05], [0.04, 1.25, 0.0], KNELT, [-0.05, 1.12, -0.64], [0.10, 1.0, 0.0], [0.12, 1.14, 0.18], 1.0, 0.0);
const KLOOSE: Pose = p([0.0, -0.42, 0.04], TURNED, [0.02, -0.26, 0.05], [0.04, 1.25, 0.0], KNELT, [-0.08, 1.10, -0.65], [0.35, 0.93, 0.0], [0.38, 1.20, 0.30], 1.0, 0.0);
/// The bow as a staff, both fists on it like an oar.
const ST_W: Pose = p([0.0, -0.10, 0.04], [0.0, 0.55, 0.0], [-0.10, 0.60, 0.0], [0.05, -0.90, 0.0], WIDE, [-0.20, 1.25, -0.10], [-0.85, 0.15, 0.50], [0.20, 1.22, -0.20], 0.0, 1.0);
const ST_H: Pose = p([0.0, -0.14, 0.0], O, [-0.30, -0.10, 0.0], [0.15, 0.0, 0.0], WIDE, [-0.14, 1.12, -0.55], [-0.30, 0.0, -1.0], [0.08, 1.14, -0.30], 0.0, 1.0);
const ST_F: Pose = p([0.0, -0.12, 0.0], [0.0, -0.55, 0.0], [-0.20, -0.60, 0.0], [0.10, 0.85, 0.0], WIDE, [0.18, 1.18, -0.36], [0.90, 0.0, -0.35], [-0.20, 1.15, -0.28], 0.0, 1.0);
const LOW_W: Pose = p([0.0, -0.30, 0.04], [0.0, 0.55, 0.0], [-0.40, 0.60, 0.0], [0.25, -0.90, 0.0], WIDE, [-0.30, 0.82, -0.14], [-0.80, -0.35, 0.45], [0.06, 0.95, -0.24], 0.0, 1.0);
const LOW_H: Pose = p([0.0, -0.34, 0.0], O, [-0.60, -0.05, 0.0], [0.40, 0.0, 0.0], WIDE, [-0.14, 0.74, -0.58], [-0.40, -0.40, -0.85], [0.06, 0.92, -0.36], 0.0, 1.0);
const LOW_F: Pose = p([0.0, -0.30, 0.0], [0.0, -0.55, 0.0], [-0.45, -0.60, 0.0], [0.30, 0.85, 0.0], WIDE, [0.20, 0.80, -0.38], [0.85, -0.35, -0.35], [-0.18, 0.95, -0.34], 0.0, 1.0);
const PU_W: Pose = p([0.0, -0.14, 0.14], O, [0.05, 0.0, 0.0], [-0.02, 0.0, 0.0], BRACE, [-0.24, 1.18, -0.06], [-1.0, 0.0, 0.0], [0.24, 1.18, -0.06], 0.0, 1.0);
const PU_H: Pose = p([0.0, -0.16, -0.14], O, [-0.34, 0.0, 0.0], [0.24, 0.0, 0.0], BRACE, [-0.24, 1.26, -0.66], [-1.0, 0.0, 0.0], [0.24, 1.26, -0.66], 0.0, 1.0);
const CROUCH: Pose = p([0.0, -0.30, 0.0], O, [-0.40, 0.0, 0.0], [0.25, 0.0, 0.0], WIDE, [-0.46, 0.88, -0.20], [0.10, 1.0, -0.3], [0.40, 0.80, 0.0], 0.0, 1.0);
const AIR: Pose = p([0.0, 0.28, 0.0], O, [-0.10, 0.0, 0.0], [0.10, 0.0, 0.0], TUCK, [-0.60, 1.35, -0.20], [0.30, 1.0, 0.0], [0.62, 1.30, -0.05], 0.0, 1.0);
/// The string is empty: the bow planted, his head low over it.
const STRING: Pose = p([0.0, -0.20, 0.0], O, [-0.48, 0.10, 0.0], [-0.10, 0.0, 0.0], BRACE, [-0.22, 0.95, -0.50], [0.05, 1.0, 0.0], [0.00, 1.22, -0.42], 0.0, 0.0);
const SIT: Pose = p([0.0, -0.40, 0.12], O, [-0.24, 0.0, 0.0], [0.06, 0.0, 0.0], [[-0.24, 0.34, 0.25, 0.0, 0.0], [0.22, 0.28, -0.3, 0.0, 0.0]], [-0.40, 0.98, -0.50], [0.10, 0.98, -0.12], [0.28, 0.72, -0.40], 0.0, 0.0);
const CUT: Pose = p([0.0, 0.0, 0.02], O, [0.22, -0.30, 0.0], [-0.25, 0.20, 0.0], WIDE, [-0.30, 1.90, -0.10], [0.30, 0.90, 0.30], [0.50, 1.10, -0.20], 0.0, 1.0);
const CUT2: Pose = p([0.0, -0.20, 0.0], O, [-0.40, 0.30, 0.0], [0.20, -0.20, 0.0], WIDE, [0.05, 0.90, -0.55], [0.80, -0.20, -0.55], [0.50, 1.00, 0.05], 0.0, 1.0);
const REEL: Pose = p([0.0, -0.08, 0.15], O, [0.38, -0.25, 0.14], [0.30, 0.35, 0.12], [[-0.20, 0.14, 0.35, 0.0, 0.0], [0.26, -0.42, -0.6, 0.0, 0.0]], [-0.66, 1.10, 0.06], [-0.60, 0.70, 0.30], [0.66, 1.20, -0.10], 0.0, 1.0);
const KNEEL: Pose = p([0.0, -0.40, 0.0], O, [-0.26, 0.0, 0.05], [-0.28, 0.0, 0.0], [[-0.20, -0.30, 0.1, 1.1, 0.0], [0.22, -0.24, -0.2, 1.1, 0.0]], [-0.50, 0.70, -0.30], [0.10, 1.0, -0.2], [0.44, 0.66, -0.24], 0.0, 0.0);
const LIE: Pose = p([0.0, -0.72, -0.20], [-1.46, 0.0, 0.0], [-0.04, 0.0, 0.0], [0.50, 0.55, 0.0], [[-0.22, -0.98, 0.1, 1.3, 0.0], [0.24, -0.90, -0.3, 1.3, 0.0]], [-0.70, 0.12, -0.64], [-0.90, 0.0, -0.40], [0.54, 0.12, -0.96], 0.0, 0.0);

pub fn act(name: &str, t: f32, len: f32, hits: &[f32], far: f32, going: f32) -> Option<Pose> {
    let h = hits.first().copied().unwrap_or(len * 0.6); let len = len.max(h + 0.15);
    let shot = |from: Pose| along(&[(0.0, from, false), (h * 0.75, AIM, false), (h, AIM, false), (h + 0.06, LOOSE, true), (h + 0.15, LOOSE, false), (len.max(h + 0.3), NOCK, false)], t);
    let blow = |w: Pose, hit: Pose, after: Pose| along(&[(0.0, STAND, false), (h * 0.55, w, false), (h - 0.18, w, false), (h, hit, true), (h + 0.16, after, false), (len.max(h + 0.4), STAND, false)], t);
    Some(match name {
        "mark" => along(&[(0.0, STAND, false), (len * 0.3, MARK, false), (len * 0.75, MARK, false), (len, NOCK, false)], t),
        "arrow1" | "arrow2" | "arrow3" => shot(NOCK),
        "long" => along(&[(0.0, STAND, false), (h * 0.3, KNELT_NOCK, false), (h * 0.85, KDRAW, false), (h, KDRAW, false), (h + 0.07, KLOOSE, true), (h + 0.4, KLOOSE, false), (len.max(h + 0.6), STAND, false)], t),
        "rain" => along(&[(0.0, STAND, false), (h * 0.8, SKY, false), (h, SKY, false), (h + 0.08, mix(&SKY, &STAND, 0.25), true), (h + 0.3, SKY, false), (len.max(h + 0.5), STAND, false)], t),
        "staff1" => blow(ST_W, ST_H, ST_F),
        "staff2" => blow(LOW_W, LOW_H, LOW_F),
        "push" => blow(PU_W, PU_H, PU_H),
        "leap" => along(&[(0.0, STAND, false), (len * 0.12, CROUCH, false), (len * 0.4, AIR, false), (len * 0.75, CROUCH, true), (len, STAND, false)], t),
        "stuck" => { let mut q = STRING; let w = (t * 6.0).sin().max(0.0); q[32] += 0.06 * w; q[6] += 0.05 * w; q }
        "free" => along(&[(0.0, STRING, false), (len, NOCK, false)], t),
        "sit" => { let mut q = SIT; q[6] += 0.02 * (t * 1.1).sin(); q }
        "rise" => along(&[(0.0, SIT, false), (len * 0.45, CROUCH, false), (len * 0.8, STAND, false), (len, STAND, false)], t),
        "rage" => along(&[(0.0, STAND, false), (len * 0.35, CUT, false), (len * 0.55, CUT, false), (len * 0.65, CUT2, true), (len * 0.85, CUT2, false), (len, STAND, false)], t),
        "stagger" => along(&[(0.0, STAND, false), (0.18, REEL, false), (len * 0.75, REEL, false), (len, STAND, false)], t),
        "fall" => along(&[(0.0, STAND, false), (len * 0.12, REEL, false), (len * 0.42, KNEEL, true), (len * 0.62, KNEEL, false), (len, LIE, true)], t),
        _ => { let w = walk(far, t, going); let mut q = STAND; for i in [0, 1, 5, 7].into_iter().chain(15..25) { q[i] = w[i]; } q }
    })
}
const KNELT_NOCK: Pose = p([0.0, -0.40, 0.0], TURNED, [-0.10, -0.20, 0.05], [0.04, 1.20, 0.0], KNELT, [-0.08, 1.02, -0.58], [0.10, 1.0, 0.0], [-0.04, 1.02, -0.36], 0.4, 0.0);
