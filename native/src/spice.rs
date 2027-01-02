//! Spice in the sand. One f32 per 8 m cell. What is taken grows back, never beyond what the cell held at the start.
use crate::land::{green, NativeLand};
use crate::noise::Noise;
use crate::terrain::NativeTerrain;
use godot::prelude::*;

pub const W: i32 = 256;
const HALF: f32 = 1024.0;
const CELL: f32 = 8.0;
const SPENT: f32 = 0.06; // freshly dug ground is left to recover

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeSpice {
    amt: Vec<f32>,
    first: Vec<f32>,
    erg: Vec<u8>,
    #[var]
    reserve: f64,
    #[var]
    extracted: f64,
    left: Vec<f64>,
    total: Vec<f64>,
    centers: Vec<(f32, f32, f32)>,
    pub claims: Vec<bool>,
    dirty: Vec<i32>,
    mark: Vec<bool>,
    fat: Vec<f32>,
    held: Vec<bool>,
    most: f32, // fertility of every cell, see `fertile`. Empty: 1 everywhere. most: what held ground gives
}

fn center(i: i32) -> (f32, f32) {
    (((i % W) as f32 + 0.5) * CELL - HALF, ((i / W) as f32 + 0.5) * CELL - HALF)
}
fn cell(x: f32, z: f32) -> i32 {
    let i = ((x + HALF) / CELL).floor() as i32;
    let j = ((z + HALF) / CELL).floor() as i32;
    if i < 0 || j < 0 || i >= W || j >= W {
        -1
    } else {
        j * W + i
    }
}

impl NativeSpice {
    /// Share of its first load that a cell still has. None outside the fields.
    pub fn ratio(&self, k: usize) -> Option<f32> {
        if self.first[k] > 0.0 {
            Some(self.amt[k] / self.first[k])
        } else {
            None
        }
    }
    fn sub(&mut self, k: usize, mut n: f32) -> f32 {
        self.amt[k] -= n;
        if self.amt[k] < self.first[k] * 0.02 {
            n += self.amt[k];
            self.amt[k] = 0.0;
        } // wind takes the last dusting, still counts
        self.extracted += n as f64;
        self.left[self.erg[k] as usize - 1] -= n as f64;
        if !self.mark[k] {
            self.mark[k] = true;
            self.dirty.push(k as i32);
        }
        n
    }
    /// What the ground of a cell gives by nature.
    fn soil(&self, k: usize) -> f32 {
        self.fat.get(k).copied().unwrap_or(1.0)
    }
    /// And what digging there yields now: a house that holds the field takes its share.
    fn yields(&self, k: usize) -> f32 {
        let e = self.erg[k] as usize;
        if e > 0 && self.held[e - 1] {
            self.soil(k).min(self.most)
        } else {
            self.soil(k)
        }
    }
    pub fn yield_at(&self, x: f32, z: f32) -> f32 {
        let k = cell(x, z);
        if k < 0 {
            1.0
        } else {
            self.yields(k as usize)
        }
    }
    pub fn take_at(&mut self, x: f32, z: f32, want: f32, radius: f32) -> f32 {
        let c = cell(x, z);
        if c < 0 {
            return 0.0;
        }
        let (cx, cy) = (c % W, c / W);
        let rr = (radius / CELL).ceil() as i32;
        let lim = (radius + 4.0) * (radius + 4.0);
        let mut got = 0.0;
        for ring in 0..=rr {
            for j in cy - ring..=cy + ring {
                for i in cx - ring..=cx + ring {
                    if (i - cx).abs().max((j - cy).abs()) != ring || i < 0 || j < 0 || i >= W || j >= W {
                        continue;
                    }
                    let k = (j * W + i) as usize;
                    if self.amt[k] <= 0.0 || !self.claims[self.erg[k] as usize - 1] {
                        continue;
                    }
                    if ring > 0 {
                        let q = center(k as i32);
                        if (q.0 - x).powi(2) + (q.1 - z).powi(2) > lim {
                            continue;
                        }
                    }
                    let n = (want - got).min(self.amt[k]);
                    self.sub(k, n);
                    got += n;
                    if got >= want - 1e-4 {
                        return got;
                    }
                }
            }
        }
        got
    }
}

