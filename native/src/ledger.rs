//! What is made and used a minute, for the page of the stores window. The factory only counts up; once a second what has come to it since
//! goes into five rings of 60 slots: the last minute by the second, ten minutes by ten seconds, an hour by the minute, ten hours by ten
//! minutes, and the whole garden, whose slots are added together in pairs and get twice as long whenever all are full.
//! All but the minute are saved with the world.
use crate::factory::NativeFactory;
use godot::prelude::*;

const SLOTS: usize = 60;
const YOUNG: u64 = 5; // a slot younger than this many seconds, or a tenth of its length, is not drawn yet: one item in one second would be a spike
const SPANS: usize = 4; // ten minutes, an hour, ten hours, the whole garden
const LENS: [u64; SPANS] = [10, 60, 600, 10]; // seconds in a slot, the whole garden's to begin with
const ALL: usize = 3;

/// Channels are made and used of every row, by turns. `folds`: nothing falls out, see above.
struct Ring {
    n: usize,
    len: u64,
    t: u64,
    folds: bool,
    v: Vec<f64>,
}
impl Ring {
    fn new(n: usize, len: u64, folds: bool) -> Self {
        Ring { n, len, t: 0, folds, v: vec![0.0; n * SLOTS] }
    }
    fn push(&mut self, v: &[f32]) {
        let n = self.n;
        if self.folds && self.t == SLOTS as u64 * self.len {
            for i in 0..SLOTS / 2 {
                for c in 0..n {
                    self.v[i * n + c] = self.v[2 * i * n + c] + self.v[(2 * i + 1) * n + c];
                }
            }
            self.v[SLOTS / 2 * n..].fill(0.0);
            self.len *= 2;
        }
        let slot = &mut self.v[(self.t / self.len) as usize % SLOTS * n..][..n];
        if self.t.is_multiple_of(self.len) {
            slot.fill(0.0);
        }
        for (a, b) in slot.iter_mut().zip(v) {
            *a += *b as f64;
        }
        self.t += 1;
    }
    /// Seconds of the slot that is being filled.
    fn part(&self) -> u64 {
        if self.t == 0 {
            0
        } else {
            (self.t - 1) % self.len + 1
        }
    }
    fn sum(&self, c: usize) -> f64 {
        self.v.iter().skip(c).step_by(self.n).sum()
    }
    /// A second of it, over all that is held: the slot that is being filled and the 59 full ones before it. Counts by the time there was.
    fn mean(&self, c: usize) -> f32 {
        if self.t == 0 {
            return 0.0;
        }
        let k = if self.folds { self.t } else { self.t.min(self.len * (SLOTS as u64 - 1) + self.part()) };
        (self.sum(c) / k as f64) as f32
    }
    /// A second of it in each slot, the oldest first.
    fn line(&self, c: usize) -> Vec<f32> {
        if self.t == 0 {
            return vec![];
        }
        let last = (self.t - 1) / self.len;
        let part = self.part();
        let end = if part >= (self.len / 10).max(YOUNG).min(self.len) || last == 0 { last + 1 } else { last };
        let from = (last + 1).saturating_sub(SLOTS as u64);
        (from..end)
            .map(|s| {
                (self.v[(s as usize % SLOTS) * self.n + c] / if s == last { part as f64 } else { self.len as f64 })
                    as f32
            })
            .collect()
    }
    /// The slots that hold something, by their number since the beginning.
    fn held(&self) -> std::ops::Range<u64> {
        if self.t == 0 {
            return 0..0;
        }
        let end = (self.t - 1) / self.len + 1;
        end.saturating_sub(SLOTS as u64)..end
    }
}

/// The minute, and the four that may be chosen.
struct Rings {
    n: usize,
    sec: Ring,
    kept: [Ring; SPANS],
}
impl Rings {
    fn new(n: usize) -> Self {
        Rings { n, sec: Ring::new(n, 1, false), kept: std::array::from_fn(|i| Ring::new(n, LENS[i], i == ALL)) }
    }
    fn push(&mut self, v: &[f32]) {
        self.sec.push(v);
        for r in &mut self.kept {
            r.push(v);
        }
    }
}

