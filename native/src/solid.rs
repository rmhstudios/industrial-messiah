//! Buildings are solid where their models are. `Shape` is a model cut into columns of 12.5 cm, each with the spans of height that are solid in it,
//! `Space` is where every building stands, and what a body or the camera asks of all of them together. Which parts of a model count:
//! scripts/client/solid.gd. Nothing up to `NativeSolid` knows the engine.
use rustc_hash::FxHashMap;
use std::sync::Arc;

type P2 = [f32; 2];
type P3 = [f32; 3];
const CELL: f32 = 0.125;
const PER: i32 = 16; // cells along a tile of 2 m
const WIDE: f32 = 0.30;
const TALL: f32 = 1.7;
const STEP: f32 = 0.55; // a body: its radius, its height, and what it steps up on
const NEAR: f32 = 0.28; // from here on something is in the way. Pushed out one is up to 2 cm less than `WIDE` away from an edge
const FEET: f32 = 0.15;
const HEAD: f32 = 0.2; // what of a body stands on something, and what of it hits a beam
const DEEP: f32 = -2.0; // what stands on the ground goes on below it, where the land falls away
const HAIR: f32 = 0.001;
const PAD: usize = 8; // cells around the tiles: a wall that hangs over them still closes what is behind it
const BIGGEST: usize = 16; // tiles
const FAR: f32 = 1e5;

fn cell(v: f32) -> i32 {
    (v / CELL).floor() as i32
}
/// The way from what is covered in a cell to a point, both seen from the corner of the cell. 0, 0 inside.
fn gap(x: f32, z: f32, r: &Area) -> P2 {
    let v = [x - x.max(r[0]).min(r[1]), z - z.max(r[2]).min(r[3])];
    let (p, q) = (x + z, x - z);
    let (a, b) = (p - p.max(r[4]).min(r[5]), q - q.max(r[6]).min(r[7]));
    let (a, b) = if a.abs() > b.abs() { (a * 0.5, a * 0.5) } else { (b * 0.5, -b * 0.5) };
    if a * a + b * b > v[0] * v[0] + v[1] * v[1] {
        [a, b]
    } else {
        v
    }
}
fn long(v: P2) -> f32 {
    v[0].hypot(v[1])
}
/// What of a column is solid between two heights, and how much of the cell it covers: from and to along x, z, x + z and x - z, 255 is all the way.
/// So a wall stands where it does in the model, and one that is askew has no steps.
#[derive(Clone, Copy)]
struct Span {
    lo: f32,
    hi: f32,
    b: Part,
}
type Part = [u8; 8];
type Area = [f32; 8]; // the same in metres, turned as it stands
const ALL: Part = [0, 255, 0, 255, 0, 255, 0, 255];
fn both(a: Part, b: Part) -> Part {
    std::array::from_fn(|i| if i & 1 > 0 { a[i].max(b[i]) } else { a[i].min(b[i]) })
}
fn sane(v: &[f32]) -> bool {
    v.iter().all(|v| v.abs() < FAR)
}

// ---------------------------------------------------------------- a model becomes columns

/// A square of `n` cells, and the spans of each from low to high.
struct Shape {
    n: usize,
    at: Vec<u32>,
    spans: Vec<Span>,
}
impl Shape {
    fn column(&self, k: usize) -> &[Span] {
        &self.spans[self.at[k] as usize..self.at[k + 1] as usize]
    }
    fn count(&self) -> usize {
        (0..self.n * self.n).filter(|&k| self.at[k] < self.at[k + 1]).count()
    }
    /// Three points a triangle, clockwise from outside, middle of the square at 0, 0. None where nothing is solid.
    fn new(tiles: usize, tris: &[P3]) -> Option<Shape> {
        if tiles == 0 || tiles > BIGGEST {
            return None;
        }
        let s = Shape::raw(tiles * PER as usize + 2 * PAD, tris);
        if s.spans.is_empty() {
            return None;
        }
        let s = s.filled();
        (!s.spans.is_empty()).then_some(s)
    }
    fn raw(n: usize, tris: &[P3]) -> Shape {
        let half = n as f32 * CELL * 0.5;
        let mut all: Vec<(u32, Span)> = Vec::with_capacity(tris.len());
        for t in tris.as_chunks::<3>().0 {
            if !t.iter().flatten().all(|v| v.is_finite()) || t.iter().all(|p| p[1] <= HAIR) {
                continue;
            }
            let (u, v) = (
                [t[2][0] - t[0][0], t[2][1] - t[0][1], t[2][2] - t[0][2]],
                [t[1][0] - t[0][0], t[1][1] - t[0][1], t[1][2] - t[0][2]],
            );
            let out = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
            let long = (out[0] * out[0] + out[1] * out[1] + out[2] * out[2]).sqrt();
            let out = if long > 0.0 && long.is_finite() { [out[0] / long, 0.0, out[2] / long] } else { [0.0; 3] };
            let p = Poly {
                n: 3,
                v: [
                    [t[0][0] + half, t[0][1], t[0][2] + half],
                    [t[1][0] + half, t[1][1], t[1][2] + half],
                    [t[2][0] + half, t[2][1], t[2][2] + half],
                    [0.0; 3],
                    [0.0; 3],
                    [0.0; 3],
                    [0.0; 3],
                ],
            };
            let Some(xs) = p.cells(0, out[0], n) else { continue };
            for x in xs.0..=xs.1 {
                let q = p.within(0, x);
                if q.n == 0 {
                    continue;
                }
                let Some(zs) = q.cells(2, out[2], n) else { continue };
                for z in zs.0..=zs.1 {
                    let r = q.within(2, z);
                    if r.n == 0 {
                        continue;
                    }
                    let y = r.reach(1);
                    if y[1] <= HAIR {
                        continue;
                    }
                    let mut m = [f32::MAX, f32::MIN, f32::MAX, f32::MIN, f32::MAX, f32::MIN, f32::MAX, f32::MIN];
                    for p in &r.v[..r.n] {
                        let (a, b) =
                            ((p[0] / CELL - x as f32).clamp(0.0, 1.0), (p[2] / CELL - z as f32).clamp(0.0, 1.0));
                        for (k, v) in [a, b, (a + b) * 0.5, (a - b + 1.0) * 0.5].into_iter().enumerate() {
                            m[k * 2] = m[k * 2].min(v);
                            m[k * 2 + 1] = m[k * 2 + 1].max(v);
                        }
                    }
                    let b = std::array::from_fn(|i| (m[i] * 255.0 + if i & 1 > 0 { 0.98 } else { 0.02 }) as u8);
                    all.push(((z * n + x) as u32, Span { lo: y[0].clamp(0.0, 1e4), hi: y[1].min(1e4), b }));
                }
            }
        }
        // sorted by column, then what is less than a cell apart becomes one
        let mut at = vec![0u32; n * n + 1];
        for a in &all {
            at[a.0 as usize + 1] += 1;
        }
        for k in 0..n * n {
            at[k + 1] += at[k];
        }
        let mut put = at.clone();
        let mut by = vec![Span { lo: 0.0, hi: 0.0, b: ALL }; all.len()];
        for (k, s) in &all {
            let p = &mut put[*k as usize];
            by[*p as usize] = *s;
            *p += 1;
        }
        let mut spans: Vec<Span> = Vec::with_capacity(n * n * 2);
        let mut to = Vec::with_capacity(n * n + 1);
        for k in 0..n * n {
            let first = spans.len();
            to.push(first as u32);
            let c = &mut by[at[k] as usize..at[k + 1] as usize];
            c.sort_unstable_by(|a, b| a.lo.total_cmp(&b.lo));
            for s in c {
                if spans.len() > first {
                    let l = spans.last_mut().unwrap();
                    if s.lo - l.hi < CELL {
                        l.hi = l.hi.max(s.hi);
                        l.b = both(l.b, s.b);
                        continue;
                    }
                }
                spans.push(*s);
            }
        }
        to.push(spans.len() as u32);
        Shape { n, at: to, spans }
    }
    /// What no body can get to becomes solid, and the margin goes. Bodies fly in from all sides and from above. In a column they are free in some
    /// stretches of height, a stretch leads to those beside it that it overlaps, and what is not in reach of any body closes.
    fn filled(&self) -> Shape {
        let n = self.n as i32;
        let inside = |x: i32, z: i32| x >= 0 && z >= 0 && x < n && z < n;
        let id = |x: i32, z: i32| (z * n + x) as usize;
        let mut free: Vec<[f32; 2]> = Vec::with_capacity((n * n) as usize * 2);
        let mut from = Vec::with_capacity((n * n) as usize + 1);
        let mut hit: Vec<[f32; 2]> = vec![];
        for z in 0..n {
            for x in 0..n {
                from.push(free.len());
                hit.clear();
                for j in -2..=2i32 {
                    for i in -2..=2i32 {
                        if i.abs() + j.abs() < 4 && inside(x + i, z + j) {
                            for s in self.column(id(x + i, z + j)) {
                                // the four corners are more than 25 cm away
                                match hit.last_mut() {
                                    Some(l) if s.lo - TALL <= l[1] && s.lo - TALL >= l[0] => l[1] = l[1].max(s.hi),
                                    _ => hit.push([s.lo - TALL, s.hi]),
                                }
                            }
                        }
                    }
                }
                hit.sort_unstable_by(|a, b| a[0].total_cmp(&b[0]));
                let mut y = 0f32;
                for h in &hit {
                    if h[0] > y + 0.01 {
                        free.push([y, h[0]]);
                    }
                    y = h[1].max(y);
                }
                free.push([y, f32::INFINITY]);
            }
        }
        from.push(free.len());
        let mut seen = vec![false; free.len()];
        let mut todo = vec![];
        for z in 0..n {
            for x in 0..n {
                let (a, b) = (from[id(x, z)], from[id(x, z) + 1]);
                for k in if x == 0 || z == 0 || x == n - 1 || z == n - 1 { a } else { b - 1 }..b {
                    seen[k] = true;
                    todo.push((x, z, k));
                }
            }
        }
        while let Some((x, z, k)) = todo.pop() {
            for (i, j) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                let (x, z) = (x + i, z + j);
                if !inside(x, z) {
                    continue;
                }
                for o in from[id(x, z)]..from[id(x, z) + 1] {
                    if !seen[o] && free[k][0].max(free[o][0]) + 0.01 < free[k][1].min(free[o][1]) {
                        seen[o] = true;
                        todo.push((x, z, o));
                    }
                }
            }
        }
        // open: the gap under this span. low: how far down a body gets from above
        let mut open = vec![false; self.spans.len()];
        let mut low = vec![f32::INFINITY; (n * n) as usize];
        for z in 0..n {
            for x in 0..n {
                for k in from[id(x, z)]..from[id(x, z) + 1] {
                    if !seen[k] {
                        continue;
                    }
                    let f = [free[k][0], free[k][1] + TALL];
                    for j in -2..=2i32 {
                        for i in -2..=2i32 {
                            if !inside(x + i, z + j) {
                                continue;
                            }
                            let c = id(x + i, z + j);
                            let mut y = 0f32;
                            for (s, o) in self.column(c).iter().zip(&mut open[self.at[c] as usize..]) {
                                if i.abs() + j.abs() < 4 && y.max(f[0]) + HAIR < s.lo.min(f[1]) {
                                    *o = true;
                                }
                                y = s.hi;
                            }
                            if f[1] > y + HAIR {
                                low[c] = low[c].min(f[0].max(y));
                            }
                        }
                    }
                }
            }
        }
        let m = self.n - 2 * PAD;
        let mut out = Shape { n: m, at: vec![0], spans: vec![] };
        for z in 0..m {
            for x in 0..m {
                let c = (z + PAD) * self.n + x + PAD;
                let first = out.spans.len();
                let mut y = 0.0;
                for (k, s) in self.column(c).iter().enumerate() {
                    let shut = !open[self.at[c] as usize + k] || s.lo < CELL;
                    if k > 0 && shut {
                        let l = out.spans.last_mut().unwrap();
                        l.hi = s.hi;
                        l.b = both(l.b, s.b);
                    } else {
                        out.spans.push(Span { lo: if shut { DEEP } else { s.lo }, ..*s });
                    }
                    y = s.hi;
                }
                if low[c].is_finite() && low[c] - y > CELL {
                    if out.spans.len() > first {
                        let l = out.spans.last_mut().unwrap();
                        l.hi = low[c];
                        l.b = ALL;
                    } else {
                        out.spans.push(Span { lo: DEEP, hi: low[c], b: ALL });
                    }
                }
                out.at.push(out.spans.len() as u32);
            }
        }
        out
    }
}
/// A piece of a triangle over the ground.
#[derive(Clone, Copy)]
struct Poly {
    n: usize,
    v: [P3; 7],
}
impl Poly {
    fn reach(&self, a: usize) -> [f32; 2] {
        self.v[..self.n].iter().fold([f32::MAX, f32::MIN], |m, p| [m[0].min(p[a]), m[1].max(p[a])])
    }
    /// Which cells it is in along x or z. One that ends on a line between two does not count as in the next, and what lies all along
    /// such a line belongs to the side it is the outside of.
    fn cells(&self, a: usize, out: f32, n: usize) -> Option<(usize, usize)> {
        const E: f32 = 0.01;
        let r = self.reach(a);
        let (i, j) = if r[1] - r[0] < 2.0 * E {
            let m = (r[0] + r[1]) * 0.5 - out * E;
            (m, m)
        } else {
            (r[0] + E, r[1] - E)
        };
        let (i, j) = ((i / CELL).floor(), (j / CELL).floor());
        if j < 0.0 || i >= n as f32 {
            return None;
        }
        Some((i.max(0.0) as usize, (j as usize).min(n - 1)))
    }
    /// What of it is over that row of cells.
    fn within(&self, a: usize, c: usize) -> Poly {
        let r = self.reach(a);
        let (lo, hi) = (c as f32 * CELL, (c + 1) as f32 * CELL);
        let mut p = *self;
        if r[0] < lo - 0.0101 {
            p = p.cut(a, lo, 1.0);
        }
        if r[1] > hi + 0.0101 {
            p = p.cut(a, hi, -1.0);
        }
        p
    }
    fn cut(&self, a: usize, at: f32, side: f32) -> Poly {
        let mut o = Poly { n: 0, v: [[0.0; 3]; 7] };
        for i in 0..self.n {
            let (p, q) = (self.v[i], self.v[(i + 1) % self.n]);
            let (d, e) = ((p[a] - at) * side, (q[a] - at) * side);
            if d >= 0.0 && o.n < 7 {
                o.v[o.n] = p;
                o.n += 1;
            }
            if (d >= 0.0) != (e >= 0.0) && o.n < 7 {
                let t = d / (d - e);
                o.v[o.n] = [p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t];
                o.v[o.n][a] = at;
                o.n += 1;
            }
        }
        o
    }
}

