//! The pilgrims. Every machine reckons for itself where each of them is and what they do there, from the few things the host sends, see the part
//! `multitude`: so nothing is sent per person, and whoever joins in the middle sees nearly the same.
//!  * At their shrine they need no memory: a life is cut into turns, and place and act follow from the seed, the shrine and what time it is (`Lay::life`).
//!  * Behind somebody they walk in rows on the way that one took, and copy what they do, the first row at once and the last a moment later (`Lead`).
//!  * They never block anybody: whoever comes near makes them step aside, and there is nothing to bump into.
//!  * They are drawn with three bodies, the plainer the further off, see `Crowd::show`.
//!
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
/// Signs that somebody makes and they copy. Each clip is the whole of it, from the first drawing to the last, where they stay.
pub const WAVE: u8 = 12;
#[allow(dead_code)]
pub const NOD: u8 = 13;
#[allow(dead_code)]
pub const BOW: u8 = 14;
#[allow(dead_code)]
pub const CHEER: u8 = 15;
pub const CALL: u8 = 16;
fn once(act: u8) -> bool {
    act == JUMP || (WAVE..=CALL).contains(&act)
}
/// Drawings of a clip, and how many are shown in a second.
pub const POSES: usize = 24;
pub const RATE: f32 = 12.0;
/// How far a clip of 24 drawings carries whoever walks, runs or sneaks. Measured in the bake, see `test_crowd_clips` in tests/rules/multitude.gd.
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
const APART: f32 = 0.62; // two of them on their way keep so far from each other
const WADE: f32 = 1.0; // metres of water nobody goes deeper into
const RISING: f32 = 1.0; // metres below a shrine at which the flood makes them leave it
const UP: [f32; 3] = [20.0, 40.0, 60.0]; // metres round it in which they look for higher ground
const BESIDE: f32 = 30.0; // metres from the middle of the ark to where they stand
const CALLED: f32 = 160.0; // metres from which they come to it with the first drop
const DEEP: f32 = 0.3; // whoever stands so deep in the flood is seen no more
const FADE: f32 = 0.6; // seconds in which somebody comes or goes
/// Bodies: the full one, the plain one from some metres on, and the one that only casts shadows. And for how many of each there is room, no fewer than are ever seen.
const LEVELS: usize = 3;
const ROOM: [usize; LEVELS] = [128, 384, 384];
const BANK: i32 = 9; // tiles round a shrine in which somebody may want to stay

fn mixed(mut x: u64) -> u64 {
    x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
    x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
    x ^ (x >> 31)
}
/// 0 to 1, always the same for the same three.
fn rnd(who: u64, k: i64, what: u64) -> f32 {
    (mixed(who ^ (k as u64).wrapping_mul(0x9e37_79b9_7f4a_7c15) ^ what.wrapping_mul(0xd6e8_feb8_6659_fd93)) >> 40)
        as f32
        / 16_777_216.0
}
fn wrap(a: f32) -> f32 {
    (a + PI).rem_euclid(TAU) - PI
}
fn ahead(yaw: f32) -> Vector2 {
    Vector2::new(-yaw.sin(), -yaw.cos())
}
fn yaw_of(v: Vector2) -> f32 {
    (-v.x).atan2(-v.y)
}
fn ring(c: Vector2, a: f32, r: f32) -> Vector2 {
    c + Vector2::new(a.cos(), a.sin()) * r
}

/// Tiles somebody stands beside and not on.
struct Solid {
    bits: Vec<u64>,
    any: bool,
}
impl Solid {
    const W: i32 = 1024;
    fn of(tiles: &[i32]) -> Self {
        let mut s = Self { bits: vec![0; (Self::W * Self::W / 64) as usize], any: false };
        for t in tiles.as_chunks::<3>().0 {
            let n = t[2].clamp(0, 16);
            for y in 0..n {
                for x in 0..n {
                    if let Some((i, b)) = Self::bit(t[0].saturating_add(x), t[1].saturating_add(y)) {
                        s.bits[i] |= b;
                        s.any = true;
                    }
                }
            }
        }
        s
    }
    fn bit(x: i32, y: i32) -> Option<(usize, u64)> {
        let h = Self::W / 2;
        if x < -h || y < -h || x >= h || y >= h {
            return None;
        }
        let k = ((y + h) * Self::W + x + h) as usize;
        Some((k / 64, 1 << (k % 64)))
    }
    fn on(&self, p: Vector2) -> bool {
        self.any
            && Self::bit((p.x * 0.5).floor() as i32, (p.y * 0.5).floor() as i32)
                .is_some_and(|(i, b)| self.bits[i] & b != 0)
    }
}

/// A turn at the shrine: the way there round what stands in it, with how far each point is on it, when they set out, how long they walk, what they do once
/// there, and until when that is so.
#[derive(Default)]
struct Life {
    way: Vec<(Vector2, f32)>,
    t0: f64,
    walk: f32,
    until: f64,
    act: u8,
    yaw: f32,
}
impl Life {
    /// Where that is at this moment: place, act and heading.
    fn at(&self, now: f64) -> (Vector2, u8, f32) {
        let end = self.way[self.way.len() - 1];
        let x = (now - self.t0) as f32;
        if x >= self.walk {
            return (end.0, self.act, self.yaw);
        }
        let (p, yaw) = along(&self.way, x / self.walk * end.1);
        (p, WALK, yaw)
    }
}
/// So many metres on that way, and which way it goes there.
fn along(way: &[(Vector2, f32)], x: f32) -> (Vector2, f32) {
    let k = way.partition_point(|p| p.1 <= x).clamp(1, way.len() - 1);
    let (a, b) = (way[k - 1], way[k]);
    (
        a.0.lerp(b.0, ((x - a.1) / (b.1 - a.1).max(1e-6)).clamp(0.0, 1.0)),
        (b.0 - a.0).try_normalized().map_or(0.0, yaw_of),
    )
}

/// What everybody knows: the shrines and what stands around them. In the flood also when the rain began, by their clock, and for each shrine where its people go to and how
/// many seconds after that, one place after the other, and how high the water is when they leave. low: how low the lowest corner of each tile round it lies.
struct Lay {
    seed: u64,
    shrines: Vec<Vector2>,
    near: Vec<Vec<usize>>,
    solid: Solid,
    paths: Solid,
    sing: bool,
    alarm: bool,
    dark: bool,
    flood: f32,
    rain: f64,
    high: Vec<Vec<(Vector2, f64)>>,
    dry: Vec<f32>,
    low: Vec<Vec<f32>>,
}
impl Lay {
    /// Can somebody stay there? Streams and tracks they only cross.
    fn stays(&self, p: Vector2) -> bool {
        !self.solid.on(p) && !self.paths.on(p)
    }
    /// The first of eight places that is free, or else the nearest free one round the shrine, from its front on.
    fn free(&self, c: Vector2, from: f32, draw: impl Fn(u64) -> Vector2, fits: impl Fn(Vector2) -> bool) -> Vector2 {
        for n in 0..8 {
            let p = draw(n);
            if fits(p) {
                return p;
            }
        }
        for r in 0..14 {
            for a in 0..16 {
                let p = ring(c, PI * 0.5 + a as f32 * TAU / 16.0, from + r as f32 * 0.8);
                if fits(p) {
                    return p;
                }
            }
        }
        ring(c, PI * 0.5, from + 0.8)
    }
    /// Where the two of a pair are during turn k at shrine s. Those who talk stand before each other. In the rain nobody goes where the water will be soon. That hangs on when
    /// the turn begins, so nobody ever was elsewhere than the others saw them.
    fn spots(&self, pair: u64, s: usize, k: i64, talk: bool) -> [Vector2; 2] {
        let c = self.shrines[s];
        let rains = Self::edge(pair, k) >= self.rain;
        let ok = |p: Vector2| self.stays(p) && (!rains || self.above(s, p));
        let at =
            |n: u64, i: u64| ring(c, rnd(pair, k, 100 + n * 4 + i) * TAU, 3.5 + 10.5 * rnd(pair, k, 200 + n * 4 + i));
        if !talk {
            return [0, 1].map(|i| self.free(c, 3.6, |n| at(n, i), ok));
        }
        let to = |p: Vector2, n: u64| ring(p, rnd(pair, k, 300 + n) * TAU, 1.1);
        let round = |p: Vector2| (0..8).map(|n| to(p, n)).find(|&q| ok(q));
        let a = self.free(c, 3.6, |n| at(n, 0), |p| ok(p) && round(p).is_some());
        [a, round(a).unwrap_or(a)]
    }
    fn edge(pair: u64, k: i64) -> f64 {
        (k as f64 + rnd(pair, 0, 1) as f64) * TURN + 18.0 * (rnd(pair, k, 2) as f64 - 0.5)
    }
    /// Two and two they have the same turns, or nobody would ever talk to anybody. A visit may take longer than its turn, and then the next ones wait. So
    /// where somebody is hangs on what was before: from the last time on when they were at home for certain, all of it is gone through again.
    fn life(&self, p: &Person, now: f64) -> Life {
        let pair = p.pair;
        let visits = |k: i64| !self.near[p.s].is_empty() && rnd(pair, k, 3) >= 0.85;
        let talks = |k: i64| rnd(pair, k, 3) < 0.25 && !p.alone;
        let mut k = (now / TURN).floor() as i64 - 2;
        while Self::edge(pair, k + 1) <= now {
            k += 1;
        }
        let mut n = k;
        if !self.near[p.s].is_empty() {
            let mut run = 0;
            for _ in 0..1000 {
                n -= 1;
                run = if visits(n) { 0 } else { run + 1 };
                if run == STREAK {
                    break;
                }
            }
            n += STREAK;
        }
        let mut at = self.spots(pair, p.s, n - 1, talks(n - 1));
        let mut away = false;
        let i = p.m & 1;
        loop {
            let other = if visits(n) && !away {
                let l = &self.near[p.s];
                Some(l[((rnd(pair, n, 4) * l.len() as f32) as usize).min(l.len() - 1)])
                    .filter(|&s| self.up(s, Self::edge(pair, n) + 3.0 * TURN) == 0)
            } else {
                None
            };
            let go = other.is_some();
            let talk = talks(n);
            away = go;
            let s = other.unwrap_or(p.s);
            let to = self.spots(pair, s, n, talk);
            let t0 = Self::edge(pair, n);
            let there = t0 + (at[0].distance_to(to[0]).max(at[1].distance_to(to[1])) / PACE) as f64;
            let mut last = n;
            while Self::edge(pair, last + 1) < there {
                last += 1;
            }
            if last < k {
                at = to;
                n = last + 1;
                continue;
            }
            let look = |at: Vector2| at.try_normalized().map_or(0.0, yaw_of);
            let own = rnd(p.own, n, 5);
            let (act, yaw) = if talk {
                (TALK, look(to[1 - i] - to[i]))
            } else {
                (
                    if go || rnd(p.own, n, 6) < 0.35 / 0.60 { STAND } else { SIT },
                    look(self.shrines[s] - to[i]) + (own - 0.5) * 2.4,
                )
            };
            return Life {
                way: self.round(at[i], to[i]),
                t0,
                walk: at[i].distance_to(to[i]) / PACE,
                until: Self::edge(pair, last + 1),
                act,
                yaw,
            };
        }
    }
    /// The way between two places, a point a metre: aside on the shorter side of whatever stands there, and in good time before it. It takes as long as the
    /// straight one would, or nobody could tell when a turn begins without going round everything in all the ones before.
    fn round(&self, a: Vector2, b: Vector2) -> Vec<(Vector2, f32)> {
        let d = b - a;
        let l = d.length();
        if l < 1.0 || !self.solid.any {
            return vec![(a, 0.0), (b, l)];
        }
        let n = l.ceil() as usize;
        let dir = d / l;
        let r = Vector2::new(-dir.y, dir.x);
        let on = |k: usize| a + d * (k as f32 / n as f32);
        let at = |k: usize, o: f32| self.solid.on(on(k) + r * o);
        let mut v = vec![0.0f32; n + 1];
        let mut k = 1;
        let mut old = (0, 0.0f32);
        while k < n {
            if !at(k, 0.0) {
                k += 1;
                continue;
            }
            let first = k;
            while k < n && at(k, 0.0) {
                k += 1;
            }
            let need = |sign: f32| -> Vec<f32> {
                (first..k)
                    .map(|j| {
                        (1..=24).map(|o| o as f32 * 0.5 * sign).find(|&o| !at(j, o)).unwrap_or(99.0 * sign) + 0.4 * sign
                    })
                    .collect()
            };
            let most = |v: &Vec<f32>| v.iter().fold(0.0f32, |m, o| m.max(o.abs()));
            let (x, y) = (need(1.0), need(-1.0));
            let (mx, my) = (most(&x), most(&y));
            let same = old.1 != 0.0
                && ((first - old.0) as f32) < old.1.abs() + mx.min(my)
                && (if old.1 > 0.0 { mx } else { my }) < 50.0; // no room to change sides between two of them
            let w = if if same { old.1 > 0.0 } else { mx <= my } { x } else { y };
            if most(&w) < 50.0 {
                v[first..k].copy_from_slice(&w);
                old = (k, w[w.len() - 1]);
            } // no way round: straight through
        }
        if old.0 == 0 {
            return vec![(a, 0.0), (b, l)];
        }
        for k in 1..n {
            if v[k].abs() < v[k - 1].abs() - 1.0 {
                v[k] = v[k - 1] - v[k - 1].signum();
            }
        }
        for k in (1..n).rev() {
            if v[k].abs() < v[k + 1].abs() - 1.0 {
                v[k] = v[k + 1] - v[k + 1].signum();
            }
        }
        let mut long = 0.0;
        let mut last = a;
        v.iter()
            .enumerate()
            .map(|(k, o)| {
                let p = on(k) + r * *o;
                long += last.distance_to(p);
                last = p;
                (p, long)
            })
            .collect()
    }
    /// Half a ring before the shrine, everybody turned to it.
    fn choir(&self, p: &Person) -> Vector2 {
        let c = self.shrines[p.s];
        self.free(
            c,
            5.0,
            |n| {
                ring(
                    c,
                    PI * ((p.m as f32 + 0.5) / 10.0 + (rnd(p.own, n as i64, 7) - 0.5) * 0.12 + n as f32 * 0.31)
                        .rem_euclid(1.0),
                    5.0 + 3.0 * rnd(p.own, n as i64, 8),
                )
            },
            |q| self.stays(q),
        )
    }
    /// How many times those of a shrine have left for somewhere else because of the flood.
    fn up(&self, s: usize, now: f64) -> usize {
        self.high.get(s).map_or(0, |l| l.iter().filter(|h| now >= self.rain + h.1).count())
    }
    /// The corner of the tiles round a shrine that are looked at.
    fn bank(c: Vector2) -> (i32, i32) {
        ((c.x * 0.5).floor() as i32 - BANK, (c.y * 0.5).floor() as i32 - BANK)
    }
    /// Is the ground there higher than the water comes before its people leave?
    fn above(&self, s: usize, p: Vector2) -> bool {
        let (a, b) = Self::bank(self.shrines[s]);
        let (x, y) = ((p.x * 0.5).floor() as i32 - a, (p.y * 0.5).floor() as i32 - b);
        let n = BANK * 2 + 1;
        x < 0
            || y < 0
            || x >= n
            || y >= n
            || self
                .low
                .get(s)
                .and_then(|l| l.get((y * n + x) as usize))
                .zip(self.dry.get(s))
                .is_none_or(|(h, d)| h >= d)
    }
    /// Up from the water, from where they were when they left, or None before that.
    fn climb(&self, p: &Person, now: f64) -> Option<Life> {
        let n = self.up(p.s, now);
        if n == 0 {
            return None;
        }
        let mut last: Option<Life> = None;
        for &(h, t) in &self.high[p.s][..n] {
            let t0 = self.rain + t;
            let was = last.unwrap_or_else(|| self.life(p, t0));
            let to = self.free(
                h,
                1.0,
                |n| ring(h, rnd(p.own, n as i64, 16) * TAU, 1.0 + 6.0 * rnd(p.own, n as i64, 17)),
                |q| self.stays(q),
            );
            let way = self.round(was.at(t0).0, to);
            last = Some(Life {
                t0,
                walk: way[way.len() - 1].1 / HOME,
                way,
                until: f64::INFINITY,
                act: STAND,
                yaw: was.yaw,
            });
        }
        last
    }
    /// Close to the nearest shrine, or to their own for whoever just came, on one of its four sides.
    fn refuge(&self, p: &Person) -> Vector2 {
        let c = if p.fresh {
            self.shrines[p.s]
        } else {
            self.shrines
                .iter()
                .copied()
                .min_by(|a, b| a.distance_squared_to(p.at).total_cmp(&b.distance_squared_to(p.at)))
                .unwrap_or(p.at)
        }; // who only now appears was nowhere yet
        self.free(
            c,
            3.4,
            |n| {
                let (u, w) = ((rnd(p.own, n as i64, 9) - 0.5) * 4.2, 3.35);
                let q = [(u, w), (w, u), (u, -w), (-w, u)][(mixed(p.own) as usize + n as usize) & 3];
                c + Vector2::new(q.0, q.1)
            },
            |q| self.stays(q),
        )
    }
}