// ---------------------------------------------------------------- saved
// u8 version, then for each of the four rings its seconds (and for the whole garden how often it was folded), then u16 rows, and for each
// its name and for each ring the slots held of made and then of used. A value is a varint: twice the zigzagged step from the whole number
// before it, or 1 and then an f32 for one that is not whole.
const VERSION: u8 = 1;
const TALENTS: &str = "$talents";
const POWER: &str = "$power"; // the two rows that are no goods
const MOST_T: u64 = 1 << 36;
const MOST_FOLDS: u64 = 24;
const MOST: f64 = 1e15;

fn put(out: &mut Vec<u8>, mut x: u64) {
    while x >= 128 {
        out.push(x as u8 | 128);
        x >>= 7;
    }
    out.push(x as u8);
}
fn get(d: &[u8], at: &mut usize) -> Option<u64> {
    let mut x = 0u64;
    for shift in (0..64).step_by(7) {
        let b = *d.get(*at)?;
        *at += 1;
        x |= ((b & 127) as u64) << shift;
        if b < 128 {
            return Some(x);
        }
    }
    None
}
fn take<'a>(d: &'a [u8], at: &mut usize, n: usize) -> Option<&'a [u8]> {
    let out = d.get(*at..at.checked_add(n)?)?;
    *at += n;
    Some(out)
}

impl Rings {
    /// `names`: of the goods, as the rows stand. Empty when nothing was ever counted.
    fn save(&self, names: &[String]) -> Vec<u8> {
        if self.kept[0].t == 0 || self.n != (names.len() + 2) * 2 {
            return vec![];
        }
        let mut out = vec![VERSION];
        for r in &self.kept {
            put(&mut out, r.t);
            if r.folds {
                put(&mut out, (r.len / LENS[ALL]).trailing_zeros() as u64);
            }
        }
        let rows: Vec<usize> = (0..self.n / 2)
            .filter(|&row| self.kept.iter().any(|r| r.sum(row * 2) != 0.0 || r.sum(row * 2 + 1) != 0.0))
            .collect();
        out.extend_from_slice(&(rows.len() as u16).to_le_bytes());
        for row in rows {
            let name: &str = if row < names.len() {
                &names[row]
            } else if row == names.len() {
                TALENTS
            } else {
                POWER
            };
            put(&mut out, name.len() as u64);
            out.extend_from_slice(name.as_bytes());
            for r in &self.kept {
                for c in [row * 2, row * 2 + 1] {
                    let mut was = 0i64;
                    for s in r.held() {
                        let x = r.v[(s as usize % SLOTS) * self.n + c];
                        if x == x.trunc() && x.abs() <= MOST {
                            let step = x as i64 - was;
                            was = x as i64;
                            put(&mut out, (((step << 1) ^ (step >> 63)) as u64) << 1);
                        } else {
                            out.push(1);
                            out.extend_from_slice(&(x as f32).to_le_bytes());
                        }
                    }
                }
            }
        }
        out
    }
    /// What `save` made, maybe on another machine or by another version: nothing of it is believed. None when it cannot be read. Goods that
    /// are not known are left out.
    fn load(d: &[u8], names: &[String]) -> Option<Rings> {
        let mut at = 0;
        let mut out = Rings::new((names.len() + 2) * 2);
        let n = out.n;
        if take(d, &mut at, 1)? != [VERSION] {
            return None;
        }
        for r in &mut out.kept {
            r.t = get(d, &mut at)?;
            if r.t > MOST_T {
                return None;
            }
            if r.folds {
                let k = get(d, &mut at)?;
                if k > MOST_FOLDS {
                    return None;
                }
                r.len = LENS[ALL] << k;
                if r.t > SLOTS as u64 * r.len {
                    return None;
                }
            }
        }
        let rows = u16::from_le_bytes(take(d, &mut at, 2)?.try_into().ok()?);
        for _ in 0..rows {
            let long = get(d, &mut at)?;
            if long > 64 {
                return None;
            }
            let name = take(d, &mut at, long as usize)?;
            let row = if name == TALENTS.as_bytes() {
                Some(names.len())
            } else if name == POWER.as_bytes() {
                Some(names.len() + 1)
            } else {
                names.iter().position(|q| q.as_bytes() == name)
            };
            for r in &mut out.kept {
                for side in 0..2 {
                    let mut was = 0i64;
                    for s in r.held() {
                        let code = get(d, &mut at)?;
                        let x = if code == 1 {
                            f32::from_le_bytes(take(d, &mut at, 4)?.try_into().ok()?) as f64
                        } else {
                            if code & 1 == 1 {
                                return None;
                            }
                            let z = code >> 1;
                            was = was.checked_add((z >> 1) as i64 ^ -((z & 1) as i64))?;
                            was as f64
                        };
                        if !(0.0..=MOST).contains(&x) {
                            return None;
                        }
                        if let Some(row) = row {
                            r.v[(s as usize % SLOTS) * n + row * 2 + side] = x;
                        }
                    }
                }
            }
        }
        if at != d.len() {
            return None;
        }
        Some(out)
    }
}

