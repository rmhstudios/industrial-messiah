//! Which water freezes. Water lies in many separate ponds and stretches of river. A body whose water hardly runs on the whole is still, and
//! all of it freezes or none, so there is no edge in the middle of a lake. From the seed alone, so host and guests agree without a word, and reckoned
//! once, with the land, before anything levels it. Ice is max(land, level) on what is still, see `NativeTerrain::height`.
use crate::garden::{flow, RIVER};
use crate::terrain::{HALF, N, STEP};

/// Mean run of a body below which it is still, 0..1 as in the flow. About half of the water of a world lies in such bodies: 54, 47 and 53 percent of seeds 1, 7 and 42.
pub const STILL: f32 = 0.68;

#[derive(Default)]
pub struct Ice {
    pub level: f32,      // how high the water stands, and the top of the ice with it
    still: Vec<bool>,    // for every height of the surface: under water, in a still body
    pub texels: Vec<u8>, // 512 x 512 for the picture of the water: 255 on still bodies and a step into their banks
}

/// The bodies: what lies under water and touches, corners too, so that no cell of the ground has water of two. Calls `each` with the places of every body.
fn bodies(h: &[f32], level: f32, mut each: impl FnMut(&[u32])) {
    let mut seen = vec![false; N * N];
    let mut body: Vec<u32> = vec![];
    for start in 0..N * N {
        if seen[start] || h[start] >= level {
            continue;
        }
        seen[start] = true;
        body.clear();
        body.push(start as u32);
        let mut at = 0;
        while at < body.len() {
            let k = body[at] as usize;
            at += 1;
            let (i, j) = (k % N, k / N);
            for b in j.saturating_sub(1)..=(j + 1).min(N - 1) {
                for a in i.saturating_sub(1)..=(i + 1).min(N - 1) {
                    let q = b * N + a;
                    if !seen[q] && h[q] < level {
                        seen[q] = true;
                        body.push(q as u32);
                    }
                }
            }
        }
        each(&body);
    }
}

impl Ice {
    pub fn new(h: &[f32], level: f32, all_cores: bool) -> Ice {
        let mut ice = Ice { level, still: vec![false; N * N], texels: vec![0; RIVER * RIVER] };
        if level < -900.0 {
            return ice;
        }
        let run = flow(h, level, all_cores);
        let size = 2.0 * HALF / RIVER as f32;
        let texel = |v: usize| ((v as f32 * STEP / size) as usize).min(RIVER - 1);
        bodies(h, level, |body| {
            let sum: f64 = body
                .iter()
                .map(|&k| {
                    let f = run[texel(k as usize / N) * RIVER + texel(k as usize % N)];
                    (f[0].hypot(f[1])) as f64
                })
                .sum();
            if sum < STILL as f64 * body.len() as f64 {
                for &k in body {
                    ice.still[k as usize] = true;
                }
            }
        });
        // the picture: a texel has 3 x 3 heights. Running water wins, and a dry one beside still water belongs to it, or the ice would fade out before the bank
        let wide = (size / STEP) as usize;
        let kind: Vec<u8> = (0..RIVER * RIVER)
            .map(|t| {
                let (i, j) = (t % RIVER * wide, t / RIVER * wide);
                let mut k = 0;
                for b in j..=(j + wide).min(N - 1) {
                    for a in i..=(i + wide).min(N - 1) {
                        let q = b * N + a;
                        if h[q] < level {
                            k |= if ice.still[q] { 1 } else { 2 };
                        }
                    }
                }
                k
            })
            .collect();
        for t in 0..RIVER * RIVER {
            let (i, j) = (t % RIVER, t / RIVER);
            let near = || {
                (j.saturating_sub(1)..=(j + 1).min(RIVER - 1))
                    .any(|b| (i.saturating_sub(1)..=(i + 1).min(RIVER - 1)).any(|a| kind[b * RIVER + a] == 1))
            };
            if kind[t] == 1 || kind[t] == 0 && near() {
                ice.texels[t] = 255;
            }
        }
        ice
    }
    /// Is a corner of the cell of the ground round there in a still body?
    pub fn by(&self, x: f32, z: f32) -> bool {
        if self.still.is_empty() || crate::caverns::below(x) || crate::clouds::above(x) {
            return false;
        }
        let fx = ((x + HALF) / STEP).clamp(0.0, N as f32 - 1.001);
        let fz = ((z + HALF) / STEP).clamp(0.0, N as f32 - 1.001);
        let k = fz as usize * N + fx as usize;
        self.still[k] || self.still[k + 1] || self.still[k + N] || self.still[k + N + 1]
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn whole_bodies_and_no_edge_between_two() {
        let mut h = vec![1.0f32; N * N];
        for k in [10 * N + 10, 11 * N + 11, 11 * N + 12, 40 * N + 40] {
            h[k] = -1.0;
        }
        let mut got = vec![];
        bodies(&h, 0.0, |b| got.push(b.len()));
        assert_eq!(got, vec![3, 1]);
    }
}