/// Whom they follow: the way they took, and what they did in the last moments.
#[derive(Default)]
struct Lead {
    wave: f32,
    who: i64,
    from: Vec<usize>,
    at: Option<Vector2>,
    way: VecDeque<Vector2>,
    told: Vec<Vector2>,
    tail: Vector2,
    speed: f32,
    did: VecDeque<(f64, u8, f32, bool)>,
    rows: Vec<Row>,
}
/// Where a row belongs, which way it looks there, and what it has to do now: the act, the heading, and whether that one stood still.
#[derive(Clone, Copy)]
struct Row {
    at: Vector2,
    dir: Vector2,
    act: u8,
    yaw: f32,
    still: bool,
}
impl Lead {
    fn track(&mut self, t: f64, dt: f32, p: Vector3, yaw: f32, act: i64, rows: usize) {
        self.rows.clear();
        if self.who == 0 {
            return;
        }
        if p.is_finite() {
            let p = Vector2::new(p.x, p.z);
            let yaw = if yaw.is_finite() { yaw } else { self.did.back().map_or(0.0, |d| d.2) };
            let moved = self.at.map_or(0.0, |a| a.distance_to(p));
            if self.at.is_none() || moved > 8.0 {
                self.lay_out(p, -ahead(yaw));
                self.speed = 0.0;
            } else if dt > 0.0 {
                self.speed += ((moved / dt).min(20.0) - self.speed) * (1.0 - (-dt * 8.0).exp());
            }
            self.at = Some(p);
            while let Some(&a) = self.way.front() {
                let d = a.distance_to(p);
                if d < GAP {
                    break;
                }
                self.way.push_front(a + (p - a) * (GAP / d));
            }
            self.way.truncate(KEPT + 1);
            let act = match u8::try_from(act) {
                Ok(a) if matches!(a, WALK | RUN | SIT | KNEEL | LIE | JUMP | SNEAK | HANDS | WAVE..=CALL) => a,
                _ => STAND,
            };
            self.did.push_back((t, act, yaw, self.speed < 0.3));
            while self.did.len() > 1 && self.did[1].0 < t - self.wave as f64 - 0.5 {
                self.did.pop_front();
            }
        } else if self.did.back().is_some_and(|d| d.1 != STAND || !d.3) {
            self.did.push_back((t, STAND, self.did[self.did.len() - 1].2, true));
            self.speed = 0.0;
        } // gone up somewhere: they wait, and don't kneel on
        if self.at.is_none() {
            return;
        }
        for r in 0..rows {
            let back = 2.2 + 1.1 * r as f32;
            let (a, b) = (self.back(back - 0.8), self.back(back + 0.8));
            let dir = (a - b).try_normalized().unwrap_or(-self.tail);
            let late = (self.wave * r as f32 / (rows.max(2) - 1) as f32).max(0.1);
            let d = self.did[self.did.partition_point(|d| d.0 <= t - late as f64).saturating_sub(1)];
            self.rows.push(Row { at: self.back(back), dir, act: d.1, yaw: d.2, still: d.3 });
        }
    }
    /// The way behind them as they are first seen: the one that was told, if it leads here, from the place on it nearest to them on.
    fn lay_out(&mut self, p: Vector2, tail: Vector2) {
        self.way.clear();
        self.way.push_front(p);
        self.tail = tail;
        let told = std::mem::take(&mut self.told);
        let Some(i) = (0..told.len().min(8))
            .min_by(|&a, &b| told[a].distance_squared_to(p).total_cmp(&told[b].distance_squared_to(p)))
        else {
            return;
        };
        if told[i].distance_to(p) > 8.0 {
            return;
        }
        let mut a = p;
        for &b in &told[i + 1..] {
            loop {
                let d = a.distance_to(b);
                if d < GAP || self.way.len() > KEPT {
                    break;
                }
                self.tail = (b - a) / d;
                a += self.tail * GAP;
                self.way.push_back(a);
            }
        }
    }
    /// So many metres back on their way.
    fn back(&self, d: f32) -> Vector2 {
        let Some(at) = self.at else { return Vector2::ZERO };
        let a = at.distance_to(self.way[0]);
        if d < a {
            return at.lerp(self.way[0], d / a);
        }
        let x = (d - a) / GAP;
        let i = x as usize;
        if i + 1 < self.way.len() {
            self.way[i].lerp(self.way[i + 1], x.fract())
        } else {
            self.way[self.way.len() - 1] + self.tail * (d - a - (self.way.len() - 1) as f32 * GAP)
        }
    }
}

#[derive(Clone, Copy, PartialEq)]
enum Does {
    Lives,
    Returns,
    Follows,
    Brings(Vector2),
    Hauls(Vector2),
}
impl Does {
    /// Where they put down what is in their basket.
    fn load(self) -> Option<Vector2> {
        if let Does::Brings(to) | Does::Hauls(to) = self {
            Some(to)
        } else {
            None
        }
    }
}

/// s: shrine, m: which one of its people. lost: they fell too far behind. caught: they have been in their row. late: they walk until they are there exactly.
struct Person {
    /// robe: all ten of a shrine have another one. An even start, so that the last row of one shrine and the first of the next differ, too.
    s: usize,
    m: usize,
    pair: u64,
    own: u64,
    robe: u8,
    alone: bool,
    does: Does,
    slot: Option<usize>,
    lost: bool,
    caught: bool,
    late: bool,
    fresh: bool,
    stale: bool,
    up: usize,
    life: Life,
    choir: Vector2,
    refuge: Vector2,
    at: Vector2,
    y: f32,
    yaw: f32,
    hop: f32,
    told: u8,
    stuck: f32,
    through: f32,
    side: f32,
    off: Vector2,
    vel: Vector2,
    aside: Vector2,
    act: u8,
    still: bool,
    pose: f32,
    before: f32,
    row: f32,
    blend: f32,
    gone: f32,
    seats: Vec<Seat>,
}
/// Somebody's place in the buffer of a body. new: written for the first time, so not drawn yet. out: drawn for the last time.
#[derive(Clone, Copy, Debug)]
struct Seat {
    level: usize,
    slot: usize,
    new: bool,
    out: bool,
}
/// Where one looks from and to, the tangent of half the view with its corners, up to how many metres they have their full body and cast shadows.
#[derive(Clone, Copy, Default)]
struct View {
    eye: Vector3,
    ahead: Vector3,
    wide: f32,
    near: f32,
    shade: f32,
}
#[derive(Default)]
struct Batch {
    buf: Vec<f32>,
    used: usize,
    room: Option<(Vector3, Vector3)>,
}
impl Person {
    fn new() -> Self {
        let z = Vector2::ZERO;
        Self {
            s: 0,
            m: 0,
            pair: 0,
            own: 0,
            robe: 0,
            alone: false,
            does: Does::Lives,
            slot: None,
            lost: false,
            caught: false,
            late: true,
            fresh: true,
            stale: true,
            up: 0,
            life: Life::default(),
            choir: z,
            refuge: z,
            at: z,
            y: 0.0,
            yaw: 0.0,
            hop: -1.0,
            told: STAND,
            stuck: 0.0,
            through: 0.0,
            side: 0.0,
            off: z,
            vel: z,
            aside: z,
            act: STAND,
            still: true,
            pose: 0.0,
            before: 0.0,
            row: 0.0,
            blend: 1.0,
            gone: 1.0,
            seats: vec![],
        }
    }
    /// Where they belong when they follow nobody: place, act and heading.
    fn goal(&mut self, lay: &Lay, now: f64) -> (Vector2, u8, f32) {
        let up = lay.up(self.s, now);
        if up != self.up {
            self.up = up;
            self.stale = true;
        }
        if self.stale {
            self.choir = lay.choir(self);
            self.refuge = lay.refuge(self);
        }
        if self.stale || now >= self.life.until || now < self.life.t0 {
            self.life = lay.climb(self, now).unwrap_or_else(|| lay.life(self, now));
        }
        self.stale = false;
        let to = |a: Vector2, b: Vector2| (b - a).try_normalized().map_or(0.0, yaw_of);
        if up > 0 {
            return self.life.at(now);
        }
        if lay.alarm {
            return (self.refuge, STAND, self.life.yaw);
        }
        if lay.sing {
            return (self.choir, SING, to(self.choir, lay.shrines[self.s]));
        }
        self.life.at(now)
    }
    /// One step towards a place, along the edge of what stands in the way, and through it if that leads nowhere. How far it is still, and whether something stood there.
    fn go(&mut self, lay: &Lay, to: Vector2, v: f32, dt: f32) -> (f32, bool) {
        let d = to - self.at;
        let far = d.length();
        let l = (v * dt).min(far);
        if l < 1e-6 {
            return (far, false);
        }
        let dir = d / far;
        let mut q = self.at + dir * l;
        let mut hit = false;
        if self.through > 0.0 {
            self.through = if lay.solid.on(q) { 0.2 } else { self.through - dt };
        } else if lay.solid.on(q) && !lay.solid.on(self.at) {
            hit = true;
            let long = !lay.solid.on(Vector2::new(q.x, self.at.y));
            let c = if long { dir.x } else { dir.y };
            if self.side == 0.0 {
                self.side = if c.abs() > 0.15 { c.signum() } else { (self.own & 1) as f32 * 2.0 - 1.0 };
            }
            q = self.at + if long { Vector2::new(self.side * l, 0.0) } else { Vector2::new(0.0, self.side * l) };
            if lay.solid.on(q) {
                q = self.at;
            }
        } else {
            self.side = 0.0;
        }
        let left = q.distance_to(to);
        if far - left < 0.25 * l {
            self.stuck += dt;
            if self.stuck > 2.0 {
                self.stuck = 0.0;
                self.through = 0.2;
            }
        } else {
            self.stuck = (self.stuck - dt).max(0.0);
        }
        self.at = q;
        (left, hit)
    }
    fn step(&mut self, lay: &Lay, lead: &Lead, now: f64, dt: f32, first: bool) -> (u8, f32, f32) {
        if lay.dark && !self.fresh && !first {
            if self.hop >= 0.0 {
                self.hop += dt;
                if self.hop > HOP + 0.2 {
                    self.hop = -1.0;
                } else {
                    return (JUMP, self.yaw, 0.0);
                }
            }
            return (Self::halts(self.act), self.yaw, 0.0);
        }
        let was = self.at;
        if self.lost && lead.at.is_some_and(|a| a.distance_to(was) < FOUND) {
            self.lost = false;
        }
        let row = self.slot.filter(|_| !self.lost).and_then(|j| lead.rows.get(j / COLUMNS).map(|r| (j, *r)));
        match (self.does, row) {
            (Does::Lives | Does::Returns | Does::Hauls(_), Some(_)) => {
                self.does = Does::Follows;
                self.caught = false;
                self.late = true;
                self.told = STAND;
            }
            (Does::Follows | Does::Brings(_), None) => self.does = Does::Returns,
            (Does::Hauls(_), None) if lay.alarm || lay.up(self.s, now) > 0 => self.does = Does::Returns,
            _ => {}
        }
        if self.fresh {
            (self.at, _, self.yaw) = self.goal(lay, now);
        }
        let sudden = self.fresh || first;
        if let (true, Some((j, r))) = (sudden, row) {
            self.at = self.place(lay, j, &r);
            self.yaw = r.yaw;
            self.caught = true;
        }
        let (mut act, mut yaw) = (STAND, self.yaw);
        match self.does {
            Does::Lives | Does::Returns => {
                let (to, does, look) = self.goal(lay, now);
                let far = self.at.distance_to(to);
                let v = if lay.alarm { FLEE } else { HOME };
                if self.does == Does::Lives && far > 0.3 + 3.0 * dt {
                    self.does = Does::Returns;
                }
                if self.does == Does::Returns && far > v * dt {
                    self.go(lay, to, v, dt);
                    act = WALK;
                } else {
                    self.does = Does::Lives;
                    self.at = to;
                    act = does;
                    yaw = look;
                }
            }
            Does::Follows => {
                if let Some((j, r)) = row {
                    let to = self.place(lay, j, &r);
                    let far = self.at.distance_to(to);
                    if far > 1.5 || lay.solid.on(self.at) {
                        self.late = true;
                    }
                    if far > if self.caught { LOST } else { 3.0 * LOST } {
                        self.lost = true;
                    }
                    if self.late || !r.still {
                        let v = (lead.speed + 1.5 * far)
                            .min((1.4 * lead.speed).max(0.3 * far).clamp(HOME, HASTE).max(KEEPS * lead.speed));
                        if self.go(lay, to, v, dt).0 < 0.02 {
                            self.late = false;
                        }
                        if far < 1.5 {
                            self.caught = true;
                        }
                    }
                    if self.at.distance_to(was) > 0.3 * dt {
                        act = if r.act == SNEAK { SNEAK } else { WALK };
                    } else {
                        act = if matches!(r.act, WALK | RUN | JUMP) { STAND } else { r.act };
                        yaw = r.yaw;
                    }
                    if r.act == JUMP && self.told != JUMP && self.hop < 0.0 {
                        self.hop = 0.0;
                    }
                    self.told = r.act;
                }
            }
            Does::Brings(to) => {
                let (far, hit) = self.go(lay, to, HOME, dt);
                act = CARRY;
                if far < 1.0 || hit && far < 9.0 {
                    self.does = Does::Follows;
                    self.caught = false;
                    self.late = true;
                }
            }
            Does::Hauls(to) => {
                let (far, hit) = self.go(lay, to, HOME, dt);
                act = CARRY;
                if far < 1.0 || hit && far < 9.0 {
                    self.does = Does::Returns;
                }
            }
        }
        let moved = self.at - was;
        let l = if sudden { 0.0 } else { moved.length() };
        if l > 0.3 * dt {
            yaw = yaw_of(moved);
        }
        if act == WALK && l > RUNS[(self.act != RUN) as usize] * dt {
            act = RUN;
        }
        if self.hop >= 0.0 {
            self.hop += dt;
            if self.hop > HOP + 0.2 {
                self.hop = -1.0;
            } else {
                act = JUMP;
            }
        }
        if lay.dark {
            return (Self::halts(act), yaw, 0.0);
        }
        (act, yaw, l)
    }
    /// "They saw not one another, neither rose any from his place": whoever sits or talks goes on, whoever is on their way stops.
    fn halts(act: u8) -> u8 {
        if matches!(act, SIT | TALK | KNEEL | LIE | CARRY) {
            act
        } else {
            STAND
        }
    }
    /// In their row, with a little less order than soldiers have. Not inside of what stands there: then closer to where the first one went. If that is no better, whom they
    /// follow is up there, and they stand as they would without it, but not all in one point.
    fn place(&self, lay: &Lay, j: usize, r: &Row) -> Vector2 {
        let right = Vector2::new(-r.dir.y, r.dir.x);
        let aside = (j % COLUMNS) as f32 - 2.0 + 0.6 * (rnd(self.own, 0, 10) - 0.5);
        let at = r.at + r.dir * (0.6 * (rnd(self.own, 0, 11) - 0.5));
        [1.0, 0.6, 0.3]
            .iter()
            .map(|k| at + right * (aside * k))
            .find(|&p| !lay.solid.on(p))
            .unwrap_or(at + right * aside)
    }
    /// Out of the way of whoever is there, across the way they walk, and back again.
    fn yield_to(&mut self, folk: &[Folk], crowd: Vector2, lay: &Lay, dt: f32) {
        let mut want = Vector2::ZERO;
        for f in folk {
            let d = self.at - f.at;
            let on = d.dot(f.dir);
            let near = if on > 0.0 { d - f.dir * (on * (1.0 - 1.0 / (f.v / 3.0).max(1.0))) } else { d }; // who runs is seen coming from further away
            if near.length_squared() >= TOUCH * TOUCH || (f.y - self.y).abs() > 2.5 {
                continue;
            }
            let l = d.length();
            let w = if f.dir != Vector2::ZERO {
                let r = Vector2::new(-f.dir.y, f.dir.x);
                let x = d.dot(r);
                r * ((ASIDE - x.abs()).max(0.0)
                    * if x.abs() < 0.02 { (self.own & 1) as f32 * 2.0 - 1.0 } else { x.signum() })
            } else {
                (if l > 0.01 { d / l } else { Vector2::RIGHT }) * (ASIDE - l).max(0.0)
            };
            let w = if !lay.solid.on(self.at + w) {
                w
            } else if !lay.solid.on(self.at - w) {
                -w
            } else {
                Vector2::ZERO
            };
            if w.length_squared() > want.length_squared() {
                want = w;
            }
        }
        self.aside += (crowd - self.aside) * (1.0 - (-dt * 0.693 / 0.35).exp());
        if self.aside.length_squared() < 1e-6 {
            self.aside = Vector2::ZERO;
        }
        let push = self.aside
            * if let Some(to) = self.does.load() {
                ((self.at.distance_to(to) - 1.5) / 2.0).clamp(0.0, 1.0)
            } else {
                1.0
            };
        if !lay.solid.on(self.at + want + push) {
            want += push;
        } // slower than for somebody who comes running: they shuffle, and get to where they put it down
        if want == Vector2::ZERO && self.off.length_squared() + self.vel.length_squared() < 1e-8 {
            self.off = want;
            self.vel = want;
            return;
        }
        let y = 0.693 / 0.12;
        let j0 = self.off - want;
        let j1 = self.vel + j0 * y;
        let e = (-y * dt).exp();
        self.off = want + (j0 + j1 * dt) * e;
        self.vel = (self.vel - j1 * (y * dt)) * e; // the same spring as in figures.rs
    }
    /// Which drawing. Whoever walks sets one foot before the other as fast as the way goes by.
    fn show(&mut self, act: u8, l: f32, dt: f32, beat: bool) {
        let still = l <= 0.3 * dt;
        let new = act != self.act || self.fresh || act == SNEAK && still != self.still;
        if new {
            self.before = self.row;
            self.act = act;
            self.still = still;
            self.pose = if once(act) || matches!(act, WALK | RUN | SNEAK | CARRY) {
                0.0
            } else {
                rnd(self.own, act as i64, 12) * POSES as f32
            };
        }
        let walks = |k: usize| l / WAY[k] * POSES as f32;
        self.pose += match act {
            WALK | CARRY => walks(0),
            RUN => walks(1),
            SNEAK => {
                if still {
                    0.0
                } else {
                    walks(2)
                }
            }
            _ => dt * RATE,
        };
        if act == JUMP {
            self.pose = self.hop.max(0.0) * RATE;
        }
        if once(act) {
            self.pose = self.pose.min(POSES as f32 - 1.0);
        }
        self.pose = self.pose.rem_euclid(POSES as f32);
        if beat || new || self.strides() {
            self.row = (act as usize * POSES + (self.pose as usize).min(POSES - 1)) as f32;
        }
        self.blend = if self.fresh {
            self.before = self.row;
            1.0
        } else if new {
            0.0
        } else {
            (self.blend + dt / 0.25).min(1.0)
        };
    }
    fn strides(&self) -> bool {
        matches!(self.act, WALK | RUN | CARRY) || self.act == SNEAK && !self.still
    }
    /// From which drawing to which, and how far. Drawings change on twos. But whoever walks goes on all the time, and so must their feet, or they would slide until the next one.
    fn drawn(&self) -> [f32; 3] {
        if self.blend < 1.0 {
            return [self.before, self.row, self.blend * self.blend * (3.0 - 2.0 * self.blend)];
        }
        if !self.strides() {
            return [self.before, self.row, 1.0];
        }
        let k = (self.pose as usize).min(POSES - 1);
        let on = self.act as usize * POSES;
        [(on + k) as f32, (on + (k + 1) % POSES) as f32, self.pose - k as f32]
    }
    /// As far as it can be told from the rest of the body: 20 numbers, see `Crowd::picture`.
    fn numbers(&self, lay: &Lay) -> [f32; 20] {
        let (s, c) = self.yaw.sin_cos();
        let q = self.at + self.off;
        let basket = self.does.load().is_some();
        let light = lay.sing && !lay.alarm && matches!(self.does, Does::Lives | Does::Returns);
        let d = self.drawn();
        let k = 1.0 - self.gone;
        let (s, c) = (s * k, c * k);
        [
            c,
            0.0,
            s,
            q.x,
            0.0,
            k,
            0.0,
            self.y + self.high(),
            -s,
            0.0,
            c,
            q.y,
            self.robe as f32 / 12.0,
            0.9 + 0.2 * rnd(self.own, 0, 13),
            basket as i32 as f32 * 0.25 + light as i32 as f32 * 0.5,
            0.92 + 0.14 * rnd(self.own, 0, 14),
            d[0],
            d[1],
            d[2],
            0.0,
        ]
    }
    /// Another body, or none. Whoever had one keeps it for this picture, since the new place knows nothing yet of the last one, and motion would be wrong. now: there was no last picture worth anything.
    fn take(&mut self, want: Option<usize>, shade: bool, now: bool, taken: &mut [Vec<bool>; LEVELS]) {
        let mine = |s: &Seat| (s.level == LEVELS - 1) == shade && !s.out;
        let had = self.seats.iter().position(mine);
        if let Some(i) = had {
            let s = self.seats[i];
            if want == Some(s.level) {
                return;
            }
            if want.is_none() {
                taken[s.level][s.slot] = false;
                self.seats.remove(i);
                return;
            }
        }
        let Some(level) = want else { return };
        let Some(slot) = taken[level].iter().position(|t| !t) else { return };
        taken[level][slot] = true;
        if let Some(i) = had {
            if now {
                let s = self.seats.remove(i);
                taken[s.level][s.slot] = false;
            } else {
                self.seats[i].out = true;
            }
        }
        self.seats.push(Seat { level, slot, new: !now, out: false });
    }
    fn high(&self) -> f32 {
        if self.hop > 0.0 && self.hop < HOP {
            4.9 * self.hop * (HOP - self.hop)
        } else {
            0.0
        }
    }
}

