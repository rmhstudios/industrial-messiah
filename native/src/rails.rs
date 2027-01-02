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
use round::{Round, Trip, ROOM};

const DIRS: [(i32, i32); 4] = [(1, 0), (0, 1), (-1, 0), (0, -1)];
const NONE: u32 = u32::MAX;
const UP: f32 = 2.0;
const DOWN: f32 = 4.0;
const COAST: f32 = 1.0; // m/s²
const TOP: f32 = 14.0;
const BEND: f32 = 7.0; // m/s, at best and on turns
const AXLE: f32 = 0.9;
const HORSES: f32 = 1.6;
const CHARIOT: f32 = 4.6; // middles behind the noses
const GAP: f32 = 3.0; // to a car of another, whatever the blocks say
const SIGHT: f32 = 40.0; // how far ahead another one counts as in the way
const TURN: f32 = 2.0;
const AGAIN: f32 = 2.0;
const REIN: f32 = 0.6; // seconds
const BLOCKED: u32 = 40_000;
const ROUND: u32 = 30_000; // what a held block and a turn add to a way, in mm
const NEVER: u32 = 1 << 31; // to turn back at once, unless there is no other way
const WRONG: u32 = 2_000_000; // each tile against the way round, where others run too
const LEGS: usize = 12; // trips of each one that decide which way round is best
const NEXT: usize = 2; // blocks on the ways of others out of which one goes that steps aside
const SAME: f32 = 20.0; // seconds within which a ring that somebody left for a moment is still the same
const HANG: f32 = 5.0;
const WIDE: f32 = 30.0;
const ALONE: f32 = 60.0; // seconds without a place to land after which another one may rise, after which it looks beside its way too, and after which another one rises even if that leaves it no place
const RISE: f32 = 1.0;
const HIGH: f32 = 5.5; // seconds to go up or come down, and how many metres that is
const STATES: usize = 1500; // looked at in a tick, for all together

fn back(h: u8) -> u8 {
    (h + 2) & 3
}
/// The speed from which it can still be down to `u` after `w` metres, when it only hears of it once a tick.
fn brake(w: f32, u: f32, dt: f32) -> f32 {
    u.max(DOWN * ((dt * dt + 2.0 * w.max(0.0) / DOWN + u * u / (DOWN * DOWN)).sqrt() - dt))
}
fn need(v: f32) -> f32 {
    v * v / (2.0 * DOWN)
}

#[derive(Clone, Copy)]
struct Cell {
    x: i32,
    y: i32,
    n: [u32; 4],
    beacon: bool,
    block: u32,
    live: bool,
}
impl Cell {
    fn mask(&self) -> u8 {
        (0..4).fold(0, |m, h| m | ((self.n[h] != NONE) as u8) << h)
    }
}

/// One tile of a way: come in by heading `i`, left by heading `o`, `at` metres after the way began.
#[derive(Clone, Copy, PartialEq, Debug)]
struct Step {
    x: i32,
    y: i32,
    slot: u32,
    i: u8,
    o: u8,
    at: f32,
}
impl Step {
    fn len(&self) -> f32 {
        if self.i == self.o {
            2.0
        } else {
            FRAC_PI_2
        }
    }
    fn end(&self) -> f32 {
        self.at + self.len()
    }
    fn mid(&self) -> f32 {
        self.at + self.len() * 0.5
    }
    fn point(&self, s: f32) -> (f32, f32) {
        let d = |h: u8| (DIRS[h as usize].0 as f32, DIRS[h as usize].1 as f32);
        let ((ix, iy), (ox, oy)) = (d(self.i), d(self.o));
        let (cx, cy) = (self.x as f32 * 2.0 + 1.0 - ix, self.y as f32 * 2.0 + 1.0 - iy);
        if self.i == self.o {
            return (cx + ix * s, cy + iy * s);
        }
        let (sin, cos) = s.sin_cos();
        (cx + ox * (1.0 - cos) + ix * sin, cy + oy * (1.0 - cos) + iy * sin)
    }
}

#[derive(Clone, Copy, PartialEq, Default, Debug)]
enum Said {
    #[default]
    Fine,
    Waits(i64),
    NoWay,
    Broken,
}

/// It turns round only where it stands. A stop closer than it is long, or an arm whose switch it stands across, it reaches from further away: `Seeks` looks for the
/// nearest place from which there is a way, and with `Goes` that place is where it steps aside to.
#[derive(Clone, Copy, PartialEq, Default, Debug)]
enum Shunt {
    #[default]
    No,
    Seeks,
    Goes,
}

#[derive(Default)]
struct Train {
    id: i64,
    carts: usize,
    path: Vec<Step>,
    pos: f32,
    v: f32,
    tail: usize,
    nose: usize,
    grant: usize, // steps before this one are ours, as far as blocks go
    goal: Option<(i32, i32)>,
    still: bool,
    reins: bool,
    throttle: f32,
    side: i8,
    back: f32,
    turn: f32,    // seconds left of turning round, or
    round: bool,  // it wants to as soon as it stands
    turned: bool, // it did and has not run since: it does not turn back at once, or two could do so before one another for ever
    seek: bool,
    balk: bool,
    retry: f32,
    deny: i64,
    under: i64,
    look: i64,
    way_left: f32,
    said: Said,
    rev: i32,
    told: bool,
    last: Option<(i32, i32)>, // where it arrived last
    runs: bool,               // it has somewhere to go, now or after a stay
    gave: bool,               // it has stepped aside since it arrived last
    shunt: Shunt,             // whether it runs on to turn round, since there is no way from how it stands
    tried: bool,              // it was its turn to step aside, and there was no place for it
    knot: f32,
    calm: f32, // seconds since it was caught in a ring of waiting ones, and since it was in one last
    up: bool,
    high: f32,                 // it is in the air, and how far it is up, 0 to 1
    land: Option<f32>,         // in the air: where on its way it will come down, once there is a place
    first: bool,               // the ring it stood in was opened: it gets on before all others
    late: f32,                 // seconds since it arrived last, as far as it was under way
    lost: bool,                // it looks for a place to come down that is not on its way
    aside: Option<(i32, i32)>, // where it steps aside to
    fresh: bool,
    mine: bool,
    heard: f32,
    pace: f32,
    age: f32,
    early: Option<(i32, f32, f32)>,
    goes: bool, // the client's side
    run: f32,
    load: f32,
    heat: f32,
    low: bool,
}
impl Train {
    fn long(&self) -> f32 {
        long(self.carts)
    }
    fn stand(&self) -> bool {
        self.v <= 0.0
    }
    /// Where its noses stand or will stand again.
    fn rest(&self) -> f32 {
        if self.up {
            self.land.unwrap_or(self.pos)
        } else {
            self.pos
        }
    }
    /// In the air, and nobody knows yet where it will come down.
    fn hangs(&self) -> bool {
        self.up && self.land.is_none()
    }
    /// The tiles on which it stands with its noses at `to`, and a little more behind it.
    fn bed(&self, to: f32) -> &[Step] {
        &self.path[self.index(to - self.long() - 1.0, self.tail)..=self.index(to, self.nose)]
    }
    /// How many metres a car is up. They follow one another as over a hill.
    fn lift(&self, n: usize) -> f32 {
        if self.high <= 0.0 {
            return 0.0;
        }
        let k = (self.high * (1.0 + 0.15 * self.carts as f32) - 0.15 * n as f32).clamp(0.0, 1.0);
        HIGH * k * k * (3.0 - 2.0 * k)
    }
    /// It wants to get on, so somebody else in the same block has to let it.
    fn wants(&self) -> bool {
        self.goes
            || !self.up
                && !self.still
                && self.turn <= 0.0
                && !self.round
                && self.said != Said::NoWay
                && self.said != Said::Broken
                && if self.reins { self.throttle > 0.0 || self.v > 0.0 } else { self.goal.is_some() && !self.balk }
    }
    /// Track is missing under it.
    fn torn(&self) -> bool {
        self.path[self.tail..=self.nose].iter().any(|s| s.slot == NONE)
    }
    fn index(&self, s: f32, hint: usize) -> usize {
        let mut k = hint.min(self.path.len() - 1);
        while k > 0 && s < self.path[k].at {
            k -= 1;
        }
        while k + 1 < self.path.len() && s >= self.path[k].end() {
            k += 1;
        }
        k
    }
    /// On by one moment: as fast as `want`, but down to nothing after `w` metres and slower through bends.
    fn roll(&mut self, want: f32, w: f32, dt: f32) {
        let mut want = want.min(brake(w, 0.0, dt));
        let first = self.index(self.pos - 6.0, self.nose);
        for s in &self.path[first..] {
            let d = s.at - self.pos;
            if d > need(TOP) + 2.0 {
                break;
            }
            if s.i != s.o {
                want = want.min(if d > 0.0 { brake(d, BEND, dt) } else { BEND });
            }
        }
        self.v = want.clamp((self.v - DOWN * dt).max(0.0), self.v + UP * dt);
        if self.v < 0.01 && want < 0.01 {
            self.v = 0.0;
        }
        self.turned &= self.v < 1.0;
        self.pos += self.v * dt;
        self.run += self.v * dt;
        self.place();
    }
    fn place(&mut self) {
        self.nose = self.index(self.pos, self.nose);
        self.tail = self.index(self.pos - self.long() + 0.001, self.nose);
    }
    fn point(&self, s: f32) -> (f32, f32) {
        let k = &self.path[self.index(s, self.nose)];
        k.point(s - k.at)
    }
    /// Where something stands whose middle is `behind` the noses, and which way it looks.
    fn stands(&self, behind: f32) -> (f32, f32, f32, f32) {
        let ((ax, ay), (bx, by)) = (self.point(self.pos - behind + AXLE), self.point(self.pos - behind - AXLE));
        let (dx, dy) = (ax - bx, ay - by);
        let l = dx.hypot(dy).max(0.001);
        ((ax + bx) * 0.5, (ay + by) * 0.5, dx / l, dy / l)
    }
    fn car(&self, n: usize) -> (f32, f32, f32, f32) {
        self.stands(middle(n))
    }
    fn measure(&mut self) {
        let mut at = 0.0;
        for s in &mut self.path {
            s.at = at;
            at += s.len();
        }
    }
    /// The way begins again under its tail: older steps are forgotten, metres count from there, and everybody has to be told.
    /// How the first tile was entered is never told. Where nobody could guess it, the way begins one tile earlier.
    fn trim(&mut self, cells: &[Cell]) {
        self.place();
        let k = self.tail;
        let was = self.path[k].end();
        self.path.drain(..k);
        self.grant = self.grant.saturating_sub(k);
        let s = self.path[0];
        let guess = back(through(cells, s.slot, back(s.o)));
        let mut first = 0;
        if guess != s.i {
            let o = if s.slot == NONE { NONE } else { cells[s.slot as usize].n[back(s.i) as usize] };
            if o == NONE {
                self.path[0].i = guess;
            } else {
                self.path.insert(0, step(cells, o, back(through(cells, o, back(s.i))), s.i));
                self.grant += 1;
                first = 1;
            }
        }
        self.measure();
        self.pos =
            (self.pos + self.path[first].end() - was).max(self.long() - 0.5).min(self.path[self.path.len() - 1].end());
        self.nose = 0;
        self.place();
        self.rev = self.rev % 1000 + 1;
        self.told = false;
        self.age = 9.0;
    }
    /// The step gets another way out. Noses on it keep their share of the way across.
    fn bend(&mut self, k: usize, o: u8) {
        let was = self.path[k].len();
        self.path[k].o = o;
        let s = self.path[k];
        if self.nose == k {
            self.pos = s.at + (self.pos - s.at) * s.len() / was;
        }
    }
    /// Head and tail swap. Of what was ahead one tile stays, to know how the last one was left.
    fn swap(&mut self, cells: &[Cell]) {
        self.place();
        let tail = self.pos - self.long();
        let (a, mut b) = (self.tail, self.nose);
        if b + 1 < self.path.len() && self.path[b + 1].slot != NONE {
            b += 1;
        }
        let end = self.path[b].end();
        self.path.truncate(b + 1);
        self.path.drain(..a);
        self.path.reverse();
        for s in &mut self.path {
            (s.i, s.o) = (back(s.o), back(s.i));
        }
        self.measure();
        self.pos = end - tail;
        self.nose = self.path.len() - 1;
        self.grant = 0;
        self.trim(cells);
    }
    /// The way ends where its goal is, and nothing is missing on it.
    fn leads(&self) -> bool {
        let e = self.path[self.path.len() - 1];
        self.aside.or(self.goal) == Some((e.x, e.y)) && self.path[self.nose..].iter().all(|s| s.slot != NONE)
    }
}
/// The heading by which one leaves a tile when nobody chose: straight on, or round the only corner.
fn through(cells: &[Cell], slot: u32, i: u8) -> u8 {
    if slot == NONE {
        return i;
    }
    let n = &cells[slot as usize].n;
    if n[i as usize] != NONE {
        return i;
    }
    let mut o = (0..4u8).filter(|&h| h != back(i) && n[h as usize] != NONE);
    match (o.next(), o.next()) {
        (Some(h), None) => h,
        _ => i,
    }
}
/// Whether one may leave by `o` after coming in by `i`. A crossing goes straight only.
fn may(c: &Cell, i: u8, o: u8) -> bool {
    o != back(i) && c.n[o as usize] != NONE && (o == i || c.mask() != 15)
}
fn step(cells: &[Cell], slot: u32, i: u8, o: u8) -> Step {
    let c = &cells[slot as usize];
    Step { x: c.x, y: c.y, slot, i, o, at: 0.0 }
}
fn long(carts: usize) -> f32 {
    7.4 + 4.0 * carts as f32
}
fn middle(n: usize) -> f32 {
    if n == 0 {
        CHARIOT
    } else {
        5.6 + 4.0 * n as f32
    }
}
fn yaw(dx: f32, dy: f32) -> f32 {
    (-dx).atan2(-dy)
}

/// One search at a time, over tiles and the heading they are entered by. It may last several ticks.
#[derive(Default)]
struct Seek {
    who: i64,
    went: Option<(i32, i32)>,
    up: bool,
    lost: bool,
    aside: bool,
    shunt: bool,
    body: [Vec<u32>; 2],
    crowd: bool,
    home: u32,
    off: [u32; 2],
    long: u32,
    far: u32,
    bar: Vec<bool>,
    good: Vec<bool>,
    asked: bool,
    busy: Vec<bool>,
    back: Vec<bool>,
    deep: Vec<u32>,
    rev: i32,
    base: usize,
    goal: u32,
    heap: BinaryHeap<Reverse<(u32, u32)>>,
    cost: Vec<u32>,
    from: Vec<u32>,
    seen: Vec<u32>,
    gen: u32,
    lock: [(u32, u8); 2],
    best: u32,
    last: u32,
    enter: u8,
    next: usize,
    found: Vec<(u32, u8)>,
}
const FRONT: u32 = NONE - 1;
const TAIL: u32 = NONE - 2; // where a way begins

#[derive(Default)]
pub struct Rails {
    tiles: FxHashMap<(i32, i32), u32>,
    cells: Vec<Cell>,
    free: Vec<u32>,
    dirty: bool,
    trains: Vec<Train>,
    held: Vec<i64>,   // block: who holds it
    blind: Vec<bool>, // block: one lamp is the only way in and out
    cover: Vec<i64>,  // cell: whose cars are on it, or will be before they can stop
    covered: Vec<u32>,
    trips: Vec<(Trip, i64)>, // from where to where, and who goes there
    stale: bool,             // `round` is not that of this track, or there are new trips
    round: Round,            // which way each track is gone where several run
    order: Vec<usize>,
    stack: Vec<u32>,
    seek: Seek,
    events: Vec<i32>,
    patience: f32, // seconds that a ring of waiting ones stands before one of them goes up. 0: none does
}
impl Rails {
    // ------------------------------------------------------------ track
    fn lay(&mut self, x: i32, y: i32, beacon: bool) {
        self.dirty = true;
        if let Some(&k) = self.tiles.get(&(x, y)) {
            self.cells[k as usize].beacon = beacon;
            return;
        }
        let mut c = Cell { x, y, n: [NONE; 4], beacon, block: NONE, live: true };
        for (h, d) in DIRS.iter().enumerate() {
            if let Some(&o) = self.tiles.get(&(x + d.0, y + d.1)) {
                c.n[h] = o;
            }
        }
        let k = self.free.pop().unwrap_or(self.cells.len() as u32);
        if k as usize == self.cells.len() {
            self.cells.push(c);
            self.cover.push(0);
        } else {
            self.cells[k as usize] = c;
            self.cover[k as usize] = 0;
        }
        for h in 0..4 {
            if c.n[h] != NONE {
                self.cells[c.n[h] as usize].n[(h + 2) & 3] = k;
            }
        }
        self.tiles.insert((x, y), k);
    }
    fn lift(&mut self, x: i32, y: i32) {
        let Some(k) = self.tiles.remove(&(x, y)) else { return };
        self.dirty = true;
        let c = &mut self.cells[k as usize];
        c.live = false;
        let n = c.n;
        self.free.push(k);
        for h in 0..4 {
            if n[h] != NONE {
                self.cells[n[h] as usize].n[(h + 2) & 3] = NONE;
            }
        }
    }
    fn slot(&self, x: i32, y: i32) -> u32 {
        self.tiles.get(&(x, y)).copied().unwrap_or(NONE)
    }
    fn mask(&self, x: i32, y: i32) -> u8 {
        self.tiles.get(&(x, y)).map_or(0, |&k| self.cells[k as usize].mask())
    }
    fn shape(&self, x: i32, y: i32) -> (i32, i32) {
        if self.slot(x, y) == NONE {
            return (0, 0);
        }
        let m = self.mask(x, y);
        let has = |h: i32| m >> (h & 3) & 1 == 1;
        let first = |f: &dyn Fn(i32) -> bool| (0..4).find(|&h| f(h)).unwrap_or(0);
        match m.count_ones() {
            0 => (1, 0),
            1 => (1, first(&has)),
            2 if m == 5 || m == 10 => (2, first(&has)),
            2 => (3, first(&|h| has(h) && has(h + 1))),
            3 => (4, first(&|h| !has(h))),
            _ => (5, 0),
        }
    }
    /// After a change of track: blocks are counted anew, and every way looks again whether it is whole.
    fn mend(&mut self) {
        if !self.dirty {
            return;
        }
        self.dirty = false;
        let mut n = 0;
        for c in &mut self.cells {
            c.block = NONE;
        }
        for k in 0..self.cells.len() {
            if !self.cells[k].live || self.cells[k].block != NONE {
                continue;
            }
            self.cells[k].block = n;
            if !self.cells[k].beacon {
                self.stack.push(k as u32);
                while let Some(a) = self.stack.pop() {
                    for o in self.cells[a as usize].n {
                        if o != NONE {
                            let c = &mut self.cells[o as usize];
                            if c.block == NONE && !c.beacon {
                                c.block = n;
                                self.stack.push(o);
                            }
                        }
                    }
                }
            }
            n += 1;
        }
        let mut door = vec![NONE; n as usize];
        self.blind.clear();
        self.blind.resize(n as usize, false);
        for (k, c) in self.cells.iter().enumerate().filter(|c| c.1.live && c.1.beacon) {
            for o in c.n {
                if o != NONE {
                    let b = self.cells[o as usize].block as usize;
                    self.blind[b] = door[b] == NONE || door[b] == k as u32 && self.blind[b];
                    door[b] = k as u32;
                }
            }
        }
        self.stale = true;
        self.round = Round::blank(self.cells.len());
        self.held.clear();
        self.held.resize(n as usize, 0);
        self.seek.who = 0;
        for i in 0..self.trains.len() {
            for k in 0..self.trains[i].path.len() {
                let s = self.trains[i].path[k];
                self.trains[i].path[k].slot = self.slot(s.x, s.y);
            }
            let t = &mut self.trains[i];
            if t.path[t.nose..].iter().any(|s| s.slot == NONE) || t.stand() || t.said != Said::Fine {
                t.seek = true;
            }
        }
        self.claim(0.0);
    }

