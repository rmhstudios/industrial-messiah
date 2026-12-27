//! Golden tracks and what runs on them: how tiles join, which way a chariot takes, whose block is whose, and how it moves.
//! Host and clients own the same track. The host decides with `tick`, a client follows what it hears with `run`.
//! Headings are 0 = +x, 1 = +y, 2 = -x, 3 = -y, as `Factory.DIRS`. A train lies on a `path` of tiles from the one under its tail onwards,
//! and everything about it is measured in metres along that path. Car 0 is the chariot, 1 to 4 are its carts.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::cmp::Reverse;
use std::collections::BinaryHeap;
use std::f32::consts::FRAC_PI_2;

mod round;
use round::{Round, Trip};

const DIRS: [(i32, i32); 4] = [(1, 0), (0, 1), (-1, 0), (0, -1)];
const NONE: u32 = u32::MAX;
const UP: f32 = 2.0; const DOWN: f32 = 4.0; const COAST: f32 = 1.0; // m/s²
const TOP: f32 = 14.0; const BEND: f32 = 7.0; // m/s, at best and on turns
const AXLE: f32 = 0.9; const HORSES: f32 = 1.6; const CHARIOT: f32 = 4.6; // middles behind the noses
const GAP: f32 = 3.0; // to a car of another, whatever the blocks say
const SIGHT: f32 = 40.0; // how far ahead another one counts as in the way
const TURN: f32 = 2.0; const AGAIN: f32 = 2.0; const REIN: f32 = 0.6; // seconds
const BLOCKED: u32 = 40_000; const ROUND: u32 = 30_000; // what a held block and a turn add to a way, in mm
const BUSY: u32 = 150_000; // a held block where others run too: waiting for it takes as long as that way
const LAST: u32 = 500_000; const WRONG: u32 = 2_000_000; // what counts where others run too: a turn, and each tile against the way round
const EASY: u32 = 5; // where there are so many blocks for each, it only counts against others:
const LONE: u32 = 40_000; const SPOT: u32 = 100_000; const AHEAD: f32 = 200.0; // at a lamp, for a goal, and how many metres of the others' ways are looked at
const LANES: u32 = 12; // stretches side by side that make a net wide, when there are three for every two chariots: there one leaves its row again as it came
const LEGS: usize = 12; // trips of each one that decide which way round is best
const FACED: u32 = 1_000_000; // and for one that gives way whatever others hold
const NEAR: u32 = 100; // metres: who stands further away will have gone when we come
const PATIENCE: f32 = 120.0; // seconds without an arrival after which whoever stands in its way steps aside
const STATES: usize = 1500; // looked at in a tick, for all together

fn back(h: u8) -> u8 { (h + 2) & 3 }
/// The speed from which it can still be down to `u` after `w` metres, when it only hears of it once a tick.
fn brake(w: f32, u: f32, dt: f32) -> f32 { u.max(DOWN * ((dt * dt + 2.0 * w.max(0.0) / DOWN + u * u / (DOWN * DOWN)).sqrt() - dt)) }
fn need(v: f32) -> f32 { v * v / (2.0 * DOWN) }

#[derive(Clone, Copy)]
struct Cell { x: i32, y: i32, n: [u32; 4], beacon: bool, block: u32, live: bool }
impl Cell { fn mask(&self) -> u8 { (0..4).fold(0, |m, h| m | ((self.n[h] != NONE) as u8) << h) } }

/// One tile of a way: come in by heading `i`, left by heading `o`, `at` metres after the way began.
#[derive(Clone, Copy, PartialEq, Debug)]
struct Step { x: i32, y: i32, slot: u32, i: u8, o: u8, at: f32 }
impl Step {
    fn len(&self) -> f32 { if self.i == self.o { 2.0 } else { FRAC_PI_2 } }
    fn end(&self) -> f32 { self.at + self.len() }
    fn mid(&self) -> f32 { self.at + self.len() * 0.5 }
    fn point(&self, s: f32) -> (f32, f32) {
        let d = |h: u8| (DIRS[h as usize].0 as f32, DIRS[h as usize].1 as f32); let ((ix, iy), (ox, oy)) = (d(self.i), d(self.o)); let (cx, cy) = (self.x as f32 * 2.0 + 1.0 - ix, self.y as f32 * 2.0 + 1.0 - iy);
        if self.i == self.o { return (cx + ix * s, cy + iy * s); }
        let (sin, cos) = s.sin_cos(); (cx + ox * (1.0 - cos) + ix * sin, cy + oy * (1.0 - cos) + iy * sin)
    }
}

#[derive(Clone, Copy, PartialEq, Default, Debug)]
enum Said { #[default] Fine, Waits(i64), NoWay, Broken }

#[derive(Default)]
struct Train {
    id: i64, carts: usize, path: Vec<Step>, pos: f32, v: f32, tail: usize, nose: usize,
    grant: usize,       // steps before this one are ours, as far as blocks go
    goal: Option<(i32, i32)>, still: bool, reins: bool, throttle: f32, side: i8, back: f32,
    turn: f32,          // seconds left of turning round, or
    round: bool,        // it wants to as soon as it stands
    seek: bool, balk: bool, retry: f32, wait: f32, deny: i64, under: i64, look: i64, way_left: f32, said: Said, rev: i32, told: bool,
    last: Option<(i32, i32)>, // where it arrived last
    wide: bool,         // it runs on a wide net
    runs: bool,         // it has somewhere to go, now or after a stay
    meek: bool,         // is about to give way
    tried: bool,        // and could not
    late: f32,          // seconds since it arrived last, as far as it was under way
    level: u8,          // how far it went in trying: another way, aside, only a little
    aside: Option<(i32, i32)>, // where it steps aside to
    eased: bool,        // it did, for those who waited too long, and now goes where it wants
    fresh: bool, mine: bool, heard: f32, pace: f32, age: f32, early: Option<(i32, f32, f32)>, goes: bool, // the client's side
    run: f32, load: f32, heat: f32, low: bool,
}
impl Train {
    fn long(&self) -> f32 { long(self.carts) }
    fn stand(&self) -> bool { self.v <= 0.0 }
    /// It wants to get on, so somebody else in the same block has to let it.
    fn wants(&self) -> bool { self.goes || !self.still && self.turn <= 0.0 && !self.round && self.said != Said::NoWay && self.said != Said::Broken && if self.reins { self.throttle > 0.0 || self.v > 0.0 } else { self.goal.is_some() && !self.balk } }
    /// Track is missing under it.
    fn torn(&self) -> bool { self.path[self.tail..=self.nose].iter().any(|s| s.slot == NONE) }
    fn index(&self, s: f32, hint: usize) -> usize {
        let mut k = hint.min(self.path.len() - 1); while k > 0 && s < self.path[k].at { k -= 1; } while k + 1 < self.path.len() && s >= self.path[k].end() { k += 1; } k
    }
    fn place(&mut self) { self.nose = self.index(self.pos, self.nose); self.tail = self.index(self.pos - self.long() + 0.001, self.nose); }
    fn point(&self, s: f32) -> (f32, f32) { let k = &self.path[self.index(s, self.nose)]; k.point(s - k.at) }
    /// Where something stands whose middle is `behind` the noses, and which way it looks.
    fn stands(&self, behind: f32) -> (f32, f32, f32, f32) {
        let ((ax, ay), (bx, by)) = (self.point(self.pos - behind + AXLE), self.point(self.pos - behind - AXLE)); let (dx, dy) = (ax - bx, ay - by); let l = dx.hypot(dy).max(0.001); ((ax + bx) * 0.5, (ay + by) * 0.5, dx / l, dy / l)
    }
    fn car(&self, n: usize) -> (f32, f32, f32, f32) { self.stands(middle(n)) }
    fn measure(&mut self) { let mut at = 0.0; for s in &mut self.path { s.at = at; at += s.len(); } }
    /// The way begins again under its tail: older steps are forgotten, metres count from there, and everybody has to be told.
    /// How the first tile was entered is never told. Where nobody could guess it, the way begins one tile earlier.
    fn trim(&mut self, cells: &[Cell]) {
        self.place(); let k = self.tail; let was = self.path[k].end(); self.path.drain(..k); self.grant = self.grant.saturating_sub(k); let s = self.path[0]; let guess = back(through(cells, s.slot, back(s.o))); let mut first = 0;
        if guess != s.i { let o = if s.slot == NONE { NONE } else { cells[s.slot as usize].n[back(s.i) as usize] }; if o == NONE { self.path[0].i = guess; } else { self.path.insert(0, step(cells, o, back(through(cells, o, back(s.i))), s.i)); self.grant += 1; first = 1; } }
        self.measure(); self.pos = (self.pos + self.path[first].end() - was).max(self.long() - 0.5).min(self.path[self.path.len() - 1].end()); self.nose = 0; self.place(); self.rev = self.rev % 1000 + 1; self.told = false; self.age = 9.0;
    }
    /// The step gets another way out. Noses on it keep their share of the way across.
    fn bend(&mut self, k: usize, o: u8) { let was = self.path[k].len(); self.path[k].o = o; let s = self.path[k]; if self.nose == k { self.pos = s.at + (self.pos - s.at) * s.len() / was; } }
    /// Head and tail swap. Of what was ahead one tile stays, to know how the last one was left.
    fn swap(&mut self, cells: &[Cell]) {
        self.place(); let tail = self.pos - self.long(); let (a, mut b) = (self.tail, self.nose); if b + 1 < self.path.len() && self.path[b + 1].slot != NONE { b += 1; } let end = self.path[b].end();
        self.path.truncate(b + 1); self.path.drain(..a); self.path.reverse(); for s in &mut self.path { (s.i, s.o) = (back(s.o), back(s.i)); }
        self.measure(); self.pos = end - tail; self.nose = self.path.len() - 1; self.grant = 0; self.trim(cells);
    }
    /// The way ends where its goal is, and nothing is missing on it.
    fn leads(&self) -> bool { let e = self.path[self.path.len() - 1]; self.aside.or(self.goal) == Some((e.x, e.y)) && self.path[self.nose..].iter().all(|s| s.slot != NONE) }
}
/// The heading by which one leaves a tile when nobody chose: straight on, or round the only corner.
fn through(cells: &[Cell], slot: u32, i: u8) -> u8 {
    if slot == NONE { return i; } let n = &cells[slot as usize].n; if n[i as usize] != NONE { return i; }
    let mut o = (0..4u8).filter(|&h| h != back(i) && n[h as usize] != NONE); match (o.next(), o.next()) { (Some(h), None) => h, _ => i }
}
/// Whether one may leave by `o` after coming in by `i`. A crossing goes straight only.
fn may(c: &Cell, i: u8, o: u8) -> bool { o != back(i) && c.n[o as usize] != NONE && (o == i || c.mask() != 15) }
fn step(cells: &[Cell], slot: u32, i: u8, o: u8) -> Step { let c = &cells[slot as usize]; Step { x: c.x, y: c.y, slot, i, o, at: 0.0 } }
fn long(carts: usize) -> f32 { 7.4 + 4.0 * carts as f32 }
fn middle(n: usize) -> f32 { if n == 0 { CHARIOT } else { 5.6 + 4.0 * n as f32 } }
fn yaw(dx: f32, dy: f32) -> f32 { (-dx).atan2(-dy) }

/// One search at a time, over tiles and the heading they are entered by. It may last several ticks.
#[derive(Default)]
struct Seek { who: i64, shun: bool, crowd: bool, tight: bool, wide: bool, home: u32, off: [u32; 2], level: u8, long: u32, bar: Vec<bool>, busy: Vec<bool>, back: Vec<bool>, pass: Vec<bool>, deep: Vec<u32>, rev: i32, base: usize, goal: u32, heap: BinaryHeap<Reverse<(u32, u32)>>, cost: Vec<u32>, far: Vec<u32>, from: Vec<u32>, seen: Vec<u32>, gen: u32, lock: [(u32, u8); 2], best: u32, last: u32, enter: u8, next: usize, found: Vec<(u32, u8)> }
const FRONT: u32 = NONE - 1; const TAIL: u32 = NONE - 2; // where a way begins

#[derive(Default)]
pub struct Rails {
    tiles: FxHashMap<(i32, i32), u32>, cells: Vec<Cell>, free: Vec<u32>, dirty: bool, trains: Vec<Train>,
    held: Vec<i64>,     // block: who holds it
    room: Vec<bool>,    // block: there is room for one on some way through it
    cover: Vec<i64>,    // cell: whose cars are on it, or will be before they can stop
    covered: Vec<u32>,
    trips: Vec<(Trip, i64)>, // from where to where, and who goes there
    stale: bool,        // `round` is not that of this track, or there are new trips
    round: Round,       // which way each track is gone where several run
    order: Vec<usize>, stack: Vec<u32>, seek: Seek, events: Vec<i32>,
}
impl Rails {
    // ------------------------------------------------------------ track
    fn lay(&mut self, x: i32, y: i32, beacon: bool) {
        self.dirty = true; if let Some(&k) = self.tiles.get(&(x, y)) { self.cells[k as usize].beacon = beacon; return; }
        let mut c = Cell { x, y, n: [NONE; 4], beacon, block: NONE, live: true }; for (h, d) in DIRS.iter().enumerate() { if let Some(&o) = self.tiles.get(&(x + d.0, y + d.1)) { c.n[h] = o; } }
        let k = self.free.pop().unwrap_or(self.cells.len() as u32); if k as usize == self.cells.len() { self.cells.push(c); self.cover.push(0); } else { self.cells[k as usize] = c; self.cover[k as usize] = 0; }
        for h in 0..4 { if c.n[h] != NONE { self.cells[c.n[h] as usize].n[(h + 2) & 3] = k; } } self.tiles.insert((x, y), k);
    }
    fn lift(&mut self, x: i32, y: i32) {
        let Some(k) = self.tiles.remove(&(x, y)) else { return }; self.dirty = true; let c = &mut self.cells[k as usize]; c.live = false; let n = c.n; self.free.push(k);
        for h in 0..4 { if n[h] != NONE { self.cells[n[h] as usize].n[(h + 2) & 3] = NONE; } }
    }
    fn slot(&self, x: i32, y: i32) -> u32 { self.tiles.get(&(x, y)).copied().unwrap_or(NONE) }
    fn mask(&self, x: i32, y: i32) -> u8 { self.tiles.get(&(x, y)).map_or(0, |&k| self.cells[k as usize].mask()) }
    fn shape(&self, x: i32, y: i32) -> (i32, i32) {
        if self.slot(x, y) == NONE { return (0, 0); } let m = self.mask(x, y); let has = |h: i32| m >> (h & 3) & 1 == 1; let first = |f: &dyn Fn(i32) -> bool| (0..4).find(|&h| f(h)).unwrap_or(0);
        match m.count_ones() { 0 => (1, 0), 1 => (1, first(&has)), 2 if m == 5 || m == 10 => (2, first(&has)), 2 => (3, first(&|h| has(h) && has(h + 1))), 3 => (4, first(&|h| !has(h))), _ => (5, 0) }
    }
    /// After a change of track: blocks are counted anew, and every way looks again whether it is whole.
    fn mend(&mut self) {
        if !self.dirty { return; } self.dirty = false; let mut n = 0; for c in &mut self.cells { c.block = NONE; }
        for k in 0..self.cells.len() {
            if !self.cells[k].live || self.cells[k].block != NONE { continue; } self.cells[k].block = n;
            if !self.cells[k].beacon { self.stack.push(k as u32); while let Some(a) = self.stack.pop() { for o in self.cells[a as usize].n { if o != NONE { let c = &mut self.cells[o as usize]; if c.block == NONE && !c.beacon { c.block = n; self.stack.push(o); } } } } }
            n += 1;
        }
        self.stale = true; self.round = Round::blank(self.cells.len()); self.held.clear(); self.held.resize(n as usize, 0); self.room = round::roomy(&self.cells, n as usize); self.seek.who = 0;
        for i in 0..self.trains.len() {
            for k in 0..self.trains[i].path.len() { let s = self.trains[i].path[k]; self.trains[i].path[k].slot = self.slot(s.x, s.y); }
            let t = &mut self.trains[i]; if t.path[t.nose..].iter().any(|s| s.slot == NONE) || t.stand() || t.said != Said::Fine { t.seek = true; }
        }
        self.claim(0.0);
    }

