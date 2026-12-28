//! The pilgrims. Every machine reckons for itself where each of them is and what they do there, from the few things the host sends, see the part
//! `multitude`: so nothing is sent per person, and whoever joins in the middle sees nearly the same.
//!  * At their shrine they need no memory: a life is cut into turns, and place and act follow from the seed, the shrine and what time it is (`Lay::life`).
//!  * Behind somebody they walk in rows on the way that one took, and copy what they do, the first row at once and the last a moment later (`Lead`).
//!  * They never block anybody: whoever comes near makes them step aside, and there is nothing to bump into.
//! The movements are baked by the figures themselves, see `figures::bake`. A new act: a number here, a clip there, both in the same order.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::collections::VecDeque;
use std::f32::consts::{PI, TAU};

pub const STAND: u8 = 0;
pub const WALK: u8 = 1;
pub const RUN: u8 = 2;
pub const SIT: u8 = 3;
pub const TALK: u8 = 4;
pub const KNEEL: u8 = 5;
pub const LIE: u8 = 6;
pub const JUMP: u8 = 7;
pub const SNEAK: u8 = 8;
pub const HANDS: u8 = 9;
pub const SING: u8 = 10;
pub const CARRY: u8 = 11;
/// Drawings of a clip, and how many are shown in a second.
pub const POSES: usize = 24;
pub const RATE: f32 = 12.0;
/// How far a clip of 24 drawings carries whoever walks, runs or sneaks. Measured in the bake, see `test_crowd_clips` in tests/unit.gd.
pub const WAY: [f32; 3] = [1.95, 8.25, 1.55];

const PACE: f32 = 1.3; // m/s at their shrine
const HOME: f32 = 1.6; // on their way back, and at least that while they catch up
const FLEE: f32 = 5.0;
const HASTE: f32 = 7.0; // nobody of them is faster, unless whom they follow is
const KEEPS: f32 = 1.15; // so many times as fast as that one they can always be
const RUNS: [f32; 2] = [3.2, 3.6]; // above the second it is a run, below the first no more
const TURN: f64 = 42.0; // a turn lasts that long, 18 s more or less
const STREAK: i64 = 9; // after so many turns without a visit one is at home for certain, wherever one was
const VISIT: f32 = 120.0; // metres to a shrine worth a visit
const WAVE: f32 = 1.5; // seconds from the first row to the last, Data.MULTITUDE.wave
const COLUMNS: usize = 5;
const MOST: usize = 50;
const GAP: f32 = 0.5; // metres between two points of the way that is kept
const KEPT: usize = 120; // and how many of them
const LOST: f32 = 45.0;
const FOUND: f32 = 30.0; // and they come along again
/// Seconds in the air.
pub const HOP: f32 = 0.62;
const TOUCH: f32 = 1.1; // whoever comes nearer makes them step aside
const ASIDE: f32 = 0.9;
const WADE: f32 = 1.0; // metres of water nobody goes deeper into
const BANK: i32 = 9; // tiles round a shrine in which somebody may want to stay

fn mixed(mut x: u64) -> u64 { x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9); x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb); x ^ (x >> 31) }
/// 0 to 1, always the same for the same three.
fn rnd(who: u64, k: i64, what: u64) -> f32 { (mixed(who ^ (k as u64).wrapping_mul(0x9e37_79b9_7f4a_7c15) ^ what.wrapping_mul(0xd6e8_feb8_6659_fd93)) >> 40) as f32 / 16_777_216.0 }
fn wrap(a: f32) -> f32 { (a + PI).rem_euclid(TAU) - PI }
fn ahead(yaw: f32) -> Vector2 { Vector2::new(-yaw.sin(), -yaw.cos()) }
fn yaw_of(v: Vector2) -> f32 { (-v.x).atan2(-v.y) }
fn ring(c: Vector2, a: f32, r: f32) -> Vector2 { c + Vector2::new(a.cos(), a.sin()) * r }

/// Tiles somebody stands beside and not on.
struct Solid { bits: Vec<u64>, any: bool }
impl Solid {
    const W: i32 = 1024;
    fn of(tiles: &[i32]) -> Self {
        let mut s = Self { bits: vec![0; (Self::W * Self::W / 64) as usize], any: false };
        for t in tiles.chunks_exact(3) { let n = t[2].clamp(0, 16); for y in 0..n { for x in 0..n { if let Some((i, b)) = Self::bit(t[0].saturating_add(x), t[1].saturating_add(y)) { s.bits[i] |= b; s.any = true; } } } } s
    }
    fn bit(x: i32, y: i32) -> Option<(usize, u64)> { let h = Self::W / 2; if x < -h || y < -h || x >= h || y >= h { return None; } let k = ((y + h) * Self::W + x + h) as usize; Some((k / 64, 1 << (k % 64))) }
    fn on(&self, p: Vector2) -> bool { self.any && Self::bit((p.x * 0.5).floor() as i32, (p.y * 0.5).floor() as i32).is_some_and(|(i, b)| self.bits[i] & b != 0) }
}

/// A turn at the shrine: the way there round what stands in it, with how far each point is on it, when they set out, how long they walk, what they do once
/// there, and until when that is so.
#[derive(Default)]
struct Life { way: Vec<(Vector2, f32)>, t0: f64, walk: f32, until: f64, act: u8, yaw: f32 }