// ---------------------------------------------------------------- where they stand

/// `k`: the column in the model of the cell at the world's 0, 0, and how much further one cell along x and along z is in it. `y`: how high the
/// model's ground is in its middle, and how much it rises for a metre along x and along z. `x`, `z`: where those of the model go.
struct Stand {
    shape: Arc<Shape>,
    under: bool,
    tile: [i32; 2],
    k: [i32; 3],
    x: P2,
    z: P2,
    y: [f32; 3],
    mid: P2,
}
impl Stand {
    fn column(&self, x: i32, z: i32) -> &[Span] {
        self.shape
            .column((self.k[0] + (x - self.tile[0] * PER) * self.k[1] + (z - self.tile[1] * PER) * self.k[2]) as usize)
    }
    /// What of a cell is covered, as it stands in the world.
    fn part(&self, b: Part) -> Area {
        if b == ALL {
            return [0.0, CELL, 0.0, CELL, 0.0, 2.0 * CELL, -CELL, CELL];
        }
        let v = b.map(|v| (v as f32 / 255.0 - 0.5) * CELL);
        let along = |x: f32, z: f32| {
            let (k, s, w) = if x == 0.0 {
                (2, z, 1.0)
            } else if z == 0.0 {
                (0, x, 1.0)
            } else if x == z {
                (4, x, 2.0)
            } else {
                (6, x, 2.0)
            };
            let (a, b) = (v[k] * s * w, v[k + 1] * s * w);
            (a.min(b), a.max(b))
        };
        let (x, z) = (self.x, self.z);
        let h = CELL * 0.5;
        let (a, b, c, d) =
            (along(x[0], z[0]), along(x[1], z[1]), along(x[0] + x[1], z[0] + z[1]), along(x[0] - x[1], z[0] - z[1]));
        [a.0 + h, a.1 + h, b.0 + h, b.1 + h, c.0 + CELL, c.1 + CELL, d.0, d.1]
    }
    fn up(&self, p: P2) -> f32 {
        self.y[0] + (p[0] - self.mid[0]) * self.y[1] + (p[1] - self.mid[1]) * self.y[2]
    }
    fn tiles(&self) -> impl Iterator<Item = (i32, i32)> {
        let (n, t) = (self.shape.n as i32 / PER, self.tile);
        (0..n * n).map(move |i| (t[0] + i % n, t[1] + i / n))
    }
}
#[derive(Default)]
struct Space {
    shapes: FxHashMap<String, Arc<Shape>>,
    all: FxHashMap<i64, Stand>,
    tiles: FxHashMap<(i32, i32), i64>,
}

