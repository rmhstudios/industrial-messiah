//! The walls of a keep: what a body, an eye, a blow and a raider meet in it. All in map metres (x, z from the middle of the map, 2 m a tile, see
//! scripts/sim/keeps.gd) and height above its floor. Walls, pillars, roofs and ledges come from the letters of the map, everything else is a block
//! that can be switched and moved: props, gates, veils, shields on wheels. Nothing up to `NativeKeep` knows the engine.
use std::cmp::Reverse;
use std::collections::BinaryHeap;
use std::rc::Rc;

pub const N: i32 = 36;
const HALF: f32 = 36.0; // metres from the middle to the edge of the map
pub const LEDGE: f32 = 2.4;
pub const TALL: f32 = 1.7; // a body
pub const STEP: f32 = 0.55; // what it steps up on
const FEET: f32 = 0.15; // as far beside something one still stands on it
const THICK: f32 = 0.5; // of a roof
const HOP: f32 = 0.15; // the longest piece of a way walked in one go: nothing is thinner than what a body cannot jump over in it
const E: f32 = 0.001;
// the grid raiders find their way on: 1 m, and a ring of 4 m round the map, so that they get to the gate from anywhere
const W: i32 = 80;
const EDGE: f32 = 40.0;
pub const CLEAR: f32 = 0.4; // no way goes nearer to anything
const FIELDS: usize = 24; // how many targets keep their flow field

type P2 = [f32; 2];
type P3 = [f32; 3];

/// Something solid: from and to along x and z, and from and to in height.
#[derive(Clone, Copy)]
struct Cube {
    x: P2,
    z: P2,
    y: P2,
}
impl Cube {
    /// From a point to what it covers of the floor: less than 0 inside, and the way out.
    fn off(&self, p: P2) -> (f32, P2) {
        let n = [p[0].clamp(self.x[0], self.x[1]), p[1].clamp(self.z[0], self.z[1])];
        let v = [p[0] - n[0], p[1] - n[1]];
        let d = v[0].hypot(v[1]);
        if d > 1e-6 {
            return (d, [v[0] / d, v[1] / d]);
        }
        let out = [
            (p[0] - self.x[0], [-1.0, 0.0]),
            (self.x[1] - p[0], [1.0, 0.0]),
            (p[1] - self.z[0], [0.0, -1.0]),
            (self.z[1] - p[1], [0.0, 1.0]),
        ];
        let m = out.iter().fold((f32::MAX, [0.0; 2]), |m, o| if o.0 < m.0 { *o } else { m });
        (-m.0, m.1)
    }
    /// Whether it is in the way of a body whose feet are at y.
    fn bars(&self, y: f32, step: f32) -> bool {
        self.y[0] < y + TALL - E && self.y[1] > y + step + E
    }
    /// Where a ray from a to b first meets it, as a share of the way. None also for one that begins inside: whoever looks out sees out.
    fn hit(&self, a: P3, d: P3) -> Option<f32> {
        let (mut lo, mut hi) = (0.0f32, 1.0f32);
        let mut inside = true;
        for (i, r) in [self.x, self.y, self.z].into_iter().enumerate() {
            if a[i] <= r[0] || a[i] >= r[1] {
                inside = false;
            }
            if d[i].abs() < 1e-5 {
                if a[i] < r[0] - 1e-4 || a[i] > r[1] + 1e-4 {
                    return None;
                }
                continue;
            }
            let (mut p, mut q) = ((r[0] - a[i]) / d[i], (r[1] - a[i]) / d[i]);
            if p > q {
                std::mem::swap(&mut p, &mut q);
            }
            lo = lo.max(p);
            hi = hi.min(q);
        }
        (!inside && lo <= hi).then_some(lo)
    }
}
struct Block {
    id: i32,
    mid: P2,
    half: P2,
    turn: i32,
    y: P2,
    on: bool,
}
impl Block {
    fn cube(&self) -> Cube {
        let h = if self.turn.rem_euclid(2) == 1 { [self.half[1], self.half[0]] } else { self.half };
        Cube { x: [self.mid[0] - h[0], self.mid[0] + h[0]], z: [self.mid[1] - h[1], self.mid[1] + h[1]], y: self.y }
    }
}

/// The way to one cell: how far it is from every other.
struct Field {
    to: usize,
    far: Vec<f32>,
}

#[derive(Default)]
pub struct Keep {
    tiles: Vec<u8>,
    roof: Vec<bool>,
    high: f32,
    blocks: Vec<Block>,
    cells: Vec<Option<f32>>, // the grid: height of the floor, or nothing where nobody walks. Empty until it is asked for
    steps: Vec<u8>,          // which of its 8 neighbours one gets to from each cell
    fields: Vec<Rc<Field>>,  // the last used last
    dirty: Vec<[P2; 2]>,     // where blocks have changed since the grid was made: from and to along x and z
}