/// What everybody knows: the shrines and what stands around them.
struct Lay { seed: u64, shrines: Vec<Vector2>, near: Vec<Vec<usize>>, solid: Solid, paths: Solid, sing: bool, alarm: bool }
impl Lay {
    /// Can somebody stay there? Streams and tracks they only cross.
    fn stays(&self, p: Vector2) -> bool { !self.solid.on(p) && !self.paths.on(p) }
    /// The first of eight places that is free, or else the nearest free one round the shrine, from its front on.
    fn free(&self, c: Vector2, from: f32, draw: impl Fn(u64) -> Vector2, fits: impl Fn(Vector2) -> bool) -> Vector2 {
        for n in 0..8 { let p = draw(n); if fits(p) { return p; } }
        for r in 0..14 { for a in 0..16 { let p = ring(c, PI * 0.5 + a as f32 * TAU / 16.0, from + r as f32 * 0.8); if fits(p) { return p; } } }
        ring(c, PI * 0.5, from + 0.8)
    }
    /// Where the two of a pair are during turn k at shrine s. Those who talk stand before each other.
    fn spots(&self, pair: u64, s: usize, k: i64, talk: bool) -> [Vector2; 2] {
        let c = self.shrines[s]; let ok = |p: Vector2| self.stays(p); let at = |n: u64, i: u64| ring(c, rnd(pair, k, 100 + n * 4 + i) * TAU, 3.5 + 10.5 * rnd(pair, k, 200 + n * 4 + i));
        if !talk { return [0, 1].map(|i| self.free(c, 3.6, |n| at(n, i), ok)); }
        let to = |p: Vector2, n: u64| ring(p, rnd(pair, k, 300 + n) * TAU, 1.1); let round = |p: Vector2| (0..8).map(|n| to(p, n)).find(|&q| ok(q));
        let a = self.free(c, 3.6, |n| at(n, 0), |p| ok(p) && round(p).is_some()); [a, round(a).unwrap_or(a)]
    }
    fn edge(pair: u64, k: i64) -> f64 { (k as f64 + rnd(pair, 0, 1) as f64) * TURN + 18.0 * (rnd(pair, k, 2) as f64 - 0.5) }
    /// Two and two they have the same turns, or nobody would ever talk to anybody. A visit may take longer than its turn, and then the next ones wait. So
    /// where somebody is hangs on what was before: from the last time on when they were at home for certain, all of it is gone through again.
    fn life(&self, p: &Person, now: f64) -> Life {
        let pair = p.pair; let visits = |k: i64| !self.near[p.s].is_empty() && rnd(pair, k, 3) >= 0.85; let talks = |k: i64| rnd(pair, k, 3) < 0.25 && !p.alone;
        let mut k = (now / TURN).floor() as i64 - 2; while Self::edge(pair, k + 1) <= now { k += 1; }
        let mut n = k; if !self.near[p.s].is_empty() { let mut run = 0; for _ in 0..1000 { n -= 1; run = if visits(n) { 0 } else { run + 1 }; if run == STREAK { break; } } n += STREAK; }
        let mut at = self.spots(pair, p.s, n - 1, talks(n - 1)); let mut away = false; let i = p.m & 1;
        loop {
            let go = visits(n) && !away; let talk = talks(n); away = go; let s = if go { let l = &self.near[p.s]; l[((rnd(pair, n, 4) * l.len() as f32) as usize).min(l.len() - 1)] } else { p.s };
            let to = self.spots(pair, s, n, talk); let t0 = Self::edge(pair, n); let there = t0 + (at[0].distance_to(to[0]).max(at[1].distance_to(to[1])) / PACE) as f64; let mut last = n; while Self::edge(pair, last + 1) < there { last += 1; }
            if last < k { at = to; n = last + 1; continue; }
            let look = |at: Vector2| at.try_normalized().map_or(0.0, yaw_of); let own = rnd(p.own, n, 5);
            let (act, yaw) = if talk { (TALK, look(to[1 - i] - to[i])) } else { (if go || rnd(p.own, n, 6) < 0.35 / 0.60 { STAND } else { SIT }, look(self.shrines[s] - to[i]) + (own - 0.5) * 2.4) };
            return Life { way: self.round(at[i], to[i]), t0, walk: at[i].distance_to(to[i]) / PACE, until: Self::edge(pair, last + 1), act, yaw };
        }
    }
    /// The way between two places, a point a metre: aside on the shorter side of whatever stands there, and in good time before it. It takes as long as the
    /// straight one would, or nobody could tell when a turn begins without going round everything in all the ones before.
    fn round(&self, a: Vector2, b: Vector2) -> Vec<(Vector2, f32)> {
        let d = b - a; let l = d.length(); if l < 1.0 || !self.solid.any { return vec![(a, 0.0), (b, l)]; } let n = l.ceil() as usize; let dir = d / l; let r = Vector2::new(-dir.y, dir.x); let on = |k: usize| a + d * (k as f32 / n as f32); let at = |k: usize, o: f32| self.solid.on(on(k) + r * o);
        let mut v = vec![0.0f32; n + 1]; let mut k = 1; let mut old = (0, 0.0f32);
        while k < n {
            if !at(k, 0.0) { k += 1; continue; } let first = k; while k < n && at(k, 0.0) { k += 1; }
            let need = |sign: f32| -> Vec<f32> { (first..k).map(|j| (1..=24).map(|o| o as f32 * 0.5 * sign).find(|&o| !at(j, o)).unwrap_or(99.0 * sign) + 0.4 * sign).collect() }; let most = |v: &Vec<f32>| v.iter().fold(0.0f32, |m, o| m.max(o.abs()));
            let (x, y) = (need(1.0), need(-1.0)); let (mx, my) = (most(&x), most(&y)); let same = old.1 != 0.0 && ((first - old.0) as f32) < old.1.abs() + mx.min(my) && (if old.1 > 0.0 { mx } else { my }) < 50.0;   // no room to change sides between two of them
            let w = if if same { old.1 > 0.0 } else { mx <= my } { x } else { y }; if most(&w) < 50.0 { v[first..k].copy_from_slice(&w); old = (k, w[w.len() - 1]); }   // no way round: straight through
        }
        if old.0 == 0 { return vec![(a, 0.0), (b, l)]; }
        for k in 1..n { if v[k].abs() < v[k - 1].abs() - 1.0 { v[k] = v[k - 1] - v[k - 1].signum(); } }
        for k in (1..n).rev() { if v[k].abs() < v[k + 1].abs() - 1.0 { v[k] = v[k + 1] - v[k + 1].signum(); } }
        let mut long = 0.0; let mut last = a; v.iter().enumerate().map(|(k, o)| { let p = on(k) + r * *o; long += last.distance_to(p); last = p; (p, long) }).collect()
    }
    /// Half a ring before the shrine, everybody turned to it.
    fn choir(&self, p: &Person) -> Vector2 { let c = self.shrines[p.s]; self.free(c, 5.0, |n| ring(c, PI * ((p.m as f32 + 0.5) / 10.0 + (rnd(p.own, n as i64, 7) - 0.5) * 0.12 + n as f32 * 0.31).rem_euclid(1.0), 5.0 + 3.0 * rnd(p.own, n as i64, 8)), |q| self.stays(q)) }
    /// Close to the nearest shrine, or to their own for whoever just came, on one of its four sides.
    fn refuge(&self, p: &Person) -> Vector2 {
        let c = if p.fresh { self.shrines[p.s] } else { self.shrines.iter().copied().min_by(|a, b| a.distance_squared_to(p.at).total_cmp(&b.distance_squared_to(p.at))).unwrap_or(p.at) };   // who only now appears was nowhere yet
        self.free(c, 3.4, |n| { let (u, w) = ((rnd(p.own, n as i64, 9) - 0.5) * 4.2, 3.35); let q = [(u, w), (w, u), (u, -w), (-w, u)][(mixed(p.own) as usize + n as usize) & 3]; c + Vector2::new(q.0, q.1) }, |q| self.stays(q))
    }
}

/// Whom they follow: the way they took, and what they did in the last moments.
#[derive(Default)]
struct Lead { who: i64, from: Vec<usize>, at: Option<Vector2>, way: VecDeque<Vector2>, told: Vec<Vector2>, tail: Vector2, speed: f32, did: VecDeque<(f64, u8, f32, bool)>, rows: Vec<Row> }
/// Where a row belongs, which way it looks there, and what it has to do now: the act, the heading, and whether that one stood still.
#[derive(Clone, Copy)]
struct Row { at: Vector2, dir: Vector2, act: u8, yaw: f32, still: bool }
impl Lead {
    fn track(&mut self, t: f64, dt: f32, p: Vector3, yaw: f32, act: i64, rows: usize) {
        self.rows.clear(); if self.who == 0 { return; }
        if p.is_finite() {
            let p = Vector2::new(p.x, p.z); let yaw = if yaw.is_finite() { yaw } else { self.did.back().map_or(0.0, |d| d.2) };
            let moved = self.at.map_or(0.0, |a| a.distance_to(p)); if self.at.is_none() || moved > 8.0 { self.lay_out(p, -ahead(yaw)); self.speed = 0.0; } else if dt > 0.0 { self.speed += ((moved / dt).min(20.0) - self.speed) * (1.0 - (-dt * 8.0).exp()); }
            self.at = Some(p); while let Some(&a) = self.way.front() { let d = a.distance_to(p); if d < GAP { break; } self.way.push_front(a + (p - a) * (GAP / d)); } self.way.truncate(KEPT + 1);
            let act = match u8::try_from(act) { Ok(a) if matches!(a, WALK | RUN | KNEEL | LIE | JUMP | SNEAK | HANDS) => a, _ => STAND };
            self.did.push_back((t, act, yaw, self.speed < 0.3)); while self.did.len() > 1 && self.did[1].0 < t - WAVE as f64 - 0.5 { self.did.pop_front(); }
        }
        if self.at.is_none() { return; }
        for r in 0..rows {
            let back = 2.2 + 1.1 * r as f32; let (a, b) = (self.back(back - 0.8), self.back(back + 0.8)); let dir = (a - b).try_normalized().unwrap_or(-self.tail); let late = (WAVE * r as f32 / (rows.max(2) - 1) as f32).max(0.1);
            let d = self.did[self.did.partition_point(|d| d.0 <= t - late as f64).saturating_sub(1)]; self.rows.push(Row { at: self.back(back), dir, act: d.1, yaw: d.2, still: d.3 });
        }
    }
    /// The way behind them as they are first seen: the one that was told, if it leads here, from the place on it nearest to them on.
    fn lay_out(&mut self, p: Vector2, tail: Vector2) {
        self.way.clear(); self.way.push_front(p); self.tail = tail; let told = std::mem::take(&mut self.told); let Some(i) = (0..told.len().min(8)).min_by(|&a, &b| told[a].distance_squared_to(p).total_cmp(&told[b].distance_squared_to(p))) else { return }; if told[i].distance_to(p) > 8.0 { return; }
        let mut a = p; for &b in &told[i + 1..] { loop { let d = a.distance_to(b); if d < GAP || self.way.len() > KEPT { break; } self.tail = (b - a) / d; a += self.tail * GAP; self.way.push_back(a); } }
    }
    /// So many metres back on their way.
    fn back(&self, d: f32) -> Vector2 {
        let Some(at) = self.at else { return Vector2::ZERO }; let a = at.distance_to(self.way[0]); if d < a { return at.lerp(self.way[0], d / a); } let x = (d - a) / GAP; let i = x as usize;
        if i + 1 < self.way.len() { self.way[i].lerp(self.way[i + 1], x.fract()) } else { self.way[self.way.len() - 1] + self.tail * (d - a - (self.way.len() - 1) as f32 * GAP) }
    }
}

#[derive(Clone, Copy, PartialEq)]
enum Does { Lives, Returns, Follows, Brings(Vector2) }