const REACH: i32 = 5;
const ROW: usize = 11; // cells looked at around a body: far enough for `RING` around it
type Edge = (i32, i32, Area); // the cell and what of it is covered
/// The cells around a body that are in its way, one bit each. `o`: where the first one is. `edge`: what is solid in the outer ones.
struct Around {
    o: P2,
    rows: [u16; ROW],
    edge: [Edge; ROW * ROW],
    n: usize,
    top: f32,
}
/// Distances are averaged over a ring of this radius. A wall is the same with it, the teeth of a slanting one are gone.
const RING: f32 = 0.125;
const S: f32 = std::f32::consts::FRAC_1_SQRT_2;
const DIRS: [P2; 8] = [[1.0, 0.0], [S, S], [0.0, 1.0], [-S, S], [-1.0, 0.0], [-S, -S], [0.0, -1.0], [S, -S]];
impl Around {
    /// How far a point is from what is in the way, less than 0 inside, and the way out.
    fn far(&self, p: P2) -> (f32, P2) {
        self.off(p, &self.edge[..self.n])
    }
    fn off(&self, p: P2, edge: &[Edge]) -> (f32, P2) {
        let (x, z) = (p[0] - self.o[0], p[1] - self.o[1]);
        let (i, j) = (cell(x), cell(z));
        let r = 0..ROW as i32;
        let full = |i: i32, j: i32| r.contains(&i) && r.contains(&j) && self.rows[j as usize] >> i & 1 > 0;
        let nearest = |m: (f32, P2), c: &Edge| {
            let v = gap(x - c.0 as f32 * CELL, z - c.1 as f32 * CELL, &c.2);
            let d = v[0] * v[0] + v[1] * v[1];
            if d < m.0 {
                (d, v)
            } else {
                m
            }
        };
        let way = |m: (f32, P2), k: f32| {
            let d = m.0.sqrt();
            (d * k, if d > 1e-6 { [m.1[0] / d * k, m.1[1] / d * k] } else { [0.0, 0.0] })
        };
        let m = edge.iter().fold((0.36, [0.0, 0.0]), nearest);
        let own = edge.iter().find(|c| c.0 == i && c.1 == j);
        if m.0 > 0.0 && (own.is_some() || !full(i, j)) {
            return way(m, 1.0);
        }
        let mut m = (0.36, [0.0, 0.0]);
        for b in 0..ROW as i32 {
            for a in 0..ROW as i32 {
                if !full(a, b) {
                    m = nearest(m, &(a, b, [0.0, CELL, 0.0, CELL, 0.0, 2.0 * CELL, -CELL, CELL]));
                }
            }
        }
        if let Some((_, _, c)) = own {
            let (x, z) = (x - i as f32 * CELL, z - j as f32 * CELL);
            for (d, o, w) in [
                (x - c[0], (i - 1, j), [1.0, 0.0]),
                (c[1] - x, (i + 1, j), [-1.0, 0.0]),
                (z - c[2], (i, j - 1), [0.0, 1.0]),
                (c[3] - z, (i, j + 1), [0.0, -1.0]),
            ] {
                if d * d < m.0 && !full(o.0, o.1) {
                    m = (d * d, [w[0] * d, w[1] * d]);
                }
            }
        }
        way(m, -1.0)
    }
    /// The middle of a cell that is in the way.
    fn inside(&self, p: P2) -> bool {
        let (i, j) = (cell(p[0] - self.o[0]), cell(p[1] - self.o[1]));
        (0..ROW as i32).contains(&i) && (0..ROW as i32).contains(&j) && self.rows[j as usize] >> i & 1 > 0
    }
    /// How much too near a body is, and the way out.
    fn push(&self, p: P2) -> Option<P2> {
        if self.n == 0 {
            return None;
        }
        let c = self.far(p);
        if c.0 >= WIDE + RING {
            return None;
        }
        let mut some = [(0, 0, [0.0; 8]); ROW * ROW];
        let mut n = 0;
        for e in &self.edge[..self.n] {
            if long(gap(p[0] - self.o[0] - e.0 as f32 * CELL, p[1] - self.o[1] - e.1 as f32 * CELL, &e.2))
                < c.0.max(0.0) + 2.0 * RING + HAIR
            {
                some[n] = *e;
                n += 1;
            }
        } // no other can be the nearest from the ring
        let (mut d, mut g) = (c.0 * 0.2, [c.1[0] * 0.2, c.1[1] * 0.2]);
        for w in DIRS {
            let f = self.off([p[0] + w[0] * RING, p[1] + w[1] * RING], &some[..n]);
            d += f.0 * 0.1;
            g = [g[0] + f.1[0] * 0.1, g[1] + f.1[1] * 0.1];
        }
        let mut l = g[0].hypot(g[1]);
        if l < 0.6 {
            (d, g) = c;
            l = g[0].hypot(g[1]);
        } // walls on both sides: the ring would make it narrower than it is
        if d >= WIDE || l < 0.1 {
            return None;
        }
        let k = ((WIDE - d) / l).min(0.1) / l;
        Some([g[0] * k, g[1] * k])
    }
}
impl Space {
    fn shape(&mut self, name: &str, tiles: usize, tris: &[P3]) -> i64 {
        let Some(s) = Shape::new(tiles, tris) else {
            self.shapes.remove(name);
            return 0;
        };
        let n = s.count();
        self.shapes.insert(name.to_string(), Arc::new(s));
        n as i64
    }
    /// Several at once, on all cores: the squares of a fortress.
    fn shapes(&mut self, all: &[(String, Vec<P3>)], tiles: usize) -> Vec<i64> {
        use rayon::prelude::*;
        let made: Vec<Option<Shape>> = all.par_iter().map(|(_, t)| Shape::new(tiles, t)).collect();
        all.iter()
            .zip(made)
            .map(|((name, _), s)| match s {
                Some(s) => {
                    let n = s.count() as i64;
                    self.shapes.insert(name.clone(), Arc::new(s));
                    n
                }
                None => {
                    self.shapes.remove(name);
                    0
                }
            })
            .collect()
    }
    /// xf: where the model's x, y and z go, and its middle. Whoever has one of the tiles already is gone: the game put this one there since.
    fn put(&mut self, id: i64, name: &str, tile: [i32; 2], tiles: usize, xf: [P3; 4]) -> bool {
        self.stand(id, name, tile, tiles, xf, false)
    }
    /// The same for what is wider than a building and no building: a fortress. It takes only the free tiles it has something on and drops nobody, and whoever
    /// is put there later takes the tile from it.
    fn lay(&mut self, id: i64, name: &str, tile: [i32; 2], tiles: usize, xf: [P3; 4]) -> bool {
        self.stand(id, name, tile, tiles, xf, true)
    }
    fn stand(&mut self, id: i64, name: &str, tile: [i32; 2], tiles: usize, xf: [P3; 4], under: bool) -> bool {
        self.drop_it(id);
        let Some(shape) = self.shapes.get(name) else { return false };
        let n = shape.n as i32;
        if n != tiles as i32 * PER || tile.iter().any(|t| t.unsigned_abs() > 100_000) || !xf.iter().all(|c| sane(c)) {
            return false;
        }
        // the model's x lies along one of the world's, the model's z along the other
        let x: [i32; 2] = if xf[0][0].abs() >= xf[0][2].abs() {
            [if xf[0][0] < 0.0 { -1 } else { 1 }, 0]
        } else {
            [0, if xf[0][2] < 0.0 { -1 } else { 1 }]
        };
        let z: [i32; 2] =
            if x[0] != 0 { [0, if xf[2][2] < 0.0 { -1 } else { 1 }] } else { [if xf[2][0] < 0.0 { -1 } else { 1 }, 0] };
        let first = |a: [i32; 2]| if a[0] + a[1] < 0 { n - 1 } else { 0 };
        let rise = |i: usize| x[i] as f32 * xf[0][1] + z[i] as f32 * xf[2][1];
        let s = Stand {
            shape: shape.clone(),
            under,
            tile,
            x: x.map(|v| v as f32),
            z: z.map(|v| v as f32),
            k: [first(x) + first(z) * n, x[0] + z[0] * n, x[1] + z[1] * n],
            y: [xf[3][1], rise(0), rise(1)],
            mid: [tile[0] as f32 * 2.0 + tiles as f32, tile[1] as f32 * 2.0 + tiles as f32],
        };
        for t in s.tiles() {
            let o = self.tiles.get(&t).copied();
            let theirs = o.is_some_and(|o| !self.all[&o].under);
            if under {
                if theirs || !(0..PER * PER).any(|k| !s.column(t.0 * PER + k % PER, t.1 * PER + k / PER).is_empty()) {
                    continue;
                }
            } else if let (Some(o), true) = (o, theirs) {
                self.drop_it(o);
            }
            self.tiles.insert(t, id);
        }
        self.all.insert(id, s);
        true
    }
    fn drop_it(&mut self, id: i64) {
        if let Some(s) = self.all.remove(&id) {
            for t in s.tiles() {
                if self.tiles.get(&t) == Some(&id) {
                    self.tiles.remove(&t);
                }
            }
        }
    }
    fn wipe(&mut self) {
        self.all.clear();
        self.tiles.clear();
    }
    fn at(&self, tx: i32, tz: i32) -> Option<&Stand> {
        self.all.get(self.tiles.get(&(tx, tz))?)
    }
    /// Every column up to r cells around a place that has something in it: where it is counted from the first one, whose it is, its spans, and what to add to them.
    fn each<'a>(&'a self, p: P2, r: i32, mut f: impl FnMut(i32, i32, &'a Stand, &'a [Span], f32)) {
        if self.all.is_empty() {
            return;
        }
        let (x0, z0) = (cell(p[0]) - r, cell(p[1]) - r);
        let (x1, z1) = (x0 + 2 * r, z0 + 2 * r);
        for tz in z0.div_euclid(PER)..=z1.div_euclid(PER) {
            for tx in x0.div_euclid(PER)..=x1.div_euclid(PER) {
                let Some(s) = self.at(tx, tz) else { continue };
                let up = s.up(p);
                for z in z0.max(tz * PER)..=z1.min(tz * PER + PER - 1) {
                    for x in x0.max(tx * PER)..=x1.min(tx * PER + PER - 1) {
                        let c = s.column(x, z);
                        if !c.is_empty() {
                            f(x - x0, z - z0, s, c, up);
                        }
                    }
                }
            }
        }
    }
    /// What is in the way of a body there. One that steps up on something needs room for its head up there.
    fn around(&self, p: P2, y: f32, step: f32) -> Around {
        let o = [(cell(p[0]) - REACH) as f32 * CELL, (cell(p[1]) - REACH) as f32 * CELL];
        let q = [p[0] - o[0], p[1] - o[1]];
        let mut low = [(f32::INFINITY, None::<(&Stand, Part)>); ROW * ROW];
        let mut whole = [0u16; ROW];
        let mut top = f32::NEG_INFINITY;
        let lim = y + step + HAIR;
        let mut any = false;
        self.each(p, REACH, |i, j, w, c, up| {
            for s in c {
                if s.hi + up > lim {
                    low[j as usize * ROW + i as usize] = (s.lo + up, Some((w, s.b)));
                    if s.b == ALL {
                        whole[j as usize] |= 1 << i;
                    }
                    any = true;
                    break;
                }
                if s.hi + up > top
                    && (i - REACH).abs() < 3
                    && (j - REACH).abs() < 3
                    && long(gap(q[0] - i as f32 * CELL, q[1] - j as f32 * CELL, &w.part(s.b))) < FEET
                {
                    top = s.hi + up;
                }
            }
        });
        let mut a = Around { o, rows: [0; ROW], edge: [(0, 0, [0.0; 8]); ROW * ROW], n: 0, top };
        if !any {
            return a;
        }
        let f = y.max(top) + TALL - HAIR;
        for j in 0..ROW {
            for i in 0..ROW {
                if low[j * ROW + i].0 < f {
                    a.rows[j] |= 1 << i;
                }
            }
            whole[j] &= a.rows[j];
        }
        for j in 0..ROW {
            let deep =
                if j == 0 || j == ROW - 1 { 0 } else { whole[j] << 1 & whole[j] >> 1 & whole[j - 1] & whole[j + 1] };
            let mut e = a.rows[j] & !deep;
            while e != 0 {
                let i = e.trailing_zeros() as usize;
                e &= e - 1;
                if let Some((w, b)) = low[j * ROW + i].1 {
                    a.edge[a.n] = (i as i32, j as i32, w.part(b));
                    a.n += 1;
                }
            }
        }
        a
    }
    fn ground(&self, p: P3, step: f32) -> (f32, bool) {
        if !sane(&p) || step.is_nan() {
            return (f32::NEG_INFINITY, false);
        }
        let q = [p[0], p[2]];
        let a = self.around(q, p[1], step);
        (a.top, a.far(q).0 < NEAR)
    }
    fn caught(&self, p: P3, step: f32) -> bool {
        if !sane(&p) || step.is_nan() {
            return false;
        }
        let q = [p[0], p[2]];
        self.around(q, p[1], step).inside(q)
    }
    /// Counts from the shoulders up: whoever has grown into something by a hair still hits it.
    fn head(&self, p: P3) -> f32 {
        if !sane(&p) {
            return f32::INFINITY;
        }
        let mut m = f32::INFINITY;
        let o = [(cell(p[0]) - 2) as f32 * CELL, (cell(p[2]) - 2) as f32 * CELL];
        self.each([p[0], p[2]], 2, |i, j, w, c, up| {
            for s in c {
                if s.lo + up > p[1] + TALL - 0.3 {
                    if s.lo + up < m
                        && long(gap(p[0] - o[0] - i as f32 * CELL, p[2] - o[1] - j as f32 * CELL, &w.part(s.b))) < HEAD
                    {
                        m = s.lo + up;
                    }
                    break;
                }
            }
        });
        m
    }
    /// The wall beside a body, no further than `far` from its middle: the way out of it and how far it is. It reaches from the knee over the hip, and
    /// is wide enough to run along: no pole. Felt with a wide ball, so that one runs along battlements and joints as along something smooth.
    fn beside(&self, p: P3, far: f32) -> Option<(P2, f32)> {
        self.felt(p, far, 0.7, 0.6, 1.2)
    }
    /// The same for hands that hold on: something as wide as a pillar will do, before the chest, or over or under a joint there.
    fn hold(&self, p: P3, far: f32) -> Option<(P2, f32)> {
        [1.0, 0.7, 1.4].iter().find_map(|y| self.felt(p, far, 0.3, y - 0.1, y + 0.1))
    }
    fn felt(&self, p: P3, far: f32, broad: f32, knee: f32, hip: f32) -> Option<(P2, f32)> {
        const BALL: f32 = 0.6;
        const SIDE: f32 = 0.4;
        const FLAT: f32 = 0.25; // metres. SIDE: how far to both sides the ball is laid on, FLAT: how much further than the nearest what counts for the width may be
        if !sane(&p) || far.is_nan() || self.all.is_empty() {
            return None;
        }
        let r = (far.clamp(0.0, 1.0) / CELL).ceil() as i32 + 2;
        let o = [(cell(p[0]) - r) as f32 * CELL, (cell(p[2]) - r) as f32 * CELL];
        let q = [p[0] - o[0], p[2] - o[1]];
        let mut l: Vec<Edge> = Vec::with_capacity(96);
        self.each([p[0], p[2]], r, |i, j, w, c, up| {
            if let Some(s) = c.iter().find(|s| s.hi + up > p[1] + hip) {
                if s.lo + up < p[1] + knee {
                    l.push((i, j, w.part(s.b)));
                }
            }
        });
        let to = |q: P2, e: &Edge| gap(q[0] - e.0 as f32 * CELL, q[1] - e.1 as f32 * CELL, &e.2);
        let near = |q: P2| {
            l.iter().map(|e| to(q, e)).fold((f32::MAX, [0.0; 2]), |m, v| {
                let d = long(v);
                if d < m.0 {
                    (d, v)
                } else {
                    m
                }
            })
        };
        let (m, v) = near(q);
        if m >= far || m < HAIR {
            return None;
        }
        let mut n = [v[0] / m, v[1] / m];
        let mut d = m;
        for _ in 0..2 {
            let c = [q[0] + n[0] * BALL, q[1] + n[1] * BALL];
            let at = |s: f32| near([c[0] - n[1] * s, c[1] + n[0] * s]).0;
            let s = ((at(SIDE) - at(-SIDE)) / (2.0 * SIDE)).clamp(-0.9, 0.9);
            let k = (1.0 - s * s).sqrt();
            d = at(0.0) - BALL;
            n = [n[0] * k - n[1] * s, n[1] * k + n[0] * s];
        }
        let (a, b) = l.iter().map(|e| to(q, e)).filter(|v| v[0] * n[0] + v[1] * n[1] < m + FLAT).fold(
            (f32::MAX, f32::MIN),
            |(a, b), v| {
                let t = v[1] * n[0] - v[0] * n[1];
                (a.min(t), b.max(t))
            },
        );
        (b - a >= broad).then_some((n, d))
    }
    /// Where a body comes to that wants to go that way.
    fn slide(&self, from: P3, mv: P2, step: f32) -> P2 {
        let start = [from[0], from[2]];
        let all = long(mv);
        if !sane(&from) || !sane(&mv) || step.is_nan() || self.all.is_empty() {
            return if sane(&mv) { [start[0] + mv[0], start[1] + mv[1]] } else { start };
        }
        let look = |p: P2| self.around(p, from[1], step);
        let n = (all / 0.1 - 0.001).ceil().clamp(1.0, 1000.0);
        let by = [mv[0] / n, mv[1] / n];
        let l = all / n;
        let (mut at, mut a) = (start, look(start));
        let mut d = a.far(at).0;
        for i in 0..n as i32 {
            // never further than the way so far and 10 cm of being pushed
            let most = l * (i + 1) as f32 + 0.1;
            let mut p = [at[0] + by[0], at[1] + by[1]];
            let mut b = look(p);
            let mut pushed = false;
            for _ in 0..4 {
                let Some(o) = b.push(p) else { break };
                pushed = true;
                p = [p[0] + o[0], p[1] + o[1]];
                let e = [p[0] - start[0], p[1] - start[1]];
                let k = most / e[0].hypot(e[1]).max(most);
                p = [start[0] + e[0] * k, start[1] + e[1] * k];
                b = look(p);
            }
            let to = |b: &Around, p: P2| {
                let e = b.far(p).0;
                (e >= (NEAR + HAIR).min(d) && !self.across(&a, at, p)).then_some(e)
            };
            if let Some(e) = to(&b, p) {
                // leaning on something without getting anywhere: stand still, do not search for a better place every time
                if pushed && d > NEAR && (p[0] - at[0]) * by[0] + (p[1] - at[1]) * by[1] <= l * l * 0.0005 {
                    break;
                }
                (at, a, d) = (p, b, e);
                continue;
            }
            let mut stays = true;
            for q in [[at[0] + by[0], at[1]], [at[0], at[1] + by[1]]] {
                if q == at {
                    continue;
                }
                let b = look(q);
                if let Some(e) = to(&b, q) {
                    (at, a, d, stays) = (q, b, e, false);
                    break;
                }
            }
            if stays {
                break;
            }
        }
        at
    }
    /// Whether the way from a to b leads through something thin.
    fn across(&self, r: &Around, a: P2, b: P2) -> bool {
        r.n > 0
            && !r.inside(a)
            && (1..5).any(|i| {
                let t = i as f32 * 0.2;
                r.inside([a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t])
            })
    }
    fn solid(&self, p: P3) -> bool {
        let (x, z) = (cell(p[0]), cell(p[2]));
        self.at(x.div_euclid(PER), z.div_euclid(PER)).is_some_and(|s| {
            let y = p[1] - s.up([p[0], p[2]]);
            s.column(x, z).iter().any(|c| c.lo < y && y < c.hi)
        })
    }
    /// Solid, and not just a pole: something beside it is solid too.
    fn wall(&self, p: P3) -> bool {
        self.solid(p)
            && [0usize, 1].iter().any(|k| {
                DIRS[*k..]
                    .iter()
                    .step_by(2)
                    .filter(|d| self.solid([p[0] + d[0] * 0.25, p[1], p[2] + d[1] * 0.25]))
                    .count()
                    > 1
            })
    }
    /// Is something broader than a pole there, or so near to it?
    fn fills(&self, p: P3, r: f32) -> bool {
        if !sane(&p) || !r.is_finite() || self.all.is_empty() {
            return false;
        }
        [[0.0; 3], [r, 0.0, 0.0], [-r, 0.0, 0.0], [0.0, r, 0.0], [0.0, -r, 0.0], [0.0, 0.0, r], [0.0, 0.0, -r]]
            .iter()
            .any(|d| self.wall([p[0] + d[0], p[1] + d[1], p[2] + d[2]]))
    }
    /// How far one sees. Whoever looks out from inside something sees out of it.
    fn reach(&self, from: P3, way: P3, far: f32) -> f32 {
        let l = (way[0] * way[0] + way[1] * way[1] + way[2] * way[2]).sqrt();
        if far.is_nan() {
            return 0.0;
        }
        if !sane(&from) || !sane(&way) || l < 1e-6 || self.all.is_empty() {
            return far;
        }
        let at = |t: f32| {
            let k = t / l;
            [from[0] + way[0] * k, from[1] + way[1] * k, from[2] + way[2] * k]
        };
        let mut out = !self.wall(from);
        let mut t = 0.0;
        while t < far.min(100.0) {
            let n = (t + 0.1).min(far);
            if !self.wall(at(n)) {
                out = true;
            } else if out {
                let (mut a, mut b) = (t, n);
                for _ in 0..4 {
                    let m = (a + b) * 0.5;
                    if self.wall(at(m)) {
                        b = m;
                    } else {
                        a = m;
                    }
                }
                return a;
            }
            t = n;
        }
        far
    }
    /// Where the feet of a body can be at a place, from low to high, and whether they stand on something at the lower end.
    fn free(&self, p: P2, floor: f32, out: &mut Vec<(f32, f32, bool)>) {
        let o = [(cell(p[0]) - 3) as f32 * CELL, (cell(p[1]) - 3) as f32 * CELL];
        let mut hit: Vec<(f32, f32, bool)> = Vec::with_capacity(48);
        self.each(p, 3, |i, j, w, c, up| {
            for s in c {
                let d = long(gap(p[0] - o[0] - i as f32 * CELL, p[1] - o[1] - j as f32 * CELL, &w.part(s.b)));
                if d < NEAR {
                    let (a, b) = (s.lo + up - TALL, s.hi + up - if d < FEET { 0.0 } else { STEP });
                    if a < b {
                        hit.push((a, b, d < FEET));
                    }
                }
            }
        });
        hit.sort_unstable_by(|a, b| a.0.total_cmp(&b.0));
        let mut y = (floor, true);
        for h in hit {
            if h.0 > y.0 + 0.01 {
                out.push((y.0, h.0, y.1));
            }
            if h.1 > y.0 {
                y = (h.1, h.2);
            }
        }
        out.push((y.0, f32::INFINITY, y.1));
    }
    /// No way from there to a tile without a building. Goes over places 12.5 cm apart, and in each knows how high one gets there.
    fn pent(&self, p: P3, floor: f32, hop: f32) -> bool {
        if !sane(&p) || !sane(&[floor, hop]) {
            return false;
        }
        let hop = hop.max(STEP);
        let tile = |v: f32| (v * 0.5).floor() as i32;
        let mut known: FxHashMap<(i32, i32), Vec<(f32, f32, bool, f32)>> = FxHashMap::default();
        let mut todo = vec![];
        let mut some = vec![];
        let place = |k: (i32, i32)| [p[0] + k.0 as f32 * CELL, p[2] + k.1 as f32 * CELL];
        // whoever is squeezed a little begins beside it
        for i in -1..=1 {
            for j in -1..=1 {
                some.clear();
                self.free(place((i, j)), floor, &mut some);
                let v: Vec<_> = some.iter().map(|f| (f.0, f.1, f.2, f32::NEG_INFINITY)).collect();
                known.insert((i, j), v);
            }
        }
        for k in [(0, 0), (0, 1), (1, 0), (0, -1), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
            let v = known.get_mut(&k).unwrap();
            if let Some(i) = v.iter().position(|f| f.0 <= p[1] + STEP && p[1] <= f.1 + 0.05) {
                v[i].3 = (p[1].max(v[i].0) + hop).min(v[i].1);
                todo.push((k, i));
                break;
            }
        }
        while let Some((k, i)) = todo.pop() {
            let q = place(k);
            if !self.tiles.contains_key(&(tile(q[0]), tile(q[1]))) || k.0.abs().max(k.1.abs()) > 128 {
                return false;
            }
            let a = known[&k][i];
            for d in [(1, 0), (0, 1), (-1, 0), (0, -1)] {
                let to = (k.0 + d.0, k.1 + d.1);
                let v = known.entry(to).or_insert_with(|| {
                    some.clear();
                    self.free(place(to), floor, &mut some);
                    some.iter().map(|f| (f.0, f.1, f.2, f32::NEG_INFINITY)).collect()
                });
                // a jump gets lower on the way, and begins anew where one stands
                for (n, b) in v.iter_mut().enumerate() {
                    if a.0.max(b.0) > a.3.min(b.1) {
                        continue;
                    }
                    let high = (a.3 - 0.04).max(if b.2 { b.0 + hop } else { f32::NEG_INFINITY }).max(b.0).min(b.1);
                    if high > b.3 + 0.03 {
                        b.3 = high;
                        todo.push((to, n));
                    }
                }
            }
        }
        true
    }
}

