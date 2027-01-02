//! The way of a servant of clay over the tiles between buildings, see scripts/sim/parts/servants.gd. What stands where is known to
//! factory.rs, which asks here with three questions: what a step onto a tile costs, whether a wall bars the edge between two, and where to.
use crate::terrain::NativeTerrain;
use crate::track::{head, turn, NativeBeat};
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::collections::{BinaryHeap, VecDeque};

type T = (i32, i32);
const MOST: usize = 6000; // tiles looked at before it counts as no way
const SIDES: [(i32, i32); 8] = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, 1), (-1, -1), (1, -1)];

/// Metres from `t` to the nearest tile that touches the square at `to` with `size` tiles a side, in tenths of a tile. Never too much.
fn left(t: T, to: T, size: i32) -> i32 {
    let o = |a: i32, b: i32| (b - 1 - a).max(a - b - size).max(0);
    let (x, y) = (o(t.0, to.0), o(t.1, to.1));
    10 * x.max(y) + 4 * x.min(y)
}
/// Beside it: next to one of its sides, not only at a corner.
fn beside(t: T, to: T, size: i32) -> bool {
    let (x, y) = (t.0 - to.0, t.1 - to.1);
    let (ix, iy) = ((0..size).contains(&x), (0..size).contains(&y));
    ix && (y == -1 || y == size) || iy && (x == -1 || x == size) || ix && iy && size == 1
}
/// Tiles from the one after `from` to one beside the square, None if there is no way. cost: tenths for a step onto a tile, 0 where nobody can go. barred: a wall between two neighbours.
/// The tile one stands on may be anything, so that nobody is stuck in what was built round them.
pub fn way(
    from: T,
    to: T,
    size: i32,
    reach: i32,
    cost: impl Fn(T) -> i32,
    barred: impl Fn(T, T) -> bool,
) -> Option<Vec<T>> {
    if beside(from, to, size) && cost(from) > 0 {
        return Some(vec![]);
    }
    let mut far: FxHashMap<T, (i32, T)> = FxHashMap::default();
    let mut heap = BinaryHeap::new();
    far.insert(from, (0, from));
    heap.push((-left(from, to, size), 0, from));
    while let Some((_, gone, t)) = heap.pop() {
        let gone = -gone;
        if far[&t].0 < gone {
            continue;
        }
        if t != from && beside(t, to, size) {
            let mut r = vec![t];
            let mut at = t;
            while far[&at].1 != from {
                at = far[&at].1;
                r.push(at);
            }
            r.reverse();
            return Some(r);
        }
        if far.len() > MOST {
            return None;
        }
        for (i, d) in SIDES.iter().enumerate() {
            let n = (t.0 + d.0, t.1 + d.1);
            if (n.0 - from.0).abs().max((n.1 - from.1).abs()) > reach {
                continue;
            }
            let c = cost(n);
            if c == 0 {
                continue;
            }
            if i < 4 {
                if barred(t, n) {
                    continue;
                }
            } else {
                let (a, b) = ((n.0, t.1), (t.0, n.1));
                if cost(a) == 0 || cost(b) == 0 || barred(t, a) || barred(a, n) || barred(t, b) || barred(b, n) {
                    continue;
                }
            }
            let g = gone + if i < 4 { c } else { c * 14 / 10 };
            if far.get(&n).is_none_or(|q| g < q.0) {
                far.insert(n, (g, t));
                heap.push((-(g + left(n, to, size)), -g, n));
            }
        }
    }
    None
}
/// The corners of such a way: what lies in a straight line of plain ground between two of them is left out.
pub fn corners(from: T, tiles: &[T], cost: impl Fn(T) -> i32, barred: impl Fn(T, T) -> bool) -> Vec<T> {
    let straight = |a: T, b: T| {
        let (dx, dy) = (b.0 - a.0, b.1 - a.1);
        let n = dx.abs().max(dy.abs()) * 4;
        let mut last = a;
        (1..=n).all(|i| {
            let f = i as f32 / n as f32;
            let p = (a.0 as f32 + dx as f32 * f, a.1 as f32 + dy as f32 * f);
            for o in [(-0.2, -0.2), (0.2, -0.2), (-0.2, 0.2), (0.2, 0.2)] {
                if cost(((p.0 + o.0).round() as i32, (p.1 + o.1).round() as i32)) != 10 {
                    return false;
                }
            }
            let t = (p.0.round() as i32, p.1.round() as i32);
            let ok = t == last || (t.0 == last.0 || t.1 == last.1) && !barred(last, t) || {
                let (u, v) = ((t.0, last.1), (last.0, t.1));
                !barred(last, u) && !barred(u, t) && !barred(last, v) && !barred(v, t)
            };
            last = t;
            ok
        })
    };
    let mut r = vec![];
    let mut at = from;
    let mut i = 0;
    while i < tiles.len() {
        let mut j = i;
        while j + 1 < tiles.len() && straight(at, tiles[j + 1]) {
            j += 1;
        }
        at = tiles[j];
        r.push(at);
        i = j + 1;
    }
    r
}