/// Somebody on foot who is no pilgrim. dir: the way they walk, or nothing.
#[derive(Clone, Copy)]
struct Folk {
    at: Vector2,
    y: f32,
    dir: Vector2,
    v: f32,
}

/// going: whose shrine is gone, for as long as they are still seen a little. lanes: tiles nobody stays on. level: how high the river stands.
/// rise: how high the flood stands after so many seconds of rain.
pub struct Crowd {
    lanes: Vec<i32>,
    level: f32,
    rise: Vec<(f32, f32)>,
    ark: Option<Vector2>,
    lay: Lay,
    lead: Lead,
    p: Vec<Person>,
    going: Vec<Person>,
    view: View,
    batch: [Batch; LEVELS],
    odd: bool,
    folk: Vec<Folk>,
    bare: (Vector2, f32),
    now: f64,
    t: f64,
    begun: bool,
    again: bool,
}
impl Crowd {
    pub fn new(seed: i64, wave: f32) -> Self {
        Self {
            lanes: vec![],
            level: f32::NEG_INFINITY,
            rise: vec![],
            ark: None,
            lay: Lay {
                seed: mixed(seed as u64 ^ 0x6d75_6c74),
                shrines: vec![],
                near: vec![],
                solid: Solid { bits: vec![], any: false },
                paths: Solid { bits: vec![], any: false },
                sing: false,
                alarm: false,
                dark: false,
                flood: f32::NEG_INFINITY,
                rain: f64::INFINITY,
                high: vec![],
                dry: vec![],
                low: vec![],
            },
            lead: Lead { wave, ..Lead::default() },
            p: vec![],
            going: vec![],
            view: View::default(),
            batch: Default::default(),
            odd: false,
            folk: vec![],
            bare: (Vector2::ZERO, 0.0),
            now: 0.0,
            t: 0.0,
            begun: false,
            again: false,
        }
    }
    /// Who somebody is follows from the place of their shrine and not from its number. So the others stay who they are when one is built or withers.
    pub fn gather(&mut self, count: i64, seen: i64, shrines: &[Vector2]) {
        let old_at =
            std::mem::replace(&mut self.lay.shrines, shrines.iter().copied().filter(|p| p.is_finite()).collect());
        let l = &self.lay.shrines;
        let n = l.len();
        let all = if n == 0 { 0 } else { count.min(seen).clamp(0, 4096) as usize };
        self.lay.near = l
            .iter()
            .map(|a| {
                (0..n)
                    .filter(|&j| {
                        let d = a.distance_to(l[j]);
                        d > 1.0 && d <= VISIT
                    })
                    .collect()
            })
            .collect();
        let name = |at: &[Vector2], s: usize| {
            let c = at[s];
            let twin = at[..s].iter().filter(|q| **q == c).count();
            mixed(
                self.lay.seed
                    ^ mixed(((c.x * 4.0) as i32 as u32 as u64) << 32 | (c.y * 4.0) as i32 as u32 as u64)
                    ^ twin as u64,
            )
        };
        let mut old: FxHashMap<(u64, usize), Person> =
            std::mem::take(&mut self.p).into_iter().map(|p| ((name(&old_at, p.s), p.m), p)).collect();
        let names: Vec<u64> = (0..n).map(|s| name(l, s)).collect();
        self.p = (0..all)
            .map(|i| {
                let (s, m) = (i % n, i / n);
                let mut p = old.remove(&(names[s], m)).unwrap_or_else(Person::new);
                p.s = s;
                p.m = m;
                p.pair = mixed(names[s] ^ (m as u64 / 2 + 1));
                p.own = mixed(names[s] ^ (m as u64 + 1) << 32);
                p.robe = ((mixed(names[s]) % 6 * 2 + 5 * m as u64) % 12) as u8;
                p.alone = m & 1 == 0 && i + n >= all;
                p.stale = true;
                p
            })
            .collect();
        self.again = true;
        if self.t > 0.0 {
            let mut l: Vec<Person> = old.into_values().filter(|p| p.gone < 1.0).collect();
            l.sort_unstable_by_key(|p| p.own);
            self.going.extend(l);
        }
    }
    pub fn solid(&mut self, tiles: &[i32]) {
        let s = Solid::of(tiles);
        if s.any == self.lay.solid.any && (!s.any || s.bits == self.lay.solid.bits) {
            return;
        }
        self.lay.solid = s;
        for p in &mut self.p {
            p.stale = true;
        }
    }
    pub fn paths(&mut self, tiles: &[i32]) {
        self.lanes = tiles.to_vec();
        self.wet();
    }
    /// Those, and what lies in the river.
    fn wet(&mut self) {
        let mut l = self.lanes.clone();
        let n = BANK * 2 + 1;
        for (c, low) in self.lay.shrines.iter().zip(&self.lay.low) {
            let (a, b) = Lay::bank(*c);
            for (i, h) in low.iter().enumerate() {
                if *h < self.level {
                    l.extend([a + i as i32 % n, b + i as i32 / n, 1]);
                }
            }
        }
        let s = Solid::of(&l);
        if s.any == self.lay.paths.any && (!s.any || s.bits == self.lay.paths.bits) {
            return;
        }
        self.lay.paths = s;
        for p in &mut self.p {
            p.stale = true;
        }
    }
    /// Where whom they follow went before anybody here saw it, the last place first. After `follow`.
    pub fn trail(&mut self, way: &[Vector2]) {
        self.lead.told = way.iter().copied().filter(|p| p.is_finite()).take(KEPT).collect();
        if let (Some(at), false) = (self.lead.at, self.lead.told.is_empty()) {
            let tail = self.lead.tail;
            self.lead.lay_out(at, tail);
        }
    }
    pub fn follow(&mut self, who: i64, from: &[i32]) {
        if who != self.lead.who {
            self.lead = Lead { who, wave: self.lead.wave, ..Lead::default() };
            for p in &mut self.p {
                p.lost = false;
            }
        }
        self.lead.from.clear();
        for &i in from {
            if i >= 0 && !self.lead.from.contains(&(i as usize)) {
                self.lead.from.push(i as usize);
            }
        }
        self.again = true;
    }
    /// How far each is pushed aside by the others, so that nobody walks inside of somebody else where all go the same way round a corner. Whoever is at home stands where they
    /// should, and whoever flees does not mind. Goes through them from west to east, so only those side by side are compared.
    fn apart(&self) -> Vec<Vector2> {
        let mut r = vec![Vector2::ZERO; self.p.len()];
        if self.lay.alarm {
            return r;
        }
        let mut l: Vec<usize> = (0..self.p.len()).filter(|&i| self.p[i].does != Does::Lives).collect();
        l.sort_unstable_by(|&a, &b| self.p[a].at.x.total_cmp(&self.p[b].at.x));
        for (k, &i) in l.iter().enumerate() {
            for &j in &l[k + 1..] {
                let d = self.p[i].at - self.p[j].at;
                if -d.x >= APART {
                    break;
                }
                let far = d.length();
                if far >= APART {
                    continue;
                }
                let w = if far > 0.05 {
                    d / far
                } else {
                    let a = rnd(self.p[i].own, 0, 15) * TAU;
                    Vector2::new(a.cos(), a.sin())
                } * ((APART - far) * 0.5);
                r[i] += w;
                r[j] -= w;
            }
        }
        for w in &mut r {
            *w = w.limit_length(Some(APART));
        }
        r
    }
    pub fn alarm(&mut self, on: bool) {
        if on && !self.lay.alarm {
            for p in &mut self.p {
                p.stale = true;
            }
        }
        self.lay.alarm = on;
    }
    pub fn sing(&mut self, on: bool) {
        self.lay.sing = on;
    }
    /// How high the river stands. Nobody stays in it.
    pub fn water(&mut self, level: f32) {
        self.level = level;
        self.wet();
    }
    /// The flood stands that high. rain, rise: when it began, and how high the water is after so many seconds. In good time before it is at a shrine its people leave for the highest
    /// ground nearby. ark: where it is built. They come to it first, on the side they come from, those near it with the first drop, and stay until their feet are wet. All that hangs only on
    /// those three, so whoever joins sees them on their way, too. Whoever stands in it fades.
    pub fn flood(
        &mut self,
        level: f32,
        rain: f64,
        rise: &[(f32, f32)],
        ark: Option<Vector2>,
        ground: &dyn Fn(f32, f32) -> f32,
    ) {
        if !level.is_finite() || !rain.is_finite() || rise.is_empty() {
            return;
        }
        self.lay.flood = level;
        let new = self.rise != rise || self.ark != ark;
        if new {
            self.rise = rise.to_vec();
            self.ark = ark;
            self.heights(ground);
        }
        if new || (rain - self.lay.rain).abs() > 0.05 {
            self.lay.rain = rain;
            for p in &mut self.p {
                p.stale = true;
            }
        }
    }
    /// How the land lies round the shrines. After `gather`.
    pub fn banks(&mut self, ground: &dyn Fn(f32, f32) -> f32) {
        let n = BANK * 2 + 1;
        self.lay.low = self
            .lay
            .shrines
            .iter()
            .map(|&c| {
                let (a, b) = Lay::bank(c);
                (0..n * n)
                    .map(|i| {
                        [(0, 0), (1, 0), (0, 1), (1, 1)]
                            .iter()
                            .map(|(x, y)| ground((a + i % n + x) as f32 * 2.0, (b + i / n + y) as f32 * 2.0))
                            .fold(f32::INFINITY, f32::min)
                    })
                    .collect()
            })
            .collect();
        self.wet();
        self.heights(ground);
    }
    fn heights(&mut self, ground: &dyn Fn(f32, f32) -> f32) {
        let Some((&first, &last)) = self.rise.first().zip(self.rise.last()) else { return };
        let when = |to: f32| {
            if first.1 >= to {
                Some(first.0)
            } else {
                self.rise
                    .windows(2)
                    .find(|w| w[1].1 >= to)
                    .map(|w| w[0].0 + (w[1].0 - w[0].0) * (to - w[0].1) / (w[1].1 - w[0].1))
            }
        };
        self.lay.dry =
            self.lay.shrines.iter().map(|c| (ground(c.x, c.y) - RISING).clamp(first.1, last.1.max(first.1))).collect();
        self.lay.high = self
            .lay
            .shrines
            .iter()
            .map(|&c| {
                let h = ground(c.x, c.y);
                let mut l = vec![];
                let wet = when(h - RISING);
                let mut from = wet;
                if let Some(a) = self.ark {
                    let d = c - a;
                    let far = d.length();
                    let q = a + if far > 0.1 { d / far } else { Vector2::RIGHT } * BESIDE;
                    let t = if far < CALLED { Some(first.0) } else { wet };
                    let end = when(ground(q.x, q.y) - DEEP);
                    if let Some(t) = t.filter(|&t| end.is_none_or(|e| t < e)) {
                        l.push((q, t as f64));
                        from = end;
                    }
                }
                let Some(t) = from else { return l };
                let mut best = (h, c);
                for r in UP {
                    for a in 0..16 {
                        let q = ring(c, a as f32 * TAU / 16.0, r);
                        let y = ground(q.x, q.y);
                        if y > best.0 {
                            best = (y, q);
                        }
                    }
                }
                l.push((best.1, t as f64));
                l
            })
            .collect();
    }
    /// Nobody goes anywhere, and nobody sees whom they follow. Afterwards they go on from there.
    pub fn dark(&mut self, on: bool) {
        self.lay.dark = on;
    }
    /// Nobody is seen within so many metres of there: people play. 0 ends it.
    pub fn clear(&mut self, at: Vector2, r: f32) {
        self.bare = if at.is_finite() && r.is_finite() { (at, r.max(0.0)) } else { (Vector2::ZERO, 0.0) };
    }
    /// The last ones of those who walk along and have nothing in their hands go there with a basket.
    pub fn bring(&mut self, n: i64, to: Vector2) {
        if !to.is_finite() {
            return;
        }
        let mut l: Vec<usize> = (0..self.p.len()).filter(|&i| self.p[i].does == Does::Follows).collect();
        l.sort_by_key(|&i| std::cmp::Reverse(self.p[i].slot));
        for i in l.into_iter().take(n.max(0) as usize) {
            let p = &mut self.p[i];
            p.does = Does::Brings(to);
            p.stuck = 0.0;
        }
    }
    /// From their shrines, whoever is at home there and nearest to that place first, with a basket, and back again by themselves. Whoever follows somebody does not go, and nobody
    /// during an alarm, in the darkness or once the flood has driven them out.
    pub fn haul(&mut self, n: i64, to: Vector2) {
        if !to.is_finite() || n <= 0 || self.lay.alarm || self.lay.dark {
            return;
        }
        let far = |p: &Person| p.at.distance_squared_to(to);
        let mut l: Vec<usize> = (0..self.p.len())
            .filter(|&i| {
                let p = &self.p[i];
                p.does == Does::Lives && p.slot.is_none() && !p.fresh && self.lay.up(p.s, self.now) == 0
            })
            .collect();
        l.sort_unstable_by(|&a, &b| far(&self.p[a]).total_cmp(&far(&self.p[b])).then(a.cmp(&b)));
        for i in l.into_iter().take(n as usize) {
            let p = &mut self.p[i];
            p.does = Does::Hauls(to);
            p.stuck = 0.0;
        }
    }
    pub fn step(
        &mut self,
        dt: f32,
        now: f64,
        leader: Vector3,
        yaw: f32,
        act: i64,
        people: &[Vector3],
        ground: &dyn Fn(f32, f32) -> f32,
    ) {
        let dt = if dt.is_finite() { dt.clamp(0.0, 1.0) } else { 0.0 };
        if now.is_finite() {
            self.now = now.clamp(-1e9, 1e9);
        }
        let young = self.t == 0.0;
        let beat = (self.t * RATE as f64) as i64;
        self.t += dt as f64;
        let beat = (self.t * RATE as f64) as i64 != beat;
        if self.again {
            self.again = false;
            for p in &mut self.p {
                p.slot = None;
            }
            let n = self.lay.shrines.len();
            let mut j = 0;
            for &s in &self.lead.from {
                if s < n {
                    for i in (s..self.p.len()).step_by(n) {
                        if j < MOST {
                            self.p[i].slot = Some(j);
                            j += 1;
                        }
                    }
                }
            }
        }
        let rows = self.p.iter().filter_map(|p| p.slot).max().map_or(0, |j| j / COLUMNS + 1);
        if !self.lay.dark && (leader.is_finite() || self.lead.at.is_some()) {
            self.lead.track(self.t, dt, leader, yaw, act, rows);
        } else if let (true, Some(at)) = (self.lead.rows.len() < rows, self.lead.at.or(self.lead.told.first().copied()))
        {
            let yaw = if let [a, b, ..] = self.lead.told[..] { yaw_of(a - b) } else { f32::NAN };
            self.lead.track(self.t, 0.0, Vector3::new(at.x, 0.0, at.y), yaw, STAND as i64, rows);
        } // whoever joins in the darkness, or while that one is up on a giant, sees them where they stopped
        self.meet(people, dt);
        let first = !self.begun;
        if !self.p.is_empty() && (self.lead.who == 0 || !self.lead.rows.is_empty()) {
            self.begun = true;
        }
        let apart = self.apart();
        for (p, crowd) in self.p.iter_mut().zip(apart) {
            let (act, yaw, l) = p.step(&self.lay, &self.lead, self.now, dt, first);
            p.yield_to(&self.folk, crowd, &self.lay, dt);
            let turn = wrap(yaw - p.yaw);
            p.yaw = if p.fresh { yaw } else { wrap(p.yaw + turn.clamp(-9.0 * dt, 9.0 * dt)) };
            let q = p.at + p.off;
            let y = ground(q.x, q.y);
            if y.is_finite() {
                p.y = y;
            }
            p.show(act, l, dt, beat);
            let k = (q.distance_squared_to(self.bare.0) < self.bare.1 * self.bare.1 || p.y < self.lay.flood - DEEP)
                as i32 as f32;
            p.gone = if p.fresh && young { k } else { p.gone + (k - p.gone).clamp(-dt / FADE, dt / FADE) };
            p.fresh = false;
        }
        for p in &mut self.going {
            p.gone += dt / FADE;
            let act = if p.strides() || p.act == JUMP { STAND } else { p.act };
            p.show(act, 0.0, dt, beat);
        }
        self.going.retain(|p| p.gone < 1.0);
    }
    /// The way of somebody is how they moved since the last picture. Whoever stands is not walking anywhere.
    fn meet(&mut self, people: &[Vector3], dt: f32) {
        let old = std::mem::take(&mut self.folk);
        let same = old.len() == people.len();
        self.folk = people
            .iter()
            .enumerate()
            .map(|(i, p)| {
                let ok = p.is_finite();
                let at = if ok { Vector2::new(p.x, p.z) } else { Vector2::new(1e9, 1e9) };
                let o = if same { Some(old[i]) } else { None };
                let d = o.map_or(Vector2::ZERO, |o| at - o.at);
                let l = d.length();
                let dir = if dt <= 0.0 {
                    o.map_or(Vector2::ZERO, |o| o.dir)
                } else if l > 0.3 * dt && l < 3.0 {
                    d / l
                } else {
                    Vector2::ZERO
                };
                let v = if dt <= 0.0 { o.map_or(0.0, |o| o.v) } else { (l / dt).min(20.0) };
                Folk { at, y: if ok { p.y } else { 0.0 }, dir, v }
            })
            .collect();
    }
    pub fn count(&self) -> usize {
        self.p.len()
    }
    pub fn place(&self, i: usize) -> Vector3 {
        self.p.get(i).map_or(Vector3::ZERO, |p| {
            let q = p.at + p.off;
            Vector3::new(q.x, p.y + p.high(), q.y)
        })
    }
    pub fn act_of(&self, i: usize) -> u8 {
        self.p.get(i).map_or(STAND, |p| p.act)
    }
    /// 20 numbers each: where they stand and look, not how tall they are, and smaller while they go or come, see `clear`; colour of the robe / 12, its shade, (1 a basket + 2 a lantern) / 4, how tall; the drawing before,
    /// the one now, how far from the one to the other, 0.
    pub fn picture(&self) -> Vec<f32> {
        self.p.iter().flat_map(|p| p.numbers(&self.lay)).collect()
    }
    /// Who gets which body for the next picture. Everybody keeps their place in the buffer while they keep their body: the engine takes whoever had the same place in the
    /// last picture for the same person, and works out from that how they moved. Whoever changes is written to the new place one picture before they are drawn there. The
    /// last number of the 20 says so: 2 more than `odd`, which is 0 and 1 in turn. So the shader knows this picture from the last one, where it has to show them.
    fn show(&mut self, v: View) {
        let now =
            self.view.wide <= 0.0 || v.eye.distance_to(self.view.eye) > 3.0 || v.ahead.dot(self.view.ahead) < 0.99;
        self.view = v;
        self.odd = !self.odd;
        let mut taken = ROOM.map(|n| vec![false; n]);
        let mut all: Vec<&mut Person> = self.p.iter_mut().chain(self.going.iter_mut()).collect();
        for p in &mut all {
            p.seats.retain(|s| !s.out);
            for s in &mut p.seats {
                s.new = false;
                taken[s.level][s.slot] = true;
            }
        }
        for p in &mut all {
            let q = p.at + p.off;
            let d = Vector3::new(q.x, p.y + p.high() + 0.9, q.y) - v.eye;
            let far = d.length();
            let along = d.dot(v.ahead);
            let there = p.gone < 0.999;
            let seen = along > -3.0
                && (far * far - along * along).max(0.0).sqrt() < along.max(0.0) * v.wide + 3.0 * (1.0 + v.wide);
            let close = p.seats.iter().any(|s| s.level == 0 && !s.out);
            let level = if far < v.near * if close { 1.06 } else { 1.0 } && (close || taken[0].iter().any(|t| !t)) {
                0
            } else {
                1
            };
            p.take((there && seen).then_some(level), false, now, &mut taken);
            p.take((there && far < v.shade).then_some(LEVELS - 1), true, now, &mut taken);
        }
        // no holes: whoever sits last moves up
        for level in 0..LEVELS {
            let need = taken[level].iter().filter(|t| **t).count();
            for p in &mut all {
                let Some(i) = p.seats.iter().position(|s| s.level == level && !s.new && !s.out && s.slot >= need)
                else {
                    continue;
                };
                let Some(slot) = taken[level].iter().position(|t| !t).filter(|&k| k < need) else { break };
                taken[level][slot] = true;
                p.seats[i].out = true;
                p.seats.push(Seat { level, slot, new: true, out: false });
            }
        }
        for (b, n) in self.batch.iter_mut().zip(ROOM) {
            b.buf.clear();
            b.buf.resize(n * 20, 0.0);
            b.used = 0;
            b.room = None;
        }
        let odd = self.odd as i32 as f32;
        for p in &all {
            let mut n = p.numbers(&self.lay);
            let at = Vector3::new(n[3], n[7], n[11]);
            for s in &p.seats {
                let b = &mut self.batch[s.level];
                n[19] = odd + if s.new { 2.0 } else { 0.0 };
                b.buf[s.slot * 20..s.slot * 20 + 20].copy_from_slice(&n);
                b.used = b.used.max(s.slot + 1);
                b.room = Some(b.room.map_or((at, at), |(l, h)| (l.coord_min(at), h.coord_max(at))));
            }
        }
    }
    /// The middle of the singers at every shrine where some sing, and how many they are.
    pub fn choirs(&self) -> Vec<Vector4> {
        let mut l = vec![Vector4::ZERO; self.lay.shrines.len()];
        for (i, p) in self.p.iter().enumerate() {
            if p.act == SING && p.gone < 0.5 {
                let q = self.place(i);
                l[p.s] += Vector4::new(q.x, q.y, q.z, 1.0);
            }
        }
        l.into_iter().filter(|e| e.w > 0.0).map(|e| Vector4::new(e.x / e.w, e.y / e.w, e.z / e.w, e.w)).collect()
    }
    /// The middle of the group nearest to the first of the people, and how many sing in all.
    pub fn choir(&self) -> Vector4 {
        let l = self.choirs();
        let me = self.folk.first().map_or(Vector2::ZERO, |f| f.at);
        let far = |e: &Vector4| Vector2::new(e.x, e.z).distance_squared_to(me);
        l.iter()
            .min_by(|a, b| far(a).total_cmp(&far(b)))
            .map_or(Vector4::ZERO, |e| Vector4::new(e.x, e.y, e.z, l.iter().map(|e| e.w).sum()))
    }
    /// The middle of all who are so near and do not sing, and how many they are.
    pub fn around(&self, at: Vector3, r: f32) -> Vector4 {
        let mut m = (Vector3::ZERO, 0.0f32);
        for (i, p) in self.p.iter().enumerate() {
            let q = self.place(i);
            if p.act != SING && p.gone < 0.5 && q.distance_squared_to(at) < r * r {
                m.0 += q;
                m.1 += 1.0;
            }
        }
        if m.1 > 0.0 {
            let c = m.0 / m.1;
            Vector4::new(c.x, c.y, c.z, m.1)
        } else {
            Vector4::ZERO
        }
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeCrowd {
    c: Crowd,
    land: Option<Gd<NativeTerrain>>,
    level: f32,
    base: Base<RefCounted>,
}
#[godot_api]
impl IRefCounted for NativeCrowd {
    fn init(base: Base<RefCounted>) -> Self {
        Self { c: Crowd::new(0, 0.0), land: None, level: f32::NEG_INFINITY, base }
    }
}
#[godot_api]
impl NativeCrowd {
    /// wave: seconds from the first row to the last when they copy something.
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>, seed: i64, wave: f32) {
        self.c = Crowd::new(seed, wave);
        self.land = Some(land);
    }
    /// count: how many there are, ten at each of these places. seen: how many the player wants to see. A lower number thins out all shrines alike.
    #[func]
    fn gather(&mut self, count: i64, seen: i64, shrines: PackedVector2Array) {
        self.c.gather(count, seen, shrines.as_slice());
        if let Some(land) = self.land.as_ref() {
            let land = land.bind();
            self.c.banks(&|x, z| land.height(x, z));
        }
    }
    /// How high the water stands. They wade through it, up to the breast at most, and nobody stays there.
    #[func]
    fn water(&mut self, level: f32) {
        self.level = level;
        self.c.water(level);
    }
    /// The same in the flood, which rises to them: see `Crowd::flood`. rain: when it began, by the clock of `step`. rise: [seconds of rain, how high the water stands then].
    #[func]
    fn flood(&mut self, level: f32, rain: f64, rise: PackedVector2Array, ark: Vector2) {
        self.level = level;
        let Some(land) = self.land.as_ref() else { return };
        let land = land.bind();
        let l: Vec<(f32, f32)> = rise.as_slice().iter().map(|p| (p.x, p.y)).collect();
        self.c.flood(level, rain, &l, ark.is_finite().then_some(ark), &|x, z| land.height(x, z));
    }
    /// What nobody of them stands on: [x, y, size] in tiles for each building near a shrine.
    #[func]
    fn solid(&mut self, tiles: PackedInt32Array) {
        self.c.solid(tiles.as_slice());
    }
    /// What they may cross and never stay on, streams and tracks, in the same way. All that lies under water comes to it.
    #[func]
    fn paths(&mut self, tiles: PackedInt32Array) {
        self.c.paths(tiles.as_slice());
    }
    /// lead: the peer they walk behind, 0 nobody. from: whose tens come along, as places in the list of `gather`.
    #[func]
    fn follow(&mut self, lead: i64, from: PackedInt32Array) {
        self.c.follow(lead, from.as_slice());
    }
    /// The `way` of the host's hello, for whoever joins in the middle. After `follow`.
    #[func]
    fn trail(&mut self, way: PackedVector2Array) {
        self.c.trail(way.as_slice());
    }
    #[func]
    fn alarm(&mut self, on: bool) {
        self.c.alarm(on);
    }
    #[func]
    fn dark(&mut self, on: bool) {
        self.c.dark(on);
    }
    #[func]
    fn sing(&mut self, on: bool) {
        self.c.sing(on);
    }
    /// Up to n who are at their shrine carry something there and go home again.
    #[func]
    fn haul(&mut self, n: i64, to: Vector2) {
        self.c.haul(n, to);
    }
    #[func]
    fn bring(&mut self, n: i64, to: Vector2) {
        self.c.bring(n, to);
    }
    /// now: the host's time in seconds. leader: where the one they follow is as you see them, act: what they do, one of the acts above. people: everybody on foot, you first.
    #[func]
    fn step(&mut self, dt: f32, now: f64, leader: Vector3, yaw: f32, act: i64, people: PackedVector3Array) {
        let land = self.land.as_ref().map(|l| l.bind());
        self.c.step(dt, now, leader, yaw, act, people.as_slice(), &|x, z| {
            land.as_ref().map_or(0.0, |l| l.height(x, z).max(self.level - WADE))
        });
    }
    #[func]
    fn clear(&mut self, at: Vector2, r: f32) {
        self.c.clear(at, r);
    }
    /// For the buffer of a MultiMesh with colours and custom data, see `Crowd::picture`. room: for how many it is made, 0: just as many as there are.
    #[func]
    fn picture(&self, room: i64) -> PackedFloat32Array {
        let mut v = self.c.picture();
        if room > 0 {
            v.resize(room as usize * 20, 0.0);
        }
        PackedFloat32Array::from(v)
    }
    /// Once per drawn world, after `step`: who gets which body, seen from there. Then `buffer`, `used` and `room` for each of the bodies, 0 full, 1 plain, 2 for shadows only, and `odd` for the shader.
    #[func]
    fn show(&mut self, eye: Vector3, ahead: Vector3, wide: f32, near: f32, shade: f32) {
        self.c.show(View { eye, ahead, wide, near, shade });
    }
    #[func]
    fn buffer(&self, level: i64) -> PackedFloat32Array {
        self.c
            .batch
            .get(level as usize)
            .map_or(PackedFloat32Array::new(), |b| PackedFloat32Array::from(b.buf.as_slice()))
    }
    #[func]
    fn used(&self, level: i64) -> i64 {
        self.c.batch.get(level as usize).map_or(0, |b| b.used as i64)
    }
    /// The box round all of them who have that body, with whatever they stretch out.
    #[func]
    fn room(&self, level: i64) -> Aabb {
        self.c.batch.get(level as usize).and_then(|b| b.room).map_or(Aabb::default(), |(l, h)| {
            let l = l - Vector3::new(2.2, 0.6, 2.2);
            Aabb::new(l, h + Vector3::new(2.2, 2.6, 2.2) - l)
        })
    }
    /// How many are still seen a little though their shrine is gone.
    #[func]
    fn leaving(&self) -> i64 {
        self.c.going.len() as i64
    }
    #[func]
    fn odd(&self) -> i64 {
        self.c.odd as i64
    }
    #[func]
    fn holds(level: i64) -> i64 {
        ROOM.get(level as usize).map_or(0, |n| *n as i64)
    }
    /// Where somebody stands and looks, smaller while they come or go.
    #[func]
    fn stand(&self, i: i64) -> Transform3D {
        self.c.p.get(i as usize).map_or(Transform3D::IDENTITY, |p| {
            let n = p.numbers(&self.c.lay);
            Transform3D::new(
                Basis::from_rows(
                    Vector3::new(n[0], n[1], n[2]),
                    Vector3::new(n[4], n[5], n[6]),
                    Vector3::new(n[8], n[9], n[10]),
                ),
                Vector3::new(n[3], n[7], n[11]),
            )
        })
    }
    #[func]
    fn count(&self) -> i64 {
        self.c.count() as i64
    }
    #[func]
    fn place(&self, i: i64) -> Vector3 {
        self.c.place(usize::try_from(i).unwrap_or(usize::MAX))
    }
    #[func]
    fn act_of(&self, i: i64) -> i64 {
        self.c.act_of(usize::try_from(i).unwrap_or(usize::MAX)) as i64
    }
    #[func]
    fn choir(&self) -> Vector4 {
        self.c.choir()
    }
    #[func]
    fn choirs(&self) -> PackedVector4Array {
        PackedVector4Array::from(self.c.choirs())
    }
    #[func]
    fn around(&self, at: Vector3, r: f32) -> Vector4 {
        self.c.around(at, r)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const WAVE: f32 = 1.5;
    const DT: f32 = 1.0 / 60.0;
    const NONE: Vector3 = Vector3::ZERO;
    const ACTS: usize = CALL as usize + 1;
    fn flat(_: f32, _: f32) -> f32 {
        0.0
    }
    fn hilly(x: f32, z: f32) -> f32 {
        (x * 0.05).sin() * 3.0 + (z * 0.04).cos() * 2.0
    }
    fn grid(n: usize, gap: f32) -> Vec<Vector2> {
        (0..n).map(|i| Vector2::new((i % 8) as f32 * gap, (i / 8) as f32 * gap)).collect()
    }
    fn xz(v: Vector3) -> Vector2 {
        Vector2::new(v.x, v.z)
    }
    fn v3(p: Vector2) -> Vector3 {
        Vector3::new(p.x, 0.0, p.y)
    }
    /// Steps of a sixtieth for so many seconds from `now` on, with somebody who stands there and does this. Gives back what time it is then.
    fn stay(c: &mut Crowd, now: f64, seconds: f32, at: Vector2, act: i64) -> f64 {
        let n = (seconds / DT).round() as i32;
        for k in 0..n {
            c.step(DT, now + (k as f64 + 1.0) * DT as f64, v3(at), 0.0, act, &[v3(at)], &flat);
        }
        now + n as f64 * DT as f64
    }
    /// The same while they walk there.
    fn lead(c: &mut Crowd, now: f64, a: Vector2, b: Vector2, v: f32, act: i64) -> f64 {
        let n = (a.distance_to(b) / v / DT).ceil() as i32;
        let yaw = yaw_of(b - a);
        for k in 1..=n {
            let p = v3(a.lerp(b, k as f32 / n as f32));
            c.step(DT, now + k as f64 * DT as f64, p, yaw, act, &[p], &flat);
        }
        now + n as f64 * DT as f64
    }
    /// Fifty who stand in their rows behind somebody at (0, 0) who looks to -y, as they do after a walk.
    fn behind() -> (Crowd, f64) {
        let mut c = Crowd::new(7, WAVE);
        c.gather(50, 240, &grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 34.0)).collect::<Vec<_>>());
        c.follow(1, &[0, 1, 2, 3, 4]);
        let t = lead(&mut c, 100.0, Vector2::new(0.0, 40.0), Vector2::ZERO, 1.8, 1);
        let t = stay(&mut c, t, 12.0, Vector2::ZERO, 0);
        (c, t)
    }
    fn row(c: &Crowd, i: usize) -> usize {
        c.p[i].slot.unwrap() / COLUMNS
    }
    fn still(c: &Crowd) -> usize {
        (0..c.count()).filter(|&i| !matches!(c.act_of(i), WALK | RUN)).count()
    }

