//! How a captain carries himself at the table, see scripts/client/parley_stage.gd. Not a pose of his own: each of these is laid over the way he stands, out of his
//! own file, so that one set serves all four. He faces -z, and `toward` is the turn that would bring his eyes round to who looks at him.
use super::*;

pub fn is(name: &str) -> bool {
    matches!(name, "hear" | "speak" | "yes" | "no" | "threat")
}

fn bump(t: f32, from: f32, to: f32) -> f32 {
    if t <= from || t >= to {
        0.0
    } else {
        (PI * (t - from) / (to - from)).sin()
    }
}

/// `stand`: how he stands at this moment, breathing. The head goes to you, the rest follows a little.
pub fn act(name: &str, t: f32, len: f32, toward: f32, stand: Pose) -> Pose {
    let mut q = stand;
    // The weight goes from one foot to the other, slowly, and never quite to the same place.
    let sway = (t * 0.47).sin() * 0.7 + (t * 0.23).sin() * 0.3;
    q[6] *= 0.35; // he draws himself up: a stoop would hide his face from below
    q[0] += 0.022 * sway;
    q[4] += 0.025 * (t * 0.31).sin();
    q[8] -= 0.018 * sway;
    q[6] += 0.012 * (t * 1.4).sin();
    // His eyes on you, whatever his own stance does with his shoulders.
    q[10] = (toward - q[4] - q[7]).clamp(-0.9, 0.9) + 0.03 * (t * 0.61).sin();
    q[9] += 0.12 + 0.015 * (t * 0.53).sin();
    if name == "hear" {
        return q;
    }
    // Into it and out again, so that it ends as he began.
    let e = smooth(t / 0.45) * smooth((len - t) / 0.6);
    // The free hand is the one without the weapon in it: out on its own side of the body.
    let side = if q[31] < 0.0 { -1.0 } else { 1.0 };
    let mut hand = [q[31], q[32], q[33]];
    let mut open = 0.0;
    match name {
        "speak" => {
            open = e;
            hand =
                [side * (0.36 + 0.09 * (t * 3.3).sin()), 1.16 + 0.10 * (t * 4.1).sin(), -0.46 + 0.07 * (t * 2.7).sin()];
            q[9] += e * (0.07 * (t * 6.4).sin() + 0.04 * (t * 2.9).sin());
            q[10] += e * 0.09 * (t * 3.1).sin();
            q[7] += e * 0.07 * (t * 1.9).sin();
            q[6] -= e * 0.04;
        }
        "yes" => {
            // Deep and slow, then once more and less.
            let nod = bump(t, 0.15, 1.35) + 0.45 * bump(t, 1.25, 2.0);
            q[9] -= 0.62 * nod;
            q[6] -= 0.17 * nod;
            q[1] -= 0.015 * nod;
        }
        "no" => {
            // Away from you: the shoulders first, the head with them, and the hand sweeps it off.
            let away = if toward < 0.0 { 1.0 } else { -1.0 };
            let turn = smooth(t / 0.7) * smooth((len - t) / 0.7);
            q[7] += away * 0.55 * turn;
            q[10] += away * 0.55 * turn;
            q[9] += 0.10 * turn;
            q[6] += 0.05 * turn;
            open = turn;
            let flick = smooth((t - 0.55) / 0.5);
            hand = [side * (0.20 + 0.55 * flick), 1.12 + 0.12 * flick, -0.55 + 0.30 * flick];
        }
        "threat" => {
            let lean = smooth(t / 0.55) * smooth((len - t) / 0.75);
            q[6] -= 0.42 * lean;
            q[9] += 0.30 * lean;
            q[1] -= 0.06 * lean;
            q[2] -= 0.18 * lean;
            q[10] *= 1.0 + 0.15 * lean;
            q[26] += 0.12 * lean;
            q[27] -= 0.06 * lean;
            open = lean;
            hand = [side * 0.40, 0.98 + 0.012 * (t * 17.0).sin(), -0.50];
        }
        _ => {}
    }
    for (i, h) in hand.iter().enumerate() {
        q[31 + i] += (h - q[31 + i]) * open;
    }
    q[34] *= 1.0 - open;
    q
}