/// s: shrine, m: which one of its people. lost: they fell too far behind. caught: they have been in their row. late: they walk until they are there exactly.
struct Person {
    s: usize, m: usize, pair: u64, own: u64, alone: bool, does: Does, slot: Option<usize>, lost: bool, caught: bool, late: bool, fresh: bool, stale: bool, life: Life, choir: Vector2, refuge: Vector2,
    at: Vector2, y: f32, yaw: f32, hop: f32, told: u8, stuck: f32, through: f32, side: f32, off: Vector2, vel: Vector2, act: u8, still: bool, pose: f32, before: f32, row: f32, blend: f32,
}
impl Person {
    fn new() -> Self {
        let z = Vector2::ZERO; Self { s: 0, m: 0, pair: 0, own: 0, alone: false, does: Does::Lives, slot: None, lost: false, caught: false, late: true, fresh: true, stale: true, life: Life::default(), choir: z, refuge: z,
            at: z, y: 0.0, yaw: 0.0, hop: -1.0, told: STAND, stuck: 0.0, through: 0.0, side: 0.0, off: z, vel: z, act: STAND, still: true, pose: 0.0, before: 0.0, row: 0.0, blend: 1.0 }
    }
    /// Where they belong when they follow nobody: place, act and heading.
    fn goal(&mut self, lay: &Lay, now: f64) -> (Vector2, u8, f32) {
        if self.stale { self.choir = lay.choir(self); self.refuge = lay.refuge(self); }
        if self.stale || now >= self.life.until || now < self.life.t0 { self.life = lay.life(self, now); } self.stale = false; let to = |a: Vector2, b: Vector2| (b - a).try_normalized().map_or(0.0, yaw_of);
        if lay.alarm { return (self.refuge, STAND, self.life.yaw); }
        if lay.sing { return (self.choir, SING, to(self.choir, lay.shrines[self.s])); }
        let l = &self.life; let n = l.way.len(); let end = l.way[n - 1]; let x = (now - l.t0) as f32; if x >= l.walk { return (end.0, l.act, l.yaw); }
        let x = x / l.walk * end.1; let k = l.way.partition_point(|p| p.1 <= x).clamp(1, n - 1); let (a, b) = (l.way[k - 1], l.way[k]); (a.0.lerp(b.0, ((x - a.1) / (b.1 - a.1).max(1e-6)).clamp(0.0, 1.0)), WALK, to(a.0, b.0))
    }
    /// One step towards a place, along the edge of what stands in the way, and through it if that leads nowhere. How far it is still, and whether something stood there.
    fn go(&mut self, lay: &Lay, to: Vector2, v: f32, dt: f32) -> (f32, bool) {
        let d = to - self.at; let far = d.length(); let l = (v * dt).min(far); if l < 1e-6 { return (far, false); } let dir = d / far; let mut q = self.at + dir * l; let mut hit = false;
        if self.through > 0.0 { self.through = if lay.solid.on(q) { 0.2 } else { self.through - dt }; }
        else if lay.solid.on(q) && !lay.solid.on(self.at) {
            hit = true; let long = !lay.solid.on(Vector2::new(q.x, self.at.y)); let c = if long { dir.x } else { dir.y }; if self.side == 0.0 { self.side = if c.abs() > 0.15 { c.signum() } else { (self.own & 1) as f32 * 2.0 - 1.0 }; }
            q = self.at + if long { Vector2::new(self.side * l, 0.0) } else { Vector2::new(0.0, self.side * l) }; if lay.solid.on(q) { q = self.at; }
        } else { self.side = 0.0; }
        let left = q.distance_to(to); if far - left < 0.25 * l { self.stuck += dt; if self.stuck > 2.0 { self.stuck = 0.0; self.through = 0.2; } } else { self.stuck = (self.stuck - dt).max(0.0); }
        self.at = q; (left, hit)
    }
    fn step(&mut self, lay: &Lay, lead: &Lead, now: f64, dt: f32, first: bool) -> (u8, f32, f32) {
        let was = self.at; if self.lost && lead.at.is_some_and(|a| a.distance_to(was) < FOUND) { self.lost = false; }
        let row = self.slot.filter(|_| !self.lost).and_then(|j| lead.rows.get(j / COLUMNS).map(|r| (j, *r)));
        match (self.does, row) { (Does::Lives | Does::Returns, Some(_)) => { self.does = Does::Follows; self.caught = false; self.late = true; self.told = STAND; } (Does::Follows | Does::Brings(_), None) => self.does = Does::Returns, _ => {} }
        if self.fresh { (self.at, _, self.yaw) = self.goal(lay, now); }
        let sudden = self.fresh || first; if let (true, Some((j, r))) = (sudden, row) { self.at = self.place(lay, j, &r); self.yaw = r.yaw; self.caught = true; }
        let (mut act, mut yaw) = (STAND, self.yaw);
        match self.does {
            Does::Lives | Does::Returns => {
                let (to, does, look) = self.goal(lay, now); let far = self.at.distance_to(to); let v = if lay.alarm { FLEE } else { HOME };
                if self.does == Does::Lives && far > 0.3 + 3.0 * dt { self.does = Does::Returns; }
                if self.does == Does::Returns && far > v * dt { self.go(lay, to, v, dt); act = WALK; } else { self.does = Does::Lives; self.at = to; act = does; yaw = look; }
            }
            Does::Follows => if let Some((j, r)) = row {
                let to = self.place(lay, j, &r); let far = self.at.distance_to(to); if far > 1.5 || lay.solid.on(self.at) { self.late = true; }
                if far > if self.caught { LOST } else { 3.0 * LOST } { self.lost = true; }
                if self.late || !r.still { let v = (lead.speed + 1.5 * far).min((1.4 * lead.speed).max(0.3 * far).clamp(HOME, HASTE).max(KEEPS * lead.speed)); if self.go(lay, to, v, dt).0 < 0.02 { self.late = false; } if far < 1.5 { self.caught = true; } }
                if self.at.distance_to(was) > 0.3 * dt { act = if r.act == SNEAK { SNEAK } else { WALK }; } else { act = if matches!(r.act, WALK | RUN | JUMP) { STAND } else { r.act }; yaw = r.yaw; }
                if r.act == JUMP && self.told != JUMP && self.hop < 0.0 { self.hop = 0.0; } self.told = r.act;
            },
            Does::Brings(to) => { let (far, hit) = self.go(lay, to, HOME, dt); act = CARRY; if far < 1.0 || hit && far < 9.0 { self.does = Does::Follows; self.caught = false; self.late = true; } }
        }
        let moved = self.at - was; let l = if sudden { 0.0 } else { moved.length() }; if l > 0.3 * dt { yaw = yaw_of(moved); } if act == WALK && l > RUNS[(self.act != RUN) as usize] * dt { act = RUN; }
        if self.hop >= 0.0 { self.hop += dt; if self.hop > HOP + 0.2 { self.hop = -1.0; } else { act = JUMP; } }
        (act, yaw, l)
    }
    /// In their row, with a little less order than soldiers have. Not inside of what stands there: then closer to where the first one went. If that is no better, whom they
    /// follow is up there, and they stand as they would without it, but not all in one point.
    fn place(&self, lay: &Lay, j: usize, r: &Row) -> Vector2 {
        let right = Vector2::new(-r.dir.y, r.dir.x); let aside = (j % COLUMNS) as f32 - 2.0 + 0.6 * (rnd(self.own, 0, 10) - 0.5); let at = r.at + r.dir * (0.6 * (rnd(self.own, 0, 11) - 0.5));
        [1.0, 0.6, 0.3].iter().map(|k| at + right * (aside * k)).find(|&p| !lay.solid.on(p)).unwrap_or(at + right * aside)
    }
    /// Out of the way of whoever is there, across the way they walk, and back again.
    fn yield_to(&mut self, folk: &[Folk], lay: &Lay, dt: f32) {
        let mut want = Vector2::ZERO;
        for f in folk {
            let d = self.at - f.at; let on = d.dot(f.dir); let near = if on > 0.0 { d - f.dir * (on * (1.0 - 1.0 / (f.v / 3.0).max(1.0))) } else { d };   // who runs is seen coming from further away
            if near.length_squared() >= TOUCH * TOUCH || (f.y - self.y).abs() > 2.5 { continue; } let l = d.length();
            let w = if f.dir != Vector2::ZERO { let r = Vector2::new(-f.dir.y, f.dir.x); let x = d.dot(r); r * ((ASIDE - x.abs()).max(0.0) * if x.abs() < 0.02 { (self.own & 1) as f32 * 2.0 - 1.0 } else { x.signum() }) } else { (if l > 0.01 { d / l } else { Vector2::RIGHT }) * (ASIDE - l).max(0.0) };
            let w = if !lay.solid.on(self.at + w) { w } else if !lay.solid.on(self.at - w) { -w } else { Vector2::ZERO }; if w.length_squared() > want.length_squared() { want = w; }
        }
        if want == Vector2::ZERO && self.off.length_squared() + self.vel.length_squared() < 1e-8 { self.off = want; self.vel = want; return; }
        let y = 0.693 / 0.12; let j0 = self.off - want; let j1 = self.vel + j0 * y; let e = (-y * dt).exp(); self.off = want + (j0 + j1 * dt) * e; self.vel = (self.vel - j1 * (y * dt)) * e;   // the same spring as in figures.rs
    }
    /// Which drawing. Whoever walks sets one foot before the other as fast as the way goes by.
    fn show(&mut self, act: u8, l: f32, dt: f32, beat: bool) {
        let still = l <= 0.3 * dt; let new = act != self.act || self.fresh || act == SNEAK && still != self.still; if new { self.before = self.row; self.act = act; self.still = still; self.pose = if matches!(act, WALK | RUN | JUMP | SNEAK | CARRY) { 0.0 } else { rnd(self.own, act as i64, 12) * POSES as f32 }; }
        let walks = |k: usize| l / WAY[k] * POSES as f32; self.pose += match act { WALK | CARRY => walks(0), RUN => walks(1), SNEAK => if still { 0.0 } else { walks(2) }, _ => dt * RATE }; if act == JUMP { self.pose = (self.hop.max(0.0) * RATE).min(POSES as f32 - 1.0); }
        self.pose = self.pose.rem_euclid(POSES as f32); if beat || new { self.row = (act as usize * POSES + (self.pose as usize).min(POSES - 1)) as f32; }
        self.blend = if self.fresh { self.before = self.row; 1.0 } else if new { 0.0 } else { (self.blend + dt / 0.25).min(1.0) };
    }
    fn high(&self) -> f32 { if self.hop > 0.0 && self.hop < HOP { 4.9 * self.hop * (HOP - self.hop) } else { 0.0 } }
}

