//! Client side conveyor view. Five times a second the server says what lies where. This finds out which thing went where in
//! between and moves each one along the line at an even pace: round bends, through splitters, into and out of machines.
use godot::classes::RenderingServer;
use godot::classes::rendering_server::MultimeshTransformFormat;
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::collections::VecDeque;

const NONE: u32 = u32::MAX;
const TICK: f32 = 0.1; // of the server
const HOPS: usize = 8; // conveyors a thing may lie across while the picture catches up
const TUNNEL: u8 = 1; const FORKS: u8 = 2; // 2 and up: splitter, sorter

/// One conveyor. a, b: from its centre to where things enter and leave. speed: tiles a second.
#[derive(Default, Clone, Copy)]
pub struct V { id: i32, pub c: [f32; 3], pub a: [f32; 3], pub b: [f32; 3], pub speed: f32, kind: u8 }
/// Who follows whom.
#[derive(Default, Clone)]
struct Link { next: u32, feed: Vec<u32>, line: u32, entry: bool, end: bool }
/// A thing on its way. trail: the conveyors it lies across, the front one first. s: how far along the front one, below zero it is still behind it.
#[derive(Clone, Copy)]
struct It { item: u8, seed: u32, trail: [u32; HOPS], n: u8, s: f32, goal: f32, v: f32, gone: bool, age: f32, boat: Boat }
/// How a thing really floats: it follows its place on the line like something with weight. at, to: where it is and where its place was, way: metres a second, yaw and how fast it turns.
#[derive(Clone, Copy, Default)]
struct Boat { live: bool, at: [f32; 2], y: f32, to: [f32; 2], way: [f32; 2], yaw: f32, turn: f32, side: f32 }
/// The little waves on every stream, in metres, and how they slope. The same sum stands in surf.gdshaderinc: `ripple`.
fn ripple(x: f32, z: f32, t: f32, speed: f32) -> (f32, f32, f32) {
    let a = 0.011 + 0.0007 * speed; let (p, q, r) = (1.7 * x + 1.1 * z - 2.3 * t, -1.3 * x + 2.1 * z - 3.1 * t + 1.7, 3.3 * x - 0.7 * z - 4.3 * t);
    (a * (p.sin() + 0.7 * q.sin() + 0.5 * r.sin()), a * (1.7 * p.cos() - 0.91 * q.cos() + 1.65 * r.cos()), a * (1.1 * p.cos() + 1.47 * q.cos() - 0.35 * r.cos()))
}
impl Boat {
    /// One picture further. p, d: its place on the line and where that heads. A spring that knows how fast its place moves: no lag on the way, soft where the line stops or bends.
    fn drift(&mut self, p: [f32; 3], d: [f32; 3], speed: f32, dt: f32) {
        let want = (-d[0]).atan2(-d[2]); let to = [p[0], p[2]]; let gap = (to[0] - self.at[0]).hypot(to[1] - self.at[1]);
        if !self.live || gap > 3.0 || dt <= 0.0 { if !self.live || gap > 3.0 { *self = Boat { live: true, at: to, y: p[1], to, way: [0.0; 2], yaw: want, turn: 0.0, side: 0.0 }; let l = d[0].hypot(d[2]).max(1e-4); self.way = [d[0] / l * speed, d[2] / l * speed]; } return; }
        let w = 9.0 + speed * 0.8; let n = (dt * 60.0).ceil().clamp(1.0, 6.0); let h = dt / n; let go = [(to[0] - self.to[0]) / dt, (to[1] - self.to[1]) / dt]; let mut lead = self.to;
        for _ in 0..n as i32 { for k in 0..2 { lead[k] += go[k] * h; self.way[k] += (w * w * (lead[k] - self.at[k]) + 2.0 * w * (go[k] - self.way[k])) * h; self.at[k] += self.way[k] * h; }
            let off = (want - self.yaw + std::f32::consts::PI).rem_euclid(std::f32::consts::TAU) - std::f32::consts::PI; let u = 5.0 + speed * 0.5; self.turn += (u * u * off - 1.2 * u * self.turn) * h; self.yaw += self.turn * h; }
        self.to = to; self.y = p[1];
    }
}
impl It {
    fn hop(&mut self, to: u32) { self.trail.copy_within(0..HOPS - 1, 1); self.trail[0] = to; self.n = (self.n + 1).min(HOPS as u8); self.s -= 1.0; }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeBeltView {
    v: Vec<V>, l: Vec<Link>, lines: usize, shape_of: FxHashMap<i32, V>, moved: bool, caps: Vec<usize>, shape: Vec<u8>, color: Vec<[f32; 4]>, bufs: Vec<Vec<f32>>, counts: Vec<i32>,
    now: Vec<(u8, f32)>, who: Vec<u32>, it: Vec<It>, wait: VecDeque<(Vec<u8>, i32, Vec<(i32, f32)>)>,
    /// What slows a conveyor, 0: it stands. Apart from `V.speed`, by which its water still runs. `pace_of`: only those below 1, by id. `k`: all, in the order of `v`. `at`: where that is, by id.
    pace_of: FxHashMap<i32, f32>, k: Vec<f32>, at: FxHashMap<i32, u32>,
    /// turns: what was slowed or let go since the last report. young: those of the last second, [id, factor before, reports left].
    turns: Vec<(i32, f32)>, young: Vec<(i32, f32, u8)>, left: f32, since: f32, slack: f32, pace: f32, seeds: u32, started: bool, hush: bool, stands: bool,
    time: f32, water: Option<Gd<crate::water::NativeWater>>,
    base: Base<RefCounted>,
}

impl NativeBeltView {
    /// The streams that touch a square of land, by tile. Not where a splitter or a sorter covers them.
    pub fn channels(&self, x: f32, z: f32, wide: f32) -> FxHashMap<(i32, i32), V> { self.shape_of.values().filter(|v| v.speed > 0.0 && v.kind <= TUNNEL && v.c[0] > x && v.c[2] > z && v.c[0] < x + wide && v.c[2] < z + wide).map(|v| (((v.c[0] * 0.5).floor() as i32, (v.c[2] * 0.5).floor() as i32), *v)).collect() }
    /// Goods near a place: where each one is and how fast it goes.
    pub fn afloat(&self, p: Vector3, reach: f32) -> Vec<[f32; 4]> { self.it.iter().filter(|t| t.boat.live && (t.boat.at[0] - p.x).hypot(t.boat.at[1] - p.z) < reach).map(|t| [t.boat.at[0], t.boat.at[1], t.boat.way[0], t.boat.way[1]]).collect() }
    /// Finds neighbours by where they stand: the server's order alone does not tell who may hand over to whom.
    fn relink(&mut self) {
        let n = self.v.len(); let key = |x: f32, z: f32| ((x * 0.5).floor() as i32, (z * 0.5).floor() as i32);
        let at: FxHashMap<(i32, i32), u32> = self.v.iter().enumerate().filter(|(_, v)| v.speed > 0.0).map(|(i, v)| (key(v.c[0], v.c[2]), i as u32)).collect();
        let to = |v: &V, x: f32, z: f32| at.get(&key(v.c[0] + x * 2.0, v.c[2] + z * 2.0)).copied().unwrap_or(NONE);
        self.l = vec![Link { next: NONE, ..Default::default() }; n];
        for i in 0..n {
            let v = self.v[i]; if v.speed <= 0.0 { self.l[i].end = true; continue; }
            if v.kind == TUNNEL && i > 0 { let o = self.v[i - 1]; if o.kind == TUNNEL && !self.l[i - 1].entry && o.b[0] == v.b[0] && o.b[2] == v.b[2] && self.l[i - 1].feed.is_empty() { self.l[i].entry = true; self.l[i].next = i as u32 - 1; self.l[i - 1].feed.push(i as u32); continue; } }
            let next = to(&v, v.b[0], v.b[2]); self.l[i].next = next;
            let outs: &[(f32, f32)] = match v.kind { 2 => &[(1.0, 0.0), (0.0, 1.0), (-1.0, 0.0), (0.0, -1.0)], 3 => &[(v.b[0], v.b[2]), (-v.b[2], v.b[0]), (v.b[2], -v.b[0])], _ => &[(v.b[0], v.b[2])] };
            for &(x, z) in outs { let o = to(&v, x, z); if o == NONE { continue; } let q = &self.v[o as usize]; if q.b[0] * x + q.b[2] * z < -0.5 && q.kind != 2 { if v.kind < FORKS { self.l[i].next = NONE; } continue; } self.l[o as usize].feed.push(i as u32); }
            self.l[i].end = v.kind >= FORKS || self.l[i].next == NONE;
        }
        // What moves or waits as one: everything that ends at the same place.
        let mut lines = 0; for i in 0..n { let l = &self.l[i]; self.l[i].line = if l.end || l.next as usize >= i { lines += 1; lines - 1 } else { self.l[l.next as usize].line }; } self.lines = lines as usize;
    }
    /// The server's own rule for `n` ticks. k: what slows each conveyor. open: whether what waits at the end of each line gets through. hop: told whenever a thing goes from one conveyor to the next, NONE when it leaves.
    fn run(&self, st: &mut [(u8, f32)], k: &[f32], n: i32, open: impl Fn(u32) -> bool, mut hop: impl FnMut(u32, u32)) {
        for _ in 0..n { for i in 0..st.len() {
            if st[i].0 == 0 || k[i] <= 0.0 { continue; } let l = &self.l[i];
            if st[i].1 < 1.0 { st[i].1 += self.v[i].speed * k[i] * TICK; if st[i].1 < 0.985 { continue; } st[i].1 = 1.0; }
            if l.end { if open(l.line) { st[i].0 = 0; hop(i as u32, NONE); } }
            else if st[l.next as usize].0 == 0 { st[l.next as usize] = (st[i].0, 0.0); st[i].0 = 0; hop(i as u32, l.next); }
        } }
    }
    /// How fast goods get on there, tiles a second.
    fn goes(&self, i: usize) -> f32 { self.v[i].speed * self.k[i] }
    /// Slowed or let go, as told between the report before and this one.
    fn turn(&mut self, l: &[(i32, f32)]) {
        for &(id, by) in l { let Some(&i) = self.at.get(&id) else { continue }; let i = i as usize; let was = self.k[i]; if was != by { self.young.retain(|y| y.0 != id); self.young.push((id, was, 5)); self.k[i] = by; } }
    }
    /// How badly a guess fits, for each line.
    fn misfit(&self, g: &[(u8, f32)], b: &[(u8, f32)], out: &mut [f32]) {
        out.fill(0.0); for i in 0..g.len() { let (p, q) = (g[i], b[i]); out[self.l[i].line as usize] += if p.0 == 0 && q.0 == 0 { 0.0 } else if p.0 == q.0 { ((p.1 - q.1).abs() * 2.0).min(1.0) } else if p.0 == 0 { 0.1 } else if q.0 == 0 { 1.0 } else { 1.5 }; }   // what a machine puts on a line comes unannounced
    }
    fn fresh(&mut self, item: u8, at: u32, s: f32, goal: f32) -> u32 { self.seeds = self.seeds.wrapping_add(1); let mut trail = [NONE; HOPS]; trail[0] = at; self.it.push(It { item, seed: self.seeds, trail, n: 1, s, goal, v: 0.0, gone: false, age: 0.0, boat: Boat::default() }); self.it.len() as u32 - 1 }
    /// From the last known state to the next: every thing gets its way and its pace.
    fn step(&mut self, bytes: &[u8], hint: i32) -> f32 {
        let b: Vec<(u8, f32)> = bytes.chunks(2).map(|c| (c[0], if c[1] >= 253 { 1.0 } else { (c[1] as f32 + 0.5) / 255.0 })).collect(); let len = b.len(); self.it.retain(|t| !t.gone || t.s < 1.7);
        if !self.started || self.now.len() != len { self.started = true; self.young.clear(); self.it.clear(); self.who = vec![NONE; len]; for (i, q) in b.iter().enumerate() { if q.0 != 0 { self.who[i] = self.fresh(q.0, i as u32, q.1, q.1); } } self.now = b; return TICK * 2.0; }
        // Not a hair further, and it is known that everything rests: to look for the ticks that went by would invent some, and word of a slowed stream keeps until it goes on.
        // Without knowing it that proves nothing, for a full stream that runs looks the same in every report. Then no tick at all is one of the guesses.
        let same = b == self.now; self.stands = same && self.hush; if self.stands { return hint.max(1) as f32 * TICK; }
        self.who.fill(NONE); for (k, t) in self.it.iter().enumerate() { if !t.gone && self.who[t.trail[0] as usize] == NONE { self.who[t.trail[0] as usize] = k as u32; } }
        // How many ticks went by, and which lines had a way out? Try, and keep what fits. Word of a slowed stream may be ahead of the report or behind it, so for a second both paces are tried.
        let (mut best, mut n, mut open) = (f32::INFINITY, hint, vec![false; self.lines]); let (mut shut_, mut open_) = (vec![0f32; self.lines], vec![0f32; self.lines]);
        let mut late = vec![false; self.lines]; let was: Vec<(usize, f32, f32)> = self.young.iter().filter_map(|y| self.at.get(&y.0).map(|&i| (i as usize, self.k[i as usize], y.1))).collect();
        let other = (!was.is_empty()).then(|| { let mut o = self.k.clone(); for w in &was { o[w.0] = w.2; } o });
        for t in [hint, hint - 1, hint + 1, hint + 2, 0] {
            if t < 1 && !(same && t == 0) { continue; } let mut fit = vec![(f32::INFINITY, false, false); self.lines];
            for (w, k) in std::iter::once(&self.k).chain(&other).enumerate() {
                let mut g = self.now.clone(); self.run(&mut g, k, t, |_| false, |_, _| {}); self.misfit(&g, &b, &mut shut_); g.copy_from_slice(&self.now); self.run(&mut g, k, t, |_| true, |_, _| {}); self.misfit(&g, &b, &mut open_);
                for (q, f) in fit.iter_mut().enumerate() { let m = shut_[q].min(open_[q]); if m < f.0 - w as f32 * 0.01 { *f = (m, open_[q] < shut_[q], w > 0); } }
            }
            let sum: f32 = fit.iter().map(|f| f.0).sum::<f32>() + (t - hint).abs() as f32 * 0.3; if sum < best - 0.01 { best = sum; n = t; for (q, f) in fit.iter().enumerate() { open[q] = f.1; late[q] = f.2; } }
        }
        for w in &was { if late[self.l[w.0].line as usize] { self.k[w.0] = w.2; } } for y in &mut self.young { y.2 -= 1; } self.young.retain(|y| y.2 > 0);
        let mut hops: Vec<(u32, u32)> = vec![]; let mut g = self.now.clone(); self.run(&mut g, &self.k, n, |l| open[l as usize], |a, b| hops.push((a, b)));
        let old = self.who.clone(); let before: Vec<It> = self.it.clone(); let mut occ = std::mem::take(&mut self.who);
        for (f, t) in hops { let k = occ[f as usize]; occ[f as usize] = NONE; if t != NONE { occ[t as usize] = k; if k != NONE { self.it[k as usize].hop(t); } } }
        let long = if n == 0 { hint } else { n } as f32 * TICK; let mut sure = vec![false; self.it.len()]; let mut who = vec![NONE; len];
        for i in 0..len { let k = occ[i]; if k != NONE && b[i].0 == self.it[k as usize].item && (g[i].1 - b[i].1).abs() < 0.45 { who[i] = k; sure[k as usize] = true; } }
        // What the rule cannot know: which way a splitter sent it, who got in first where two lines meet.
        for i in 0..len {
            if b[i].0 == 0 || who[i] != NONE { continue; } let want = self.goes(i) * long; let mut near = (f32::INFINITY, NONE, 0usize); let mut seen: Vec<(u32, usize, usize)> = vec![(i as u32, 0, 0)]; let mut k = 0;
            while k < seen.len() && k < 40 {
                let (j, deep, _) = seen[k]; let o = old[j as usize];
                if o != NONE && !sure[o as usize] && before[o as usize].item == b[i].0 { let far = deep as f32 + b[i].1 - self.now[j as usize].1; if far > -0.02 && far < want + 1.3 { let d = (far - want).abs(); if d < near.0 { near = (d, o, k); } } }
                if deep < (n as usize + 1).min(HOPS - 3) { for &f in &self.l[j as usize].feed { if !seen.iter().any(|q| q.0 == f) { seen.push((f, deep + 1, k)); } } } k += 1;
            }
            if near.1 == NONE { continue; } let o = near.1; self.it[o as usize] = before[o as usize]; let mut k = near.2; while k != 0 { k = seen[k].2; self.it[o as usize].hop(seen[k].0); } who[i] = o; sure[o as usize] = true;
        }
        for i in 0..len {
            if b[i].0 == 0 { continue; } let sp = self.goes(i);
            if who[i] == NONE { let from = b[i].1 - sp * long; let inside = self.l[i].feed.is_empty() || from < 0.0; let s = if inside { from.max(-0.9) } else { from.max(0.0) }; who[i] = self.fresh(b[i].0, i as u32, s, b[i].1); if from >= 0.0 { self.it[who[i] as usize].age = 0.0; } }
            let (v, k) = (&self.v, &self.k); let t = &mut self.it[who[i] as usize]; t.goal = b[i].1; let slow = t.trail[..t.n as usize].iter().take(4).filter(|q| **q != NONE).map(|q| v[*q as usize].speed * k[*q as usize]).fold(sp, f32::min); t.v = ((t.goal - t.s) / long).clamp(0.0, slow.max(1.0) * 1.5);   // a splitter throws things five times as fast as a conveyor runs. Nobody wants to see that
        }
        for (k, t) in self.it.iter_mut().enumerate().take(sure.len()) { if sure[k] || t.gone { continue; } *t = before[k]; t.gone = true; t.goal = 9.0; t.v = (self.v[t.trail[0] as usize].speed * self.k[t.trail[0] as usize]).max(1.0); }   // a machine took it
        for w in &was { self.k[w.0] = w.1; } self.who = who; self.now = b; long
    }
    /// Place, heading and size of a thing. None where a tunnel hides it.
    fn place_of(&self, t: &It) -> Option<([f32; 3], [f32; 3], f32)> {
        let (mut s, mut k) = (t.s, 0usize); while s < 0.0 && k + 1 < t.n as usize && t.trail[k + 1] != NONE { s += 1.0; k += 1; }
        let i = t.trail[k] as usize; let v = &self.v[i]; if v.speed <= 0.0 { return None; } if v.kind == TUNNEL && s > 0.0 && s < 1.0 && if self.l[i].entry { s > 0.4 } else { s < 0.45 } { return None; }
        let beside = |o: u32| { let q = &self.v[o as usize]; let d = [(q.c[0] - v.c[0]) * 0.5, 0.0, (q.c[2] - v.c[2]) * 0.5]; if (d[0].abs() + d[2].abs() - 1.0).abs() < 0.1 { Some(d) } else { None } };
        let (mut a, mut b) = (v.a, v.b); if k + 1 < t.n as usize && t.trail[k + 1] != NONE { if let Some(d) = beside(t.trail[k + 1]) { if d[0] * a[0] + d[2] * a[2] < 0.9 { a = d; } } } if k > 0 { if let Some(d) = beside(t.trail[k - 1]) { if d[0] * b[0] + d[2] * b[2] < 0.9 { b = d; } } }
        let size = if s < 0.0 { let q = (1.0 + s / 0.6).clamp(0.0, 1.0); q * q * (3.0 - 2.0 * q) } else if s > 1.0 { let q = (1.6 - s).clamp(0.0, 0.5) * 2.0; q * q * (3.0 - 2.0 * q) } else { 1.0 };
        let y = if s < 0.5 { a[1] * (1.0 - 2.0 * s.max(0.0)) } else { b[1] * (2.0 * s.min(1.0) - 1.0) }; let along = a[0] * b[0] + a[2] * b[2];
        let (p, d) = if s < 0.0 { ([a[0] * (1.0 - 2.0 * s), a[2] * (1.0 - 2.0 * s)], [-a[0], -a[2]]) } else if s > 1.0 { ([b[0] * (2.0 * s - 1.0), b[2] * (2.0 * s - 1.0)], [b[0], b[2]]) }
            else if along.abs() < 0.3 { let (q, c) = (s * std::f32::consts::FRAC_PI_2).sin_cos(); ([a[0] * (1.0 - q) + b[0] * (1.0 - c), a[2] * (1.0 - q) + b[2] * (1.0 - c)], [b[0] * q - a[0] * c, b[2] * q - a[2] * c]) }   // round the corner
            else if s < 0.5 { ([a[0] * (1.0 - 2.0 * s), a[2] * (1.0 - 2.0 * s)], [-a[0], -a[2]]) } else { ([b[0] * (2.0 * s - 1.0), b[2] * (2.0 * s - 1.0)], [b[0], b[2]]) };
        let rise = if s < 0.5 { -a[1] } else { b[1] }; Some(([v.c[0] + p[0], v.c[1] + y, v.c[2] + p[1]], [d[0], rise, d[1]], size * (t.age * 8.0 + if t.s < 0.0 { 1.0 } else { 0.0 }).min(1.0)))
    }
}

#[godot_api]
impl NativeBeltView {
    /// shapes[i] = mesh slot for item i (1-based), colors[i] = tint.
    #[func]
    fn setup(&mut self, shapes: PackedInt32Array, colors: PackedColorArray, slots: i64) { self.shape = shapes.as_slice().iter().map(|&s| s as u8).collect(); self.color = colors.as_slice().iter().map(|c| [c.r, c.g, c.b, 1.0]).collect(); self.bufs = vec![vec![]; slots as usize]; self.counts = vec![0; slots as usize]; self.caps = vec![0; slots as usize]; self.slack = 0.10; self.pace = 1.0; }
    /// A belt was built, turned or bent. d: centre xyz, offset to where items enter xyz, offset to where they leave xyz, tiles per second, 0 belt 1 tunnel 2 splitter 3 sorter.
    #[func]
    fn place(&mut self, id: i32, d: PackedFloat32Array) { let c = d.as_slice(); self.shape_of.insert(id, V { id, c: [c[0], c[1], c[2]], a: [c[3], c[4], c[5]], b: [c[6], c[7], c[8]], speed: c[9], kind: c[10] as u8 }); self.moved = true; }
    #[func] fn forget(&mut self, id: i32) { self.shape_of.remove(&id); self.pace_of.remove(&id); self.moved = true; }
    /// Something slows it by this much, 1.0: not any more. Holds however often it is placed anew, until it is forgotten.
    #[func]
    fn slow(&mut self, id: i32, by: f32) {
        let by = by.clamp(0.0, 1.0); if by < 1.0 { self.pace_of.insert(id, by); } else { self.pace_of.remove(&id); }
        self.turns.push((id, by));
    }
    /// Everything rests, or not any more. It may be told a little before or after it is so.
    #[func] fn hush(&mut self, on: bool) { self.hush = on; }
    /// What it was last told, -1 without such a conveyor. For tests.
    #[func] fn pace(&self, id: i32) -> f32 { if self.at.contains_key(&id) { self.pace_of.get(&id).copied().unwrap_or(1.0) } else { -1.0 } }
    #[func] fn stale(&self) -> bool { self.moved }
    /// The order the server lists belts in. Items already on screen stay where they are.
    #[func]
    fn order(&mut self, ids: PackedInt32Array) {
        self.moved = false; let was = std::mem::take(&mut self.at); let old = self.v.len();
        self.v = ids.as_slice().iter().map(|id| self.shape_of.get(id).copied().unwrap_or(V { id: *id, ..Default::default() })).collect(); let len = self.v.len();
        self.at = self.v.iter().enumerate().map(|(i, v)| (v.id, i as u32)).collect(); let mut to = vec![NONE; old]; let from: Vec<u32> = self.v.iter().enumerate().map(|(i, v)| { let o = was.get(&v.id).copied().unwrap_or(NONE); if o != NONE { to[o as usize] = i as u32; } o }).collect();
        for (q, _, _) in &mut self.wait { let mut r = vec![0u8; len * 2]; for (i, &o) in from.iter().enumerate() { let o = o as usize * 2; if o + 1 < q.len() { r[i * 2] = q[o]; r[i * 2 + 1] = q[o + 1]; } } *q = r; }   // reports on their way were written in the old order
        self.now = from.iter().map(|&o| self.now.get(o as usize).copied().unwrap_or((0, 0.0))).collect();
        self.it.retain_mut(|t| { for q in &mut t.trail { if *q != NONE { *q = to[*q as usize]; } } if let Some(k) = t.trail.iter().position(|q| *q == NONE) { t.n = t.n.min(k as u8); } t.trail[0] != NONE });
        self.k = from.iter().zip(&self.v).map(|(&o, v)| if o != NONE { self.k[o as usize] } else { self.pace_of.get(&v.id).copied().unwrap_or(1.0) }).collect(); self.who = vec![NONE; len]; self.relink();
    }
    #[func] fn len(&self) -> i64 { self.v.len() as i64 }
    #[func]
    fn snapshot(&mut self, b: PackedByteArray) -> bool {
        let b = b.as_slice(); if b.len() != self.v.len() * 2 { return false; } let hint = ((self.since / TICK).round() as i32).clamp(1, 6); self.since = 0.0; if self.wait.len() > 5 { for (_, _, t) in std::mem::take(&mut self.wait) { self.turn(&t); } self.started = false; } let turns = std::mem::take(&mut self.turns); self.wait.push_back((b.to_vec(), hint, turns));
        let have = self.left.max(0.0) + self.wait.iter().map(|q| q.1 as f32 * TICK).sum::<f32>(); let too = have - 0.2 - self.slack; self.pace = 1.0 + (too * 0.6).clamp(-0.12, 0.25); self.slack = (self.slack - 0.0005).max(0.08); true
    }
    /// Advance, cull to `radius` around the camera and upload one buffer per item shape. Returns instances drawn.
    #[func]
    fn draw(&mut self, dt: f32, cam: Vector3, radius: f32, meshes: Array<Rid>, capacity: i64) -> i64 {
        self.since += dt; let mut rest = dt * self.pace; let mut waiting = false;
        loop {   // one report after the other, each for as long as it took
            if self.left <= 0.0 { if let Some((q, hint, turns)) = self.wait.pop_front() { self.turn(&turns); let q = if q.len() == self.v.len() * 2 { q } else { continue }; self.left += self.step(&q, hint); } else { waiting = true; self.left = 0.0; if self.started && rest > 0.0 { self.slack = (self.slack + rest * 0.5).min(0.35); } } }
            let h = if waiting { rest } else { rest.min(self.left) }; if h > 0.0 { let (v, k) = (&self.v, &self.k); for t in &mut self.it { if t.gone { t.s += t.v * h; } else if waiting { let o = t.trail[0] as usize; let sp = if self.stands { 0.0 } else { v[o].speed * k[o] }; t.s = t.s.max((t.s + sp * h).min(1.0)); } else { t.s = t.s.max((t.s + t.v * h).min(t.goal)); } } }
            rest -= h; if !waiting { self.left -= h; } if rest <= 1e-6 { break; }
        }
        let r2 = radius * radius; let cap = capacity as usize; for b in &mut self.bufs { b.clear(); } let mut n_ = 0; let mut it = std::mem::take(&mut self.it); let time = self.time; let water = self.water.clone(); let water = water.as_ref().map(|w| w.bind());
        for t in &mut it {
            let c = &self.v[t.trail[0] as usize].c; let (x, z) = (c[0] - cam.x, c[2] - cam.z); let far = x * x + z * z; if far > r2 { t.boat.live = false; continue; }
            let i = t.item as usize; let k = self.shape[i] as usize; if self.bufs[k].len() >= cap * 16 { continue; } let Some((p, d, mut size)) = self.place_of(t) else { continue }; size *= ((1.0 - far / r2) * 12.0).min(1.0); if size < 0.01 { continue; }
            // Afloat: it rides the waves, wanders a little from bank to bank and never lies quite straight.
            let speed = self.v[t.trail[0] as usize].speed * 2.0; t.boat.drift(p, d, speed, dt); if let Some(w) = &water { let b = &mut t.boat; let to = w.around(b.at[0], b.at[1], [b.yaw.cos(), -b.yaw.sin()], b.side, 1.2 + speed * 0.25); b.side += (to - b.side) * (1.0 - (-dt * (4.0 + speed)).exp()); } let o = &t.boat; let own = (t.seed.wrapping_mul(2654435769) >> 16) as f32 / 65535.0 * 6.283; let c = self.color[i];
            let (wander, sway) = ((time * 0.9 + own).sin() * 0.07 + (time * 0.53 + own * 2.3).sin() * 0.05, (time * 0.7 + own * 1.7).sin() * 0.13 + (time * 1.3 + own * 3.1).sin() * 0.05);
            let (s, q) = (o.yaw + sway + (own - 3.14) * 0.05).sin_cos(); let wander = wander * (1.0 - o.side.abs() * 2.2).max(0.0); let (sx, sz) = (o.yaw.cos() * (wander + o.side), -o.yaw.sin() * (wander + o.side)); let (x, z) = (o.at[0] + sx, o.at[1] + sz);
            let (mut h, mut gx, mut gz) = ripple(x, z, time, speed); if let Some(w) = &water { let q = w.lift(x, z); h += q.0; gx += q.1.clamp(-0.5, 0.5) * 0.6; gz += q.2.clamp(-0.5, 0.5) * 0.6; } let (rise, l) = (d[1], d[0].hypot(d[2]).max(1e-4)); let (gx, gz) = (gx * 1.6 + rise / l * d[0] / l, gz * 1.6 + rise / l * d[2] / l);   // it leans with the wave under it, and with the slope
            let (lean, dip) = (o.turn * 0.045, h - (1.0 - size) * 0.10); let n = [-gx, 1.0, -gz]; let nl = (n[0] * n[0] + 1.0 + n[2] * n[2]).sqrt(); let n = [n[0] / nl + q * lean, 1.0 / nl, n[2] / nl - s * lean];
            let fwd = [-s, s * n[0] / n[1] + q * n[2] / n[1], -q]; let fl = (fwd[0] * fwd[0] + fwd[1] * fwd[1] + fwd[2] * fwd[2]).sqrt(); let f = [fwd[0] / fl, fwd[1] / fl, fwd[2] / fl]; let r = [f[1] * n[2] - f[2] * n[1], f[2] * n[0] - f[0] * n[2], f[0] * n[1] - f[1] * n[0]];
            self.bufs[k].extend_from_slice(&[r[0] * size, n[0] * size, -f[0] * size, x, r[1] * size, n[1] * size, -f[1] * size, o.y + dip, r[2] * size, n[2] * size, -f[2] * size, z, c[0], c[1], c[2], c[3]]); n_ += 1;
        }
        self.it = it; for t in &mut self.it { t.age += dt; } self.it.retain(|t| !t.gone || t.s < 1.7);
        let mut rs = RenderingServer::singleton();
        for (k, b) in self.bufs.iter_mut().enumerate() { let c = (b.len() / 16) as i32; if c == 0 && self.counts[k] == 0 { continue; } self.counts[k] = c; let id = meshes.at(k);
            if c as usize > self.caps[k] { self.caps[k] = (c as usize).next_power_of_two().clamp(256, cap); rs.multimesh_allocate_data_ex(id, self.caps[k] as i32, MultimeshTransformFormat::TRANSFORM_3D).color_format(true).done(); }   // the whole buffer is sent each frame, so keep it no bigger than needed
            b.resize(self.caps[k] * 16, 0.0); rs.multimesh_set_buffer(id, &PackedFloat32Array::from(b.as_slice())); rs.multimesh_set_visible_instances(id, c); }
        n_
    }
    /// The goods rock on whatever disturbs this water.
    #[func] fn float_on(&mut self, water: Gd<crate::water::NativeWater>) { self.water = Some(water); }
    /// The clock of the buildings, so that the goods ride the very waves the shader draws.
    #[func] fn at(&mut self, time: f32) { self.time = time; }
    /// What was sent to the card last, for tests: 16 numbers per item.
    #[func] fn buffer(&self, k: i64) -> PackedFloat32Array { let n = self.counts[k as usize] as usize * 16; PackedFloat32Array::from(&self.bufs[k as usize][..n]) }
    /// Every thing on its way, for tests: [seed, x, y, z] each.
    #[func] fn things(&self) -> PackedFloat32Array { let mut r = vec![]; for t in &self.it { if let Some((p, _, _)) = self.place_of(t) { r.extend_from_slice(&[t.seed as f32, p[0], p[1], p[2]]); } } PackedFloat32Array::from(r) }
}