// ---------------------------------------------------------------- what the game sees of it

use godot::prelude::*;

fn p3(v: Vector3) -> P3 {
    [v.x, v.y, v.z]
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeSolid {
    s: Space,
    soon: Option<(String, std::thread::JoinHandle<Option<Shape>>)>,
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeSolid {
    /// Makes the shape of a model for a square of `size` tiles: three points a triangle, y up, its middle at 0, 0. Says how many cells of the square
    /// are solid at any height. 0: nothing to collide with, and then nothing is kept.
    #[func]
    fn shape(&mut self, name: GString, size: i64, tris: PackedVector3Array) -> i64 {
        let t: Vec<P3> = tris.as_slice().iter().map(|v| p3(*v)).collect();
        self.s.shape(&name.to_string(), size.clamp(0, 99) as usize, &t)
    }
    /// Begins to make one on a thread of its own, for a shape that changes while people play: the largest take a third of a second. Until `made` takes it
    /// over the old one of that name stays. One at a time: a second `begin` forgets the first. Not on the WorkerThreadPool, see `NativeTerrain::begin`.
    #[func]
    fn begin(&mut self, name: GString, size: i64, tris: PackedVector3Array) {
        let (t, n) = (tris.to_vec(), size.clamp(0, 99) as usize);
        self.soon = Some((
            name.to_string(),
            std::thread::spawn(move || {
                let t: Vec<P3> = t.into_iter().map(p3).collect();
                Shape::new(n, &t)
            }),
        ));
    }
    /// Whether what was begun is there now. True once, and from then on `put` stands it there by its name. `wait`: until it is.
    #[func]
    fn made(&mut self, wait: bool) -> bool {
        if !self.soon.as_ref().is_some_and(|q| wait || q.1.is_finished()) {
            return false;
        }
        let (name, q) = self.soon.take().unwrap();
        match q.join().ok().flatten() {
            Some(s) => {
                self.s.shapes.insert(name, Arc::new(s));
            }
            None => {
                self.s.shapes.remove(&name);
            }
        }
        true
    }
    /// `shape` for several at once, the triangles of each in `tris`.
    #[func]
    fn shapes(&mut self, names: PackedStringArray, size: i64, tris: Array<PackedVector3Array>) -> PackedInt64Array {
        let all: Vec<(String, Vec<P3>)> = names
            .as_slice()
            .iter()
            .zip(tris.iter_shared())
            .map(|(n, t)| (n.to_string(), t.as_slice().iter().map(|v| p3(*v)).collect()))
            .collect();
        PackedInt64Array::from(&self.s.shapes(&all, size.clamp(0, 99) as usize)[..])
    }
    /// Takes over all shapes of another one, without a copy.
    #[func]
    fn share(&mut self, other: Gd<NativeSolid>) {
        if other.instance_id() != self.base().instance_id() {
            for (k, v) in &other.bind().s.shapes {
                self.s.shapes.insert(k.clone(), v.clone());
            }
        }
    }
    /// Stands a building there or moves it. tile: the one with the lowest x and y. False without a shape for it, and then it is nowhere.
    #[func]
    fn put(&mut self, id: i64, name: GString, tile: Vector2i, size: i64, xf: Transform3D) -> bool {
        self.s.put(
            id,
            &name.to_string(),
            [tile.x, tile.y],
            size.clamp(0, 99) as usize,
            [p3(xf.basis.col_a()), p3(xf.basis.col_b()), p3(xf.basis.col_c()), p3(xf.origin)],
        )
    }
    /// `put` for what is no building and wider than one, see `Space::lay`.
    #[func]
    fn lay(&mut self, id: i64, name: GString, tile: Vector2i, size: i64, xf: Transform3D) -> bool {
        self.s.lay(
            id,
            &name.to_string(),
            [tile.x, tile.y],
            size.clamp(0, 99) as usize,
            [p3(xf.basis.col_a()), p3(xf.basis.col_b()), p3(xf.basis.col_c()), p3(xf.origin)],
        )
    }
    #[func]
    fn drop_it(&mut self, id: i64) {
        self.s.drop_it(id);
    }
    #[func]
    fn wipe(&mut self) {
        self.s.wipe();
    }
    /// x: the highest top under the feet that is not above p.y + step, -INF for none. y: 1 when a body cannot stand there.
    #[func]
    fn ground(&self, p: Vector3, step: f32) -> Vector2 {
        let g = self.s.ground(p3(p), step);
        Vector2::new(g.0, g.1 as u8 as f32)
    }
    /// Where a body gets to, along walls and pushed out of what it overlaps a little. y stays.
    #[func]
    fn slide(&self, from: Vector3, mv: Vector3, step: f32) -> Vector3 {
        let q = self.s.slide(p3(from), [mv.x, mv.z], step);
        Vector3::new(q[0], from.y, q[1])
    }
    /// The middle of the body is in something solid.
    #[func]
    fn caught(&self, p: Vector3, step: f32) -> bool {
        self.s.caught(p3(p), step)
    }
    /// No way from there to a tile without a shape. floor: height of the ground. hop: how high one jumps.
    #[func]
    fn pent(&self, p: Vector3, floor: f32, hop: f32) -> bool {
        self.s.pent(p3(p), floor, hop)
    }
    /// Height of the lowest thing over the head, INF for none.
    #[func]
    fn head(&self, p: Vector3) -> f32 {
        self.s.head(p3(p))
    }
    /// The wall beside a body, up to `far` metres from its middle: xz the way out of it, y how far it is, ZERO for none. A pole does not count.
    #[func]
    fn beside(&self, p: Vector3, far: f32) -> Vector3 {
        self.s.beside(p3(p), far).map_or(Vector3::ZERO, |(n, d)| Vector3::new(n[0], d, n[1]))
    }
    /// The same for hands that hold on, before the chest. It need not be broad.
    #[func]
    fn hold(&self, p: Vector3, far: f32) -> Vector3 {
        self.s.hold(p3(p), far).map_or(Vector3::ZERO, |(n, d)| Vector3::new(n[0], d, n[1]))
    }
    /// How far the camera can go that way, `far` when nothing is in between. A pole does not count.
    #[func]
    fn reach(&self, from: Vector3, way: Vector3, far: f32) -> f32 {
        self.s.reach(p3(from), p3(way), far)
    }
    /// Is there no room for a camera at p, with so many metres around it?
    #[func]
    fn fills(&self, p: Vector3, r: f32) -> bool {
        self.s.fills(p3(p), r)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dice::Dice;
    type Tri = Vec<P3>;
    const STEP: f32 = 0.55;
    /// Six faces, wound as the engine does: clockwise seen from outside.
    fn cuboid(a: P3, b: P3) -> Tri {
        let c = |i: usize| {
            [
                if i & 1 > 0 { b[0] } else { a[0] },
                if i & 2 > 0 { b[1] } else { a[1] },
                if i & 4 > 0 { b[2] } else { a[2] },
            ]
        };
        [[0, 4, 6, 2], [1, 3, 7, 5], [0, 1, 5, 4], [2, 6, 7, 3], [0, 2, 3, 1], [4, 5, 7, 6]]
            .iter()
            .flat_map(|q| [q[0], q[2], q[1], q[0], q[3], q[2]])
            .map(c)
            .collect()
    }
    /// A pillar of 32 sides.
    fn pillar(m: P2, r: f32, top: f32) -> Tri {
        let at = |i: usize, y: f32| {
            let a = i as f32 / 32.0 * std::f32::consts::TAU;
            [m[0] + r * a.cos(), y, m[1] + r * a.sin()]
        };
        (0..32)
            .flat_map(|i| {
                [
                    at(i, 0.0),
                    at(i + 1, 0.0),
                    at(i + 1, top),
                    at(i, 0.0),
                    at(i + 1, top),
                    at(i, top),
                    [m[0], top, m[1]],
                    at(i, top),
                    at(i + 1, top),
                ]
            })
            .collect()
    }
    fn turned(t: Tri, a: f32) -> Tri {
        let (s, c) = a.sin_cos();
        t.into_iter().map(|p| [p[0] * c - p[2] * s, p[1], p[0] * s + p[2] * c]).collect()
    }
    const FLAT: [P3; 4] = [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0], [0.0, 0.0, 0.0]];
    fn quarter(k: usize) -> [P3; 4] {
        let (c, s) = [(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)][k];
        [[c, 0.0, s], [0.0, 1.0, 0.0], [-s, 0.0, c], [0.0, 0.0, 0.0]]
    }
    /// One model on `size` tiles with its middle at 0, 0. Odd sizes: at 1, 1.
    fn one(size: usize, t: &[P3]) -> Space {
        let mut s = Space::default();
        assert!(s.shape("a", size, t) > 0);
        assert!(s.put(1, "a", [-(size as i32) / 2; 2], size, FLAT));
        s
    }
    /// Walks for so many pictures of 1/60 s at 6 m/s and tells every place on the way.
    fn walk(s: &Space, p: P2, way: P2, n: usize) -> Vec<P2> {
        let l = way[0].hypot(way[1]) * 10.0;
        let mut at = p;
        (0..n)
            .map(|_| {
                at = s.slide([at[0], 0.0, at[1]], [way[0] / l, way[1] / l], STEP);
                at
            })
            .collect()
    }
    fn last(v: Vec<P2>) -> P2 {
        *v.last().unwrap()
    }
    fn near(a: f32, b: f32, by: f32) -> bool {
        (a - b).abs() <= by
    }
    /// How far a body is from what is in its way, worked out the slow way: every cell for itself.
    #[allow(clippy::approx_constant)] // 0.70711, not FRAC_1_SQRT_2: the same numbers as before
    fn room(s: &Space, p: P3, step: f32) -> f32 {
        let mut tops = vec![];
        let mut all = vec![];
        let (cx, cz) = (cell(p[0]), cell(p[2]));
        for z in cz - 5..=cz + 5 {
            for x in cx - 5..=cx + 5 {
                let Some(b) = s.at(x.div_euclid(PER), z.div_euclid(PER)) else { continue };
                let up = b.up([p[0], p[2]]);
                for q in b.column(x, z) {
                    let r = b.part(q.b);
                    let (x, z) = (p[0] - x as f32 * CELL, p[2] - z as f32 * CELL);
                    let off = |v: f32, k: usize| (r[k] - v).max(v - r[k + 1]).max(0.0);
                    let d = off(x, 0).hypot(off(z, 2)).max(off(x + z, 4) * 0.70711).max(off(x - z, 6) * 0.70711);
                    if q.hi + up > p[1] + step + HAIR {
                        all.push((d, q.lo + up));
                    } else if d < FEET {
                        tops.push(q.hi + up);
                    }
                }
            }
        }
        let f = tops.into_iter().fold(p[1], f32::max);
        all.into_iter().filter(|a| a.1 < f + TALL - HAIR).fold(9.0, |m, a| a.0.min(m))
    }

    #[test]
    fn box_stops_and_carries() {
        let s = one(2, &cuboid([-1.0, 0.0, -1.0], [1.0, 1.3, 1.0]));
        assert_eq!(s.shapes["a"].count(), 256);
        for (from, way) in [
            ([-1.9, 0.3], [1.0, 0.0]),
            ([1.9, -0.4], [-1.0, 0.0]),
            ([0.3, 1.9], [0.0, -1.0]),
            ([0.0, -1.9], [0.0, 1.0]),
        ] {
            let e = last(walk(&s, from, way, 60));
            let k = if way[0] != 0.0 { 0 } else { 1 };
            assert!(near(e[k].abs(), 1.3, 0.002), "stops at {e:?}");
            assert_eq!(e[1 - k], from[1 - k], "and does not wander");
        }
        assert_eq!(s.ground([0.0, 1.3, 0.0], STEP), (1.3, false));
        assert_eq!(s.ground([0.0, 5.0, 0.0], STEP).0, 1.3);
        assert_eq!(s.ground([-1.9, 0.0, 0.0], STEP), (f32::NEG_INFINITY, false));
        assert!(s.ground([-1.1, 0.0, 0.0], STEP).1);
        let e = s.slide([0.0, 1.3, 0.0], [0.5, 0.2], STEP);
        assert!(near(e[0], 0.5, 1e-4) && near(e[1], 0.2, 1e-4), "walks about on top: {e:?}");
        assert_eq!(s.ground([0.0, -2.0, 0.0], 9.0), (1.3, false), "falling fast one still lands on it");
    }
    /// Whoever walks at a pillar a little beside its middle comes round it, and never in jerks.
    #[test]
    fn round_a_pillar() {
        for (r, off) in [(0.5, 0.12), (0.5, 0.3), (0.8, 0.2), (0.3, 0.1), (0.9, -0.15)] {
            let s = one(2, &pillar([0.0, 0.0], r, 3.0));
            let v = walk(&s, [-1.9, off], [1.0, 0.0], 90);
            assert!(last(v.clone())[0] > 1.5, "r {r} off {off}: ends at {:?}", v.last());
            let mut most = 0.0f32;
            for w in v.windows(3) {
                let a = [w[1][0] - w[0][0], w[1][1] - w[0][1]];
                let b = [w[2][0] - w[1][0], w[2][1] - w[1][1]];
                if a[0].hypot(a[1]) < 0.0995 && w[0][0] < -0.05 && w[1][0].hypot(w[1][1]) < r + 0.34 {
                    most = most.max((a[0].hypot(a[1]) - b[0].hypot(b[1])).abs());
                }
            }
            assert!(most < 0.045, "r {r} off {off}: a jerk of {most}");
            for p in &v {
                let d = p[0].hypot(p[1]);
                assert!(d > r + 0.27, "{p:?} is in it");
            }
        }
    }
    /// Along a wall at any angle one goes on evenly and in a straight line, however hard one leans on it.
    #[test]
    fn smooth_along_any_wall() {
        for deg in (0..180).step_by(5) {
            for lean in [20f32, 45.0, 65.0] {
                let a = (deg as f32).to_radians();
                let s = one(6, &turned(cuboid([-5.5, 0.0, 0.0], [5.5, 3.0, 0.4]), a));
                let (sn, cs) = a.sin_cos();
                let l = lean.to_radians();
                let way = [cs * l.cos() - sn * l.sin(), sn * l.cos() + cs * l.sin()];
                let v = walk(&s, [-cs * 3.0 + sn * 0.6, -sn * 3.0 - cs * 0.6], way, (45.0 / l.cos()) as usize);
                let v = &v[(20.0 / l.cos()) as usize..];
                let along = |p: &P2| p[0] * cs + p[1] * sn;
                let off = |p: &P2| p[0] * -sn + p[1] * cs;
                let pace = 0.1 * l.cos();
                for w in v.windows(2) {
                    let d = along(&w[1]) - along(&w[0]);
                    assert!(
                        d > pace * 0.35 && d < pace * 1.6,
                        "{deg} degrees, lean {lean}: goes {d} instead of {pace}"
                    );
                }
                let (lo, hi) = v.iter().map(off).fold((9.0f32, -9.0f32), |m, o| (m.0.min(o), m.1.max(o)));
                assert!(hi - lo < 0.02 && lo > -0.35 && hi < -0.28, "{deg} degrees, lean {lean}: {lo} to {hi}");
            }
        }
    }
    /// Leaning on something for seconds, nobody trembles, whatever they lean on.
    #[test]
    fn rests_still() {
        let mut models = vec![
            pillar([0.0, 0.0], 0.7, 3.0),
            [cuboid([-1.0, 0.0, -1.0], [1.0, 3.0, -0.8]), cuboid([0.8, 0.0, -1.0], [1.0, 3.0, 1.0])].concat(),
        ];
        for deg in [10f32, 27.0, 45.0, 70.0] {
            models.push(turned(cuboid([-1.2, 0.0, 0.0], [1.2, 3.0, 0.3]), deg.to_radians()));
        }
        for d in [20f32, 35.0, 50.0] {
            let a = d.to_radians();
            models.push(
                [
                    turned(cuboid([0.0, 0.0, 0.0], [2.0, 3.0, 0.2]), a),
                    turned(cuboid([0.0, 0.0, -0.2], [2.0, 3.0, 0.0]), -a),
                ]
                .concat(),
            );
        }
        for (k, m) in models.iter().enumerate() {
            let s = one(4, m);
            for w in 0..24 {
                for pace in [0.1f32, 0.013, 0.3] {
                    let a = w as f32 * 0.2618 + 0.05;
                    let mut p = [-a.cos() * 1.9, -a.sin() * 1.9];
                    let mv = [a.cos() * pace, a.sin() * pace];
                    for _ in 0..(12.0 / pace) as usize {
                        p = s.slide([p[0], 0.0, p[1]], mv, STEP);
                    }
                    let mut to = p;
                    let (mut on, mut far) = (0.0f32, 0.0f32);
                    for _ in 0..60 {
                        let q = s.slide([to[0], 0.0, to[1]], mv, STEP);
                        on += (q[0] - to[0]).hypot(q[1] - to[1]);
                        to = q;
                        far = far.max((q[0] - p[0]).hypot(q[1] - p[1]));
                    }
                    assert!(
                        p[0].hypot(p[1]) > 3.0 || far > 1.0 || on - far < 0.003,
                        "model {k}, way {w}, pace {pace}: trembles {on} over {far} at {p:?}"
                    );
                }
            }
        }
    }
    #[test]
    fn gates() {
        let gate = |w: f32, h: f32| {
            [
                cuboid([-1.9, 0.0, -0.3], [-w * 0.5, 3.0, 0.3]),
                cuboid([w * 0.5, 0.0, -0.3], [1.9, 3.0, 0.3]),
                cuboid([-w * 0.5, h, -0.3], [w * 0.5, 3.0, 0.3]),
            ]
            .concat()
        };
        let s = one(2, &gate(1.2, 2.2));
        for x in [0.0, 0.2, -0.35, 0.5] {
            let e = last(walk(&s, [x, -1.8], [0.0, 1.0], 60));
            assert!(e[1] > 1.5, "from {x}: {e:?}");
        }
        let s = one(2, &gate(0.75, 2.2));
        let e = last(walk(&s, [0.1, -1.8], [0.0, 1.0], 80));
        assert!(e[1] > 1.5, "a narrow one: {e:?}");
        let s = one(2, &gate(1.2, 1.2));
        let e = last(walk(&s, [0.0, -1.8], [0.0, 1.0], 60));
        assert!(near(e[1], -0.6, 0.002), "a low one: {e:?}");
        assert!(s.caught([0.0, 0.0, 0.0], STEP), "and it is filled");
        assert_eq!(s.head([0.0, 0.0, -1.5]), f32::INFINITY);
    }
    #[test]
    fn ledges() {
        let s = one(2, &cuboid([-1.0, 0.0, -1.0], [1.0, 0.5, 1.0]));
        let e = last(walk(&s, [-1.9, 0.0], [1.0, 0.0], 20));
        assert!(e[0] > 0.0, "{e:?}");
        assert_eq!(s.ground([e[0], 0.0, e[1]], STEP), (0.5, false));
        let s = one(2, &cuboid([-1.0, 0.0, -1.0], [1.0, 0.7, 1.0]));
        let e = last(walk(&s, [-1.9, 0.0], [1.0, 0.0], 20));
        assert!(near(e[0], -1.3, 0.002), "{e:?}");
        let v: Vec<P3> =
            (0..6).flat_map(|i| cuboid([-1.0 + i as f32 * 0.3, 0.0, -0.8], [1.0, 0.3 * (i + 1) as f32, 0.8])).collect();
        let s = one(2, &v);
        let mut p = [-1.8, 0.0, 0.1f32];
        for _ in 0..34 {
            let q = s.slide(p, [0.08, 0.0], STEP);
            p = [q[0], s.ground([q[0], p[1], q[1]], STEP).0.max(0.0), q[1]];
        }
        assert!(p[1] > 1.79, "up the stairs: {p:?}");
    }
    #[test]
    fn hollows_are_solid() {
        let shell = |a: f32, h: f32| {
            let mut t = cuboid([-a, 0.0, -a], [a, h, a]);
            t.extend(cuboid([-a + 0.2, 0.2, -a + 0.2], [a - 0.2, h - 0.2, a - 0.2]));
            t
        };
        let s = one(2, &shell(0.9, 3.0));
        assert!(s.caught([0.0, 0.0, 0.0], STEP) && s.caught([0.3, 0.9, -0.4], STEP));
        assert_eq!(s.ground([0.0, 3.0, 0.0], STEP), (3.0, false));
        let s = one(2, &shell(2.4, 3.0));
        assert!(
            s.caught([0.0, 0.2, 0.0], STEP) && s.caught([1.9, 0.2, 0.0], STEP),
            "walls beyond its tiles close it too"
        );
        assert!(!s.caught([2.1, 0.0, 0.0], STEP), "but nothing is solid out there");
        let teeth: Vec<P3> = (0..8)
            .flat_map(|i| cuboid([-1.0 + i as f32 * 0.27, 0.0, -0.5], [-0.9 + i as f32 * 0.27, 2.0, 0.5]))
            .collect();
        let s = one(2, &teeth);
        for i in 0..15 {
            let g = s.ground([-0.9 + i as f32 * 0.12, 2.0, 0.0], STEP);
            assert!(g == (2.0, false), "{i}: {g:?}");
            assert!(s.caught([-0.9 + i as f32 * 0.12, 0.0, 0.0], STEP));
        }
    }
    fn odd() -> Tri {
        [
            cuboid([-1.8, 0.0, -1.7], [-0.6, 1.0, 0.3]),
            pillar([1.0, 0.8], 0.55, 2.4),
            cuboid([-1.5, 2.1, 0.5], [1.4, 2.4, 1.6]),
            turned(cuboid([0.2, 0.0, -1.6], [1.4, 0.45, -1.1]), 0.3),
        ]
        .concat()
    }
    #[test]
    fn turns_and_slopes_agree() {
        let mut s = Space::default();
        assert!(s.shape("a", 2, &odd()) > 0);
        s.put(0, "a", [-1, -1], 2, FLAT);
        let mut d = Dice::new(7);
        for k in 0..4 {
            let mut b = quarter(k);
            for lean in [0.0, 0.12, -0.2] {
                b[2][1] = lean;
                b[0][1] = lean * 0.5;
                b[3] = [100.0, 7.0, -60.0];
                s.put(1, "a", [49, -31], 2, b);
                for _ in 0..400 {
                    let p = [d.roll() * 5.0 - 2.5, d.roll() * 3.0, d.roll() * 5.0 - 2.5];
                    let mv = [d.roll() * 0.6 - 0.3, d.roll() * 0.6 - 0.3];
                    let out = |v: P3| {
                        [
                            b[3][0] + v[0] * b[0][0] + v[2] * b[2][0],
                            b[3][1] + v[1] + v[0] * b[0][1] + v[2] * b[2][1],
                            b[3][2] + v[0] * b[0][2] + v[2] * b[2][2],
                        ]
                    };
                    let q = out(p);
                    let rise = q[1] - p[1];
                    if room(&s, p, STEP + 0.004) != room(&s, p, STEP - 0.004) {
                        continue;
                    } // too near to call
                    let (g, h) = (s.ground(p, STEP), s.ground(q, STEP));
                    if near(room(&s, p, STEP), 0.28, 1e-3) {
                        continue;
                    }
                    assert!(
                        g.1 == h.1 && (g.0 == h.0 || near(g.0 + rise, h.0, 1e-3)),
                        "turn {k} lean {lean} at {p:?}: {g:?} {h:?}"
                    );
                    assert_eq!(s.caught(p, STEP), s.caught(q, STEP));
                    let (g, h) = (s.head(p), s.head(q));
                    assert!(g == h || near(g + rise, h, 1e-3), "{g} {h}");
                    if lean != 0.0 {
                        continue;
                    } // out there it gets steeper on the way
                    let (e, f) = (
                        s.slide(p, mv, STEP),
                        s.slide(q, [mv[0] * b[0][0] + mv[1] * b[2][0], mv[0] * b[0][2] + mv[1] * b[2][2]], STEP),
                    );
                    let e = out([e[0], 0.0, e[1]]);
                    if room(&s, p, STEP) > 0.29 {
                        assert!(
                            near(e[0], f[0], 0.02) && near(e[2], f[1], 0.02),
                            "turn {k} from {p:?} by {mv:?}: {e:?} {f:?}"
                        );
                    }
                }
            }
        }
    }
    #[test]
    fn no_way_out() {
        let ring = |gap: f32| {
            [
                cuboid([-1.9, 0.0, -1.9], [1.9, 3.0, -1.6]),
                cuboid([-1.9, 0.0, 1.6], [1.9, 3.0, 1.9]),
                cuboid([-1.9, 0.0, -1.9], [-1.6, 3.0, 1.9]),
                cuboid([1.6, 0.0, -1.9], [1.9, 3.0, -gap]),
                cuboid([1.6, 0.0, gap], [1.9, 3.0, 1.9]),
                cuboid([-1.9, 0.0, -1.9], [1.9, 0.1, 1.9]),
            ]
            .concat()
        };
        let s = one(2, &ring(0.0));
        assert!(s.pent([0.3, 0.1, 0.2], 0.0, 1.2), "a bowl");
        assert!(!s.pent([0.3, 0.1, 0.2], 0.0, 3.4), "unless one jumps that high");
        assert!(!s.pent([1.75, 3.0, 0.2], 0.0, 1.2), "from its rim one falls out");
        let s = one(2, &ring(0.55));
        assert!(!s.pent([0.3, 0.1, 0.2], 0.0, 1.2), "with a gap");
        let mut s = Space::default();
        s.shape("t", 3, &pillar([0.0, 0.0], 2.95, 8.0));
        for (i, t) in [[-3, -3], [0, -3], [-3, 0], [0, 0]].into_iter().enumerate() {
            s.put(i as i64, "t", t, 3, FLAT);
        }
        assert!(s.pent([0.0, 0.0, 0.0], 0.0, 1.2), "between four towers");
        s.drop_it(2);
        assert!(!s.pent([0.0, 0.0, 0.0], 0.0, 1.2));
        let mut s = Space::default();
        s.shape("w", 1, &cuboid([-1.0, 0.0, -1.0], [1.0, 3.0, 1.0]));
        let mut id = 0;
        for z in -1..=1 {
            for x in -1..=1 {
                if (x, z) != (0, 0) {
                    id += 1;
                    s.put(id, "w", [x, z], 1, FLAT);
                }
            }
        }
        assert!(!s.pent([1.0, 0.0, 1.0], 0.0, 1.2), "a free tile is free, walled in or not");
        let s = one(2, &cuboid([-2.0, 0.0, -2.0], [2.0, 3.0, 2.0]));
        assert!(s.pent([0.0, 0.0, 0.0], 0.0, 1.2), "inside something");
        let low = [cuboid([-1.9, 0.0, -1.9], [1.9, 1.0, 1.9]), cuboid([-1.9, 2.8, -1.9], [1.9, 3.0, 1.9])].concat();
        assert!(!one(2, &low).pent([0.0, 1.0, 0.0], 0.0, 1.2), "under a roof with open sides");
    }
    #[test]
    fn overhead_and_camera() {
        let s =
            one(2, &[cuboid([-1.9, 2.5, -0.4], [1.9, 2.9, 0.4]), cuboid([-1.9, 0.0, -0.4], [-1.5, 2.9, 0.4])].concat());
        assert_eq!(s.head([0.5, 0.0, 0.0]), 2.5);
        assert_eq!(s.head([0.5, 0.0, 0.55]), 2.5, "half of the head");
        assert_eq!(s.head([0.5, 0.0, 1.0]), f32::INFINITY);
        assert_eq!(s.head([0.5, 2.9, 0.0]), f32::INFINITY);
        assert_eq!(s.head([0.5, 0.9, 0.0]), 2.5, "just touching it");
        let s = one(2, &[pillar([0.0, 0.0], 0.075, 3.0), cuboid([1.2, 0.0, -1.9], [1.5, 3.0, 1.9])].concat());
        let r = s.reach([-1.8, 1.5, 0.0], [1.0, 0.0, 0.0], 5.0);
        assert!(near(r, 3.0, 0.14), "past the pole to the wall: {r}");
        assert_eq!(s.reach([-1.8, 1.5, 0.0], [1.0, 0.0, 0.0], 2.0), 2.0);
        assert_eq!(s.reach([-1.8, 1.5, 0.0], [0.0, 0.0, 2.0], 5.0), 5.0);
        assert_eq!(s.reach([-1.8, 3.4, 0.0], [1.0, 0.0, 0.0], 5.0), 5.0, "over it");
        assert!(
            s.fills([1.35, 1.5, 0.0], 0.0)
                && s.fills([1.0, 1.5, 0.0], 0.3)
                && !s.fills([0.8, 1.5, 0.0], 0.3)
                && !s.fills([1.35, 3.4, 0.0], 0.3)
                && !s.fills([0.0, 1.5, 0.0], 0.3),
            "room for a camera: not in the wall or at it, over it and at a pole"
        );
        for bad in [f32::NAN, f32::INFINITY] {
            assert!(!s.fills([bad, 1.0, 0.0], 0.3) && !s.fills([1.35, 1.5, 0.0], bad));
        }
        for deg in (0..180).step_by(15) {
            let a = (deg as f32).to_radians();
            let s = one(4, &turned(cuboid([-3.0, 0.0, 0.0], [3.0, 3.0, 0.3]), a));
            for x in 0..20 {
                let x = x as f32 * 0.2 - 2.0;
                let r = s.reach([x * a.cos() + a.sin(), 1.5, x * a.sin() - a.cos()], [-a.sin(), 0.0, a.cos()], 4.0);
                assert!(r > 0.8 && r < 1.2, "a wall at {deg} degrees, {x}: {r}");
            }
        }
    }
    /// Along any wall, on either side of it, its way out and the metres to it. Nothing of a pole, a low wall, a beam over the head, or past the end.
    #[test]
    fn walls_beside() {
        let mut worst = (0.0f32, 0.0f32, 0.0f32);
        for deg in (0..180).step_by(5) {
            let a = (deg as f32).to_radians();
            let s = one(6, &turned(cuboid([-5.5, 0.0, 0.0], [5.5, 3.0, 0.4]), a));
            let (sn, cs) = a.sin_cos();
            for (z, side) in [(-0.45f32, -1.0f32), (-0.3, -1.0), (-0.7, -1.0), (0.85, 1.0)] {
                let (mut lo, mut hi) = (9.0f32, 0.0f32);
                for i in 0..60 {
                    let x = i as f32 * 0.1 - 3.0;
                    let (n, d) = s
                        .beside([x * cs - z * sn, 0.4, x * sn + z * cs], 0.8)
                        .unwrap_or_else(|| panic!("{deg} at {x} {z}: none"));
                    let near = if side < 0.0 { -z } else { z - 0.4 };
                    worst.0 = worst.0.max((d - near).abs());
                    worst.1 = worst.1.max((n[0] * -sn * side + n[1] * cs * side).clamp(-1.0, 1.0).acos().to_degrees());
                    assert!((long(n) - 1.0).abs() < 1e-4);
                    (lo, hi) = (lo.min(d), hi.max(d));
                }
                worst.2 = worst.2.max(hi - lo);
            }
            assert!(
                s.beside([-sn * -1.0, 0.0, -cs], 0.8).is_none()
                    && s.beside([-0.45 * -sn, 1.9, -0.45 * cs], 0.8).is_none(),
                "{deg}: too far, or it ends at the hip"
            );
        }
        println!("off by {} m, {} degrees, uneven by {} m", worst.0, worst.1, worst.2);
        assert!(worst.0 < 0.07 && worst.1 < 3.0 && worst.2 < 0.04, "{worst:?}");
        let s = one(2, &pillar([0.0, 0.0], 0.2, 3.0));
        assert!(s.beside([0.5, 0.0, 0.0], 0.8).is_none(), "a pole");
        let s = one(2, &pillar([0.0, 0.0], 1.0, 3.0));
        let (n, d) = s.beside([1.1, 0.0, 1.1], 0.8).unwrap();
        assert!(near(d, 0.556, 0.03) && near(n[0], n[1], 0.06), "round: {n:?} {d}");
        let s = one(2, &cuboid([-1.9, 0.0, -0.2], [1.9, 1.0, 0.2]));
        assert!(s.beside([0.0, 0.0, 0.6], 0.8).is_none(), "low");
        let s =
            one(2, &[cuboid([-1.9, 1.9, -0.2], [1.9, 2.6, 0.2]), cuboid([-1.9, 0.0, -0.2], [-1.6, 2.6, 0.2])].concat());
        assert!(s.beside([0.5, 0.0, 0.6], 0.8).is_none(), "a beam");
        let s = one(2, &cuboid([-1.0, 0.0, -1.0], [1.0, 3.0, 1.0]));
        assert!(
            s.beside([0.0, 0.0, 1.5], 0.8).is_some()
                && s.beside([1.3, 0.0, 1.5], 0.8).is_none()
                && s.beside([0.0, 0.0, 0.0], 0.8).is_none(),
            "beside its corner, or in it"
        );
    }
    /// A foot in a wall, a machine built beside you: standing still is enough to come out. Whoever is free stays where they are.
    #[test]
    fn eased_out() {
        let s = one(2, &cuboid([-1.0, 0.0, -1.0], [1.0, 3.0, 1.0]));
        for (p, deep) in [([-1.05, 0.2], 0.3), ([0.4, 1.16], 0.2), ([1.1, -1.1], 0.2)] {
            let mut at: P2 = p;
            for i in 0..4 {
                let q = s.slide([at[0], 0.0, at[1]], [0.0, 0.0], STEP);
                assert!((q[0] - at[0]).hypot(q[1] - at[1]) < 0.101, "step {i}");
                at = q;
            }
            assert!(room(&s, [at[0], 0.0, at[1]], STEP) >= 0.28, "{at:?} from {deep} deep");
            let q = s.slide([at[0], 0.0, at[1]], [0.0, 0.0], STEP);
            assert!(near(q[0], at[0], 1e-4) && near(q[1], at[1], 1e-4));
        }
        for p in [[-1.32, 0.2], [-1.3, 0.2], [0.0, 1.5]] {
            assert_eq!(s.slide([p[0], 0.0, p[1]], [0.0, 0.0], STEP), p);
        }
    }
    #[test]
    fn neighbours_are_one() {
        let mut s = Space::default();
        s.shape("w", 1, &cuboid([-1.0, 0.0, -1.0], [1.0, 3.0, 1.0]));
        for x in 0..6 {
            s.put(x, "w", [x as i32, 0], 1, quarter(x as usize % 4));
        }
        let v = walk(&s, [0.5, -0.5], [1.0, 1.0], 100);
        let v = &v[10..];
        for w in v.windows(2) {
            assert!(near(w[1][0] - w[0][0], 0.0707, 0.002) && near(w[1][1], -0.3, 0.002), "{w:?}");
        }
    }
    #[test]
    fn standing_and_moving() {
        let mut s = Space::default();
        let b = cuboid([-1.0, 0.0, -1.0], [1.0, 1.5, 1.0]);
        s.shape("a", 2, &b);
        s.shape("b", 1, &b);
        let on = |s: &Space, x: f32| s.ground([x, 5.0, 1.0], STEP).0 > 0.0;
        assert!(!s.put(1, "none", [0, 0], 1, FLAT) && !s.put(1, "a", [0, 0], 3, FLAT));
        assert!(s.put(1, "a", [0, 0], 2, FLAT));
        assert!(on(&s, 2.0));
        assert!(s.put(1, "a", [5, 0], 2, FLAT));
        assert!(!on(&s, 2.0) && on(&s, 12.0));
        assert_eq!(s.tiles.len(), 4);
        assert!(s.put(1, "a", [6, 0], 2, FLAT));
        assert_eq!(s.tiles.len(), 4, "over itself");
        assert!(s.put(2, "b", [6, 0], 1, FLAT));
        assert_eq!((s.tiles.len(), s.all.len()), (1, 1), "the new one has the tile");
        s.drop_it(1);
        assert!(on(&s, 13.0));
        s.drop_it(2);
        s.drop_it(2);
        assert!(s.tiles.is_empty());
        s.put(3, "b", [0, 0], 1, FLAT);
        assert!(!s.put(3, "none", [0, 0], 1, FLAT));
        assert!(s.all.is_empty());
        s.put(3, "b", [0, 0], 1, FLAT);
        s.wipe();
        assert!(s.all.is_empty() && s.tiles.is_empty() && !s.shapes.is_empty());
    }
    #[test]
    fn ground_under_buildings() {
        let mut s = Space::default();
        s.shape("fort", 4, &cuboid([-3.8, 0.0, -0.3], [3.8, 3.0, 0.3]));
        s.shape("b", 1, &cuboid([-1.0, 0.0, -1.0], [1.0, 1.0, 1.0]));
        assert!(s.put(1, "b", [-2, -1], 1, FLAT) && s.lay(-1, "fort", [-2, -2], 4, FLAT));
        assert_eq!(s.ground([-3.0, 0.0, -1.0], STEP).0, f32::NEG_INFINITY);
        assert!(s.all.len() == 2 && s.tiles[&(-2, -1)] == 1, "the building keeps its tile");
        assert!(!s.tiles.contains_key(&(0, -2)), "and nothing is taken where nothing stands");
        assert!(s.ground([1.0, 0.0, 0.1], STEP).1);
        assert!(s.put(2, "b", [0, 0], 1, FLAT));
        assert!(s.all.len() == 3 && s.ground([2.0, 0.0, -0.2], STEP).1, "a building takes a tile, not the whole");
        s.drop_it(-1);
        assert!(s.all.len() == 2 && s.tiles.len() == 2 && !s.ground([3.5, 0.0, -0.2], STEP).1);
    }
    #[test]
    #[allow(clippy::approx_constant)] // 6.28, not TAU: the dice give the same places as before
    fn walks_at_random() {
        let mut d = Dice::new(3);
        let mut s = Space::default();
        let names: Vec<String> = (0..12).map(|i| i.to_string()).collect();
        for n in &names {
            let mut t = vec![];
            for _ in 0..3 + (d.roll() * 5.0) as usize {
                let m = [d.roll() * 3.0 - 1.5, d.roll() * 3.0 - 1.5];
                let y = if d.roll() < 0.4 { d.roll() * 2.5 } else { 0.0 };
                let h = y + 0.2 + d.roll() * 2.5;
                if d.roll() < 0.4 {
                    t.extend(pillar(m, 0.1 + d.roll() * 0.6, h));
                } else {
                    let r = [d.roll() * 0.8 + 0.05, d.roll() * 0.8 + 0.05];
                    let c = turned(cuboid([-r[0], y, -r[1]], [r[0], h, r[1]]), d.roll() * 3.0);
                    t.extend(c.into_iter().map(|p| [p[0] + m[0], p[1], p[2] + m[1]]));
                }
            }
            s.shape(n, 2, &t);
        }
        let mut id = 0;
        for z in -4..4 {
            for x in -4..4 {
                if d.roll() < 0.8 {
                    id += 1;
                    let mut b = quarter((d.roll() * 4.0) as usize);
                    if d.roll() < 0.3 {
                        b[2][1] = 0.1;
                    }
                    s.put(id, &names[(d.roll() * 12.0) as usize % 12], [x * 2, z * 2], 2, b);
                }
            }
        }
        let (mut steps, mut stuck) = (0, 0);
        for _ in 0..if cfg!(debug_assertions) { 300 } else { 4000 } {
            let mut p =
                [d.roll() * 32.0 - 16.0, if d.roll() < 0.3 { d.roll() * 4.0 } else { 0.0 }, d.roll() * 32.0 - 16.0];
            if room(&s, p, STEP) < 0.28 {
                continue;
            }
            let mut a = d.roll() * 6.28;
            for _ in 0..60 {
                if d.roll() < 0.1 {
                    a = d.roll() * 6.28;
                }
                let l = d.roll() * d.roll() * 0.7;
                let q = s.slide(p, [a.cos() * l, a.sin() * l], STEP);
                let far = (q[0] - p[0]).hypot(q[1] - p[2]);
                steps += 1;
                assert!(far <= l + 0.1005, "from {p:?} by {l}: {far}");
                if far < 1e-4 {
                    stuck += 1;
                }
                p = [q[0], p[1], q[1]];
                let r = room(&s, p, STEP);
                assert!(r >= 0.28, "{p:?} is {r} from something");
                let g = s.ground(p, STEP);
                assert!(!g.1);
                if g.0 > p[1] {
                    p[1] = g.0;
                    let r = room(&s, p, STEP);
                    assert!(r >= 0.28, "stepped up at {p:?}: {r}");
                }
            }
        }
        assert!(steps > 5000 && stuck < steps / 3, "{stuck} of {steps} went nowhere");
    }
    #[test]
    fn nothing_does_harm() {
        let (n, i) = (f32::NAN, f32::INFINITY);
        let mut s = Space::default();
        assert_eq!(s.shape("a", 2, &[]), 0);
        assert_eq!(s.shape("a", 2, &[[n; 3], [i; 3], [0.0; 3]]), 0);
        assert_eq!(s.shape("a", 0, &odd()), 0);
        assert_eq!(s.shape("a", 9999, &odd()), 0);
        assert_eq!(s.shape("a", 2, &cuboid([-1.0, -3.0, -1.0], [1.0, 0.0, 1.0])), 0, "all of it under the ground");
        assert!(s.shapes.is_empty());
        assert!(s.shape("huge", 2, &cuboid([-3e30, -3e30, -3e30], [3e30, 3e30, 3e30])) > 0 || s.shapes.is_empty());
        let mut t = odd();
        t.push([1.0; 3]);
        assert!(s.shape("a", 2, &t) > 0);
        assert!(s.put(1, "a", [0, 0], 2, FLAT));
        for t in [[i32::MAX, 0], [0, i32::MIN]] {
            assert!(!s.put(2, "a", t, 2, FLAT));
        }
        let mut b = FLAT;
        b[3][1] = n;
        assert!(!s.put(2, "a", [4, 4], 2, b));
        b = FLAT;
        b[0] = [0.0; 3];
        s.put(2, "a", [4, 4], 2, b);
        for v in [n, i, -i, 1e30, -1e9, 0.0] {
            for k in 0..3 {
                let mut p = [1.0, 0.0, 1.0];
                p[k] = v;
                s.ground(p, STEP);
                s.caught(p, STEP);
                s.head(p);
                s.pent(p, 0.0, 1.2);
                assert!(!s.reach(p, [1.0, 0.0, 0.0], 5.0).is_nan());
                let q = s.slide(p, [0.1, 0.1], STEP);
                assert!(!v.is_finite() || q[0].is_finite() && q[1].is_finite());
                let q = s.slide([1.0, 0.0, 1.0], [v, 0.0], STEP);
                assert!(q[0].is_finite());
                s.ground([1.0, 0.0, 1.0], v);
                s.slide([1.0, 0.0, 1.0], [0.1, 0.0], v);
                s.pent([1.0, 0.0, 1.0], v, v);
                assert!(!s.reach([1.0; 3], p, v).is_nan());
            }
        }
    }
    /// A model as big as they come, and a town. Only what players run has to be quick, and half of the calls count: the machine has other things to do.
    #[test]
    #[allow(clippy::approx_constant)] // 6.28, not TAU: the dice give the same places as before
    fn quick() {
        let mut t = vec![];
        let mut d = Dice::new(11);
        while t.len() < 180_000 {
            let a = d.roll() * 6.28;
            let r = 1.0 + d.roll() * 4.8;
            let m = [a.cos() * r, d.roll() * 6.0, a.sin() * r];
            for _ in 0..3 {
                t.push([m[0] + d.roll() * 0.2, m[1] + d.roll() * 0.2, m[2] + d.roll() * 0.2]);
            }
        }
        let mut s = Space::default();
        let shape = (0..3)
            .map(|_| {
                let c = std::time::Instant::now();
                assert!(s.shape("a", 6, &t) > 0);
                c.elapsed().as_secs_f32() * 1000.0
            })
            .fold(1e9, f32::min);
        let mut s2 = Space::default();
        s2.shape("o", 2, &odd());
        for z in -20..20 {
            for x in -20..20 {
                s2.put(z * 100 + x, "o", [x as i32 * 2, z as i32 * 2], 2, quarter((x + z).rem_euclid(4) as usize));
            }
        }
        let ps: Vec<P3> = (0..2000).map(|_| [d.roll() * 60.0 - 30.0, 0.0, d.roll() * 60.0 - 30.0]).collect();
        let time = |f: &dyn Fn(P3)| {
            let mut v: Vec<f32> = ps
                .iter()
                .map(|p| {
                    let c = std::time::Instant::now();
                    f(*p);
                    c.elapsed().as_secs_f32() * 1e6
                })
                .collect();
            v.sort_by(f32::total_cmp);
            v[1000]
        };
        let (g, m, r, h) = (
            time(&|p| {
                s2.ground(p, STEP);
            }),
            time(&|p| {
                s2.slide(p, [0.09, 0.05], STEP);
            }),
            time(&|p| {
                s2.reach([p[0], 1.6, p[2]], [0.6, 0.1, 0.8], 6.0);
            }),
            time(&|p| {
                s2.head(p);
            }),
        );
        let pent = time(&|p| {
            s2.pent(p, 0.0, 1.2);
        });
        println!("shape {shape:.1} ms, ground {g:.2} us, slide {m:.2} us, reach {r:.2} us, head {h:.2} us, pent {pent:.0} us");
        if !cfg!(debug_assertions) {
            assert!(shape < 200.0 && g < 50.0 && m < 50.0 && r < 50.0, "far too slow");
        }
    }
}