/// Rows: every item by its index, then talents, then power.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeLedger {
    rings: Option<Rings>,
    made: Vec<i64>,
    used: Vec<i64>,
    pumped: i64,
    got: Vec<f32>,
    base: Base<RefCounted>,
}

#[godot_api]
impl NativeLedger {
    /// Counts from what the factory holds now: what a save brought along is not made again. What `load` brought stays.
    #[func]
    fn begin(&mut self, fac: Gd<NativeFactory>, items: i64) {
        let f = fac.bind();
        let (made, used, pumped, _) = f.flows();
        let n = items.max(0) as usize;
        self.made = made.to_vec();
        self.used = used.to_vec();
        self.pumped = pumped;
        self.got = vec![0.0; n];
        if self.rings.as_ref().is_none_or(|r| r.n != (n + 2) * 2) {
            self.rings = Some(Rings::new((n + 2) * 2));
        }
    }
    /// Brought in from outside the factory: it counts as made.
    #[func]
    fn add(&mut self, item: i64, n: i64) {
        if let Some(v) = self.got.get_mut(item.max(0) as usize) {
            *v += n.max(0) as f32;
        }
    }
    /// Once a second. gen and draw: kW now.
    #[func]
    fn second(&mut self, fac: Gd<NativeFactory>, earned: f64, spent: f64, gen: f32, draw: f32) {
        let f = fac.bind();
        let (made, used, pumped, raw) = f.flows();
        let Some(r) = self.rings.as_mut() else { return };
        let n = self.got.len();
        let mut v = vec![0.0f32; r.n];
        if r.n != (n + 2) * 2 {
            return;
        }
        for i in 0..n {
            v[i * 2] = self.got[i] + (made[i] - self.made[i]) as f32;
            v[i * 2 + 1] = (used[i] - self.used[i]) as f32;
            self.made[i] = made[i];
            self.used[i] = used[i];
            self.got[i] = 0.0;
        }
        v[raw * 2] += (pumped - self.pumped) as f32;
        self.pumped = pumped;
        v[n * 2..].copy_from_slice(&[earned as f32, spent as f32, gen, draw]);
        r.push(&v);
    }
    /// For whoever has the page open, little endian. `span`: 0 ten minutes, 1 an hour, 2 ten hours, 3 the whole garden. u16 rows, u8 span,
    /// u8 points of a line, then for each row: u16 row, f32 made and used a minute over one minute, over ten and over the span, f32 the top
    /// of its line, the line of made and the line of used over the span as bytes of that top. Power is in kW.
    /// Only rows with anything in the span or the last ten minutes, and always talents and power.
    #[func]
    fn pack(&self, span: i64) -> PackedByteArray {
        PackedByteArray::from(self.bytes(span))
    }
    /// What is saved with the world, by the names of the goods, see `Rings::save`.
    #[func]
    fn save(&self, names: PackedStringArray) -> PackedByteArray {
        let names: Vec<String> = names.as_slice().iter().map(|q| q.to_string()).collect();
        PackedByteArray::from(self.rings.as_ref().map_or(vec![], |r| r.save(&names)))
    }
    /// Takes over what `save` made. False, and nothing is changed, when it cannot be read.
    #[func]
    fn load(&mut self, data: PackedByteArray, names: PackedStringArray) -> bool {
        let names: Vec<String> = names.as_slice().iter().map(|q| q.to_string()).collect();
        match Rings::load(data.as_slice(), &names) {
            Some(r) => {
                self.rings = Some(r);
                true
            }
            None => false,
        }
    }
}

impl NativeLedger {
    fn bytes(&self, span: i64) -> Vec<u8> {
        self.rings.as_ref().map_or(vec![], |r| r.pack(span))
    }
}