    // ------------------------------------------------------------ trains
    fn find(&self, id: i64) -> Option<usize> { self.trains.iter().position(|t| t.id == id) }
    fn enter(&mut self, t: Train) { let k = self.trains.iter().position(|o| o.id > t.id).unwrap_or(self.trains.len()); self.trains.insert(k, t); }
    /// Goes back along the track for `left` more metres, straight where it can. `way` holds what is there already, from its front to its back.
    fn behind(&self, way: &mut Vec<Step>, left: f32) -> bool {
        if left <= 0.0 { return true; } let s = way[way.len() - 1]; let h = back(s.i); let k = self.cells[s.slot as usize].n[h as usize]; if k == NONE || way.iter().any(|w| w.slot == k) { return false; }
        let first = through(&self.cells, k, h);
        for o in [first, h, (h + 1) & 3, (h + 3) & 3].into_iter().enumerate().filter(|&(n, o)| n == 0 || o != first && may(&self.cells[k as usize], h, o)).map(|(_, o)| o) {
            let last = step(&self.cells, k, back(o), s.i); way.push(last); if self.behind(way, left - last.len()) { return true; } way.pop();
        }
        false
    }
    /// Whether another one holds a block of these tiles or stands on them.
    fn taken(&self, id: i64, way: &[Step]) -> bool { way.iter().any(|s| { let c = &self.cells[s.slot as usize]; ![0, id].contains(&self.held[c.block as usize]) || ![0, id].contains(&self.cover[s.slot as usize]) }) }
    fn sits(&mut self, id: i64) -> bool {
        self.mend(); self.claim(0.0); let Some(k) = self.find(id) else { return false }; let t = &self.trains[k]; let p = &t.path[t.tail..=t.nose];
        t.pos >= t.long() - 0.6 && !t.torn() && p.windows(2).all(|s| s[1].i != back(s[0].i) || s[0].i == s[0].o) && p.iter().all(|s| s.o == s.i || may(&self.cells[s.slot as usize], s.i, s.o)) && !p.iter().any(|s| ![0, id].contains(&self.cover[s.slot as usize]))
    }
    fn put(&mut self, id: i64, x: i32, y: i32, carts: usize) -> bool {
        self.mend(); self.claim(0.0); let k = self.slot(x, y); if k == NONE || self.find(id).is_some() { return false; } let mut way = vec![];
        for ahead in [true, false] { for i in 0..4u8 {
            let o = through(&self.cells, k, i); if ahead != (self.cells[k as usize].n[o as usize] != NONE) { continue; } let first = step(&self.cells, k, i, o); way.clear(); way.push(first);
            if !self.behind(&mut way, long(carts) - first.len() * 0.5) || self.taken(id, &way) { continue; }
            way.reverse(); let mut t = Train { id, carts, path: way, heat: 1.0, ..Default::default() }; t.measure(); t.nose = t.path.len() - 1; t.pos = t.path[t.nose].mid(); t.trim(&self.cells); self.enter(t); self.claim(0.0); return true;
        } }
        false
    }
    /// More or fewer carts. False when there is no free track for them behind it.
    fn carts(&mut self, id: i64, n: usize) -> bool {
        self.mend(); self.claim(0.0); let Some(k) = self.find(id) else { return false }; let t = &self.trains[k]; if t.torn() { return false; }
        let end = t.path[t.tail]; let mut way = vec![end]; if !self.behind(&mut way, long(n) - (t.pos - end.at)) || self.taken(id, &way) { return false; }
        way.reverse(); way.pop(); let add: f32 = way.iter().map(Step::len).sum(); let t = &mut self.trains[k]; t.pos += add - end.at; t.path.splice(..t.tail, way); t.measure(); t.carts = n; t.nose = 0; t.grant = 0; t.trim(&self.cells); self.claim(0.0); true
    }
    fn send(&mut self, id: i64, x: i32, y: i32) {
        let Some(k) = self.find(id) else { return }; let t = &mut self.trains[k]; t.goal = Some((x, y)); t.aside = None; t.runs = true; t.seek = true; t.balk = false; t.retry = 0.0; t.said = Said::Fine;
        let Some(trip) = t.last.filter(|&a| a != (x, y)).map(|a| (a, (x, y))) else { return }; if self.trips.contains(&(trip, id)) { return; }
        self.stale |= !self.trips.iter().any(|t| t.0 == trip); self.trips.push((trip, id)); let mut own = self.trips.iter().enumerate().filter(|t| t.1.1 == id); let first = own.next().unwrap().0; if own.count() >= LEGS { self.trips.remove(first); }
    }
    fn halt(&mut self, id: i64) { if let Some(k) = self.find(id) { let t = &mut self.trains[k]; t.goal = None; t.aside = None; t.runs = false; t.seek = false; t.balk = false; t.said = Said::Fine; } }
    fn reins(&mut self, id: i64, on: bool) {
        let Some(k) = self.find(id) else { return }; self.halt(id); let t = &mut self.trains[k]; if t.reins == on { return; } (t.reins, t.throttle, t.side, t.back) = (on, 0.0, 0, 0.0); if !on || !t.stand() && need(t.v) > 1.0 { return; }
        // Where it was going is forgotten, so that the next switch is the driver's.
        t.place(); let e = if t.pos <= t.path[t.nose].mid() + 0.01 { t.nose } else { (t.nose + 1).min(t.path.len() - 1) }; if e + 1 == t.path.len() { return; }
        t.path.truncate(e + 1); let s = t.path[e]; t.bend(e, through(&self.cells, s.slot, s.i)); t.trim(&self.cells);
    }

    // ------------------------------------------------------------ whose block is whose
    /// Everybody holds what is under it and what it cannot stop before any more. After that those get on who have waited longest.
    fn claim(&mut self, dt: f32) {
        let Rails { cells, trains, held, room, cover, covered, order, .. } = self; for k in covered.drain(..) { cover[k as usize] = 0; } held.fill(0); let block = |s: &Step| cells[s.slot as usize].block as usize;
        for t in trains.iter_mut() {
            t.place(); t.under = 0; let (a, b) = (t.index(t.pos - t.long() - 1.0, t.tail), t.index(t.pos + need(t.v), t.nose)); t.grant = t.grant.clamp(b + 1, t.path.len());
            for s in t.path[a..=b].iter().filter(|s| s.slot != NONE) { let h = &mut held[block(s)]; if *h == 0 { *h = t.id; } else if *h != t.id && t.under == 0 { t.under = *h; } }
            spread(t, a, cover, covered);
        }
        for t in trains.iter_mut() { // what was granted before stays, unless a change of track gave it to somebody who is in there
            let b = t.index(t.pos + need(t.v), t.nose) + 1; if !t.wants() { t.grant = b; continue; }
            for k in b..t.grant { let s = &t.path[k]; if s.slot != NONE && [0, t.id].contains(&held[block(s)]) { held[block(s)] = t.id; continue; } t.grant = k; while t.grant > b && cells[t.path[t.grant - 1].slot as usize].beacon { t.grant -= 1; held[block(&t.path[t.grant])] = 0; } break; }
        }
        if dt <= 0.0 { return; }
        order.clear(); order.extend(0..trains.len()); order.sort_unstable_by(|&a, &b| trains[b].wait.total_cmp(&trains[a].wait).then(a.cmp(&b)));
        for &n in order.iter() {
            let t = &mut trains[n]; t.deny = 0; if !t.wants() { t.wait = 0.0; continue; } let v = t.v + UP * dt; let reach = t.pos + need(v) + v * dt + 2.0;
            while t.grant < t.path.len() && t.path[t.grant].at < reach {
                // A lamp's own tile only together with what lies behind it: nobody stands on a lamp and bars both sides.
                // A block round a switch without room for anybody only together with the next one, or it stands there across everybody's track. On a wide net,
                // where all share the track at the ends, also one that is only too short for this one.
                let (a, lit) = (t.grant, |s: &Step| s.slot != NONE && cells[s.slot as usize].beacon); let mut b = a; while b + 1 < t.path.len() && lit(&t.path[b]) { b += 1; }
                while t.path[b].slot != NONE {
                    let mut e = b; while e + 1 < t.path.len() && t.path[e + 1].slot != NONE && !lit(&t.path[e + 1]) { e += 1; } if e + 1 >= t.path.len() || t.path[e + 1].slot == NONE || room[block(&t.path[b])] && (!t.wide || t.path[e].end() - t.path[b].at >= t.long()) || !t.path[b..=e].iter().any(|s| cells[s.slot as usize].mask().count_ones() == 3) { break; }
                    b = e + 1; while b + 1 < t.path.len() && lit(&t.path[b]) { b += 1; }
                }
                while b > a && t.path[b].slot == NONE { b -= 1; } if t.path[a].slot == NONE { break; }
                let other = |s: &&Step| ![0, t.id].contains(&held[block(s)]); let mut way = t.path[a..=b].iter(); if let Some(s) = if t.wide { way.rfind(other) } else { way.find(other) } { t.deny = held[block(s)]; break; } // the last one, for who is on the track that all share changes
                for s in &t.path[a..=b] { held[block(s)] = t.id; } t.grant = b + 1;
            }
            if t.deny != 0 { t.wait += dt; } else { t.wait = 0.0; }
        }
    }

    // ------------------------------------------------------------ movement
    /// One chariot for one moment, by its goal or by its reins.
    fn drive(&mut self, n: usize, dt: f32) {
        let t = &self.trains[n]; let id = t.id;
        // Two in one block after a change of track: the lower number goes first, except when it is the other one that stands in its way.
        let yields = t.under != 0 && self.find(t.under).is_some_and(|j| { let o = &self.trains[j]; o.wants() && !(o.look == id && t.look != o.id) });
        let Rails { cells, trains, cover, covered, events, .. } = self; let t = &mut trains[n];
        if t.turn > 0.0 { if !t.still { t.turn -= dt; if t.turn <= 0.0 { t.turn = 0.0; t.swap(cells); t.seek = t.goal.is_some(); } } return; }
        let broken = t.torn();
        if broken && t.said != Said::Broken { t.said = Said::Broken; events.extend([id as i32, 6, 0]); } else if !broken && t.said == Said::Broken { t.said = Said::Fine; t.told = false; t.seek = t.goal.is_some(); }
        if t.stand() && !broken && !t.still {
            if t.reins && t.throttle < 0.0 { t.back += dt; if t.back >= REIN { t.back = f32::MIN; t.round = true; } } else if t.throttle >= 0.0 { t.back = 0.0; }
            if t.round { t.round = false; t.turn = TURN; return; } if t.balk { t.balk = false; t.seek = true; }
        }
        if t.goal.is_some() { t.late += dt; }
        if t.reins && !broken { grow(cells, t, dt); }
        let end = t.path[t.path.len() - 1]; let (mut w, mut by) = (end.mid() - t.pos, 0); if t.grant < t.path.len() { let b = t.path[t.grant].at - 1.0 - t.pos; if b < w { (w, by) = (b, t.deny); } }
        t.look = 0; for s in t.path[t.nose + 1..].iter() { if s.at - t.pos > SIGHT { break; } if s.slot == NONE { continue; } let c = cover[s.slot as usize]; if c != 0 && c != id { t.look = c; let b = s.at - GAP - t.pos; if b < w { (w, by) = (b, c); } break; } }
        if yields { (w, by) = (0.0, t.under); } t.way_left = if broken { 0.0 } else { w.max(0.0) }; let wants = t.wants() || t.reins && t.throttle < 0.0;
        let mut want = if broken || yields || t.still || t.round || !t.reins && !wants { 0.0 } else if !t.reins { TOP } else if t.throttle > 0.0 { TOP * t.throttle.min(1.0) } else if t.throttle < 0.0 { 0.0 } else { (t.v - COAST * dt).max(0.0) };
        want = want.min(brake(w, 0.0, dt)); let first = t.index(t.pos - 6.0, t.nose);
        for s in &t.path[first..] { let d = s.at - t.pos; if d > need(TOP) + 2.0 { break; } if s.i != s.o { want = want.min(if d > 0.0 { brake(d, BEND, dt) } else { BEND }); } }
        let was = t.v; t.v = want.clamp((t.v - DOWN * dt).max(0.0), t.v + UP * dt); if t.v < 0.01 && want < 0.01 { t.v = 0.0; } t.pos += t.v * dt; t.run += t.v * dt; t.place(); spread(t, t.tail, cover, covered);
        if !t.still && t.aside == Some((end.x, end.y)) && t.nose + 1 == t.path.len() && end.mid() - t.pos < 0.05 && t.stand() { t.aside = None; t.eased = true; t.level = 0; t.seek = true; return; }
        if !t.still && t.aside.is_none() && t.goal == Some((end.x, end.y)) && t.nose + 1 == t.path.len() && end.mid() - t.pos < 0.05 && was <= DOWN * dt { t.pos = t.pos.max(end.mid()); t.v = 0.0; t.last = t.goal; t.goal = None; t.seek = false; (t.meek, t.tried, t.eased, t.level, t.late) = (false, false, false, 0, 0.0); t.said = Said::Fine; events.extend([id as i32, 1, 0]); return; }
        if t.stand() && by != 0 && (w < 0.3 || yields) && t.wants() { if t.said != Said::Waits(by) { t.said = Said::Waits(by); t.retry = 0.0; events.extend([id as i32, 4, by as i32]); } }
        else if t.v > 0.1 && matches!(t.said, Said::Waits(_)) { t.said = Said::Fine; events.extend([id as i32, 5, 0]); }
        if t.stand() && t.goal.is_some() && matches!(t.said, Said::Waits(_) | Said::NoWay) { t.retry += dt; if t.retry >= AGAIN { t.retry = 0.0; t.seek = true; } }
    }
    fn tick(&mut self, dt: f32) {
        self.mend(); self.events.clear(); let n = (dt / 0.1001).ceil().max(1.0); let dt = dt / n;
        for _ in 0..n as usize { self.claim(dt); for k in 0..self.trains.len() { self.drive(k, dt); } }
        self.search(); for t in &mut self.trains { warm(t, dt * n); if !t.told { t.told = true; self.events.extend([t.id as i32, 2, 0]); } }
    }