fn tile(v: f32) -> i32 {
    (v / 2.0 + N as f32 * 0.5).floor() as i32
}
fn low(c: i32) -> f32 {
    c as f32 * 2.0 - HALF
}
const AROUND: [(i32, i32); 8] = [(1, 0), (0, 1), (-1, 0), (0, -1), (1, 1), (-1, 1), (-1, -1), (1, -1)];
fn cell_mid(i: usize) -> P2 {
    [(i as i32 % W) as f32 + 0.5 - EDGE, (i as i32 / W) as f32 + 0.5 - EDGE]
}
fn cell_of(p: P2) -> (i32, i32) {
    (((p[0] + EDGE).floor() as i32).clamp(0, W - 1), ((p[1] + EDGE).floor() as i32).clamp(0, W - 1))
}
fn long(v: P2) -> f32 {
    v[0].hypot(v[1])
}

impl Keep {
    pub fn lay(&mut self, rows: &[Vec<u8>], blocks: &[f32], high: f32) {
        self.high = high;
        self.tiles = vec![b' '; (N * N) as usize];
        for (r, row) in rows.iter().take(N as usize).enumerate() {
            for (c, k) in row.iter().take(N as usize).enumerate() {
                self.tiles[r * N as usize + c] = *k;
            }
        }
        self.roof = (0..N * N).map(|i| self.roofed(i % N, i / N)).collect();
        self.blocks = blocks
            .as_chunks::<8>()
            .0
            .iter()
            .filter(|b| b.iter().all(|v| v.is_finite()))
            .map(|b| Block {
                id: b[0] as i32,
                mid: [b[1], b[2]],
                half: [b[3], b[4]],
                turn: b[5] as i32,
                y: [b[6], b[7]],
                on: true,
            })
            .collect();
        self.cells.clear();
        self.steps.clear();
        self.fields.clear();
        self.dirty.clear();
    }
    /// A block is another than before there: the grid is made again round it alone.
    fn changed(&mut self, c: Cube) {
        if !self.cells.is_empty() {
            self.dirty.push([c.x, c.z]);
        }
        self.fields.clear();
    }
    pub fn set_block(&mut self, id: i32, on: bool) {
        for i in 0..self.blocks.len() {
            let b = &mut self.blocks[i];
            if b.id == id && b.on != on {
                b.on = on;
                let c = b.cube();
                self.changed(c);
            }
        }
    }
    pub fn move_block(&mut self, id: i32, x: f32, z: f32, turn: i32) {
        if !x.is_finite() || !z.is_finite() {
            return;
        }
        for i in 0..self.blocks.len() {
            let b = &mut self.blocks[i];
            if b.id == id && (b.mid != [x, z] || b.turn != turn) {
                let was = b.cube();
                b.mid = [x, z];
                b.turn = turn;
                let now = b.cube();
                self.changed(was);
                self.changed(now);
            }
        }
    }
    fn at(&self, c: i32, r: i32) -> u8 {
        if c >= 0 && r >= 0 && c < N && r < N && !self.tiles.is_empty() {
            self.tiles[(r * N + c) as usize]
        } else {
            b' '
        }
    }
    /// Is there a roof? As `Keeps.roofed` has it: of a letter that does not say so itself the nearest floor does.
    fn roofed(&self, c: i32, r: i32) -> bool {
        for w in 0..5i32 {
            let mut n = 0i32;
            for b in -w..=w {
                for a in -w..=w {
                    let k = self.at(c + a, r + b);
                    n += i32::from(k == b',' || k == b'D' && w == 0)
                        - i32::from(k == b'.' || w == 0 && (k == b'G' || k == b'I'));
                }
            }
            if n != 0 {
                return n > 0;
            }
        }
        false
    }
    /// How high ledge or stair are there, else 0. As `Keeps.height`.
    pub fn height(&self, p: P2) -> f32 {
        let (c, r) = (tile(p[0]), tile(p[1]));
        match self.at(c, r) {
            b'=' | b's' => return LEDGE,
            b'/' => {}
            _ => return 0.0,
        }
        for (a, b) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            for n in 1..=2 {
                if matches!(self.at(c + a * n, r + b * n), b'=' | b's') && (n == 1 || self.at(c + a, r + b) == b'/') {
                    let d = (p[0] - low(c) - 1.0) * a as f32 + (p[1] - low(r) - 1.0) * b as f32;
                    return LEDGE * ((2 - n) as f32 * 0.5 + 0.25 + d / 4.0).clamp(0.0, 1.0);
                }
            }
        }
        0.0
    }
    /// Everything that may be in a square round p: walls and roofs of the tiles there, and every block near.
    fn each(&self, x: P2, z: P2, mut f: impl FnMut(Cube)) {
        for r in tile(z[0]).max(0)..=tile(z[1]).min(N - 1) {
            for c in tile(x[0]).max(0)..=tile(x[1]).min(N - 1) {
                let (a, b) = (low(c), low(r));
                let whole = |y: P2| Cube { x: [a, a + 2.0], z: [b, b + 2.0], y };
                match self.at(c, r) {
                    b' ' => {}
                    b'#' | b'U' => f(whole([0.0, self.high])),
                    k => {
                        if k == b'P' {
                            f(Cube { x: [a + 0.1, a + 1.9], z: [b + 0.1, b + 1.9], y: [0.0, self.high] });
                        }
                        if matches!(k, b'=' | b's') {
                            f(whole([0.0, LEDGE]));
                        }
                        if k == b'/' {
                            let top = self.height([
                                ((x[0] + x[1]) * 0.5).clamp(a + E, a + 2.0 - E),
                                ((z[0] + z[1]) * 0.5).clamp(b + E, b + 2.0 - E),
                            ]);
                            if top > 0.0 {
                                f(whole([0.0, top]));
                            }
                        }
                        if self.roof[(r * N + c) as usize] {
                            f(whole([self.high - THICK, self.high]));
                        }
                    }
                }
            }
        }
        for k in &self.blocks {
            if k.on {
                let c = k.cube();
                if c.x[0] <= x[1] && c.x[1] >= x[0] && c.z[0] <= z[1] && c.z[1] >= z[0] {
                    f(c);
                }
            }
        }
    }
    /// How far a body there is from the nearest thing in its way, up to `most`, and the way out of that. Less than 0 inside.
    fn near(&self, p: P2, y: f32, step: f32, most: f32) -> (f32, P2) {
        let mut best = (most, [0.0; 2]);
        self.each([p[0] - most, p[0] + most], [p[1] - most, p[1] + most], |c| {
            if c.bars(y, step) {
                let o = c.off(p);
                if o.0 < best.0 {
                    best = o;
                }
            }
        });
        best
    }
    /// The floor under feet at p: the highest thing there that one can step on, or 0.
    pub fn floor(&self, p: P3, step: f32) -> f32 {
        let q = [p[0], p[2]];
        let lim = p[1] + step + E;
        let h = self.height(q);
        let mut top = if h <= lim { h } else { 0.0 };
        self.each([q[0] - FEET, q[0] + FEET], [q[1] - FEET, q[1] + FEET], |c| {
            if c.y[1] <= lim && c.y[1] > top && c.off(q).0 < FEET && self.height(q) != c.y[1] {
                top = c.y[1];
            }
        });
        top
    }
    /// How high the lowest thing over the head is, INF for none.
    pub fn head(&self, p: P3) -> f32 {
        let q = [p[0], p[2]];
        let mut m = f32::INFINITY;
        self.each([q[0] - 0.2, q[0] + 0.2], [q[1] - 0.2, q[1] + 0.2], |c| {
            if c.y[0] > p[1] + TALL - 0.3 && c.y[0] < m && c.off(q).0 < 0.2 {
                m = c.y[0];
            }
        });
        m
    }
    /// The nearest place to p where a body of radius r is not inside anything.
    fn out(&self, p: P2, y: f32, r: f32, step: f32) -> P2 {
        for i in 1..=80 {
            let far = i as f32 * 0.25;
            let n = 8 + i * 2;
            for k in 0..n {
                let a = k as f32 / n as f32 * std::f32::consts::TAU;
                let q = [p[0] + a.cos() * far, p[1] + a.sin() * far];
                if self.near(q, y, step, r + 0.01).0 >= r - E {
                    return q;
                }
            }
        }
        p
    }
    /// Where a body comes to that wants to go from there by mv: swept, so no speed takes it through anything, and sliding along what is in its way.
    pub fn slide(&self, from: P3, mv: P3, r: f32, step: f32) -> P3 {
        let mut p = [from[0], from[2]];
        let mut y = from[1];
        if self.tiles.is_empty()
            || !(p[0].is_finite() && p[1].is_finite() && y.is_finite() && mv[0].is_finite() && mv[2].is_finite())
        {
            return [from[0] + mv[0], from[1], from[2] + mv[2]];
        }
        if self.near(p, y, step, 0.05).0 < -0.02 {
            p = self.out(p, y, r, step);
        }
        let all = long([mv[0], mv[2]]);
        let n = (all / HOP).ceil().clamp(1.0, 2000.0);
        let by = [mv[0] / n, mv[2] / n];
        for _ in 0..n as i32 {
            let was = p;
            let mut q = [p[0] + by[0], p[1] + by[1]];
            let mut free = false;
            for _ in 0..5 {
                let o = self.near(q, y, step, r);
                if o.0 >= r - E {
                    free = true;
                    break;
                }
                q = [q[0] + o.1[0] * (r - o.0), q[1] + o.1[1] * (r - o.0)];
            }
            if !free && self.near(q, y, step, r).0 < r - 0.02 {
                break;
            } // squeezed from two sides: stay
            p = q;
            let h = self.height(p);
            if h > y && h <= y + step {
                y = h;
            } // up a stair
            if long([p[0] - was[0], p[1] - was[1]]) < 1e-5 {
                break;
            }
        }
        [p[0], y, p[1]]
    }
    /// How far one gets from there along `way`, `far` when nothing is in between.
    #[allow(clippy::neg_cmp_op_on_partial_ord)] // meant: a NaN length or reach stops here
    pub fn reach(&self, from: P3, way: P3, far: f32) -> f32 {
        let l = (way[0] * way[0] + way[1] * way[1] + way[2] * way[2]).sqrt();
        if !(l > 1e-6) || !(far > 0.0) {
            return far.max(0.0);
        }
        if !from.iter().all(|v| v.is_finite()) {
            return far;
        }
        let s = far.min(150.0);
        let d = [way[0] / l * s, way[1] / l * s, way[2] / l * s];
        let mut best = 1.0f32;
        let x = [from[0].min(from[0] + d[0]), from[0].max(from[0] + d[0])];
        let z = [from[2].min(from[2] + d[2]), from[2].max(from[2] + d[2])];
        self.each(x, z, |c| {
            if let Some(t) = c.hit(from, d) {
                best = best.min(t);
            }
        });
        if best < 1.0 {
            best * s
        } else {
            far
        }
    }
    pub fn sees(&self, a: P3, b: P3) -> bool {
        let d = [b[0] - a[0], b[1] - a[1], b[2] - a[2]];
        let l = (d[0] * d[0] + d[1] * d[1] + d[2] * d[2]).sqrt();
        l < 0.01 || self.reach(a, d, l) >= l - 0.01
    }

    // ---------------------------------------------------------------- the ways
    fn clear(&self, p: P2, y: f32) -> f32 {
        let k = self.at(tile(p[0]), tile(p[1]));
        if matches!(k, b'^' | b'~' | b'A') {
            0.0
        } else {
            self.near(p, y, STEP, 0.5).0
        }
    }
    fn cell(&self, i: usize) -> Option<f32> {
        let p = cell_mid(i);
        let y = self.height(p);
        (self.clear(p, y) >= CLEAR - E).then_some(y)
    }
    fn step_of(&self, i: usize) -> u8 {
        let Some(a) = self.cells[i] else { return 0 };
        let (x, z) = (i as i32 % W, i as i32 / W);
        let p = cell_mid(i);
        let at =
            |x: i32, z: i32| if x >= 0 && z >= 0 && x < W && z < W { self.cells[(z * W + x) as usize] } else { None };
        // down from anywhere, up only a stair; and nothing thin in between
        let goes = |d: (i32, i32)| {
            at(x + d.0, z + d.1).is_some_and(|b| {
                b - a < 0.8 && self.clear([p[0] + d.0 as f32 * 0.5, p[1] + d.1 as f32 * 0.5], a.max(b)) >= CLEAR - E
            })
        };
        let mut m = 0u8;
        for (k, d) in AROUND.iter().enumerate().take(4) {
            if goes(*d) {
                m |= 1 << k;
            }
        }
        // a corner is never cut: both ways round it must be open
        for (k, d) in AROUND.iter().enumerate().skip(4) {
            if goes(*d) && goes((d.0, 0)) && goes((0, d.1)) {
                m |= 1 << k;
            }
        }
        m
    }
    fn grid(&mut self) {
        let all = (W * W) as usize;
        if self.cells.is_empty() {
            self.cells = (0..all).map(|i| self.cell(i)).collect();
            self.steps = (0..all).map(|i| self.step_of(i)).collect();
            self.dirty.clear();
            return;
        }
        for r in std::mem::take(&mut self.dirty) {
            let span = |v: P2, more: f32| {
                (((v[0] - more + EDGE).floor() as i32).max(0), ((v[1] + more + EDGE).floor() as i32).min(W - 1))
            };
            for (more, steps) in [(1.0, false), (2.0, true)] {
                let (x, z) = (span(r[0], more), span(r[1], more));
                for j in z.0..=z.1 {
                    for i in x.0..=x.1 {
                        let k = (j * W + i) as usize;
                        if steps {
                            self.steps[k] = self.step_of(k);
                        } else {
                            self.cells[k] = self.cell(k);
                        }
                    }
                }
            }
        }
    }
    fn field(&mut self, to: usize) -> Rc<Field> {
        if let Some(i) = self.fields.iter().position(|f| f.to == to) {
            let f = self.fields.remove(i);
            self.fields.push(f.clone());
            return f;
        }
        let mut far = vec![f32::INFINITY; (W * W) as usize];
        far[to] = 0.0;
        let mut todo = BinaryHeap::new();
        todo.push(Reverse((0u32, to)));
        while let Some(Reverse((d, i))) = todo.pop() {
            if d as f32 > far[i] * 1000.0 + 1.0 {
                continue;
            }
            let (x, z) = (i as i32 % W, i as i32 / W);
            for (k, o) in AROUND.iter().enumerate() {
                let (a, b) = (x - o.0, z - o.1);
                if a < 0 || b < 0 || a >= W || b >= W {
                    continue;
                }
                let j = (b * W + a) as usize;
                if self.steps[j] >> k & 1 == 0 {
                    continue;
                }
                let n = far[i] + if k < 4 { 1.0 } else { std::f32::consts::SQRT_2 };
                if n < far[j] - 1e-4 {
                    far[j] = n;
                    todo.push(Reverse(((n * 1000.0) as u32, j)));
                }
            }
        }
        let f = Rc::new(Field { to, far });
        if self.fields.len() >= FIELDS {
            self.fields.remove(0);
        }
        self.fields.push(f.clone());
        f
    }
    /// The cell of a place, or the nearest beside it that one can stand in.
    fn free_cell(&self, p: P2) -> Option<usize> {
        let (x, z) = cell_of(p);
        let y = self.height(p);
        let mut best = (f32::MAX, None);
        for r in 0..=4i32 {
            for b in -r..=r {
                for a in -r..=r {
                    if a.abs().max(b.abs()) != r {
                        continue;
                    }
                    let (i, j) = (x + a, z + b);
                    if i < 0 || j < 0 || i >= W || j >= W {
                        continue;
                    }
                    let k = (j * W + i) as usize;
                    let Some(h) = self.cells[k] else { continue };
                    let m = cell_mid(k);
                    let mut d = long([m[0] - p[0], m[1] - p[1]]) + (h - y).abs();
                    if !self.sees([p[0], y + 0.9, p[1]], [m[0], h + 0.9, m[1]]) {
                        d += 100.0;
                    }
                    if d < best.0 {
                        best = (d, Some(k));
                    }
                }
            }
            if best.1.is_some() && best.0 < r as f32 {
                break;
            }
        }
        best.1
    }
    /// Whether one walks there in a straight line, never nearer than 0.4 m to anything.
    fn straight(&self, a: P2, b: P2) -> bool {
        let d = [b[0] - a[0], b[1] - a[1]];
        let l = long(d);
        let mut y = self.height(a);
        let c = self.clear(a, y).clamp(0.3, CLEAR);
        let n = (l / 0.2).ceil().max(1.0) as i32;
        (1..=n).all(|i| {
            let t = i as f32 / n as f32;
            let p = [a[0] + d[0] * t, a[1] + d[1] * t];
            let h = self.height(p);
            let ok = h - y < 0.35 && self.clear(p, y.max(h)) >= if t * l < 0.6 { c } else { CLEAR } - E;
            y = h;
            ok
        })
    }
    /// The next corner to walk to, round walls and blocks. `from` itself if there is no way.
    pub fn way(&mut self, from: P2, to: P2) -> P2 {
        if self.tiles.is_empty() || !from.iter().chain(to.iter()).all(|v| v.is_finite()) {
            return to;
        }
        let to = [to[0].clamp(-EDGE + 0.5, EDGE - 0.5), to[1].clamp(-EDGE + 0.5, EDGE - 0.5)];
        if long([to[0] - from[0], to[1] - from[1]]) < 30.0 && self.straight(from, to) {
            return to;
        }
        self.grid();
        let (Some(a), Some(b)) = (self.free_cell(from), self.free_cell(to)) else { return from };
        let f = self.field(b);
        if !f.far[a].is_finite() {
            return from;
        }
        let gap = |p: P2| long([p[0] - from[0], p[1] - from[1]]);
        let (mut at, mut best, mut miss) = (a, None, 0);
        for i in 0..48 {
            let m = cell_mid(at);
            if self.straight(from, m) {
                if gap(m) > 0.05 {
                    best = Some(m);
                }
                miss = 0;
            } else {
                miss += 1;
                if miss > 3 && (best.is_some() || i > 6) {
                    break;
                }
            }
            if at == b {
                if self.straight(from, to) {
                    return to;
                }
                break;
            }
            let (x, z) = (at as i32 % W, at as i32 / W);
            let mut next = (f.far[at], at);
            for (k, o) in AROUND.iter().enumerate() {
                if self.steps[at] >> k & 1 == 1 {
                    let j = ((z + o.1) * W + x + o.0) as usize;
                    if f.far[j] < next.0 {
                        next = (f.far[j], j);
                    }
                }
            }
            if next.1 == at {
                break;
            }
            at = next.1;
        }
        // nothing in a straight line: onto the way first
        best.unwrap_or_else(|| {
            let m = cell_mid(a);
            if gap(m) > 0.05 || a == b {
                m
            } else {
                let (x, z) = (a as i32 % W, a as i32 / W);
                let mut next = (f.far[a], a);
                for (k, o) in AROUND.iter().enumerate() {
                    if self.steps[a] >> k & 1 == 1 {
                        let j = ((z + o.1) * W + x + o.0) as usize;
                        if f.far[j] < next.0 {
                            next = (f.far[j], j);
                        }
                    }
                }
                cell_mid(next.1)
            }
        })
    }
    /// How long that way is, INF for none.
    pub fn gone(&mut self, from: P2, to: P2) -> f32 {
        let direct = long([to[0] - from[0], to[1] - from[1]]);
        if self.tiles.is_empty() || self.straight(from, to) {
            return direct;
        }
        self.grid();
        let (Some(a), Some(b)) = (self.free_cell(from), self.free_cell(to)) else { return f32::INFINITY };
        let f = self.field(b);
        let m = cell_mid(a);
        (f.far[a] + long([m[0] - from[0], m[1] - from[1]])).max(direct)
    }
}