impl Rings {
    fn pack(&self, span: i64) -> Vec<u8> {
        let span = if (0..SPANS as i64).contains(&span) { span as usize } else { 0 };
        let (ten, long) = (&self.kept[0], &self.kept[span]);
        let n = self.n / 2 - 2;
        let points = long.line(0).len();
        let mut out = vec![0, 0, span as u8, points as u8];
        let mut rows = 0u16;
        for row in 0..n + 2 {
            let k = if row == n + 1 { 1.0 } else { 60.0 };
            let (m, u) = (row * 2, row * 2 + 1);
            let v = [self.sec.mean(m), self.sec.mean(u), ten.mean(m), ten.mean(u), long.mean(m), long.mean(u)];
            if row < n && v == [0.0; 6] {
                continue;
            }
            let (a, b) = (long.line(m), long.line(u));
            let top = a.iter().chain(&b).fold(0.0f32, |m, &x| m.max(x));
            out.extend_from_slice(&(row as u16).to_le_bytes());
            for x in v {
                out.extend_from_slice(&(x * k).to_le_bytes());
            }
            out.extend_from_slice(&(top * k).to_le_bytes());
            for l in [a, b] {
                out.extend(l.iter().map(|&x| if top > 0.0 { (x / top * 255.0).round() as u8 } else { 0 }));
            }
            rows += 1;
        }
        out[..2].copy_from_slice(&rows.to_le_bytes());
        out
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn near(a: f32, b: f32) {
        assert!((a - b).abs() < 1e-3, "{a} is not {b}");
    }
    fn names(l: &[&str]) -> Vec<String> {
        l.iter().map(|q| q.to_string()).collect()
    }
    #[test]
    fn a_young_minute_counts_by_its_time() {
        let mut r = Ring::new(2, 10, false);
        let mut m = Ring::new(2, 1, false);
        near(m.mean(0), 0.0);
        near(r.mean(0), 0.0);
        assert!(r.line(0).is_empty());
        for _ in 0..3 {
            r.push(&[2.0, 1.0]);
            m.push(&[2.0, 1.0]);
        }
        near(m.mean(0), 2.0);
        near(m.mean(1), 1.0);
        near(r.mean(0), 2.0);
        assert_eq!(r.line(0).len(), 1, "the only slot is drawn, young as it is");
        near(r.line(0)[0], 2.0);
        for _ in 3..11 {
            r.push(&[2.0, 1.0]);
        }
        assert_eq!(r.line(0).len(), 1, "a slot of one second is not drawn");
        for _ in 11..15 {
            r.push(&[2.0, 1.0]);
        }
        assert_eq!(r.line(0).len(), 2);
        near(r.line(0)[1], 2.0);
    }
    #[test]
    fn a_long_slot_waits_longer() {
        let mut r = Ring::new(1, 600, false);
        for _ in 0..600 + 59 {
            r.push(&[1.0]);
        }
        assert_eq!(r.line(0).len(), 1);
        r.push(&[1.0]);
        assert_eq!(r.line(0).len(), 2);
    }
    #[test]
    fn old_seconds_fall_out() {
        let mut r = Ring::new(1, 10, false);
        let mut m = Ring::new(1, 1, false);
        for _ in 0..600 {
            r.push(&[4.0]);
            m.push(&[4.0]);
        }
        near(m.mean(0), 4.0);
        near(r.mean(0), 4.0);
        for _ in 0..60 {
            r.push(&[0.0]);
            m.push(&[0.0]);
        }
        near(m.mean(0), 0.0);
        near(r.mean(0), 4.0 * 540.0 / 600.0);
        for _ in 0..7 {
            r.push(&[0.0]);
        } // a slot under way: 590 seconds before it and 7 in it
        near(r.mean(0), 4.0 * 530.0 / 597.0);
        for _ in 0..600 {
            r.push(&[0.0]);
        }
        near(r.mean(0), 0.0);
        assert_eq!(r.line(0).len(), 60);
    }
    #[test]
    fn the_line_runs_from_old_to_new() {
        let mut r = Ring::new(1, 10, false);
        for t in 0..1000 {
            r.push(&[(t / 10) as f32]);
        }
        let l = r.line(0);
        assert_eq!(l.len(), 60);
        near(l[0], 40.0);
        near(l[59], 99.0);
    }
    #[test]
    fn an_hour_and_ten_hours() {
        let mut r = Rings::new(1);
        for _ in 0..3600 {
            r.push(&[2.0]);
        }
        for _ in 0..600 {
            r.push(&[0.0]);
        }
        near(r.kept[0].mean(0), 0.0);
        near(r.kept[1].mean(0), 2.0 * 3000.0 / 3600.0);
        near(r.kept[2].mean(0), 2.0 * 3600.0 / 4200.0);
        near(r.kept[3].mean(0), 2.0 * 3600.0 / 4200.0);
    }
    #[test]
    fn the_whole_garden_folds_and_never_grows() {
        let mut r = Ring::new(1, 10, true);
        for _ in 0..600 {
            r.push(&[1.0]);
        }
        assert_eq!((r.len, r.line(0).len()), (10, 60));
        for _ in 0..600 {
            r.push(&[3.0]);
        }
        assert_eq!((r.len, r.line(0).len(), r.v.len()), (20, 60, 60));
        near(r.line(0)[0], 1.0);
        near(r.line(0)[59], 3.0);
        near(r.mean(0), 2.0);
        for _ in 0..100_000 {
            r.push(&[2.0]);
        }
        assert_eq!(r.v.len(), 60);
        assert!(r.line(0).len() >= 30 && r.line(0).len() <= 60);
        near(r.mean(0), 2.0);
        near(r.sum(0) as f32, 2400.0 + 200_000.0);
    }
    #[test]
    fn saved_and_read_again_by_name() {
        let had = names(&["ore", "gone", "idle", "plate"]);
        let mut r = Rings::new(12);
        for t in 0..5000u32 {
            r.push(&[(t % 7) as f32, 0.0, 5.0, 0.0, 0.0, 0.0, 1.0, (t % 2) as f32, 12.5, 0.25, 300.0, 170.5]);
        }
        let d = r.save(&had);
        assert!(!d.is_empty());
        let now = names(&["plate", "new", "ore"]);
        let q = Rings::load(&d, &now).unwrap();
        for i in 0..SPANS {
            let (a, b) = (&r.kept[i], &q.kept[i]);
            assert_eq!((a.t, a.len), (b.t, b.len));
            for (from, to) in [(0, 4), (1, 5), (6, 0), (7, 1), (8, 6), (9, 7), (10, 8), (11, 9)] {
                near(a.mean(from), b.mean(to));
                assert_eq!(a.line(from), b.line(to), "ring {i} channel {from}");
            }
            near(b.mean(2), 0.0);
        }
        near(q.sec.mean(0), 0.0);
        let mut a = q;
        let mut b = Rings::load(&d, &now).unwrap();
        a.push(&[1.0; 10]);
        b.push(&[1.0; 10]);
        assert_eq!(a.pack(3), b.pack(3), "and it goes on");
        assert!(Rings::new(12).save(&had).is_empty(), "nothing counted, nothing saved");
    }
    #[test]
    fn a_damaged_save_is_refused() {
        let had = names(&["ore"]);
        let mut r = Rings::new(6);
        for _ in 0..700 {
            r.push(&[1.0, 2.0, 0.25, 0.0, 9.0, 8.0]);
        }
        let d = r.save(&had);
        assert!(Rings::load(&d, &had).is_some());
        for cut in 0..d.len() {
            assert!(Rings::load(&d[..cut], &had).is_none(), "cut off at {cut}");
        }
        let mut long = d.clone();
        long.push(0);
        assert!(Rings::load(&long, &had).is_none());
        for bad in [f32::NAN, f32::INFINITY, -1.0, 1e30] {
            let mut q = d.clone();
            let at = q.windows(5).position(|w| w[0] == 1 && w[1..] == 2.5f32.to_le_bytes()).unwrap();
            q[at + 1..at + 5].copy_from_slice(&bad.to_le_bytes());
            assert!(Rings::load(&q, &had).is_none(), "{bad}");
        }
        for huge in [
            vec![VERSION, 255, 255, 255, 255, 255, 255, 255, 127],
            vec![VERSION, 1, 1, 1, 1, 200],
            vec![VERSION; 3],
            vec![9, 0, 0, 0],
            vec![255; 64],
        ] {
            assert!(Rings::load(&huge, &had).is_none());
        }
        let mut seed = 7u64; // anything at all must not bring it down
        for _ in 0..3000 {
            let mut q = d.clone();
            for _ in 0..4 {
                seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1);
                let at = (seed >> 16) as usize % q.len();
                q[at] = (seed >> 48) as u8;
            }
            if let Some(x) = Rings::load(&q, &had) {
                for i in 0..SPANS {
                    x.pack(i as i64);
                }
            }
        }
    }
}