    // ------------------------------------------------------------ ways
    fn search(&mut self) {
        let mut left = STATES; while left > 0 { if self.seek.who == 0 && !self.begin() { return; } if self.look_about(&mut left) { self.decide(); self.seek.who = 0; } }
    }
    /// Those who wait for one another in a ring, when this one stands in it or waits for one of them. Empty when it will get on.
    fn ring(&self, k: usize) -> Vec<usize> {
        let mut all = vec![k]; loop { let Said::Waits(o) = self.trains[all[all.len() - 1]].said else { return vec![] }; let Some(j) = self.find(o) else { return vec![] }; if let Some(n) = all.iter().position(|&a| a == j) { all.drain(..n); return all; } all.push(j); }
    }
    /// They would wait for ever, so one of them gives way: who has begun to, else who arrived last, or has more of its way against the others. Who tried in vain
    /// is left out. When all of them have, those behind them make room, and then it begins again.
    fn gives_way(&mut self, ring: &[usize]) -> usize {
        let mut all: Vec<usize> = (0..self.trains.len()).filter(|&j| self.ring(j).iter().any(|a| ring.contains(a))).collect();
        if all.iter().all(|&j| self.trains[j].tried) { for &j in &all { self.trains[j].tried = false; } } all.retain(|&j| !self.trains[j].tried);
        let against = |j: usize| { let t = &self.trains[j]; t.path[t.nose..t.path.len() - 1].iter().filter(|s| s.slot != NONE && self.round.wrong[s.slot as usize] >> s.o & 1 == 1).count() };
        *all.iter().max_by_key(|&&j| (ring.contains(&j), self.trains[j].meek, Reverse(self.trains[j].late.to_bits()), against(j), j)).unwrap()
    }
    /// What those want who wait for this one, straight or behind one another: at most so many blocks of their ways.
    fn wanted(&mut self, k: usize, most: usize) {
        self.seek.bar.clear(); self.seek.bar.resize(self.held.len(), false); let id = self.trains[k].id;
        for (j, t) in self.trains.iter().enumerate() {
            let mut o = t.said; let mut n = 0; while let Said::Waits(w) = o { if w == id || n > 16 { break; } n += 1; o = self.find(w).map_or(Said::Fine, |w| self.trains[w].said); } if j == k || !matches!(o, Said::Waits(w) if w == id) { continue; }
            let mut n = 0; let mut last = NONE; for s in t.path[t.nose..].iter().filter(|s| s.slot != NONE) { let c = &self.cells[s.slot as usize]; if s.at > t.pos && c.block != last && !c.beacon { last = c.block; n += 1; if n > most { break; } } self.seek.bar[c.block as usize] = true; }
        }
    }
    /// On a wide net: which stretches others are on or about to come to, and out of which of them they come against the way round. `goal`: the stretch it wants to.
    fn look(&mut self, k: usize, goal: u32) {
        let (round, q) = (&self.round, &mut self.seek); q.busy.resize(round.stretch.len() + 1, false); q.back.clear(); q.back.resize(round.stretch.len() + 1, false);
        for (j, t) in self.trains.iter().enumerate() {
            if j == k || !t.runs { continue; } let p = &t.path; for i in t.tail..p.len() {
                if p[i].slot == NONE || p[i].at >= t.pos + AHEAD { continue; } let on = round.stretch[p[i].slot as usize] as usize; if t.goal.is_none() && i <= t.nose { q.busy[on] = true; continue; }
                if i + 1 == p.len() || p[i + 1].slot == NONE { q.busy[on] |= !q.back[on]; continue; } let on = on.max(round.stretch[p[i + 1].slot as usize] as usize);
                if round.against(&self.cells, p[i].slot, p[i].o, p[i + 1].slot, true) { q.back[on] = true; } else { q.busy[on] = true; }
            }
        }
        q.busy[0] = false; q.back[0] = false; let t = &self.trains[k]; let free = |s: u32| if q.busy[s as usize] { 0 } else { s }; (q.home, q.off) = (free(goal), [t.nose, t.tail].map(|i| free(round.stretch[t.path[i].slot as usize])));
    }
    fn begin(&mut self) -> bool {
        let n = self.trains.len(); let Some(k) = (0..n).map(|k| (self.seek.next + k) % n).find(|&k| { let t = &self.trains[k]; t.seek && t.goal.is_some() && !t.still && !t.reins && !t.round && t.turn <= 0.0 && !t.torn() }) else { return false };
        if self.stale && self.trains.iter().filter(|t| t.runs).count() > 1 {
            let Rails { trips, trains, .. } = self; trips.retain(|t| trains.iter().any(|o| o.id == t.1)); let trips: Vec<Trip> = trips.iter().map(|t| t.0).collect(); self.stale = false; self.round = Round::new(&self.cells, &self.room, &trips);
        }
        let all = self.ring(k); let mut shun = false; let mut level = 0; let (id, late) = (self.trains[k].id, self.trains[k].late);
        if !all.is_empty() {
            if self.gives_way(&all) != k { if self.trains[k].leads() { self.trains[k].seek = false; self.seek.next = (k + 1) % n; return self.begin(); } } else { shun = true; self.trains[k].meek = true; level = self.trains[k].level; }
        } else if !self.trains[k].eased && self.trains[k].stand() && self.trains.iter().any(|t| t.said == Said::Waits(id) && t.late > PATIENCE && t.late > late) { level = self.trains[k].level.max(1); }
        if level > 0 { self.wanted(k, [usize::MAX, 2, 1][level as usize - 1]); } self.seek.level = level;
        let net = |t: &Train| self.round.net[t.path[t.nose].slot as usize]; let crowd = !self.stale && self.trains.iter().enumerate().any(|(j, t)| j != k && t.runs && !t.torn() && net(t) == net(&self.trains[k]));
        self.seek.busy.clear(); self.seek.wide = false; if crowd {
            let part = net(&self.trains[k]) as usize; let many = self.trains.iter().filter(|t| t.runs && !t.torn() && net(t) as usize == part).count() as u32; let lanes = self.round.lanes[part]; self.seek.tight = self.round.rooms[part] < many * EASY; self.seek.wide = lanes >= LANES && lanes * 2 >= many * 3;
            let goal = self.trains[k].goal.and_then(|g| self.tiles.get(&g)).map_or(0, |&g| self.round.stretch[g as usize]); if self.seek.wide { self.look(k, goal); } else {
                let q = &mut self.seek; q.busy.extend(self.held.iter().map(|&h| h != 0 && h != id)); (q.home, q.off) = (goal, [0; 2]);
                for (j, t) in self.trains.iter().enumerate() { if j != k && t.runs { for s in t.path[t.nose..].iter().take_while(|s| s.at < t.pos + AHEAD).filter(|s| s.slot != NONE) { q.busy[self.cells[s.slot as usize].block as usize] = true; } } }
                if !q.tight { for c in &self.cells { if c.live && c.mask().count_ones() == 3 { q.busy[c.block as usize] = false; } } } // everybody comes by there
                else if self.cells.iter().zip(&self.round.stretch).any(|(c, &s)| s == goal && c.live && q.busy[c.block as usize]) { q.home = 0; }
            }
        }
        self.trains[k].wide = self.seek.wide; self.seek.pass.clear(); self.seek.pass.resize(self.held.len(), false);
        if level > 0 && self.seek.wide { // who runs on is soon gone, and the track of all is never free
            for t in self.trains.iter().filter(|t| t.id != id && t.runs && t.said == Said::Fine && t.goal.is_some() && !t.still && t.turn <= 0.0) { for s in t.path[t.tail..].iter().take_while(|s| s.at < t.pos + AHEAD).filter(|s| s.slot != NONE) { let b = self.cells[s.slot as usize].block as usize; self.seek.pass[b] |= self.held[b] == t.id; } }
        }
        let t = &mut self.trains[k]; t.seek = false; t.aside = None; let goal = t.goal.unwrap(); let q = &mut self.seek; q.next = (k + 1) % n; q.shun = shun; q.long = t.long() as u32 + 3; q.goal = self.tiles.get(&goal).copied().unwrap_or(NONE); q.crowd = crowd;
        // While it runs, a new way can only branch off where it could still stop.
        let sure = t.pos + need(t.v) + t.v * 0.5 + 1.0; let mut base = t.nose; if !t.stand() { while base + 1 < t.path.len() && t.path[base].at < sure && t.path[base + 1].slot != NONE { base += 1; } }
        (q.who, q.rev, q.base, q.best, q.last) = (t.id, t.rev, base, u32::MAX, NONE); q.heap.clear(); let size = self.cells.len() * 4; if q.seen.len() < size { q.seen.resize(size, 0); q.cost.resize(size, 0); q.far.resize(size, 0); q.deep.resize(size, 0); q.from.resize(size, NONE); }
        q.gen = q.gen.wrapping_add(1); if q.gen == 0 { q.seen.fill(0); q.gen = 1; } if q.goal == NONE && level == 0 { return true; }
        let s = t.path[base]; let early = base > t.nose || t.pos <= s.mid() + 0.01; q.lock = [(FRONT, if early { 255 } else { s.o }), (TAIL, 255)]; q.reach(s.slot * 4 + s.i as u32, 0, 0, 0, FRONT); if level == 0 && (early || t.stand()) && s.slot == q.goal { q.best = 0; q.last = FRONT; }
        if t.stand() { // the other way round: its tail would be its nose
            let s = t.path[t.tail]; let early = t.pos - t.long() >= s.mid() - 0.01; q.lock[1].1 = if early { 255 } else { back(s.i) }; let round = if crowd { LAST } else { ROUND }; q.reach(s.slot * 4 + back(s.o) as u32, round, 0, 0, TAIL); if level == 0 && s.slot == q.goal && q.best > round { q.best = round; q.last = TAIL; }
        }
        true
    }
    /// Looks at up to `left` states. True when the best way is known, or that there is none.
    fn look_about(&mut self, left: &mut usize) -> bool {
        let Rails { cells, held, cover, round, seek: q, .. } = self;
        while *left > 0 {
            let Some(Reverse((cost, node))) = q.heap.pop() else { return true }; if cost >= q.best { return true; } if cost > q.cost[node as usize] { continue; } *left -= 1;
            let (slot, i) = (node / 4, (node % 4) as u8); let c = cells[slot as usize]; if q.level > 0 && q.deep[node as usize] >= q.long && !c.beacon { (q.goal, q.best, q.last, q.enter) = (slot, cost, q.from[node as usize], i); return true; } let lock = q.lock.iter().find(|l| l.0 == q.from[node as usize]).map_or(255, |l| l.1);
            for o in 0..4u8 {
                if if lock != 255 { o != lock || c.n[o as usize] == NONE } else { !may(&c, i, o) } { continue; } let k = c.n[o as usize]; let far = q.far[node as usize]; let cost = cost.saturating_add(if o == i { 2000 } else { 1571 } + q.toll(&c, &cells[k as usize], cover[k as usize], held, far) + q.astray(cells, round, slot, o, k)); let far = far + 2;
                if q.level > 0 { let b = cells[k as usize].block as usize; let pass = q.pass[b]; if !pass && (![0, q.who].contains(&held[b]) || ![0, q.who].contains(&cover[k as usize])) { continue; } let deep = if pass || q.bar[b] { 0 } else { q.deep[node as usize] + 2 }; q.reach(k * 4 + o as u32, cost, far, deep, node); continue; }
                if k == q.goal && cost < q.best { (q.best, q.last, q.enter) = (cost, node, o); } q.reach(k * 4 + o as u32, cost, far, 0, node);
            }
        }
        false
    }
    fn decide(&mut self) {
        let Some(k) = self.find(self.seek.who) else { return }; let Rails { cells, trains, held, cover, round, seek: q, events, .. } = self; let t = &mut trains[k]; if t.goal.is_none() { return; } if t.rev != q.rev || t.turn > 0.0 { t.seek = true; return; } let leads = t.leads() && t.said != Said::NoWay;
        // To give way it goes the other way round, or steps aside for a moment, out of all their ways or at least of the next blocks.
        if q.shun && q.level == 0 && q.best >= FACED || q.level > 0 && q.last == NONE { t.level = q.level + 1; t.seek = true; if t.level > if t.wide { 2 } else { 3 } { t.level = 0; t.meek = false; if q.shun { t.tried = true; t.seek = !leads; } else { t.eased = true; } } return; }
        if q.last == NONE { if leads { return; } if !t.stand() { t.balk = true; } else if t.said != Said::NoWay { t.said = Said::NoWay; t.retry = 0.0; events.extend([t.id as i32, 3, 0]); } return; }
        // From the goal back to where the way began.
        q.found.clear(); let mut root = q.last; if root < TAIL { q.found.push((q.goal, q.enter)); while q.from[root as usize] < TAIL { q.found.push((root / 4, (root % 4) as u8)); root = q.from[root as usize]; } root = q.from[root as usize]; }
        if q.level == 0 && !q.shun && leads { // the way it has is as good, or it would have to change while it runs
            let mut was = 0u32; for (n, s) in t.path[q.base..].windows(2).enumerate() { was = was.saturating_add(if s[0].i == s[0].o { 2000 } else { 1571 } + q.toll(&cells[s[0].slot as usize], &cells[s[1].slot as usize], cover[s[1].slot as usize], held, n as u32 * 2) + q.astray(cells, round, s[0].slot, s[0].o, s[1].slot)); }
            if !t.stand() || q.best + 1000 >= was { return; }
        }
        if root == TAIL { t.turn = TURN; if t.said == Said::NoWay { t.said = Said::Fine; } return; }
        let b = q.base; let s = t.path[b]; if !t.stand() && t.pos + need(t.v) > s.at && b + 1 < t.path.len() { t.seek = true; return; } // it has run too far meanwhile
        t.path.truncate(b + 1); t.grant = t.grant.min(b + 1); for &(slot, h) in q.found.iter().rev() { let e = t.path.len() - 1; t.bend(e, h); t.path.push(step(cells, slot, h, h)); } let e = t.path.len() - 1; let s = t.path[e]; t.bend(e, through(cells, s.slot, s.i));
        t.balk = false; t.said = Said::Fine; if q.level > 0 { let c = &cells[q.goal as usize]; t.aside = Some((c.x, c.y)); } if q.shun { t.level = 0; t.meek = false; } let old = t.pos - t.path[t.nose].at; let nose = t.nose; t.measure(); t.pos = t.path[nose].at + old; t.trim(cells);
    }