    // ------------------------------------------------------------ trains
    fn find(&self, id: i64) -> Option<usize> {
        self.trains.iter().position(|t| t.id == id)
    }
    fn enter(&mut self, t: Train) {
        let k = self.trains.iter().position(|o| o.id > t.id).unwrap_or(self.trains.len());
        self.trains.insert(k, t);
    }
    /// Goes back along the track for `left` more metres, straight where it can. `way` holds what is there already, from its front to its back.
    fn behind(&self, way: &mut Vec<Step>, left: f32) -> bool {
        if left <= 0.0 {
            return true;
        }
        let s = way[way.len() - 1];
        let h = back(s.i);
        let k = self.cells[s.slot as usize].n[h as usize];
        if k == NONE || way.iter().any(|w| w.slot == k) {
            return false;
        }
        let first = through(&self.cells, k, h);
        for o in [first, h, (h + 1) & 3, (h + 3) & 3]
            .into_iter()
            .enumerate()
            .filter(|&(n, o)| n == 0 || o != first && may(&self.cells[k as usize], h, o))
            .map(|(_, o)| o)
        {
            let last = step(&self.cells, k, back(o), s.i);
            way.push(last);
            if self.behind(way, left - last.len()) {
                return true;
            }
            way.pop();
        }
        false
    }
    /// Whether somebody else than these two holds a block of these tiles or stands on them.
    fn taken(&self, ids: [i64; 2], way: &[Step]) -> bool {
        let free = |id: i64| id == 0 || ids.contains(&id);
        way.iter()
            .any(|s| !free(self.held[self.cells[s.slot as usize].block as usize]) || !free(self.cover[s.slot as usize]))
    }
    fn sits(&mut self, id: i64, up: bool) -> bool {
        self.mend();
        if let Some(k) = self.find(id) {
            self.trains[k].up = up;
        }
        self.claim(0.0);
        let Some(k) = self.find(id) else { return false };
        let t = &self.trains[k];
        let p = &t.path[t.tail..=t.nose];
        t.pos >= t.long() - 0.6
            && !t.torn()
            && p.windows(2).all(|s| s[1].i != back(s[0].i) || s[0].i == s[0].o)
            && p.iter().all(|s| s.o == s.i || may(&self.cells[s.slot as usize], s.i, s.o))
            && (up || !p.iter().any(|s| ![0, id].contains(&self.cover[s.slot as usize])))
    }
    fn put(&mut self, id: i64, x: i32, y: i32, carts: usize) -> bool {
        self.mend();
        self.claim(0.0);
        let k = self.slot(x, y);
        if k == NONE || self.find(id).is_some() {
            return false;
        }
        let mut way = vec![];
        for ahead in [true, false] {
            for i in 0..4u8 {
                let o = through(&self.cells, k, i);
                if ahead != (self.cells[k as usize].n[o as usize] != NONE) {
                    continue;
                }
                let first = step(&self.cells, k, i, o);
                way.clear();
                way.push(first);
                if !self.behind(&mut way, long(carts) - first.len() * 0.5) || self.taken([id, 0], &way) {
                    continue;
                }
                way.reverse();
                let mut t = Train { id, carts, path: way, heat: 1.0, ..Default::default() };
                t.measure();
                t.nose = t.path.len() - 1;
                t.pos = t.path[t.nose].mid();
                t.trim(&self.cells);
                self.enter(t);
                self.claim(0.0);
                return true;
            }
        }
        false
    }
    /// More or fewer carts. False when there is no free track for them behind it.
    fn carts(&mut self, id: i64, n: usize) -> bool {
        self.mend();
        self.claim(0.0);
        let Some(k) = self.find(id) else { return false };
        let t = &self.trains[k];
        if t.torn() || t.up || t.high > 0.0 {
            return false;
        }
        let end = t.path[t.tail];
        let mut way = vec![end];
        if !self.behind(&mut way, long(n) - (t.pos - end.at)) || self.taken([id, 0], &way) {
            return false;
        }
        way.reverse();
        way.pop();
        let add: f32 = way.iter().map(Step::len).sum();
        let t = &mut self.trains[k];
        t.pos += add - end.at;
        t.path.splice(..t.tail, way);
        t.measure();
        t.carts = n;
        t.nose = 0;
        t.grant = 0;
        t.trim(&self.cells);
        self.claim(0.0);
        true
    }
    fn send(&mut self, id: i64, x: i32, y: i32) {
        let Some(k) = self.find(id) else { return };
        let t = &mut self.trains[k];
        t.goal = Some((x, y));
        (t.aside, t.shunt) = (None, Shunt::No);
        t.runs = true;
        t.seek = true;
        t.balk = false;
        t.retry = 0.0;
        t.said = Said::Fine;
        let Some(trip) = t.last.filter(|&a| a != (x, y)).map(|a| (a, (x, y))) else { return };
        if self.trips.contains(&(trip, id)) {
            return;
        }
        self.stale |= !self.trips.iter().any(|t| t.0 == trip);
        self.trips.push((trip, id));
        let mut own = self.trips.iter().enumerate().filter(|t| t.1 .1 == id);
        let first = own.next().unwrap().0;
        if own.count() >= LEGS {
            self.trips.remove(first);
        }
    }
    fn halt(&mut self, id: i64) {
        if let Some(k) = self.find(id) {
            let t = &mut self.trains[k];
            t.goal = None;
            (t.aside, t.shunt) = (None, Shunt::No);
            t.runs = false;
            t.seek = false;
            t.balk = false;
            t.said = Said::Fine;
        }
    }
    fn reins(&mut self, id: i64, on: bool) {
        let Some(k) = self.find(id) else { return };
        if self.trains[k].up {
            return;
        }
        self.halt(id);
        let t = &mut self.trains[k];
        if t.reins == on {
            return;
        }
        (t.reins, t.throttle, t.side, t.back) = (on, 0.0, 0, 0.0);
        if !on || !t.stand() && need(t.v) > 1.0 {
            return;
        }
        // Where it was going is forgotten, so that the next switch is the driver's.
        t.place();
        let e = if t.pos <= t.path[t.nose].mid() + 0.01 { t.nose } else { (t.nose + 1).min(t.path.len() - 1) };
        if e + 1 == t.path.len() {
            return;
        }
        t.path.truncate(e + 1);
        let s = t.path[e];
        t.bend(e, through(&self.cells, s.slot, s.i));
        t.trim(&self.cells);
    }

    // ------------------------------------------------------------ whose block is whose
    /// Everybody holds what is under it and what it cannot stop before any more. After that one in the air has its choice of what is free, and then those get on
    /// who have not arrived for longest.
    fn claim(&mut self, dt: f32) {
        let Rails { cells, trains, held, cover, covered, .. } = self;
        for k in covered.drain(..) {
            cover[k as usize] = 0;
        }
        held.fill(0);
        let block = |s: &Step| cells[s.slot as usize].block as usize;
        for t in trains.iter_mut() {
            t.place();
            if !t.hangs() {
                hold(t, cells, held, cover, covered);
            }
        }
        for t in trains.iter_mut().filter(|t| !t.up) {
            // what was granted before stays, unless a change of track gave it to somebody who is in there
            let b = t.index(t.pos + need(t.v), t.nose) + 1;
            if !t.wants() {
                t.grant = b;
                continue;
            }
            for k in b..t.grant {
                let s = &t.path[k];
                if s.slot != NONE && [0, t.id].contains(&held[block(s)]) {
                    held[block(s)] = t.id;
                    continue;
                }
                t.grant = k;
                while t.grant > b && cells[t.path[t.grant - 1].slot as usize].beacon {
                    t.grant -= 1;
                    held[block(&t.path[t.grant])] = 0;
                }
                break;
            }
        }
        if dt <= 0.0 {
            return;
        }
        self.settle();
        let Rails { cells, trains, held, blind, order, .. } = self;
        let block = |s: &Step| cells[s.slot as usize].block as usize;
        order.clear();
        order.extend(0..trains.len());
        order.sort_unstable_by(|&a, &b| {
            trains[b].first.cmp(&trains[a].first).then(trains[b].late.total_cmp(&trains[a].late)).then(a.cmp(&b))
        });
        for &n in order.iter() {
            let t = &mut trains[n];
            t.deny = 0;
            if !t.wants() {
                continue;
            }
            let v = t.v + UP * dt;
            let reach = t.pos + need(v) + v * dt + 2.0;
            while t.grant < t.path.len() && t.path[t.grant].at < reach {
                // A lamp's own tile only together with what lies behind it: nobody stands on a lamp and bars both sides.
                let (a, lit) = (t.grant, |s: &Step| s.slot != NONE && cells[s.slot as usize].beacon);
                let mut b = a;
                while b + 1 < t.path.len() && lit(&t.path[b]) {
                    b += 1;
                }
                while b > a && t.path[b].slot == NONE {
                    b -= 1;
                }
                if t.path[a].slot == NONE {
                    break;
                }
                let other = |s: &&Step| ![0, t.id].contains(&held[block(s)]);
                if let Some(s) = t.path[a..=b].iter().find(other) {
                    t.deny = held[block(s)];
                    break;
                }
                // Nor does one go up to a dead end while somebody is in there, who has to come out by the same way.
                let own = block(&t.path[b]);
                if let Some(s) = t.path[b + 1..]
                    .iter()
                    .find(|s| s.slot == NONE || !lit(s) && block(s) != own)
                    .filter(|s| s.slot != NONE && !t.reins)
                {
                    let c = block(s);
                    if blind[c] && ![0, t.id].contains(&held[c]) {
                        t.deny = held[c];
                        break;
                    }
                }
                for s in &t.path[a..=b] {
                    held[block(s)] = t.id;
                }
                t.grant = b + 1;
                t.first = false;
            }
        }
    }

    // ------------------------------------------------------------ movement
    /// One chariot for one moment, by its goal or by its reins.
    fn drive(&mut self, n: usize, dt: f32) {
        let t = &self.trains[n];
        let id = t.id;
        // Two in one block after a change of track: the lower number goes first, except when it is the other one that stands in its way.
        let yields = t.under != 0
            && self.find(t.under).is_some_and(|j| {
                let o = &self.trains[j];
                o.wants() && !(o.look == id && t.look != o.id)
            });
        let Rails { cells, trains, cover, covered, events, .. } = self;
        let t = &mut trains[n];
        if t.up {
            fly(t, cells, dt);
            return;
        }
        if t.high > 0.0 {
            t.high = (t.high - dt / RISE).max(0.0);
            return;
        }
        if t.turn > 0.0 {
            if !t.still {
                t.turn -= dt;
                if t.turn <= 0.0 {
                    t.turn = 0.0;
                    t.turned = true;
                    t.swap(cells);
                    t.seek = t.goal.is_some();
                }
            }
            return;
        }
        let broken = t.torn();
        if broken && t.said != Said::Broken {
            t.said = Said::Broken;
            events.extend([id as i32, 6, 0]);
        } else if !broken && t.said == Said::Broken {
            t.said = Said::Fine;
            t.told = false;
            t.seek = t.goal.is_some();
        }
        if t.stand() && !broken && !t.still {
            if t.reins && t.throttle < 0.0 {
                t.back += dt;
                if t.back >= REIN {
                    t.back = f32::MIN;
                    t.round = true;
                }
            } else if t.throttle >= 0.0 {
                t.back = 0.0;
            }
            if t.round {
                t.round = false;
                t.turn = TURN;
                return;
            }
            if t.balk {
                t.balk = false;
                t.seek = true;
            }
        }
        if t.goal.is_some() || t.reins && t.wants() {
            t.late += dt;
        }
        if t.reins && !broken {
            grow(cells, t, dt);
        }
        let end = t.path[t.path.len() - 1];
        let (mut w, mut by) = (end.mid() - t.pos, 0);
        if t.grant < t.path.len() {
            let b = t.path[t.grant].at - 1.0 - t.pos;
            if b < w {
                (w, by) = (b, t.deny);
            }
        }
        t.look = 0;
        for s in t.path[t.nose + 1..].iter() {
            if s.at - t.pos > SIGHT {
                break;
            }
            if s.slot == NONE {
                continue;
            }
            let c = cover[s.slot as usize];
            if c != 0 && c != id {
                t.look = c;
                let b = s.at - GAP - t.pos;
                if b < w {
                    (w, by) = (b, c);
                }
                break;
            }
        }
        if yields {
            (w, by) = (0.0, t.under);
        }
        t.way_left = if broken { 0.0 } else { w.max(0.0) };
        let wants = t.wants() || t.reins && t.throttle < 0.0;
        let want = if broken || yields || t.still || t.round || !t.reins && !wants {
            0.0
        } else if !t.reins {
            TOP
        } else if t.throttle > 0.0 {
            TOP * t.throttle.min(1.0)
        } else if t.throttle < 0.0 {
            0.0
        } else {
            (t.v - COAST * dt).max(0.0)
        };
        let was = t.v;
        t.roll(want, w, dt);
        spread(t, t.tail, cover, covered);
        if !t.still
            && t.aside == Some((end.x, end.y))
            && t.nose + 1 == t.path.len()
            && end.mid() - t.pos < 0.05
            && t.stand()
        {
            if t.shunt == Shunt::Goes {
                t.pos = t.pos.max(end.mid());
            } else {
                t.gave = true;
            }
            (t.aside, t.shunt, t.seek) = (None, Shunt::No, true);
            return;
        }
        if !t.still
            && t.aside.is_none()
            && t.goal == Some((end.x, end.y))
            && t.nose + 1 == t.path.len()
            && end.mid() - t.pos < 0.05
            && was <= DOWN * dt
        {
            t.pos = t.pos.max(end.mid());
            t.v = 0.0;
            t.last = t.goal;
            t.goal = None;
            t.seek = false;
            (t.tried, t.gave, t.late, t.knot, t.calm) = (false, false, 0.0, 0.0, SAME);
            t.said = Said::Fine;
            events.extend([id as i32, 1, 0]);
            return;
        }
        if t.stand() && by != 0 && (w < 0.3 || yields) && t.wants() {
            if t.said != Said::Waits(by) {
                t.said = Said::Waits(by);
                t.retry = 0.0;
                events.extend([id as i32, 4, by as i32]);
            }
        } else if t.v > 0.1 && matches!(t.said, Said::Waits(_)) {
            t.said = Said::Fine;
            events.extend([id as i32, 5, 0]);
        }
        if t.stand() && t.goal.is_some() && (matches!(t.said, Said::Waits(_) | Said::NoWay) || !t.leads()) {
            t.retry += dt;
            if t.retry >= AGAIN {
                t.retry = 0.0;
                t.seek = true;
            }
        }
    }
    /// For each one the ring of waiting ones in which it is caught, by the first in it, and whether it stands in the ring itself or only behind it.
    fn rings(&self) -> Vec<Option<(usize, bool)>> {
        let n = self.trains.len();
        let next: Vec<usize> = self
            .trains
            .iter()
            .map(|t| {
                if let (Said::Waits(o), true) = (t.said, t.stand() && t.wants() && t.turn <= 0.0) {
                    self.find(o).unwrap_or(n)
                } else {
                    n
                }
            })
            .collect();
        // Who follows the waiting for as many steps as there are chariots has come into a ring, if there is one.
        (0..n)
            .map(|k| {
                let mut a = k;
                for _ in 0..n {
                    if a == n {
                        return None;
                    }
                    a = next[a];
                }
                if a == n {
                    return None;
                }
                let (end, mut first, mut within) = (a, a, false);
                loop {
                    first = first.min(a);
                    within |= a == k;
                    a = next[a];
                    if a == end {
                        return Some((first, within));
                    }
                }
            })
            .collect()
    }
    /// Who waits in a ring would stand there for ever. After a while the one of them goes up who has not arrived for longest, and passes over the others. Those behind
    /// a ring stay down, or it would never open, and a driver decides alone. While one in the air has no place to come down yet, only somebody goes up from the same net
    /// who leaves it one, or after a minute any second one.
    fn whirlwind(&mut self, dt: f32) {
        if self.patience <= 0.0 {
            return;
        }
        let rings = self.rings();
        for (t, r) in self.trains.iter_mut().zip(&rings).filter(|t| !t.0.up) {
            t.calm = if r.is_some() || t.aside.is_some() && t.shunt == Shunt::No { 0.0 } else { t.calm + dt };
            t.knot = if t.calm < SAME { t.knot + dt } else { 0.0 };
        }
        let nets: Vec<u32> = self.trains.iter().map(|t| self.net(t)).collect();
        let ripe = |k: &usize| {
            let t = &self.trains[*k];
            let mut up = (0..nets.len()).filter(|&j| self.trains[j].hangs() && nets[j] == nets[*k]);
            let (hangs, more) = (up.next(), up.next());
            rings[*k].is_some_and(|r| r.1 || hangs.is_some())
                && !t.reins
                && t.knot >= if hangs.is_some() { HANG.min(self.patience) } else { self.patience }
                && hangs
                    .is_none_or(|j| self.landing(j, t.id).is_some() || more.is_none() && self.trains[j].knot > ALONE)
        };
        let open = |k: usize| self.landing(k, 0).is_some();
        let Some(k) = (0..rings.len()).filter(ripe).max_by(|&a, &b| {
            rings[a]
                .map(|r| r.1)
                .cmp(&rings[b].map(|r| r.1))
                .then(open(a).cmp(&open(b)))
                .then(self.trains[a].late.total_cmp(&self.trains[b].late))
                .then(b.cmp(&a))
        }) else {
            return;
        };
        // All that a ring has waited counts anew. Those in it get on before others who want the same, so that each comes to where the next one stood, and at last there is a place.
        for (t, r) in self.trains.iter_mut().zip(&rings) {
            if r.map(|r| r.0) == rings[k].map(|r| r.0) {
                t.knot = 0.0;
                t.first = r.is_some_and(|r| r.1);
            }
        }
        let t = &mut self.trains[k];
        (t.up, t.land, t.said, t.aside, t.shunt, t.retry, t.first) =
            (true, None, Said::Fine, None, Shunt::No, 0.0, false);
        self.events.extend([t.id as i32, 5, 0]);
        self.claim(0.0);
        self.settle();
    }
    /// What hangs together with the track ahead of it.
    fn net(&self, t: &Train) -> u32 {
        t.path[t.nose..].iter().find(|s| s.slot != NONE).map_or(0, |s| self.round.net[s.slot as usize])
    }
    /// Whether all of these tiles are there, and nobody but these two has one of them or its block.
    fn empty(&self, ids: [i64; 2], bed: &[Step]) -> bool {
        bed.iter().all(|s| s.slot != NONE) && !self.taken(ids, bed)
    }
    /// Who is in the air gets a place before anybody on the ground gets on, or it would never find one: the first on its way that is free.
    /// It hangs over the place where it rose until then. If that is free after a while, it comes down there again.
    fn settle(&mut self) {
        if self.patience <= 0.0 {
            return;
        }
        let mut all: Vec<usize> = (0..self.trains.len()).filter(|&k| self.trains[k].up).collect();
        all.sort_by(|&a, &b| self.trains[b].knot.total_cmp(&self.trains[a].knot));
        for k in all {
            let t = &self.trains[k];
            if let Some(to) = t.land {
                if self.empty([t.id, 0], t.bed(to)) {
                    continue;
                }
                let t = &mut self.trains[k];
                (t.land, t.told) = (None, false);
            }
            let t = &self.trains[k];
            if !t.stand() || t.turn > 0.0 {
                continue;
            }
            let to =
                self.landing(k, 0).or_else(|| (t.knot > HANG && self.empty([t.id, 0], t.bed(t.pos))).then_some(t.pos));
            if to.is_none() {
                continue;
            }
            let Rails { cells, trains, held, cover, covered, .. } = self;
            let t = &mut trains[k];
            (t.land, t.told) = (to, false);
            hold(t, cells, held, cover, covered);
        }
    }
    /// The nearest place ahead on its way where it can come down: a free block with room, and nobody where its carts will stand. What `but` has counts as free.
    fn landing(&self, k: usize, but: i64) -> Option<f32> {
        let (t, cells) = (&self.trains[k], &self.cells);
        let p = &t.path;
        let block = |n: usize| if p[n].slot == NONE { NONE } else { cells[p[n].slot as usize].block };
        let mut e = t.nose;
        let only = !t.leads() && p[e..].iter().all(|s| s.slot != NONE);
        while e + 1 < p.len() {
            let a = e + 1;
            e = a;
            let b = block(a);
            while e + 1 < p.len() && block(e + 1) == b {
                e += 1;
            }
            if b == NONE || ![0, but].contains(&self.held[b as usize]) {
                continue;
            }
            let end = e + 1 == p.len();
            if !end && only {
                continue;
            }
            if !end && p[e].end() - p[a].at < t.long().min(ROOM as f32 * 2.0) {
                continue;
            }
            let to = (p[a].at + t.long() + 2.0).min(if end { p[e].mid() } else { p[e].end() - 1.0 });
            if to > t.pos && self.empty([t.id, but], t.bed(to)) {
                return Some(to);
            }
        }
        None
    }
    /// There is no track ahead of it any more on which it could come down, and some is missing beneath it. It comes down where it is, as soon as nobody is there, and waits until somebody mends it.
    fn fall(&mut self, k: usize) {
        let t = &self.trains[k];
        let bed = t.bed(t.pos);
        if bed.iter().all(|s| s.slot != NONE)
            || bed.iter().any(|s| s.slot != NONE && ![0, t.id].contains(&self.cover[s.slot as usize]))
        {
            return;
        }
        let t = &mut self.trains[k];
        (t.up, t.grant, t.seek) = (false, 0, t.goal.is_some());
        self.claim(0.0);
    }
    fn tick(&mut self, dt: f32) {
        self.mend();
        self.events.clear();
        let n = (dt / 0.1001).ceil().max(1.0);
        let dt = dt / n;
        for _ in 0..n as usize {
            self.claim(dt);
            for k in 0..self.trains.len() {
                self.drive(k, dt);
            }
        }
        self.whirlwind(dt * n);
        self.search();
        for t in &mut self.trains {
            warm(t, dt * n);
            if !t.told {
                // what they heard of it before counts no more with a new way, so it says again what still holds
                t.told = true;
                self.events.extend([t.id as i32, 2, 0]);
                match t.said {
                    Said::Fine => {}
                    Said::Waits(o) => self.events.extend([t.id as i32, 4, o as i32]),
                    Said::NoWay => self.events.extend([t.id as i32, 3, 0]),
                    Said::Broken => self.events.extend([t.id as i32, 6, 0]),
                }
            }
        }
    }