/// Somebody on foot who is no pilgrim. dir: the way they walk, or nothing.
#[derive(Clone, Copy)]
struct Folk { at: Vector2, y: f32, dir: Vector2, v: f32 }

pub struct Crowd { lay: Lay, lead: Lead, p: Vec<Person>, folk: Vec<Folk>, now: f64, t: f64, begun: bool, again: bool }
impl Crowd {
    pub fn new(seed: i64) -> Self { Self { lay: Lay { seed: mixed(seed as u64 ^ 0x6d75_6c74), shrines: vec![], near: vec![], solid: Solid { bits: vec![], any: false }, paths: Solid { bits: vec![], any: false }, sing: false, alarm: false }, lead: Lead::default(), p: vec![], folk: vec![], now: 0.0, t: 0.0, begun: false, again: false } }
    /// Who somebody is follows from the place of their shrine and not from its number. So the others stay who they are when one is built or withers.
    pub fn gather(&mut self, count: i64, seen: i64, shrines: &[Vector2]) {
        let old_at = std::mem::replace(&mut self.lay.shrines, shrines.iter().copied().filter(|p| p.is_finite()).collect()); let l = &self.lay.shrines; let n = l.len(); let all = if n == 0 { 0 } else { count.min(seen).clamp(0, 4096) as usize };
        self.lay.near = l.iter().map(|a| (0..n).filter(|&j| { let d = a.distance_to(l[j]); d > 1.0 && d <= VISIT }).collect()).collect();
        let name = |at: &[Vector2], s: usize| { let c = at[s]; let twin = at[..s].iter().filter(|q| **q == c).count(); mixed(self.lay.seed ^ mixed(((c.x * 4.0) as i32 as u32 as u64) << 32 | (c.y * 4.0) as i32 as u32 as u64) ^ twin as u64) };
        let mut old: FxHashMap<(u64, usize), Person> = std::mem::take(&mut self.p).into_iter().map(|p| ((name(&old_at, p.s), p.m), p)).collect(); let names: Vec<u64> = (0..n).map(|s| name(l, s)).collect();
        self.p = (0..all).map(|i| { let (s, m) = (i % n, i / n); let mut p = old.remove(&(names[s], m)).unwrap_or_else(Person::new); p.s = s; p.m = m; p.pair = mixed(names[s] ^ (m as u64 / 2 + 1)); p.own = mixed(names[s] ^ (m as u64 + 1) << 32); p.alone = m & 1 == 0 && i + n >= all; p.stale = true; p }).collect(); self.again = true;
    }
    pub fn solid(&mut self, tiles: &[i32]) { let s = Solid::of(tiles); if s.any == self.lay.solid.any && (!s.any || s.bits == self.lay.solid.bits) { return; } self.lay.solid = s; for p in &mut self.p { p.stale = true; } }
    pub fn paths(&mut self, tiles: &[i32]) { let s = Solid::of(tiles); if s.any == self.lay.paths.any && (!s.any || s.bits == self.lay.paths.bits) { return; } self.lay.paths = s; for p in &mut self.p { p.stale = true; } }
    /// Where whom they follow went before anybody here saw it, the last place first. After `follow`.
    pub fn trail(&mut self, way: &[Vector2]) { self.lead.told = way.iter().copied().filter(|p| p.is_finite()).take(KEPT).collect(); if let (Some(at), false) = (self.lead.at, self.lead.told.is_empty()) { let tail = self.lead.tail; self.lead.lay_out(at, tail); } }
    pub fn follow(&mut self, who: i64, from: &[i32]) {
        if who != self.lead.who { self.lead = Lead { who, ..Lead::default() }; for p in &mut self.p { p.lost = false; } }
        self.lead.from.clear(); for &i in from { if i >= 0 && !self.lead.from.contains(&(i as usize)) { self.lead.from.push(i as usize); } } self.again = true;
    }
    pub fn alarm(&mut self, on: bool) { if on && !self.lay.alarm { for p in &mut self.p { p.stale = true; } } self.lay.alarm = on; }
    pub fn sing(&mut self, on: bool) { self.lay.sing = on; }
    /// The last ones of those who walk along and have nothing in their hands go there with a basket.
    pub fn bring(&mut self, n: i64, to: Vector2) {
        if !to.is_finite() { return; } let mut l: Vec<usize> = (0..self.p.len()).filter(|&i| self.p[i].does == Does::Follows).collect(); l.sort_by_key(|&i| std::cmp::Reverse(self.p[i].slot)); for i in l.into_iter().take(n.max(0) as usize) { let p = &mut self.p[i]; p.does = Does::Brings(to); p.stuck = 0.0; }
    }
    pub fn step(&mut self, dt: f32, now: f64, leader: Vector3, yaw: f32, act: i64, people: &[Vector3], ground: &dyn Fn(f32, f32) -> f32) {
        let dt = if dt.is_finite() { dt.clamp(0.0, 1.0) } else { 0.0 }; if now.is_finite() { self.now = now.clamp(-1e9, 1e9); } let beat = (self.t * RATE as f64) as i64; self.t += dt as f64; let beat = (self.t * RATE as f64) as i64 != beat;
        if self.again {
            self.again = false; for p in &mut self.p { p.slot = None; } let n = self.lay.shrines.len(); let mut j = 0;
            for &s in &self.lead.from { if s < n { for i in (s..self.p.len()).step_by(n) { if j < MOST { self.p[i].slot = Some(j); j += 1; } } } }
        }
        let rows = self.p.iter().filter_map(|p| p.slot).max().map_or(0, |j| j / COLUMNS + 1); self.lead.track(self.t, dt, leader, yaw, act, rows);
        self.meet(people, dt); let first = !self.begun; if !self.p.is_empty() && (self.lead.who == 0 || !self.lead.rows.is_empty()) { self.begun = true; }
        for p in &mut self.p {
            let (act, yaw, l) = p.step(&self.lay, &self.lead, self.now, dt, first); p.yield_to(&self.folk, &self.lay, dt); let turn = wrap(yaw - p.yaw); p.yaw = if p.fresh { yaw } else { wrap(p.yaw + turn.clamp(-9.0 * dt, 9.0 * dt)) };
            let q = p.at + p.off; let y = ground(q.x, q.y); if y.is_finite() { p.y = y; } p.show(act, l, dt, beat); p.fresh = false;
        }
    }
    /// The way of somebody is how they moved since the last picture. Whoever stands is not walking anywhere.
    fn meet(&mut self, people: &[Vector3], dt: f32) {
        let old = std::mem::take(&mut self.folk); let same = old.len() == people.len();
        self.folk = people.iter().enumerate().map(|(i, p)| { let ok = p.is_finite(); let at = if ok { Vector2::new(p.x, p.z) } else { Vector2::new(1e9, 1e9) }; let o = if same { Some(old[i]) } else { None }; let d = o.map_or(Vector2::ZERO, |o| at - o.at); let l = d.length();
            let dir = if dt <= 0.0 { o.map_or(Vector2::ZERO, |o| o.dir) } else if l > 0.3 * dt && l < 3.0 { d / l } else { Vector2::ZERO }; let v = if dt <= 0.0 { o.map_or(0.0, |o| o.v) } else { (l / dt).min(20.0) }; Folk { at, y: if ok { p.y } else { 0.0 }, dir, v } }).collect();
    }
    pub fn count(&self) -> usize { self.p.len() }
    pub fn place(&self, i: usize) -> Vector3 { self.p.get(i).map_or(Vector3::ZERO, |p| { let q = p.at + p.off; Vector3::new(q.x, p.y + p.high(), q.y) }) }
    pub fn act_of(&self, i: usize) -> u8 { self.p.get(i).map_or(STAND, |p| p.act) }
    /// 20 numbers each: where they stand and look, not how tall they are; colour of the robe / 12, its shade, (1 a basket + 2 a lantern) / 4, how tall; the drawing before,
    /// the one now, how far from the one to the other, 0.
    pub fn picture(&self) -> Vec<f32> {
        let mut v = Vec::with_capacity(self.p.len() * 20);
        for p in &self.p {
            let (s, c) = p.yaw.sin_cos(); let q = p.at + p.off; let basket = matches!(p.does, Does::Brings(_)); let light = self.lay.sing && !self.lay.alarm && matches!(p.does, Does::Lives | Does::Returns);
            v.extend_from_slice(&[c, 0.0, s, q.x, 0.0, 1.0, 0.0, p.y + p.high(), -s, 0.0, c, q.y, (mixed(p.own ^ 1) % 12) as f32 / 12.0, 0.9 + 0.2 * rnd(p.own, 0, 13), basket as i32 as f32 * 0.25 + light as i32 as f32 * 0.5, 0.92 + 0.14 * rnd(p.own, 0, 14), p.before, p.row, p.blend, 0.0]);
        } v
    }
    /// The middle of the singers at the shrine nearest to the first of the people, and how many sing in all.
    pub fn choir(&self) -> Vector4 {
        let mut l = vec![(Vector3::ZERO, 0); self.lay.shrines.len()]; let mut all = 0; for (i, p) in self.p.iter().enumerate() { if p.act == SING { let e = &mut l[p.s]; e.0 += self.place(i); e.1 += 1; all += 1; } }
        let me = self.folk.first().map_or(Vector2::ZERO, |f| f.at); let near = l.iter().filter(|e| e.1 > 0).map(|e| e.0 / e.1 as f32).min_by(|a, b| Vector2::new(a.x, a.z).distance_squared_to(me).total_cmp(&Vector2::new(b.x, b.z).distance_squared_to(me))); near.map_or(Vector4::ZERO, |m| Vector4::new(m.x, m.y, m.z, all as f32))
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeCrowd { c: Crowd, land: Option<Gd<NativeTerrain>>, level: f32, paths: Vec<i32>, base: Base<RefCounted> }
#[godot_api]
impl IRefCounted for NativeCrowd { fn init(base: Base<RefCounted>) -> Self { Self { c: Crowd::new(0), land: None, level: f32::NEG_INFINITY, paths: vec![], base } } }
#[godot_api]
impl NativeCrowd {
    #[func] fn setup(&mut self, land: Gd<NativeTerrain>, seed: i64) { self.c = Crowd::new(seed); self.land = Some(land); }
    /// count: how many there are, ten at each of these places. seen: how many the player wants to see. A lower number thins out all shrines alike.
    #[func] fn gather(&mut self, count: i64, seen: i64, shrines: PackedVector2Array) { self.c.gather(count, seen, shrines.as_slice()); self.stay(); }
    /// How high the water stands. They wade through it, up to the breast at most, and nobody stays there.
    #[func] fn water(&mut self, level: f32) { self.level = level; self.stay(); }
    /// What nobody of them stands on: [x, y, size] in tiles for each building near a shrine.
    #[func] fn solid(&mut self, tiles: PackedInt32Array) { self.c.solid(tiles.as_slice()); }
    /// What they may cross and never stay on, streams and tracks, in the same way.
    #[func] fn paths(&mut self, tiles: PackedInt32Array) { self.paths = tiles.to_vec(); self.stay(); }
    /// Those, and all that lies under water where somebody could want to stay.
    fn stay(&mut self) {
        let mut l = self.paths.clone();
        if let Some(land) = self.land.as_ref().filter(|_| self.level.is_finite()) {
            let land = land.bind(); let wet = |x: i32, y: i32| land.height(x as f32 * 2.0, y as f32 * 2.0) < self.level; let mut seen = rustc_hash::FxHashSet::default();
            for p in &self.c.lay.shrines { let (a, b) = ((p.x * 0.5).floor() as i32, (p.y * 0.5).floor() as i32); if !seen.insert((a, b)) { continue; } for y in b - BANK..=b + BANK { for x in a - BANK..=a + BANK { if [(0, 0), (1, 0), (0, 1), (1, 1)].iter().any(|(i, j)| wet(x + i, y + j)) { l.extend([x, y, 1]); } } } }
        }
        self.c.paths(&l);
    }
    /// lead: the peer they walk behind, 0 nobody. from: whose tens come along, as places in the list of `gather`.
    #[func] fn follow(&mut self, lead: i64, from: PackedInt32Array) { self.c.follow(lead, from.as_slice()); }
    /// The `way` of the host's hello, for whoever joins in the middle. After `follow`.
    #[func] fn trail(&mut self, way: PackedVector2Array) { self.c.trail(way.as_slice()); }
    #[func] fn alarm(&mut self, on: bool) { self.c.alarm(on); }
    #[func] fn sing(&mut self, on: bool) { self.c.sing(on); }
    #[func] fn bring(&mut self, n: i64, to: Vector2) { self.c.bring(n, to); }
    /// now: the host's time in seconds. leader: where the one they follow is as you see them, act: what they do, one of the acts above. people: everybody on foot, you first.
    #[func] fn step(&mut self, dt: f32, now: f64, leader: Vector3, yaw: f32, act: i64, people: PackedVector3Array) { let land = self.land.as_ref().map(|l| l.bind()); self.c.step(dt, now, leader, yaw, act, people.as_slice(), &|x, z| land.as_ref().map_or(0.0, |l| l.height(x, z).max(self.level - WADE))); }
    /// For the buffer of a MultiMesh with colours and custom data, see `Crowd::picture`.
    #[func] fn picture(&self) -> PackedFloat32Array { PackedFloat32Array::from(self.c.picture()) }
    #[func] fn count(&self) -> i64 { self.c.count() as i64 }
    #[func] fn place(&self, i: i64) -> Vector3 { self.c.place(usize::try_from(i).unwrap_or(usize::MAX)) }
    #[func] fn act_of(&self, i: i64) -> i64 { self.c.act_of(usize::try_from(i).unwrap_or(usize::MAX)) as i64 }
    #[func] fn choir(&self) -> Vector4 { self.c.choir() }
}

#[cfg(test)]
mod tests {
    use super::*;
    const DT: f32 = 1.0 / 60.0;
    const NONE: Vector3 = Vector3::ZERO;
    const ACTS: usize = CARRY as usize + 1;
    fn flat(_: f32, _: f32) -> f32 { 0.0 }
    fn hilly(x: f32, z: f32) -> f32 { (x * 0.05).sin() * 3.0 + (z * 0.04).cos() * 2.0 }
    fn grid(n: usize, gap: f32) -> Vec<Vector2> { (0..n).map(|i| Vector2::new((i % 8) as f32 * gap, (i / 8) as f32 * gap)).collect() }
    fn xz(v: Vector3) -> Vector2 { Vector2::new(v.x, v.z) }
    fn v3(p: Vector2) -> Vector3 { Vector3::new(p.x, 0.0, p.y) }
    /// Steps of a sixtieth for so many seconds from `now` on, with somebody who stands there and does this. Gives back what time it is then.
    fn stay(c: &mut Crowd, now: f64, seconds: f32, at: Vector2, act: i64) -> f64 { let n = (seconds / DT).round() as i32; for k in 0..n { c.step(DT, now + (k as f64 + 1.0) * DT as f64, v3(at), 0.0, act, &[v3(at)], &flat); } now + n as f64 * DT as f64 }
    /// The same while they walk there.
    fn lead(c: &mut Crowd, now: f64, a: Vector2, b: Vector2, v: f32, act: i64) -> f64 {
        let n = (a.distance_to(b) / v / DT).ceil() as i32; let yaw = yaw_of(b - a); for k in 1..=n { let p = v3(a.lerp(b, k as f32 / n as f32)); c.step(DT, now + k as f64 * DT as f64, p, yaw, act, &[p], &flat); } now + n as f64 * DT as f64
    }
    /// Fifty who stand in their rows behind somebody at (0, 0) who looks to -y, as they do after a walk.
    fn behind() -> (Crowd, f64) {
        let mut c = Crowd::new(7); c.gather(50, 240, &grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 34.0)).collect::<Vec<_>>()); c.follow(1, &[0, 1, 2, 3, 4]);
        let t = lead(&mut c, 100.0, Vector2::new(0.0, 40.0), Vector2::ZERO, 1.8, 1); let t = stay(&mut c, t, 12.0, Vector2::ZERO, 0); (c, t)
    }
    fn row(c: &Crowd, i: usize) -> usize { c.p[i].slot.unwrap() / COLUMNS }
    fn still(c: &Crowd) -> usize { (0..c.count()).filter(|&i| !matches!(c.act_of(i), WALK | RUN)).count() }