    // ------------------------------------------------------------ the client's side
    fn follow(&mut self, id: i64, carts: usize, rev: i32, (x, y): (i32, i32), way: &[u8]) -> bool {
        self.mend(); let mut path = Vec::with_capacity(way.len() + 1); let (mut x, mut y) = (x, y); let mut i = way.first().map_or(0, |h| h & 3); let mut whole = true;
        for n in 0..=way.len() { let slot = self.slot(x, y); whole &= slot != NONE; let o = way.get(n).map_or(through(&self.cells, slot, i), |h| h & 3); if n == 0 { i = back(through(&self.cells, slot, back(o))); } path.push(Step { x, y, slot, i, o, at: 0.0 }); i = o; x += DIRS[o as usize].0; y += DIRS[o as usize].1; }
        let k = match self.find(id) { Some(k) => k, None => { self.enter(Train { id, heat: 1.0, fresh: true, ..Default::default() }); self.find(id).unwrap() } }; let t = &mut self.trains[k]; let old = std::mem::replace(&mut t.path, path);
        t.carts = carts; t.rev = rev; t.told = true; t.grant = 0; t.measure(); t.age = 9.0;
        // It stays where it is seen, if that place is on the new way too.
        let at = old.get(t.nose).copied(); let same = at.and_then(|s| t.path.iter().position(|n| (n.x, n.y, n.i) == (s.x, s.y, s.i)).map(|n| (n, s)));
        if let Some((n, s)) = same {
            t.pos = t.path[n].at + (t.pos - s.at) * t.path[n].len() / s.len(); t.nose = n; if t.pos < t.long() - 2.0 { t.fresh = true; }
            // What the driver chose at the next switch and the host has not heard of yet
            if t.mine { let e = t.path[t.path.len() - 1]; if let Some(m) = old.iter().rposition(|o| (o.x, o.y, o.i) == (e.x, e.y, e.i)) { if m + 1 < old.len() { let e = t.path.len() - 1; t.bend(e, old[m].o); t.path.extend_from_slice(&old[m + 1..]); t.measure(); } } }
        } else { t.fresh = true; t.turn = 0.0; }
        if t.fresh { t.pos = t.long().min(t.path[t.path.len() - 1].mid()); t.nose = 0; } t.place(); if let Some((r, d, v)) = t.early.take() { if r == rev { self.hear(id, r, d, v); } } whole
    }
    fn hear(&mut self, id: i64, rev: i32, dist: f32, speed: f32) {
        let Some(k) = self.find(id) else { return }; let t = &mut self.trains[k]; if !dist.is_finite() || !speed.is_finite() { return; } if rev != t.rev { t.early = Some((rev, dist, speed)); return; }
        (t.heard, t.pace, t.age) = (dist, speed, 0.0); if t.fresh || (dist - t.pos).abs() > 8.0 { t.pos = dist.clamp(0.0, t.path[t.path.len() - 1].end()); t.v = speed; t.fresh = false; t.place(); }
    }
    /// Everybody but `mine` moves as it was heard. Mine moves by its reins, and is only drawn gently to where the host has it.
    fn run(&mut self, dt: f32, mine: i64) {
        self.mend(); self.events.clear(); if let Some(k) = self.find(mine) { if !self.trains[k].reins { self.reins(mine, true); } } let n = (dt / 0.0501).ceil().clamp(1.0, 20.0); let dt = dt / n;
        for t in &mut self.trains { let m = t.id == mine; if t.mine && !m { t.reins = false; t.turn = 0.0; } t.mine = m; t.goes = !m && t.pace > 0.3; }
        for _ in 0..n as usize {
            self.claim(dt);
            for k in 0..self.trains.len() {
                let t = &mut self.trains[k]; t.age += dt; let end = t.path[t.path.len() - 1].mid();
                if t.mine { if t.age < 0.5 && t.turn <= 0.0 { t.pos = (t.pos + (t.heard + t.pace * t.age - t.pos) * 0.5 * dt).min(end); t.place(); } self.drive(k, dt); continue; }
                let to = (t.heard + t.pace * t.age.min(1.0)).min(end.max(t.heard)); let go = if t.age > 8.0 { 0.0 } else { (if to < end { t.pace } else { 0.0 }) + (to - t.pos) * 2.0 }; t.pos += go * dt; t.run += go * dt; t.v = t.pace; t.place();
            }
        }
        for t in &mut self.trains { warm(t, dt * n); t.told = true; }
    }
    /// The first car within `r` of a point: whose, which, metres to its right, metres ahead of its middle, speed.
    fn touch(&self, x: f32, y: f32, r: f32) -> Option<(i64, usize, f32, f32, f32)> {
        for t in &self.trains { for n in 0..=t.carts {
            let (cx, cy, fx, fy) = t.car(n); let (dx, dy) = (x - cx, y - cy); let (along, side) = (dx * fx + dy * fy, dy * fx - dx * fy); let (wide, before, after) = if n == 0 { (1.2, 4.6, 1.4) } else { (1.1, 1.8, 1.8) };
            if side.abs() < wide + r && along < before + r && along > -after - r { return Some((t.id, n, side, along, t.v)); }
        } }
        None
    }
}
impl Seek {
    /// What it costs besides metres to come from one tile onto the next.
    fn toll(&self, a: &Cell, b: &Cell, over: i64, held: &[i64], far: u32) -> u32 { let h = held[b.block as usize]; if far > NEAR { 0 } else if self.shun && (![0, self.who].contains(&over) || a.block != b.block && ![0, self.who].contains(&h)) { FACED } else if a.block != b.block && h != 0 && h != self.who { if self.crowd { BUSY } else { BLOCKED } } else { 0 } }
    /// What it costs to leave tile `a` by heading `o`, onto tile `b`, when that is against the way round. Where blocks are few: too much, but on the stretch
    /// where its goal is while nobody else goes there, and on a wide net also where it stands. Where there are enough, little while nobody else is about.
    /// On a wide net it pays as well for a stretch out of which somebody comes against the way.
    fn astray(&self, cells: &[Cell], round: &Round, a: u32, o: u8, b: u32) -> u32 {
        if !self.crowd { return 0; } let (from, to) = (&cells[a as usize], &cells[b as usize]); let ends = [a, b].map(|k| round.stretch[k as usize]); let on = ends[0].max(ends[1]); let same = from.block == to.block;
        if !round.against(cells, a, o, b, self.wide) { return if self.wide && !same && self.back[on as usize] { WRONG } else { 0 }; }
        if self.tight && !ends.iter().any(|s| *s != 0 && (*s == self.home || self.off.contains(s))) { return WRONG; }
        let busy = self.busy[if self.wide { on } else if from.mask().count_ones() == 3 { to.block } else { from.block } as usize];
        (if same { 0 } else if busy { WRONG } else { LONE }) + if b == self.goal { SPOT } else { 0 }
    }
    fn reach(&mut self, node: u32, cost: u32, far: u32, deep: u32, from: u32) { let n = node as usize; if self.seen[n] == self.gen && self.cost[n] <= cost { return; } self.seen[n] = self.gen; self.cost[n] = cost; self.far[n] = far; self.deep[n] = deep; self.from[n] = from; self.heap.push(Reverse((cost, node))); }
}
/// Marks the tiles from step `a` to where the train can stop. A little more, so that nobody passes close by its horses on a switch.
fn spread(t: &Train, a: usize, cover: &mut [i64], covered: &mut Vec<u32>) { let b = t.index(t.pos + need(t.v) + 0.7, t.nose); for s in t.path[a..=b].iter().filter(|s| s.slot != NONE) { let c = &mut cover[s.slot as usize]; if *c == 0 { *c = t.id; covered.push(s.slot); } } }
/// Under reins the way grows ahead of the noses. At a switch only when it has to be known, so that there is time to choose.
fn grow(cells: &[Cell], t: &mut Train, dt: f32) {
    let v = t.v + UP * dt; let far = need(v) + v * dt + 4.0; if t.path[t.path.len() - 1].mid() - t.pos >= far { return; } let mut any = false;
    loop {
        let e = t.path.len() - 1; let s = t.path[e]; if s.slot == NONE || s.mid() - t.pos > far + 30.0 { break; } if e == t.nose && t.pos > s.mid() + 0.01 && s.o == s.i && cells[s.slot as usize].n[s.o as usize] == NONE { break; }
        let c = &cells[s.slot as usize]; let ways = (0..4u8).filter(|&o| may(c, s.i, o)).count(); if ways == 0 || ways > 1 && s.at - t.pos > far { break; }
        let side = (s.i as i8 + t.side).rem_euclid(4) as u8; let Some(o) = (if t.side != 0 && may(c, s.i, side) { Some(side) } else if may(c, s.i, s.i) { Some(s.i) } else if ways == 1 { (0..4u8).find(|&o| may(c, s.i, o)) } else { None }) else { break };
        t.bend(e, o); let k = c.n[o as usize]; let mut n = step(cells, k, o, through(cells, k, o)); n.at = t.path[e].end(); t.path.push(n); any = true;
    }
    if any && !t.mine { t.trim(cells); }
}
/// The fire goes down and comes back slowly.
fn warm(t: &mut Train, dt: f32) { let to = if t.low { 0.25 } else { 1.0 }; t.heat += (to - t.heat) * (dt * 1.5).min(1.0); }

// ---------------------------------------------------------------- what is seen of it
const RAIL: f32 = 0.12; // the wheels stand this high over the ground
const WHEEL: f32 = 0.55; const SMALL: f32 = 0.8; // radius of a wheel, and those of a cart beside it
/// A place in the world: right, up, back and where.
#[derive(Clone, Copy)]
struct Frame { r: Vector3, u: Vector3, b: Vector3, o: Vector3 }
impl Frame {
    fn at(&self, p: Vector3) -> Frame { Frame { o: self.o + self.r * p.x + self.u * p.y + self.b * p.z, ..*self } }
    /// Rolls forward about its axle.
    fn roll(&self, a: f32) -> Frame { let (s, c) = a.sin_cos(); Frame { u: self.u * c - self.b * s, b: self.b * c + self.u * s, ..*self } }
    fn size(&self, x: f32, y: f32) -> Frame { Frame { r: self.r * x, u: self.u * y, b: self.b * x, ..*self } }
    fn put(&self, to: &mut Vec<f32>, c: [f32; 4]) { let (r, u, b, o) = (self.r, self.u, self.b, self.o); to.extend_from_slice(&[r.x, u.x, b.x, o.x, r.y, u.y, b.y, o.y, r.z, u.z, b.z, o.z, c[0], c[1], c[2], c[3]]); }
}
/// Chariot, wheel, horse, leg, cart, cartwheel, load: a transform and [phase of the gait, heat, seed, load] each. All models look to -Z and stand at y = 0,
/// but wheels turn about their middle, and a leg hangs down from its shoulder.
fn draw(t: &Train, clock: f32, ground: &dyn Fn(f32, f32) -> f32, out: &mut [Vec<f32>; 7]) {
    let gait = t.run * 0.9; let go = (t.v / 6.0).clamp(0.0, 1.0); let seed = (t.id as f32 * 0.618).fract();
    let frame = |behind: f32| {
        let (x, y, fx, fy) = t.stands(behind); let (a, b) = (ground(x + fx * AXLE, y + fy * AXLE), ground(x - fx * AXLE, y - fy * AXLE)); let f = Vector3::new(fx, (a - b) / (2.0 * AXLE), fy).normalized(); let r = Vector3::new(-fy, 0.0, fx);
        Frame { r, u: r.cross(f), b: -f, o: Vector3::new(x, (a + b) * 0.5 + RAIL, y) }
    };
    let c = [gait, t.heat, seed, t.load]; let f = frame(CHARIOT); f.put(&mut out[0], c); for x in [-0.95, 0.95] { f.at(Vector3::new(x, WHEEL, 0.0)).roll(t.run / WHEEL).put(&mut out[1], c); }
    let f = frame(HORSES);
    for (n, x) in [-0.55f32, 0.55].into_iter().enumerate() {
        // Side by side but not in step. Standing they breathe and shift a little.
        let p = gait + n as f32 * 1.1; let c = [p, t.heat, (seed + n as f32 * 0.37).fract(), t.load]; let lift = go * 0.09 * (p.sin() + 1.0) + (1.0 - go) * 0.012 * (clock * 1.7 + n as f32 * 2.0 + seed * 6.0).sin(); let h = f.at(Vector3::new(x, lift, 0.0)).roll(go * 0.07 * (p + 0.9).sin()); h.put(&mut out[2], c);
        for (k, (lx, lz, after)) in [(-0.17, -0.62, 0.0), (0.17, -0.62, 0.7), (-0.17, 0.62, 3.0), (0.17, 0.62, 3.7f32)].into_iter().enumerate() { let q = p + after; let q = [q, t.heat, c[2], k as f32]; h.at(Vector3::new(lx, 1.05, lz)).roll(-go * 0.75 * q[0].sin()).put(&mut out[3], q); }
    }
    for n in 1..=t.carts { let f = frame(middle(n)); f.put(&mut out[4], c); for x in [-0.9, 0.9] { f.at(Vector3::new(x, WHEEL * SMALL, 0.0)).roll(t.run / (WHEEL * SMALL)).size(SMALL, SMALL).put(&mut out[5], c); } if t.load > 0.0 { f.size(1.0, t.load.max(0.15)).put(&mut out[6], c); } }
}

/// Track, ways, blocks and movement for the rules and for the picture. One of these stands in every `Factory`.
#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeRails { r: Rails, bufs: [Vec<f32>; 7] }

#[godot_api]
impl NativeRails {
    #[func] fn lay(&mut self, x: i64, y: i64, beacon: bool) { self.r.lay(x as i32, y as i32, beacon); }
    #[func] fn lift(&mut self, x: i64, y: i64) { self.r.lift(x as i32, y as i32); }
    #[func] fn has_rail(&self, x: i64, y: i64) -> bool { self.r.slot(x as i32, y as i32) != NONE }
    /// Bit `1 << heading` for each neighbour it joins.
    #[func] fn mask(&self, x: i64, y: i64) -> i64 { self.r.mask(x as i32, y as i32) as i64 }
    /// (kind, quarter turns). 0 none, 1 end or alone, open to rot, 2 straight along rot, 3 curve from rot to rot + 1, 4 switch, rot is the side without track, 5 crossing.
    #[func] fn shape(&self, x: i64, y: i64) -> Vector2i { let (k, r) = self.r.shape(x as i32, y as i32); Vector2i::new(k, r) }
    #[func] fn block(&mut self, x: i64, y: i64) -> i64 { self.r.mend(); let k = self.r.slot(x as i32, y as i32); if k == NONE { -1 } else { self.r.cells[k as usize].block as i64 } }
    /// The chariot that holds the block of this tile. 0: nobody.
    #[func] fn holder(&mut self, x: i64, y: i64) -> i64 { let b = self.block(x, y); if b < 0 { 0 } else { self.r.held[b as usize] } }

