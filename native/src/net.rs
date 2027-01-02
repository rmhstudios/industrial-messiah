//! Slow noise over the wild land, reckoned every 8 m and drawn round between that. Nobody can measure the difference, and it takes a fraction of the time.
use crate::terrain::{HALF, N, STEP};
use rayon::prelude::*;

const G: usize = 4;                  // points of the land between two of these
const M: usize = (N - 1) / G + 4;    // of them to a side: one more before, two behind
pub struct Net<const F: usize>(Vec<Vec<[f32; F]>>);
/// The four weights of the points round a place `t` of the way from the second to the third.
fn four(t: f32) -> [f32; 4] { [((-0.5 * t + 1.0) * t - 0.5) * t, (1.5 * t - 2.5) * t * t + 1.0, ((-1.5 * t + 2.0) * t + 0.5) * t, (0.5 * t - 0.5) * t * t] }
impl<const F: usize> Net<F> {
    pub fn new(all_cores: bool, of: impl Fn(f32, f32) -> [f32; F] + Sync) -> Self {
        let at = |i: usize| (i as f32 - 1.0) * G as f32 * STEP - HALF; let line = |j: usize| -> Vec<[f32; F]> { (0..M).map(|i| of(at(i), at(j))).collect() };
        Net(if all_cores { (0..M).into_par_iter().map(line).collect() } else { (0..M).map(line).collect() })
    }
    /// What `at` needs for the `j`th row of the land.
    pub fn row(&self, j: usize) -> Vec<[f32; F]> { let w = four((j % G) as f32 / G as f32); let l = [0, 1, 2, 3].map(|k| &self.0[(j / G + k).min(M - 1)]); (0..M).map(|i| std::array::from_fn(|f| (0..4).map(|k| w[k] * l[k][i][f]).sum())).collect() }
    pub fn at(row: &[[f32; F]], i: usize) -> [f32; F] { let w = four((i % G) as f32 / G as f32); let q = [0, 1, 2, 3].map(|k| &row[(i / G + k).min(M - 1)]); std::array::from_fn(|f| (0..4).map(|k| w[k] * q[k][f]).sum()) }
}