// ---------------------------------------------------------------- how they are shown
const ROW: usize = 10; // bytes of one, see `swift` in scripts/sim/parts/servants.gd
const ROOM: usize = 160; // drawn at once
const LAG: f64 = 0.25;
const FORGET: f64 = 0.9;
const SILENT: f64 = 2.0; // seconds: how late they are shown, after which one is gone that is not told of any more, and all when nothing is told
const LEG: f32 = 0.42; // metres from hip to sole, as in tools/blender/eden.py
struct Told {
    t: f64,
    at: Vector2,
    yaw: f64,
    state: u8,
}
/// step: share of a whole stride, on: how far they stride, 0 to 1. pose: what their arms do, 0 hanging, 1 carrying, 2 at work.
struct Shown {
    id: u16,
    way: VecDeque<Told>,
    heard: f64,
    item: u8,
    wet: f32,
    at: Vector3,
    yaw: f64,
    step: f32,
    on: f32,
    hold: f32,
    work: f32,
    grown: f32,
    seen: bool,
}

/// The servants near one player, played back a quarter of a second behind what the host has told.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeClayView {
    all: Vec<Shown>,
    beat: Gd<NativeBeat>,
    last: u32,
    time: f64,
    now: f64,
    word: f64,
    shape: Vec<i32>,
    colour: Vec<Color>,
    /// Height of open water.
    #[var]
    level: f32,
    base: Base<RefCounted>,
}
#[godot_api]
impl IRefCounted for NativeClayView {
    fn init(base: Base<RefCounted>) -> Self {
        let mut beat = NativeBeat::new_gd();
        {
            let mut b = beat.bind_mut();
            b.least = LAG;
            b.lag = LAG;
        }
        Self {
            all: vec![],
            beat,
            last: 0,
            time: -1.0,
            now: 0.0,
            word: 0.0,
            shape: vec![],
            colour: vec![],
            level: -1e9,
            base,
        }
    }
}
#[godot_api]
impl NativeClayView {
    #[constant]
    const ROOM: i64 = ROOM as i64;
    #[func]
    fn heard(&mut self, b: PackedByteArray) {
        let b = b.as_slice();
        let Some((ms, anew)) = head(b, ROW, self.last, &mut self.time) else { return };
        if anew {
            self.all.clear();
        }
        self.last = ms;
        self.word = self.now;
        self.beat.bind_mut().heard(self.time);
        for r in b[4..].as_chunks::<ROW>().0 {
            let id = u16::from_le_bytes([r[0], r[1]]);
            let u = |i: usize| i16::from_le_bytes([r[i], r[i + 1]]) as f32 / 28.0;
            let at = Vector2::new(u(2), u(4));
            let i = self.all.iter().position(|q| q.id == id).unwrap_or_else(|| {
                self.all.push(Shown {
                    id,
                    way: VecDeque::new(),
                    heard: 0.0,
                    item: 0,
                    wet: 1.0,
                    at: Vector3::ZERO,
                    yaw: 0.0,
                    step: id as f32 * 0.37 % 1.0,
                    on: 0.0,
                    hold: 0.0,
                    work: 0.0,
                    grown: 0.0,
                    seen: false,
                });
                self.all.len() - 1
            });
            let q = &mut self.all[i];
            q.heard = self.now;
            q.item = r[8];
            q.wet = (r[9] as f32 - 100.0) / 100.0;
            let yaw = r[6] as f64 / 256.0 * std::f64::consts::TAU;
            let yaw = q.way.back().map_or(yaw, |l| l.yaw + turn(l.yaw, yaw));
            q.way.push_back(Told { t: self.time, at, yaw, state: r[7] });
            if q.way.len() > 6 {
                q.way.pop_front();
            }
        }
    }
    #[func]
    fn step(&mut self, dt: f32, terrain: Gd<NativeTerrain>) {
        self.now += dt as f64;
        let (now, word) = (self.now, self.word);
        self.all.retain(|q| now - q.heard < if q.heard == word { SILENT } else { FORGET });
        self.beat.bind_mut().step(dt as f64);
        let t = self.beat.bind().t;
        let land = terrain.bind();
        for q in &mut self.all {
            q.seen = t >= q.way[0].t;
            if !q.seen {
                continue;
            }
            let w = &q.way;
            let mut i = w.len() - 1;
            while i > 0 && w[i].t > t {
                i -= 1;
            }
            let a = &w[i];
            let (mut at, mut yaw) = (a.at, a.yaw);
            if let Some(b) = w.get(i + 1) {
                let k = ((t - a.t) / (b.t - a.t).max(0.001)).clamp(0.0, 1.0);
                if a.at.distance_to(b.at) < 6.0 {
                    at = a.at.lerp(b.at, k as f32);
                }
                yaw = a.yaw + (b.yaw - a.yaw) * k;
            }
            let far = Vector2::new(q.at.x, q.at.z).distance_to(at);
            let far = if far > 4.0 { 0.0 } else { far };
            let pace = far / dt.max(0.001);
            let ease = 1.0 - (-dt * 9.0).exp();
            q.at = Vector3::new(at.x, land.height(at.x, at.y).max(self.level - LEG), at.y);
            q.yaw = yaw;
            q.on += ((pace / 4.0).min(1.0).sqrt() - q.on) * ease;
            if pace > 0.05 {
                q.step = (q.step + far / (4.0 * LEG * (0.62 * q.on.max(0.3)).sin())).fract();
            }
            let to = |v: &mut f32, y: bool| *v += (y as i32 as f32 - *v) * ease;
            to(&mut q.hold, q.item > 0);
            to(&mut q.work, a.state == 2);
            q.grown = (q.grown + dt * 2.5).min(1.0);
        }
    }
    #[func]
    fn count(&self) -> i64 {
        self.all.iter().filter(|q| q.seen).count().min(ROOM) as i64
    }
    /// Three rows of their place, then the custom data: see case 37 of clockwork() in shaders/surf.gdshaderinc.
    #[func]
    fn buffer(&self) -> PackedFloat32Array {
        let mut r = Vec::with_capacity(ROOM * 16);
        for q in self.all.iter().filter(|q| q.seen).take(ROOM) {
            let (s, c) = (q.yaw.sin() as f32, q.yaw.cos() as f32);
            let g = 0.35 + 0.65 * q.grown;
            r.extend([
                c * g,
                0.0,
                s * g,
                q.at.x,
                0.0,
                g,
                0.0,
                q.at.y,
                -s * g,
                0.0,
                c * g,
                q.at.z,
                q.step,
                q.on,
                q.hold + 2.0 * (q.work * 100.0).round(),
                if q.wet < 0.0 { 1.0 - q.wet } else { 1.0 - q.wet.min(1.0) },
            ]);
        }
        r.resize(ROOM * 16, 0.0);
        PackedFloat32Array::from(r)
    }
    /// Which of the shapes of goods an item has, by its number in Data.IDX, and its colour.
    #[func]
    fn goods(&mut self, shape: PackedInt32Array, colour: PackedColorArray) {
        self.shape = shape.to_vec();
        self.colour = colour.to_vec();
    }
    /// The goods of one shape that are being carried: three rows and a colour each, room for ROOM.
    #[func]
    fn load(&self, shape: i32) -> PackedFloat32Array {
        let mut r = Vec::with_capacity(ROOM * 16);
        for q in self
            .all
            .iter()
            .filter(|q| q.seen && q.item > 0 && self.shape.get(q.item as usize) == Some(&shape))
            .take(ROOM)
        {
            let (s, c) = (q.yaw.sin() as f32, q.yaw.cos() as f32);
            let k = 0.58 * q.hold;
            let o = 0.42;
            let h = 0.58 + 0.12 * q.hold;
            let f = self.colour.get(q.item as usize).copied().unwrap_or(Color::WHITE);
            r.extend([
                c * k,
                0.0,
                s * k,
                q.at.x - s * o,
                0.0,
                k,
                0.0,
                q.at.y + h,
                -s * k,
                0.0,
                c * k,
                q.at.z - c * o,
                f.r,
                f.g,
                f.b,
                1.0,
            ]);
        }
        r.resize(ROOM * 16, 0.0);
        PackedFloat32Array::from(r)
    }
    #[func]
    fn loads(&self, shape: i32) -> i64 {
        self.all
            .iter()
            .filter(|q| q.seen && q.item > 0 && self.shape.get(q.item as usize) == Some(&shape))
            .count()
            .min(ROOM) as i64
    }
    /// Where those stand that are drawn within so many metres. For the rays, which know no poses.
    #[func]
    fn bodies(&self, from: Vector3, reach: f32) -> Array<Transform3D> {
        self.all
            .iter()
            .filter(|q| q.seen && q.at.distance_to(from) < reach)
            .take(ROOM)
            .map(|q| Transform3D::new(Basis::from_axis_angle(Vector3::UP, q.yaw as f32), q.at))
            .collect()
    }
    /// [number, x, y, z, yaw, what is in their hands, 0 to 1 how far the hands are up, state] of each.
    #[func]
    fn seen(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(
            self.all
                .iter()
                .filter(|q| q.seen)
                .take(ROOM)
                .flat_map(|q| {
                    [
                        q.id as f32,
                        q.at.x,
                        q.at.y,
                        q.at.z,
                        q.yaw as f32,
                        q.item as f32,
                        q.hold,
                        q.way.back().map_or(0, |l| l.state) as f32,
                    ]
                })
                .collect::<Vec<_>>(),
        )
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn open(_: T) -> i32 {
        10
    }
    #[test]
    fn over_a_plain_it_is_one_corner() {
        let w = way((0, 0), (10, 4), 2, 40, open, |_, _| false).unwrap();
        assert!(beside(*w.last().unwrap(), (10, 4), 2));
        assert_eq!(corners((0, 0), &w, open, |_, _| false).len(), 1);
        assert!(way((9, 4), (10, 4), 2, 40, open, |_, _| false).unwrap().is_empty(), "there already");
    }
    #[test]
    fn round_a_house_and_never_through_it() {
        let house = |t: T| if (3..6).contains(&t.0) && (-5..6).contains(&t.1) { 0 } else { 10 };
        let w = way((0, 0), (9, 0), 1, 40, house, |_, _| false).unwrap();
        assert!(w.iter().all(|t| house(*t) > 0));
        let c = corners((0, 0), &w, house, |_, _| false);
        assert!(c.len() > 1 && c.len() < 7, "{c:?}");
        assert_eq!(c.last(), w.last());
    }
    #[test]
    fn walls_bar_and_doors_do_not() {
        let wall = |a: T, b: T| a.0.min(b.0) == 4 && a.0 != b.0 && a.1 != 7;
        let w = way((0, 0), (9, 0), 1, 40, open, wall).unwrap();
        assert!(w.contains(&(4, 7)) && w.contains(&(5, 7)));
        assert!(way((0, 0), (9, 0), 1, 20, open, |a, b| a.0.min(b.0) == 4 && a.0 != b.0).is_none(), "no way at all");
    }
    #[test]
    fn whoever_is_built_in_gets_out() {
        let w = way((0, 0), (6, 0), 1, 20, |t| if t.0.abs() < 1 && t.1.abs() < 1 { 0 } else { 10 }, |_, _| false);
        assert!(w.is_some());
    }
}