// ---------------------------------------------------------------- what the game sees of it

use godot::prelude::*;

fn p3(v: Vector3) -> P3 {
    [v.x, v.y, v.z]
}
fn v3(v: P3) -> Vector3 {
    Vector3::new(v[0], v[1], v[2])
}

/// One keep, see scripts/sim/keep_walls.gd. `mid` and `turn`: where its map lies in the world, for who asks in world coordinates, see foes.rs.
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeKeep {
    pub k: Keep,
    pub mid: [f32; 2],
    pub turn: i32,
    pub base_y: f32,
    base: Base<RefCounted>,
}
impl NativeKeep {
    pub fn to_map(&self, p: P2) -> P2 {
        turned([p[0] - self.mid[0], p[1] - self.mid[1]], -self.turn)
    }
    pub fn to_world(&self, p: P2) -> P2 {
        let q = turned(p, self.turn);
        [q[0] + self.mid[0], q[1] + self.mid[1]]
    }
}
/// Quarter turns, as `Keeps.frame` turns them.
fn turned(p: P2, turn: i32) -> P2 {
    match turn.rem_euclid(4) {
        1 => [-p[1], p[0]],
        2 => [-p[0], -p[1]],
        3 => [p[1], -p[0]],
        _ => p,
    }
}

#[godot_api]
impl NativeKeep {
    /// rows: the map. blocks: [id, x, z, half x, half z, quarter turns, from, to] for each, all switched on. high: of the walls.
    #[func]
    fn lay(&mut self, rows: PackedStringArray, blocks: PackedFloat32Array, high: f32) {
        let rows: Vec<Vec<u8>> = rows.as_slice().iter().map(|r| r.to_string().into_bytes()).collect();
        self.k.lay(&rows, blocks.as_slice(), high);
    }
    /// Where the map lies: its middle, its quarter turns and the height of its floor.
    #[func]
    fn place(&mut self, mid: Vector2, turn: i64, y: f32) {
        self.mid = [mid.x, mid.y];
        self.turn = turn as i32;
        self.base_y = y;
    }
    #[func]
    fn set_block(&mut self, id: i64, on: bool) {
        self.k.set_block(id as i32, on);
    }
    #[func]
    fn move_block(&mut self, id: i64, x: f32, z: f32, turn: i64) {
        self.k.move_block(id as i32, x, z, turn as i32);
    }
    #[func]
    fn slide(&self, from: Vector3, mv: Vector3, r: f32, step: f32) -> Vector3 {
        v3(self.k.slide(p3(from), p3(mv), r, step))
    }
    #[func]
    fn floor(&self, p: Vector3) -> f32 {
        self.k.floor(p3(p), STEP)
    }
    /// The same for whoever steps up further, one that falls fast.
    #[func]
    fn floor_under(&self, p: Vector3, step: f32) -> f32 {
        self.k.floor(p3(p), step)
    }
    #[func]
    fn head(&self, p: Vector3) -> f32 {
        self.k.head(p3(p))
    }
    #[func]
    fn reach(&self, from: Vector3, way: Vector3, far: f32) -> f32 {
        self.k.reach(p3(from), p3(way), far)
    }
    #[func]
    fn sees(&self, a: Vector3, b: Vector3) -> bool {
        self.k.sees(p3(a), p3(b))
    }
    /// How high ledge or stair are there.
    #[func]
    fn height(&self, p: Vector2) -> f32 {
        self.k.height([p.x, p.y])
    }
    #[func]
    fn way(&mut self, from: Vector2, to: Vector2) -> Vector2 {
        let p = self.k.way([from.x, from.y], [to.x, to.y]);
        Vector2::new(p[0], p[1])
    }
    #[func]
    fn gone(&mut self, from: Vector2, to: Vector2) -> f32 {
        self.k.gone([from.x, from.y], [to.x, to.y])
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// A keep from a few rows in its north west corner. x of tile c: from -36 + 2c.
    fn keep(rows: &[&str], blocks: &[f32]) -> Keep {
        let mut k = Keep::default();
        k.lay(&rows.iter().map(|r| r.as_bytes().to_vec()).collect::<Vec<_>>(), blocks, 6.0);
        k
    }
    const ROOM: [&str; 9] = [
        "##########",
        "#........#",
        "#........#",
        "#........#",
        "#........D",
        "#........D",
        "#........#",
        "#........#",
        "##########",
    ];
    fn mid(c: i32, r: i32) -> P2 {
        [low(c) + 1.0, low(r) + 1.0]
    }
    fn walk(k: &Keep, from: P2, way: P2, v: f32, fps: f32, sec: f32) -> P2 {
        let mut p = [from[0], 0.0, from[1]];
        let l = long(way);
        for _ in 0..(sec * fps) as i32 {
            p = k.slide(p, [way[0] / l * v / fps, 0.0, way[1] / l * v / fps], 0.3, STEP);
        }
        [p[0], p[2]]
    }
    fn solid(k: &Keep, p: P2) -> f32 {
        k.near(p, 0.0, STEP, 1.0).0
    }

    #[test]
    fn walls_hold_at_any_speed() {
        let k = keep(
            &[
                "#########",
                "#.......#",
                "#.......#",
                "#.......#",
                "#.......#",
                "#.......#",
                "#.......#",
                "#.......#",
                "#########",
            ],
            &[],
        );
        let mut seed = 7u32;
        let mut next = move || {
            seed ^= seed << 13;
            seed ^= seed >> 17;
            seed ^= seed << 5;
            (seed >> 8) as f32 / 16_777_216.0
        };
        for i in 0..600 {
            let a = i as f32 * 0.0611;
            let fps = [10.0, 20.0, 30.0, 60.0, 144.0, 500.0][i % 6];
            let v = [5.0, 14.0, 60.0][i % 3];
            let mut p = [mid(4, 4)[0] + next() * 8.0 - 4.0, 0.0, mid(4, 4)[1] + next() * 8.0 - 4.0];
            for _ in 0..(fps * 0.5) as i32 + 1 {
                p = k.slide(p, [a.cos() * v / fps, 0.0, a.sin() * v / fps], 0.3, STEP);
                assert!(
                    p[0] > low(1) + 0.29 && p[0] < low(8) - 0.29 && p[2] > low(1) + 0.29 && p[2] < low(8) - 0.29,
                    "through: {p:?} at {a} {v} {fps}"
                );
            }
        }
        // and one move of 30 m
        let p = k.slide([mid(4, 4)[0], 0.0, mid(4, 4)[1]], [30.0, 0.0, 1.0], 0.3, STEP);
        assert!((p[0] - (low(8) - 0.3)).abs() < 0.01, "{p:?}");
    }
    #[test]
    fn slides_round_corners_and_through_doors() {
        let k = keep(&ROOM, &[]);
        // along a wall, pressing into it: no seam between tiles catches
        let a = mid(1, 1);
        let p = walk(&k, a, [1.0, -0.6], 6.0, 60.0, 1.5);
        assert!(p[0] > a[0] + 6.0 && (p[1] - (low(1) + 0.3)).abs() < 0.01, "{p:?}");
        // into a corner and out of it again
        let c = walk(&k, a, [-1.0, -1.0], 8.0, 60.0, 1.0);
        assert!(solid(&k, c) > 0.29);
        let o = walk(&k, c, [1.0, 1.0], 6.0, 60.0, 0.5);
        assert!(long([o[0] - c[0], o[1] - c[1]]) > 2.9, "{o:?}");
        // a door two tiles wide
        let p = walk(&k, mid(7, 4), [1.0, 0.0], 8.0, 60.0, 1.0);
        assert!(p[0] > low(10) + 1.0, "{p:?}");
        // and clipping its post one slides in
        let p = walk(&k, [mid(7, 4)[0], low(4) + 0.1], [1.0, 0.0], 8.0, 60.0, 1.0);
        assert!(p[0] > low(10) + 1.0, "{p:?}");
        // round a free corner
        let k = keep(&["", "", "  ...", "  .#.", "  ..."], &[]);
        let p = walk(&k, [low(2) + 0.5, low(3) - 0.1], [1.0, -0.02], 6.0, 60.0, 1.2);
        assert!(p[0] > low(5), "{p:?}");
    }
    #[test]
    fn blocks_hold_until_opened() {
        let veil = [5.0, mid(5, 4)[0], mid(5, 4)[1], 0.12, 7.0, 0.0, 0.0, 5.0];
        let mut k = keep(&ROOM, &veil);
        for fps in [10.0, 60.0] {
            let p = walk(&k, mid(2, 4), [1.0, 0.1], 60.0, fps, 0.3);
            assert!(p[0] < mid(5, 4)[0] - 0.4, "{p:?}");
        }
        assert!(!k.sees([mid(2, 4)[0], 1.6, mid(2, 4)[1]], [mid(7, 4)[0], 1.6, mid(7, 4)[1]]));
        assert_eq!(k.way(mid(2, 4), mid(7, 4)), mid(2, 4));
        assert!(k.gone(mid(2, 4), mid(7, 4)).is_infinite());
        k.set_block(5, false);
        let p = walk(&k, mid(2, 4), [1.0, 0.0], 10.0, 60.0, 1.0);
        assert!(p[0] > mid(5, 4)[0] + 1.0);
        assert!(k.sees([mid(2, 4)[0], 1.6, mid(2, 4)[1]], [mid(7, 4)[0], 1.6, mid(7, 4)[1]]));
        assert_eq!(k.way(mid(2, 4), mid(7, 4)), mid(7, 4));
        k.set_block(5, true);
        k.move_block(5, mid(8, 4)[0], mid(8, 4)[1], 0);
        assert_eq!(k.way(mid(2, 4), mid(7, 4)), mid(7, 4));
    }
    #[test]
    fn a_grid_made_again_round_a_block_is_the_grid() {
        let mut k = keep(
            &ROOM,
            &[
                5.0,
                mid(5, 4)[0],
                mid(5, 4)[1],
                0.12,
                7.0,
                0.0,
                0.0,
                5.0,
                6.0,
                mid(3, 3)[0],
                mid(3, 3)[1],
                1.15,
                0.55,
                0.0,
                0.0,
                2.0,
            ],
        );
        k.grid();
        for (id, on) in [(5, false), (6, false), (5, true), (6, true)] {
            k.set_block(id, on);
            k.grid();
            let (c, s) = (k.cells.clone(), k.steps.clone());
            k.cells.clear();
            k.grid();
            assert!(c == k.cells && s == k.steps, "block {id} {on}");
        }
        k.move_block(6, mid(7, 6)[0] + 0.3, mid(7, 6)[1], 1);
        k.grid();
        let (c, s) = (k.cells.clone(), k.steps.clone());
        k.cells.clear();
        k.grid();
        assert!(c == k.cells && s == k.steps, "moved");
    }
    #[test]
    fn whoever_is_inside_is_let_out() {
        let k = keep(&ROOM, &[1.0, mid(4, 4)[0], mid(4, 4)[1], 2.0, 2.0, 0.0, 0.0, 3.0]);
        for p in [mid(4, 4), [mid(4, 4)[0] + 1.7, mid(4, 4)[1]], mid(0, 3), [low(0) + 1.99, low(2)]] {
            let q = k.slide([p[0], 0.0, p[1]], [0.0; 3], 0.3, STEP);
            assert!(solid(&k, [q[0], q[2]]) >= 0.29, "{p:?} -> {q:?}");
            assert!(long([q[0] - p[0], q[2] - p[1]]) < 4.0);
        }
    }
    #[test]
    fn ways_go_round_and_keep_their_distance() {
        let mut k = keep(
            &[
                "#############",
                "#.....#.....#",
                "#.....#.....#",
                "#.....#.....#",
                "#.....#.....#",
                "#.....#.....#",
                "#.....#.....#",
                "#...........#",
                "#...........#",
                "#############",
            ],
            &[],
        );
        let (from, to) = (mid(3, 2), mid(9, 2));
        let mut p = from;
        let mut walked = 0.0;
        let mut least = 9.0f32;
        let mut low_ = from[1];
        let want = k.gone(from, to);
        for _ in 0..1000 {
            let w = k.way(p, to);
            assert!(w != p || p == to, "stands at {p:?}");
            let d = [w[0] - p[0], w[1] - p[1]];
            let l = long(d);
            let s = l.min(0.2);
            p = [p[0] + d[0] / l.max(1e-6) * s, p[1] + d[1] / l.max(1e-6) * s];
            walked += s;
            least = least.min(solid(&k, p));
            low_ = low_.max(p[1]);
            if p == to || long([p[0] - to[0], p[1] - to[1]]) < 0.05 {
                break;
            }
        }
        assert!(long([p[0] - to[0], p[1] - to[1]]) < 0.05, "ends at {p:?}");
        assert!(least >= 0.39, "cut a corner: {least}");
        assert!(low_ > low(7), "round the end of the wall");
        // the shortest way round the end of a wall at (-24..-22, -34..-22), 0.4 m out
        let c = [[low(6) - 0.4, low(7) + 0.4], [low(7) + 0.4, low(7) + 0.4]];
        let best = long([c[0][0] - from[0], c[0][1] - from[1]])
            + (c[1][0] - c[0][0])
            + long([to[0] - c[1][0], to[1] - c[1][1]]);
        assert!(walked < best * 1.08 && walked > best * 0.98, "walked {walked}, best {best}");
        assert!(want < best * 1.15 && want > best * 0.98, "gone {want}, best {best}");
    }
    #[test]
    fn floors_ledges_stairs_roofs() {
        let k = keep(&["#######", "#,,,,,#", "#//===#", "#.....#", "#######"], &[]);
        assert_eq!(k.floor([mid(3, 2)[0], 2.4, mid(3, 2)[1]], STEP), LEDGE);
        assert_eq!(k.floor([mid(3, 2)[0], 0.0, mid(3, 2)[1]], STEP), 0.0);
        assert_eq!(k.floor([mid(3, 3)[0], 0.0, mid(3, 3)[1]], STEP), 0.0);
        let h: Vec<f32> = (0..=8).map(|i| k.height([low(1) + i as f32 * 0.5, mid(1, 2)[1]])).collect();
        assert!(h[0] < 0.01 && h.windows(2).take(7).all(|w| w[1] > w[0]) && (h[7] - 2.1).abs() < 0.01, "{h:?}");
        // up the stair onto the ledge, and not onto it from the side
        let mut p = [low(1) + 0.4, 0.0, mid(1, 2)[1]];
        for _ in 0..120 {
            p = k.slide(p, [0.1, 0.0, 0.0], 0.3, STEP);
            p[1] = k.floor(p, STEP);
        }
        assert!(p[1] == LEDGE && p[0] > mid(4, 2)[0], "{p:?}");
        let p = walk(&k, mid(4, 3), [0.0, -1.0], 8.0, 60.0, 1.0);
        assert!(p[1] > low(3) + 0.29, "{p:?}");
        // walls are stood on from above, roofs too, and under a roof the head hits it
        assert_eq!(k.floor([mid(0, 1)[0], 6.0, mid(0, 1)[1]], STEP), 6.0);
        assert_eq!(k.floor([mid(3, 1)[0], 7.0, mid(3, 1)[1]], STEP), 6.0);
        assert_eq!(k.floor([mid(3, 1)[0], 3.0, mid(3, 1)[1]], STEP), 0.0);
        assert_eq!(k.head([mid(3, 1)[0], 0.0, mid(3, 1)[1]]), 5.5);
        assert!(k.head([mid(3, 3)[0], 0.0, mid(3, 3)[1]]).is_infinite());
        assert!(!k.sees([mid(3, 1)[0], 1.6, mid(3, 1)[1]], [mid(3, 1)[0], 8.0, mid(3, 1)[1]]));
    }
}
