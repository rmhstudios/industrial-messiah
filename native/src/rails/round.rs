//! Which way round the tracks run where several share them.
//!
//! Each stretch between two points gets one direction, or chariots would stand face to face sooner or later. All that hangs together in loops still leads
//! from everywhere to everywhere. Only a dead end or the one link between two parts goes both ways. A crossing is two tracks that know nothing of each other.
//! There are many such directions and none is best for every net: a siding has to run along with the main track beside it, for against it the two are a
//! small ring of their own, which is soon full. And a loop that is gone against the order of its stops needs two rounds where one would do. So a few are
//! tried, and the best for the trips that are made is taken.
use super::{back, through, Cell, NONE};
use rustc_hash::{FxHashMap, FxHashSet};
use std::cmp::Reverse;
use std::collections::BinaryHeap;

/// From one stop to the next
pub type Trip = ((i32, i32), (i32, i32));
pub const ROOM: u32 = 8; // tiles between two lamps in which one can wait
const ENOUGH: u32 = 8; // of those in a ring: more are not better
const FEW: usize = 12;
const MANY: usize = 200; // points up to which many directions are tried, and up to which more than one is
const TRIES: usize = 32; // rings looked at for the first one

#[derive(Default)]
pub struct Round {
    pub wrong: Vec<u8>,    // tile: a bit for each heading by which it is not left
    pub net: Vec<u32>,     // tile: what hangs together has the same number, from 1
    pub stretch: Vec<u32>, // tile: its number, 0 for points and crossings
    lit: Vec<bool>,        // stretch: there are lamps on it, or at both ends
}
/// A stretch of track between two points. Tiles before its first lamp and after its last one, and how many can wait between those.
struct Edge {
    a: u32,
    b: u32,
    len: u32,
    from: u32,
    by: u8,
    head: u32,
    tail: u32,
    room: u32,
    lamp: bool,
}
impl Edge {
    /// Where it leads when it is gone from a to b, or back.
    fn to(&self, on: bool) -> u32 {
        if on {
            self.b
        } else {
            self.a
        }
    }
}
/// The points and what is between them. `ways`: 1 from a to b, -1 back, 0 not known yet or both.
struct Graph {
    edges: Vec<Edge>,
    port: Vec<[u32; 4]>,
    lit: Vec<bool>,
    link: Vec<bool>,
    ways: Vec<i8>,
    cost: Vec<u32>,
    from: Vec<(u32, u32)>,
    heap: BinaryHeap<Reverse<(u32, u32)>>,
    seen: Vec<u32>,
    trips: Vec<((u32, u32), (u32, u32))>,
}

fn count(c: &Cell) -> u32 {
    c.mask().count_ones()
}
/// Along the track from tile `k` by heading `h` to the next points, `each` for every step. The tile where it ends and the heading by which it came.
fn follow(cells: &[Cell], mut k: u32, mut h: u8, each: &mut dyn FnMut(u32, u8)) -> (u32, u8) {
    let first = (k, h);
    loop {
        let to = cells[k as usize].n[h as usize];
        if to == NONE {
            return (NONE, h);
        }
        each(to, h);
        let ways = count(&cells[to as usize]);
        if ways == 3 {
            return (to, h);
        }
        k = to;
        if ways != 4 {
            h = through(cells, to, h);
        }
        if (k, h) == first {
            return (k, h);
        }
    }
}
/// The bits of a tile's one track, or of one of the two on a crossing.
fn axis(c: &Cell, h: u8) -> u8 {
    if count(c) == 4 {
        1 << (h & 1)
    } else {
        3
    }
}