    // ------------------------------------------------------------ ways
    fn search(&mut self) {
        let mut left = STATES;
        while left > 0 {
            if self.seek.who == 0 && !self.begin() {
                return;
            }
            if self.look_about(&mut left) {
                self.decide();
                self.seek.who = 0;
            }
        }
    }
    /// Of those who are caught in the same ring as this one, who gives way: who arrived last of the ring itself. Who tried in vain is left out. When all in the ring
    /// have, those behind them make room, and then it begins again. Nobody does it twice on one trip, or all others would pass it for ever.
    fn gives_way(&mut self, rings: &[Option<(usize, bool)>], k: usize) -> Option<usize> {
        let mut all: Vec<usize> = (0..rings.len())
            .filter(|&j| {
                !self.trains[j].gave && !self.trains[j].reins && rings[j].is_some_and(|r| r.0 == rings[k].unwrap().0)
            })
            .collect();
        if all.iter().all(|&j| self.trains[j].tried) {
            for &j in &all {
                self.trains[j].tried = false;
            }
        }
        all.retain(|&j| !self.trains[j].tried);
        all.into_iter().max_by_key(|&j| (rings[j].unwrap().1, Reverse(self.trains[j].late.to_bits()), j))
    }
    /// Its next stop lies in a block that it has, so it would never let go of it, and somebody waits for it. Once on a trip it steps aside and lets them pass.
    fn keeps(&self, k: usize) -> bool {
        let t = &self.trains[k];
        let own = |g: &u32| self.held[self.cells[*g as usize].block as usize] == t.id;
        t.stand()
            && !t.gave
            && !t.tried
            && t.goal.and_then(|g| self.tiles.get(&g)).is_some_and(own)
            && self.trains.iter().any(|o| o.stand() && o.said == Said::Waits(t.id))
    }
    /// What those want next who wait for this one, straight or behind one another.
    fn wanted(&self, k: usize) -> Vec<bool> {
        let mut bar = vec![false; self.held.len()];
        let id = self.trains[k].id;
        for (j, t) in self.trains.iter().enumerate() {
            let mut o = t.said;
            let mut n = 0;
            while let Said::Waits(w) = o {
                if w == id || n > 16 {
                    break;
                }
                n += 1;
                o = self.find(w).map_or(Said::Fine, |w| self.trains[w].said);
            }
            if j == k || !matches!(o, Said::Waits(w) if w == id) {
                continue;
            }
            let mut n = 0;
            let mut last = NONE;
            for s in t.path[t.nose..].iter().filter(|s| s.slot != NONE) {
                let c = &self.cells[s.slot as usize];
                if s.at > t.pos && c.block != last && !c.beacon {
                    last = c.block;
                    n += 1;
                    if n > NEXT {
                        break;
                    }
                }
                bar[c.block as usize] = true;
            }
        }
        bar
    }
    /// Which stretches others are on or about to come to, and out of which of them they come against the way round.
    fn look(&mut self, k: usize) {
        let goal = self.trains[k].goal.and_then(|g| self.tiles.get(&g)).map_or(0, |&g| self.round.stretch[g as usize]);
        let (round, q) = (&self.round, &mut self.seek);
        for v in [&mut q.busy, &mut q.back] {
            v.clear();
            v.resize(round.stretch.len() + 1, false);
        }
        for (j, t) in self.trains.iter().enumerate() {
            if j == k || !t.runs {
                continue;
            }
            let p = &t.path;
            for i in t.tail..p.len() {
                if p[i].slot == NONE {
                    continue;
                }
                let on = round.stretch[p[i].slot as usize] as usize;
                if t.goal.is_none() && i <= t.nose {
                    q.busy[on] = true;
                    continue;
                }
                if i + 1 == p.len() || p[i + 1].slot == NONE {
                    q.busy[on] |= !q.back[on];
                    continue;
                }
                let on = on.max(round.stretch[p[i + 1].slot as usize] as usize);
                if round.against(&self.cells, p[i].slot, p[i].o, p[i + 1].slot) {
                    q.back[on] = true;
                } else {
                    q.busy[on] = true;
                }
            }
        }
        q.busy[0] = false;
        q.back[0] = false;
        let t = &self.trains[k];
        let free = |s: u32| if q.busy[s as usize] || q.back[s as usize] { 0 } else { s };
        (q.home, q.off) = (
            free(goal),
            [t.nose, t.tail]
                .map(|i| t.path[i].slot)
                .map(|s| if s == NONE { 0 } else { free(round.stretch[s as usize]) }),
        );
    }
    fn begin(&mut self) -> bool {
        let n = self.trains.len();
        let Some(k) = (0..n).map(|k| (self.seek.next + k) % n).find(|&k| {
            let t = &self.trains[k];
            if t.up {
                t.hangs() && t.stand() && t.turn <= 0.0 && (t.lost || t.seek && t.goal.is_some())
            } else {
                t.seek && t.goal.is_some() && !t.still && !t.reins && !t.round && t.turn <= 0.0 && !t.torn()
            }
        }) else {
            return false;
        };
        let up = self.trains[k].up;
        if up && self.trains[k].path[self.trains[k].nose..].iter().all(|s| s.slot == NONE) {
            let t = &mut self.trains[k];
            (t.lost, t.seek) = (false, false);
            self.fall(k);
            return self.begin();
        }
        if self.stale && self.trains.iter().filter(|t| t.runs).count() > 1 {
            let Rails { trips, trains, .. } = self;
            trips.retain(|t| trains.iter().any(|o| o.id == t.1));
            let trips: Vec<Trip> = trips.iter().map(|t| t.0).collect();
            self.stale = false;
            self.round = Round::new(&self.cells, &trips);
        }
        let lost = up && !(self.trains[k].seek && self.trains[k].goal.is_some());
        let rings = self.rings();
        let aside = !up && if rings[k].is_some() { self.gives_way(&rings, k) == Some(k) } else { self.keeps(k) };
        let shunt = !up && !aside && self.trains[k].shunt == Shunt::Seeks;
        if aside {
            self.seek.bar = self.wanted(k);
        } else if rings[k].is_some() && self.trains[k].leads() {
            self.trains[k].seek = false;
            self.seek.next = (k + 1) % n;
            return self.begin();
        }
        let crowd = !lost
            && !self.stale
            && self
                .trains
                .iter()
                .enumerate()
                .any(|(j, t)| j != k && t.runs && !t.torn() && self.net(t) == self.net(&self.trains[k]));
        if crowd {
            self.look(k);
        }
        let t = &mut self.trains[k];
        (t.seek, t.lost) = (false, false);
        let q = &mut self.seek;
        (q.went, q.asked) = (t.aside.take(), false);
        q.next = (k + 1) % n;
        (q.up, q.aside, q.lost, q.shunt) = (up, aside, lost, shunt);
        let plain = !aside && !lost && !shunt;
        q.long = (t.long() * 1000.0) as u32 + 1000;
        q.far = 0;
        q.goal = t.goal.and_then(|g| self.tiles.get(&g)).copied().unwrap_or(NONE);
        q.crowd = crowd;
        // While it runs, a new way can only branch off where it could still stop, and in the air where there is track again.
        let sure = t.pos + need(t.v) + t.v * 0.5 + 1.0;
        let mut base = t.nose;
        if !t.stand() {
            while base + 1 < t.path.len() && t.path[base].at < sure && t.path[base + 1].slot != NONE {
                base += 1;
            }
        }
        while t.path[base].slot == NONE {
            base += 1;
        }
        (q.who, q.rev, q.base, q.best, q.last) = (t.id, t.rev, base, u32::MAX, NONE);
        q.heap.clear();
        let size = self.cells.len() * 4;
        if q.seen.len() < size {
            q.seen.resize(size, 0);
            q.cost.resize(size, 0);
            q.deep.resize(size, 0);
            q.from.resize(size, NONE);
        }
        q.gen = q.gen.wrapping_add(1);
        if q.gen == 0 {
            q.seen.fill(0);
            q.gen = 1;
        }
        if q.goal == NONE && (plain || shunt) {
            return true;
        }
        for b in &mut q.body {
            b.clear();
        }
        if shunt {
            q.body[0].extend(t.path[t.tail..base].iter().rev().map(|s| s.slot * 4 + s.i as u32));
            q.body[1].extend(t.path[t.tail + 1..=t.nose].iter().map(|s| s.slot * 4 + back(s.o) as u32));
        }
        let s = t.path[base];
        let early = base > t.nose || t.pos <= s.mid() + 0.01;
        q.lock = [(FRONT, if early { 255 } else { s.o }), (TAIL, 255)];
        q.reach(s.slot * 4 + s.i as u32, 0, 0, FRONT);
        if plain && (early || t.stand()) && s.slot == q.goal {
            q.best = 0;
            q.last = FRONT;
        }
        if t.stand() && t.path[t.tail].slot != NONE {
            // the other way round: its tail would be its nose
            let s = t.path[t.tail];
            let early = t.pos - t.long() >= s.mid() - 0.01;
            q.lock[1].1 = if early { 255 } else { back(s.i) };
            let round = if lost {
                0
            } else if t.turned {
                NEVER
            } else {
                ROUND
            };
            q.reach(s.slot * 4 + back(s.o) as u32, round, 0, TAIL);
            if plain && s.slot == q.goal && q.best > round {
                q.best = round;
                q.last = TAIL;
            }
        }
        true
    }
    /// Looks at up to `left` states. True when the best way is known, or that there is none.
    fn look_about(&mut self, left: &mut usize) -> bool {
        let Rails { cells, held, cover, round, seek: q, .. } = self;
        while *left > 0 {
            let Some(Reverse((cost, node))) = q.heap.pop() else { return true };
            if cost >= q.best {
                return true;
            }
            if cost > q.cost[node as usize] {
                continue;
            }
            *left -= 1;
            let (slot, i) = (node / 4, (node % 4) as u8);
            let c = cells[slot as usize];
            let deep = q.deep[node as usize];
            q.far = q.far.max(cost);
            // `deep`: mm of free track up to this tile, and one more. A bend is shorter than a straight.
            let place = !c.beacon
                && if q.shunt { q.from[node as usize] < TAIL } else { (q.lost || q.aside) && deep + 785 > q.long };
            if place && !q.asked {
                q.asked = true;
                q.judge(cells);
                *left = left.saturating_sub(q.good.len() / 4);
                if q.shunt && !q.near() {
                    return true;
                }
            }
            if place && q.leads_from(cells, node) {
                (q.goal, q.last, q.enter, q.best) = (slot, q.from[node as usize], i, cost);
                return true;
            }
            let lock = q.lock.iter().find(|l| l.0 == q.from[node as usize]).map_or(255, |l| l.1);
            for o in 0..4u8 {
                if if lock != 255 { o != lock || c.n[o as usize] == NONE } else { !may(&c, i, o) } {
                    continue;
                }
                let k = c.n[o as usize];
                let len = if o == i { 2000 } else { 1571 };
                if q.lost || q.aside {
                    let b = cells[k as usize].block as usize;
                    let own = if q.aside { q.who } else { 0 };
                    let free = [0, own].contains(&held[b]) && [0, own].contains(&cover[k as usize]);
                    if q.aside && !free {
                        continue;
                    }
                    let deep = if !free || q.aside && q.bar[b] {
                        0
                    } else if deep == 0 {
                        1
                    } else {
                        deep + len
                    };
                    q.reach(k * 4 + o as u32, cost + len, deep, node);
                    continue;
                }
                let cost = cost
                    .saturating_add(len + q.toll(&c, &cells[k as usize], held) + q.astray(cells, round, slot, o, k))
                    .min(NONE - 1);
                if k == q.goal && cost < q.best && !q.shunt {
                    (q.best, q.last, q.enter) = (cost, node, o);
                }
                q.reach(k * 4 + o as u32, cost, 0, node);
            }
        }
        false
    }
    fn decide(&mut self) {
        let Some(k) = self.find(self.seek.who) else { return };
        let Rails { cells, trains, held, round, seek: q, events, .. } = self;
        let t = &mut trains[k];
        if t.goal.is_none() && !q.up {
            return;
        }
        if t.rev != q.rev || t.turn > 0.0 || t.up != q.up || t.land.is_some() {
            t.seek = t.goal.is_some();
            return;
        }
        if q.last == NONE || q.shunt {
            t.aside = q.went;
            if !t.leads() {
                t.aside = None;
            }
        } // held up on its way aside it goes on with that, or it would stand on a point it cannot take
        let leads = t.leads() && t.said != Said::NoWay;
        let lost = q.lost;
        if q.last == NONE && q.up {
            if lost {
                t.seek = !leads && t.goal.is_some();
                if q.far < q.long {
                    self.fall(k);
                }
            }
            return;
        } // after a turn it has no way until it finds one
        if q.aside && q.last == NONE {
            t.tried = true;
            t.seek = !leads;
            return;
        }
        if q.shunt {
            t.shunt = if leads { Shunt::Goes } else { Shunt::No };
        } else if q.last == NONE && q.goal != NONE && (!leads && t.stand() || leads && t.shunt == Shunt::Goes) {
            (t.shunt, t.seek) = (Shunt::Seeks, true);
            return;
        }
        if q.last == NONE {
            if leads {
                return;
            }
            if !t.stand() {
                t.balk = true;
            } else if t.said != Said::NoWay {
                t.said = Said::NoWay;
                t.retry = 0.0;
                events.extend([t.id as i32, 3, 0]);
            }
            return;
        }
        // From the goal back to where the way began.
        q.found.clear();
        let mut root = q.last;
        if root < TAIL {
            q.found.push((q.goal, q.enter));
            while q.from[root as usize] < TAIL {
                q.found.push((root / 4, (root % 4) as u8));
                root = q.from[root as usize];
            }
            root = q.from[root as usize];
        }
        if lost && q.found.iter().take(q.long as usize / 2000).any(|f| held[cells[f.0 as usize].block as usize] != 0) {
            return;
        } // somebody came first
        if !q.aside && !lost && leads {
            // the way it has is as good, or it would have to change while it runs
            let mut was = 0u32;
            for s in t.path[q.base..].windows(2) {
                was = was.saturating_add(
                    if s[0].i == s[0].o { 2000 } else { 1571 }
                        + q.toll(&cells[s[0].slot as usize], &cells[s[1].slot as usize], held)
                        + q.astray(cells, round, s[0].slot, s[0].o, s[1].slot),
                );
            }
            if !t.stand() || q.best + 1000 >= was {
                return;
            }
        }
        if root == TAIL {
            t.turn = TURN;
            if q.shunt {
                (t.aside, t.shunt) = (None, Shunt::Seeks);
            }
            (t.lost, t.seek) = (lost, !lost);
            if t.said == Said::NoWay {
                t.said = Said::Fine;
            }
            return;
        }
        let b = q.base;
        let s = t.path[b];
        if !t.stand() && t.pos + need(t.v) > s.at && b + 1 < t.path.len() {
            t.seek = true;
            return;
        } // it has run too far meanwhile
        t.path.truncate(b + 1);
        t.grant = t.grant.min(b + 1);
        for &(slot, h) in q.found.iter().rev() {
            let e = t.path.len() - 1;
            t.bend(e, h);
            t.path.push(step(cells, slot, h, h));
        }
        let e = t.path.len() - 1;
        let s = t.path[e];
        t.bend(e, through(cells, s.slot, s.i));
        t.balk = false;
        t.said = Said::Fine;
        t.shunt = if q.shunt { Shunt::Goes } else { Shunt::No };
        if q.aside || q.shunt {
            let c = &cells[q.goal as usize];
            t.aside = Some((c.x, c.y));
        }
        let old = t.pos - t.path[t.nose].at;
        let nose = t.nose;
        t.measure();
        t.pos = t.path[nose].at + old;
        t.trim(cells);
    }

    // ------------------------------------------------------------ the client's side
    fn follow(&mut self, id: i64, carts: usize, rev: i32, (x, y): (i32, i32), way: &[u8], land: Option<f32>) -> bool {
        self.mend();
        let mut path = Vec::with_capacity(way.len() + 1);
        let (mut x, mut y) = (x, y);
        let mut i = way.first().map_or(0, |h| h & 3);
        let mut whole = true;
        for n in 0..=way.len() {
            let slot = self.slot(x, y);
            whole &= slot != NONE;
            let o = way.get(n).map_or(through(&self.cells, slot, i), |h| h & 3);
            if n == 0 {
                i = back(through(&self.cells, slot, back(o)));
            }
            path.push(Step { x, y, slot, i, o, at: 0.0 });
            i = o;
            x += DIRS[o as usize].0;
            y += DIRS[o as usize].1;
        }
        let k = match self.find(id) {
            Some(k) => k,
            None => {
                self.enter(Train { id, heat: 1.0, fresh: true, ..Default::default() });
                self.find(id).unwrap()
            }
        };
        let t = &mut self.trains[k];
        let old = std::mem::replace(&mut t.path, path);
        t.carts = carts;
        t.rev = rev;
        t.land = land;
        t.told = true;
        t.grant = 0;
        t.measure();
        t.age = 9.0;
        // It stays where it is seen, if that place is on the new way too.
        let at = old.get(t.nose).copied();
        let same = at.and_then(|s| t.path.iter().position(|n| (n.x, n.y, n.i) == (s.x, s.y, s.i)).map(|n| (n, s)));
        if let Some((n, s)) = same {
            t.pos = t.path[n].at + (t.pos - s.at) * t.path[n].len() / s.len();
            t.nose = n;
            if t.pos < t.long() - 2.0 {
                t.fresh = true;
            }
            // What the driver chose at the next switch and the host has not heard of yet
            if t.mine {
                let e = t.path[t.path.len() - 1];
                if let Some(m) = old.iter().rposition(|o| (o.x, o.y, o.i) == (e.x, e.y, e.i)) {
                    if m + 1 < old.len() {
                        let e = t.path.len() - 1;
                        t.bend(e, old[m].o);
                        t.path.extend_from_slice(&old[m + 1..]);
                        t.measure();
                    }
                }
            }
        } else {
            t.fresh = true;
            t.turn = 0.0;
        }
        if t.fresh {
            t.pos = t.long().min(t.path[t.path.len() - 1].mid());
            t.nose = 0;
        }
        t.place();
        if let Some((r, d, v)) = t.early.take() {
            if r == rev {
                let up = t.up;
                self.hear(id, r, d, v, up);
            }
        }
        whole
    }
    fn hear(&mut self, id: i64, rev: i32, dist: f32, speed: f32, up: bool) {
        let Some(k) = self.find(id) else { return };
        let t = &mut self.trains[k];
        t.up = up;
        if !dist.is_finite() || !speed.is_finite() {
            return;
        }
        if rev != t.rev {
            t.early = Some((rev, dist, speed));
            return;
        }
        (t.heard, t.pace, t.age) = (dist, speed, 0.0);
        if t.fresh || (dist - t.pos).abs() > 8.0 {
            t.pos = dist.clamp(0.0, t.path[t.path.len() - 1].end());
            t.v = speed;
            t.fresh = false;
            t.place();
        }
    }
    /// Everybody but `mine` moves as it was heard. Mine moves by its reins, and is only drawn gently to where the host has it.
    fn run(&mut self, dt: f32, mine: i64) {
        self.mend();
        self.events.clear();
        if let Some(k) = self.find(mine) {
            if !self.trains[k].reins {
                self.reins(mine, true);
            }
        }
        let n = (dt / 0.0501).ceil().clamp(1.0, 20.0);
        let dt = dt / n;
        for t in &mut self.trains {
            let m = t.id == mine;
            if t.mine && !m {
                t.reins = false;
                t.turn = 0.0;
            }
            t.mine = m;
            t.goes = !m && t.pace > 0.3;
        }
        for _ in 0..n as usize {
            self.claim(dt);
            for k in 0..self.trains.len() {
                let t = &mut self.trains[k];
                t.age += dt;
                t.high = if t.up { t.high + dt / RISE } else { t.high - dt / RISE }.clamp(0.0, 1.0);
                let end = t.path[t.path.len() - 1].mid();
                if t.mine {
                    if t.age < 0.5 && t.turn <= 0.0 {
                        t.pos = (t.pos + (t.heard + t.pace * t.age - t.pos) * 0.5 * dt).min(end);
                        t.place();
                    }
                    self.drive(k, dt);
                    continue;
                }
                let to = (t.heard + t.pace * t.age.min(1.0)).min(end.max(t.heard));
                let go = if t.age > 8.0 { 0.0 } else { (if to < end { t.pace } else { 0.0 }) + (to - t.pos) * 2.0 };
                t.pos += go * dt;
                t.run += go * dt;
                t.v = t.pace;
                t.place();
            }
        }
        for t in &mut self.trains {
            warm(t, dt * n);
            t.told = true;
        }
    }
    /// The first car within `r` of a point: whose, which, metres to its right, metres ahead of its middle, speed.
    fn touch(&self, x: f32, y: f32, r: f32) -> Option<(i64, usize, f32, f32, f32)> {
        for t in &self.trains {
            for n in (0..=t.carts).filter(|&n| t.lift(n) < 0.3) {
                let (cx, cy, fx, fy) = t.car(n);
                let (dx, dy) = (x - cx, y - cy);
                let (along, side) = (dx * fx + dy * fy, dy * fx - dx * fy);
                let (wide, before, after) = if n == 0 { (1.2, 4.6, 1.4) } else { (1.1, 1.8, 1.8) };
                if side.abs() < wide + r && along < before + r && along > -after - r {
                    return Some((t.id, n, side, along, t.v));
                }
            }
        }
        None
    }
}
impl Seek {
    /// What it costs besides metres to come into a block that another one holds.
    fn toll(&self, a: &Cell, b: &Cell, held: &[i64]) -> u32 {
        if a.block != b.block && ![0, self.who].contains(&held[b.block as usize]) {
            BLOCKED
        } else {
            0
        }
    }
    /// What it costs to leave tile `a` by heading `o`, onto tile `b`, when that is against the way round: too much, but on the stretch where it stands and on the
    /// one where its goal is while nobody else is about there. As much for a stretch out of which somebody comes against the way.
    fn astray(&self, cells: &[Cell], round: &Round, a: u32, o: u8, b: u32) -> u32 {
        if !self.crowd || cells[a as usize].block == cells[b as usize].block && !round.against(cells, a, o, b) {
            return 0;
        }
        let ends = [a, b].map(|k| round.stretch[k as usize]);
        if if round.against(cells, a, o, b) {
            !ends.iter().any(|s| *s != 0 && (*s == self.home || self.off.contains(s)))
        } else {
            self.back[ends[0].max(ends[1]) as usize]
        } {
            WRONG
        } else {
            0
        }
    }
    /// From which tiles, entered by which heading, there is a way to the goal. It stays empty when there is none even from where it is now: then any place will do.
    fn judge(&mut self, cells: &[Cell]) {
        self.good.clear();
        if self.goal == NONE {
            return;
        }
        self.good.resize(cells.len() * 4, false);
        let mut next: Vec<u32> = (0..4).map(|h| self.goal * 4 + h).collect();
        for &n in &next {
            self.good[n as usize] = true;
        }
        while let Some(n) = next.pop() {
            let h = (n % 4) as u8;
            let a = cells[n as usize / 4].n[back(h) as usize];
            if a == NONE {
                continue;
            }
            for i in (0..4).filter(|&i| may(&cells[a as usize], i, h)) {
                let m = a * 4 + i as u32;
                if !std::mem::replace(&mut self.good[m as usize], true) {
                    next.push(m);
                }
            }
        }
        if !self.shunt && !self.good.iter().zip(&self.seen).any(|(&good, &seen)| good && seen == self.gen) {
            self.good.clear();
        }
    }
    /// Whether any way to the goal comes past where it stands. Else the goal lies on other track, and there is no use in running about.
    fn near(&self) -> bool {
        self.body.iter().flatten().any(|&n| (0..4).any(|h| self.good[(n / 4 * 4 + h) as usize]))
    }
    /// Whether it could go on to its goal, forward or turned round, if it stood with its noses in the middle of this tile.
    fn leads_from(&self, cells: &[Cell], node: u32) -> bool {
        if self.good.is_empty() || self.good[node as usize] {
            return true;
        }
        let (mut n, mut o) = (node, through(cells, node / 4, (node % 4) as u8));
        let mut far = if o == (node % 4) as u8 { 1000 } else { 785 }; // mm back to where the tile begins
        let mut body: Option<std::slice::Iter<u32>> = None;
        while far + 1000 < self.long {
            // back along the way found, and further along where it stands now
            if body.is_none() {
                body = match self.from[n as usize] {
                    FRONT => Some(self.body[0].iter()),
                    TAIL => Some(self.body[1].iter()),
                    _ => None,
                };
            }
            let Some(a) = body.as_mut().map_or(Some(self.from[n as usize]), |b| b.next().copied()) else {
                return false;
            };
            o = (n % 4) as u8;
            n = a;
            far += if (n % 4) as u8 == o { 2000 } else { 1571 };
        }
        let (slot, i) = (n / 4, (n % 4) as u8);
        let half = if i == o { 1000 } else { 785 };
        if self.long <= far - half + 1000 {
            return self.good[(slot * 4) as usize + back(o) as usize];
        }
        let a = cells[slot as usize].n[back(i) as usize];
        a != NONE && self.good[(a * 4) as usize + back(i) as usize]
    }
    fn reach(&mut self, node: u32, cost: u32, deep: u32, from: u32) {
        let n = node as usize;
        if self.seen[n] == self.gen && self.cost[n] <= cost {
            return;
        }
        self.seen[n] = self.gen;
        self.cost[n] = cost;
        self.deep[n] = deep;
        self.from[n] = from;
        self.heap.push(Reverse((cost, node)));
    }
}
/// Takes the blocks and marks the tiles beneath it, up to where it can stop, or in the air where it will come down. Of the tiles a little more, so that nobody
/// passes close by its horses on a switch.
fn hold(t: &mut Train, cells: &[Cell], held: &mut [i64], cover: &mut [i64], covered: &mut Vec<u32>) {
    let to = t.rest();
    let (a, b) = (t.index(to - t.long() - 1.0, t.tail), t.index(if t.up { to } else { to + need(t.v) }, t.nose));
    t.under = 0;
    t.grant = if t.up { b + 1 } else { t.grant.clamp(b + 1, t.path.len()) };
    for s in t.path[a..=b].iter().filter(|s| s.slot != NONE) {
        let h = &mut held[cells[s.slot as usize].block as usize];
        if *h == 0 {
            *h = t.id;
        } else if *h != t.id && t.under == 0 {
            t.under = *h;
        }
    }
    spread(t, a, cover, covered);
}
fn spread(t: &Train, a: usize, cover: &mut [i64], covered: &mut Vec<u32>) {
    let b = t.index(if t.up { t.rest() } else { t.pos + need(t.v) } + 0.7, t.nose);
    for s in t.path[a..=b].iter().filter(|s| s.slot != NONE) {
        let c = &mut cover[s.slot as usize];
        if *c == 0 {
            *c = t.id;
            covered.push(s.slot);
        }
    }
}
/// Up, and over the others once there is a place where it can come down. There it is on the track again and only sinks. Without a place it hangs, and looks for
/// one elsewhere now and then.
fn fly(t: &mut Train, cells: &[Cell], dt: f32) {
    t.late += dt;
    t.high = (t.high + dt / RISE).min(1.0);
    if t.high < 1.0 {
        return;
    }
    let Some(to) = t.land else {
        t.roll(0.0, f32::MAX, dt);
        t.knot += dt;
        if t.turn > 0.0 {
            t.turn -= dt;
            if t.turn <= 0.0 {
                t.turn = 0.0;
                t.turned = true;
                t.swap(cells);
            }
            return;
        }
        t.retry += dt;
        if t.retry >= AGAIN {
            t.retry = 0.0;
            t.lost = t.knot > WIDE;
        }
        return;
    };
    if t.pos < to - 0.02 || !t.stand() {
        t.roll(TOP, to - t.pos, dt);
        return;
    }
    (t.up, t.land, t.knot, t.seek) = (false, None, 0.0, t.goal.is_some());
}
/// Under reins the way grows ahead of the noses. At a switch only when it has to be known, so that there is time to choose.
fn grow(cells: &[Cell], t: &mut Train, dt: f32) {
    let v = t.v + UP * dt;
    let far = need(v) + v * dt + 4.0;
    if t.path[t.path.len() - 1].mid() - t.pos >= far {
        return;
    }
    let mut any = false;
    loop {
        let e = t.path.len() - 1;
        let s = t.path[e];
        if s.slot == NONE || s.mid() - t.pos > far + 30.0 {
            break;
        }
        if e == t.nose && t.pos > s.mid() + 0.01 && s.o == s.i && cells[s.slot as usize].n[s.o as usize] == NONE {
            break;
        }
        let c = &cells[s.slot as usize];
        let ways = (0..4u8).filter(|&o| may(c, s.i, o)).count();
        if ways == 0 || ways > 1 && s.at - t.pos > far {
            break;
        }
        let side = (s.i as i8 + t.side).rem_euclid(4) as u8;
        let Some(o) = (if t.side != 0 && may(c, s.i, side) {
            Some(side)
        } else if may(c, s.i, s.i) {
            Some(s.i)
        } else if ways == 1 {
            (0..4u8).find(|&o| may(c, s.i, o))
        } else {
            None
        }) else {
            break;
        };
        t.bend(e, o);
        let k = c.n[o as usize];
        let mut n = step(cells, k, o, through(cells, k, o));
        n.at = t.path[e].end();
        t.path.push(n);
        any = true;
    }
    if any && !t.mine {
        t.trim(cells);
    }
}
/// The fire goes down and comes back slowly.
fn warm(t: &mut Train, dt: f32) {
    let to = if t.low { 0.25 } else { 1.0 };
    t.heat += (to - t.heat) * (dt * 1.5).min(1.0);
}