    /// Sets a chariot with its noses on this tile. False when it has no room there or somebody holds the block.
    #[func] fn put(&mut self, id: i64, x: i64, y: i64, carts: i64) -> bool { self.r.put(id, x as i32, y as i32, carts.clamp(0, 4) as usize) }
    #[func] fn carts(&mut self, id: i64, n: i64) -> bool { self.r.carts(id, n.clamp(0, 4) as usize) }
    #[func] fn take_off(&mut self, id: i64) { self.r.trains.retain(|t| t.id != id); self.r.claim(0.0); }
    #[func] fn send(&mut self, id: i64, x: i64, y: i64) { self.r.send(id, x as i32, y as i32); }
    #[func] fn halt(&mut self, id: i64) { self.r.halt(id); }
    /// Head and tail change places, once it stands. Takes 2 s.
    #[func] fn turn(&mut self, id: i64) { if let Some(k) = self.r.find(id) { let t = &mut self.r.trains[k]; if t.turn <= 0.0 { t.round = true; } } }
    /// It brakes and stays, and forgets nothing.
    #[func] fn still(&mut self, id: i64, on: bool) { if let Some(k) = self.r.find(id) { self.r.trains[k].still = on; } }
    #[func] fn reins(&mut self, id: i64, on: bool) { self.r.reins(id, on); }
    /// What the driver wants: -1 to 1, and where to go at the next switch, -1 left, 0 ahead, 1 right.
    #[func] fn pull(&mut self, id: i64, throttle: f32, side: i64) { if let Some(k) = self.r.find(id) { let t = &mut self.r.trains[k]; t.throttle = if throttle.is_finite() { throttle.clamp(-1.0, 1.0) } else { 0.0 }; t.side = side.signum() as i8; } }
    /// The host's side. What happened, as triples [id, what, arg]: 1 arrived, 2 way changed, 3 no way, 4 waits for arg, 5 goes on, 6 way broken.
    #[func] fn tick(&mut self, dt: f32) -> PackedInt32Array { self.r.tick(dt); PackedInt32Array::from(self.r.events.as_slice()) }

    /// [metres along its way, speed, x, z, yaw, number of the way], the place is the chariot's middle.
    #[func] fn row(&self, id: i64) -> PackedFloat32Array { let Some(k) = self.r.find(id) else { return PackedFloat32Array::new() }; let t = &self.r.trains[k]; let (x, y, dx, dy) = t.car(0); PackedFloat32Array::from(&[t.pos, t.v, x, y, yaw(dx, dy), t.rev as f32][..]) }
    #[func] fn start(&self, id: i64) -> Vector2i { self.r.find(id).map_or(Vector2i::MAX, |k| { let s = &self.r.trains[k].path[0]; Vector2i::new(s.x, s.y) }) }
    /// One heading for each step of its way, from `start` on.
    #[func] fn way(&self, id: i64) -> PackedByteArray { self.r.find(id).map_or(PackedByteArray::new(), |k| { let p = &self.r.trains[k].path; PackedByteArray::from(p[..p.len() - 1].iter().map(|s| s.o).collect::<Vec<u8>>()) }) }
    /// Metres it may still run before something stops it.
    #[func] fn ahead(&self, id: i64) -> f32 { self.r.find(id).map_or(0.0, |k| self.r.trains[k].way_left) }

    /// A way as the host has it, also for a chariot nobody knew yet. True when there is track all along it.
    #[func] fn follow(&mut self, id: i64, carts: i64, rev: i64, start: Vector2i, way: PackedByteArray) -> bool { self.r.follow(id, carts.clamp(0, 4) as usize, rev as i32, (start.x, start.y), way.as_slice()) }
    /// Where the host has it on the way with this number. The first one is taken as it is, and so sets a chariot after loading.
    #[func] fn hear(&mut self, id: i64, rev: i64, dist: f32, speed: f32) { self.r.hear(id, rev as i32, dist, speed); }
    /// The client's side of `tick`. `mine`: the one whose reins this player has, 0 without.
    #[func] fn run(&mut self, dt: f32, mine: i64) { self.r.run(dt, mine); }
    /// Middle of a car and its yaw, as (x, z, yaw).
    #[func] fn car(&self, id: i64, n: i64) -> Vector3 { let Some(k) = self.r.find(id) else { return Vector3::ZERO }; let (x, y, dx, dy) = self.r.trains[k].car(n.clamp(0, 4) as usize); Vector3::new(x, y, yaw(dx, dy)) }
    /// Empty, or [id, car, metres to its right, metres ahead of its middle, speed] of the first car that touches a circle.
    #[func] fn touch(&self, p: Vector2, r: f32) -> PackedFloat32Array { self.r.touch(p.x, p.y, r).map_or(PackedFloat32Array::new(), |(id, n, side, along, v)| PackedFloat32Array::from(&[id as f32, n as f32, side, along, v][..])) }
    /// Whether it stands on track from its noses to its tail, and nobody else is there. For one that was read from a save.
    #[func] fn sits(&mut self, id: i64) -> bool { self.r.sits(id) }
    /// Whose cars stand on this tile. 0: nobody's.
    #[func] fn over(&self, x: i64, y: i64) -> i64 { self.r.trains.iter().find(|t| t.path[t.tail..=t.nose].iter().any(|s| (s.x as i64, s.y as i64) == (x, y))).map_or(0, |t| t.id) }
    /// Only for the picture: how full the carts are, 0 to 1, and whether the fire burns low.
    #[func] fn dress(&mut self, id: i64, load: f32, low: bool) { if let Some(k) = self.r.find(id) { let t = &mut self.r.trains[k]; t.load = load.clamp(0.0, 1.0); t.low = low; } }
    /// Seven buffers for MultiMeshes: chariot, wheel, horse, leg, cart, cartwheel, load. See `draw` for what a model has to be like.
    #[func] fn draw(&mut self, clock: f32, land: Gd<NativeTerrain>) -> VarArray {
        let l = land.bind(); for b in &mut self.bufs { b.clear(); } for t in &self.r.trains { draw(t, clock, &|x, z| l.height(x, z), &mut self.bufs); }
        let mut o = VarArray::new(); for b in &self.bufs { o.push(&PackedFloat32Array::from(b.as_slice()).to_variant()); } o
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn line(r: &mut Rails, x0: i32, y0: i32, x1: i32, y1: i32) { let (dx, dy) = ((x1 - x0).signum(), (y1 - y0).signum()); let (mut x, mut y) = (x0, y0); loop { r.lay(x, y, false); if (x, y) == (x1, y1) { break; } x += dx; y += dy; } }
    fn ring(r: &mut Rails, x: i32, y: i32, w: i32, h: i32) { line(r, x, y, x + w - 1, y); line(r, x + w - 1, y, x + w - 1, y + h - 1); line(r, x + w - 1, y + h - 1, x, y + h - 1); line(r, x, y + h - 1, x, y); }
    fn t(r: &Rails, id: i64) -> &Train { &r.trains[r.find(id).unwrap()] }
    fn way(r: &Rails, id: i64) -> Vec<u8> { let p = &t(r, id).path; p[..p.len() - 1].iter().map(|s| s.o).collect() }
    /// Ticks and gives back what was heard as (id, what, arg).
    fn tick(r: &mut Rails) -> Vec<(i32, i32, i32)> { r.tick(0.1); r.events.chunks(3).map(|e| (e[0], e[1], e[2])).collect() }
    fn until(r: &mut Rails, id: i32, what: i32, seconds: f32) -> Option<f32> { for k in 0..(seconds * 10.0).round() as i32 { if tick(r).iter().any(|e| (e.0, e.1) == (id, what)) { return Some((k + 1) as f32 * 0.1); } } None }
    fn noses(r: &Rails, id: i64) -> (f32, f32) { let t = t(r, id); t.point(t.pos) }
    fn stands_at(r: &Rails, id: i64, x: i32, y: i32) -> bool { let (a, b) = noses(r, id); t(r, id).v == 0.0 && (a - x as f32 * 2.0 - 1.0).abs() < 0.05 && (b - y as f32 * 2.0 - 1.0).abs() < 0.05 }
    /// Middle line of a train, from its noses to its tail.
    fn spine(r: &Rails, id: i64) -> Vec<(f32, f32)> { let t = t(r, id); (0..=(t.long() * 2.0) as i32).map(|k| t.point(t.pos - k as f32 * 0.5)).collect() }
    fn gap(r: &Rails, a: i64, b: i64) -> f32 { let b = spine(r, b); spine(r, a).iter().flat_map(|p| b.iter().map(move |q| (p.0 - q.0).hypot(p.1 - q.1))).fold(f32::MAX, f32::min) }
    /// The blocks a train really stands in, from where its cars are and not from what the code believes.
    fn under(r: &Rails, id: i64) -> Vec<u32> { let mut v: Vec<u32> = spine(r, id).iter().map(|p| r.cells[r.slot((p.0 * 0.5).floor() as i32, (p.1 * 0.5).floor() as i32) as usize].block).collect(); v.sort(); v.dedup(); v }

