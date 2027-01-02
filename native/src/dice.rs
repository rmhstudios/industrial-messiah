//! Small random numbers that come out the same on every machine.
pub struct Dice(u32);
impl Dice {
    pub fn new(seed: u32) -> Self {
        Dice(seed | 1)
    }
    /// Those of a place: the same for everybody who asks about it.
    pub fn at(seed: i64, x: i64, z: i64) -> Self {
        let mut h = (seed as u32).wrapping_mul(0x9e37_79b9)
            ^ (x as u32).wrapping_mul(0x27d4_eb2d)
            ^ (z as u32).wrapping_mul(0x1656_67b1);
        h = (h ^ (h >> 15)).wrapping_mul(0x85eb_ca77);
        Self::new(h ^ (h >> 13))
    }
    pub fn next(&mut self) -> u32 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 17;
        self.0 ^= self.0 << 5;
        self.0
    }
    pub fn roll(&mut self) -> f32 {
        (self.next() >> 8) as f32 / 16777216.0
    }
    /// 0 to n - 1.
    pub fn roll_to(&mut self, n: usize) -> usize {
        ((self.roll() * n as f32) as usize).min(n - 1)
    }
    pub fn noise(&mut self) -> f32 {
        (self.roll() + self.roll() + self.roll() - 1.5) * 2.0
    }
}
