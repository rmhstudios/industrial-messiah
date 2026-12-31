//! What is made and used a minute, for the page of the stores window. The factory only counts up; once a second what has come to it since
//! goes into two rings: the last minute by the second, the last ten by ten seconds. Not saved.
use crate::factory::NativeFactory;
use godot::prelude::*;

const SECS: usize = 60;
const SLOTS: usize = 60;
const EACH: usize = 10; // seconds in a slot of the long ring
const YOUNG: u64 = 5; // a slot younger than this many seconds is not drawn yet, one item in one second would be a spike

/// Channels are made and used of every row, by turns.
struct Rings { n: usize, sec: Vec<f32>, ten: Vec<f32>, t: u64 }
impl Rings {
    fn new(n: usize) -> Self { Rings { n, sec: vec![0.0; n * SECS], ten: vec![0.0; n * SLOTS], t: 0 } }
    fn push(&mut self, v: &[f32]) {
        let (t, n) = (self.t as usize, self.n); self.sec[t % SECS * n..][..n].copy_from_slice(v);
        let slot = &mut self.ten[t / EACH % SLOTS * n..][..n]; if t % EACH == 0 { slot.fill(0.0); }
        for (a, b) in slot.iter_mut().zip(v) { *a += b; }
        self.t += 1;
    }
    /// A second of it, over the last minute. A minute that is not full yet counts by the time there was.
    fn minute(&self, c: usize) -> f32 { let k = (self.t as usize).min(SECS); if k == 0 { 0.0 } else { self.sec.iter().skip(c).step_by(self.n).sum::<f32>() / k as f32 } }
    /// The same over ten minutes: the slot that is being filled and the 59 full ones before it.
    fn tenth(&self, c: usize) -> f32 {
        if self.t == 0 { return 0.0; } let part = (self.t - 1) as usize % EACH + 1; let k = (self.t as usize).min(EACH * (SLOTS - 1) + part);
        self.ten.iter().skip(c).step_by(self.n).sum::<f32>() / k as f32
    }
    /// A second of it in each slot, the oldest first.
    fn line(&self, c: usize) -> Vec<f32> {
        if self.t == 0 { return vec![]; } let last = (self.t - 1) / EACH as u64; let part = (self.t - 1) % EACH as u64 + 1;
        let end = if part >= YOUNG || last == 0 { last + 1 } else { last }; let from = (last + 1).saturating_sub(SLOTS as u64);
        (from..end).map(|s| self.ten[(s as usize % SLOTS) * self.n + c] / if s == last { part as f32 } else { EACH as f32 }).collect()
    }
}

/// Rows: every item by its index, then talents, then power.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeLedger {
    rings: Option<Rings>, made: Vec<i64>, used: Vec<i64>, pumped: i64, got: Vec<f32>,
    base: Base<RefCounted>,
}

#[godot_api]
impl NativeLedger {
    /// Counts from what the factory holds now: what a save brought along is not made again.
    #[func]
    fn begin(&mut self, fac: Gd<NativeFactory>, items: i64) {
        let f = fac.bind(); let (made, used, pumped, _) = f.flows(); let n = items.max(0) as usize;
        self.made = made.to_vec(); self.used = used.to_vec(); self.pumped = pumped; self.got = vec![0.0; n]; self.rings = Some(Rings::new((n + 2) * 2));
    }
    /// Brought in from outside the factory: it counts as made.
    #[func] fn add(&mut self, item: i64, n: i64) { if let Some(v) = self.got.get_mut(item.max(0) as usize) { *v += n.max(0) as f32; } }
    /// Once a second. gen and draw: kW now.
    #[func]
    fn second(&mut self, fac: Gd<NativeFactory>, earned: f64, spent: f64, gen: f32, draw: f32) {
        let f = fac.bind(); let (made, used, pumped, raw) = f.flows(); let Some(r) = self.rings.as_mut() else { return };
        let n = self.got.len(); let mut v = vec![0.0f32; r.n];
        for i in 0..n {
            v[i * 2] = self.got[i] + (made[i] - self.made[i]) as f32; v[i * 2 + 1] = (used[i] - self.used[i]) as f32;
            self.made[i] = made[i]; self.used[i] = used[i]; self.got[i] = 0.0;
        }
        v[raw * 2] += (pumped - self.pumped) as f32; self.pumped = pumped;
        v[n * 2..].copy_from_slice(&[earned as f32, spent as f32, gen, draw]);
        r.push(&v);
    }
    /// For whoever has the page open, little endian. u16 rows, u8 points of a line, then for each row: u16 row, f32 made and used a minute
    /// over one minute and over ten, f32 the top of its line, the line of made and the line of used as bytes of that top. Power is in kW.
    /// Only rows with anything in the last ten minutes, and always talents and power.
    #[func]
    fn pack(&self) -> PackedByteArray { PackedByteArray::from(self.bytes()) }
}