#[godot_api]
impl NativeSpice {
    /// ergs: flat [x, z, radius, share] per erg.
    #[func]
    fn setup(&mut self, t: Gd<NativeTerrain>, seed: i64, total: f64, ergs: PackedFloat32Array) {
        let t = t.bind();
        let n = (W * W) as usize;
        self.reserve = total;
        self.extracted = 0.0;
        self.amt = vec![0.0; n];
        self.first = vec![0.0; n];
        self.erg = vec![0; n];
        self.mark = vec![false; n];
        self.left.clear();
        self.total.clear();
        self.centers.clear();
        self.claims.clear();
        self.fat.clear();
        self.held.clear();
        let noise = Noise::new(seed as i32 + 77, 0.016, 3);
        for (e, g) in ergs.as_slice().chunks(4).enumerate() {
            let (x, z, r, share) = (g[0], g[1], g[2], g[3] as f64);
            let mut sum = 0f64;
            let mut cells = vec![];
            for k in 0..n {
                let p = center(k as i32);
                let q = ((p.0 - x).powi(2) + (p.1 - z).powi(2)).sqrt() / r;
                if q > 1.4 {
                    continue;
                }
                let q = q + noise.at(p.0, p.1) * 0.35;
                if q >= 1.0 || t.is_rock(p.0, p.1) || self.erg[k] != 0 {
                    continue;
                }
                let v = 0.35 + (1.0 - q);
                self.amt[k] = v;
                self.erg[k] = e as u8 + 1;
                sum += v as f64;
                cells.push(k);
            }
            let m = (total * share / sum) as f32;
            let mut real = 0f64;
            for k in cells {
                self.amt[k] *= m;
                self.first[k] = self.amt[k];
                real += self.amt[k] as f64;
            }
            self.left.push(real);
            self.total.push(real);
            self.centers.push((x, z, r));
            self.claims.push(e == 0);
            self.held.push(false);
        }
        self.reserve = self.total.iter().sum();
    }
    /// Grades the land. rocks: the stronghold rock beside each field. k: see `fertile::map`, and last what held ground gives at most.
    #[func]
    fn fertilize(&mut self, seed: i64, rocks: PackedVector2Array, k: PackedFloat32Array) {
        let r: Vec<(f32, f32)> = rocks.as_slice().iter().map(|v| (v.x, v.y)).collect();
        let k = k.as_slice();
        self.fat = crate::fertile::map(seed, &self.centers, &r, k, (W * W) as usize, |c| center(c as i32));
        self.most = k[9];
    }
    #[func]
    fn set_held(&mut self, e: i64, on: bool) {
        self.held[e as usize] = on;
    }
    /// What digging at p yields now, held ground counted.
    #[func]
    fn fat_at(&self, p: Vector2) -> f32 {
        self.yield_at(p.x, p.y)
    }
    /// The natural fertility of p, whoever holds it.
    #[func]
    fn rich_soil(&self, p: Vector2) -> f32 {
        let k = cell(p.x, p.y);
        if k < 0 {
            1.0
        } else {
            self.soil(k as usize)
        }
    }
    /// 256 x 256 R8 for the picture of the map: yield * 100, 0 where no field.
    #[func]
    fn fat_bytes(&self) -> PackedByteArray {
        PackedByteArray::from(
            (0..self.first.len())
                .map(|k| if self.first[k] > 0.0 { (self.yields(k) * 100.0).round().min(255.0) as u8 } else { 0 })
                .collect::<Vec<_>>(),
        )
    }
    /// 256 x 256 RGBA8 for the map: every cell of a field in the colour of its grade. from: the least yield of each grade, as many as cols.
    #[func]
    fn fat_rgba(&self, from: PackedFloat32Array, cols: PackedColorArray) -> PackedByteArray {
        let (from, cols) = (from.as_slice(), cols.as_slice());
        let mut r = vec![0u8; self.first.len() * 4];
        for (k, px) in r.as_chunks_mut::<4>().0.iter_mut().enumerate() {
            if self.first[k] <= 0.0 {
                continue;
            }
            let y = self.yields(k);
            let c = cols[from.iter().rposition(|&f| y >= f - 0.0001).unwrap_or(0)];
            px.copy_from_slice(&[c.r, c.g, c.b, c.a].map(|v| (v * 255.0).round() as u8));
        }
        PackedByteArray::from(r)
    }
    #[func]
    fn set_claim(&mut self, e: i64, on: bool) {
        self.claims[e as usize] = on;
    }
    #[func]
    fn index_of(&self, p: Vector2) -> i64 {
        cell(p.x, p.y) as i64
    }
    #[func]
    fn amount_at(&self, p: Vector2) -> f32 {
        let k = cell(p.x, p.y);
        if k < 0 {
            0.0
        } else {
            self.amt[k as usize]
        }
    }
    /// Fraction of the original amount left in this cell, for tinting and prospecting.
    #[func]
    fn rich_at(&self, p: Vector2) -> f32 {
        let k = cell(p.x, p.y);
        if k < 0 || self.first[k as usize] <= 0.0 {
            0.0
        } else {
            self.amt[k as usize] / self.first[k as usize]
        }
    }
    #[func]
    fn erg_at(&self, p: Vector2) -> i64 {
        let k = cell(p.x, p.y);
        if k < 0 {
            -1
        } else {
            self.erg[k as usize] as i64 - 1
        }
    }
    #[func]
    fn erg_left(&self, e: i64) -> f64 {
        self.left[e as usize].max(0.0)
    }
    #[func]
    fn erg_total(&self, e: i64) -> f64 {
        self.total[e as usize]
    }
    #[func]
    fn left_all(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(self.left.iter().map(|v| v.max(0.0) as f32).collect::<Vec<_>>())
    }
    #[func]
    fn take(&mut self, p: Vector2, want: f32, radius: f32) -> f32 {
        self.take_at(p.x, p.y, want, radius)
    }
    /// The wind brings spice back: `part` of what every cell held at the start. Cells are only sent out when their tint changes.
    #[func]
    fn grow(&mut self, part: f32) {
        self.regrow(|_| part);
    }
    /// The same, and `more` of it again where the land is alive.
    #[func]
    fn grow_on(&mut self, part: f32, land: Gd<NativeLand>, more: f32) {
        let l = land.bind();
        self.regrow(|k| part * (1.0 + more * l.life.get(k).map_or(0.0, |&v| green(v))));
    }
    /// Best nearby cell for an automatic harvester: close, rich, fertile, and not where another one is heading.
    /// only: the one field it may be on, or -1. shut: a bit for each field that is closed.
    #[func]
    fn seek(&self, p: Vector2, avoid: PackedVector2Array, only: i64, shut: i64) -> i64 {
        self.nearest(p, avoid.as_slice(), only, shut)
    }
    /// Middle of the cell with the most in it, on a field that is ours and within reach. `Vector2.INF` where all are as good as empty.
    #[func]
    fn richest(&self, p: Vector2, reach: f32) -> Vector2 {
        let mut best = (0.0, Vector2::INF);
        let (a, b) =
            (((p.y - reach + HALF) / CELL).max(0.0) as i32, ((p.y + reach + HALF) / CELL).clamp(0.0, W as f32) as i32);
        for k in (a * W) as usize..((b + 1).min(W) * W).max(a * W) as usize {
            let v = self.amt[k];
            if v <= best.0 || v <= self.first[k] * SPENT || !self.claims[self.erg[k] as usize - 1] {
                continue;
            }
            let q = center(k as i32);
            if (q.0 - p.x).hypot(q.1 - p.y) <= reach {
                best = (v, Vector2::new(q.0, q.1));
            }
        }
        best.1
    }
    #[func]
    fn amounts(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(self.amt.clone())
    }
    #[func]
    fn load_amounts(&mut self, a: PackedFloat32Array) {
        self.fill(a.to_vec());
    }
    /// For a save: only the cells from which something is missing, first their numbers as u16, then what is left in them as f32. The rest follows from the seed.
    /// A difference in the last digits is none, those come from `widen` and from other machines.
    #[func]
    fn dug(&self) -> PackedByteArray {
        PackedByteArray::from(self.missing())
    }
    /// The same again on the ground as it was laid. held: the `reserve` of that time. Where a later version lays out more or less, what is left goes along with it.
    #[func]
    fn load_dug(&mut self, b: PackedByteArray, held: f64) {
        let a = self.dig(b.as_slice(), held);
        self.fill(a);
    }
    /// 256 x 256 R8 richness map: 0 none, 255 richest untouched sand.
    #[func]
    fn map_bytes(&self) -> PackedByteArray {
        PackedByteArray::from((0..self.amt.len()).map(|k| self.tint(k)).collect::<Vec<_>>())
    }
    /// Client side: apply the triples made by drain_dirty(). They come from another machine: what is no cell or not whole is left out.
    #[func]
    fn apply_tints(&mut self, b: PackedByteArray) {
        self.paint(b.as_slice());
    }
    /// Changed cells since the last call as [index u16, tint u8] triples, ready for the network.
    #[func]
    fn drain_dirty(&mut self) -> PackedByteArray {
        PackedByteArray::from(self.changed())
    }
}
// What of the above needs no engine, so that the tests below reach it.
impl NativeSpice {
    fn nearest(&self, p: Vector2, avoid: &[Vector2], only: i64, shut: i64) -> i64 {
        let dens = self.reserve as f32 * 0.00002;
        let mut best = (-1i64, f32::MAX);
        for k in 0..self.amt.len() {
            let a = self.amt[k];
            if a <= self.first[k] * SPENT || !self.claims[self.erg[k] as usize - 1] {
                continue;
            }
            let f = self.erg[k] as i64 - 1;
            if only >= 0 && f != only || shut >> f & 1 == 1 {
                continue;
            }
            let q = center(k as i32);
            let s = ((q.0 - p.x).powi(2) + (q.1 - p.y).powi(2)).sqrt() * (1.0 + dens / (a + 0.1)) / self.yields(k);
            if s >= best.1 {
                continue;
            }
            if avoid.iter().any(|v| (v.x - q.0).powi(2) + (v.y - q.1).powi(2) < 400.0) {
                continue;
            }
            best = (k as i64, s);
        }
        best.0
    }
    fn missing(&self) -> Vec<u8> {
        let c: Vec<usize> =
            (0..self.amt.len()).filter(|&k| (self.amt[k] - self.first[k]).abs() > self.first[k] * 1e-6).collect();
        c.iter()
            .flat_map(|&k| (k as u16).to_le_bytes())
            .chain(c.iter().flat_map(|&k| self.amt[k].to_le_bytes()))
            .collect()
    }
    fn dig(&self, b: &[u8], held: f64) -> Vec<f32> {
        let k = if held > 0.0 && (self.reserve / held - 1.0).abs() > 1e-6 { (self.reserve / held) as f32 } else { 1.0 };
        let n = b.len() / 6;
        let mut a = self.first.clone();
        for i in 0..n {
            let c = u16::from_le_bytes([b[i * 2], b[i * 2 + 1]]) as usize;
            let v = f32::from_le_bytes(b[n * 2 + i * 4..n * 2 + i * 4 + 4].try_into().unwrap()) * k;
            if v.is_finite() {
                a[c] = v.clamp(0.0, self.first[c]);
            }
        }
        a
    }
    fn fill(&mut self, a: Vec<f32>) {
        self.amt = a;
        self.left.iter_mut().for_each(|v| *v = 0.0);
        for k in 0..self.amt.len() {
            if self.erg[k] > 0 {
                self.left[self.erg[k] as usize - 1] += self.amt[k] as f64;
            }
        }
    }
    fn paint(&mut self, b: &[u8]) {
        for c in b.as_chunks::<3>().0 {
            let k = u16::from_le_bytes([c[0], c[1]]) as usize;
            if !self.erg.get(k).is_some_and(|&e| e > 0) {
                continue;
            }
            let e = self.erg[k] as usize - 1;
            let full = self.total[e] as f32 / 400.0;
            let v = c[2] as f32 / 255.0 / (0.45 + 0.55 * (self.first[k] / full.max(0.01)).min(1.0)) * self.first[k];
            self.left[e] += (v - self.amt[k]) as f64;
            self.amt[k] = v;
        }
    }
    fn changed(&mut self) -> Vec<u8> {
        let mut v = Vec::with_capacity(self.dirty.len() * 3);
        let d = std::mem::take(&mut self.dirty);
        for k in d {
            self.mark[k as usize] = false;
            v.extend((k as u16).to_le_bytes());
            v.push(self.tint(k as usize));
        }
        v
    }
    fn regrow(&mut self, part: impl Fn(usize) -> f32) {
        for k in 0..self.amt.len() {
            let full = self.first[k];
            let old = self.amt[k];
            if old >= full {
                continue;
            }
            let was = self.tint(k);
            let new = (old + full * part(k)).min(full);
            self.amt[k] = new;
            self.left[self.erg[k] as usize - 1] += (new - old) as f64;
            if !self.mark[k] && self.tint(k) != was {
                self.mark[k] = true;
                self.dirty.push(k as i32);
            }
        }
    }
    fn tint(&self, k: usize) -> u8 {
        if self.first[k] <= 0.0 {
            0
        } else {
            let e = self.erg[k] as usize - 1;
            let full = self.total[e] as f32 / 400.0;
            ((self.amt[k] / self.first[k]) * (0.45 + 0.55 * (self.first[k] / full.max(0.01)).min(1.0)) * 255.0) as u8
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Two fields of 5 x 5 cells, 10 in every cell. The first is ours. Their middles are the cells (50, 50) and (80, 50).
    fn fields() -> NativeSpice {
        let n = (W * W) as usize;
        let mut s = NativeSpice {
            amt: vec![0.0; n],
            first: vec![0.0; n],
            erg: vec![0; n],
            reserve: 500.0,
            extracted: 0.0,
            left: vec![250.0; 2],
            total: vec![250.0; 2],
            centers: vec![],
            claims: vec![true, false],
            dirty: vec![],
            mark: vec![false; n],
            fat: vec![],
            held: vec![false; 2],
            most: 1.0,
        };
        for (e, x) in [(1u8, 50), (2, 80)] {
            for j in 48..53 {
                for i in x - 2..=x + 2 {
                    let k = at(i, j);
                    s.amt[k] = 10.0;
                    s.first[k] = 10.0;
                    s.erg[k] = e;
                }
            }
        }
        s
    }
    fn at(i: i32, j: i32) -> usize {
        (j * W + i) as usize
    }
    fn mid(i: i32, j: i32) -> Vector2 {
        let c = center(at(i, j) as i32);
        Vector2::new(c.0, c.1)
    }
    fn dig(s: &mut NativeSpice, i: i32, j: i32, want: f32, radius: f32) -> f32 {
        let p = mid(i, j);
        s.take_at(p.x, p.y, want, radius)
    }
    /// What is left of a field is always what lies in its cells.
    fn adds_up(s: &NativeSpice) {
        for e in 0..2 {
            let sum: f64 = (0..s.amt.len()).filter(|&k| s.erg[k] as usize == e + 1).map(|k| s.amt[k] as f64).sum();
            assert!((sum - s.left[e]).abs() < 0.01, "field {e}: {sum} in its cells, {} on the books", s.left[e]);
        }
    }

    #[test]
    fn cells_and_places_agree() {
        for k in [0, 1, W - 1, W, W * W / 2 + 7, W * W - 1] {
            let c = center(k);
            assert_eq!(cell(c.0, c.1), k);
        }
        for (x, z) in [(-HALF - 0.1, 0.0), (HALF, 0.0), (0.0, -HALF - 0.1), (0.0, HALF)] {
            assert_eq!(cell(x, z), -1, "{x}, {z} is outside");
        }
    }

    #[test]
    fn digging_takes_from_the_nearest_cells_first() {
        let mut s = fields();
        assert_eq!(dig(&mut s, 50, 50, 4.0, 16.0), 4.0);
        assert_eq!(s.amt[at(50, 50)], 6.0);
        assert!((dig(&mut s, 50, 50, 10.0, 16.0) - 10.0).abs() < 1e-3);
        assert_eq!(s.amt[at(50, 50)], 0.0);
        assert_eq!(s.amt[at(48, 48)], 10.0, "the corner is two cells away and has to wait");
        assert!((s.extracted - 14.0).abs() < 1e-3);
        adds_up(&s);
    }

    #[test]
    fn digging_stays_within_reach() {
        let mut s = fields();
        assert_eq!(dig(&mut s, 50, 50, 1000.0, 0.0), 10.0);
        assert!((dig(&mut s, 50, 50, 1000.0, 8.0) - 80.0).abs() < 1e-3, "the eight cells around it");
        adds_up(&s);
    }

    #[test]
    fn nobody_digs_where_the_ground_is_not_ours() {
        let mut s = fields();
        assert_eq!(dig(&mut s, 80, 50, 5.0, 16.0), 0.0);
        s.claims[1] = true;
        assert_eq!(dig(&mut s, 80, 50, 5.0, 16.0), 5.0);
        assert_eq!(s.take_at(5000.0, 0.0, 5.0, 16.0), 0.0, "outside the garden");
    }

    #[test]
    fn the_last_dusting_goes_with_the_wind_and_counts() {
        let mut s = fields();
        dig(&mut s, 50, 50, 9.9, 0.0);
        assert_eq!(s.amt[at(50, 50)], 0.0);
        assert!((s.extracted - 10.0).abs() < 1e-5);
        adds_up(&s);
    }

    #[test]
    fn manna_grows_back_but_never_beyond_what_was_there() {
        let mut s = fields();
        dig(&mut s, 50, 50, 8.0, 0.0);
        s.regrow(|_| 0.5);
        assert!((s.amt[at(50, 50)] - 7.0).abs() < 1e-5);
        adds_up(&s);
        s.regrow(|_| 0.5);
        assert_eq!(s.amt[at(50, 50)], 10.0);
        assert_eq!(s.amt[at(51, 50)], 10.0);
        adds_up(&s);
    }

    #[test]
    fn held_ground_yields_no_more_than_its_share() {
        let mut s = fields();
        let p = mid(50, 50);
        assert_eq!(s.yield_at(p.x, p.y), 1.0, "without grades every ground gives the same");
        s.fat = vec![1.5; s.amt.len()];
        s.most = 0.4;
        assert_eq!(s.yield_at(p.x, p.y), 1.5);
        s.held[0] = true;
        assert_eq!(s.yield_at(p.x, p.y), 0.4);
        let q = mid(80, 50);
        assert_eq!(s.yield_at(q.x, q.y), 1.5);
        s.most = 2.0;
        assert_eq!(s.yield_at(p.x, p.y), 1.5, "a house never makes ground better");
        assert_eq!(s.yield_at(5000.0, 0.0), 1.0);
    }

    #[test]
    fn a_harvester_goes_to_the_nearest_good_cell_that_is_free() {
        let mut s = fields();
        let p = mid(40, 50);
        let go = |s: &NativeSpice, avoid: &[Vector2], only, shut| s.nearest(p, avoid, only, shut);
        assert_eq!(go(&s, &[], -1, 0), at(48, 50) as i64);
        assert_ne!(go(&s, &[mid(48, 50)], -1, 0), at(48, 50) as i64, "another one is heading there");
        assert_eq!(go(&s, &[], 1, 0), -1, "the second field is not ours");
        assert_eq!(go(&s, &[], -1, 1), -1, "the first one is closed");
        s.claims[1] = true;
        assert_eq!(go(&s, &[], -1, 1), at(78, 50) as i64);
        assert_eq!(go(&s, &[], 1, 0), at(78, 50) as i64);
        for k in 0..s.amt.len() {
            s.amt[k] = s.first[k] * 0.05;
        }
        assert_eq!(go(&s, &[], -1, 0), -1, "spent ground is left to recover");
    }

    #[test]
    fn a_harvester_prefers_rich_ground() {
        let mut s = fields();
        s.fat = vec![0.1; s.amt.len()];
        s.fat[at(52, 50)] = 2.0;
        assert_eq!(s.nearest(mid(40, 50), &[], -1, 0), at(52, 50) as i64);
    }

    #[test]
    fn a_save_holds_only_what_is_missing_and_brings_it_back() {
        let mut s = fields();
        assert!(s.missing().is_empty());
        dig(&mut s, 50, 50, 13.0, 8.0);
        let b = s.missing();
        assert_eq!(b.len(), 2 * 6);
        let mut t = fields();
        let a = t.dig(&b, 500.0);
        t.fill(a);
        assert_eq!(t.amt, s.amt);
        adds_up(&t);
    }

    #[test]
    fn a_save_from_a_poorer_garden_grows_with_it() {
        let mut s = fields();
        dig(&mut s, 50, 50, 6.0, 0.0);
        let b = s.missing();
        let t = fields();
        assert!((t.dig(&b, 250.0)[at(50, 50)] - 8.0).abs() < 1e-4);
        assert_eq!(t.dig(&b, 50.0)[at(50, 50)], 10.0, "never more than the ground holds");
    }

    #[test]
    fn a_broken_save_harms_nothing() {
        let t = fields();
        let k = (at(50, 50) as u16).to_le_bytes();
        for v in [f32::NAN, f32::INFINITY] {
            let b: Vec<u8> = k.iter().copied().chain(v.to_le_bytes()).collect();
            assert_eq!(t.dig(&b, 500.0)[at(50, 50)], 10.0);
        }
        let b: Vec<u8> = k.iter().copied().chain((-3.0f32).to_le_bytes()).collect();
        assert_eq!(t.dig(&b, 500.0)[at(50, 50)], 0.0);
        assert_eq!(t.dig(&[1, 2, 3], 500.0), t.first, "cut off in the middle");
    }

    #[test]
    fn a_guest_sees_what_the_host_dug() {
        let (mut host, mut guest) = (fields(), fields());
        dig(&mut host, 50, 50, 5.0, 0.0);
        let b = host.changed();
        assert_eq!(b.len(), 3, "one cell, told once");
        assert!(host.changed().is_empty());
        guest.paint(&b);
        assert!((guest.amt[at(50, 50)] - 5.0).abs() < 0.1, "{}", guest.amt[at(50, 50)]);
        adds_up(&guest);
        guest.paint(&[0, 0, 255, 1]);
        guest.paint(&[255, 255, 9]);
        adds_up(&guest);
        assert_eq!(guest.amt[0], 0.0, "no field, no manna");
    }

    #[test]
    fn regrowth_is_only_told_when_it_can_be_seen() {
        let mut s = fields();
        dig(&mut s, 50, 50, 5.0, 0.0);
        s.changed();
        s.regrow(|_| 0.0001);
        assert!(s.changed().is_empty());
        s.regrow(|_| 0.2);
        assert_eq!(s.changed().len(), 3);
    }
}