// ---------------------------------------------------------------- what is seen of it
const RAIL: f32 = 0.12; // the wheels stand this high over the ground
const WHEEL: f32 = 0.55;
const SMALL: f32 = 0.8; // radius of a wheel, and those of a cart beside it
/// A place in the world: right, up, back and where.
#[derive(Clone, Copy)]
struct Frame {
    r: Vector3,
    u: Vector3,
    b: Vector3,
    o: Vector3,
}
impl Frame {
    fn at(&self, p: Vector3) -> Frame {
        Frame { o: self.o + self.r * p.x + self.u * p.y + self.b * p.z, ..*self }
    }
    /// Rolls forward about its axle.
    fn roll(&self, a: f32) -> Frame {
        let (s, c) = a.sin_cos();
        Frame { u: self.u * c - self.b * s, b: self.b * c + self.u * s, ..*self }
    }
    fn size(&self, x: f32, y: f32) -> Frame {
        Frame { r: self.r * x, u: self.u * y, b: self.b * x, ..*self }
    }
    fn put(&self, to: &mut Vec<f32>, c: [f32; 4]) {
        let (r, u, b, o) = (self.r, self.u, self.b, self.o);
        to.extend_from_slice(&[r.x, u.x, b.x, o.x, r.y, u.y, b.y, o.y, r.z, u.z, b.z, o.z, c[0], c[1], c[2], c[3]]);
    }
}
/// Chariot, wheel, horse, leg, cart, cartwheel, load: a transform and [phase of the gait, heat, seed, load] each. All models look to -Z and stand at y = 0,
/// but wheels turn about their middle, and a leg hangs down from its shoulder.
fn draw(t: &Train, clock: f32, ground: &dyn Fn(f32, f32) -> f32, out: &mut [Vec<f32>; 7]) {
    let gait = t.run * 0.9;
    let go = (t.v / 6.0).clamp(0.0, 1.0);
    let seed = (t.id as f32 * 0.618).fract();
    let frame = |behind: f32, n: usize| {
        let (x, y, fx, fy) = t.stands(behind);
        let (a, b) = (ground(x + fx * AXLE, y + fy * AXLE), ground(x - fx * AXLE, y - fy * AXLE));
        let f = Vector3::new(fx, (a - b) / (2.0 * AXLE), fy).normalized();
        let r = Vector3::new(-fy, 0.0, fx);
        Frame { r, u: r.cross(f), b: -f, o: Vector3::new(x, (a + b) * 0.5 + RAIL + t.lift(n), y) }
    };
    let c = [gait, t.heat, seed, t.load];
    let f = frame(CHARIOT, 0);
    f.put(&mut out[0], c);
    for x in [-0.95, 0.95] {
        f.at(Vector3::new(x, WHEEL, 0.0)).roll(t.run / WHEEL).put(&mut out[1], c);
    }
    let f = frame(HORSES, 0);
    for (n, x) in [-0.55f32, 0.55].into_iter().enumerate() {
        // Side by side but not in step. Standing they breathe and shift a little.
        let p = gait + n as f32 * 1.1;
        let c = [p, t.heat, (seed + n as f32 * 0.37).fract(), t.load];
        let lift = go * 0.09 * (p.sin() + 1.0) + (1.0 - go) * 0.012 * (clock * 1.7 + n as f32 * 2.0 + seed * 6.0).sin();
        let h = f.at(Vector3::new(x, lift, 0.0)).roll(go * 0.07 * (p + 0.9).sin());
        h.put(&mut out[2], c);
        for (k, (lx, lz, after)) in
            [(-0.17, -0.62, 0.0), (0.17, -0.62, 0.7), (-0.17, 0.62, 3.0), (0.17, 0.62, 3.7f32)].into_iter().enumerate()
        {
            let q = p + after;
            let q = [q, t.heat, c[2], k as f32];
            h.at(Vector3::new(lx, 1.05, lz)).roll(-go * 0.75 * q[0].sin()).put(&mut out[3], q);
        }
    }
    for n in 1..=t.carts {
        let f = frame(middle(n), n);
        f.put(&mut out[4], c);
        for x in [-0.9, 0.9] {
            f.at(Vector3::new(x, WHEEL * SMALL, 0.0))
                .roll(t.run / (WHEEL * SMALL))
                .size(SMALL, SMALL)
                .put(&mut out[5], c);
        }
        if t.load > 0.0 {
            f.size(1.0, t.load.max(0.15)).put(&mut out[6], c);
        }
    }
}

/// Track, ways, blocks and movement for the rules and for the picture. One of these stands in every `Factory`.
#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeRails {
    r: Rails,
    bufs: [Vec<f32>; 7],
}

#[godot_api]
impl NativeRails {
    #[func]
    fn lay(&mut self, x: i64, y: i64, beacon: bool) {
        self.r.lay(x as i32, y as i32, beacon);
    }
    #[func]
    fn lift(&mut self, x: i64, y: i64) {
        self.r.lift(x as i32, y as i32);
    }
    #[func]
    fn has_rail(&self, x: i64, y: i64) -> bool {
        self.r.slot(x as i32, y as i32) != NONE
    }
    /// Bit `1 << heading` for each neighbour it joins.
    #[func]
    fn mask(&self, x: i64, y: i64) -> i64 {
        self.r.mask(x as i32, y as i32) as i64
    }
    /// (kind, quarter turns). 0 none, 1 end or alone, open to rot, 2 straight along rot, 3 curve from rot to rot + 1, 4 switch, rot is the side without track, 5 crossing.
    #[func]
    fn shape(&self, x: i64, y: i64) -> Vector2i {
        let (k, r) = self.r.shape(x as i32, y as i32);
        Vector2i::new(k, r)
    }
    #[func]
    fn block(&mut self, x: i64, y: i64) -> i64 {
        self.r.mend();
        let k = self.r.slot(x as i32, y as i32);
        if k == NONE {
            -1
        } else {
            self.r.cells[k as usize].block as i64
        }
    }
    /// The chariot that holds the block of this tile. 0: nobody.
    #[func]
    fn holder(&mut self, x: i64, y: i64) -> i64 {
        let b = self.block(x, y);
        if b < 0 {
            0
        } else {
            self.r.held[b as usize]
        }
    }

    /// Sets a chariot with its noses on this tile. False when it has no room there or somebody holds the block.
    #[func]
    fn put(&mut self, id: i64, x: i64, y: i64, carts: i64) -> bool {
        self.r.put(id, x as i32, y as i32, carts.clamp(0, 4) as usize)
    }
    #[func]
    fn carts(&mut self, id: i64, n: i64) -> bool {
        self.r.carts(id, n.clamp(0, 4) as usize)
    }
    #[func]
    fn take_off(&mut self, id: i64) {
        self.r.trains.retain(|t| t.id != id);
        self.r.claim(0.0);
    }
    #[func]
    fn send(&mut self, id: i64, x: i64, y: i64) {
        self.r.send(id, x as i32, y as i32);
    }
    #[func]
    fn halt(&mut self, id: i64) {
        self.r.halt(id);
    }
    /// Head and tail change places, once it stands. Takes 2 s.
    #[func]
    fn turn(&mut self, id: i64) {
        if let Some(k) = self.r.find(id) {
            let t = &mut self.r.trains[k];
            if t.turn <= 0.0 {
                t.round = true;
            }
        }
    }
    /// It brakes and stays, and forgets nothing.
    #[func]
    fn still(&mut self, id: i64, on: bool) {
        if let Some(k) = self.r.find(id) {
            self.r.trains[k].still = on;
        }
    }
    #[func]
    fn reins(&mut self, id: i64, on: bool) {
        self.r.reins(id, on);
    }
    /// What the driver wants: -1 to 1, and where to go at the next switch, -1 left, 0 ahead, 1 right.
    #[func]
    fn pull(&mut self, id: i64, throttle: f32, side: i64) {
        if let Some(k) = self.r.find(id) {
            let t = &mut self.r.trains[k];
            t.throttle = if throttle.is_finite() { throttle.clamp(-1.0, 1.0) } else { 0.0 };
            t.side = side.signum() as i8;
        }
    }
    /// The host's side. What happened, as triples [id, what, arg]: 1 arrived, 2 way changed, 3 no way, 4 waits for arg, 5 goes on, 6 way broken.
    /// `patience`: seconds that a ring of waiting ones stands before one of them passes over the others.
    #[func]
    fn tick(&mut self, dt: f32, patience: f32) -> PackedInt32Array {
        self.r.patience = patience;
        self.r.tick(dt);
        PackedInt32Array::from(self.r.events.as_slice())
    }

    /// [metres along its way, speed, x, z, yaw, number of the way], the place is the chariot's middle.
    #[func]
    fn row(&self, id: i64) -> PackedFloat32Array {
        let Some(k) = self.r.find(id) else { return PackedFloat32Array::new() };
        let t = &self.r.trains[k];
        let (x, y, dx, dy) = t.car(0);
        PackedFloat32Array::from(&[t.pos, t.v, x, y, yaw(dx, dy), t.rev as f32][..])
    }
    /// Whether it is in the air, until it begins to come down.
    #[func]
    fn up(&self, id: i64) -> bool {
        self.r.find(id).is_some_and(|k| self.r.trains[k].up)
    }
    /// Metres that a car is above the track.
    #[func]
    fn height(&self, id: i64, n: i64) -> f32 {
        self.r.find(id).map_or(0.0, |k| self.r.trains[k].lift(n.clamp(0, 4) as usize))
    }
    /// Metres along its way for a save and for clients: in the air the place where it will come down.
    #[func]
    fn rest(&self, id: i64) -> f32 {
        self.r.find(id).map_or(0.0, |k| self.r.trains[k].rest())
    }
    /// In the air without such a place.
    #[func]
    fn hangs(&self, id: i64) -> bool {
        self.r.find(id).is_some_and(|k| self.r.trains[k].hangs())
    }
    #[func]
    fn start(&self, id: i64) -> Vector2i {
        self.r.find(id).map_or(Vector2i::MAX, |k| {
            let s = &self.r.trains[k].path[0];
            Vector2i::new(s.x, s.y)
        })
    }
    /// One heading for each step of its way, from `start` on.
    #[func]
    fn way(&self, id: i64) -> PackedByteArray {
        self.r.find(id).map_or(PackedByteArray::new(), |k| {
            let p = &self.r.trains[k].path;
            PackedByteArray::from(p[..p.len() - 1].iter().map(|s| s.o).collect::<Vec<u8>>())
        })
    }
    /// Metres it may still run before something stops it.
    #[func]
    fn ahead(&self, id: i64) -> f32 {
        self.r.find(id).map_or(0.0, |k| self.r.trains[k].way_left)
    }