impl NativeLedger {
    fn bytes(&self) -> Vec<u8> {
        let Some(r) = self.rings.as_ref() else { return vec![] }; let n = self.got.len(); let points = r.line(0).len();
        let mut out = vec![0, 0, points as u8]; let mut rows = 0u16;
        for row in 0..n + 2 {
            let k = if row == n + 1 { 1.0 } else { 60.0 }; let v = [r.minute(row * 2), r.minute(row * 2 + 1), r.tenth(row * 2), r.tenth(row * 2 + 1)];
            if row < n && v == [0.0; 4] && r.ten.iter().skip(row * 2).step_by(r.n).all(|&x| x == 0.0) && r.ten.iter().skip(row * 2 + 1).step_by(r.n).all(|&x| x == 0.0) { continue; }
            let (a, b) = (r.line(row * 2), r.line(row * 2 + 1)); let top = a.iter().chain(&b).fold(0.0f32, |m, &x| m.max(x));
            out.extend_from_slice(&(row as u16).to_le_bytes()); for x in v { out.extend_from_slice(&(x * k).to_le_bytes()); } out.extend_from_slice(&(top * k).to_le_bytes());
            for l in [a, b] { out.extend(l.iter().map(|&x| if top > 0.0 { (x / top * 255.0).round() as u8 } else { 0 })); }
            rows += 1;
        }
        out[..2].copy_from_slice(&rows.to_le_bytes()); out
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn near(a: f32, b: f32) { assert!((a - b).abs() < 1e-4, "{a} is not {b}"); }
    #[test] fn a_young_minute_counts_by_its_time() {
        let mut r = Rings::new(2); near(r.minute(0), 0.0); near(r.tenth(0), 0.0); assert!(r.line(0).is_empty());
        for _ in 0..3 { r.push(&[2.0, 1.0]); }
        near(r.minute(0), 2.0); near(r.minute(1), 1.0); near(r.tenth(0), 2.0); assert_eq!(r.line(0).len(), 1, "the only slot is drawn, young as it is"); near(r.line(0)[0], 2.0);
        for _ in 3..11 { r.push(&[2.0, 1.0]); }
        assert_eq!(r.line(0).len(), 1, "a slot of one second is not drawn");
        for _ in 11..15 { r.push(&[2.0, 1.0]); }
        assert_eq!(r.line(0).len(), 2); near(r.line(0)[1], 2.0);
    }
    #[test] fn old_seconds_fall_out() {
        let mut r = Rings::new(1); for _ in 0..600 { r.push(&[4.0]); }
        near(r.minute(0), 4.0); near(r.tenth(0), 4.0);
        for _ in 0..60 { r.push(&[0.0]); }
        near(r.minute(0), 0.0); near(r.tenth(0), 4.0 * 540.0 / 600.0);
        for _ in 0..7 { r.push(&[0.0]); } // a slot under way: 590 seconds before it and 7 in it
        near(r.tenth(0), 4.0 * 530.0 / 597.0);
        for _ in 0..600 { r.push(&[0.0]); }
        near(r.tenth(0), 0.0); assert_eq!(r.line(0).len(), 60);
    }
    #[test] fn the_line_runs_from_old_to_new() {
        let mut r = Rings::new(1); for t in 0..1000 { r.push(&[(t / 10) as f32]); }
        let l = r.line(0); assert_eq!(l.len(), 60); near(l[0], 40.0); near(l[59], 99.0);
    }
}
