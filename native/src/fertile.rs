//! How fertile the ground is: how many times as fast manna is dug in each cell of the grid of `spice`. Made from the world's seed
//! and `Data.FERTILE` alone, so every machine has the same. Only plain f32 arithmetic, sqrt and `smooth`, no exp or pow.
use crate::noise::{lerp, smooth, Noise};

/// `k`: [base, noise, meadow, meadow noise, rich, rich noise, full, none, edge], see `SpiceField`. fields: (x, z, radius), the first
/// is the First Meadow. rocks: the stronghold rock beside each field, the first has none. at: the middle of a cell.
pub fn map(
    seed: i64,
    fields: &[(f32, f32, f32)],
    rocks: &[(f32, f32)],
    k: &[f32],
    cells: usize,
    at: impl Fn(usize) -> (f32, f32),
) -> Vec<f32> {
    let noise = Noise::new((seed as i32).wrapping_add(131), 0.012, 3);
    let dist = |p: (f32, f32), x: f32, z: f32| ((p.0 - x) * (p.0 - x) + (p.1 - z) * (p.1 - z)).sqrt();
    (0..cells)
        .map(|c| {
            let p = at(c);
            let n = noise.at(p.0, p.1);
            let base = k[0] + k[1] * n;
            let mut best = base;
            for (i, f) in fields.iter().enumerate() {
                let (w, top) = if i == 0 {
                    (1.0 - smooth(f.2 * 1.4, f.2 * 1.7, dist(p, f.0, f.1)), k[2] + k[3] * n)
                } else {
                    let r = rocks[i];
                    (1.0 - smooth(k[8] + k[6] * f.2, k[8] + k[7] * f.2, dist(p, r.0, r.1)), k[4] + k[5] * n)
                };
                if w > 0.0 {
                    best = best.max(lerp(base, top, w));
                }
            }
            best
        })
        .collect()
}