impl Round {
    pub fn blank(cells: usize) -> Round {
        Round { wrong: vec![0; cells], net: vec![0; cells], stretch: vec![0; cells], lit: vec![false] }
    }
    pub fn new(cells: &[Cell], trips: &[Trip]) -> Round {
        let mut r = Round::blank(cells.len());
        r.nets(cells);
        let mut seen = vec![0u8; cells.len()];
        let mut g = Graph::new(cells, &mut seen, trips);
        for k in 0..cells.len() as u32 {
            // loops without any points
            let c = &cells[k as usize];
            if !c.live || ![2, 4].contains(&count(c)) {
                continue;
            }
            for h in 0..2u8 {
                let h = if count(c) == 4 { h } else { (0..4).find(|&h| c.n[h as usize] != NONE).unwrap() };
                if seen[k as usize] & axis(c, h) != 0 {
                    continue;
                }
                if follow(cells, k, h, &mut |t, h| seen[t as usize] |= axis(&cells[t as usize], h)) == (k, h) {
                    follow(cells, k, h, &mut |t, h| r.wrong[t as usize] |= 1 << back(h));
                }
            }
        }
        let mut done = vec![false; g.port.len()];
        for p in 0..g.port.len() as u32 {
            if !done[p as usize] {
                let part = g.part(p);
                for &q in &part {
                    done[q as usize] = true;
                }
                g.settle(&part);
            }
        }
        for (k, (e, &way)) in g.edges.iter().zip(&g.ways).enumerate() {
            let stretch = &mut r.stretch;
            follow(cells, e.from, e.by, &mut |t, _| {
                if count(&cells[t as usize]) < 3 {
                    stretch[t as usize] = k as u32 + 1;
                }
            });
            r.lit.push(e.lamp || g.lit[e.a as usize] && g.lit[e.b as usize]);
            if way == 0 {
                continue;
            }
            let mut was = e.from;
            let wrong = &mut r.wrong;
            follow(cells, e.from, e.by, &mut |t, h| {
                if way > 0 {
                    wrong[t as usize] |= 1 << back(h);
                } else {
                    wrong[was as usize] |= 1 << h;
                }
                was = t;
            });
        }
        r
    }
    /// Whether one goes against the way round who leaves tile `a` by heading `o`, onto tile `b`. A stretch without a lamp needs none: it is one block, and nobody meets anybody there.
    pub fn against(&self, cells: &[Cell], a: u32, o: u8, b: u32) -> bool {
        self.wrong[a as usize] >> o & 1 == 1
            && !match self.stretch[a as usize].max(self.stretch[b as usize]) {
                0 => {
                    [a, b].iter().all(|&k| count(&cells[k as usize]) == 3)
                        && !(cells[a as usize].beacon && cells[b as usize].beacon)
                }
                s => !self.lit[s as usize],
            }
    }
    fn nets(&mut self, cells: &[Cell]) {
        let mut n = 0;
        let mut stack = vec![];
        for k in 0..cells.len() as u32 {
            if !cells[k as usize].live || self.net[k as usize] != 0 {
                continue;
            }
            n += 1;
            self.net[k as usize] = n;
            stack.push(k);
            while let Some(a) = stack.pop() {
                for o in cells[a as usize].n {
                    if o != NONE && self.net[o as usize] == 0 {
                        self.net[o as usize] = n;
                        stack.push(o);
                    }
                }
            }
        }
    }
}
impl Graph {
    fn new(cells: &[Cell], seen: &mut [u8], trips: &[Trip]) -> Graph {
        let mut points = vec![NONE; cells.len()];
        let mut g = Graph {
            edges: vec![],
            port: vec![],
            lit: vec![],
            link: vec![],
            ways: vec![],
            cost: vec![],
            from: vec![],
            heap: BinaryHeap::new(),
            seen: vec![],
            trips: vec![],
        };
        for (k, c) in cells.iter().enumerate() {
            if c.live && count(c) == 3 {
                points[k] = g.port.len() as u32;
                g.port.push([NONE; 4]);
                g.lit.push(c.beacon);
            }
        }
        let mut lamps: Vec<u32> = vec![];
        let mut halts: FxHashMap<(i32, i32), (u32, u32)> =
            trips.iter().flat_map(|t| [(t.0, (NONE, 0)), (t.1, (NONE, 0))]).collect();
        for k in 0..cells.len() as u32 {
            let a = points[k as usize];
            if a == NONE {
                continue;
            }
            for h in 0..4u8 {
                if cells[k as usize].n[h as usize] == NONE || g.port[a as usize][h as usize] != NONE {
                    continue;
                }
                let mut len = 0;
                let e = g.edges.len() as u32;
                lamps.clear();
                let (to, by) = follow(cells, k, h, &mut |t, h| {
                    let c = &cells[t as usize];
                    len += 1;
                    if let Some(s) = halts.get_mut(&(c.x, c.y)) {
                        *s = (e, len);
                    }
                    seen[t as usize] |= axis(c, h);
                    if c.beacon && count(c) != 3 {
                        lamps.push(len);
                    }
                });
                let b = if to != NONE {
                    points[to as usize]
                } else {
                    g.port.push([NONE; 4]);
                    g.lit.push(false);
                    g.port.len() as u32 - 1
                };
                g.port[a as usize][h as usize] = e;
                g.port[b as usize][back(by) as usize] = e;
                let room = lamps.windows(2).filter(|w| w[1] - w[0] > ROOM).count() as u32; // a dead end is a point too
                g.edges.push(Edge {
                    a,
                    b,
                    len,
                    from: k,
                    by: h,
                    head: lamps.first().map_or(len - 1, |l| l - 1),
                    tail: lamps.last().map_or(0, |l| (len - 1).saturating_sub(*l)),
                    room,
                    lamp: !lamps.is_empty(),
                });
            }
        }
        let (n, m) = (g.port.len(), g.edges.len());
        g.ways.resize(m, 0);
        g.link.resize(m, false);
        g.cost.resize(n, u32::MAX);
        g.from.resize(n, (NONE, NONE));
        g.trips =
            trips.iter().map(|t| (halts[&t.0], halts[&t.1])).filter(|t| t.0 .0 != NONE && t.1 .0 != NONE).collect();
        g
    }
    fn part(&self, p: u32) -> Vec<u32> {
        let mut all = vec![p];
        let mut seen = FxHashSet::default();
        seen.insert(p);
        let mut k = 0;
        while k < all.len() {
            for e in self.port[all[k] as usize] {
                if e != NONE {
                    for b in [self.edges[e as usize].a, self.edges[e as usize].b] {
                        if seen.insert(b) {
                            all.push(b);
                        }
                    }
                }
            }
            k += 1;
        }
        all
    }
    /// Every stretch as it is met first on a way into the depth: that leads from everywhere to everywhere.
    /// Marks what is the one link between two parts.
    fn deep(&mut self, root: u32, turn: usize) {
        let mut at: FxHashMap<u32, (u32, u32)> = Default::default();
        let ports = |g: &Graph, p: u32| {
            let mut v: Vec<u32> = g.port[p as usize].into_iter().filter(|&e| e != NONE).collect();
            let n = v.len();
            v.rotate_left(turn % n);
            v
        };
        let mut n = 1;
        at.insert(root, (1, 1));
        let mut stack = vec![(root, NONE, ports(self, root))];
        while let Some((p, by, left)) = stack.last_mut() {
            let (p, by) = (*p, *by);
            let Some(e) = left.pop() else {
                stack.pop();
                if let Some((q, ..)) = stack.last() {
                    let low = at[&p].1;
                    let q = at.get_mut(q).unwrap();
                    if low > q.0 {
                        self.link[by as usize] = true;
                        self.ways[by as usize] = 0;
                    }
                    q.1 = q.1.min(low);
                }
                continue;
            };
            if self.ways[e as usize] != 0
                || e == by
                || self.link[e as usize]
                    && at.contains_key(&self.edges[e as usize].a)
                    && at.contains_key(&self.edges[e as usize].b)
            {
                continue;
            }
            let g = &self.edges[e as usize];
            let on = g.a == p;
            let q = g.to(on);
            if !self.link[e as usize] {
                self.ways[e as usize] = if on { 1 } else { -1 };
            }
            if let Some(&(first, _)) = at.get(&q) {
                let a = at.get_mut(&p).unwrap();
                a.1 = a.1.min(first);
            } else {
                n += 1;
                at.insert(q, (n, n));
                let v = ports(self, q);
                stack.push((q, e, v));
            }
        }
    }
    /// The shortest way from one of the points to where `end` says, over stretches that `may` be gone that way: how far. The stretches from the last to the first in `out`.
    fn way(
        &mut self,
        a: u32,
        end: impl Fn(u32) -> bool,
        may: impl Fn(&Graph, u32, bool) -> bool,
        out: &mut Vec<(u32, bool)>,
    ) -> u32 {
        let mut heap = std::mem::take(&mut self.heap);
        for p in self.seen.drain(..) {
            self.cost[p as usize] = u32::MAX;
        }
        heap.clear();
        out.clear();
        self.cost[a as usize] = 0;
        self.seen.push(a);
        heap.push(Reverse((0, a)));
        let mut found = u32::MAX;
        while let Some(Reverse((c, p))) = heap.pop() {
            if c > self.cost[p as usize] {
                continue;
            }
            if p != a && end(p) {
                self.back(a, p, out);
                found = c;
                break;
            }
            for e in self.port[p as usize] {
                if e == NONE {
                    continue;
                }
                for on in [true, false] {
                    let g = &self.edges[e as usize];
                    let q = g.to(on);
                    if g.to(!on) != p || p == q || !may(self, e, on) {
                        continue;
                    }
                    let c = c + g.len;
                    if c < self.cost[q as usize] {
                        if self.cost[q as usize] == u32::MAX {
                            self.seen.push(q);
                        }
                        self.cost[q as usize] = c;
                        self.from[q as usize] = (e, p);
                        heap.push(Reverse((c, q)));
                    }
                }
            }
        }
        self.heap = heap;
        found
    }
    fn back(&self, a: u32, mut p: u32, out: &mut Vec<(u32, bool)>) {
        out.clear();
        while p != a {
            let (e, was) = self.from[p as usize];
            out.push((e, self.edges[e as usize].a == was));
            p = was;
        }
    }
    fn may(&self, e: u32, on: bool) -> bool {
        let w = self.ways[e as usize];
        w == 0 || (w > 0) == on
    }
    fn free(&self, e: u32) -> bool {
        self.ways[e as usize] == 0 && !self.link[e as usize]
    }
    /// How many can wait behind one another in a ring, by its lamps.
    fn room(&self, ring: impl Iterator<Item = (u32, bool)>) -> u32 {
        let (mut n, mut run, mut first) = (0, 0, NONE);
        let mut lamp = |n: &mut u32, run: &mut u32| {
            if first == NONE {
                first = *run;
            } else if *run >= ROOM {
                *n += 1;
            }
            *run = 0;
        };
        for (e, on) in ring {
            let g = &self.edges[e as usize];
            let (h, t) = if on { (g.head, g.tail) } else { (g.tail, g.head) };
            run += h;
            if g.lamp {
                lamp(&mut n, &mut run);
                run = t;
                n += g.room;
            }
            if self.lit[g.to(on) as usize] {
                lamp(&mut n, &mut run);
            } else {
                run += 1;
            }
        }
        if first == NONE {
            1
        } else {
            n + (run + first >= ROOM) as u32
        }
    }
    /// Begins with a big ring, and each further stretch runs as the shorter way that is there already between its ends.
    fn along(&mut self, part: &[u32]) {
        let mut order: Vec<u32> =
            part.iter().flat_map(|&p| self.port[p as usize]).filter(|&e| e != NONE && self.free(e)).collect();
        order.sort_unstable_by_key(|&e| (Reverse(self.edges[e as usize].len), e));
        order.dedup();
        let mut out = vec![];
        let mut on_line = vec![false; self.port.len()];
        loop {
            let mut best: ((u32, u32), Vec<(u32, bool)>) = ((0, 0), vec![]);
            let mut tries = 0;
            for &e in &order {
                if !self.free(e) {
                    continue;
                }
                tries += 1;
                if tries > TRIES {
                    break;
                }
                let (a, b, len) = {
                    let g = &self.edges[e as usize];
                    (g.a, g.b, g.len)
                };
                if a == b {
                    best.1 = vec![(e, true)];
                    break;
                }
                let c = self.way(b, |p| p == a, |g, o, _| o != e && g.free(o), &mut out);
                if c == u32::MAX {
                    continue;
                }
                out.push((e, true));
                let rank = (self.room(out.iter().rev().copied()), c + len);
                if best.1.is_empty() || rank > best.0 {
                    best = (rank, out.clone());
                }
            }
            if best.1.is_empty() {
                return;
            }
            let mut line = vec![];
            self.lay(&best.1, true, &mut line, &mut on_line);
            let mut k = 0;
            while k < line.len() {
                let a = line[k];
                if !self.port[a as usize].into_iter().any(|e| e != NONE && self.free(e)) {
                    k += 1;
                    continue;
                }
                let far = self.way(a, |p| on_line[p as usize], |g, e, _| g.free(e), &mut out);
                if far == u32::MAX {
                    k += 1;
                    continue;
                }
                let ear = out.clone();
                let b = self.edges[ear[0].0 as usize].to(ear[0].1);
                let round = |g: &Graph, e: u32, on: bool| g.ways[e as usize] == if on { 1 } else { -1 };
                let off = self.way(b, |p| p == a, round, &mut out);
                let one = (self.room(ear.iter().rev().chain(out.iter().rev()).copied()), off);
                let on = self.way(a, |p| p == b, round, &mut out);
                let two = (self.room(ear.iter().map(|&(e, on)| (e, !on)).chain(out.iter().rev().copied())), on);
                self.lay(&ear, one >= two, &mut line, &mut on_line);
            }
        }
    }
    fn lay(&mut self, ring: &[(u32, bool)], along: bool, line: &mut Vec<u32>, on_line: &mut [bool]) {
        for &(e, on) in ring {
            self.ways[e as usize] = if on == along { 1 } else { -1 };
            for p in [self.edges[e as usize].a, self.edges[e as usize].b] {
                if !on_line[p as usize] {
                    on_line[p as usize] = true;
                    line.push(p);
                }
            }
        }
    }
    /// How good the directions are for those trips: room in the tightest ring that they need, then how far it is.
    fn worth(&mut self, all: &[u32], trips: &[((u32, u32), (u32, u32))]) -> (u32, Reverse<u64>) {
        let mut used = vec![false; self.edges.len()];
        let mut out = vec![];
        let mut far = 0u64;
        let mut room = ENOUGH;
        // How far from there to the ends of its stretch, or from the ends to there
        let ends = |g: &Graph, (e, at): (u32, u32), off: bool| {
            let d = &g.edges[e as usize];
            [true, false].map(|on| (d.to(on == off), if on == off { d.len - at } else { at }, g.may(e, on)))
        };
        for &(s, t) in trips {
            used[s.0 as usize] = true;
            used[t.0 as usize] = true;
            let way = self.ways[s.0 as usize];
            if s.0 == t.0 && (way == 0 || (way > 0) == (s.1 < t.1)) {
                far += s.1.abs_diff(t.1) as u64;
                continue;
            }
            let mut best = (u32::MAX, vec![]);
            for (a, c, ok) in ends(self, s, true) {
                if !ok {
                    continue;
                }
                self.way(a, |_| false, Graph::may, &mut out);
                for (b, d, ok) in ends(self, t, false) {
                    let to = self.cost[b as usize];
                    if ok && to != u32::MAX && c + to + d < best.0 {
                        self.back(a, b, &mut out);
                        best = (c + to + d, out.clone());
                    }
                }
            }
            far += best.0 as u64;
            for w in best.1 {
                used[w.0 as usize] = true;
            }
        }
        for &e in all {
            if !used[e as usize] || self.ways[e as usize] == 0 {
                continue;
            }
            let on = self.ways[e as usize] > 0;
            let g = &self.edges[e as usize];
            let (a, b) = (g.to(!on), g.to(on));
            out.clear();
            if a != b && self.way(b, |p| p == a, |g, o, on| used[o as usize] && g.may(o, on), &mut out) == u32::MAX {
                continue;
            }
            out.insert(0, (e, on));
            room = room.min(self.room(out.iter().rev().copied()));
        }
        (room, Reverse(far))
    }
    fn settle(&mut self, part: &[u32]) {
        let mut all: Vec<u32> = part.iter().flat_map(|&p| self.port[p as usize]).filter(|&e| e != NONE).collect();
        all.sort_unstable();
        all.dedup();
        let ways = |g: &Graph| all.iter().map(|&e| g.ways[e as usize]).collect::<Vec<i8>>();
        let clear = |g: &mut Graph| {
            for &e in &all {
                g.ways[e as usize] = 0;
            }
        };
        self.deep(part[0], 0);
        if part.len() > MANY {
            return;
        }
        clear(self);
        self.along(part);
        let trips: Vec<_> = self.trips.iter().copied().filter(|t| all.binary_search(&t.0 .0).is_ok()).collect();
        if trips.is_empty() {
            return;
        }
        let mut best = (self.worth(&all, &trips), ways(self));
        let mut look = |g: &mut Graph| {
            let w = g.worth(&all, &trips);
            if w > best.0 {
                best = (w, ways(g));
            }
        };
        for &e in &all {
            self.ways[e as usize] *= -1;
        }
        look(self);
        if part.len() <= FEW {
            for &root in part {
                for turn in 0..3 {
                    clear(self);
                    self.deep(root, turn);
                    look(self);
                }
            }
        }
        for (&e, w) in all.iter().zip(best.1) {
            self.ways[e as usize] = w;
        }
    }
}