    /// A way as the host has it, also for a chariot nobody knew yet. `land`: where on it one in the air will come down, or less than 0. True when there is track all along it.
    #[func]
    fn follow(&mut self, id: i64, carts: i64, rev: i64, start: Vector2i, way: PackedByteArray, land: f32) -> bool {
        self.r.follow(
            id,
            carts.clamp(0, 4) as usize,
            rev as i32,
            (start.x, start.y),
            way.as_slice(),
            (land >= 0.0).then_some(land),
        )
    }
    /// Where the host has it on the way with this number, and whether it is in the air. The first one is taken as it is, and so sets a chariot after loading.
    #[func]
    fn hear(&mut self, id: i64, rev: i64, dist: f32, speed: f32, up: bool) {
        self.r.hear(id, rev as i32, dist, speed, up);
    }
    /// The client's side of `tick`. `mine`: the one whose reins this player has, 0 without.
    #[func]
    fn run(&mut self, dt: f32, mine: i64) {
        self.r.run(dt, mine);
    }
    /// Middle of a car and its yaw, as (x, z, yaw).
    #[func]
    fn car(&self, id: i64, n: i64) -> Vector3 {
        let Some(k) = self.r.find(id) else { return Vector3::ZERO };
        let (x, y, dx, dy) = self.r.trains[k].car(n.clamp(0, 4) as usize);
        Vector3::new(x, y, yaw(dx, dy))
    }
    /// Empty, or [id, car, metres to its right, metres ahead of its middle, speed] of the first car that touches a circle.
    #[func]
    fn touch(&self, p: Vector2, r: f32) -> PackedFloat32Array {
        self.r.touch(p.x, p.y, r).map_or(PackedFloat32Array::new(), |(id, n, side, along, v)| {
            PackedFloat32Array::from(&[id as f32, n as f32, side, along, v][..])
        })
    }
    /// Whether it stands on track from its noses to its tail, and nobody else is there. For one that was read from a save. `up`: it hung in the air and does so again,
    /// whoever is beneath.
    #[func]
    fn sits(&mut self, id: i64, up: bool) -> bool {
        self.r.sits(id, up)
    }
    /// Whose cars stand on this tile, or will come down on it. 0: nobody's.
    #[func]
    fn over(&self, x: i64, y: i64) -> i64 {
        self.r
            .trains
            .iter()
            .filter(|t| !t.hangs())
            .find(|t| {
                t.path[t.index(t.rest() - t.long() + 0.001, t.nose)..=t.index(t.rest(), t.nose)]
                    .iter()
                    .any(|s| (s.x as i64, s.y as i64) == (x, y))
            })
            .map_or(0, |t| t.id)
    }
    /// Only for the picture: how full the carts are, 0 to 1, and whether the fire burns low.
    #[func]
    fn dress(&mut self, id: i64, load: f32, low: bool) {
        if let Some(k) = self.r.find(id) {
            let t = &mut self.r.trains[k];
            t.load = load.clamp(0.0, 1.0);
            t.low = low;
        }
    }
    /// Seven buffers for MultiMeshes: chariot, wheel, horse, leg, cart, cartwheel, load. See `draw` for what a model has to be like.
    #[func]
    fn draw(&mut self, clock: f32, land: Gd<NativeTerrain>) -> VarArray {
        let l = land.bind();
        for b in &mut self.bufs {
            b.clear();
        }
        for t in &self.r.trains {
            draw(t, clock, &|x, z| l.bed(x, z), &mut self.bufs);
        }
        let mut o = VarArray::new();
        for b in &self.bufs {
            o.push(&PackedFloat32Array::from(b.as_slice()).to_variant());
        }
        o
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn line(r: &mut Rails, x0: i32, y0: i32, x1: i32, y1: i32) {
        let (dx, dy) = ((x1 - x0).signum(), (y1 - y0).signum());
        let (mut x, mut y) = (x0, y0);
        loop {
            r.lay(x, y, false);
            if (x, y) == (x1, y1) {
                break;
            }
            x += dx;
            y += dy;
        }
    }
    fn ring(r: &mut Rails, x: i32, y: i32, w: i32, h: i32) {
        line(r, x, y, x + w - 1, y);
        line(r, x + w - 1, y, x + w - 1, y + h - 1);
        line(r, x + w - 1, y + h - 1, x, y + h - 1);
        line(r, x, y + h - 1, x, y);
    }
    fn t(r: &Rails, id: i64) -> &Train {
        &r.trains[r.find(id).unwrap()]
    }
    fn way(r: &Rails, id: i64) -> Vec<u8> {
        let p = &t(r, id).path;
        p[..p.len() - 1].iter().map(|s| s.o).collect()
    }
    /// Ticks and gives back what was heard as (id, what, arg).
    fn tick(r: &mut Rails) -> Vec<(i32, i32, i32)> {
        r.tick(0.1);
        r.events.chunks(3).map(|e| (e[0], e[1], e[2])).collect()
    }
    fn until(r: &mut Rails, id: i32, what: i32, seconds: f32) -> Option<f32> {
        for k in 0..(seconds * 10.0).round() as i32 {
            if tick(r).iter().any(|e| (e.0, e.1) == (id, what)) {
                return Some((k + 1) as f32 * 0.1);
            }
        }
        None
    }
    fn noses(r: &Rails, id: i64) -> (f32, f32) {
        let t = t(r, id);
        t.point(t.pos)
    }
    fn stands_at(r: &Rails, id: i64, x: i32, y: i32) -> bool {
        let (a, b) = noses(r, id);
        t(r, id).v == 0.0 && (a - x as f32 * 2.0 - 1.0).abs() < 0.05 && (b - y as f32 * 2.0 - 1.0).abs() < 0.05
    }
    /// Middle line of a train, from its noses to its tail.
    fn spine(r: &Rails, id: i64) -> Vec<(f32, f32)> {
        let t = t(r, id);
        (0..=(t.long() * 2.0) as i32).map(|k| t.point(t.pos - k as f32 * 0.5)).collect()
    }
    fn gap(r: &Rails, a: i64, b: i64) -> f32 {
        let b = spine(r, b);
        spine(r, a).iter().flat_map(|p| b.iter().map(move |q| (p.0 - q.0).hypot(p.1 - q.1))).fold(f32::MAX, f32::min)
    }
    /// The blocks a train really stands in, from where its cars are and not from what the code believes.
    fn under(r: &Rails, id: i64) -> Vec<u32> {
        let mut v: Vec<u32> = spine(r, id)
            .iter()
            .map(|p| r.cells[r.slot((p.0 * 0.5).floor() as i32, (p.1 * 0.5).floor() as i32) as usize].block)
            .collect();
        v.sort();
        v.dedup();
        v
    }

    #[test]
    fn shapes() {
        let mut r = Rails::default();
        assert_eq!(r.shape(1, 0), (0, 0));
        r.lay(9, 9, false);
        assert_eq!(r.shape(9, 9), (1, 0));
        assert_eq!(r.mask(9, 9), 0);
        line(&mut r, 0, 0, 3, 0);
        line(&mut r, 0, 0, 0, 3);
        assert_eq!(r.shape(3, 0), (1, 2));
        assert_eq!(r.shape(0, 3), (1, 3));
        assert_eq!(r.shape(2, 0), (2, 0));
        assert_eq!(r.shape(0, 2), (2, 1));
        assert_eq!(r.shape(0, 0), (3, 0));
        assert_eq!(r.mask(0, 0), 3); // opens to +x and +y
        for rot in 0..4 {
            let mut q = Rails::default();
            q.lay(0, 0, false);
            for h in [rot, (rot + 1) & 3] {
                q.lay(DIRS[h].0, DIRS[h].1, false);
            }
            assert_eq!(q.shape(0, 0), (3, rot as i32));
        }
        r.lay(1, 1, false);
        r.lift(0, 1);
        r.lift(0, 2);
        assert_eq!(r.shape(1, 0), (4, 3));
        r.lay(1, -1, false);
        assert_eq!(r.shape(1, 0), (5, 0));
        r.lift(1, 1);
        assert_eq!(r.shape(1, 0), (4, 1));
        r.lift(1, 0);
        assert_eq!(r.shape(1, 0), (0, 0));
        assert_eq!(r.mask(2, 0), 1);
    }
    /// Rounds over these stops, each chariot begins at another one and stays there for a moment. How often each arrived, and the longest that one was under way.
    fn served(r: &mut Rails, ids: &[i64], stops: &[(i32, i32)], seconds: usize) -> (Vec<usize>, usize) {
        let mut at: Vec<usize> = (0..ids.len()).map(|i| i % stops.len()).collect();
        let (mut came, mut stay, mut last, mut long) = (vec![0; ids.len()], vec![0; ids.len()], vec![0; ids.len()], 0);
        for (i, &id) in ids.iter().enumerate() {
            r.send(id, stops[at[i]].0, stops[at[i]].1);
        }
        for k in 0..seconds * 10 {
            for e in tick(r) {
                if e.1 == 1 {
                    let i = ids.iter().position(|&id| id == e.0 as i64).unwrap();
                    came[i] += 1;
                    stay[i] = 20;
                    last[i] = k;
                }
            }
            for (i, &id) in ids.iter().enumerate() {
                if stay[i] > 0 {
                    stay[i] -= 1;
                    if stay[i] == 0 {
                        at[i] = (at[i] + 1) % stops.len();
                        r.send(id, stops[at[i]].0, stops[at[i]].1);
                    }
                }
                long = long.max(k - last[i]);
            }
        }
        (came, long / 10)
    }
    /// What people lay first: two stops side by side and one far away, an arm with a stop just past its switch, a short line, a cart more on a line that worked. The next stop is
    /// often nearer than the train is long. One alone always gets there, and with a second one, lamps and the whirlwind both do.
    #[test]
    fn near_stops() {
        let mut bad = vec![];
        let mut all = 0;
        for carts in [1usize, 2, 3, 4] {
            for a in [2, 9, 21] {
                for d in 1..14 {
                    for arm in [false, true] {
                        for two in [false, true] {
                            let mut r = Rails { patience: 20.0, ..Default::default() };
                            line(&mut r, 0, 0, 79, 0);
                            if arm {
                                line(&mut r, a, 1, a, 16);
                            }
                            if arm {
                                r.lay(a, 1, two);
                            }
                            if two {
                                line(&mut r, 40, 0, 40, 4);
                                line(&mut r, 40, 4, 60, 4);
                                line(&mut r, 60, 4, 60, 0);
                                for (x, y) in [(39, 0), (41, 0), (40, 1), (59, 0), (61, 0), (60, 1)] {
                                    r.lay(x, y, true);
                                }
                                assert!(r.put(2, 56, 4, carts));
                            }
                            assert!(r.put(1, 56, 0, carts));
                            let ids: &[i64] = if two { &[1, 2] } else { &[1] };
                            let stops =
                                if arm { [(a + d, 0), (a, 14), (70, 0)] } else { [(a, 0), (a + d, 0), (70, 0)] };
                            all += 1;
                            let (came, long) = served(&mut r, ids, &stops, if two { 1200 } else { 400 });
                            if came.iter().any(|&n| n < 6) || long > if two { 400 } else { 60 } {
                                bad.push((carts, a, d, arm, two, came, long));
                            }
                        }
                    }
                }
            }
        }
        println!("rails: {} of {all} with near stops do not work", bad.len());
        assert!(bad.is_empty(), "{bad:?}");
    }
    #[test]
    fn short_line() {
        for (long, carts) in [(10, 1), (10, 2), (12, 2), (12, 3), (14, 4), (20, 4)] {
            for gap in 0..3 {
                if super::long(carts) > (long - gap) as f32 * 2.0 - 1.0 {
                    continue;
                } // there is not that much track behind the stop
                let mut r = Rails::default();
                line(&mut r, 0, 0, long - 1, 0);
                assert!(r.put(1, long - 1, 0, carts));
                let (came, wait) = served(&mut r, &[1], &[(gap, 0), (long - 1 - gap, 0)], 300);
                assert!(
                    came[0] > 10 && wait < 40,
                    "{long} tiles, {carts} carts, {gap} from the ends: {came:?}, {wait} s"
                );
            }
        }
    }
    /// One cart after the other bought while it goes to and fro, also in the middle of a trip. None of them stops the line.
    #[test]
    fn more_carts() {
        for two in [false, true] {
            let mut r = Rails { patience: 20.0, ..Default::default() };
            line(&mut r, 0, 0, 79, 0);
            if two {
                for x in [30, 50] {
                    r.lay(x, 0, true);
                }
                assert!(r.put(2, 75, 0, 1));
            }
            assert!(r.put(1, 25, 0, 1));
            let ids: &[i64] = if two { &[1, 2] } else { &[1] };
            for carts in 2..=4 {
                let (came, _) = served(&mut r, ids, &[(14, 0), (18, 0), (60, 0)], 600);
                assert!(came.iter().all(|&n| n > 5), "{carts} {two} {came:?}");
                for _ in 0..300 {
                    if t(&r, 1).v == 0.0 && t(&r, 1).turn <= 0.0 && r.carts(1, carts) {
                        break;
                    }
                    tick(&mut r);
                }
                assert_eq!(t(&r, 1).carts, carts);
            }
            let (came, _) = served(&mut r, ids, &[(14, 0), (18, 0), (60, 0)], 600);
            assert!(came.iter().all(|&n| n > 5), "{two} {came:?}");
        }
    }
    /// Where there is no way it says so, and again whenever everybody has heard of a new way of its own, for that takes the word back.
    #[test]
    fn no_way_is_told_again() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 30, 0);
        line(&mut r, 0, 9, 30, 9);
        assert!(r.put(1, 12, 0, 1));
        r.send(1, 5, 9);
        let mut no = false;
        let mut hear = |r: &mut Rails, n: usize| {
            let mut told = 0;
            for _ in 0..n {
                for e in tick(r) {
                    no = e.1 == 3 || no && e.1 != 2;
                    told += (e.1 == 3) as i32;
                }
            }
            (no, told)
        };
        let (x, _) = noses(&r, 1);
        for carts in 2..4 {
            let (no, told) = hear(&mut r, 100);
            assert!(no && told < 3, "{told}");
            if carts == 2 {
                assert_eq!(noses(&r, 1).0, x);
            }
            assert!(r.carts(1, carts));
        }
        r.send(1, 6, 9);
        assert!(r.carts(1, 2));
        assert!(hear(&mut r, 100).0);
        r.lift(20, 0);
        r.lay(20, 0, false);
        assert!(hear(&mut r, 100).0);
        line(&mut r, 30, 1, 30, 8);
        assert!(until(&mut r, 1, 1, 60.0).is_some());
        assert!(stands_at(&r, 1, 6, 9));
    }
    /// On its way to where it can turn: no fire for a while, other orders, a driver, the track ahead gone and back, a cart more. It always arrives in the end.
    #[test]
    fn anything_while_it_shunts() {
        for what in 0..6 {
            for after in [3, 15, 30, 45, 60] {
                let mut r = Rails::default();
                line(&mut r, 0, 0, 40, 0);
                assert!(r.put(1, 20, 0, 2));
                r.send(1, 25, 0);
                assert!(until(&mut r, 1, 1, 30.0).is_some());
                r.send(1, 22, 0);
                for _ in 0..after {
                    tick(&mut r);
                }
                match what {
                    0 => {
                        r.trains[0].still = true;
                        for _ in 0..200 {
                            tick(&mut r);
                        }
                        r.trains[0].still = false;
                    }
                    1 => {
                        r.send(1, 24, 0);
                    }
                    2 => {
                        r.send(1, 38, 0);
                    }
                    3 => {
                        r.reins(1, true);
                        for _ in 0..30 {
                            tick(&mut r);
                        }
                        r.reins(1, false);
                        r.send(1, 22, 0);
                    }
                    4 => {
                        for x in [30, 12] {
                            r.lift(x, 0);
                        }
                        for _ in 0..100 {
                            tick(&mut r);
                        }
                        for x in [30, 12] {
                            r.lay(x, 0, false);
                        }
                    }
                    _ => {
                        for _ in 0..50 {
                            if r.carts(1, 4) {
                                break;
                            }
                            tick(&mut r);
                        }
                    }
                }
                let g = t(&r, 1).goal;
                if let Some((x, y)) = g {
                    assert!(until(&mut r, 1, 1, 60.0).is_some(), "{what} {after}");
                    assert!(stands_at(&r, 1, x, y));
                }
                assert_eq!(t(&r, 1).said, Said::Fine);
            }
        }
    }
    #[test]
    fn crossing_goes_straight() {
        let mut r = Rails::default();
        line(&mut r, -8, 0, 2, 0);
        line(&mut r, 0, -2, 0, 2);
        assert!(r.put(1, -2, 0, 0));
        assert_eq!(t(&r, 1).path[t(&r, 1).nose].o, 0);
        let n = way(&r, 1).len();
        r.send(1, 0, -2);
        assert_eq!(until(&mut r, 1, 3, 1.0), Some(0.1));
        r.send(1, 2, 0);
        assert!(until(&mut r, 1, 2, 1.0).is_some());
        assert_eq!(way(&r, 1).len(), n + 4);
        assert!(way(&r, 1).iter().all(|&h| h == 0));
        assert!(until(&mut r, 1, 1, 20.0).is_some());
        assert!(stands_at(&r, 1, 2, 0));
    }
    #[test]
    fn shortest_way() {
        let make = || {
            let mut r = Rails::default();
            ring(&mut r, 0, 0, 40, 10);
            assert!(r.put(1, 8, 0, 0));
            r
        };
        // It looks to +x. Its goal is nearer by the left, over (0, 0): there it has to turn round for.
        let mut r = make();
        r.send(1, 0, 5);
        r.tick(0.1);
        assert!(until(&mut r, 1, 2, 4.0).is_some());
        let n = way(&r, 1).len();
        assert!(n < 20, "{n}");
        assert!(until(&mut r, 1, 1, 30.0).is_some());
        assert!(stands_at(&r, 1, 0, 5));
        // Two ways round, one 16 tiles longer. A block held by another adds 40 m, which is more.
        let both = |held: bool| {
            let mut r = Rails::default();
            line(&mut r, -6, 0, 30, 0);
            line(&mut r, 5, 0, 5, 8);
            line(&mut r, 5, 8, 15, 8);
            line(&mut r, 15, 8, 15, 0);
            r.lay(6, 0, true);
            r.lay(14, 0, true);
            if held {
                assert!(r.put(2, 12, 0, 0));
            }
            assert!(r.put(1, 0, 0, 0));
            r.send(1, 25, 0);
            r.tick(0.1);
            way(&r, 1).len()
        };
        let (a, b) = (both(false), both(true));
        assert_eq!(b, a + 16);
        // 24 tiles longer is not worth it: it waits.
        let mut r = Rails::default();
        line(&mut r, -6, 0, 30, 0);
        line(&mut r, 5, 0, 5, 12);
        line(&mut r, 5, 12, 15, 12);
        line(&mut r, 15, 12, 15, 0);
        r.lay(6, 0, true);
        r.lay(14, 0, true);
        assert!(r.put(2, 12, 0, 0));
        assert!(r.put(1, 0, 0, 0));
        r.send(1, 25, 0);
        r.tick(0.1);
        assert_eq!(way(&r, 1).len(), a);
    }
    #[test]
    fn broken_way() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 60, 0);
        assert!(r.put(1, 10, 0, 2));
        r.send(1, 50, 0);
        for _ in 0..30 {
            tick(&mut r);
        }
        r.lift(40, 0);
        assert!(until(&mut r, 1, 3, 30.0).is_some());
        let (x, _) = noses(&r, 1);
        assert!(t(&r, 1).v == 0.0 && x < 80.0, "{x}");
        r.lay(40, 0, false);
        assert!(until(&mut r, 1, 2, 2.2).is_some());
        assert!(until(&mut r, 1, 1, 30.0).is_some());
        assert!(stands_at(&r, 1, 50, 0));
        // Under a cart
        r.send(1, 5, 0);
        for _ in 0..60 {
            tick(&mut r);
        }
        assert!(t(&r, 1).v > 5.0);
        let (x, y, ..) = t(&r, 1).car(1);
        let at = ((x * 0.5).floor() as i32, (y * 0.5).floor() as i32);
        let v = t(&r, 1).v;
        r.lift(at.0, at.1);
        assert_eq!(until(&mut r, 1, 6, 0.1), Some(0.1));
        let mut n = 1;
        while t(&r, 1).v > 0.0 {
            tick(&mut r);
            n += 1;
            assert!((n as f32) * 0.1 <= v / 4.0 + 0.15, "{n}");
        }
        assert!(n as f32 * 0.1 <= 14.0 / 4.0 + 0.1);
        let (x, ..) = t(&r, 1).car(0);
        assert!(x.is_finite());
        for _ in 0..50 {
            assert!(tick(&mut r).is_empty());
        }
        r.lay(at.0, at.1, false);
        assert!(until(&mut r, 1, 2, 2.2).is_some());
        assert!(until(&mut r, 1, 1, 40.0).is_some());
        assert!(stands_at(&r, 1, 5, 0));
        r.lift(30, 0);
        r.send(1, 30, 0);
        assert!(until(&mut r, 1, 3, 1.0).is_some()); // the goal itself is gone
    }
    #[test]
    fn never_too_fast() {
        for dt in [0.1f32, 0.05, 1.0 / 60.0] {
            let mut r = Rails::default();
            line(&mut r, 0, 0, 60, 0);
            line(&mut r, 60, 0, 60, 6);
            line(&mut r, 60, 6, 80, 6);
            line(&mut r, 80, 6, 80, 30);
            assert!(r.put(1, 10, 0, 3));
            r.send(1, 80, 28);
            let (mut v, mut top, mut done) = (0.0f32, 0.0f32, false);
            for _ in 0..(60.0 / dt) as i32 {
                r.tick(dt);
                let a = t(&r, 1);
                assert!(a.v <= 14.001 && a.v - v <= 2.0 * dt + 0.001, "{} {v}", a.v);
                done |= r.events.chunks(3).any(|e| e[1] == 1);
                assert!(v - a.v <= 4.0 * dt + 0.011, "{v} to {}", a.v);
                let s = a.path[a.nose];
                if s.i != s.o {
                    assert!(a.v <= 7.001, "{}", a.v);
                }
                v = a.v;
                top = top.max(v);
                if done {
                    break;
                }
            }
            assert!(done && top > 13.9, "{top}");
            assert!(stands_at(&r, 1, 80, 28));
        }
    }
    /// Rounds on a loop of 120 tiles. Gives arrivals of each, and whether anybody was heard to wait for whom.
    fn rounds(lamps: &[(i32, i32)], ticks: usize) -> (Vec<i32>, Vec<(i32, i32)>, usize) {
        let mut r = Rails::default();
        ring(&mut r, 0, 0, 41, 21);
        assert_eq!(r.tiles.len(), 120);
        for &(x, y) in lamps {
            r.lay(x, y, true);
        }
        let stops = [(20, 0), (20, 20)];
        assert!(r.put(1, 20, 0, 2));
        assert!(r.put(2, 20, 20, 2));
        let mut n = vec![0, 0];
        let mut said = vec![];
        let mut shared = 0;
        let mut to = [1usize, 0];
        r.send(1, 20, 20);
        r.send(2, 20, 0);
        for _ in 0..ticks {
            for e in tick(&mut r) {
                let i = e.0 as usize - 1;
                if e.1 == 1 {
                    n[i] += 1;
                    to[i] ^= 1;
                    let g = stops[to[i]];
                    r.send(e.0 as i64, g.0, g.1);
                }
                if e.1 == 4 {
                    said.push((e.0, e.2));
                }
            }
            let (a, b) = (under(&r, 1), under(&r, 2));
            if a.iter().any(|x| b.contains(x)) {
                shared += 1;
            }
            assert!(gap(&r, 1, 2) > 2.0);
        }
        (n, said, shared)
    }
    #[test]
    fn three_blocks_ten_minutes() {
        let (n, _, shared) = rounds(&[(5, 0), (35, 0), (40, 10)], 6000);
        assert_eq!(shared, 0);
        assert!(n[0] >= 8 && n[1] >= 8, "{n:?}");
    }
    #[test]
    fn two_blocks_wait() {
        let (_, said, shared) = rounds(&[(0, 10), (40, 10)], 600);
        assert_eq!(shared, 0);
        assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{said:?}");
    }
    /// How many blocks have room for one.
    fn rooms(r: &mut Rails) -> usize {
        r.mend();
        let mut room = vec![false; r.held.len()];
        let (mut seen, mut next) = (Default::default(), vec![]);
        for (k, c) in r.cells.iter().enumerate() {
            if c.live && !room[c.block as usize] {
                room[c.block as usize] = fits(&r.cells, k as u32, &mut seen, &mut next);
            }
        }
        room.iter().filter(|&&a| a).count()
    }
    /// Whether there is room for one on some way out of tile `a` that stays in its block.
    fn fits(
        cells: &[Cell],
        a: u32,
        seen: &mut rustc_hash::FxHashSet<(u32, u8)>,
        next: &mut Vec<(u32, u8, u32)>,
    ) -> bool {
        seen.clear();
        next.clear();
        let block = cells[a as usize].block;
        next.extend((0..4).map(|h| (a, h, 1)));
        let mut k = 0;
        while k < next.len() {
            let (a, i, n) = next[k];
            k += 1;
            if n == ROOM {
                return true;
            }
            for o in 0..4 {
                let c = &cells[a as usize];
                if if n == 1 { o != i } else { !may(c, i, o) } {
                    continue;
                }
                let b = c.n[o as usize];
                if b != NONE && cells[b as usize].block == block && seen.insert((b, o)) {
                    next.push((b, o, n + 1));
                }
            }
        }
        false
    }
    #[derive(Clone, Copy, PartialEq, Debug)]
    enum Lamps {
        Even,
        Anyhow,
        Points,
        Off,
        Middle,
    }
    /// A loop with one or two sidings beside it, a stop on each, and what a player puts there: a lamp on every track at the points or three tiles off them, or only one in the
    /// middle of the siding and of the main track beside it. The rest of the loop gets lamps as far apart as they may be for that many blocks with room for a chariot.
    fn sidings(
        roll: &mut impl FnMut(usize) -> usize,
        w: i32,
        h: i32,
        many: usize,
        blocks: usize,
        lamps: Lamps,
    ) -> Option<(Rails, Vec<(i32, i32)>)> {
        let mut r = Rails::default();
        let w = w + 10;
        ring(&mut r, 0, 0, w, h);
        let (mut beside, mut stops) = (vec![], vec![]);
        for k in 0..many {
            let len = 18 + roll((w - 29).min(23) as usize) as i32;
            let x = 5 + roll((w - 10 - len) as usize) as i32;
            let off = 3 + roll(3) as i32;
            let (y, d) = if k == 0 { (0, -1) } else { (h - 1, 1) };
            line(&mut r, x, y, x, y + off * d);
            line(&mut r, x, y + off * d, x + len, y + off * d);
            line(&mut r, x + len, y + off * d, x + len, y);
            let k = if lamps == Lamps::Off { 3 } else { 1 };
            let at = if lamps != Lamps::Middle {
                vec![(x - k, y), (x + k, y), (x, y + k * d), (x + len + k, y), (x + len - k, y), (x + len, y + k * d)]
            } else {
                vec![(x + len / 2, y), (x + len / 2, y + off * d)]
            };
            for a in at {
                r.lay(a.0, a.1, true);
            }
            beside.push((x - k - 1, x + len + k + 1, y));
            stops.push((x + len / 4, y + off * d));
        }
        let round: Vec<(i32, i32)> = (0..w - 1)
            .map(|x| (x, 0))
            .chain((0..h - 1).map(|y| (w - 1, y)))
            .chain((0..w - 1).map(|x| (w - 1 - x, h - 1)))
            .chain((0..h - 1).map(|y| (0, h - 1 - y)))
            .collect();
        let by = |a: &(i32, i32)| beside.iter().any(|b| a.1 == b.2 && a.0 >= b.0 && a.0 <= b.1);
        let from = round.iter().position(by).unwrap();
        let mut arcs: Vec<Vec<(i32, i32)>> = vec![vec![]];
        for k in 0..round.len() {
            let a = round[(from + k) % round.len()];
            if by(&a) {
                if !arcs[arcs.len() - 1].is_empty() {
                    arcs.push(vec![]);
                }
            } else {
                let n = arcs.len();
                arcs[n - 1].push(a);
            }
        }
        arcs.retain(|a| !a.is_empty());
        for step in (9..=60).rev() {
            for a in arcs.iter().flatten() {
                r.lay(a.0, a.1, false);
            }
            for a in &arcs {
                for k in 1..a.len() / step {
                    let c = a[k * a.len() / (a.len() / step)];
                    r.lay(c.0, c.1, true);
                }
            }
            if rooms(&mut r) < blocks {
                continue;
            }
            for _ in 0..1 + roll(2) {
                let a = &arcs[roll(arcs.len())];
                let c = a[a.len() / 4 + roll(a.len() / 2 + 1)];
                if !r.cells[r.slot(c.0, c.1) as usize].beacon && !stops.contains(&c) {
                    stops.push(c);
                }
            }
            if stops.len() < 2 {
                return None;
            }
            return Some((r, stops));
        }
        None
    }
    /// Chariots that go round between their stops for an hour, on a loop with as many tracks across as asked for, which never meet but at the loop,
    /// and with so many blocks more than chariots, each long enough for one.
    fn traffic(seed: u32, lamps: Lamps, across: usize, n: usize, spare: usize) -> Option<Hour> {
        let mut dice = seed.wrapping_mul(2654435761) | 1;
        let mut roll = move |n: usize| {
            dice ^= dice << 13;
            dice ^= dice >> 17;
            dice ^= dice << 5;
            dice as usize % n
        };
        if matches!(lamps, Lamps::Points | Lamps::Off | Lamps::Middle) {
            let (w, h) = (30 + roll(41), 10 + roll(21));
            return match sidings(&mut roll, w as i32, h as i32, across, n + spare, lamps) {
                Some((r, stops)) => hour(r, stops, n, 0, &mut roll, true),
                None => None,
            };
        }
        let even = lamps == Lamps::Even;
        let (w, h) = (30 + roll(41), 10 + roll(21));
        let mut r = Rails::default();
        ring(&mut r, 0, 0, w as i32, h as i32);
        for k in 1..=across {
            let x = (w * k / (across + 1)) as i32;
            line(&mut r, x, 0, x, h as i32 - 1);
        }
        let mut tiles: Vec<(i32, i32)> = r.tiles.keys().copied().collect();
        tiles.sort();
        r.mend();
        let blocks = |r: &mut Rails| {
            r.mend();
            r.held.len() - r.cells.iter().filter(|c| c.beacon).count()
        };
        // As a player would: a lamp in the middle of each track across, the rest one like the other round the loop, and stops half way between two of them.
        let (w1, h1) = (w as i32 - 1, h as i32 - 1);
        let round: Vec<(i32, i32)> = (0..w1)
            .map(|x| (x, 0))
            .chain((0..h1).map(|y| (w1, y)))
            .chain((0..w1).map(|x| (w1 - x, h1)))
            .chain((0..h1).map(|y| (0, h1 - y)))
            .collect();
        let mut halts = vec![];
        if even {
            for k in 1..=across {
                r.lay((w * k / (across + 1)) as i32, h as i32 / 2, true);
            }
            let mut many = n + spare - 1;
            loop {
                many += 1;
                if round.len() / many < 9 {
                    return None;
                }
                for a in &round {
                    r.lay(a.0, a.1, false);
                }
                for k in 0..many {
                    let a = round[k * round.len() / many];
                    r.lay(a.0, a.1, true);
                }
                if blocks(&mut r) >= n + spare {
                    break;
                }
            }
            let m = 2 + roll(2);
            for k in 0..m {
                halts.push(round[((k * many / m) * round.len() / many + round.len() / many / 2 + 3) % round.len()]);
            }
        }
        // Or anyhow: lamps where they leave eight tiles free on both sides, as far as there is room for them.
        for _ in 0..2000 {
            if blocks(&mut r) >= n + spare {
                break;
            }
            let a = tiles[roll(tiles.len())];
            if r.mask(a.0, a.1).count_ones() == 2
                && tiles
                    .iter()
                    .all(|b| !r.cells[r.slot(b.0, b.1) as usize].beacon || (a.0 - b.0).abs() + (a.1 - b.1).abs() > 8)
            {
                r.lay(a.0, a.1, true);
            }
        }
        if blocks(&mut r) < n + spare {
            return None;
        }
        let free: Vec<(i32, i32)> =
            tiles.iter().copied().filter(|t| !r.cells[r.slot(t.0, t.1) as usize].beacon).collect();
        let mut stops = halts;
        for _ in 0..if even { 0 } else { 2 + roll(3) } {
            let a = free[roll(free.len())];
            if !stops.contains(&a) {
                stops.push(a);
            }
        }
        if stops.len() < 2 {
            return None;
        }
        hour(r, stops, n, 0, &mut roll, true)
    }
    /// The longest that one went without arriving and that nobody arrived at all, in seconds, how many arrived, and what it was.
    /// `lost`: how many say that there is no way for them, after a minute and at the end.
    struct Hour {
        one: usize,
        any: usize,
        came: usize,
        lost: [usize; 2],
        what: String,
    }
    /// An hour with the whirlwind, with so many carts each, or 0 for one or two. Each has its list of stops, or without lists goes to any stop where nobody is or wants to be.
    fn hour(
        mut r: Rails,
        stops: Vec<(i32, i32)>,
        n: usize,
        carts: usize,
        roll: &mut impl FnMut(usize) -> usize,
        lists: bool,
    ) -> Option<Hour> {
        r.patience = 20.0;
        let mut tiles: Vec<(i32, i32)> = r.tiles.keys().copied().collect();
        tiles.sort();
        let mut list = vec![];
        let mut at = vec![0; n];
        let mut stay = vec![0; n];
        let mut last = vec![0; n];
        let mut goal = vec![(0, 0); n];
        for k in 0..n {
            let from = if lists { roll(stops.len()) } else { k };
            let l: Vec<_> = (0..2 + roll(stops.len() - 1)).map(|j| stops[(from + j) % stops.len()]).collect();
            (0..500).find(|_| {
                let a = tiles[roll(tiles.len())];
                let c = if carts > 0 { carts } else { 1 + roll(2) };
                r.put(k as i64 + 1, a.0, a.1, c)
            })?;
            goal[k] = l[0];
            r.send(k as i64 + 1, l[0].0, l[0].1);
            list.push(l);
        }
        let (mut one, mut any, mut came, mut lost) = (0, 0, 0, [0; 2]);
        for k in 0..36000 {
            if k == 600 || k == 35999 {
                lost[k / 35999] = r.trains.iter().filter(|t| t.said == Said::NoWay).count();
            }
            for e in tick(&mut r) {
                if e.1 == 1 {
                    let i = e.0 as usize - 1;
                    last[i] = k;
                    stay[i] = 50 + roll(150);
                    came += 1;
                }
            }
            for i in 0..n {
                if stay[i] > 0 {
                    stay[i] -= 1;
                    if stay[i] == 0 {
                        at[i] = (at[i] + 1) % list[i].len();
                        goal[i] = if lists {
                            list[i][at[i]]
                        } else {
                            (0..200).map(|_| stops[roll(stops.len())]).find(|g| !goal.contains(g)).unwrap_or_else(
                                || stops[(stops.iter().position(|g| *g == goal[i]).unwrap() + 1) % stops.len()],
                            )
                        };
                        r.send(i as i64 + 1, goal[i].0, goal[i].1);
                    }
                }
            }
            one = one.max(k - last.iter().min().unwrap());
            any = any.max(k - last.iter().max().unwrap());
        }
        Some(Hour {
            one: one / 10,
            any: any / 10,
            came,
            lost,
            what: format!(
                "{came} arrivals, one waits {} s, nobody arrives for {} s, stops {stops:?}, {list:?}, heard {:?}",
                one / 10,
                any / 10,
                r.trains.iter().map(|t| t.said).collect::<Vec<_>>()
            ),
        })
    }
    /// Hours by kind: nobody arrives for more than so many seconds in any of them, and in at most so many in a hundred one has to wait for longer than five minutes.
    fn flows(all: Vec<(usize, String, Option<Hour>)>, most: &[(usize, usize)]) {
        for (kind, &(any, share)) in most.iter().enumerate() {
            let seen: Vec<(&String, &Hour)> =
                all.iter().filter(|a| a.0 == kind).filter_map(|a| a.2.as_ref().map(|h| (&a.1, h))).collect();
            let of = |f: &dyn Fn(&Hour) -> bool| {
                seen.iter().filter(|a| f(a.1)).map(|a| format!("{}: {}", a.0, a.1.what)).collect::<Vec<_>>()
            };
            let (stood, slow) = (of(&|h| h.any > any), of(&|h| h.one > 300));
            let top = |f: &dyn Fn(&Hour) -> usize| seen.iter().map(|a| f(a.1)).max().unwrap_or(0);
            println!(
                "rails, kind {kind}: {} hours, {} arrivals each, nobody for {} s, one for {} s, {} over five minutes",
                seen.len(),
                top(&|_| seen.iter().map(|a| a.1.came).sum::<usize>() / seen.len()),
                top(&|h| h.any),
                top(&|h| h.one),
                slow.len()
            );
            assert!(seen.len() > 5 && stood.is_empty(), "kind {kind}: nobody arrives\n{}", stood.join("\n"));
            assert!(
                slow.len() * 100 <= seen.len() * share,
                "kind {kind}: {} of {}\n{}",
                slow.len(),
                seen.len(),
                slow.join("\n")
            );
        }
    }
    /// Two blocks more than chariots, for an hour: on a loop, and with tracks across, lamps like a player's or anyhow.
    #[test]
    fn traffic_flows() {
        let seeds = if cfg!(debug_assertions) { 1 } else { 20 };
        let mut all = vec![];
        for lamps in [Lamps::Even, Lamps::Anyhow] {
            for across in 0..3 {
                for n in 2..=6 {
                    for spare in 2..=4 {
                        for seed in 1..=seeds {
                            let even = lamps == Lamps::Even;
                            let kind = if across == 0 {
                                0
                            } else if !even {
                                3
                            } else if n > 4 {
                                2
                            } else {
                                1
                            };
                            all.push((
                                kind,
                                format!("{across} across, {n} chariots, {spare} spare, {lamps:?} {seed}"),
                                traffic(seed, lamps, across, n, spare),
                            ));
                        }
                    }
                }
            }
        }
        flows(all, &[(150, 0), (150, 0), (150, 2), (150, 18)]);
    }
    /// The same with sidings beside the loop, a stop on each: that is how a stop is built. Two blocks more than chariots that have room for one.
    #[test]
    fn sidings_flow() {
        let seeds = if cfg!(debug_assertions) { 1 } else { 20 };
        let mut all = vec![];
        for lamps in [Lamps::Points, Lamps::Off, Lamps::Middle] {
            for many in 1..=2 {
                for n in 2..=4 {
                    for seed in 1..=seeds {
                        all.push((
                            n - 2,
                            format!("{many} sidings, {n} chariots, {lamps:?} {seed}"),
                            traffic(seed, lamps, many, n, 2),
                        ));
                    }
                }
            }
        }
        flows(all, &[(150, 0), (150, 1), (150, 0)]);
    }
    /// So many rows that a track joins at each end, a lamp near both ends of each.
    fn yard(rows: i32) -> (Rails, Vec<(i32, i32)>) {
        let mut r = Rails::default();
        for y in 0..rows {
            line(&mut r, 0, y * 4, 40, y * 4);
        }
        for x in [0, 40] {
            line(&mut r, x, 0, x, rows * 4 - 4);
        }
        for y in 0..rows {
            for x in [2, 38] {
                r.lay(x, y * 4, true);
            }
        }
        (r, (0..rows).map(|y| (20, y * 4)).collect())
    }
    /// Two yards of so many rows with one or two tracks between them.
    fn yards(rows: i32, links: i32) -> (Rails, Vec<(i32, i32)>) {
        let mut r = Rails::default();
        let mut stops = vec![];
        for o in [0, 70] {
            for y in 0..rows {
                line(&mut r, o, y * 5, o + 30, y * 5);
                stops.push((o + 15, y * 5));
            }
            for x in [o, o + 30] {
                line(&mut r, x, 0, x, rows * 5 - 5);
            }
            for y in 0..rows {
                for x in [o + 2, o + 28] {
                    r.lay(x, y * 5, true);
                }
            }
        }
        for y in 1..=links {
            line(&mut r, 30, y * 5, 70, y * 5);
            for x in [32, 50, 68] {
                r.lay(x, y * 5, true);
            }
        }
        (r, stops)
    }
    /// So many stations on sidings along both sides of a loop, a lamp on each track at each switch and one on each short side.
    fn stations(many: i32) -> (Rails, Vec<(i32, i32)>) {
        let mut r = Rails::default();
        let (w, h) = (6 + (many + 1) / 2 * 34, 18);
        ring(&mut r, 0, 0, w, h);
        let mut stops = vec![];
        let mut lamps = vec![(0, h / 2), (w - 1, h / 2)];
        for k in 0..many {
            let (x, y, d) = (6 + k / 2 * 34, [0, h - 1][k as usize % 2], [-1, 1][k as usize % 2]);
            let o = y + d * 4;
            line(&mut r, x, y, x, o);
            line(&mut r, x, o, x + 20, o);
            line(&mut r, x + 20, o, x + 20, y);
            stops.push((x + 12, o));
            lamps.extend([(x - 1, y), (x + 1, y), (x, y + d), (x + 19, y), (x + 21, y), (x + 20, y + d)]);
        }
        for a in lamps {
            r.lay(a.0, a.1, true);
        }
        (r, stops)
    }
    fn dice(seed: u32) -> impl FnMut(usize) -> usize {
        let mut d = seed.wrapping_mul(2654435761) | 1;
        move |n| {
            d ^= d << 13;
            d ^= d >> 17;
            d ^= d << 5;
            d as usize % n
        }
    }
    /// Where they stood for good once: crowded stations, three and four tracks across, and rows and chariots just before and after the numbers where a rule sets in.
    /// One track or one chariot more never costs much of what arrives.
    #[test]
    fn crowds_flow() {
        if cfg!(debug_assertions) {
            return;
        }
        let mut all = vec![];
        let mut came = std::collections::BTreeMap::new();
        for (many, n) in [(3, 6), (3, 7), (3, 8), (3, 9), (4, 9), (4, 10), (4, 11), (4, 12)] {
            for seed in 1..=3 {
                let (r, stops) = stations(many);
                all.push((
                    0,
                    format!("{many} stations, {n} chariots, {seed}"),
                    hour(r, stops, n, 0, &mut dice(seed), true),
                ));
            }
        }
        for across in 3..=4 {
            for n in [6, 8] {
                for seed in 1..=8 {
                    all.push((
                        1,
                        format!("{across} across, {n} chariots, {seed}"),
                        traffic(seed, Lamps::Even, across, n, 2),
                    ));
                }
            }
        }
        for rows in 10..=14 {
            for n in 6..=rows as usize - 2 {
                let h: Vec<Hour> = (1..=3)
                    .map(|seed| {
                        let (r, stops) = yard(rows);
                        hour(r, stops, n, 0, &mut dice(seed), false).unwrap()
                    })
                    .collect();
                came.insert((rows, n), h.iter().map(|h| h.came).sum::<usize>());
                for h in h {
                    all.push((2, format!("{rows} rows, {n} chariots"), Some(h)));
                }
            }
        }
        for (&(rows, n), &a) in &came {
            println!("rails: {rows} rows, {n} chariots, {} arrivals an hour", a / 3);
            for next in [(rows + 1, n), (rows, n + 1)] {
                if let Some(&b) = came.get(&next) {
                    assert!(b * 3 >= a * 2, "{rows} rows, {n} chariots: {a}, {next:?}: {b}");
                }
            }
        }
        // With all blocks but two taken nobody finds a place at once, whatever they draw behind them. Few arrive then, but somebody always does.
        for carts in [1, 2, 4] {
            for seed in 1..=4 {
                for rows in [12, 13] {
                    for n in [rows as usize - 1, rows as usize] {
                        let (r, stops) = yard(rows);
                        all.push((
                            3,
                            format!("{rows} rows, {n} chariots, {carts} carts, {seed}"),
                            hour(r, stops, n, carts, &mut dice(seed), false),
                        ));
                    }
                }
                for (rows, links, n) in [(4, 1, 4), (4, 1, 10), (4, 1, 12), (5, 2, 14)] {
                    let (mut r, stops) = yards(rows, links);
                    assert!(rooms(&mut r) >= n + 2);
                    all.push((
                        4,
                        format!("two yards of {rows} rows, {links} links, {n} chariots, {carts} carts, {seed}"),
                        hour(r, stops, n, carts, &mut dice(seed), true),
                    ));
                }
            }
        }
        flows(all, &[(150, 60), (150, 45), (150, 5), (300, 100), (300, 100)]);
    }
    /// One line without a loop, a spur of each of these lengths with a stop at its end, to the one side and to the other: what somebody builds first.
    fn spurs(long: &[i32]) -> (Rails, Vec<(i32, i32)>) {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 2 + long.len() as i32 * 14, 0);
        let mut stops = vec![(1, 0)];
        for (i, &l) in long.iter().enumerate() {
            let (x, y) = (16 + i as i32 * 14, if i % 2 == 0 { l } else { -l });
            line(&mut r, x, 0, x, y);
            r.lay(x, y.signum(), true);
            r.lay(if i > 0 { x - 7 } else { x - 1 }, 0, true);
            stops.push((x, y));
        }
        (r, stops)
    }
    /// Who flies over the others or steps aside comes to stand where it can still go on to its goal, not across the point that it needs.
    #[test]
    fn no_way_lost() {
        let mut all = vec![];
        let mut go = |what: String, long: &[i32], n: usize, carts: usize, seed: u32| {
            let (mut r, stops) = spurs(long);
            if rooms(&mut r) < n + 2 {
                return;
            }
            let mut d = dice(seed);
            d(3);
            if let Some(h) = hour(r, stops, n, carts, &mut d, true) {
                if h.lost[0] == 0 {
                    all.push((what, h));
                }
            }
        };
        go("13 chariots".into(), &[13, 17, 17, 17, 15, 17, 15, 16], 13, 1, 3420);
        if !cfg!(debug_assertions) {
            for carts in [1, 2, 4] {
                for n in 1..=4 {
                    for seed in 1..=25 {
                        let mut d = dice(seed * 7919);
                        d(9);
                        let long: Vec<i32> = (0..4 + d(5)).map(|_| 12 + d(6) as i32).collect();
                        go(format!("{n} chariots, {carts} carts, {seed}, spurs {long:?}"), &long, n, carts, seed);
                    }
                }
            }
        }
        println!("rails: {} lines with spurs, nobody for {} s", all.len(), all.iter().map(|h| h.1.any).max().unwrap());
        assert!(cfg!(debug_assertions) || all.len() > 200);
        for (what, h) in all {
            assert!(h.lost[1] == 0 && h.any < 300, "{what}: {} without a way, {}", h.lost[1], h.what);
        }
    }
    /// The one in the air needs a place that two others would have to clear. A second one goes up after a minute, or nobody ever moves.
    #[test]
    fn a_second_one_rises() {
        for (w, h, n, seed) in [(35, 23, 6, 3454), (30, 23, 8, 3522)] {
            let mut r = Rails::default();
            ring(&mut r, 0, 0, w * 2 - 1, h);
            line(&mut r, w - 1, 0, w - 1, h - 1);
            let mut stops = vec![(w / 2, h - 1), (w + w / 2, h - 1)];
            for x in [6, w + 6] {
                line(&mut r, x, 0, x, -4);
                line(&mut r, x, -4, x + 12, -4);
                line(&mut r, x + 12, -4, x + 12, 0);
                for p in [(x + 1, 0), (x + 11, 0), (x, -1), (x + 12, -1)] {
                    r.lay(p.0, p.1, true);
                }
                stops.push((x + 6, -4));
            }
            for p in [(0, h / 2), (w * 2 - 2, h / 2), (w - 1, h / 2), (w - 3, h - 1), (w + 1, h - 1)] {
                r.lay(p.0, p.1, true);
            }
            assert!(rooms(&mut r) >= n + 2);
            let mut d = dice(seed);
            d(3);
            let h = hour(r, stops, n, 4, &mut d, true).unwrap();
            println!("rails: two loops, {n} chariots, {} arrivals, nobody for {} s", h.came, h.any);
            assert!(h.any < 300, "{}", h.what);
        }
    }
    /// Two tracks that part and join again at the same points go the same way, whatever trips are made.
    #[test]
    fn along_with_the_siding() {
        let mut r = Rails::default();
        ring(&mut r, 0, 0, 50, 20);
        line(&mut r, 10, 0, 10, 4);
        line(&mut r, 10, 4, 38, 4);
        line(&mut r, 38, 4, 38, 0);
        for (x, y) in [(9, 0), (11, 0), (10, 1), (37, 0), (39, 0), (38, 1)] {
            r.lay(x, y, true);
        }
        r.mend();
        for trips in [
            vec![],
            vec![((20, 4), (20, 19)), ((20, 19), (20, 4))],
            vec![((20, 19), (20, 4)), ((20, 4), (20, 19)), ((20, 19), (20, 0)), ((20, 0), (20, 19))],
        ] {
            let round = Round::new(&r.cells, &trips);
            let wrong = |x, y| round.wrong[r.slot(x, y) as usize];
            assert!(wrong(20, 0) != 0 && wrong(20, 0) == wrong(20, 4), "{} {}", wrong(20, 0), wrong(20, 4));
        }
    }
    /// A stop on a dead end, one on each part of a net, on a point and on a crossing: trips from and to anywhere do no harm.
    #[test]
    fn trips_anywhere() {
        let mut r = Rails::default();
        ring(&mut r, 0, 0, 30, 12);
        line(&mut r, 29, 6, 50, 6);
        ring(&mut r, 50, 0, 20, 12);
        line(&mut r, 10, -8, 10, 20);
        line(&mut r, 80, 0, 90, 0);
        r.lay(15, 0, true);
        r.mend();
        assert_eq!(r.mask(10, 0), 15);
        let mut all: Vec<(i32, i32)> = r.tiles.keys().copied().collect();
        all.sort();
        for (k, &a) in all.iter().enumerate() {
            let b = all[(k * 7 + 3) % all.len()];
            let round = Round::new(&r.cells, &[(a, b), (b, a), ((500, 500), a)]);
            assert_eq!(round.wrong.len(), r.cells.len());
            for x in 30..50 {
                assert_eq!(round.wrong[r.slot(x, 6) as usize], 0);
            }
            for x in 1..9 {
                assert!([1, 4].contains(&round.wrong[r.slot(x, 0) as usize]));
            }
        }
    }
    /// So far against the way that the sum no longer fits: there is a way all the same. To other track there is none.
    #[test]
    fn far_against() {
        let mut r = Rails::default();
        ring(&mut r, 0, 0, 1100, 40);
        line(&mut r, 0, 50, 5, 50);
        r.lay(200, 0, true);
        r.lay(200, 39, true);
        assert!(r.put(1, 100, 0, 1));
        assert!(r.put(2, 300, 0, 1));
        r.send(1, 100, 39);
        r.send(2, 3, 50);
        let mut said = vec![];
        for _ in 0..200 {
            said.extend(tick(&mut r));
        }
        assert!(said.iter().any(|e| (e.0, e.1) == (2, 3)) && !said.iter().any(|e| (e.0, e.1) == (1, 3)), "{said:?}");
        assert!(t(&r, 1).path.last().map(|s| (s.x, s.y)) == Some((100, 39)));
    }
    #[test]
    fn head_on() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 80, 0);
        r.lay(40, 0, true);
        assert!(r.put(1, 12, 0, 1));
        assert!(r.put(2, 68, 0, 1));
        r.send(1, 75, 0);
        r.send(2, 5, 0);
        let mut said = vec![];
        for _ in 0..900 {
            for e in tick(&mut r) {
                if e.1 == 4 {
                    said.push((e.0, e.2));
                }
            }
            assert!(gap(&r, 1, 2) >= 3.0);
        }
        assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{said:?}");
        assert!(t(&r, 1).v == 0.0 && t(&r, 2).v == 0.0);
        // With a second track in the middle they pass each other.
        let mut r = Rails::default();
        line(&mut r, 0, 0, 80, 0);
        line(&mut r, 20, 0, 20, 2);
        line(&mut r, 20, 2, 60, 2);
        line(&mut r, 60, 2, 60, 0);
        for (x, y) in [(19, 0), (21, 0), (21, 2), (59, 0), (59, 2), (61, 0)] {
            r.lay(x, y, true);
        }
        assert!(r.put(1, 12, 0, 1));
        assert!(r.put(2, 68, 0, 1));
        r.send(1, 75, 0);
        r.send(2, 5, 0);
        let mut there = 0;
        for _ in 0..600 {
            there += tick(&mut r).iter().filter(|e| e.1 == 1).count();
            assert!(gap(&r, 1, 2) > 2.0);
        }
        assert_eq!(there, 2);
        assert!(stands_at(&r, 1, 75, 0) && stands_at(&r, 2, 5, 0));
    }
    /// Two face to face, each on the block that the other needs, and a free block behind both.
    fn face() -> Rails {
        let mut r = Rails { patience: 20.0, ..Default::default() };
        line(&mut r, 0, 0, 160, 0);
        for x in [40, 80, 120] {
            r.lay(x, 0, true);
        }
        assert!(r.put(1, 60, 0, 2));
        assert!(r.put(2, 100, 0, 1));
        r.send(1, 150, 0);
        r.send(2, 5, 0);
        r
    }
    /// Until one is in the air.
    fn rises(r: &mut Rails, seconds: usize) -> Option<(usize, i64)> {
        (0..seconds * 10).find_map(|k| {
            tick(r);
            r.trains.iter().find(|t| t.up).map(|t| (k / 10, t.id))
        })
    }
    /// One of a ring passes over the other when they have stood for a while: up within a second, never higher than it should, down on a free block, and on to where it wanted.
    #[test]
    fn passes_over() {
        let mut r = face();
        let (after, id) = rises(&mut r, 60).unwrap();
        assert!((19..40).contains(&after), "{after}");
        assert_eq!(id, 1);
        let k = r.find(1).unwrap();
        let (rev, was) = (t(&r, 1).rev, way(&r, 1));
        let from = noses(&r, 1).0;
        for _ in 0..10 {
            assert_eq!(noses(&r, 1).0, from);
            tick(&mut r);
        }
        assert!(r.trains[k].lift(0) > HIGH - 0.01, "{}", r.trains[k].lift(0));
        let to = r.trains[k].land.unwrap();
        // Only the block where it will come down is its own. Nobody is touched by it, and the other goes on at once.
        let b = |r: &Rails, x: i32| r.held[r.cells[r.slot(x, 0) as usize].block as usize];
        assert_eq!((b(&r, 60) != 1, b(&r, 130)), (true, 1));
        let mut below = false;
        let mut n = 0;
        while t(&r, 1).up {
            let (a, o) = (t(&r, 1).car(0), t(&r, 2).car(0));
            if r.trains[k].high >= 1.0 {
                let hit = r.touch(a.0, a.1 + 1.0, 0.35).map(|h| h.0);
                assert!(hit != Some(1));
                below |= hit == Some(2) && (a.0 - o.0).abs() < 1.0;
            }
            assert!((0.0..=HIGH + 0.001).contains(&r.trains[k].lift(2)));
            tick(&mut r);
            n += 1;
            assert!(n < 300);
        }
        assert!(below);
        let x = noses(&r, 1).0;
        while r.trains[k].lift(0) > 0.0 {
            assert_eq!(noses(&r, 1).0, x);
            tick(&mut r);
        }
        assert!((t(&r, 1).pos - to).abs() < 0.03);
        assert_eq!((t(&r, 1).rev, way(&r, 1)), (rev, was));
        assert_eq!(r.trains[k].lift(0), 0.0);
        assert!(gap(&r, 1, 2) > 3.0);
        let mut there = vec![];
        for _ in 0..600 {
            there.extend(tick(&mut r).iter().filter(|e| e.1 == 1).map(|e| e.0));
            assert!(!r.trains.iter().any(|t| t.up));
        }
        there.sort();
        assert_eq!(there, [1, 2]);
        assert!(stands_at(&r, 1, 150, 0) && stands_at(&r, 2, 5, 0));
    }
    /// A dead end with a stop: who wants in waits where the other can come out past it. Without that both would stand face to face each time.
    #[test]
    fn room_to_come_out() {
        let mut r = Rails { patience: 20.0, ..Default::default() };
        ring(&mut r, 0, 0, 40, 20);
        line(&mut r, 20, 19, 20, 35);
        for (x, y) in [(19, 19), (21, 19), (20, 20), (13, 0), (27, 0), (0, 10), (39, 10)] {
            r.lay(x, y, true);
        }
        assert!(r.put(1, 8, 0, 1) && r.put(2, 23, 0, 1) && r.put(3, 36, 0, 1));
        let stops = [(20, 34), (6, 0)];
        let (mut at, mut came) = ([0; 3], [0; 3]);
        for id in 1..=3 {
            r.send(id, 20, 34);
        }
        for _ in 0..12000 {
            for e in tick(&mut r) {
                if e.1 == 1 {
                    let k = e.0 as usize - 1;
                    came[k] += 1;
                    at[k] ^= 1;
                    r.send(e.0 as i64, stops[at[k]].0, stops[at[k]].1);
                }
            }
            assert!(!r.trains.iter().any(|t| t.up));
        }
        assert!(came.iter().all(|&n| n > 40), "{came:?}");
    }
    /// Both stops of one chariot lie in the same block, so it would have it for ever. It lets the other one pass who waits for it.
    #[test]
    fn lets_pass() {
        let mut r = Rails { patience: 20.0, ..Default::default() };
        ring(&mut r, 0, 0, 31, 23);
        for (x, y) in [(8, 0), (21, 0), (30, 16), (16, 22), (5, 22), (0, 13)] {
            r.lay(x, y, true);
        }
        assert!(r.put(1, 0, 8, 1) && r.put(2, 25, 22, 1));
        let stops = [[(0, 7), (0, 13)], [(30, 20), (15, 0)]];
        let (mut at, mut came) = ([0, 0], [0, 0]);
        for k in 0..2 {
            r.send(k as i64 + 1, stops[k][0].0, stops[k][0].1);
        }
        for _ in 0..12000 {
            for e in tick(&mut r) {
                if e.1 == 1 {
                    let k = e.0 as usize - 1;
                    came[k] += 1;
                    at[k] ^= 1;
                    r.send(e.0 as i64, stops[k][at[k]].0, stops[k][at[k]].1);
                }
            }
        }
        assert!(came.iter().all(|&n| n > 10), "{came:?}");
    }
    /// A queue is no ring, however long it stands: behind one that loads, behind a stop somebody stands in, behind one whose fire went out, before a gap.
    #[test]
    fn no_flight_without_a_ring() {
        let make = || {
            let mut r = Rails { patience: 20.0, ..Default::default() };
            line(&mut r, 0, 0, 160, 0);
            for x in [40, 80, 120] {
                r.lay(x, 0, true);
            }
            assert!(r.put(1, 100, 0, 1));
            assert!(r.put(2, 60, 0, 1));
            assert!(r.put(3, 20, 0, 1));
            r.send(2, 150, 0);
            r.send(3, 155, 0);
            r
        };
        let mut r = make();
        assert!(rises(&mut r, 200).is_none());
        assert_eq!((t(&r, 2).said, t(&r, 3).said), (Said::Waits(1), Said::Waits(2)));
        let mut r = make();
        r.send(1, 150, 0);
        {
            let k = r.find(1).unwrap();
            r.trains[k].still = true;
        }
        assert!(rises(&mut r, 200).is_none());
        let mut r = make();
        r.send(1, 150, 0);
        r.lift(140, 0);
        assert!(rises(&mut r, 200).is_none());
        // Nor with a driver in it: a driver is never carried off. The other one may pass over him.
        let mut r = face();
        r.reins(1, true);
        {
            let k = r.find(1).unwrap();
            r.trains[k].throttle = 1.0;
        }
        assert!(matches!(rises(&mut r, 60), Some((_, 2))));
    }
    /// Two on a track with two blocks: no place is free. One goes up all the same, holds nothing, and comes down in the block that the other one leaves.
    #[test]
    fn no_place_at_first() {
        for carts in [1, 2, 4] {
            let mut r = Rails { patience: 20.0, ..Default::default() };
            line(&mut r, 0, 0, 160, 0);
            r.lay(80, 0, true);
            assert!(r.put(1, 40, 0, carts) && r.put(2, 120, 0, carts));
            r.send(1, 150, 0);
            r.send(2, 10, 0);
            let (mut there, mut hung) = (vec![], 0);
            for _ in 0..3000 {
                there.extend(tick(&mut r).iter().filter(|e| e.1 == 1).map(|e| e.0));
                assert!(r.trains.iter().filter(|t| t.up).count() < 2);
                for t in r.trains.iter().filter(|t| t.hangs()) {
                    hung += 1;
                    assert!(r.held.iter().all(|&h| h != t.id));
                }
                if r.trains.iter().all(|t| !t.up) {
                    assert!(gap(&r, 1, 2) > 2.0);
                }
            }
            there.sort();
            assert_eq!(there, [1, 2], "{carts}");
            assert!(hung > 0 && stands_at(&r, 1, 150, 0) && stands_at(&r, 2, 10, 0), "{hung}");
        }
    }
    /// One lamp, two chariots, no place for the one in the air but the one where it rose. It comes down there with a goal or without, and whether or not it can be reached.
    #[test]
    fn comes_down_where_it_rose() {
        for what in ["cleared", "stop gone", "track cut", "driver", "taken", "saved", "saved, cleared"] {
            for carts in [2, 4] {
                let mut r = Rails { patience: 20.0, ..Default::default() };
                line(&mut r, 0, 0, 40, 0);
                r.lay(20, 0, true);
                assert!(r.put(1, 14, 0, carts) && r.put(2, 26, 0, carts));
                r.send(1, 38, 0);
                r.send(2, 2, 0);
                for _ in 0..600 {
                    tick(&mut r);
                    if r.trains.iter().any(|t| t.hangs() && t.high >= 1.0) {
                        break;
                    }
                }
                let k = r.trains.iter().position(|t| t.hangs()).unwrap();
                let (id, other) = (r.trains[k].id, r.trains[1 - k].id);
                let to = if id == 1 { 38 } else { 2 };
                match what {
                    "cleared" => {
                        r.halt(1);
                        r.halt(2);
                    }
                    "driver" => {
                        r.halt(id);
                        r.reins(other, true);
                    }
                    "stop gone" => {
                        r.lift(to, 0);
                        r.halt(other);
                    }
                    "track cut" => {
                        r.lift(if id == 1 { 33 } else { 7 }, 0);
                        r.halt(other);
                    }
                    "taken" => {
                        r.halt(1);
                        r.halt(2);
                        let x = if id == 1 { 14 } else { 26 };
                        assert!(r.put(3, x, 0, 0));
                        for _ in 0..600 {
                            tick(&mut r);
                            assert!(t(&r, id).hangs());
                        }
                        r.trains.retain(|t| t.id != 3);
                    }
                    _ => {
                        let mut q = Rails { patience: 20.0, ..Default::default() };
                        line(&mut q, 0, 0, 40, 0);
                        q.lay(20, 0, true);
                        for t in &r.trains {
                            let s = t.path[0];
                            assert!(q.follow(t.id, carts, 1, (s.x, s.y), &way(&r, t.id), None));
                            q.hear(t.id, 1, t.rest(), 0.0, false);
                        }
                        for i in [id, other] {
                            let up = i == id;
                            assert!(q.sits(i, up));
                        }
                        r = q;
                        if what == "saved" {
                            r.send(1, 38, 0);
                            r.send(2, 2, 0);
                        }
                    }
                }
                let mut there = vec![];
                let mut down = None;
                for k in 0..3000 {
                    there.extend(tick(&mut r).iter().filter(|e| e.1 == 1).map(|e| e.0));
                    if r.trains.iter().all(|t| !t.up && t.high <= 0.0) {
                        assert!(gap(&r, 1, 2) > 2.0);
                        if down.is_none() {
                            down = Some(k);
                        }
                    }
                }
                assert!(
                    down.is_some_and(|k| k < if what == "saved" { 1200 } else { 120 }),
                    "{what}, {carts} carts: {down:?}"
                );
                if what == "saved" {
                    there.sort();
                    assert_eq!(there, [1, 2], "{carts}");
                }
            }
        }
    }
    /// What may happen beneath one in the air: the track under it goes, its stop goes, the place where it comes down goes, or all of the way, or it gets another goal.
    #[test]
    fn whatever_happens_beneath() {
        let up = || {
            let mut r = face();
            assert_eq!(rises(&mut r, 60).unwrap().1, 1);
            for _ in 0..25 {
                tick(&mut r);
            }
            r
        };
        let down = |r: &mut Rails| {
            for _ in 0..200 {
                tick(r);
                if !t(r, 1).up {
                    return;
                }
            }
            panic!()
        };
        let mut r = up();
        let to = t(&r, 1).land.unwrap();
        for x in 90..110 {
            if t(&r, 2).path[t(&r, 2).tail..=t(&r, 2).nose].iter().all(|s| s.x != x) {
                r.lift(x, 0);
            }
        }
        down(&mut r);
        assert!((t(&r, 1).pos - to).abs() < 0.03);
        assert!(until(&mut r, 1, 1, 60.0).is_some());
        let mut r = up();
        r.lift(150, 0);
        down(&mut r);
        assert_eq!(t(&r, 1).said, Said::NoWay);
        let mut r = up();
        r.send(1, 140, 0);
        down(&mut r);
        assert!(until(&mut r, 1, 1, 60.0).is_some());
        assert!(stands_at(&r, 1, 140, 0));
        let mut r = up();
        let to = t(&r, 1).path[t(&r, 1).index(t(&r, 1).rest(), 0)];
        r.lift(to.x - 1, 0);
        down(&mut r);
        tick(&mut r);
        assert!(!t(&r, 1).torn() && t(&r, 1).said != Said::Broken && gap(&r, 1, 2) > 3.0);
        r.lay(to.x - 1, 0, false);
        assert!(until(&mut r, 1, 1, 90.0).is_some());
        let mut r = up();
        let gone: Vec<i32> =
            (0..160).filter(|&x| !t(&r, 2).path[t(&r, 2).tail..=t(&r, 2).nose].iter().any(|s| s.x == x)).collect();
        for &x in &gone {
            r.lift(x, 0);
        }
        for _ in 0..300 {
            tick(&mut r);
        }
        assert!(t(&r, 1).goal == Some((150, 0)) && t(&r, 1).carts == 2);
        assert!(t(&r, 1).up || t(&r, 1).said == Said::Broken);
        for &x in &gone {
            r.lay(x, 0, [40, 80, 120].contains(&x));
        }
        assert!(until(&mut r, 1, 1, 120.0).is_some());
        let mut r = up();
        assert!(!r.carts(1, 1));
        r.halt(1);
        down(&mut r);
        assert!(t(&r, 1).goal.is_none() && !t(&r, 1).torn());
    }
    /// The others see it as high as the host does.
    #[test]
    fn seen_in_the_air() {
        let mut h = face();
        let mut c = Rails::default();
        line(&mut c, 0, 0, 160, 0);
        let (mut most, mut top) = (0.0f32, 0.0f32);
        for _ in 0..700 {
            for e in tick(&mut h) {
                if e.1 == 2 {
                    let a = t(&h, e.0 as i64);
                    let (rev, s, n) = (a.rev, a.path[0], a.carts);
                    c.follow(e.0 as i64, n, rev, (s.x, s.y), &way(&h, e.0 as i64), a.land);
                }
            }
            for a in &h.trains {
                c.hear(a.id, a.rev, a.pos, a.v, a.up);
            }
            for _ in 0..6 {
                c.run(1.0 / 60.0, 0);
            }
            if c.find(1).is_some() {
                let (a, b) = (t(&h, 1).lift(0), t(&c, 1).lift(0));
                most = most.max((a - b).abs());
                top = top.max(b);
            }
        }
        assert!(top > HIGH - 0.01 && most < 1.5, "{top} {most}");
        assert_eq!(t(&c, 1).lift(0), 0.0);
    }
    #[test]
    fn merged_blocks() {
        // Both under way, one behind the other, on a loop. Then the lamp between them goes.
        for at in 1..40 {
            let mut r = Rails::default();
            ring(&mut r, 0, 0, 41, 21);
            for (x, y) in [(5, 0), (35, 0), (40, 10)] {
                r.lay(x, y, true);
            }
            assert!(r.put(1, 20, 0, 2));
            assert!(r.put(2, 20, 20, 2));
            r.send(1, 20, 20);
            r.send(2, 20, 0);
            let mut to = [0, 1];
            let stops = [(20, 0), (20, 20)];
            let mut n = [0, 0];
            for k in 0..at * 7 + 600 {
                if k == at * 7 {
                    for (x, y) in [(5, 0), (35, 0), (40, 10)] {
                        r.lay(x, y, false);
                    }
                }
                for e in tick(&mut r) {
                    if e.1 == 1 {
                        let i = e.0 as usize - 1;
                        let g = stops[to[i]];
                        to[i] ^= 1;
                        n[i] += 1;
                        r.send(e.0 as i64, g.0, g.1);
                    }
                }
                assert!(gap(&r, 1, 2) >= 3.0, "{at} {k} {}", gap(&r, 1, 2));
            }
        }
        // Face to face
        for at in 1..30 {
            let mut r = Rails::default();
            line(&mut r, 0, 0, 80, 0);
            r.lay(40, 0, true);
            assert!(r.put(1, 12, 0, 1));
            assert!(r.put(2, 68, 0, 1));
            r.send(1, 75, 0);
            r.send(2, 5, 0);
            let mut said = vec![];
            for k in 0..at * 4 + 600 {
                if k == at * 4 {
                    r.lay(40, 0, false);
                }
                for e in tick(&mut r) {
                    if e.1 == 4 {
                        said.push((e.0, e.2));
                    }
                }
                assert!(gap(&r, 1, 2) >= 3.0, "{at} {k} {}", gap(&r, 1, 2));
            }
            assert!(said.contains(&(1, 2)) && said.contains(&(2, 1)), "{at} {said:?}");
        }
    }
    #[test]
    fn turns_round() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 40, 0);
        assert!(r.put(1, 38, 0, 2));
        let (h, c) = (t(&r, 1).car(0), t(&r, 1).car(2));
        assert!(h.0 > c.0);
        r.send(1, 3, 0);
        let mut still = 0;
        loop {
            tick(&mut r);
            if t(&r, 1).v > 0.0 {
                break;
            }
            still += 1;
            assert!(still < 30);
            if still == 15 {
                assert_eq!(t(&r, 1).car(0), h);
            }
        }
        assert!((19..=22).contains(&still), "{still}");
        let (h, c) = (t(&r, 1).car(0), t(&r, 1).car(2));
        assert!(h.0 < c.0 && h.2 < -0.99);
        assert!(until(&mut r, 1, 1, 30.0).is_some());
        assert!(stands_at(&r, 1, 3, 0));
        // Asked for while it runs it comes to a stand first. In a bend nothing jumps.
        let mut r = Rails::default();
        line(&mut r, 0, 0, 20, 0);
        line(&mut r, 20, 0, 20, 20);
        assert!(r.put(1, 10, 0, 2));
        r.send(1, 20, 15);
        while noses(&r, 1).1 < 5.0 {
            tick(&mut r);
        }
        let k = r.find(1).unwrap();
        r.trains[k].round = true;
        while t(&r, 1).turn <= 0.0 {
            tick(&mut r);
        }
        let (a, b) = (spine(&r, 1), t(&r, 1).long());
        for _ in 0..21 {
            tick(&mut r);
        }
        let c = spine(&r, 1);
        assert!(
            (a[0].0 - c[c.len() - 1].0).hypot(a[0].1 - c[c.len() - 1].1) < 0.6 && b == t(&r, 1).long(),
            "{:?} {:?}",
            a[0],
            c[c.len() - 1]
        );
        assert!(until(&mut r, 1, 1, 60.0).is_some());
        assert!(stands_at(&r, 1, 20, 15));
    }
    #[test]
    fn under_reins() {
        let make = || {
            let mut r = Rails::default();
            line(&mut r, 0, 0, 80, 0);
            line(&mut r, 40, 0, 40, 30);
            line(&mut r, 50, 0, 50, -30);
            assert!(r.put(1, 10, 0, 1));
            r.reins(1, true);
            r
        };
        let pull = |r: &mut Rails, v: f32, s: i8| {
            let k = r.find(1).unwrap();
            r.trains[k].throttle = v;
            r.trains[k].side = s;
        };
        for (side, goal) in [(0, (80, 0)), (1, (40, 30)), (-1, (50, -30))] {
            // left is -y when it looks to +x
            let mut r = make();
            pull(&mut r, 1.0, side);
            let mut top = 0.0f32;
            for _ in 0..400 {
                tick(&mut r);
                top = top.max(t(&r, 1).v);
            }
            assert!(stands_at(&r, 1, goal.0, goal.1), "{side} {:?}", noses(&r, 1));
            assert!(top > 12.5, "{side} {top}");
        }
        let mut r = make();
        pull(&mut r, 1.0, 0);
        for _ in 0..40 {
            tick(&mut r);
        }
        assert!(t(&r, 1).v > 7.0);
        pull(&mut r, 0.0, 0);
        for _ in 0..10 {
            tick(&mut r);
        }
        assert!(t(&r, 1).v > 6.0);
        pull(&mut r, -1.0, 0);
        for _ in 0..25 {
            tick(&mut r);
        }
        assert_eq!(t(&r, 1).v, 0.0);
        let a = t(&r, 1).car(0);
        for _ in 0..70 {
            tick(&mut r);
        }
        let b = t(&r, 1).car(0);
        assert!(a.2 > 0.9 && b.2 < -0.9); // once, not again and again while S is held
        pull(&mut r, 1.0, 0);
        for _ in 0..200 {
            tick(&mut r);
        }
        assert!(stands_at(&r, 1, 0, 0));
        r.reins(1, false);
        r.send(1, 20, 0);
        assert!(until(&mut r, 1, 1, 40.0).is_some());
        // Somebody in the next block holds a driver up as well.
        let mut r = Rails::default();
        line(&mut r, 0, 0, 60, 0);
        r.lay(30, 0, true);
        assert!(r.put(2, 50, 0, 0));
        assert!(r.put(1, 10, 0, 0));
        r.reins(1, true);
        pull(&mut r, 1.0, 0);
        assert!(until(&mut r, 1, 4, 30.0).is_some());
        assert!((noses(&r, 1).0 - 59.0).abs() < 0.4, "{:?}", noses(&r, 1));
    }
    #[test]
    fn carts_need_track() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 9, 0);
        assert!(!r.put(1, 5, 5, 0));
        assert!(!r.put(1, 5, 0, 4));
        assert!(!r.put(1, 5, 0, 2));
        assert!(r.put(1, 9, 0, 1));
        assert!(!r.put(2, 1, 0, 0));
        assert!(r.carts(1, 2));
        assert!(!r.carts(1, 4));
        assert!(r.carts(1, 1));
        let (x, ..) = t(&r, 1).car(0);
        assert!((x - 14.4).abs() < 0.01, "{x}");
        assert!(stands_at(&r, 1, 9, 0));
        {
            let k = r.find(1).unwrap();
            r.trains[k].still = true;
        }
        r.send(1, 9, 0);
        for _ in 0..20 {
            assert!(tick(&mut r).iter().all(|e| e.1 == 2));
        }
    }
    #[test]
    fn out_of_a_save() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 40, 0);
        assert!(r.put(1, 20, 0, 2));
        r.send(1, 38, 0);
        for _ in 0..40 {
            tick(&mut r);
        }
        let (a, s, w) = (t(&r, 1).pos, t(&r, 1).path[0], way(&r, 1));
        let make = |lift: i32| {
            let mut q = Rails::default();
            line(&mut q, 0, 0, 40, 0);
            q.lift(lift, 0);
            q
        };
        let mut q = make(99);
        assert!(q.follow(1, 2, 1, (s.x, s.y), &w, None));
        q.hear(1, 1, a, 0.0, false);
        assert!(q.sits(1, false));
        assert!((t(&q, 1).pos - a).abs() < 0.001 && t(&q, 1).v == 0.0);
        assert_eq!(noses(&q, 1), noses(&r, 1));
        q.send(1, 38, 0);
        assert!(until(&mut q, 1, 1, 30.0).is_some());
        let mut q = make(38);
        assert!(!q.follow(1, 2, 1, (s.x, s.y), &w, None));
        q.hear(1, 1, a, 0.0, false);
        assert!(q.sits(1, false));
        let mut q = make((noses(&r, 1).0 * 0.5) as i32 - 1);
        q.follow(1, 2, 1, (s.x, s.y), &w, None);
        q.hear(1, 1, a, 0.0, false);
        assert!(!q.sits(1, false));
        let mut q = make(99);
        q.follow(1, 2, 1, (3, 0), &[0, 2, 0, 9, 1, 0, 2], None);
        q.hear(1, 1, 1e9, 0.0, false);
        assert!(!q.sits(1, false));
        q.follow(2, 4, 1, (3, 0), &[], None);
        q.hear(2, 1, 5.0, 0.0, false);
        assert!(!q.sits(2, false));
        assert!(!q.sits(7, false));
        q.tick(0.1);
        let mut q = make(99);
        for id in [1, 2] {
            q.follow(id, 2, 1, (s.x, s.y), &w, None);
            q.hear(id, 1, a, 0.0, false);
        }
        assert!(q.sits(1, false) != q.sits(2, false) || !q.sits(2, false));
    }
    #[test]
    fn touches() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 40, 0);
        assert!(r.put(1, 20, 0, 1));
        let (x, ..) = t(&r, 1).car(0);
        let a = r.touch(x + 4.0, 2.0, 0.35).unwrap();
        assert_eq!((a.0, a.1), (1, 0));
        assert!((a.2 - 1.0).abs() < 0.01 && (a.3 - 4.0).abs() < 0.01, "{a:?}");
        assert!(r.touch(x + 5.0, 1.0, 0.35).is_none());
        assert!(r.touch(x, 2.6, 0.35).is_none());
        assert_eq!(r.touch(x - 5.0, 0.2, 0.35).unwrap().1, 1);
        assert!(r.touch(x - 5.0, 0.2, 0.35).unwrap().2 < 0.0);
    }
    #[test]
    fn client_follows() {
        let mut h = Rails::default();
        let mut c = Rails::default();
        for r in [&mut h, &mut c] {
            line(r, 0, 0, 100, 0);
            line(r, 100, 0, 100, 30);
            line(r, 60, 0, 60, 20);
        }
        assert!(h.put(1, 10, 0, 2));
        h.send(1, 100, 25);
        let mut sent: Vec<(i32, i32, f32, f32)> = vec![];
        let mut was = vec![];
        let (mut even, mut most, mut n) = (0.0f32, 0.0f32, 0);
        for k in 0..400 {
            for e in tick(&mut h) {
                if e.1 == 2 {
                    let a = t(&h, 1);
                    let (rev, s) = (a.rev, a.path[0]);
                    assert!(c.follow(1, 2, rev, (s.x, s.y), &way(&h, 1), None));
                }
                if e.1 == 1 {
                    n += 1;
                    let g = [(60, 18), (5, 0), (100, 25)][n % 3];
                    h.send(1, g.0, g.1);
                }
            }
            let a = t(&h, 1);
            was.push((noses(&h, 1), a.v));
            if k % 2 == 0 {
                sent.push((k + 2, a.rev, a.pos, a.v));
            }
            sent.retain(|s| {
                if s.0 == k {
                    c.hear(1, s.1, s.2, s.3, false);
                    false
                } else {
                    true
                }
            });
            for _ in 0..6 {
                c.run(1.0 / 60.0, 0);
            }
            if k > 5 {
                let (a, b) = (was[k as usize - 1].0, noses(&c, 1));
                let d = (a.0 - b.0).hypot(a.1 - b.1);
                if d < 9.0 && t(&h, 1).turn <= 0.0 {
                    most = most.max(d);
                    if (was.len() > 12) && was[was.len() - 12..].iter().all(|w| w.1 > 13.99) {
                        even = even.max(d);
                    }
                }
            }
        }
        assert!(n >= 1);
        assert!(even > 0.0 && even < 0.5, "{even}");
        assert!(most < 1.5, "{most}");
    }
    #[test]
    fn own_reins_run_ahead() {
        // Host and driver, 0.1 s apart both ways. The driver's own chariot starts at once and stays with the host's.
        let mut h = Rails::default();
        let mut c = Rails::default();
        for r in [&mut h, &mut c] {
            line(r, 0, 0, 100, 0);
            line(r, 60, 0, 60, 60);
        }
        assert!(h.put(1, 10, 0, 1));
        h.tick(0.1);
        {
            let a = t(&h, 1);
            let s = a.path[0];
            c.follow(1, 1, a.rev, (s.x, s.y), &way(&h, 1), None);
            let a = t(&h, 1);
            c.hear(1, a.rev, a.pos, 0.0, false);
        }
        let mut most = 0.0f32;
        let mut mail: Vec<(i32, bool, i32, (i32, i32), Vec<u8>, f32, f32)> = vec![];
        for k in 0..260 {
            let (go, side) = if k < 150 { (1.0, 1) } else { (-1.0, 0) };
            if k == 1 {
                h.reins(1, true);
            }
            let i = c.find(1).unwrap();
            if k == 1 || k == 0 {
                c.trains[i].throttle = 0.0;
            }
            if t(&c, 1).reins {
                c.trains[i].throttle = go;
                c.trains[i].side = side;
            }
            if k >= 1 {
                let i = h.find(1).unwrap();
                let (go, side) = if k <= 150 { (1.0, 1) } else { (-1.0, 0) };
                h.trains[i].throttle = go;
                h.trains[i].side = side;
            }
            for (_, new, rev, s, w, d, v) in mail.iter().filter(|m| m.0 == k) {
                if *new {
                    c.follow(1, 1, *rev, *s, w, None);
                } else {
                    c.hear(1, *rev, *d, *v, false);
                }
            }
            let e = tick(&mut h);
            let a = t(&h, 1);
            let s = a.path[0];
            if e.iter().any(|e| e.1 == 2) {
                mail.push((k + 1, true, a.rev, (s.x, s.y), way(&h, 1), 0.0, 0.0));
            }
            mail.push((k + 1, false, a.rev, (0, 0), vec![], a.pos, a.v));
            for _ in 0..6 {
                c.run(1.0 / 60.0, 1);
            }
            if k == 6 {
                assert!(t(&c, 1).v > 0.7, "{}", t(&c, 1).v);
            }
            let (a, b) = (noses(&h, 1), noses(&c, 1));
            if t(&h, 1).turn <= 0.0 && t(&c, 1).turn <= 0.0 && t(&h, 1).rev == t(&c, 1).rev {
                most = most.max((a.0 - b.0).hypot(a.1 - b.1));
            }
            if k == 149 {
                assert!(b.1 > 28.0, "{b:?}");
            }
        }
        assert!(most < 2.0, "{most}");
        assert!(t(&h, 1).car(0).3 < -0.99 && t(&c, 1).car(0).3 < -0.99);
    }
    /// The day of rest: all stand still at once, and whoever hangs in the air without a place comes down soon, on its way or where it rose. When the others
    /// went on until then, in one of four cases somebody still hung there after a minute.
    #[test]
    fn rests_on_the_ground() {
        let (mut begun, mut most) = (0, 0);
        for seed in 1..200u32 {
            let mut dice = seed.wrapping_mul(2654435761);
            let mut roll = move |n: i32| {
                dice ^= dice << 13;
                dice ^= dice >> 17;
                dice ^= dice << 5;
                (dice % n as u32) as i32
            };
            let mut r = Rails { patience: 5.0, ..Default::default() };
            ring(&mut r, 0, 0, 25, 13);
            line(&mut r, 0, 6, 24, 6);
            line(&mut r, 24, 6, 40, 6);
            for _ in 0..3 + roll(5) {
                let (x, y) = (roll(25), [0, 6, 12][roll(3) as usize]);
                r.lay(x, y, true);
            }
            for id in 1..=6 {
                for _ in 0..40 {
                    if r.put(id, roll(41), [0, 6, 12][roll(3) as usize], 1 + roll(2) as usize) {
                        break;
                    }
                }
            }
            let ids: Vec<i64> = r.trains.iter().map(|t| t.id).collect();
            let mut go = |r: &mut Rails, id: i64| {
                r.send(id, [3, 20, 38, 12][roll(4) as usize], [0, 6, 12, 6][(id % 4) as usize])
            };
            for &id in &ids {
                go(&mut r, id);
            }
            let mut found = false;
            for _ in 0..3000 {
                for e in tick(&mut r) {
                    if e.1 == 1 {
                        go(&mut r, e.0 as i64);
                    }
                }
                if r.trains.iter().any(|t| t.hangs()) {
                    found = true;
                    break;
                }
            }
            if !found {
                continue;
            }
            begun += 1;
            for t in &mut r.trains {
                t.still = true;
            }
            let mut n = 0;
            while n < 600 && r.trains.iter().any(|t| t.up || t.high > 0.0 || t.v > 0.0) {
                tick(&mut r);
                n += 1;
            }
            most = most.max(n);
        }
        println!("rails: {begun} days of rest with one in the air, down after {} s at most", most / 10);
        assert!(begun > 20 && most < 600, "{most} ticks, {begun}");
    }
    /// Everything anybody may do, in any order, on a track that changes all the time. Nothing panics (that would end the game), nobody flies off and no two stand on one tile.
    #[test]
    fn wild() {
        anything(false);
    }
    /// The same on 14 tracks side by side.
    #[test]
    fn wild_and_wide() {
        anything(true);
    }
    fn anything(wide: bool) {
        let mut up = 0;
        let mut most = 0;
        for seed in 1..100u32 {
            let mut air = FxHashMap::<i64, (usize, bool)>::default();
            let mut dice = seed.wrapping_mul(2654435761);
            let mut roll = move |n: i32| {
                dice ^= dice << 13;
                dice ^= dice >> 17;
                dice ^= dice << 5;
                (dice % n as u32) as i32
            };
            let (mut r, mut c) = (Rails::default(), Rails::default());
            r.patience = (seed % 3) as f32 * 0.3;
            for q in [&mut r, &mut c] {
                if wide {
                    for y in [0, 12] {
                        line(q, 0, y, 40, y);
                    }
                    for x in 0..14 {
                        line(q, x * 3, 0, x * 3, 12);
                        for y in [1, 11] {
                            q.lay(x * 3, y, true);
                        }
                    }
                    continue;
                }
                ring(q, 0, 0, 25, 13);
                line(q, 0, 6, 24, 6);
                line(q, 12, 0, 12, 12);
                line(q, 24, 6, 40, 6);
            }
            for k in 0..900 {
                let id = 1 + roll(5) as i64;
                let (x, y) = (roll(41), [0, 6, 12, roll(13)][roll(4) as usize]);
                let on = r.slot(x, y) != NONE;
                let v = [1.0, 1.0, 0.4, 0.0, -1.0][roll(5) as usize];
                let side = roll(3) as i8 - 1;
                up += r.trains.iter().any(|t| t.up) as usize;
                match roll(40) {
                    0..=3 => {
                        r.put(id, x, y, roll(5) as usize);
                    }
                    4 => {
                        r.carts(id, roll(5) as usize);
                    }
                    5..=12 => r.send(id, x, y),
                    13 => r.halt(id),
                    14 => {
                        if let Some(k) = r.find(id) {
                            r.trains[k].round = true;
                        }
                    }
                    15 => {
                        if let Some(k) = r.find(id) {
                            r.trains[k].still = roll(2) == 0;
                        }
                    }
                    16 | 17 => r.reins(id, roll(2) == 0),
                    18..=21 => {
                        if let Some(k) = r.find(id) {
                            (r.trains[k].throttle, r.trains[k].side) = (v, side);
                        }
                    }
                    22 | 23 if on => {
                        let b = roll(2) == 0;
                        r.lay(x, y, b);
                        c.lay(x, y, b);
                    }
                    24 if on => {
                        r.lift(x, y);
                        c.lift(x, y);
                    }
                    25 | 26 => {
                        r.lay(x, y, false);
                        c.lay(x, y, false);
                    }
                    27 if roll(10) == 0 => {
                        r.trains.retain(|t| t.id != id);
                        c.trains.retain(|t| t.id != id);
                    }
                    _ => {}
                }
                let was: Vec<(i64, f32)> = r.trains.iter().map(|t| (t.id, t.v)).collect();
                let e = tick(&mut r);
                for a in &e {
                    assert!(r.find(a.0 as i64).is_some());
                }
                for (id, v) in was {
                    let a = t(&r, id);
                    assert!((0.0..=14.001).contains(&a.v) && a.v <= v + 0.201, "{seed} {k}");
                    let (x, y) = noses(&r, id);
                    assert!(
                        x.is_finite() && a.pos <= a.path[a.path.len() - 1].end() + 0.01 && a.pos - a.long() >= -0.7,
                        "{seed} {k} {} {}",
                        a.pos,
                        a.path[a.path.len() - 1].end()
                    );
                    assert!((-1.0..=84.0).contains(&x) && (-1.0..=28.0).contains(&y));
                }
                for i in 0..r.trains.len() {
                    for j in 0..i {
                        let (a, b) = (&r.trains[i], &r.trains[j]);
                        assert!(
                            a.up || b.up
                                || !a.path[a.tail..=a.nose]
                                    .iter()
                                    .any(|s| b.path[b.tail..=b.nose].iter().any(|q| (q.x, q.y) == (s.x, s.y))),
                            "{seed} {k}: {} and {}",
                            a.id,
                            b.id
                        );
                    }
                }
                // The place where one will come down is whole, and nobody else is there or will be. It comes down on it, or where no track was left.
                for a in &r.trains {
                    let was = air.insert(
                        a.id,
                        (if a.up { air.get(&a.id).map_or(0, |a| a.0) + 1 } else { 0 }, a.up && a.land.is_some()),
                    );
                    most = most.max(air[&a.id].0);
                    assert!(!a.up || !a.reins);
                    if !a.up && !was.is_some_and(|w| w.0 > 0 && w.1) || a.hangs() {
                        continue;
                    }
                    let bed = |t: &Train| {
                        t.path[t.index(t.rest() - t.long() + 0.001, t.nose)..=t.index(t.rest(), t.nose)].to_vec()
                    };
                    let b = bed(a);
                    assert!(!a.up || b.iter().all(|s| s.slot != NONE), "{seed} {k}: {} above a gap", a.id);
                    for o in &r.trains {
                        if o.id != a.id && !o.hangs() {
                            assert!(
                                !bed(o).iter().any(|s| b.iter().any(|q| (q.x, q.y) == (s.x, s.y))),
                                "{seed} {k}: {} on {}",
                                a.id,
                                o.id
                            );
                        }
                    }
                }
                for n in 0..r.trains.len() {
                    let (id, rev) = (r.trains[n].id, r.trains[n].rev);
                    if e.contains(&(id as i32, 2, 0)) {
                        let s = r.trains[n].path[0];
                        let w = way(&r, id);
                        c.follow(id, r.trains[n].carts, rev, (s.x, s.y), &w, r.trains[n].land);
                    }
                    if roll(3) > 0 {
                        c.hear(id, rev, r.trains[n].pos, r.trains[n].v, r.trains[n].up);
                    }
                }
                c.run(0.1, roll(6) as i64 % 2);
                for a in &c.trains {
                    assert!(a.pos.is_finite());
                }
            }
        }
        println!("rails: {up} ticks with one in the air, the longest {} s", most / 10);
        assert!(!wide || up > 100, "{up}");
    }
    #[test]
    fn drawn() {
        let mut r = Rails::default();
        line(&mut r, 0, 0, 40, 0);
        assert!(r.put(1, 20, 0, 3));
        let k = r.find(1).unwrap();
        r.trains[k].load = 0.5;
        let mut b: [Vec<f32>; 7] = Default::default();
        draw(&r.trains[k], 0.0, &|x, _| x * 0.1, &mut b);
        assert_eq!(b.iter().map(|v| v.len() / 16).collect::<Vec<_>>(), [1, 2, 2, 8, 3, 6, 3]);
        let c = &b[0];
        let (x, ..) = r.trains[k].car(0);
        assert!((c[3] - x).abs() < 0.01 && (c[7] - x * 0.1 - 0.12).abs() < 0.01 && c[2] < -0.99 && c[6] < -0.09); // back is -x, and lower
        for m in b.iter().flat_map(|v| v.chunks(16)) {
            let (r, u, k) = ([m[0], m[4], m[8]], [m[1], m[5], m[9]], [m[2], m[6], m[10]]);
            let det = r[0] * (u[1] * k[2] - u[2] * k[1]) - r[1] * (u[0] * k[2] - u[2] * k[0])
                + r[2] * (u[0] * k[1] - u[1] * k[0]);
            assert!(det > 0.1, "{det}");
        }
    }
    /// 40 rows of 141 tiles that a track joins at each end: 6000 tiles, every row end a switch. 16 chariots go to rows where nobody is or wants to be, over
    /// the ends that all of them share. Lamps in the rows at 30 and 110 if `inner`, and so many tiles from both ends. Arrivals, the longest that anybody went
    /// without one, in seconds, and the ms of each tick.
    fn ladder(inner: bool, ends: Option<i32>, ticks: usize) -> (usize, usize, Vec<f64>) {
        let mut r = Rails::default();
        for y in 0..40 {
            line(&mut r, 0, y * 3, 140, y * 3);
        }
        for y in 0..39 {
            for x in [0, 140] {
                line(&mut r, x, y * 3, x, y * 3 + 3);
            }
        }
        for y in 0..40 {
            if inner {
                for x in [30, 110] {
                    r.lay(x, y * 3, true);
                }
            }
            if let Some(a) = ends {
                for x in [a, 140 - a] {
                    r.lay(x, y * 3, true);
                }
            }
        }
        let mut n = 0;
        while r.tiles.len() < 6000 {
            r.lay(200 + n % 100, n / 100 * 2, false);
            n += 1;
        }
        for k in 0..16 {
            assert!(r.put(k + 1, 70, k as i32 * 6, 4));
        }
        let mut dice = 7u32;
        let mut roll = move |n: u32| {
            dice = dice.wrapping_mul(1664525).wrapping_add(1013904223);
            (dice >> 16) % n
        };
        let mut rows: Vec<u32> = (0..16).map(|k| k * 2).collect();
        let mut go = move |r: &mut Rails, k: usize| {
            let y = loop {
                let y = roll(40);
                if !rows.contains(&y) {
                    break y;
                }
            };
            rows[k] = y;
            r.send(k as i64 + 1, 70, y as i32 * 3);
        };
        for k in 0..16 {
            go(&mut r, k);
        }
        let (mut done, mut worst, mut last, mut ms) = (0, 0, [0; 16], vec![]);
        for tick in 0..ticks {
            let c = std::time::Instant::now();
            r.tick(0.1);
            ms.push(c.elapsed().as_secs_f64() * 1000.0);
            for k in (0..r.events.len()).step_by(3) {
                if r.events[k + 1] == 1 {
                    done += 1;
                    let i = r.events[k] as usize - 1;
                    last[i] = tick;
                    go(&mut r, i);
                }
            }
            worst = worst.max(tick - last.iter().min().unwrap());
        }
        println!("rails, lamps at 30 {inner} and {ends:?} from the ends: {done} arrivals, {} s at most without one, {:.4} ms a tick", worst / 10, ms.iter().sum::<f64>() / ticks as f64);
        (done, worst / 10, ms)
    }
    /// Every run is the same, so what a busy machine adds goes away with the best of several for each tick.
    #[test]
    fn fast_enough() {
        if cfg!(debug_assertions) {
            return;
        }
        for (inner, ends) in [(true, None), (true, Some(1)), (false, Some(2))] {
            let runs: Vec<Vec<f64>> = (0..5).map(|_| ladder(inner, ends, 2000).2).collect();
            let ms = (0..2000).map(|k| runs.iter().map(|r| r[k]).fold(f64::MAX, f64::min)).sum::<f64>() / 2000.0;
            println!("rails: {ms:.4} ms a tick");
            assert!(ms < 0.2, "{ms}");
        }
    }
    /// An hour with a lamp near each row end, so that nobody waits on the track at the ends: that has to be worth something, wherever exactly it stands.
    #[test]
    fn lamps_pay() {
        if cfg!(debug_assertions) {
            return;
        }
        let (bare, ..) = ladder(true, None, 36000);
        for ends in 0..=4 {
            let (lit, worst, _) = ladder(true, Some(ends), 36000);
            assert!(
                lit >= 400 && lit * 2 > bare * 3 && worst < 600,
                "{ends} tiles from the ends: {lit} against {bare}, {worst} s"
            );
        }
    }
    /// The same with those lamps alone: two or three blocks for each chariot, not five. It gets slower with fewer of them, but nobody is left standing.
    #[test]
    fn few_lamps() {
        if cfg!(debug_assertions) {
            return;
        }
        for ends in 0..=4 {
            let (lit, worst, _) = ladder(false, Some(ends), 36000);
            assert!(lit >= 300 && worst < 600, "{ends} tiles from the ends: {lit}, {worst} s");
        }
    }
}