    #[test] fn shapes() {
        let mut r = Rails::default(); assert_eq!(r.shape(1, 0), (0, 0)); r.lay(9, 9, false); assert_eq!(r.shape(9, 9), (1, 0)); assert_eq!(r.mask(9, 9), 0);
        line(&mut r, 0, 0, 3, 0); line(&mut r, 0, 0, 0, 3); assert_eq!(r.shape(3, 0), (1, 2)); assert_eq!(r.shape(0, 3), (1, 3)); assert_eq!(r.shape(2, 0), (2, 0)); assert_eq!(r.shape(0, 2), (2, 1));
        assert_eq!(r.shape(0, 0), (3, 0)); assert_eq!(r.mask(0, 0), 3); // opens to +x and +y
        for rot in 0..4 { let mut q = Rails::default(); q.lay(0, 0, false); for h in [rot, (rot + 1) & 3] { q.lay(DIRS[h].0, DIRS[h].1, false); } assert_eq!(q.shape(0, 0), (3, rot as i32)); }
        r.lay(1, 1, false); r.lift(0, 1); r.lift(0, 2); assert_eq!(r.shape(1, 0), (4, 3)); r.lay(1, -1, false); assert_eq!(r.shape(1, 0), (5, 0)); r.lift(1, 1); assert_eq!(r.shape(1, 0), (4, 1)); r.lift(1, 0); assert_eq!(r.shape(1, 0), (0, 0)); assert_eq!(r.mask(2, 0), 1);
    }
    #[test] fn crossing_goes_straight() {
        let mut r = Rails::default(); line(&mut r, -8, 0, 2, 0); line(&mut r, 0, -2, 0, 2); assert!(r.put(1, -2, 0, 0)); assert_eq!(t(&r, 1).path[t(&r, 1).nose].o, 0); let n = way(&r, 1).len();
        r.send(1, 0, -2); assert_eq!(until(&mut r, 1, 3, 1.0), Some(0.1)); r.send(1, 2, 0); assert!(until(&mut r, 1, 2, 1.0).is_some()); assert_eq!(way(&r, 1).len(), n + 4); assert!(way(&r, 1).iter().all(|&h| h == 0)); assert!(until(&mut r, 1, 1, 20.0).is_some()); assert!(stands_at(&r, 1, 2, 0));
    }
    #[test] fn shortest_way() {
        let make = || { let mut r = Rails::default(); ring(&mut r, 0, 0, 40, 10); assert!(r.put(1, 8, 0, 0)); r };
        // It looks to +x. Its goal is nearer by the left, over (0, 0): there it has to turn round for.
        let mut r = make(); r.send(1, 0, 5); r.tick(0.1); assert!(until(&mut r, 1, 2, 4.0).is_some()); let n = way(&r, 1).len(); assert!(n < 20, "{n}"); assert!(until(&mut r, 1, 1, 30.0).is_some()); assert!(stands_at(&r, 1, 0, 5));
        // Two ways round, one 16 tiles longer. A block held by another adds 40 m, which is more.
        let both = |held: bool| { let mut r = Rails::default(); line(&mut r, -6, 0, 30, 0); line(&mut r, 5, 0, 5, 8); line(&mut r, 5, 8, 15, 8); line(&mut r, 15, 8, 15, 0); r.lay(6, 0, true); r.lay(14, 0, true); if held { assert!(r.put(2, 12, 0, 0)); } assert!(r.put(1, 0, 0, 0)); r.send(1, 25, 0); r.tick(0.1); way(&r, 1).len() };
        let (a, b) = (both(false), both(true)); assert_eq!(b, a + 16);
        // 24 tiles longer is not worth it: it waits.
        let mut r = Rails::default(); line(&mut r, -6, 0, 30, 0); line(&mut r, 5, 0, 5, 12); line(&mut r, 5, 12, 15, 12); line(&mut r, 15, 12, 15, 0); r.lay(6, 0, true); r.lay(14, 0, true); assert!(r.put(2, 12, 0, 0)); assert!(r.put(1, 0, 0, 0)); r.send(1, 25, 0); r.tick(0.1); assert_eq!(way(&r, 1).len(), a);
    }
    #[test] fn broken_way() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 60, 0); assert!(r.put(1, 10, 0, 2)); r.send(1, 50, 0); for _ in 0..30 { tick(&mut r); } r.lift(40, 0); assert!(until(&mut r, 1, 3, 30.0).is_some()); let (x, _) = noses(&r, 1); assert!(t(&r, 1).v == 0.0 && x < 80.0, "{x}");
        r.lay(40, 0, false); assert!(until(&mut r, 1, 2, 2.2).is_some()); assert!(until(&mut r, 1, 1, 30.0).is_some()); assert!(stands_at(&r, 1, 50, 0));
        // Under a cart
        r.send(1, 5, 0); for _ in 0..60 { tick(&mut r); } assert!(t(&r, 1).v > 5.0); let (x, y, ..) = t(&r, 1).car(1); let at = ((x * 0.5).floor() as i32, (y * 0.5).floor() as i32); let v = t(&r, 1).v; r.lift(at.0, at.1); assert_eq!(until(&mut r, 1, 6, 0.1), Some(0.1)); let mut n = 1; while t(&r, 1).v > 0.0 { tick(&mut r); n += 1; assert!((n as f32) * 0.1 <= v / 4.0 + 0.15, "{n}"); } assert!(n as f32 * 0.1 <= 14.0 / 4.0 + 0.1);
        let (x, ..) = t(&r, 1).car(0); assert!(x.is_finite()); for _ in 0..50 { assert!(tick(&mut r).is_empty()); } r.lay(at.0, at.1, false); assert!(until(&mut r, 1, 2, 2.2).is_some()); assert!(until(&mut r, 1, 1, 40.0).is_some()); assert!(stands_at(&r, 1, 5, 0));
        r.lift(30, 0); r.send(1, 30, 0); assert!(until(&mut r, 1, 3, 1.0).is_some()); // the goal itself is gone
    }
    #[test] fn never_too_fast() {
        for dt in [0.1f32, 0.05, 1.0 / 60.0] {
            let mut r = Rails::default(); line(&mut r, 0, 0, 60, 0); line(&mut r, 60, 0, 60, 6); line(&mut r, 60, 6, 80, 6); line(&mut r, 80, 6, 80, 30); assert!(r.put(1, 10, 0, 3)); r.send(1, 80, 28); let (mut v, mut top, mut done) = (0.0f32, 0.0f32, false);
            for _ in 0..(60.0 / dt) as i32 {
                r.tick(dt); let a = t(&r, 1); assert!(a.v <= 14.001 && a.v - v <= 2.0 * dt + 0.001, "{} {v}", a.v); done |= r.events.chunks(3).any(|e| e[1] == 1); assert!(v - a.v <= 4.0 * dt + 0.011, "{v} to {}", a.v); let s = a.path[a.nose]; if s.i != s.o { assert!(a.v <= 7.001, "{}", a.v); } v = a.v; top = top.max(v); if done { break; }
            }
            assert!(done && top > 13.9, "{top}"); assert!(stands_at(&r, 1, 80, 28));
        }
    }
    /// Rounds on a loop of 120 tiles. Gives arrivals of each, and whether anybody was heard to wait for whom.
    fn rounds(lamps: &[(i32, i32)], ticks: usize) -> (Vec<i32>, Vec<(i32, i32)>, usize) {
        let mut r = Rails::default(); ring(&mut r, 0, 0, 41, 21); assert_eq!(r.tiles.len(), 120); for &(x, y) in lamps { r.lay(x, y, true); }
        let stops = [(20, 0), (20, 20)]; assert!(r.put(1, 20, 0, 2)); assert!(r.put(2, 20, 20, 2)); let mut n = vec![0, 0]; let mut said = vec![]; let mut shared = 0; let mut to = [1usize, 0]; r.send(1, 20, 20); r.send(2, 20, 0);
        for _ in 0..ticks {
            for e in tick(&mut r) { let i = e.0 as usize - 1; if e.1 == 1 { n[i] += 1; to[i] ^= 1; let g = stops[to[i]]; r.send(e.0 as i64, g.0, g.1); } if e.1 == 4 { said.push((e.0, e.2)); } }
            let (a, b) = (under(&r, 1), under(&r, 2)); if a.iter().any(|x| b.contains(x)) { shared += 1; } assert!(gap(&r, 1, 2) > 2.0);
        }
        (n, said, shared)
    }
    #[test] fn three_blocks_ten_minutes() { let (n, _, shared) = rounds(&[(5, 0), (35, 0), (40, 10)], 6000);  assert_eq!(shared, 0); assert!(n[0] >= 8 && n[1] >= 8, "{n:?}"); }
    #[test] fn two_blocks_wait() { let (_, said, shared) = rounds(&[(0, 10), (40, 10)], 600); assert_eq!(shared, 0); assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{said:?}"); }
    #[derive(Clone, Copy, PartialEq, Debug)] enum Lamps { Even, Anyhow, Points, Off, Middle }
    /// A loop with one or two sidings beside it, a stop on each, and what a player puts there: a lamp on every track at the points or three tiles off them, or only one in the
    /// middle of the siding and of the main track beside it. The rest of the loop gets lamps as far apart as they may be for that many blocks with room for a chariot.
    fn sidings(roll: &mut impl FnMut(usize) -> usize, w: i32, h: i32, many: usize, blocks: usize, lamps: Lamps) -> Option<(Rails, Vec<(i32, i32)>)> {
        let mut r = Rails::default(); let w = w + 10; ring(&mut r, 0, 0, w, h); let (mut beside, mut stops) = (vec![], vec![]);
        for k in 0..many { let len = 18 + roll((w - 29).min(23) as usize) as i32; let x = 5 + roll((w - 10 - len) as usize) as i32; let off = 3 + roll(3) as i32; let (y, d) = if k == 0 { (0, -1) } else { (h - 1, 1) };
            line(&mut r, x, y, x, y + off * d); line(&mut r, x, y + off * d, x + len, y + off * d); line(&mut r, x + len, y + off * d, x + len, y); let k = if lamps == Lamps::Off { 3 } else { 1 }; let at = if lamps != Lamps::Middle { vec![(x - k, y), (x + k, y), (x, y + k * d), (x + len + k, y), (x + len - k, y), (x + len, y + k * d)] } else { vec![(x + len / 2, y), (x + len / 2, y + off * d)] };
            for a in at { r.lay(a.0, a.1, true); } beside.push((x - k - 1, x + len + k + 1, y)); stops.push((x + len / 4, y + off * d)); }
        let round: Vec<(i32, i32)> = (0..w - 1).map(|x| (x, 0)).chain((0..h - 1).map(|y| (w - 1, y))).chain((0..w - 1).map(|x| (w - 1 - x, h - 1))).chain((0..h - 1).map(|y| (0, h - 1 - y))).collect(); let by = |a: &(i32, i32)| beside.iter().any(|b| a.1 == b.2 && a.0 >= b.0 && a.0 <= b.1);
        let from = round.iter().position(by).unwrap(); let mut arcs: Vec<Vec<(i32, i32)>> = vec![vec![]]; for k in 0..round.len() { let a = round[(from + k) % round.len()]; if by(&a) { if !arcs[arcs.len() - 1].is_empty() { arcs.push(vec![]); } } else { let n = arcs.len(); arcs[n - 1].push(a); } } arcs.retain(|a| !a.is_empty());
        for step in (9..=60).rev() {
            for a in arcs.iter().flatten() { r.lay(a.0, a.1, false); } for a in &arcs { for k in 1..a.len() / step { let c = a[k * a.len() / (a.len() / step)]; r.lay(c.0, c.1, true); } }
            r.mend(); if r.room.iter().filter(|&&n| n).count() < blocks { continue; }
            for _ in 0..1 + roll(2) { let a = &arcs[roll(arcs.len())]; let c = a[a.len() / 4 + roll(a.len() / 2 + 1)]; if !r.cells[r.slot(c.0, c.1) as usize].beacon && !stops.contains(&c) { stops.push(c); } } if stops.len() < 2 { return None; } return Some((r, stops));
        }
        None
    }
    /// Chariots that go round between their stops for an hour, on a loop with as many tracks across as asked for, which never meet but at the loop,
    /// and with so many blocks more than chariots, each long enough for one. Gives the longest that any of them went without arriving, in seconds, and who.
    fn traffic(seed: u32, lamps: Lamps, across: usize, n: usize, spare: usize, look: bool) -> (f32, usize, String) {
        let mut dice = seed.wrapping_mul(2654435761) | 1; let mut roll = move |n: usize| { dice ^= dice << 13; dice ^= dice >> 17; dice ^= dice << 5; dice as usize % n };
        if matches!(lamps, Lamps::Points | Lamps::Off | Lamps::Middle) { let (w, h) = (30 + roll(41), 10 + roll(21)); return match sidings(&mut roll, w as i32, h as i32, across, n + spare, lamps) { Some((r, stops)) => hour(r, stops, n, &mut roll, look), None => (-1.0, 0, String::new()) }; }
        let even = lamps == Lamps::Even; let (w, h) = (30 + roll(41), 10 + roll(21)); let mut r = Rails::default(); ring(&mut r, 0, 0, w as i32, h as i32); for k in 1..=across { let x = (w * k / (across + 1)) as i32; line(&mut r, x, 0, x, h as i32 - 1); }
        let mut tiles: Vec<(i32, i32)> = r.tiles.keys().copied().collect(); tiles.sort(); r.mend(); let blocks = |r: &mut Rails| { r.mend(); r.held.len() - r.cells.iter().filter(|c| c.beacon).count() };
        // As a player would: a lamp in the middle of each track across, the rest one like the other round the loop, and stops half way between two of them.
        let (w1, h1) = (w as i32 - 1, h as i32 - 1); let round: Vec<(i32, i32)> = (0..w1).map(|x| (x, 0)).chain((0..h1).map(|y| (w1, y))).chain((0..w1).map(|x| (w1 - x, h1))).chain((0..h1).map(|y| (0, h1 - y))).collect(); let mut halts = vec![];
        if even {
            for k in 1..=across { r.lay((w * k / (across + 1)) as i32, h as i32 / 2, true); } let mut many = n + spare - 1; loop { many += 1; if round.len() / many < 9 { return (-1.0, 0, String::new()); } for a in &round { r.lay(a.0, a.1, false); } for k in 0..many { let a = round[k * round.len() / many]; r.lay(a.0, a.1, true); } if blocks(&mut r) >= n + spare { break; } }
            let m = 2 + roll(2); for k in 0..m { halts.push(round[((k * many / m) * round.len() / many + round.len() / many / 2 + 3) % round.len()]); }
        }
        // Or anyhow: lamps where they leave eight tiles free on both sides, as far as there is room for them.
        for _ in 0..2000 { if blocks(&mut r) >= n + spare { break; } let a = tiles[roll(tiles.len())]; if r.mask(a.0, a.1).count_ones() == 2 && tiles.iter().all(|b| !r.cells[r.slot(b.0, b.1) as usize].beacon || (a.0 - b.0).abs() + (a.1 - b.1).abs() > 8) { r.lay(a.0, a.1, true); } }
        if blocks(&mut r) < n + spare { return (-1.0, 0, String::new()); }
        let free: Vec<(i32, i32)> = tiles.iter().copied().filter(|t| !r.cells[r.slot(t.0, t.1) as usize].beacon).collect(); let mut stops = halts; for _ in 0..if even { 0 } else { 2 + roll(3) } { let a = free[roll(free.len())]; if !stops.contains(&a) { stops.push(a); } } if stops.len() < 2 { return (-1.0, 0, String::new()); }
        hour(r, stops, n, &mut roll, look)
    }
    fn hour(mut r: Rails, stops: Vec<(i32, i32)>, n: usize, roll: &mut impl FnMut(usize) -> usize, look: bool) -> (f32, usize, String) {
        let mut tiles: Vec<(i32, i32)> = r.tiles.keys().copied().collect(); tiles.sort(); let mut list = vec![]; let mut at = vec![0; n]; let mut stay = vec![0; n]; let mut last = vec![0; n];
        for k in 0..n { let from = roll(stops.len()); let l: Vec<_> = (0..2 + roll(stops.len() - 1)).map(|j| stops[(from + j) % stops.len()]).collect(); let mut ok = false; for _ in 0..500 { let a = tiles[roll(tiles.len())]; if r.put(k as i64 + 1, a.0, a.1, 1 + roll(2)) { ok = true; break; } } if !ok { return (-1.0, 0, String::new()); } r.send(k as i64 + 1, l[0].0, l[0].1); list.push(l); }
        let (mut worst, mut who, mut came) = (0, 0, 0);
        for k in 0..36000 {
            for e in tick(&mut r) { if e.1 == 1 { let i = e.0 as usize - 1; last[i] = k; stay[i] = 50 + roll(150); came += 1; } }
            for i in 0..n { if stay[i] > 0 { stay[i] -= 1; if stay[i] == 0 { at[i] = (at[i] + 1) % list[i].len(); let g = list[i][at[i]]; r.send(i as i64 + 1, g.0, g.1); } } if k - last[i] > worst { worst = k - last[i]; who = i + 1; } }
            if look && worst > 3000 && k % 50 == 0 { println!("{} {}", k / 10, r.trains.iter().map(|t| { let (a, b) = noses(&r, t.id); format!("[{} at {:.0},{:.0} h{} v{:.0} {:?} to {:?}{}] ", t.id, (a - 1.0) * 0.5, (b - 1.0) * 0.5, t.path[t.nose].o, t.v, t.said, t.goal, if t.turn > 0.0 { " turns" } else { "" }) }).collect::<String>()); }
            if worst > if look { 4000 } else { 3000 } { break; }
        }
        (worst as f32 * 0.1, came, format!("lamps {:?}, stops {stops:?}, {:?}, heard {:?}, no. {who}", r.cells.iter().filter(|c| c.beacon).map(|c| (c.x, c.y)).collect::<Vec<_>>(), list, r.trains.iter().map(|t| t.said).collect::<Vec<_>>()))
    }
    /// Two blocks more than chariots, for an hour: on a loop everybody keeps arriving. With tracks across some still stand in each other's way too long.
    /// How many in a hundred is what it does today, from 150 seeds: 0.1 with lamps like a player's and up to four chariots, 4 with more of them, 15 with
    /// lamps anyhow. It may only get better. That last share needs more seeds than an unoptimized run has time for.
    #[test] fn traffic_flows() {
        let seeds = if cfg!(debug_assertions) { 2 } else { 60 }; let mut bad = [vec![], vec![], vec![], vec![]]; let mut seen = [0; 4];
        for lamps in [Lamps::Even, Lamps::Anyhow] { for across in 0..3 { for n in 2..=6 { for spare in 2..=4 { for seed in 1..=seeds {
            let even = lamps == Lamps::Even; if cfg!(debug_assertions) && !even && across > 0 { continue; } let (worst, _, what) = traffic(seed, lamps, across, n, spare, false); if worst < 0.0 { continue; } let kind = if across == 0 { 0 } else if !even { 3 } else if n > 4 { 2 } else { 1 };
            seen[kind] += 1; if worst > 300.0 { bad[kind].push(format!("{across} across, {n} chariots, {spare} spare, {lamps:?} {seed}: {what}")); }
        } } } } }
        for (kind, most) in [0, 1, 8, 25].into_iter().enumerate() { let slack = if kind < 2 { 0 } else { 2 }; if kind == 3 && cfg!(debug_assertions) { continue; } assert!(seen[kind] > 20 && bad[kind].len() <= seen[kind] * most / 100 + slack, "kind {kind}: {} of {}\n{}", bad[kind].len(), seen[kind], bad[kind].join("\n")); }
    }
    /// The same with sidings beside the loop, a stop on each: that is how a stop is built. Two blocks more than chariots that have room for one.
    #[test] fn sidings_flow() {
        let seeds = if cfg!(debug_assertions) { 2 } else { 60 }; let mut bad = [vec![], vec![], vec![]]; let mut seen = [0; 3];
        for lamps in [Lamps::Points, Lamps::Off, Lamps::Middle] { for many in 1..=2 { for n in 2..=4 { for seed in 1..=seeds {
            let (worst, _, what) = traffic(seed, lamps, many, n, 2, false); if worst < 0.0 { continue; } seen[n - 2] += 1; if worst > 300.0 { bad[n - 2].push(format!("{many} sidings, {n} chariots, {lamps:?} {seed}: {what}")); }
        } } } }
        for (k, most) in [0, 2, 10].into_iter().enumerate() { assert!(seen[k] > 5 && bad[k].len() <= seen[k] * most / 100, "{} chariots: {} of {}\n{}", k + 2, bad[k].len(), seen[k], bad[k].join("\n")); }
    }
    /// Two tracks that part and join again at the same points go the same way, whatever trips are made.
    #[test] fn along_with_the_siding() {
        let mut r = Rails::default(); ring(&mut r, 0, 0, 50, 20); line(&mut r, 10, 0, 10, 4); line(&mut r, 10, 4, 38, 4); line(&mut r, 38, 4, 38, 0); for (x, y) in [(9, 0), (11, 0), (10, 1), (37, 0), (39, 0), (38, 1)] { r.lay(x, y, true); } r.mend();
        for trips in [vec![], vec![((20, 4), (20, 19)), ((20, 19), (20, 4))], vec![((20, 19), (20, 4)), ((20, 4), (20, 19)), ((20, 19), (20, 0)), ((20, 0), (20, 19))]] { let round = Round::new(&r.cells, &r.room, &trips); let wrong = |x, y| round.wrong[r.slot(x, y) as usize]; assert!(wrong(20, 0) != 0 && wrong(20, 0) == wrong(20, 4), "{} {}", wrong(20, 0), wrong(20, 4)); }
    }
    /// A stop on a dead end, one on each part of a net, on a point and on a crossing: trips from and to anywhere do no harm.
    #[test] fn trips_anywhere() {
        let mut r = Rails::default(); ring(&mut r, 0, 0, 30, 12); line(&mut r, 29, 6, 50, 6); ring(&mut r, 50, 0, 20, 12); line(&mut r, 10, -8, 10, 20); line(&mut r, 80, 0, 90, 0); r.lay(15, 0, true); r.mend(); assert_eq!(r.mask(10, 0), 15); let mut all: Vec<(i32, i32)> = r.tiles.keys().copied().collect(); all.sort();
        for (k, &a) in all.iter().enumerate() { let b = all[(k * 7 + 3) % all.len()]; let round = Round::new(&r.cells, &r.room, &[(a, b), (b, a), ((500, 500), a)]); assert_eq!(round.wrong.len(), r.cells.len()); for x in 30..50 { assert_eq!(round.wrong[r.slot(x, 6) as usize], 0); } for x in 1..9 { assert!([1, 4].contains(&round.wrong[r.slot(x, 0) as usize])); } }
    }
    /// So far against the way that the sum would no longer fit: no way there, and nobody comes to harm.
    #[test] fn far_against() {
        let mut r = Rails::default(); ring(&mut r, 0, 0, 1100, 40); line(&mut r, 0, 50, 5, 50); r.lay(200, 0, true); r.lay(200, 39, true); assert!(r.put(1, 100, 0, 1)); assert!(r.put(2, 300, 0, 1)); r.send(1, 100, 39); r.send(2, 3, 50); let mut said = vec![]; for _ in 0..200 { said.extend(tick(&mut r)); } assert!(said.iter().any(|e| (e.0, e.1) == (2, 3)), "{said:?}");
    }
    #[test] fn head_on() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 80, 0); r.lay(40, 0, true); assert!(r.put(1, 12, 0, 1)); assert!(r.put(2, 68, 0, 1)); r.send(1, 75, 0); r.send(2, 5, 0); let mut said = vec![];
        for _ in 0..900 { for e in tick(&mut r) { if e.1 == 4 { said.push((e.0, e.2)); } } assert!(gap(&r, 1, 2) >= 3.0); } assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{said:?}"); assert!(t(&r, 1).v == 0.0 && t(&r, 2).v == 0.0);
        // With a second track in the middle they pass each other.
        let mut r = Rails::default(); line(&mut r, 0, 0, 80, 0); line(&mut r, 20, 0, 20, 2); line(&mut r, 20, 2, 60, 2); line(&mut r, 60, 2, 60, 0); for (x, y) in [(19, 0), (21, 0), (21, 2), (59, 0), (59, 2), (61, 0)] { r.lay(x, y, true); }
        assert!(r.put(1, 12, 0, 1)); assert!(r.put(2, 68, 0, 1)); r.send(1, 75, 0); r.send(2, 5, 0); let mut there = 0; for _ in 0..600 { there += tick(&mut r).iter().filter(|e| e.1 == 1).count(); assert!(gap(&r, 1, 2) > 2.0); } assert_eq!(there, 2); assert!(stands_at(&r, 1, 75, 0) && stands_at(&r, 2, 5, 0));
    }
    #[test] fn merged_blocks() {
        // Both under way, one behind the other, on a loop. Then the lamp between them goes.
        for at in 1..40 {
            let mut r = Rails::default(); ring(&mut r, 0, 0, 41, 21); for (x, y) in [(5, 0), (35, 0), (40, 10)] { r.lay(x, y, true); } assert!(r.put(1, 20, 0, 2)); assert!(r.put(2, 20, 20, 2)); r.send(1, 20, 20); r.send(2, 20, 0); let mut to = [0, 1]; let stops = [(20, 0), (20, 20)]; let mut n = [0, 0];
            for k in 0..at * 7 + 600 {
                if k == at * 7 { for (x, y) in [(5, 0), (35, 0), (40, 10)] { r.lay(x, y, false); } } for e in tick(&mut r) { if e.1 == 1 { let i = e.0 as usize - 1; let g = stops[to[i]]; to[i] ^= 1; n[i] += 1; r.send(e.0 as i64, g.0, g.1); } }
                assert!(gap(&r, 1, 2) >= 3.0, "{at} {k} {}", gap(&r, 1, 2));
            }
        }
        // Face to face
        for at in 1..30 {
            let mut r = Rails::default(); line(&mut r, 0, 0, 80, 0); r.lay(40, 0, true); assert!(r.put(1, 12, 0, 1)); assert!(r.put(2, 68, 0, 1)); r.send(1, 75, 0); r.send(2, 5, 0); let mut said = vec![];
            for k in 0..at * 4 + 600 { if k == at * 4 { r.lay(40, 0, false); } for e in tick(&mut r) { if e.1 == 4 { said.push((e.0, e.2)); } } assert!(gap(&r, 1, 2) >= 3.0, "{at} {k} {}", gap(&r, 1, 2)); } assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{at} {said:?}");
        }
    }
    #[test] fn turns_round() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 40, 0); assert!(r.put(1, 38, 0, 2)); let (h, c) = (t(&r, 1).car(0), t(&r, 1).car(2)); assert!(h.0 > c.0); r.send(1, 3, 0); let mut still = 0; loop { tick(&mut r); if t(&r, 1).v > 0.0 { break; } still += 1; assert!(still < 30); if still == 15 { assert_eq!(t(&r, 1).car(0), h); } }
        assert!((19..=22).contains(&still), "{still}"); let (h, c) = (t(&r, 1).car(0), t(&r, 1).car(2)); assert!(h.0 < c.0 && h.2 < -0.99); assert!(until(&mut r, 1, 1, 30.0).is_some()); assert!(stands_at(&r, 1, 3, 0));
        // Asked for while it runs it comes to a stand first. In a bend nothing jumps.
        let mut r = Rails::default(); line(&mut r, 0, 0, 20, 0); line(&mut r, 20, 0, 20, 20); assert!(r.put(1, 10, 0, 2)); r.send(1, 20, 15); while noses(&r, 1).1 < 5.0 { tick(&mut r); } let k = r.find(1).unwrap(); r.trains[k].round = true; while t(&r, 1).turn <= 0.0 { tick(&mut r); } let (a, b) = (spine(&r, 1), t(&r, 1).long()); for _ in 0..21 { tick(&mut r); } let c = spine(&r, 1); assert!((a[0].0 - c[c.len() - 1].0).hypot(a[0].1 - c[c.len() - 1].1) < 0.6 && b == t(&r, 1).long(), "{:?} {:?}", a[0], c[c.len() - 1]);
        assert!(until(&mut r, 1, 1, 60.0).is_some()); assert!(stands_at(&r, 1, 20, 15));
    }
    #[test] fn under_reins() {
        let make = || { let mut r = Rails::default(); line(&mut r, 0, 0, 80, 0); line(&mut r, 40, 0, 40, 30); line(&mut r, 50, 0, 50, -30); assert!(r.put(1, 10, 0, 1)); r.reins(1, true); r }; let pull = |r: &mut Rails, v: f32, s: i8| { let k = r.find(1).unwrap(); r.trains[k].throttle = v; r.trains[k].side = s; };
        for (side, goal) in [(0, (80, 0)), (1, (40, 30)), (-1, (50, -30))] { // left is -y when it looks to +x
            let mut r = make(); pull(&mut r, 1.0, side); let mut top = 0.0f32; for _ in 0..400 { tick(&mut r); top = top.max(t(&r, 1).v); } assert!(stands_at(&r, 1, goal.0, goal.1), "{side} {:?}", noses(&r, 1)); assert!(top > 12.5, "{side} {top}");
        }
        let mut r = make(); pull(&mut r, 1.0, 0); for _ in 0..40 { tick(&mut r); } assert!(t(&r, 1).v > 7.0); pull(&mut r, 0.0, 0); for _ in 0..10 { tick(&mut r); } assert!(t(&r, 1).v > 6.0); pull(&mut r, -1.0, 0); for _ in 0..25 { tick(&mut r); } assert_eq!(t(&r, 1).v, 0.0); let a = t(&r, 1).car(0); for _ in 0..70 { tick(&mut r); } let b = t(&r, 1).car(0); assert!(a.2 > 0.9 && b.2 < -0.9); // once, not again and again while S is held
        pull(&mut r, 1.0, 0); for _ in 0..200 { tick(&mut r); } assert!(stands_at(&r, 1, 0, 0)); r.reins(1, false); r.send(1, 20, 0); assert!(until(&mut r, 1, 1, 40.0).is_some());
        // Somebody in the next block holds a driver up as well.
        let mut r = Rails::default(); line(&mut r, 0, 0, 60, 0); r.lay(30, 0, true); assert!(r.put(2, 50, 0, 0)); assert!(r.put(1, 10, 0, 0)); r.reins(1, true); pull(&mut r, 1.0, 0); assert!(until(&mut r, 1, 4, 30.0).is_some()); assert!((noses(&r, 1).0 - 59.0).abs() < 0.4, "{:?}", noses(&r, 1));
    }
    #[test] fn carts_need_track() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 9, 0); assert!(!r.put(1, 5, 5, 0)); assert!(!r.put(1, 5, 0, 4)); assert!(!r.put(1, 5, 0, 2)); assert!(r.put(1, 9, 0, 1)); assert!(!r.put(2, 1, 0, 0)); assert!(r.carts(1, 2)); assert!(!r.carts(1, 4)); assert!(r.carts(1, 1)); let (x, ..) = t(&r, 1).car(0); assert!((x - 14.4).abs() < 0.01, "{x}"); assert!(stands_at(&r, 1, 9, 0));
        { let k = r.find(1).unwrap(); r.trains[k].still = true; } r.send(1, 9, 0); for _ in 0..20 { assert!(tick(&mut r).iter().all(|e| e.1 == 2)); }
    }
    #[test] fn out_of_a_save() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 40, 0); assert!(r.put(1, 20, 0, 2)); r.send(1, 38, 0); for _ in 0..40 { tick(&mut r); } let (a, s, w) = (t(&r, 1).pos, t(&r, 1).path[0], way(&r, 1));
        let make = |lift: i32| { let mut q = Rails::default(); line(&mut q, 0, 0, 40, 0); q.lift(lift, 0); q }; let mut q = make(99); assert!(q.follow(1, 2, 1, (s.x, s.y), &w)); q.hear(1, 1, a, 0.0); assert!(q.sits(1)); assert!((t(&q, 1).pos - a).abs() < 0.001 && t(&q, 1).v == 0.0); assert_eq!(noses(&q, 1), noses(&r, 1)); q.send(1, 38, 0); assert!(until(&mut q, 1, 1, 30.0).is_some());
        let mut q = make(38); assert!(!q.follow(1, 2, 1, (s.x, s.y), &w)); q.hear(1, 1, a, 0.0); assert!(q.sits(1)); let mut q = make((noses(&r, 1).0 * 0.5) as i32 - 1); q.follow(1, 2, 1, (s.x, s.y), &w); q.hear(1, 1, a, 0.0); assert!(!q.sits(1));
        let mut q = make(99); q.follow(1, 2, 1, (3, 0), &[0, 2, 0, 9, 1, 0, 2]); q.hear(1, 1, 1e9, 0.0); assert!(!q.sits(1)); q.follow(2, 4, 1, (3, 0), &[]); q.hear(2, 1, 5.0, 0.0); assert!(!q.sits(2)); assert!(!q.sits(7)); q.tick(0.1);
        let mut q = make(99); for id in [1, 2] { q.follow(id, 2, 1, (s.x, s.y), &w); q.hear(id, 1, a, 0.0); } assert!(q.sits(1) != q.sits(2) || !q.sits(2));
    }
    #[test] fn touches() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 40, 0); assert!(r.put(1, 20, 0, 1)); let (x, ..) = t(&r, 1).car(0); let a = r.touch(x + 4.0, 2.0, 0.35).unwrap(); assert_eq!((a.0, a.1), (1, 0)); assert!((a.2 - 1.0).abs() < 0.01 && (a.3 - 4.0).abs() < 0.01, "{a:?}"); assert!(r.touch(x + 5.0, 1.0, 0.35).is_none()); assert!(r.touch(x, 2.6, 0.35).is_none()); assert_eq!(r.touch(x - 5.0, 0.2, 0.35).unwrap().1, 1); assert!(r.touch(x - 5.0, 0.2, 0.35).unwrap().2 < 0.0);
    }
    #[test] fn client_follows() {
        let mut h = Rails::default(); let mut c = Rails::default(); for r in [&mut h, &mut c] { line(r, 0, 0, 100, 0); line(r, 100, 0, 100, 30); line(r, 60, 0, 60, 20); } assert!(h.put(1, 10, 0, 2)); h.send(1, 100, 25); let mut sent: Vec<(i32, i32, f32, f32)> = vec![]; let mut was = vec![]; let (mut even, mut most, mut n) = (0.0f32, 0.0f32, 0);
        for k in 0..400 {
            for e in tick(&mut h) { if e.1 == 2 { let a = t(&h, 1); let (rev, s) = (a.rev, a.path[0]); assert!(c.follow(1, 2, rev, (s.x, s.y), &way(&h, 1))); } if e.1 == 1 { n += 1; let g = [(60, 18), (5, 0), (100, 25)][n % 3]; h.send(1, g.0, g.1); } }
            let a = t(&h, 1); was.push((noses(&h, 1), a.v)); if k % 2 == 0 { sent.push((k + 2, a.rev, a.pos, a.v)); } sent.retain(|s| if s.0 == k { c.hear(1, s.1, s.2, s.3); false } else { true }); for _ in 0..6 { c.run(1.0 / 60.0, 0); }
            if k > 5 { let (a, b) = (was[k as usize - 1].0, noses(&c, 1)); let d = (a.0 - b.0).hypot(a.1 - b.1); if d < 9.0 && t(&h, 1).turn <= 0.0 { most = most.max(d); if (was.len() > 12) && was[was.len() - 12..].iter().all(|w| w.1 > 13.99) { even = even.max(d); } } }
        }
        assert!(n >= 1); assert!(even > 0.0 && even < 0.5, "{even}"); assert!(most < 1.5, "{most}");
    }
    #[test] fn own_reins_run_ahead() {
        // Host and driver, 0.1 s apart both ways. The driver's own chariot starts at once and stays with the host's.
        let mut h = Rails::default(); let mut c = Rails::default(); for r in [&mut h, &mut c] { line(r, 0, 0, 100, 0); line(r, 60, 0, 60, 60); } assert!(h.put(1, 10, 0, 1)); h.tick(0.1); { let a = t(&h, 1); let s = a.path[0]; c.follow(1, 1, a.rev, (s.x, s.y), &way(&h, 1)); let a = t(&h, 1); c.hear(1, a.rev, a.pos, 0.0); } let mut most = 0.0f32; let mut mail: Vec<(i32, bool, i32, (i32, i32), Vec<u8>, f32, f32)> = vec![];
        for k in 0..260 {
            let (go, side) = if k < 150 { (1.0, 1) } else { (-1.0, 0) }; if k == 1 { h.reins(1, true); } let i = c.find(1).unwrap(); if k == 1 || k == 0 { c.trains[i].throttle = 0.0; } if t(&c, 1).reins { c.trains[i].throttle = go; c.trains[i].side = side; } if k >= 1 { let i = h.find(1).unwrap(); let (go, side) = if k <= 150 { (1.0, 1) } else { (-1.0, 0) }; h.trains[i].throttle = go; h.trains[i].side = side; }
            for (_, new, rev, s, w, d, v) in mail.iter().filter(|m| m.0 == k) { if *new { c.follow(1, 1, *rev, *s, w); } else { c.hear(1, *rev, *d, *v); } } let e = tick(&mut h); let a = t(&h, 1); let s = a.path[0]; if e.iter().any(|e| e.1 == 2) { mail.push((k + 1, true, a.rev, (s.x, s.y), way(&h, 1), 0.0, 0.0)); } mail.push((k + 1, false, a.rev, (0, 0), vec![], a.pos, a.v)); for _ in 0..6 { c.run(1.0 / 60.0, 1); }
            if k == 6 { assert!(t(&c, 1).v > 0.7, "{}", t(&c, 1).v); } let (a, b) = (noses(&h, 1), noses(&c, 1)); if t(&h, 1).turn <= 0.0 && t(&c, 1).turn <= 0.0 && t(&h, 1).rev == t(&c, 1).rev { most = most.max((a.0 - b.0).hypot(a.1 - b.1)); } if k == 149 { assert!(b.1 > 28.0, "{b:?}"); }
        }
        assert!(most < 2.0, "{most}"); assert!(t(&h, 1).car(0).3 < -0.99 && t(&c, 1).car(0).3 < -0.99);
    }
    /// Everything anybody may do, in any order, on a track that changes all the time. Nothing panics (that would end the game), nobody flies off and no two stand on one tile.
    #[test] fn wild() { anything(false); }
    /// The same on a wide net, 14 tracks side by side.
    #[test] fn wild_and_wide() { anything(true); }
    fn anything(wide: bool) {
        for seed in 1..100u32 {
            let mut dice = seed.wrapping_mul(2654435761); let mut roll = move |n: i32| { dice ^= dice << 13; dice ^= dice >> 17; dice ^= dice << 5; (dice % n as u32) as i32 };
            let (mut r, mut c) = (Rails::default(), Rails::default()); for q in [&mut r, &mut c] { if wide { for y in [0, 12] { line(q, 0, y, 40, y); } for x in 0..14 { line(q, x * 3, 0, x * 3, 12); for y in [1, 11] { q.lay(x * 3, y, true); } } continue; } ring(q, 0, 0, 25, 13); line(q, 0, 6, 24, 6); line(q, 12, 0, 12, 12); line(q, 24, 6, 40, 6); }
            if wide { r.mend(); assert!(Round::new(&r.cells, &r.room, &[]).lanes[1] >= LANES); } for k in 0..900 {
                let id = 1 + roll(5) as i64; let (x, y) = (roll(41), [0, 6, 12, roll(13)][roll(4) as usize]); let on = r.slot(x, y) != NONE; let v = [1.0, 1.0, 0.4, 0.0, -1.0][roll(5) as usize]; let side = roll(3) as i8 - 1;
                match roll(40) { 0..=3 => { r.put(id, x, y, roll(5) as usize); } 4 => { r.carts(id, roll(5) as usize); } 5..=12 => r.send(id, x, y), 13 => r.halt(id), 14 => { if let Some(k) = r.find(id) { r.trains[k].round = true; } } 15 => { if let Some(k) = r.find(id) { r.trains[k].still = roll(2) == 0; } }
                    16 | 17 => r.reins(id, roll(2) == 0), 18..=21 => { if let Some(k) = r.find(id) { (r.trains[k].throttle, r.trains[k].side) = (v, side); } } 22 | 23 if on => { let b = roll(2) == 0; r.lay(x, y, b); c.lay(x, y, b); } 24 if on => { r.lift(x, y); c.lift(x, y); } 25 | 26 => { r.lay(x, y, false); c.lay(x, y, false); } 27 if roll(10) == 0 => { r.trains.retain(|t| t.id != id); c.trains.retain(|t| t.id != id); } _ => {} }
                let was: Vec<(i64, f32)> = r.trains.iter().map(|t| (t.id, t.v)).collect(); let e = tick(&mut r); for a in &e { assert!(r.find(a.0 as i64).is_some()); }
                for (id, v) in was { let a = t(&r, id); assert!((0.0..=14.001).contains(&a.v) && a.v <= v + 0.201, "{seed} {k}"); let (x, y) = noses(&r, id); assert!(x.is_finite() && a.pos <= a.path[a.path.len() - 1].end() + 0.01 && a.pos - a.long() >= -0.7, "{seed} {k} {} {}", a.pos, a.path[a.path.len() - 1].end()); assert!((-1.0..=84.0).contains(&x) && (-1.0..=28.0).contains(&y)); }
                for i in 0..r.trains.len() { for j in 0..i { let (a, b) = (&r.trains[i], &r.trains[j]); assert!(!a.path[a.tail..=a.nose].iter().any(|s| b.path[b.tail..=b.nose].iter().any(|q| (q.x, q.y) == (s.x, s.y))), "{seed} {k}: {} and {}", a.id, b.id); } }
                for n in 0..r.trains.len() { let (id, rev) = (r.trains[n].id, r.trains[n].rev); if e.contains(&(id as i32, 2, 0)) { let s = r.trains[n].path[0]; let w = way(&r, id); c.follow(id, r.trains[n].carts, rev, (s.x, s.y), &w); } if roll(3) > 0 { c.hear(id, rev, r.trains[n].pos, r.trains[n].v); } } c.run(0.1, roll(6) as i64 % 2); for a in &c.trains { assert!(a.pos.is_finite()); }
            }
        }
    }
    #[test] fn drawn() {
        let mut r = Rails::default(); line(&mut r, 0, 0, 40, 0); assert!(r.put(1, 20, 0, 3)); let k = r.find(1).unwrap(); r.trains[k].load = 0.5; let mut b: [Vec<f32>; 7] = Default::default(); draw(&r.trains[k], 0.0, &|x, _| x * 0.1, &mut b); assert_eq!(b.iter().map(|v| v.len() / 16).collect::<Vec<_>>(), [1, 2, 2, 8, 3, 6, 3]);
        let c = &b[0]; let (x, ..) = r.trains[k].car(0); assert!((c[3] - x).abs() < 0.01 && (c[7] - x * 0.1 - 0.12).abs() < 0.01 && c[2] < -0.99 && c[6] < -0.09); // back is -x, and lower
        for m in b.iter().flat_map(|v| v.chunks(16)) { let (r, u, k) = ([m[0], m[4], m[8]], [m[1], m[5], m[9]], [m[2], m[6], m[10]]); let det = r[0] * (u[1] * k[2] - u[2] * k[1]) - r[1] * (u[0] * k[2] - u[2] * k[0]) + r[2] * (u[0] * k[1] - u[1] * k[0]); assert!(det > 0.1, "{det}"); }
    }
    /// 40 rows of 141 tiles that a track joins at each end: 6000 tiles, every row end a switch. 16 chariots go to rows where nobody is or wants to be, over
    /// the ends that all of them share. Lamps in the rows at 30 and 110 if `inner`, and so many tiles from both ends. Arrivals, the longest that anybody went
    /// without one, in seconds, and the ms of each tick.
    fn ladder(inner: bool, ends: Option<i32>, ticks: usize) -> (usize, usize, Vec<f64>) {
        let mut r = Rails::default(); for y in 0..40 { line(&mut r, 0, y * 3, 140, y * 3); } for y in 0..39 { for x in [0, 140] { line(&mut r, x, y * 3, x, y * 3 + 3); } } for y in 0..40 { if inner { for x in [30, 110] { r.lay(x, y * 3, true); } } if let Some(a) = ends { for x in [a, 140 - a] { r.lay(x, y * 3, true); } } }
        let mut n = 0; while r.tiles.len() < 6000 { r.lay(200 + n % 100, n / 100 * 2, false); n += 1; } for k in 0..16 { assert!(r.put(k + 1, 70, k as i32 * 6, 4)); } let mut dice = 7u32; let mut roll = move |n: u32| { dice = dice.wrapping_mul(1664525).wrapping_add(1013904223); (dice >> 16) % n };
        let mut rows: Vec<u32> = (0..16).map(|k| k * 2).collect(); let mut go = move |r: &mut Rails, k: usize| { let y = loop { let y = roll(40); if !rows.contains(&y) { break y; } }; rows[k] = y; r.send(k as i64 + 1, 70, y as i32 * 3); }; for k in 0..16 { go(&mut r, k); } let (mut done, mut worst, mut last, mut ms) = (0, 0, [0; 16], vec![]);
        for tick in 0..ticks { let c = std::time::Instant::now(); r.tick(0.1); ms.push(c.elapsed().as_secs_f64() * 1000.0); for k in (0..r.events.len()).step_by(3) { if r.events[k + 1] == 1 { done += 1; let i = r.events[k] as usize - 1; last[i] = tick; go(&mut r, i); } } worst = worst.max(tick - last.iter().min().unwrap()); }
        println!("rails, lamps at 30 {inner} and {ends:?} from the ends: {done} arrivals, {} s at most without one, {:.4} ms a tick", worst / 10, ms.iter().sum::<f64>() / ticks as f64); (done, worst / 10, ms)
    }
    /// Every run is the same, so what a busy machine adds goes away with the best of several for each tick.
    #[test] fn fast_enough() {
        if cfg!(debug_assertions) { return; } for (inner, ends) in [(true, None), (true, Some(1)), (false, Some(2))] { let runs: Vec<Vec<f64>> = (0..5).map(|_| ladder(inner, ends, 2000).2).collect(); let ms = (0..2000).map(|k| runs.iter().map(|r| r[k]).fold(f64::MAX, f64::min)).sum::<f64>() / 2000.0; println!("rails: {ms:.4} ms a tick"); assert!(ms < 0.2, "{ms}"); }
    }
    /// An hour with a lamp near each row end, so that nobody waits on the track at the ends: that has to be worth something, wherever exactly it stands.
    #[test] fn lamps_pay() {
        if cfg!(debug_assertions) { return; } let (bare, ..) = ladder(true, None, 36000);
        for ends in 0..=4 { let (lit, worst, _) = ladder(true, Some(ends), 36000); assert!(lit >= 400 && lit * 2 > bare * 3 && worst < 600, "{ends} tiles from the ends: {lit} against {bare}, {worst} s"); }
    }
    /// The same with those lamps alone: two or three blocks for each chariot, not five. It gets slower with fewer of them, but nobody is left standing.
    #[test] fn few_lamps() { if cfg!(debug_assertions) { return; } for ends in 0..=4 { let (lit, worst, _) = ladder(false, Some(ends), 36000); assert!(lit >= 300 && worst < 600, "{ends} tiles from the ends: {lit}, {worst} s"); } }
    /// A block has room for one when somebody fits on one way through it, however many tiles lie round its switches.
    #[test] fn room_on_a_way() {
        let rooms = |r: &mut Rails| { r.mend(); let round = Round::new(&r.cells, &r.room, &[]); round.rooms[1] };
        let mut r = Rails::default(); line(&mut r, 0, 0, 30, 0); line(&mut r, 15, 0, 15, 14); for (x, y) in [(11, 0), (19, 0), (15, 3)] { r.lay(x, y, true); } assert_eq!(rooms(&mut r), 3); // 9 tiles, 7 on the longest way
        for x in [11, 19] { r.lay(x, 0, false); } for x in [10, 19] { r.lay(x, 0, true); } assert_eq!(rooms(&mut r), 4);
        // Nobody turns on a crossing, but round a loop there is room.
        let mut r = Rails::default(); line(&mut r, 0, 0, 30, 0); line(&mut r, 15, -15, 15, 15); for (x, y) in [(8, 0), (16, 0), (15, -1), (15, 7)] { r.lay(x, y, true); } assert_eq!(rooms(&mut r), 4);
        let mut r = Rails::default(); ring(&mut r, 0, 0, 3, 3); assert_eq!(rooms(&mut r), 1); let mut r = Rails::default(); ring(&mut r, 0, 0, 2, 2); assert_eq!(rooms(&mut r), 0);
    }
}
