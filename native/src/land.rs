//! How much life is left in the land, 0 withered to 1 alive, one number per 8 m. The host moves it along in twenty slices every 2 s and
//! sends what changed. Machines, streams, fields and people ask it, and what grows in the picture follows it, see garden.rs.
use crate::factory::NativeFactory;
use crate::garden::{sample, water_level, CELL, W};
use crate::noise::{smooth, Noise};
use crate::spice::NativeSpice;
use crate::terrain::{NativeTerrain, HALF};
use godot::prelude::*;
use rayon::prelude::*;
use std::ops::Range;

const SLICES: usize = 20;
const PASS: f32 = 2.0; // seconds in which every cell gets its turn
const NEITHER: f32 = 0.45; // here the land gives nothing and takes nothing
const TOLD: f32 = 0.04; // guests hear of a change once it is larger
const WATER: f32 = 0.075; // share of the land under water, the same as in Garden.setup

/// How far the gifts of living land have come in there, and those of withered land. Never both. The limits stand in `Data.LAND` too.
pub fn green(v: f32) -> f32 {
    smooth(NEITHER, 0.65, v)
}
pub fn dry(v: f32) -> f32 {
    smooth(NEITHER, 0.25, v)
}
/// Which patches go first when a garden is used up.
pub fn order(seed: i64) -> Vec<f32> {
    let n = Noise::new(seed as i32 + 411, 0.0062, 3);
    (0..W * W).into_par_iter().map(|k| n.at(mid(k % W), mid(k / W))).collect()
}
pub fn worn(spent: f32) -> f32 {
    spent.clamp(0.0, 1.0).powf(0.7)
}
/// What a cell comes to by itself. worn: see there. manna: share of it a field still has, None outside of them.
pub fn rest(order: f32, worn: f32, manna: Option<f32>) -> f32 {
    let to = smooth(-0.55, 0.05, order + 0.62 - worn * 1.05);
    manna.map_or(to, |r| to.min(0.10 + 0.90 * smooth(0.0, 0.65, r)))
}
fn mid(i: usize) -> f32 {
    (i as f32 + 0.5) * CELL - HALF
}
/// Every cell of these rows within reach of (x, z): where it stands in them, and how far off it is by x and by z.
#[inline]
fn around(rows: &Range<usize>, x: f32, z: f32, reach: f32, mut f: impl FnMut(usize, f32, f32)) {
    if z + reach < rows.start as f32 * CELL - HALF - CELL || z - reach > rows.end as f32 * CELL - HALF + CELL {
        return;
    }
    let at = |v: f32| ((v + HALF) / CELL - 0.5).clamp(0.0, W as f32 - 1.0);
    let (x0, x1, z0, z1) =
        (at(x - reach).ceil() as usize, at(x + reach) as usize, at(z - reach).ceil() as usize, at(z + reach) as usize);
    for j in z0.max(rows.start)..=z1.min(rows.end.wrapping_sub(1)) {
        for i in x0..=x1 {
            f((j - rows.start) * W + i, mid(i) - x, mid(j) - z);
        }
    }
}
/// Something at [x, z, reach, strength] smokes or digs: `left` is the share of life it leaves in these rows. Nobody looks at a cell again that has less than `least`.
pub fn choke(left: &mut [f32], rows: &Range<usize>, h: &[f32], least: f32) {
    around(rows, h[0], h[1], h[2], |k, dx, dz| {
        if left[k] >= least {
            let d = (dx * dx + dz * dz).sqrt();
            if d < h[2] {
                left[k] *= 1.0 - h[3] * smooth(h[2], h[2] * 0.35, d);
            }
        }
    });
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeLand {
    pub life: Vec<f32>,
    order: Vec<f32>,
    sent: Vec<u8>,
    turn: usize,
    left: Vec<f32>,
    gift: Vec<f32>,
    /// How high open water stands.
    #[var]
    pub level: f32,
    /// How far a grove heals, and within what distance as well as it can.
    #[var]
    #[init(val = Vector2::new(26.0, 10.0))]
    grove: Vector2,
    base: Base<RefCounted>,
}
fn byte(v: f32) -> u8 {
    (v * 255.0).round() as u8
}

impl NativeLand {
    pub fn known(&self) -> bool {
        self.life.len() == W * W
    }
    pub fn life_at(&self, x: f32, z: f32) -> f32 {
        if self.known() {
            sample(&self.life, x, z)
        } else {
            NEITHER
        }
    }
    pub fn reach(&self) -> f32 {
        self.grove.x
    }
    /// Moves these rows towards what they would come to, at most so far up and down. smokes: false while all works rest, groves heal as ever.
    fn step(
        &mut self,
        rows: Range<usize>,
        spice: &NativeSpice,
        fac: &NativeFactory,
        spent: f32,
        dig: &[f32],
        up: f32,
        down: f32,
        smokes: bool,
    ) {
        if !self.known() || self.order.len() != W * W {
            return;
        }
        let n = rows.len() * W;
        let from = rows.start * W;
        self.left.clear();
        self.left.resize(n, 1.0);
        self.gift.clear();
        self.gift.resize(n, 0.0);
        for (x, z, reach, v) in fac.air() {
            if v > 0.0 {
                if smokes {
                    choke(&mut self.left, &rows, &[x, z, reach, v], 0.02);
                }
            } else {
                let (g, gift) = (self.grove, &mut self.gift);
                around(&rows, x, z, g.x, |k, dx, dz| gift[k] -= v * smooth(g.x, g.y, (dx * dx + dz * dz).sqrt()));
            }
        }
        for h in dig.as_chunks::<4>().0 {
            choke(&mut self.left, &rows, h, 0.02);
        }
        let w = worn(spent);
        for k in 0..n {
            let to = (rest(self.order[from + k], w, spice.ratio(from + k)) * self.left[k] + self.gift[k]).min(1.0);
            let v = &mut self.life[from + k];
            *v += (to - *v).clamp(-down, up);
        }
    }
}

#[godot_api]
impl NativeLand {
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>, seed: i64) {
        self.level = water_level(&land.bind(), WATER);
        self.order = order(seed);
        self.life = vec![1.0; W * W];
        self.sent = vec![255; W * W];
        self.turn = 0;
    }
    /// One slice of twenty. spent: share of the garden's manna that was ever taken. dig: flat [x, z, reach, strength] of all that dig. heal, wither: seconds from one end to the other.
    #[func]
    fn tend(
        &mut self,
        slice: i64,
        spice: Gd<NativeSpice>,
        fac: Gd<NativeFactory>,
        spent: f32,
        dig: PackedFloat32Array,
        heal: f32,
        wither: f32,
        smokes: bool,
    ) {
        let i = slice.rem_euclid(SLICES as i64) as usize;
        self.step(
            i * W / SLICES..(i + 1) * W / SLICES,
            &spice.bind(),
            &fac.bind(),
            spent,
            dig.as_slice(),
            PASS / heal.max(PASS),
            PASS / wither.max(PASS),
            smokes,
        );
    }
    /// All of it at rest at once.
    #[func]
    fn settle(&mut self, spice: Gd<NativeSpice>, fac: Gd<NativeFactory>, spent: f32, dig: PackedFloat32Array) {
        self.step(0..W, &spice.bind(), &fac.bind(), spent, dig.as_slice(), 1.0, 1.0, true);
    }
    #[func]
    fn fix(&mut self, v: f32) {
        self.life = vec![v.clamp(0.0, 1.0); W * W];
        self.sent.resize(W * W, 255);
    }
    #[func]
    fn at(&self, p: Vector2) -> f32 {
        self.life_at(p.x, p.y)
    }
    #[func]
    fn green(v: f32) -> f32 {
        green(v)
    }
    #[func]
    fn dry(v: f32) -> f32 {
        dry(v)
    }

    // ---- to disk and to the guests
    #[func]
    fn bytes(&self) -> PackedByteArray {
        let mut b = PackedByteArray::new();
        b.resize(self.life.len());
        for (o, &v) in b.as_mut_slice().iter_mut().zip(&self.life) {
            *o = byte(v);
        }
        b
    }
    #[func]
    fn fill(&mut self, b: PackedByteArray) {
        if b.len() == W * W {
            self.life = b.as_slice().iter().map(|&v| v as f32 / 255.0).collect();
            self.sent = b.to_vec();
        }
    }
    /// The land as the guests know it. Whoever joins gets this and no better, so that the next changes are right for all of them.
    #[func]
    fn told(&self) -> PackedByteArray {
        PackedByteArray::from(&self.sent[..])
    }
    /// Cells of which the guests know something else, [index u16, life u8] each, at most so many. The next call goes on behind them.
    #[func]
    fn drain(&mut self, most: i64) -> PackedByteArray {
        let mut v = vec![];
        if !self.known() || self.sent.len() != W * W {
            return PackedByteArray::new();
        }
        let from = self.turn;
        for i in 0..W * W {
            let k = (from + i) % (W * W);
            if (self.life[k] - self.sent[k] as f32 / 255.0).abs() <= TOLD {
                continue;
            }
            if v.len() >= most.max(0) as usize * 3 {
                self.turn = k;
                break;
            }
            self.sent[k] = byte(self.life[k]);
            v.extend((k as u16).to_le_bytes());
            v.push(self.sent[k]);
        }
        PackedByteArray::from(v)
    }
    #[func]
    fn apply(&mut self, b: PackedByteArray) {
        if self.known() {
            for c in b.as_slice().as_chunks::<3>().0 {
                self.life[u16::from_le_bytes([c[0], c[1]]) as usize] = c[2] as f32 / 255.0;
            }
        }
    }
    /// 256 x 256 RGBA8 for the map: only what gives or takes something shows. Withered land is hatched.
    #[func]
    fn map_rgba(&self, alive: Color, dry_: Color) -> PackedByteArray {
        let part = |v: f32| (v.clamp(0.0, 1.0) * 255.0) as u8;
        let mut r = Vec::with_capacity(W * W * 4);
        for (k, &v) in self.life.iter().enumerate() {
            let (g, d) = (green(v), dry(v));
            let line = if (k % W + k / W) % 4 < 2 { 0.9 } else { 0.2 };
            let (c, a) = if g > 0.0 { (alive, 0.55 * g) } else { (dry_, line * d) };
            r.extend([part(c.r), part(c.g), part(c.b), part(a)]);
        }
        PackedByteArray::from(r)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn a_place_gives_one_thing_at_a_time() {
        for i in 0..=100 {
            let v = i as f32 / 100.0;
            assert!(green(v) == 0.0 || dry(v) == 0.0, "{v}");
            assert!((0.0..=1.0).contains(&green(v)) && (0.0..=1.0).contains(&dry(v)));
        }
        assert_eq!([green(0.65), green(0.45), green(0.0)], [1.0, 0.0, 0.0]);
        assert_eq!([dry(0.25), dry(0.45), dry(1.0)], [1.0, 0.0, 0.0]);
        assert!(green(0.55) > 0.4 && green(0.55) < 0.6 && dry(0.35) > 0.4 && dry(0.35) < 0.6);
    }
    #[test]
    fn what_is_used_up_withers() {
        assert_eq!(rest(0.0, worn(0.0), None), 1.0);
        assert_eq!(rest(0.0, worn(0.0), Some(1.0)), 1.0);
        assert!((rest(0.0, worn(0.0), Some(0.0)) - 0.10).abs() < 1e-6);
        assert!(rest(0.0, worn(1.0), None) < 0.15);
        let mut last = 1.0;
        for i in 0..=20 {
            let v = rest(-0.2, worn(i as f32 / 20.0), None);
            assert!(v <= last);
            last = v;
        }
        assert!(rest(0.5, worn(0.6), None) > rest(-0.5, worn(0.6), None), "some patches go first");
    }
    #[test]
    fn smoke_in_slices_is_smoke_at_once() {
        let h = [300.0, -20.0, 34.0, 0.9];
        let mut all = vec![1.0; W * W];
        choke(&mut all, &(0..W), &h, 0.0);
        let mut parts = vec![];
        for i in 0..SLICES {
            let rows = i * W / SLICES..(i + 1) * W / SLICES;
            let mut p = vec![1.0; rows.len() * W];
            choke(&mut p, &rows, &h, 0.0);
            parts.extend(p);
        }
        assert_eq!(all, parts);
        assert!(sample(&all, 300.0, -20.0) < 0.11);
        assert_eq!(sample(&all, 300.0, 40.0), 1.0);
        let corner = [-1100.0, 1100.0, 200.0, 0.9];
        choke(&mut all, &(0..W), &corner, 0.0); // the edge of the world is no edge of the array
    }
}