    /// The ten of a shrine stand, sing and walk together, so no two of them wear the same.
    #[test]
    fn crowd_robes() {
        let (c, _) = behind();
        let v = c.picture();
        let robe = |i: usize| (v[i * 20 + 12] * 12.0).round() as i32;
        let mut all = std::collections::HashSet::new();
        for i in 0..50 {
            all.insert(robe(i));
            for k in i + 1..50 {
                if c.p[i].s == c.p[k].s {
                    assert!(robe(i) != robe(k), "{i} and {k} wear the same");
                }
            }
        }
        assert!(all.len() >= 10, "{all:?}");
        // behind whoever they follow nobody has the same beside them or right before them either, wherever the shrines stand
        for k in 0..60 {
            let mut c = Crowd::new(4, WAVE);
            c.gather(50, 50, &grid(5, 9.0).iter().map(|p| *p + Vector2::new(k as f32 * 7.0, 0.0)).collect::<Vec<_>>());
            c.follow(1, &[0, 1, 2, 3, 4]);
            c.step(DT, 0.0, NONE, 0.0, 0, &[], &flat);
            let mut l = [0; 50];
            for p in &c.p {
                l[p.slot.unwrap()] = p.robe;
            }
            for j in 0..50 {
                assert!(j % COLUMNS == 0 || l[j] != l[j - 1], "side by side");
                assert!(j < COLUMNS || l[j] != l[j - COLUMNS], "one behind the other, world {k}");
            }
        }
    }
    /// Twenty who carry something round the corner of a shrine do not walk inside of each other.
    #[test]
    fn crowd_beside() {
        let shrines = grid(5, 12.0);
        let mut tiles = vec![];
        for p in &shrines {
            tiles.extend([(p.x / 2.0) as i32 - 1, (p.y / 2.0) as i32 - 1, 3]);
        }
        let mut c = Crowd::new(4, WAVE);
        c.solid(&tiles);
        c.gather(50, 50, &shrines);
        c.follow(1, &[0, 1, 2, 3, 4]);
        let at = shrines[0] + Vector2::new(0.0, 9.0);
        let mut t = 0.0;
        let mut go = |c: &mut Crowd, s: f32| {
            let mut worst = (0usize, 0usize);
            for _ in 0..(s / DT) as i32 {
                t += DT as f64;
                c.step(DT, t, v3(at), 0.0, 0, &[], &flat);
                let l: Vec<Vector2> = (0..50).filter(|&i| c.act_of(i) == CARRY).map(|i| xz(c.place(i))).collect();
                for (i, a) in l.iter().enumerate() {
                    for b in &l[i + 1..] {
                        worst.0 += (a.distance_to(*b) < 0.3) as usize;
                        worst.1 += 1;
                    }
                }
            }
            worst
        };
        go(&mut c, 20.0);
        c.bring(20, shrines[0] - Vector2::new(0.0, 40.0));
        let (inside, all) = go(&mut c, 25.0);
        println!("inside of each other: {inside} of {all}");
        assert!(all > 1000);
        assert!((inside as f32) < 0.01 * all as f32, "{inside} of {all}");
    }
    /// Whose shrine is new fades in and whose is gone fades out, and nobody else changes. Only whoever is there from the beginning stands there at once.
    #[test]
    fn crowd_fades() {
        let mut c = Crowd::new(4, WAVE);
        let l = grid(6, 14.0);
        c.gather(50, 240, &l[..5]);
        let all = |c: &Crowd| {
            c.p.iter().chain(&c.going).map(|p| (p.own, 1.0 - p.gone)).collect::<std::collections::HashMap<u64, f32>>()
        };
        let mut t = 5.0;
        let mut go = |c: &mut Crowd, n: i32, limit: f32| {
            let mut was = all(c);
            for _ in 0..n {
                t += DT as f64;
                c.step(DT, t, NONE, 0.0, 0, &[], &flat);
                let now = all(c);
                for (k, v) in &now {
                    let o = was.get(k).copied().unwrap_or(0.0);
                    assert!((v - o).abs() <= limit, "from {o} to {v} in one picture");
                }
                for (k, o) in &was {
                    assert!(now.contains_key(k) || *o <= limit, "somebody who was {o} there is gone");
                }
                was = now;
            }
        };
        go(&mut c, 1, 1.0);
        assert!(c.p.iter().all(|p| p.gone == 0.0), "there from the beginning");
        c.gather(60, 240, &l);
        go(&mut c, 60, DT / FADE + 1e-4);
        assert!(c.p.len() == 60 && c.p.iter().all(|p| p.gone == 0.0), "ten more");
        c.gather(50, 240, &l[1..]);
        assert_eq!(c.going.len(), 10);
        go(&mut c, 60, DT / FADE + 1e-4);
        assert!(c.going.is_empty() && c.p.len() == 50);
        c.gather(0, 240, &[]);
        go(&mut c, 20, DT / FADE + 1e-4);
        c.gather(50, 240, &l[1..]);
        go(&mut c, 60, 1.0);
        let mut c = Crowd::new(4, WAVE);
        c.step(DT, 1.0, NONE, 0.0, 0, &[], &flat);
        c.gather(10, 240, &l[..1]);
        c.step(DT, 1.1, NONE, 0.0, 0, &[], &flat);
        assert!(c.p.iter().all(|p| p.gone > 0.9), "nor do the first ones of a world stand there all at once");
    }
    /// Everybody who is seen is drawn once, whatever comes, goes and turns, and from one picture to the next a place in a buffer belongs to the same person.
    #[test]
    fn crowd_seats() {
        let l = grid(24, 11.0);
        let mut c = Crowd::new(4, WAVE);
        c.gather(230, 240, &l[..23]);
        let mut last: [Vec<f32>; LEVELS] = Default::default();
        let mut wide = [0usize; LEVELS];
        let mut moves = 0;
        let mut level = std::collections::HashMap::new();
        for k in 0..1800 {
            let t = k as f64 * DT as f64;
            if k == 500 {
                c.gather(240, 240, &l);
            }
            if k == 900 {
                c.gather(230, 240, &l[1..]);
            }
            if k == 1300 {
                c.gather(120, 120, &l[1..]);
            }
            c.step(DT, 50.0 + t, NONE, 0.0, 0, &[], &flat);
            let a = t as f32 * 0.35;
            let eye = Vector3::new(38.0 + 45.0 * a.cos(), 2.0, 12.0 + 45.0 * (a * 1.7).sin());
            let ahead = Vector3::new(-(a * 1.3).sin(), 0.0, -(a * 1.3).cos());
            let cut = k % 600 == 0;
            let eye = if k >= 600 { eye + Vector3::new(0.0, (k / 600) as f32 * 9.0, 0.0) } else { eye };
            c.show(View { eye, ahead, wide: 0.9, near: 12.0, shade: 60.0 });
            for (b, batch) in c.batch.iter().enumerate() {
                let need = c.p.iter().chain(&c.going).filter(|p| p.seats.iter().any(|s| s.level == b)).count();
                wide[b] += batch.used - need.min(batch.used);
                if !cut {
                    for slot in 0..batch.used {
                        let n = &batch.buf[slot * 20..slot * 20 + 20];
                        if n[5] == 0.0 || n[19] >= 2.0 {
                            continue;
                        }
                        let o = &last[b][slot * 20..slot * 20 + 20];
                        let far = Vector2::new(n[3] - o[3], n[11] - o[11]).length();
                        assert!(
                            o[5] > 0.0 && far < 0.36,
                            "picture {k}, body {b}, place {slot}: {far} m in one picture"
                        );
                        assert!(n[12..14] == o[12..14], "somebody else");
                    }
                }
                last[b] = batch.buf.clone();
            }
            for p in c.p.iter().chain(&c.going) {
                let shown: Vec<_> = p.seats.iter().filter(|s| !s.new).collect();
                let light = shown.iter().filter(|s| s.level < LEVELS - 1).count();
                let dark = shown.len() - light;
                assert!(light < 2 && dark < 2, "drawn twice");
                let q = p.at + p.off;
                let d = Vector3::new(q.x, 0.9, q.y) - eye;
                let along = d.dot(ahead);
                if p.gone < 0.9 && along > 0.0 && (d.length_squared() - along * along).max(0.0).sqrt() < along * 0.9 {
                    assert_eq!(light, 1, "picture {k}: not drawn, {p:?}", p = p.seats);
                }
                if p.gone < 0.9 && d.length() < 57.0 {
                    assert_eq!(dark, 1, "no shadow");
                }
                if let Some(s) = shown.iter().find(|s| s.level < LEVELS - 1) {
                    if level.insert(p.own, s.level).is_some_and(|o| o != s.level) {
                        moves += 1;
                    }
                }
            }
        }
        println!("{moves} changes of body, {wide:?} empty places in 1800 pictures");
        assert!(moves > 100);
        assert!(wide.iter().all(|w| *w <= 1800), "no more than one at a time: {wide:?}");
    }
    /// While people play at a shrine nobody is seen there. The others go on as if nothing were, and they come back.
    #[test]
    fn crowd_clear() {
        let mut c = Crowd::new(3, WAVE);
        let l = grid(4, 60.0);
        c.gather(40, 240, &l);
        let mut t = 0.0;
        let mut go = |c: &mut Crowd, s: f32| {
            for _ in 0..(s / DT) as i32 {
                t += DT as f64;
                c.step(DT, t, NONE, 0.0, 0, &[], &flat);
            }
        };
        go(&mut c, 5.0);
        let size = |c: &Crowd| -> Vec<f32> { c.picture().chunks(20).map(|r| r[5]).collect() };
        assert!(size(&c).iter().all(|k| *k == 1.0));
        let acts: Vec<u8> = (0..40).map(|i| c.act_of(i)).collect();
        assert!(c.around(v3(l[0]), 25.0).w > 3.0);
        c.clear(l[0], 25.0);
        go(&mut c, 0.3);
        let k = size(&c);
        assert!(k.iter().any(|k| *k > 0.2 && *k < 0.8), "they go from one picture to the next");
        go(&mut c, 0.5);
        for (i, k) in size(&c).into_iter().enumerate() {
            assert_eq!(k, (xz(c.place(i)).distance_to(l[0]) >= 25.0) as i32 as f32, "{i}");
        }
        assert_eq!(c.picture().len(), 800);
        assert_eq!(c.around(v3(l[0]), 25.0).w, 0.0);
        assert!((0..40).filter(|&i| c.act_of(i) == acts[i]).count() > 30);
        c.clear(l[0], 0.0);
        go(&mut c, 0.8);
        assert!(size(&c).iter().all(|k| *k == 1.0));
        c.sing(true);
        go(&mut c, 150.0);
        let all = c.choirs();
        assert_eq!((all.len(), all.iter().map(|e| e.w).sum::<f32>()), (4, 40.0));
        assert_eq!(c.choir().w, 40.0);
    }
    #[test]
    fn crowd_same() {
        let shrines = grid(12, 40.0);
        let mut all = [Crowd::new(3, WAVE), Crowd::new(3, WAVE)];
        for c in &mut all {
            c.gather(120, 240, &shrines);
            c.solid(&[10, 10, 3, 30, 1, 2]);
            c.follow(5, &[0, 1]);
            let mut t = 50.0;
            for k in 0..600 {
                t += DT as f64;
                let p = Vector3::new(k as f32 * 0.05, 0.0, 8.0);
                c.step(DT, t, p, -1.57, 1, &[p, Vector3::new(40.0, 0.0, 5.0)], &hilly);
                if k == 300 {
                    c.bring(8, Vector2::new(0.0, 30.0));
                }
            }
        }
        for i in 0..120 {
            assert!(all[0].place(i).distance_to(all[1].place(i)) < 0.001, "{i} is somewhere else");
            assert_eq!(all[0].act_of(i), all[1].act_of(i));
        }
        let (mut old, mut new) = (Crowd::new(3, WAVE), Crowd::new(3, WAVE));
        for c in [&mut old, &mut new] {
            c.gather(120, 240, &shrines);
            c.solid(&[10, 10, 3, 30, 1, 2]);
        }
        let mut acts = [0; ACTS];
        let mut worst = 0.0f32;
        for k in 1..=6000 {
            old.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &hilly);
            if k % 600 == 0 {
                let mut late = Crowd::new(3, WAVE);
                late.gather(120, 240, &shrines);
                late.solid(&[10, 10, 3, 30, 1, 2]);
                late.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &hilly);
                for i in 0..120 {
                    worst = worst.max(late.place(i).distance_to(old.place(i)));
                    assert_eq!(late.act_of(i), old.act_of(i), "{i} at {k}");
                    acts[old.act_of(i) as usize] += 1;
                }
            }
        }
        new.step(0.1, 600.0, NONE, 0.0, 0, &[], &hilly);
        for i in 0..120 {
            worst = worst.max(new.place(i).distance_to(old.place(i)));
        }
        assert!(worst < 0.001, "who comes later sees them {worst} m away");
        println!("at their shrines: {acts:?}");
        for a in [STAND, WALK, SIT, TALK] {
            assert!(acts[a as usize] > 60, "{acts:?}");
        }
    }
    /// They never jump, whatever happens at once.
    #[test]
    fn crowd_smooth() {
        let shrines = grid(8, 30.0);
        let mut c = Crowd::new(1, WAVE);
        c.gather(80, 240, &shrines);
        let mut last: FxHashMap<u64, Vector3> = FxHashMap::default();
        let mut worst = 0.0f32;
        let mut at = Vector2::ZERO;
        for k in 0..12000 {
            match k {
                1200 => c.follow(4, &[0, 1, 2]),
                2400 => c.gather(90, 240, &grid(9, 30.0)),
                3000 => c.bring(9, Vector2::new(60.0, -20.0)),
                5400 => c.follow(0, &[]),
                6600 => c.sing(true),
                8400 => c.sing(false),
                9600 => c.alarm(true),
                10800 => c.alarm(false),
                _ => {}
            }
            at.x += if (1200..5400).contains(&k) { 0.04 } else { 0.0 };
            c.step(DT, 300.0 + k as f64 * DT as f64, v3(at), -1.57, 1, &[v3(at)], &flat);
            let now: FxHashMap<u64, Vector3> = (0..c.count()).map(|i| (c.p[i].own, c.place(i))).collect();
            assert_eq!(now.len(), c.count());
            for (who, b) in &now {
                if let Some(a) = last.get(who) {
                    worst = worst.max(a.distance_to(*b) / DT);
                }
            }
            last = now;
        }
        println!("fastest: {worst} m/s");
        assert!(worst < HASTE + 6.0, "somebody moves at {worst} m/s");
    }
    #[test]
    fn crowd_seen() {
        let shrines = grid(24, 30.0);
        let mut c = Crowd::new(1, WAVE);
        c.gather(240, 60, &shrines);
        c.step(DT, 5.0, NONE, 0.0, 0, &[], &flat);
        assert_eq!(c.count(), 60);
        for s in 0..24 {
            let n = c.p.iter().filter(|p| p.s == s).count();
            assert!((2..=3).contains(&n), "{n} at shrine {s}");
        }
        assert_eq!(c.picture().len(), 1200);
        let was: Vec<_> = (0..60).map(|i| c.place(i)).collect();
        c.gather(240, 240, &shrines);
        c.step(0.0, 5.0, NONE, 0.0, 0, &[], &flat);
        assert_eq!(c.count(), 240);
        for i in 0..48 {
            assert!(c.place(i).distance_to(was[i]) < 0.01, "more of them, and {i} is elsewhere");
        }
        c.gather(240, 0, &shrines);
        assert_eq!(c.count(), 0);
        assert!(c.picture().is_empty());
    }
    #[test]
    fn crowd_wave() {
        let (mut c, t) = behind();
        assert_eq!(still(&c), 50, "they do not come to rest");
        let mut when = [f32::MAX; 10];
        let mut latest = [0.0f32; 10];
        let mut seen = [false; 50];
        for k in 0..150 {
            let u = (k + 1) as f32 * DT;
            c.step(DT, t + u as f64, NONE, 0.7, KNEEL as i64, &[NONE], &flat);
            for i in 0..50 {
                if !seen[i] && c.act_of(i) == KNEEL {
                    seen[i] = true;
                    let r = row(&c, i);
                    when[r] = when[r].min(u);
                    latest[r] = latest[r].max(u);
                }
            }
        }
        assert!(seen.iter().all(|s| *s), "somebody does not kneel");
        println!("rows kneel after {when:?}");
        assert!(latest[0] <= 0.15, "{}", latest[0]);
        assert!(when[9] >= 1.4 && latest[9] <= 1.6, "{} {}", when[9], latest[9]);
        for r in 1..10 {
            assert!(when[r] > latest[r - 1], "row {r} is too early");
        }
        for i in 0..50 {
            assert!(wrap(c.p[i].yaw - 0.7).abs() < 0.02, "{i} looks elsewhere");
        }
        let t = stay(&mut c, t + 2.5, 2.0, Vector2::ZERO, TALK as i64);
        assert!((0..50).all(|i| c.act_of(i) == STAND), "what only they do is not asked of them");
        for a in [SIT, super::WAVE, super::BOW, CALL, LIE, HANDS, SNEAK] {
            stay(&mut c, t, 2.0, Vector2::ZERO, a as i64);
            assert!((0..50).all(|i| c.act_of(i) == a), "act {a}");
        }
        let mut hops = [0; 50];
        let mut high = [0.0f32; 50];
        for k in 0..180 {
            let a = if k < 20 { JUMP } else { STAND };
            c.step(DT, t + k as f64 * DT as f64, NONE, 0.0, a as i64, &[NONE], &flat);
            for i in 0..50 {
                high[i] = high[i].max(c.place(i).y);
                hops[i] += (c.act_of(i) == JUMP) as i32;
            }
        }
        assert!(
            high.iter().all(|h| (0.3..0.7).contains(h)) && hops.iter().all(|h| *h > 0 && *h < 60),
            "{high:?} {hops:?}"
        );
    }
    #[test]
    fn crowd_signs() {
        // A sign runs through its drawings once and stays on the last, the same for everybody: neither a random drawing to begin with nor round again.
        let (mut c, t) = behind();
        let at = t + 2.0;
        c.step(DT, t + DT as f64, NONE, 0.0, CHEER as i64, &[NONE], &flat);
        let t = stay(&mut c, t + DT as f64, 1.6, Vector2::ZERO, CHEER as i64);
        assert!((0..50).all(|i| c.act_of(i) == CHEER));
        let drawing = |c: &Crowd, i: usize| c.p[i].row as usize - CHEER as usize * POSES;
        for i in (0..50).filter(|&i| row(&c, i) == 0) {
            assert!((14..=22).contains(&drawing(&c, i)), "the first row is far into it: {}", drawing(&c, i));
        }
        stay(&mut c, t.max(at), 4.0, Vector2::ZERO, CHEER as i64);
        assert!((0..50).all(|i| drawing(&c, i) == POSES - 1), "it stays on the last drawing");
    }
    #[test]
    fn crowd_walls() {
        let shrines = grid(40, 26.0);
        let mut tiles = vec![];
        for (i, p) in shrines.iter().enumerate() {
            let (x, y) = ((p.x / 2.0) as i32, (p.y / 2.0) as i32);
            tiles.extend([x - 1, y - 1, 2]);
            for k in 0..6 {
                let a = rnd(i as u64, k, 1) * TAU;
                let r = 3.0 + 4.0 * rnd(i as u64, k, 2);
                tiles.extend([x + (a.cos() * r) as i32, y + (a.sin() * r) as i32, 1 + (k % 3) as i32]);
            }
        }
        let mut c = Crowd::new(9, WAVE);
        c.gather(400, 400, &shrines);
        c.solid(&tiles);
        let (mut rest, mut walk, mut inside, mut ran) = (0, 0, 0, 0);
        for k in 0..6000 {
            c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
            for i in 0..400 {
                let on = c.lay.solid.on(xz(c.place(i)));
                if matches!(c.act_of(i), WALK | RUN) {
                    ran += (c.act_of(i) == RUN) as i32;
                    walk += 1;
                    inside += on as i32;
                } else {
                    rest += 1;
                    assert!(!on, "{i} stands in a building at {k}");
                }
            }
        }
        println!("{rest} at rest, of {walk} on their way {inside} in a building and {ran} at a run");
        assert!((inside as f32) < 0.06 * walk as f32 && (ran as f32) < 0.01 * walk as f32);
        c.sing(true);
        for k in 6000..7200 {
            c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
        }
        for i in 0..400 {
            assert_eq!(c.act_of(i), SING);
            let p = xz(c.place(i));
            let d = p.distance_to(shrines[c.p[i].s]);
            assert!(!c.lay.solid.on(p) && d > 3.5 && d < 17.0, "{i} sings {d} m away");
        }
    }
    /// Whoever they follow walks round a corner, and they do not cut it through the house.
    #[test]
    fn crowd_corner() {
        let mut c = Crowd::new(4, WAVE);
        c.gather(50, 240, &grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 60.0)).collect::<Vec<_>>());
        c.solid(&[2, 2, 8]);
        c.follow(1, &[0, 1, 2, 3, 4]);
        let mut t = 10.0;
        let mut inside = 0;
        let mut all = 0;
        let way = [(0.0, 60.0), (0.0, 0.0), (24.0, 0.0), (24.0, 30.0)].map(|(x, y)| Vector2::new(x, y));
        for w in way.windows(2) {
            let n = (w[0].distance_to(w[1]) / 2.0 / DT) as i32;
            for k in 0..n {
                t += DT as f64;
                let p = v3(w[0].lerp(w[1], k as f32 / n as f32));
                c.step(DT, t, p, 0.0, 1, &[p], &flat);
                for i in 0..50 {
                    all += 1;
                    inside += c.lay.solid.on(xz(c.place(i))) as i32;
                }
            }
        }
        stay(&mut c, t, 12.0, way[3], 0);
        println!("{inside} of {all} in a building");
        assert!((inside as f32) < 0.01 * all as f32);
        assert_eq!(still(&c), 50);
        for i in 0..50 {
            assert!(xz(c.place(i)).distance_to(way[3]) < 14.5 && !c.lay.solid.on(xz(c.place(i))));
        }
    }
    #[test]
    fn crowd_way() {
        let (mut c, t) = behind();
        let home: Vec<_> = (0..50).map(|i| xz(c.place(i))).collect();
        let mut nearest = f32::MAX;
        let mut most = 0.0f32;
        for (x0, x1, z0, z1) in [(0.3, 0.3, -4.0, 18.0), (-8.0, 8.0, 6.0, 8.0), (1.0, -1.0, 18.0, -4.0)] {
            let (a, b) = (Vector2::new(x0, z0), Vector2::new(x1, z1));
            let n = (a.distance_to(b) / 3.0 / DT) as i32;
            for k in 0..=n {
                let p = v3(a.lerp(b, k as f32 / n as f32));
                c.step(DT, t, NONE, 0.0, 0, &[NONE, p], &flat);
                for i in 0..50 {
                    let q = xz(c.place(i));
                    nearest = nearest.min(q.distance_to(xz(p)));
                    most = most.max(q.distance_to(home[i]));
                }
            }
            for _ in 0..120 {
                c.step(DT, t, NONE, 0.0, 0, &[NONE, Vector3::new(60.0, 0.0, 0.0)], &flat);
            }
            for i in 0..50 {
                assert!(xz(c.place(i)).distance_to(home[i]) < 0.1, "{i} does not come back");
            }
        }
        println!("nearest {nearest} m, furthest aside {most} m");
        assert!(nearest >= 0.35, "somebody is in the way: {nearest}");
        assert!(most <= 0.9 + 1e-3, "{most}");
    }
    #[test]
    fn crowd_bring() {
        let (mut c, t) = behind();
        let home: Vec<_> = (0..50).map(|i| xz(c.place(i))).collect();
        let to = Vector2::new(20.0, 6.0);
        c.bring(20, to);
        let mut t = stay(&mut c, t, 1.0, Vector2::ZERO, 0);
        let away = |c: &Crowd| (0..50).filter(|&i| matches!(c.p[i].does, Does::Brings(_))).collect::<Vec<_>>();
        let gone = away(&c);
        assert_eq!(gone.len(), 20);
        assert!(gone.iter().all(|&i| row(&c, i) >= 6 && c.act_of(i) == CARRY), "the last ones go");
        let v = c.picture();
        for i in 0..50 {
            assert_eq!(v[i * 20 + 14], if gone.contains(&i) { 0.25 } else { 0.0 });
        }
        c.bring(20, to);
        assert_eq!(away(&c).len(), 40, "others go, not the same again");
        assert_eq!(c.p.iter().filter(|p| p.does == Does::Follows).count(), 10);
        c.bring(20, to);
        assert_eq!(away(&c).len(), 50);
        let mut near = [f32::MAX; 50];
        for _ in 0..3600 {
            t += DT as f64;
            c.step(DT, t, NONE, 0.0, 0, &[NONE], &flat);
            for i in 0..50 {
                near[i] = near[i].min(xz(c.place(i)).distance_to(to));
            }
        }
        assert!(near.iter().all(|d| *d < 1.1), "{near:?}");
        for i in 0..50 {
            assert!(xz(c.place(i)).distance_to(home[i]) < 0.1, "{i} is not back in its row");
            assert_eq!(c.act_of(i), STAND);
        }
    }
    /// Up to so many from the shrines nearest to it, with a basket there and without one back. An alarm or a call to follow somebody ends it, darkness only holds them.
    #[test]
    fn crowd_haul() {
        let shrines = [Vector2::ZERO, Vector2::new(300.0, 0.0), Vector2::new(0.0, -140.0)];
        let to = Vector2::new(40.0, 4.0);
        let made = || {
            let mut c = Crowd::new(5, WAVE);
            c.gather(30, 240, &shrines);
            let t = stay(&mut c, 500.0, 1.0, Vector2::new(900.0, 0.0), 0);
            (c, t)
        };
        let away = |c: &Crowd| (0..c.count()).filter(|&i| matches!(c.p[i].does, Does::Hauls(_))).collect::<Vec<_>>();
        let out = Vector2::new(900.0, 0.0);
        let (mut c, t) = made();
        c.haul(6, to);
        let l = away(&c);
        assert_eq!(l.len(), 6);
        assert!(l.iter().all(|&i| c.p[i].s == 0), "the nearest shrine first");
        let t = stay(&mut c, t, 1.0, out, 0);
        assert!(l.iter().all(|&i| c.act_of(i) == CARRY));
        let v = c.picture();
        for i in 0..30 {
            assert_eq!(v[i * 20 + 14], if l.contains(&i) { 0.25 } else { 0.0 });
        }
        c.haul(100, to);
        let all = away(&c);
        assert!(all.len() > 20 && l.iter().all(|i| all.contains(i)), "everybody at home, and nobody twice");
        let mut near = [f32::MAX; 30];
        let mut t = t;
        for _ in 0..(120.0 / DT) as i32 {
            t += DT as f64;
            c.step(DT, t, NONE, 0.0, 0, &[], &flat);
            for i in 0..30 {
                near[i] = near[i].min(xz(c.place(i)).distance_to(to));
            }
        }
        for &i in &all {
            if c.p[i].s != 1 {
                assert!(near[i] < 1.5, "{i} came to {} m", near[i]);
                assert!(!matches!(c.p[i].does, Does::Hauls(_)) && c.act_of(i) != CARRY);
            }
        }
        t = stay(&mut c, t, 400.0, out, 0);
        assert!(
            away(&c).is_empty() && (0..30).all(|i| xz(c.place(i)).distance_to(shrines[c.p[i].s]) < 20.0),
            "and home again"
        );
        c.haul(-3, to);
        c.haul(9, Vector2::new(f32::NAN, 0.0));
        assert!(away(&c).is_empty());
        c.alarm(true);
        c.haul(9, to);
        assert!(away(&c).is_empty(), "nobody goes out in an alarm");
        let _ = t;
        let (mut c, t) = made();
        c.haul(6, to);
        let t = stay(&mut c, t, 3.0, out, 0);
        c.dark(true);
        let at = c.place(away(&c)[0]);
        let k = away(&c)[0];
        let t = stay(&mut c, t, 5.0, out, 0);
        assert!(
            c.place(k).distance_to(at) < 0.05 && c.act_of(k) == CARRY && away(&c).len() == 6,
            "held by the darkness"
        );
        c.haul(9, to);
        assert_eq!(away(&c).len(), 6);
        c.dark(false);
        let t = stay(&mut c, t, 1.0, out, 0);
        assert!(c.place(k).distance_to(at) > 0.5);
        c.alarm(true);
        stay(&mut c, t, 0.1, out, 0);
        assert!(away(&c).is_empty(), "they flee");
        c.alarm(false);
        let (mut c, t) = made();
        c.haul(6, to);
        let t = stay(&mut c, t, 1.0, out, 0);
        c.follow(1, &[0]);
        let t = stay(&mut c, t, 1.0, Vector2::new(5.0, 0.0), 0);
        assert!(
            away(&c).is_empty() && c.p.iter().filter(|p| p.does == Does::Follows).count() == 10,
            "whoever is called goes"
        );
        c.haul(30, to);
        assert!(away(&c).iter().all(|&i| c.p[i].s != 0));
        let _ = t;
        // the flood drives them out of their shrine: then nobody has a basket
        let (mut c, t) = made();
        c.haul(6, to);
        c.flood(1.0, t, &[(0.0, -2.0), (1.0, 5.0)], None, &flat);
        stay(&mut c, t, 4.0, out, 0);
        assert!(away(&c).is_empty(), "up from the water");
        c.haul(6, to);
        assert!(away(&c).is_empty());
        // round what stands there, up to a place right before a wall
        let (mut c, t) = made();
        c.solid(&[20, -6, 16]);
        let to = Vector2::new(38.5, 4.0);
        c.haul(10, to);
        stay(&mut c, t, 60.0, out, 0);
        assert!(away(&c).is_empty());
    }
    #[test]
    fn crowd_alarm() {
        let (mut c, t) = behind();
        c.follow(0, &[]);
        c.alarm(true);
        let mut fast = 0;
        let mut t = t;
        let mut last: Vec<_> = (0..50).map(|i| c.place(i)).collect();
        for _ in 0..1200 {
            t += DT as f64;
            c.step(DT, t, NONE, 0.0, 0, &[], &flat);
            for i in 0..50 {
                let p = c.place(i);
                fast += (c.act_of(i) == RUN) as i32;
                assert!(p.distance_to(last[i]) < 5.6 * DT);
                last[i] = p;
            }
        }
        assert!(fast > 5000, "they run: {fast}");
        for p in &last {
            assert!(c.lay.shrines.iter().any(|s| s.distance_to(xz(*p)) < 4.5), "somebody is out there");
        }
        let calm = stay(
            &mut {
                c.alarm(false);
                c
            },
            t,
            1.0,
            Vector2::ZERO,
            0,
        );
        assert!(calm > t);
    }
    /// Somebody who joins in the middle finds them in their rows, and whoever is left far behind goes home.
    #[test]
    fn crowd_late() {
        let shrines = grid(3, 20.0);
        let mut c = Crowd::new(2, WAVE);
        c.gather(30, 240, &shrines);
        c.follow(3, &[1, 2]);
        let at = Vector2::new(300.0, 80.0);
        stay(&mut c, 400.0, 3.0, at, 0);
        assert_eq!(c.p.iter().filter(|p| p.slot.is_some()).count(), 20);
        for (i, p) in c.p.iter().enumerate() {
            let d = xz(c.place(i)).distance_to(at);
            if p.slot.is_some() {
                assert!(d > 1.5 && d < 7.5, "{i} is {d} m away");
            } else {
                assert!(d > 200.0);
            }
        }
        let gone = at + Vector2::new(240.0, 0.0);
        stay(&mut c, 403.0, 1.0, gone, 0);
        assert!(c.p.iter().all(|p| p.does != Does::Follows), "nobody runs after them for ever");
        c.follow(0, &[]);
        c.follow(3, &[1]);
        assert!(c.p.iter().all(|p| !p.lost));
    }
    #[test]
    fn crowd_finite() {
        let ok = |c: &Crowd| {
            c.picture().iter().all(|v| v.is_finite())
                && c.choir().is_finite()
                && (0..c.count()).all(|i| c.place(i).is_finite())
        };
        let nan = Vector3::new(f32::NAN, 0.0, f32::INFINITY);
        let bad = |_: f32, _: f32| f32::NAN;
        let mut c = Crowd::new(0, WAVE);
        c.step(0.0, 0.0, nan, f32::NAN, -7, &[nan], &flat);
        assert!(ok(&c) && c.count() == 0);
        c.gather(240, 240, &[]);
        c.follow(1, &[0, 5, -1]);
        c.bring(9, Vector2::ZERO);
        c.step(1.0, f64::NAN, nan, 0.0, 99, &[nan], &flat);
        assert!(ok(&c));
        assert_eq!(c.place(77), Vector3::ZERO);
        c.gather(-5, 240, &grid(3, 10.0));
        assert_eq!(c.count(), 0);
        c.gather(30, 240, &[Vector2::ZERO, Vector2::ZERO, Vector2::new(f32::NAN, 1.0)]);
        c.solid(&[0, 0, i32::MAX, i32::MIN, i32::MAX, -4, 3]);
        c.follow(1, &[0, 0, 1, 900]);
        c.bring(-3, Vector2::new(f32::NAN, 0.0));
        c.bring(i64::MAX, Vector2::new(5.0, 5.0));
        c.haul(i64::MAX, Vector2::new(5.0, 5.0));
        for (k, dt) in [0.0f32, 1.0, 0.016, f32::NAN, -1.0, 1e9, 0.0].into_iter().cycle().take(200).enumerate() {
            let p = if k % 3 == 0 { nan } else { Vector3::new(k as f32, 0.0, 0.0) };
            if k == 90 {
                c.sing(true);
            }
            if k == 130 {
                c.alarm(true);
            }
            c.step(
                dt,
                [k as f64, f64::INFINITY, -1e30, 1e30][k % 4],
                p,
                if k % 5 == 0 { f32::NAN } else { 1.0 },
                k as i64 % 14 - 1,
                &[p, nan],
                if k % 7 == 0 { &bad } else { &flat },
            );
            assert!(ok(&c), "step {k}");
        }
    }
    #[test]
    fn crowd_choir() {
        let mut c = Crowd::new(6, WAVE);
        let shrines = grid(2, 60.0);
        c.gather(20, 240, &shrines);
        assert_eq!(c.choir().w, 0.0);
        c.sing(true);
        let t = stay(&mut c, 0.0, 60.0, Vector2::new(50.0, 0.0), 0);
        let v = c.choir();
        assert_eq!(v.w, 20.0);
        assert!(Vector2::new(v.x, v.z).distance_to(shrines[1]) < 8.0, "{v}");
        for i in 0..20 {
            let (p, s) = (xz(c.place(i)), shrines[c.p[i].s]);
            let d = p.distance_to(s);
            assert!((4.9..8.1).contains(&d) && p.y >= s.y);
            assert!(ahead(c.p[i].yaw).dot((s - p) / d) > 0.99);
            assert_eq!(c.picture()[i * 20 + 14], 0.5);
        }
        assert!(t > 59.0);
    }
    /// Seen by somebody who joins during the alarm, or wants to see more of them then, they are spread over all shrines as well.
    #[test]
    fn crowd_alarm_late() {
        let shrines = grid(8, 45.0).iter().map(|p| *p + Vector2::new(-60.0, 30.0)).collect::<Vec<_>>();
        let at = |c: &Crowd| -> Vec<usize> {
            shrines.iter().map(|s| (0..c.count()).filter(|&i| xz(c.place(i)).distance_to(*s) < 4.5).count()).collect()
        };
        let mut c = Crowd::new(5, WAVE);
        c.gather(80, 240, &shrines);
        c.alarm(true);
        stay(&mut c, 100.0, 1.0, Vector2::ZERO, 0);
        assert_eq!(at(&c), [10; 8]);
        let mut c = Crowd::new(5, WAVE);
        c.gather(80, 16, &shrines);
        stay(&mut c, 100.0, 1.0, Vector2::ZERO, 0);
        c.alarm(true);
        let t = stay(&mut c, 101.0, 1.0, Vector2::ZERO, 0);
        c.gather(80, 240, &shrines);
        stay(&mut c, t, 25.0, Vector2::ZERO, 0);
        let n = at(&c);
        assert!(n.iter().sum::<usize>() == 80 && n.iter().all(|n| (7..=13).contains(n)), "{n:?}");
    }
    /// A pilgrim runs at 8.2 m/s. They keep up, and stand in their rows afterwards.
    /// In the darkness nobody goes anywhere or sings, at a shrine or behind somebody, and whoever joins then sees them in the same places. Afterwards all go on without a jump.
    #[test]
    fn crowd_dark() {
        let made = || {
            let mut c = Crowd::new(1, WAVE);
            c.gather(240, 240, &grid(24, 30.0));
            c.follow(4, &[0, 1]);
            c
        };
        let mut c = made();
        let mut now = 1000.0;
        let mut at = Vector2::new(10.0, 10.0);
        for _ in 0..2400 {
            at.x += 1.6 * DT;
            now += DT as f64;
            c.step(DT, now, v3(at), -PI / 2.0, 1, &[], &flat);
        }
        assert!(
            (0..c.count()).any(|i| c.p[i].does == Does::Lives && c.act_of(i) == WALK)
                && (0..c.count()).any(|i| c.p[i].does == Does::Follows && c.act_of(i) == WALK)
        );
        c.dark(true);
        let had: Vec<_> = (0..c.count()).map(|i| c.p[i].at).collect();
        let stop = at;
        let mut late = made();
        late.dark(true);
        late.trail(&(0..40).map(|i| stop - Vector2::new(i as f32 * 0.5, 0.0)).collect::<Vec<_>>());
        late.step(DT, now, v3(at + Vector2::new(15.0, 9.0)), 0.0, 1, &[], &flat);
        for k in 0..600 {
            at.y += 2.0 * DT;
            c.step(DT, now, v3(at), 0.0, 1, &[], &flat);
            late.step(DT, now, v3(at), 0.0, 1, &[], &flat);
            if k > 60 {
                for i in 0..c.count() {
                    assert!(matches!(c.act_of(i), STAND | SIT | TALK), "act {}", c.act_of(i));
                }
            }
        }
        for (i, h) in had.iter().enumerate() {
            assert!(c.p[i].at == *h, "{i} went {}", c.p[i].at.distance_to(*h));
            let d = late.p[i].at.distance_to(*h);
            assert!(d < 1.6, "{i}, {:?}: {d} m from where the others see them", c.p[i].slot);
        }
        assert!(c.choirs().is_empty());
        c.dark(false);
        let mut last = had;
        for _ in 0..1200 {
            now += DT as f64;
            c.step(DT, now, v3(at), 0.0, 0, &[], &flat);
            for (i, h) in last.iter_mut().enumerate() {
                let q = c.p[i].at;
                assert!(q.distance_to(*h) < (HASTE + 1.0) * DT, "{i} jumps {}", q.distance_to(*h));
                *h = q;
            }
        }
        for i in (0..c.count()).filter(|&i| c.p[i].slot.is_some()) {
            assert!(c.p[i].at.distance_to(at) < 14.0 && c.act_of(i) == STAND, "{i} doesn't follow again");
        }
        c.step(DT, now, v3(at), 0.0, JUMP as i64, &[], &flat);
        for _ in 0..12 {
            c.step(DT, now, v3(at), 0.0, JUMP as i64, &[], &flat);
        }
        assert!((0..c.count()).any(|i| c.p[i].high() > 0.0));
        c.dark(true);
        for _ in 0..60 {
            c.step(DT, now, v3(at), 0.0, 0, &[], &flat);
        }
        assert!((0..c.count()).all(|i| c.p[i].high() == 0.0 && c.act_of(i) != JUMP), "nobody stays in the air");
    }
    /// Whom they follow goes up somewhere, and is no longer on foot. They wait in their rows, whatever that one did last, and come along again.
    #[test]
    fn crowd_waits() {
        let mut c = Crowd::new(1, WAVE);
        c.gather(50, 50, &grid(5, 30.0));
        c.follow(4, &[0, 1, 2, 3, 4]);
        let mut now = 0.0;
        let mut at = Vector2::new(10.0, 10.0);
        let up = Vector3::new(f32::INFINITY, f32::INFINITY, f32::INFINITY);
        for _ in 0..3600 {
            at.x += 1.6 * DT;
            now += DT as f64;
            c.step(DT, now, v3(at), -PI / 2.0, 1, &[], &flat);
        }
        for _ in 0..240 {
            now += DT as f64;
            c.step(DT, now, v3(at), -PI / 2.0, KNEEL as i64, &[], &flat);
        }
        assert_eq!(c.act_of(0), KNEEL);
        for _ in 0..300 {
            now += DT as f64;
            c.step(DT, now, up, 0.0, 0, &[], &flat);
        }
        let had: Vec<_> = (0..50).map(|i| c.p[i].at).collect();
        assert!((0..50).all(|i| c.act_of(i) == STAND && c.p[i].does == Does::Follows), "they stand and wait");
        for _ in 0..1800 {
            now += DT as f64;
            c.step(DT, now, up, 0.0, 0, &[], &flat);
        }
        assert!((0..50).all(|i| c.p[i].at == had[i]), "just there");
        at += Vector2::new(0.0, 12.0);
        for _ in 0..1200 {
            now += DT as f64;
            c.step(DT, now, v3(at), 0.0, 0, &[], &flat);
        }
        assert!((0..50).all(|i| c.p[i].at.distance_to(at) < 14.0), "down again: they come");
    }
    /// However long each picture is: after the same time all are in the same place, have jumped as high and gone as far.
    #[test]
    fn crowd_uneven() {
        let run = |steps: &[f32]| {
            let mut c = Crowd::new(1, WAVE);
            c.gather(240, 240, &grid(24, 30.0));
            c.follow(4, &[0, 1, 2]);
            let mut t = 0.0f64;
            let mut k = 0;
            let mut high = 0.0f32;
            let mut air = 0.0;
            let mut seen = vec![];
            let mut fade = 0.0;
            let mut mark = 0;
            while t < 60.0 {
                let dt = steps[k % steps.len()];
                k += 1;
                t += dt as f64;
                let x = t.min(30.0) as f32 * 1.6;
                let act = if t < 30.0 {
                    WALK
                } else if t < 34.0 {
                    STAND
                } else if t < 35.0 {
                    JUMP
                } else {
                    STAND
                };
                if t > 45.0 {
                    c.clear(Vector2::new(48.0, 0.0), 30.0);
                    fade += dt * (c.p[0].gone < 1.0) as i32 as f32;
                }
                c.step(
                    dt,
                    500.0 + t,
                    v3(Vector2::new(x, 0.0)),
                    -PI / 2.0,
                    act as i64,
                    &[v3(Vector2::new(x, 0.0))],
                    &flat,
                );
                high = high.max(c.p[0].high());
                air += dt * (c.p[0].high() > 0.0) as i32 as f32;
                if t >= [15.0, 29.0, 44.0, 59.0][mark.min(3)] && mark < 4 {
                    mark += 1;
                    seen.push((t as f32, c.p.iter().map(|p| p.at).collect::<Vec<_>>()));
                }
            }
            (seen, high, air, fade)
        };
        let (a, high, air, fade) = run(&[DT]);
        let (b, high2, air2, fade2) = run(&[0.008, 0.05, 0.021, 0.034]);
        println!("{high} {air} {fade}, uneven {high2} {air2} {fade2}");
        assert!(
            (high - high2).abs() < 0.03 && (air - air2).abs() < 0.06 && (fade - fade2).abs() < 0.06,
            "jumps {high} and {high2} m for {air} and {air2} s, goes in {fade} and {fade2} s"
        );
        for ((t, a), (u, b)) in a.iter().zip(&b) {
            let off = a.iter().zip(b).map(|(p, q)| p.distance_to(*q)).fold(0.0, f32::max);
            println!("{t}: {off} m");
            assert!(off < 1.6 * (t - u).abs() + 0.15, "at {t} s somebody is {off} m elsewhere");
        }
    }
    /// Whoever joins while that one is up there is told the way, and sees them wait below. All others go about as ever, on their feet.
    #[test]
    fn crowd_waits_late() {
        let up = Vector3::new(f32::INFINITY, f32::INFINITY, f32::INFINITY);
        let stop = Vector2::new(10.0, 10.0);
        let mut c = Crowd::new(1, WAVE);
        c.gather(240, 240, &grid(24, 30.0));
        c.follow(4, &[0, 1, 2, 3, 4]);
        c.trail(&(0..40).map(|i| stop - Vector2::new(i as f32 * 0.5, 0.0)).collect::<Vec<_>>());
        let mut now = 1000.0;
        c.step(DT, now, up, 0.0, 0, &[], &flat);
        let mut last: Vec<_> = c.p.iter().map(|p| (p.at, p.pose)).collect();
        for (i, p) in c.p.iter().enumerate().filter(|(_, p)| p.slot.is_some()) {
            assert!(wrap(p.yaw + PI / 2.0).abs() < 0.1, "{i} looks elsewhere than along the way: {}", p.yaw);
            assert!(
                p.does == Does::Follows && p.at.distance_to(stop) < 14.0,
                "{i} is {} m away",
                p.at.distance_to(stop)
            );
        }
        let (mut walked, mut slid) = (0, 0);
        for _ in 0..1800 {
            now += DT as f64;
            c.step(DT, now, up, 0.0, 0, &[], &flat);
            for (p, l) in c.p.iter().zip(&mut last) {
                if p.slot.is_none() && p.at.distance_to(l.0) > 0.5 * DT {
                    walked += 1;
                    slid += (p.pose == l.1) as i32;
                }
                *l = (p.at, p.pose);
            }
        }
        assert!(walked > 1000 && slid * 50 < walked, "{slid} of {walked} times they went on still legs");
        let at = stop + Vector2::new(0.0, 12.0);
        for _ in 0..1200 {
            now += DT as f64;
            c.step(DT, now, v3(at), 0.0, 0, &[], &flat);
        }
        assert!(c.p.iter().filter(|p| p.slot.is_some()).all(|p| p.at.distance_to(at) < 14.0), "down again: they come");
    }
    #[test]
    fn crowd_runs() {
        let (mut c, t) = behind();
        let far = Vector2::new(492.0, 0.0);
        let mut t = lead(&mut c, t, Vector2::ZERO, far, 8.2, 2);
        let worst = (0..50).map(|i| xz(c.place(i)).distance_to(far)).fold(0.0f32, f32::max);
        println!("running, the last is {worst} m behind");
        assert!(worst < 20.0);
        t = stay(&mut c, t, 12.0, far, KNEEL as i64);
        assert!(
            (0..50).all(|i| c.act_of(i) == KNEEL && xz(c.place(i)).distance_to(far) < 14.5),
            "all of them are there"
        );
        // Set down somewhere else they lose whom they followed, and find them again when they come back.
        let gone = far + Vector2::new(0.0, 70.0);
        t = stay(&mut c, t, 3.0, gone, 0);
        assert!(c.p.iter().all(|p| p.does != Does::Follows));
        t = lead(&mut c, t, gone, far + Vector2::new(-20.0, 0.0), 4.6, 1);
        stay(&mut c, t, 30.0, far + Vector2::new(-20.0, 0.0), KNEEL as i64);
        let n = (0..50).filter(|&i| c.act_of(i) == KNEEL).count();
        assert_eq!(n, 50);
        let v = c.p.iter().map(|p| p.vel.length()).fold(0.0f32, f32::max);
        assert!(v.is_finite());
    }
    /// A row that falls on a building does not stand in one point.
    #[test]
    fn crowd_apart() {
        let (mut c, t) = behind();
        c.solid(&[-6, -4, 12]);
        stay(&mut c, t, 8.0, Vector2::ZERO, 0);
        let mut near = f32::MAX;
        for i in 0..50 {
            for j in 0..i {
                near = near.min(xz(c.place(i)).distance_to(xz(c.place(j))));
            }
        }
        println!("nearest two: {near} m");
        assert!(near > 0.1);
    }
    /// Whoever joins while they stand round a corner sees them there too, once told of the way.
    #[test]
    fn crowd_trail() {
        let shrines: Vec<_> = grid(5, 9.0).iter().map(|p| *p + Vector2::new(-18.0, 34.0)).collect();
        let (a, b) = (Vector2::new(0.0, 0.0), Vector2::new(6.0, 0.0));
        let mut c = Crowd::new(7, WAVE);
        c.gather(50, 240, &shrines);
        c.follow(1, &[0, 1, 2, 3, 4]);
        let t = lead(&mut c, 100.0, Vector2::new(0.0, 40.0), a, 1.8, 1);
        let t = lead(&mut c, t, a, b, 1.8, 1);
        let turned = |c: &mut Crowd, t: f64| {
            for k in 0..720 {
                c.step(DT, t + k as f64 * DT as f64, v3(b), 2.4, 0, &[v3(b)], &flat);
            }
        };
        turned(&mut c, t);
        let way: Vec<_> = (0..40)
            .map(|k| {
                let d = k as f32 * 0.7;
                if d < 6.0 {
                    b - Vector2::new(d, 0.0)
                } else {
                    Vector2::new(0.0, d - 6.0)
                }
            })
            .collect();
        let mut late = Crowd::new(7, WAVE);
        late.gather(50, 240, &shrines);
        late.follow(1, &[0, 1, 2, 3, 4]);
        late.trail(&way);
        turned(&mut late, t);
        let worst = (0..50).map(|i| c.place(i).distance_to(late.place(i))).fold(0.0f32, f32::max);
        println!("two machines: {worst} m apart");
        assert!(worst < 0.7, "{worst}");
        late.trail(&[Vector2::new(f32::NAN, 0.0)]);
        late.trail(&[]);
        turned(&mut late, t);
        assert!(late.picture().iter().all(|v| v.is_finite()));
    }
    /// Whoever only now is seen, or came before the machine knew where the leader is, is in the row at once.
    #[test]
    fn crowd_appears() {
        let shrines = grid(5, 9.0);
        let far = Vector2::new(200.0, 40.0);
        let nan = Vector3::new(f32::NAN, 0.0, 0.0);
        let rows = |c: &Crowd| (0..50).filter(|&i| xz(c.place(i)).distance_to(far) < 15.0).count();
        let mut c = Crowd::new(5, WAVE);
        c.gather(50, 240, &shrines);
        c.follow(1, &[0, 1, 2, 3, 4]);
        for _ in 0..5 {
            c.step(DT, 100.0, nan, 0.0, 0, &[], &flat);
        }
        let t = stay(&mut c, 100.0, 0.5, far, 0);
        assert_eq!(rows(&c), 50);
        let mut c = Crowd::new(5, WAVE);
        c.gather(50, 10, &shrines);
        c.follow(1, &[0, 1, 2, 3, 4]);
        stay(&mut c, t, 1.0, far, 0);
        c.gather(50, 240, &shrines);
        stay(&mut c, t + 1.0, 0.5, far, 0);
        assert_eq!(rows(&c), 50);
    }
    /// Somebody who runs does not go through anybody either.
    #[test]
    fn crowd_way_fast() {
        for v in [4.6, 8.2, 11.0] {
            let (mut c, t) = behind();
            let mut nearest = f32::MAX;
            for (x0, x1, z0, z1) in [(0.3, 0.3, -8.0, 22.0), (-14.0, 14.0, 6.0, 8.0), (1.0, -1.0, 24.0, -10.0)] {
                let (a, b) = (Vector2::new(x0, z0), Vector2::new(x1, z1));
                let n = (a.distance_to(b) / v / DT) as i32;
                for k in 0..=n {
                    let p = v3(a.lerp(b, k as f32 / n as f32));
                    c.step(DT, t, NONE, 0.0, 0, &[NONE, p], &flat);
                    for i in 0..50 {
                        nearest = nearest.min(xz(c.place(i)).distance_to(xz(p)));
                    }
                }
                for _ in 0..120 {
                    c.step(DT, t, NONE, 0.0, 0, &[NONE, Vector3::new(60.0, 0.0, 0.0)], &flat);
                }
            }
            println!("at {v} m/s: nearest {nearest} m");
            assert!(nearest >= 0.35, "{nearest} m at {v}");
        }
    }
    /// At the pace between walking and running they do not change their mind all the time.
    #[test]
    fn crowd_pace() {
        for v in [3.3, 3.4, 3.5, 3.6] {
            let (mut c, t) = behind();
            let t = lead(&mut c, t, Vector2::ZERO, Vector2::new(0.0, -30.0), v, 1);
            let mut was: Vec<_> = (0..50).map(|i| c.act_of(i)).collect();
            let mut n = 0;
            for k in 0..300 {
                let p = Vector3::new(0.0, 0.0, -30.0 - (k + 1) as f32 * v * DT);
                c.step(DT, t + k as f64 * DT as f64, p, 0.0, 1, &[p], &flat);
                for i in 0..50 {
                    let a = c.act_of(i);
                    n += (a != was[i]) as i32;
                    was[i] = a;
                }
            }
            println!("{v} m/s: {n} changes");
            assert!(n <= 50, "{n} changes in 5 s at {v} m/s");
        }
    }
    /// They cross streams and tracks and stay on none.
    #[test]
    fn crowd_paths() {
        let shrines = grid(24, 30.0);
        let mut tiles = vec![];
        for (i, p) in shrines.iter().enumerate() {
            let (x, y) = ((p.x / 2.0) as i32, (p.y / 2.0) as i32);
            for k in -8..9 {
                tiles.extend([x + k, y + 3, 1]);
                tiles.extend([x - 3 - (i % 3) as i32, y + k, 1]);
            }
        }
        let mut c = Crowd::new(9, WAVE);
        c.gather(240, 240, &shrines);
        c.paths(&tiles);
        c.solid(&[0, 0, 1]);
        let all = Solid::of(&tiles);
        let mut over = 0;
        let mut walks = 0;
        for k in 0..6000 {
            c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
            for i in 0..240 {
                let on = all.on(xz(c.place(i)));
                if matches!(c.act_of(i), WALK | RUN) {
                    walks += 1;
                    over += on as i32;
                } else {
                    assert!(!on, "{i} stays on a stream at {k}");
                }
            }
        }
        assert!(over > walks / 50, "{over} of {walks}: nobody crosses one");
        for alarm in [false, true] {
            c.sing(!alarm);
            c.alarm(alarm);
            for k in 6000..7200 {
                c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
            }
            for i in 0..240 {
                assert!(!all.on(xz(c.place(i))), "{i}, alarm {alarm}");
            }
        }
        c.paths(&[]);
        c.sing(false);
        c.alarm(false);
        let mut free = Crowd::new(9, WAVE);
        free.gather(240, 240, &shrines);
        free.solid(&[0, 0, 1]);
        for k in 7200..8400 {
            c.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
            free.step(0.1, k as f64 * 0.1, NONE, 0.0, 0, &[], &flat);
        }
        for i in 0..240 {
            assert!(c.place(i).distance_to(free.place(i)) < 0.001, "taken away again");
        }
    }
    /// The water rises on a slope: whoever lives low goes up in time, all machines see the same, and whoever stands in it is gone.
    #[test]
    fn crowd_flood() {
        let go = |n: i32, level: f32| rise(n, level, None);
        fn rise(n: i32, level: f32, ark: Option<Vector2>) -> Crowd {
            let slope = |x: f32, _: f32| x * 0.1;
            let mut c = Crowd::new(3, WAVE);
            c.gather(20, 20, &[Vector2::new(0.0, 0.0), Vector2::new(300.0, 0.0)]);
            let mut now = 100.0;
            for _ in 0..n {
                c.step(DT, now, Vector3::new(f32::NAN, 0.0, 0.0), 0.0, 0, &[], &slope);
                now += DT as f64;
            }
            c.banks(&slope);
            c.flood(level, now, &[(0.0, level)], ark, &slope);
            for _ in 0..(90.0 / DT) as i32 {
                c.step(DT, now, Vector3::new(f32::NAN, 0.0, 0.0), 0.0, 0, &[], &slope);
                now += DT as f64;
            }
            c
        }
        let ark = Vector2::new(100.0, 40.0);
        let c = rise(600, -0.5, Some(ark));
        for i in 0..20 {
            let d = xz(c.place(i)).distance_to(ark);
            if i % 2 == 0 {
                assert!(d < 60.0, "{i} came to the ark: {d}");
            } else {
                assert!(d > 150.0, "{i} is called later");
            }
        }
        let c = go(600, -5.0);
        assert!((0..20).all(|i| xz(c.place(i)).distance_to(c.lay.shrines[i % 2]) < 25.0), "it is far below them");
        let c = go(600, -0.5);
        for i in 0..20 {
            let p = c.place(i);
            if i % 2 == 0 {
                assert!(p.x > 30.0, "{i} went up: {p}");
            } else {
                assert!((p.x - 300.0).abs() < 25.0, "{i} stays: {p}");
            }
            assert!(c.p[i].gone < 0.01, "all are seen");
        }
        let d = go(1, -0.5);
        assert!(
            (0..20).step_by(2).all(|i| c.place(i).distance_to(d.place(i)) < 0.1),
            "whoever joins sees them there, too"
        );
        let c = go(600, 20.0);
        assert!((0..20).all(|i| (c.p[i].gone > 0.99) == (i % 2 == 0)), "gone under water, the others not");
        assert_eq!(c.around(Vector3::ZERO, 100.0).w, 0.0);
    }
    /// Whoever joins while they are on their way up from the water sees them where everybody does, whenever that is, and with walls and the water in the way.
    #[test]
    fn crowd_flood_late() {
        for ark in [None, Some(Vector2::new(60.0, 45.0))] {
            late(ark);
        }
    }
    fn late(ark: Option<Vector2>) {
        let land = |x: f32, z: f32| x * 0.04 + (z * 0.05).sin() * 1.5;
        let rise = [(0.0, -3.0), (480.0, 1.0), (840.0, 8.0)];
        let level = |t: f32| if t < 480.0 { -3.0 + 4.0 * t / 480.0 } else { 1.0 + 7.0 * (t - 480.0) / 360.0 };
        let walls: Vec<i32> = (0..24)
            .flat_map(|i| {
                let q = grid(24, 30.0)[i];
                [(q.x * 0.5) as i32 - 1, (q.y * 0.5) as i32 - 1, 2, (q.x * 0.5) as i32 + 5, (q.y * 0.5) as i32 + 3, 2]
            })
            .collect();
        let made = |t: f32| {
            let mut c = Crowd::new(1, WAVE);
            c.gather(240, 240, &grid(24, 30.0));
            c.solid(&walls);
            c.banks(&land);
            c.flood(level(t), 300.0, &rise, ark, &land);
            c
        };
        let mut c = made(0.0);
        let mut worst = [0.0f32; 3];
        let (mut some, mut late) = (0, vec![]);
        let dt = 1.0 / 30.0;
        for k in 0..(700.0 / dt) as i32 {
            let t = k as f32 * dt;
            if k % 15 == 0 {
                c.flood(level(t), 300.0, &rise, ark, &land);
            }
            c.step(dt, 300.0 + t as f64, NONE, 0.0, 0, &[], &land);
            if k % 1210 == 1209 {
                late.push((k, made(t)));
            }
            for (from, d) in &mut late {
                if k % 15 == 0 {
                    d.flood(level(t), 300.0, &rise, ark, &land);
                }
                d.step(if k == *from { 0.0 } else { dt }, 300.0 + t as f64, NONE, 0.0, 0, &[], &land);
                let far = (0..240)
                    .filter(|&i| c.p[i].gone < 0.5)
                    .map(|i| c.p[i].at.distance_to(d.p[i].at))
                    .fold(0.0, f32::max);
                let n = ((k - *from) as f32 * dt / 30.0) as usize;
                if n < 3 {
                    worst[n] = worst[n].max(far);
                }
                if k == *from {
                    some += (0..240)
                        .filter(|&i| c.p[i].up > 0 && 300.0 + (t as f64) < c.p[i].life.t0 + c.p[i].life.walk as f64)
                        .count();
                }
            }
            late.retain(|l| k - l.0 < 3000);
        }
        println!("{some} were on their way. At worst {worst:?} m apart in the first 30 s and the next");
        assert!(some > 60, "only {some} were on their way");
        assert!(worst.iter().all(|w| *w < 4.0), "{worst:?} m from where the others see them");
    }
    /// 240 of them, on a machine that may have other things to do: measured against plain sums made at the same moment.
    #[test]
    fn crowd_speed() {
        let shrines = grid(24, 30.0);
        let from: Vec<i32> = (0..5).collect();
        let plain = || {
            let t = std::time::Instant::now();
            let mut x = 0.3f32;
            for k in 0..20000 {
                x = (x + k as f32 * 0.1).sin() * 1.3 + 0.2;
            }
            std::hint::black_box(x);
            t.elapsed().as_secs_f64() * 1000.0
        };
        for follows in [false, true] {
            let mut c = Crowd::new(3, WAVE);
            c.gather(240, 240, &shrines);
            c.solid(&[2, 2, 3, 20, 20, 4]);
            if follows {
                c.follow(1, &from);
            }
            let (mut own, mut share) = (vec![], vec![]);
            for k in 0..1000 {
                let p = Vector3::new(k as f32 * 0.05, 0.0, 8.0);
                let t = std::time::Instant::now();
                c.step(DT, 100.0 + k as f64 * DT as f64, p, -1.57, 1, &[p; 8], &hilly);
                std::hint::black_box(c.picture());
                let ms = t.elapsed().as_secs_f64() * 1000.0;
                own.push(ms);
                share.push(ms / plain());
            }
            own.sort_by(f64::total_cmp);
            share.sort_by(f64::total_cmp);
            println!(
                "240, {}: {:.4} ms in the middle, {:.4} ms at worst, {:.2} of the yardstick",
                if follows { "50 follow" } else { "idle" },
                own[500],
                own[999],
                share[500]
            );
            assert!(share[500] < LIMIT, "{} of the yardstick", share[500]);
            assert!(own[500] < 5.0, "{} ms", own[500]);
        }
    }
    const LIMIT: f64 = 1.5;
}
