//! 2D simplex noise with fractal octaves. Deterministic across platforms: integer hashing and plain f32 arithmetic only.

#[derive(Clone, Copy)]
pub struct Noise {
    seed: i32,
    freq: f32,
    oct: u32,
}

#[inline(always)]
fn hash(seed: i32, x: i32, y: i32) -> u32 {
    let mut h = (seed as u32) ^ (x as u32).wrapping_mul(0x27d4_eb2d) ^ (y as u32).wrapping_mul(0x1656_67b1);
    h = (h ^ (h >> 15)).wrapping_mul(0x85eb_ca77);
    h ^ (h >> 13)
}
const G: [(f32, f32); 8] = [
    (1.0, 0.0),
    (-1.0, 0.0),
    (0.0, 1.0),
    (0.0, -1.0),
    (0.70710677, 0.70710677),
    (-0.70710677, 0.70710677),
    (0.70710677, -0.70710677),
    (-0.70710677, -0.70710677),
];

#[inline(always)]
fn corner(seed: i32, i: i32, j: i32, x: f32, y: f32) -> f32 {
    let t = 0.5 - x * x - y * y;
    if t <= 0.0 {
        return 0.0;
    }
    let g = G[(hash(seed, i, j) & 7) as usize];
    let t2 = t * t;
    t2 * t2 * (g.0 * x + g.1 * y)
}

fn simplex(seed: i32, x: f32, y: f32) -> f32 {
    const F: f32 = 0.366_025_4;
    const K: f32 = 0.211_324_87;
    let s = (x + y) * F;
    let (i, j) = ((x + s).floor(), (y + s).floor());
    let t = (i + j) * K;
    let (x0, y0) = (x - (i - t), y - (j - t));
    let (i1, j1) = if x0 > y0 { (1, 0) } else { (0, 1) };
    let (ii, jj) = (i as i32, j as i32);
    99.0 * (corner(seed, ii, jj, x0, y0)
        + corner(seed, ii + i1, jj + j1, x0 - i1 as f32 + K, y0 - j1 as f32 + K)
        + corner(seed, ii + 1, jj + 1, x0 - 1.0 + 2.0 * K, y0 - 1.0 + 2.0 * K))
}

impl Noise {
    pub fn new(seed: i32, freq: f32, oct: u32) -> Self {
        Self { seed, freq, oct }
    }
    /// Roughly -1..1.
    pub fn at(&self, x: f32, y: f32) -> f32 {
        let (mut f, mut a, mut sum, mut norm) = (self.freq, 1.0, 0.0, 0.0);
        for o in 0..self.oct {
            sum += a * simplex(self.seed.wrapping_add(o as i32 * 1013), x * f, y * f);
            norm += a;
            a *= 0.5;
            f *= 2.0;
        }
        sum / norm
    }
}
pub fn smooth(a: f32, b: f32, x: f32) -> f32 {
    let t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    t * t * (3.0 - 2.0 * t)
}
pub fn lerp(a: f32, b: f32, t: f32) -> f32 {
    a + (b - a) * t
}