    #[test] fn crowd_same() {
        let shrines = grid(12, 40.0); let mut all = [Crowd::new(3), Crowd::new(3)];
        for c in &mut all { c.gather(120, 240, &shrines); c.solid(&[10, 10, 3, 30, 1, 2]); c.follow(5, &[0, 1]); let mut t = 50.0; for k in 0..600 { t += DT as f64; let p = Vector3::new(k as f32 * 0.05, 0.0, 8.0); c.step(DT, t, p, -1.57, 1, &[p, Vector3::new(40.0, 0.0, 5.0)], &hilly); if k == 300 { c.bring(8, Vector2::new(0.0, 30.0)); } } }
        for i in 0..120 { assert!(all[0].place(i).distance_to(all[1].place(i)) < 0.001, "{i} is somewhere else"); assert_eq!(all[0].act_of(i), all[1].act_of(i)); }
        let (mut old, mut new) = (Crowd::new(3), Crowd::new(3)); for c in [&mut old, &mut new] { c.gather(120, 240, &shrines); c.solid(&[10, 10, 3, 30, 1, 2]); } let mut acts = [0; ACTS]; let mut worst = 0.0f32;
        for k in 1..=6000 { old.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &hilly); if k % 600 == 0 { let mut late = Crowd::new(3); late.gather(120, 240, &shrines); late.solid(&[10, 10, 3, 30, 1, 2]); late.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &hilly); for i in 0..120 { worst = worst.max(late.place(i).distance_to(old.place(i))); assert_eq!(late.act_of(i), old.act_of(i), "{i} at {k}"); acts[old.act_of(i) as usize] += 1; } } }
        new.step(0.1, 600.0, NONE, 0.0, 0, &[], &hilly); for i in 0..120 { worst = worst.max(new.place(i).distance_to(old.place(i))); } assert!(worst < 0.001, "who comes later sees them {worst} m away");
        println!("at their shrines: {acts:?}"); for a in [STAND, WALK, SIT, TALK] { assert!(acts[a as usize] > 60, "{acts:?}"); }
    }
    /// They never jump, whatever happens at once.
    #[test] fn crowd_smooth() {
        let shrines = grid(8, 30.0); let mut c = Crowd::new(1); c.gather(80, 240, &shrines); let mut last: FxHashMap<u64, Vector3> = FxHashMap::default(); let mut worst = 0.0f32; let mut at = Vector2::ZERO;
        for k in 0..12000 {
            match k { 1200 => c.follow(4, &[0, 1, 2]), 2400 => c.gather(90, 240, &grid(9, 30.0)), 3000 => c.bring(9, Vector2::new(60.0, -20.0)), 5400 => c.follow(0, &[]), 6600 => c.sing(true), 8400 => c.sing(false), 9600 => c.alarm(true), 10800 => c.alarm(false), _ => {} }
            at.x += if (1200..5400).contains(&k) { 0.04 } else { 0.0 }; c.step(DT, 300.0 + k as f64 * DT as f64, v3(at), -1.57, 1, &[v3(at)], &flat); let now: FxHashMap<u64, Vector3> = (0..c.count()).map(|i| (c.p[i].own, c.place(i))).collect(); assert_eq!(now.len(), c.count());
            for (who, b) in &now { if let Some(a) = last.get(who) { worst = worst.max(a.distance_to(*b) / DT); } } last = now;
        } println!("fastest: {worst} m/s"); assert!(worst < HASTE + 6.0, "somebody moves at {worst} m/s");
    }
    #[test] fn crowd_seen() {
        let shrines = grid(24, 30.0); let mut c = Crowd::new(1); c.gather(240, 60, &shrines); c.step(DT, 5.0, NONE, 0.0, 0, &[], &flat); assert_eq!(c.count(), 60);
        for s in 0..24 { let n = c.p.iter().filter(|p| p.s == s).count(); assert!((2..=3).contains(&n), "{n} at shrine {s}"); } assert_eq!(c.picture().len(), 1200);
        let was: Vec<_> = (0..60).map(|i| c.place(i)).collect(); c.gather(240, 240, &shrines); c.step(0.0, 5.0, NONE, 0.0, 0, &[], &flat); assert_eq!(c.count(), 240); for i in 0..48 { assert!(c.place(i).distance_to(was[i]) < 0.01, "more of them, and {i} is elsewhere"); }
        c.gather(240, 0, &shrines); assert_eq!(c.count(), 0); assert!(c.picture().is_empty());
    }
    #[test] fn crowd_wave() {
        let (mut c, t) = behind(); assert_eq!(still(&c), 50, "they do not come to rest"); let mut when = [f32::MAX; 10]; let mut latest = [0.0f32; 10]; let mut seen = [false; 50];
        for k in 0..150 { let u = (k + 1) as f32 * DT; c.step(DT, t + u as f64, NONE, 0.7, KNEEL as i64, &[NONE], &flat); for i in 0..50 { if !seen[i] && c.act_of(i) == KNEEL { seen[i] = true; let r = row(&c, i); when[r] = when[r].min(u); latest[r] = latest[r].max(u); } } }
        assert!(seen.iter().all(|s| *s), "somebody does not kneel"); println!("rows kneel after {when:?}"); assert!(latest[0] <= 0.15, "{}", latest[0]); assert!(when[9] >= 1.4 && latest[9] <= 1.6, "{} {}", when[9], latest[9]); for r in 1..10 { assert!(when[r] > latest[r - 1], "row {r} is too early"); }
        for i in 0..50 { assert!(wrap(c.p[i].yaw - 0.7).abs() < 0.02, "{i} looks elsewhere"); }
        let t = stay(&mut c, t + 2.5, 2.0, Vector2::ZERO, SIT as i64); assert!((0..50).all(|i| c.act_of(i) == STAND), "nobody can sit on a serpent that is not there");
        for a in [LIE, HANDS, SNEAK] { stay(&mut c, t, 2.0, Vector2::ZERO, a as i64); assert!((0..50).all(|i| c.act_of(i) == a), "act {a}"); }
        let mut hops = [0; 50]; let mut high = [0.0f32; 50]; for k in 0..180 { let a = if k < 20 { JUMP } else { STAND }; c.step(DT, t + k as f64 * DT as f64, NONE, 0.0, a as i64, &[NONE], &flat); for i in 0..50 { high[i] = high[i].max(c.place(i).y); hops[i] += (c.act_of(i) == JUMP) as i32; } } assert!(high.iter().all(|h| (0.3..0.7).contains(h)) && hops.iter().all(|h| *h > 0 && *h < 60), "{high:?} {hops:?}");
    }
    #[test] fn crowd_walls() {
        let shrines = grid(40, 26.0); let mut tiles = vec![]; for (i, p) in shrines.iter().enumerate() { let (x, y) = ((p.x / 2.0) as i32, (p.y / 2.0) as i32); tiles.extend([x - 1, y - 1, 2]); for k in 0..6 { let a = rnd(i as u64, k, 1) * TAU; let r = 3.0 + 4.0 * rnd(i as u64, k, 2); tiles.extend([x + (a.cos() * r) as i32, y + (a.sin() * r) as i32, 1 + (k % 3) as i32]); } }
        let mut c = Crowd::new(9); c.gather(400, 400, &shrines); c.solid(&tiles); let (mut rest, mut walk, mut inside, mut ran) = (0, 0, 0, 0);
        for k in 0..6000 { c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); for i in 0..400 { let on = c.lay.solid.on(xz(c.place(i))); if matches!(c.act_of(i), WALK | RUN) { ran += (c.act_of(i) == RUN) as i32; walk += 1; inside += on as i32; } else { rest += 1; assert!(!on, "{i} stands in a building at {k}"); } } }
        println!("{rest} at rest, of {walk} on their way {inside} in a building and {ran} at a run"); assert!((inside as f32) < 0.06 * walk as f32 && (ran as f32) < 0.01 * walk as f32);
        c.sing(true); for k in 6000..7200 { c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); } for i in 0..400 { assert_eq!(c.act_of(i), SING); let p = xz(c.place(i)); let d = p.distance_to(shrines[c.p[i].s]); assert!(!c.lay.solid.on(p) && d > 3.5 && d < 17.0, "{i} sings {d} m away"); }
    }
    /// Whoever they follow walks round a corner, and they do not cut it through the house.
    #[test] fn crowd_corner() {
        let mut c = Crowd::new(4); c.gather(50, 240, &grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 60.0)).collect::<Vec<_>>()); c.solid(&[2, 2, 8]); c.follow(1, &[0, 1, 2, 3, 4]); let mut t = 10.0; let mut inside = 0; let mut all = 0;
        let way = [(0.0, 60.0), (0.0, 0.0), (24.0, 0.0), (24.0, 30.0)].map(|(x, y)| Vector2::new(x, y)); for w in way.windows(2) { let n = (w[0].distance_to(w[1]) / 2.0 / DT) as i32; for k in 0..n { t += DT as f64; let p = v3(w[0].lerp(w[1], k as f32 / n as f32)); c.step(DT, t, p, 0.0, 1, &[p], &flat); for i in 0..50 { all += 1; inside += c.lay.solid.on(xz(c.place(i))) as i32; } } }
        stay(&mut c, t, 12.0, way[3], 0); println!("{inside} of {all} in a building"); assert!((inside as f32) < 0.01 * all as f32); assert_eq!(still(&c), 50); for i in 0..50 { assert!(xz(c.place(i)).distance_to(way[3]) < 14.5 && !c.lay.solid.on(xz(c.place(i)))); }
    }
    #[test] fn crowd_way() {
        let (mut c, t) = behind(); let home: Vec<_> = (0..50).map(|i| xz(c.place(i))).collect(); let mut nearest = f32::MAX; let mut most = 0.0f32;
        for (x0, x1, z0, z1) in [(0.3, 0.3, -4.0, 18.0), (-8.0, 8.0, 6.0, 8.0), (1.0, -1.0, 18.0, -4.0)] {
            let (a, b) = (Vector2::new(x0, z0), Vector2::new(x1, z1)); let n = (a.distance_to(b) / 3.0 / DT) as i32; for k in 0..=n { let p = v3(a.lerp(b, k as f32 / n as f32)); c.step(DT, t, NONE, 0.0, 0, &[NONE, p], &flat); for i in 0..50 { let q = xz(c.place(i)); nearest = nearest.min(q.distance_to(xz(p))); most = most.max(q.distance_to(home[i])); } }
            for _ in 0..120 { c.step(DT, t, NONE, 0.0, 0, &[NONE, Vector3::new(60.0, 0.0, 0.0)], &flat); } for i in 0..50 { assert!(xz(c.place(i)).distance_to(home[i]) < 0.1, "{i} does not come back"); }
        } println!("nearest {nearest} m, furthest aside {most} m"); assert!(nearest >= 0.35, "somebody is in the way: {nearest}"); assert!(most <= 0.9 + 1e-3, "{most}");
    }
    #[test] fn crowd_bring() {
        let (mut c, t) = behind(); let home: Vec<_> = (0..50).map(|i| xz(c.place(i))).collect(); let to = Vector2::new(20.0, 6.0); c.bring(20, to); let mut t = stay(&mut c, t, 1.0, Vector2::ZERO, 0);
        let away = |c: &Crowd| (0..50).filter(|&i| matches!(c.p[i].does, Does::Brings(_))).collect::<Vec<_>>(); let gone = away(&c); assert_eq!(gone.len(), 20); assert!(gone.iter().all(|&i| row(&c, i) >= 6 && c.act_of(i) == CARRY), "the last ones go"); let v = c.picture(); for i in 0..50 { assert_eq!(v[i * 20 + 14], if gone.contains(&i) { 0.25 } else { 0.0 }); }
        c.bring(20, to); assert_eq!(away(&c).len(), 40, "others go, not the same again"); assert_eq!(c.p.iter().filter(|p| p.does == Does::Follows).count(), 10); c.bring(20, to); assert_eq!(away(&c).len(), 50);
        let mut near = [f32::MAX; 50]; for _ in 0..3600 { t += DT as f64; c.step(DT, t, NONE, 0.0, 0, &[NONE], &flat); for i in 0..50 { near[i] = near[i].min(xz(c.place(i)).distance_to(to)); } } assert!(near.iter().all(|d| *d < 1.1), "{near:?}"); for i in 0..50 { assert!(xz(c.place(i)).distance_to(home[i]) < 0.1, "{i} is not back in its row"); assert_eq!(c.act_of(i), STAND); }
    }
    #[test] fn crowd_alarm() {
        let (mut c, t) = behind(); c.follow(0, &[]); c.alarm(true); let mut fast = 0; let mut t = t; let mut last: Vec<_> = (0..50).map(|i| c.place(i)).collect();
        for _ in 0..1200 { t += DT as f64; c.step(DT, t, NONE, 0.0, 0, &[], &flat); for i in 0..50 { let p = c.place(i); fast += (c.act_of(i) == RUN) as i32; assert!(p.distance_to(last[i]) < 5.6 * DT); last[i] = p; } } assert!(fast > 5000, "they run: {fast}");
        for p in &last { assert!(c.lay.shrines.iter().any(|s| s.distance_to(xz(*p)) < 4.5), "somebody is out there"); } let calm = stay(&mut { c.alarm(false); c }, t, 1.0, Vector2::ZERO, 0); assert!(calm > t);
    }
    /// Somebody who joins in the middle finds them in their rows, and whoever is left far behind goes home.
    #[test] fn crowd_late() {
        let shrines = grid(3, 20.0); let mut c = Crowd::new(2); c.gather(30, 240, &shrines); c.follow(3, &[1, 2]); let at = Vector2::new(300.0, 80.0); stay(&mut c, 400.0, 3.0, at, 0); assert_eq!(c.p.iter().filter(|p| p.slot.is_some()).count(), 20);
        for (i, p) in c.p.iter().enumerate() { let d = xz(c.place(i)).distance_to(at); if p.slot.is_some() { assert!(d > 1.5 && d < 7.5, "{i} is {d} m away"); } else { assert!(d > 200.0); } }
        let gone = at + Vector2::new(240.0, 0.0); stay(&mut c, 403.0, 1.0, gone, 0); assert!(c.p.iter().all(|p| p.does != Does::Follows), "nobody runs after them for ever"); c.follow(0, &[]); c.follow(3, &[1]); assert!(c.p.iter().all(|p| !p.lost));
    }
    #[test] fn crowd_finite() {
        let ok = |c: &Crowd| c.picture().iter().all(|v| v.is_finite()) && c.choir().is_finite() && (0..c.count()).all(|i| c.place(i).is_finite()); let nan = Vector3::new(f32::NAN, 0.0, f32::INFINITY); let bad = |_: f32, _: f32| f32::NAN;
        let mut c = Crowd::new(0); c.step(0.0, 0.0, nan, f32::NAN, -7, &[nan], &flat); assert!(ok(&c) && c.count() == 0); c.gather(240, 240, &[]); c.follow(1, &[0, 5, -1]); c.bring(9, Vector2::ZERO); c.step(1.0, f64::NAN, nan, 0.0, 99, &[nan], &flat); assert!(ok(&c)); assert_eq!(c.place(77), Vector3::ZERO);
        c.gather(-5, 240, &grid(3, 10.0)); assert_eq!(c.count(), 0); c.gather(30, 240, &[Vector2::ZERO, Vector2::ZERO, Vector2::new(f32::NAN, 1.0)]); c.solid(&[0, 0, i32::MAX, i32::MIN, i32::MAX, -4, 3]); c.follow(1, &[0, 0, 1, 900]); c.bring(-3, Vector2::new(f32::NAN, 0.0)); c.bring(i64::MAX, Vector2::new(5.0, 5.0));
        for (k, dt) in [0.0f32, 1.0, 0.016, f32::NAN, -1.0, 1e9, 0.0].into_iter().cycle().take(200).enumerate() { let p = if k % 3 == 0 { nan } else { Vector3::new(k as f32, 0.0, 0.0) }; if k == 90 { c.sing(true); } if k == 130 { c.alarm(true); } c.step(dt, [k as f64, f64::INFINITY, -1e30, 1e30][k % 4], p, if k % 5 == 0 { f32::NAN } else { 1.0 }, k as i64 % 14 - 1, &[p, nan], if k % 7 == 0 { &bad } else { &flat }); assert!(ok(&c), "step {k}"); }
    }
    #[test] fn crowd_choir() {
        let mut c = Crowd::new(6); let shrines = grid(2, 60.0); c.gather(20, 240, &shrines); assert_eq!(c.choir().w, 0.0); c.sing(true); let t = stay(&mut c, 0.0, 60.0, Vector2::new(50.0, 0.0), 0); let v = c.choir(); assert_eq!(v.w, 20.0); assert!(Vector2::new(v.x, v.z).distance_to(shrines[1]) < 8.0, "{v}");
        for i in 0..20 { let (p, s) = (xz(c.place(i)), shrines[c.p[i].s]); let d = p.distance_to(s); assert!((4.9..8.1).contains(&d) && p.y >= s.y); assert!(ahead(c.p[i].yaw).dot((s - p) / d) > 0.99); assert_eq!(c.picture()[i * 20 + 14], 0.5); } assert!(t > 59.0);
    }
    /// Seen by somebody who joins during the alarm, or wants to see more of them then, they are spread over all shrines as well.
    #[test] fn crowd_alarm_late() {
        let shrines = grid(8, 45.0).iter().map(|p| *p + Vector2::new(-60.0, 30.0)).collect::<Vec<_>>(); let at = |c: &Crowd| -> Vec<usize> { shrines.iter().map(|s| (0..c.count()).filter(|&i| xz(c.place(i)).distance_to(*s) < 4.5).count()).collect() };
        let mut c = Crowd::new(5); c.gather(80, 240, &shrines); c.alarm(true); stay(&mut c, 100.0, 1.0, Vector2::ZERO, 0); assert_eq!(at(&c), [10; 8]);
        let mut c = Crowd::new(5); c.gather(80, 16, &shrines); stay(&mut c, 100.0, 1.0, Vector2::ZERO, 0); c.alarm(true); let t = stay(&mut c, 101.0, 1.0, Vector2::ZERO, 0); c.gather(80, 240, &shrines); stay(&mut c, t, 25.0, Vector2::ZERO, 0); let n = at(&c); assert!(n.iter().sum::<usize>() == 80 && n.iter().all(|n| (7..=13).contains(n)), "{n:?}");
    }
    /// A pilgrim runs at 8.2 m/s. They keep up, and stand in their rows afterwards.
    #[test] fn crowd_runs() {
        let (mut c, t) = behind(); let far = Vector2::new(492.0, 0.0); let mut t = lead(&mut c, t, Vector2::ZERO, far, 8.2, 2); let worst = (0..50).map(|i| xz(c.place(i)).distance_to(far)).fold(0.0f32, f32::max); println!("running, the last is {worst} m behind"); assert!(worst < 20.0);
        t = stay(&mut c, t, 12.0, far, KNEEL as i64); assert!((0..50).all(|i| c.act_of(i) == KNEEL && xz(c.place(i)).distance_to(far) < 14.5), "all of them are there");
        // Set down somewhere else they lose whom they followed, and find them again when they come back.
        let gone = far + Vector2::new(0.0, 70.0); t = stay(&mut c, t, 3.0, gone, 0); assert!(c.p.iter().all(|p| p.does != Does::Follows)); t = lead(&mut c, t, gone, far + Vector2::new(-20.0, 0.0), 4.6, 1); stay(&mut c, t, 30.0, far + Vector2::new(-20.0, 0.0), KNEEL as i64); let n = (0..50).filter(|&i| c.act_of(i) == KNEEL).count(); assert_eq!(n, 50);
        let v = c.p.iter().map(|p| p.vel.length()).fold(0.0f32, f32::max); assert!(v.is_finite());
    }
    /// A row that falls on a building does not stand in one point.
    #[test] fn crowd_apart() {
        let (mut c, t) = behind(); c.solid(&[-6, -4, 12]); stay(&mut c, t, 8.0, Vector2::ZERO, 0); let mut near = f32::MAX; for i in 0..50 { for j in 0..i { near = near.min(xz(c.place(i)).distance_to(xz(c.place(j)))); } } println!("nearest two: {near} m"); assert!(near > 0.1);
    }
    /// Whoever joins while they stand round a corner sees them there too, once told of the way.
    #[test] fn crowd_trail() {
        let shrines: Vec<_> = grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 34.0)).collect(); let (a, b) = (Vector2::new(0.0, 0.0), Vector2::new(6.0, 0.0)); let mut c = Crowd::new(7); c.gather(50, 240, &shrines); c.follow(1, &[0, 1, 2, 3, 4]);
        let t = lead(&mut c, 100.0, Vector2::new(0.0, 40.0), a, 1.8, 1); let t = lead(&mut c, t, a, b, 1.8, 1); let turned = |c: &mut Crowd, t: f64| { for k in 0..720 { c.step(DT, t + k as f64 * DT as f64, v3(b), 2.4, 0, &[v3(b)], &flat); } }; turned(&mut c, t);
        let way: Vec<_> = (0..40).map(|k| { let d = k as f32 * 0.7; if d < 6.0 { b - Vector2::new(d, 0.0) } else { Vector2::new(0.0, d - 6.0) } }).collect(); let mut late = Crowd::new(7); late.gather(50, 240, &shrines); late.follow(1, &[0, 1, 2, 3, 4]); late.trail(&way); turned(&mut late, t);
        let worst = (0..50).map(|i| c.place(i).distance_to(late.place(i))).fold(0.0f32, f32::max); println!("two machines: {worst} m apart"); assert!(worst < 0.7, "{worst}"); late.trail(&[Vector2::new(f32::NAN, 0.0)]); late.trail(&[]); turned(&mut late, t); assert!(late.picture().iter().all(|v| v.is_finite()));
    }
    /// Whoever only now is seen, or came before the machine knew where the leader is, is in the row at once.
    #[test] fn crowd_appears() {
        let shrines = grid(5, 9.0); let far = Vector2::new(200.0, 40.0); let nan = Vector3::new(f32::NAN, 0.0, 0.0); let rows = |c: &Crowd| (0..50).filter(|&i| xz(c.place(i)).distance_to(far) < 15.0).count();
        let mut c = Crowd::new(5); c.gather(50, 240, &shrines); c.follow(1, &[0, 1, 2, 3, 4]); for _ in 0..5 { c.step(DT, 100.0, nan, 0.0, 0, &[], &flat); } let t = stay(&mut c, 100.0, 0.5, far, 0); assert_eq!(rows(&c), 50);
        let mut c = Crowd::new(5); c.gather(50, 10, &shrines); c.follow(1, &[0, 1, 2, 3, 4]); stay(&mut c, t, 1.0, far, 0); c.gather(50, 240, &shrines); stay(&mut c, t + 1.0, 0.5, far, 0); assert_eq!(rows(&c), 50);
    }
    /// Somebody who runs does not go through anybody either.
    #[test] fn crowd_way_fast() {
        for v in [4.6, 8.2, 11.0] { let (mut c, t) = behind(); let mut nearest = f32::MAX; for (x0, x1, z0, z1) in [(0.3, 0.3, -8.0, 22.0), (-14.0, 14.0, 6.0, 8.0), (1.0, -1.0, 24.0, -10.0)] {
            let (a, b) = (Vector2::new(x0, z0), Vector2::new(x1, z1)); let n = (a.distance_to(b) / v / DT) as i32; for k in 0..=n { let p = v3(a.lerp(b, k as f32 / n as f32)); c.step(DT, t, NONE, 0.0, 0, &[NONE, p], &flat); for i in 0..50 { nearest = nearest.min(xz(c.place(i)).distance_to(xz(p))); } } for _ in 0..120 { c.step(DT, t, NONE, 0.0, 0, &[NONE, Vector3::new(60.0, 0.0, 0.0)], &flat); } }
            println!("at {v} m/s: nearest {nearest} m"); assert!(nearest >= 0.35, "{nearest} m at {v}"); }
    }
    /// At the pace between walking and running they do not change their mind all the time.
    #[test] fn crowd_pace() {
        for v in [3.3, 3.4, 3.5, 3.6] { let (mut c, t) = behind(); let t = lead(&mut c, t, Vector2::ZERO, Vector2::new(0.0, -30.0), v, 1); let mut was: Vec<_> = (0..50).map(|i| c.act_of(i)).collect(); let mut n = 0; for k in 0..300 { let p = Vector3::new(0.0, 0.0, -30.0 - (k + 1) as f32 * v * DT); c.step(DT, t + k as f64 * DT as f64, p, 0.0, 1, &[p], &flat); for i in 0..50 { let a = c.act_of(i); n += (a != was[i]) as i32; was[i] = a; } } println!("{v} m/s: {n} changes"); assert!(n <= 50, "{n} changes in 5 s at {v} m/s"); }
    }
    /// They cross streams and tracks and stay on none.
    #[test] fn crowd_paths() {
        let shrines = grid(24, 30.0); let mut tiles = vec![]; for (i, p) in shrines.iter().enumerate() { let (x, y) = ((p.x / 2.0) as i32, (p.y / 2.0) as i32); for k in -8..9 { tiles.extend([x + k, y + 3, 1]); tiles.extend([x - 3 - (i % 3) as i32, y + k, 1]); } }
        let mut c = Crowd::new(9); c.gather(240, 240, &shrines); c.paths(&tiles); c.solid(&[0, 0, 1]); let all = Solid::of(&tiles); let mut over = 0; let mut walks = 0;
        for k in 0..6000 { c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); for i in 0..240 { let on = all.on(xz(c.place(i))); if matches!(c.act_of(i), WALK | RUN) { walks += 1; over += on as i32; } else { assert!(!on, "{i} stays on a stream at {k}"); } } } assert!(over > walks / 50, "{over} of {walks}: nobody crosses one");
        for alarm in [false, true] { c.sing(!alarm); c.alarm(alarm); for k in 6000..7200 { c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); } for i in 0..240 { assert!(!all.on(xz(c.place(i))), "{i}, alarm {alarm}"); } }
        c.paths(&[]); c.sing(false); c.alarm(false); let mut free = Crowd::new(9); free.gather(240, 240, &shrines); free.solid(&[0, 0, 1]); for k in 7200..8400 { c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); free.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat); } for i in 0..240 { assert!(c.place(i).distance_to(free.place(i)) < 0.001, "taken away again"); }
    }
    /// 240 of them, on a machine that may have other things to do: measured against plain sums made at the same moment.
    #[test] fn crowd_speed() {
        let shrines = grid(24, 30.0); let from: Vec<i32> = (0..5).collect(); let plain = || { let t = std::time::Instant::now(); let mut x = 0.3f32; for k in 0..20000 { x = (x + k as f32 * 0.1).sin() * 1.3 + 0.2; } std::hint::black_box(x); t.elapsed().as_secs_f64() * 1000.0 };
        for follows in [false, true] {
            let mut c = Crowd::new(3); c.gather(240, 240, &shrines); c.solid(&[2, 2, 3, 20, 20, 4]); if follows { c.follow(1, &from); } let (mut own, mut share) = (vec![], vec![]);
            for k in 0..1000 { let p = Vector3::new(k as f32 * 0.05, 0.0, 8.0); let t = std::time::Instant::now(); c.step(DT, 100.0 + k as f64 * DT as f64, p, -1.57, 1, &[p; 8], &hilly); std::hint::black_box(c.picture()); let ms = t.elapsed().as_secs_f64() * 1000.0; own.push(ms); share.push(ms / plain()); }
            own.sort_by(f64::total_cmp); share.sort_by(f64::total_cmp); println!("240, {}: {:.4} ms in the middle, {:.4} ms at worst, {:.2} of the yardstick", if follows { "50 follow" } else { "idle" }, own[500], own[999], share[500]); assert!(share[500] < LIMIT, "{} of the yardstick", share[500]); assert!(own[500] < 5.0, "{} ms", own[500]);
        }
    }
    const LIMIT: f64 = 1.5;
}
