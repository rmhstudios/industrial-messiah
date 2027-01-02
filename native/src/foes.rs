//! What raiders do, one game tick at a time: keep arm's length, choose somebody to strike or something to burn, walk there round what is not worth it.
//! Some keep a post, some want a thing that is no building, a harvester above all: both are places in their row, and what happens there is the part `wrath`'s.
//! Whom a blow hurts stays in `Sim.raiders.strike`, and what a blow at them does in `SimFight.struck`: the client asks that as well. Tests: tests/rules/fights.gd.
//! They fight in turns: a few strike at one person, the others go round to the back and wait. Nothing here is thrown with dice: who crouches (`ready`) steps aside
//! from a slow blow, and who has a guard up is open after it.
//! At a fortress that stands (`fort.rs`) they go round its walls and through its gates, see nobody behind a wall, and whoever was thrown into one comes out.
//! In a keep (`NativeKeep`, keep.rs) they see nobody through a wall, walk round it on the keep's way, and go on for a moment to where they saw somebody last.
use crate::{
    factory::NativeFactory,
    fort::{NativeFort, Walls},
    keep::NativeKeep,
    terrain::NativeTerrain,
};
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::f32::consts::{PI, TAU};

/// Numbers per raider, in and out: [id, sort, x, z, yaw, state, t, cd, target x, z, building, how, veer, post x, z, leash, goal x, z, reach, way, heart, again, owes, turn, ready]
/// leash: metres from the post at which nobody is worth following any more. With nobody in sight they walk back to it. 0: they keep none.
/// reach: metres from the goal at which they have it. They stand there and wait for what `Sim` makes of it. 0: they want none, and burn buildings.
/// way: one of `Raids.WAYS`. heart: 0: neither guards nor steps aside. again: seconds until they can step aside once more. owes: 1: somebody struck their guard, and they answer it.
/// turn: 1: theirs to strike at whoever they are at. 2: they have, and are getting their breath, or their guard is up or beaten: until that is over nobody else has it. Below 0: for so many seconds they have waited for it. ready: 1: would step aside now, which is seen.
pub const ROW: usize = 25;
const WAY: usize = 19;
const HEART: usize = 20;
const AGAIN: usize = 21;
const OWES: usize = 22;
const TURN: usize = 23;
const READY: usize = 24;
const WALL: f32 = 1.0;
const HUNT: f32 = 2.0;
const SHOOT: f32 = 3.0;
const SAP: f32 = 4.0;
const POST: f32 = 1.5; // metres from it that count as there
const WALK: f32 = 0.0;
const WIND: f32 = 1.0;
const STAGGER: f32 = 2.0;
const STRUCK: f32 = 3.0;
const COWED: f32 = 4.0;
const GUARD: f32 = 5.0;
const OPEN: f32 = 6.0;
const ASIDE: f32 = 7.0; // STRUCK: goes on walking, and its blow lands now. COWED: a lion makes it stagger now

const BODY: f32 = 0.3;
const STAIR: f32 = 0.8;
const EYES: f32 = 1.5;
const MEMORY: f32 = 5.0; // MEMORY: seconds they go on to where somebody was, about one chamber far
const NEAR: f32 = 39.0; // metres from the middle of a keep, to all sides, within which its walls count
fn within(k: &NativeKeep, p: [f32; 2]) -> bool {
    let m = k.to_map(p);
    m[0].abs() < NEAR && m[1].abs() < NEAR
}
/// Whether no keep has a wall between the two. a, b: place and height of the eyes in the world.
fn seen<K: std::ops::Deref<Target = NativeKeep>>(walls: &[K], a: [f32; 3], b: [f32; 3]) -> bool {
    walls.iter().all(|k| {
        let (p, q) = ([a[0], a[1]], [b[0], b[1]]);
        if !within(k, p) && !within(k, q) {
            return true;
        }
        let (m, n) = (k.to_map(p), k.to_map(q));
        k.k.sees([m[0], a[2] - k.base_y, m[1]], [n[0], b[2] - k.base_y, n[1]])
    })
}
/// How high somebody stands there, in the world.
fn ground<K: std::ops::Deref<Target = NativeKeep>>(walls: &[K], land: &NativeTerrain, q: [f32; 2]) -> f32 {
    walls.iter().find(|k| within(k, q)).map_or_else(|| land.height(q[0], q[1]), |k| k.base_y + k.k.height(k.to_map(q)))
}

#[derive(Clone, Copy, Default)]
struct Sort {
    speed: f32,
    range: f32,
    wind: f32,
    cd: f32,
    see: f32,
    steps: bool,
    waits: bool,
    first: bool,
}
impl Sort {
    fn far(&self) -> bool {
        self.range > 6.0
    }
}
/// up, open: seconds. aside: metres. again: seconds. ring: how many at a time. round: metres. See `Data.FIGHT`.
#[derive(Clone, Copy, Default)]
struct Fight {
    up: f32,
    open: f32,
    aside: f32,
    again: f32,
    ring: usize,
    round: f32,
}
/// x, z, where they look, and whether they draw back for a slow blow.
#[derive(Clone, Copy)]
struct Man {
    at: [f32; 2],
    look: f32,
    draws: bool,
}
/// What all of them see alike.
struct Scene<'a> {
    folk: &'a [Man],
    people: &'a [[f32; 3]],
    guards: &'a [[f32; 3]],
    goat: [f32; 3],
    walls: &'a [Vector3],
    works: &'a [Vector3],
    fac: &'a NativeFactory,
    land: &'a NativeTerrain,
    fort: Option<&'a Walls>,
}
impl Scene<'_> {
    fn sees(&self, a: [f32; 2], b: [f32; 2]) -> bool {
        self.fort.is_none_or(|f| f.sees(a, b))
    }
}

const SEEN: f32 = 7.0; // metres to somebody at which they crouch, ready to step aside
const REACH: f32 = 4.2; // metres at which they fear a slow blow, whose own reach is 3.6
const CLEAR: f32 = 4.5; // metres from whoever strikes at which they are safe of it, with the step such a blow carries one forward
const LEAP: f32 = 0.4; // seconds one step aside takes, the same in scripts/client/ents.gd
const SLANT: f32 = 0.42; // how far to the side of straight back
const WAIT: f32 = 4.0; // metres beyond the ring at which one can be given a turn
const NEXT: f32 = 0.6; // seconds before they could strike again at which they make room, so that the next is there by then
const NEARER: f32 = 18.0;
const FARTHER: f32 = 21.0; // between these who shoots likes to stand
const OFF: f32 = 20.0; // metres at which what never strikes stops
const THROWN: f32 = 20.0; // metres between two ticks beyond which somebody was set down there, not thrown
const LINE: f32 = 25.0;
const MARCH: f32 = 0.6; // how near those of one wall are to each other, and how slowly they go

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
/// stood: where those at a fort were at the end of the last tick.
pub struct NativeFoes {
    sorts: Vec<Sort>,
    f: Fight,
    keeps: Array<Gd<NativeKeep>>,
    up: Vec<f32>,
    fort: Option<Gd<NativeFort>>,
    stood: FxHashMap<i32, [f32; 2]>,
    last: FxHashMap<i32, ([f32; 2], f32)>,
    base: Base<RefCounted>,
}

fn turn(from: f32, to: f32, by: f32) -> f32 {
    let d = (to - from) % TAU;
    let d = (2.0 * d) % TAU - d;
    from + by.clamp(d.abs() - PI, d.abs()) * if d >= 0.0 { 1.0 } else { -1.0 }
}
fn len(v: [f32; 2]) -> f32 {
    (v[0] * v[0] + v[1] * v[1]).sqrt()
}
fn unit(v: [f32; 2]) -> [f32; 2] {
    let l = len(v);
    if l > 0.0 {
        [v[0] / l, v[1] / l]
    } else {
        [0.0; 2]
    }
}
fn front(m: &Man, q: [f32; 2]) -> bool {
    let d = [q[0] - m.at[0], q[1] - m.at[1]];
    let l = len(d);
    l < 1.0 || (-m.look.sin() * d[0] - m.look.cos() * d[1]) / l > 0.35
}
/// Out of reach of a slow blow: straight back and a little to one side, which side is theirs for good. `aside` metres at least.
fn away(from: [f32; 2], at: [f32; 2], id: i32, aside: f32) -> [f32; 2] {
    let d = [at[0] - from[0], at[1] - from[1]];
    let l = len(d);
    let w = if l > 0.05 { [d[0] / l, d[1] / l] } else { [1.0, 0.0] };
    let a = if id % 2 == 0 { SLANT } else { -SLANT };
    let (s, c) = a.sin_cos();
    let far = aside.max(CLEAR - l);
    [at[0] + (w[0] * c - w[1] * s) * far, at[1] + (w[0] * s + w[1] * c) * far]
}
fn nearest(at: [f32; 2], of: &[[f32; 3]], within: f32) -> Option<(f32, [f32; 2])> {
    let mut best = None;
    let mut bd = within;
    for o in of {
        let q = len([o[0] - at[0], o[1] - at[1]]);
        if q < bd {
            bd = q;
            best = Some((q, [o[0], o[1]]));
        }
    }
    best
}

#[godot_api]
impl NativeFoes {
    /// Per sort of raider: speed, range, seconds of drawing back, seconds between blows, how far it sees people, does it step aside, does it wait for its turn, is it the first to have one.
    /// fight: seconds a guard stays up, seconds open after it, metres aside, seconds until the next step, how many strike at one person, metres at which the others go round.
    #[func]
    fn setup(&mut self, v: PackedFloat32Array, fight: PackedFloat32Array) {
        self.sorts = v
            .as_slice()
            .as_chunks::<8>()
            .0
            .iter()
            .map(|c| Sort {
                speed: c[0],
                range: c[1],
                wind: c[2],
                cd: c[3],
                see: c[4],
                steps: c[5] > 0.0,
                waits: c[6] > 0.0,
                first: c[7] > 0.0,
            })
            .collect();
        if let [up, open, aside, again, ring, round] = *fight.as_slice() {
            self.f = Fight { up, open, aside, again, ring: ring as usize, round };
        }
    }
    /// The fortresses that stand, see the part `strongholds`.
    #[func]
    fn forts(&mut self, fort: Gd<NativeFort>) {
        self.fort = Some(fort);
    }
    /// Where a step aside from there ends, for whoever shows it before the host has said so.
    #[func]
    fn aside(from: Vector2, at: Vector2, id: i64, metres: f32) -> Vector2 {
        let q = away([from.x, from.y], [at.x, at.y], id as i32, metres);
        Vector2::new(q[0], q[1])
    }
    /// The keeps that stand, and how high in the world each of `people` of the next `step` stands.
    #[func]
    fn walls(&mut self, keeps: Array<Gd<NativeKeep>>, up: PackedFloat32Array) {
        self.keeps = keeps;
        self.up = up.to_vec();
    }
    /// The nearest of these points within reach: its index, or -1.
    #[func]
    fn nearest(at: PackedVector2Array, p: Vector2, within: f32) -> i64 {
        let (mut best, mut bd) = (-1, within);
        for (i, o) in at.as_slice().iter().enumerate() {
            let q = o.distance_to(p);
            if q < bd {
                bd = q;
                best = i as i64;
            }
        }
        best
    }
    /// lions: x and z of whoever has one beside them, and within how many metres raiders flinch. shy: ids of those that have flinched already.
    /// people: those on foot who live, x and z and where they look, draws: 1 for each who draws back for a slow blow. guards: the brothers. goat: who bears the blame, x and z and from how
    /// far off raiders want nobody else. walls, works: what a wall of raiders and a saboteur go for first, x and z and which building. Only asked for if there is one of them.
    #[func]
    fn step(
        &mut self,
        dt: f32,
        rows: PackedFloat32Array,
        people: PackedVector3Array,
        draws: PackedByteArray,
        guards: PackedVector2Array,
        goat: Vector3,
        lions: PackedVector3Array,
        shy: PackedInt32Array,
        walls: PackedVector3Array,
        works: PackedVector3Array,
        fac: Gd<NativeFactory>,
        land: Gd<NativeTerrain>,
    ) -> PackedFloat32Array {
        let (fac, land) = (fac.bind(), land.bind());
        let mut out = rows.as_slice().to_vec();
        let n = out.len() / ROW;
        let guards = guards.as_slice().iter().map(|p| [p.x, p.y, 0.0]).collect::<Vec<_>>();
        let folk = people
            .as_slice()
            .iter()
            .enumerate()
            .map(|(i, p)| Man { at: [p.x, p.y], look: p.z, draws: draws.as_slice().get(i).is_some_and(|d| *d > 0) })
            .collect::<Vec<_>>();
        let people = folk.iter().map(|m| [m.at[0], m.at[1], 0.0]).collect::<Vec<_>>();
        let fortress = self.fort.clone();
        let held = fortress.as_ref().map(|f| f.bind());
        let fort = held.as_ref().map(|f| &f.walls).filter(|w| !w.none());
        let was = std::mem::take(&mut self.stood);
        let mut stood = FxHashMap::default();
        // whoever was thrown into a wall or through one since the last tick is back on the side they came from
        if let Some(w) = fort {
            for e in out.as_chunks_mut::<ROW>().0 {
                let (id, p) = (e[0] as i32, [e[2], e[3]]);
                let old = was.get(&id).copied();
                if self.sorts.get(e[1] as usize).is_none() {
                    if let Some(o) = old {
                        stood.insert(id, o);
                    }
                    continue;
                } // flying: judged when they land
                if !w.near(p) {
                    continue;
                }
                let q = w.out_of(old.filter(|o| len([o[0] - p[0], o[1] - p[1]]) < THROWN).map_or(p, |o| w.step(o, p)));
                e[2] = q[0];
                e[3] = q[1];
            }
        }
        let c = Scene {
            folk: &folk,
            people: &people,
            guards: &guards,
            goat: [goat.x, goat.y, goat.z],
            walls: walls.as_slice(),
            works: works.as_slice(),
            fac: &fac,
            land: &land,
            fort,
        };
        let mut bound: Vec<_> = (0..self.keeps.len()).map(|i| self.keeps.at(i)).collect();
        let mut keeps: Vec<_> = bound.iter_mut().map(|k| k.bind_mut()).collect();
        let mut last = std::mem::take(&mut self.last);
        if keeps.is_empty() {
            last.clear();
        } else if !last.is_empty() {
            last.retain(|id, _| (0..n).any(|i| out[i * ROW] as i32 == *id));
        }
        let at = self.turns(&mut out, &c, &keeps);
        let march = march(&out);
        let mut many = vec![0; folk.len()];
        for m in at.iter().filter_map(|w| w.and_then(|w| w.2)) {
            many[m] += 1;
        }
        for i in 0..n {
            let mut e = [0.0f32; ROW];
            e.copy_from_slice(&out[i * ROW..(i + 1) * ROW]);
            let Some(d) = self.sorts.get(e[1] as usize) else { continue };
            e[6] += dt;
            e[7] = (e[7] - dt).max(0.0);
            e[AGAIN] = (e[AGAIN] - dt).max(0.0);
            let mut p = [e[2], e[3]];
            // arm's length from each other, also while striking, so a mob surrounds you instead of stacking up
            let mut push = [0.0f32; 2];
            for o in 0..n {
                if o == i {
                    continue;
                }
                let a = [p[0] - out[o * ROW + 2], p[1] - out[o * ROW + 3]];
                if a[0].abs() >= 1.9 || a[1].abs() >= 1.9 {
                    continue;
                }
                let gap = len(a);
                if gap < 1.9 {
                    let w = if gap > 0.01 { [a[0] / gap, a[1] / gap] } else { [e[0].cos(), e[0].sin()] };
                    push[0] += w[0] * (1.9 - gap);
                    push[1] += w[1] * (1.9 - gap);
                }
            }
            if push != [0.0; 2] {
                let k = 4.5 * dt / len(push).max(1.0);
                let q = [p[0] + push[0] * k, p[1] + push[1] * k];
                if !fac.stands(q[0], q[1]) {
                    p = q;
                }
            }
            let was = [e[2], e[3]];
            let home = keeps.iter().position(|k| within(k, was));
            let id = e[0] as i32;
            let memory = last.get(&id).map(|m| m.0);
            let ready = e[5] != WIND;
            self.one(
                &mut e,
                &mut p,
                d,
                dt,
                &c,
                at[i],
                march[i],
                at[i].and_then(|w| w.2).is_some_and(|m| many[m] > 1),
                home.map(|k| &mut *keeps[k]),
                memory,
            );
            // no step, and no shove of the others, takes them through a wall
            if let Some(k) = home.or_else(|| keeps.iter().position(|k| within(k, p))) {
                let k = &keeps[k];
                let (a, b) = (k.to_map(was), k.to_map(p));
                let q = k.k.slide([a[0], k.k.height(a), a[1]], [b[0] - a[0], 0.0, b[1] - a[1]], BODY, STAIR);
                p = k.to_world([q[0], q[2]]);
                match at[i] {
                    Some(w) => {
                        last.insert(id, (w.1, MEMORY));
                    }
                    None => {
                        if let Some(m) = last.get_mut(&id) {
                            m.1 -= dt;
                            if m.1 <= 0.0 || len([m.0[0] - p[0], m.0[1] - p[1]]) <= 1.0 {
                                last.remove(&id);
                            }
                        }
                    }
                }
            }
            // a blow at a person or a building begins here, and nowhere else
            if ready
                && e[5] == WIND
                && lions.as_slice().iter().any(|l| len([l.x - p[0], l.y - p[1]]) <= l.z)
                && !shy.as_slice().contains(&(e[0] as i32))
            {
                e[5] = COWED;
                e[7] = d.cd;
                e[OWES] = 0.0;
            }
            e[READY] = if d.steps
                && e[HEART] > 0.0
                && e[AGAIN] <= 0.0
                && e[5] == WALK
                && nearest(p, &people, SEEN).is_some()
            {
                1.0
            } else {
                0.0
            };
            if e[5] == ASIDE || e[5] == COWED {
                e[TURN] = 0.0;
            } else if e[TURN] <= 0.0 {
                e[TURN] = (e[TURN] - dt).max(-30.0);
            } else if e[5] != WALK && e[5] != WIND && e[TURN] > 0.0 {
                e[TURN] = 2.0;
            }
            if let Some(w) = c.fort.filter(|w| w.near([e[2], e[3]])) {
                p = w.step([e[2], e[3]], p);
                stood.insert(e[0] as i32, p);
            } // nothing that moved them takes them through a wall
            e[2] = p[0];
            e[3] = p[1];
            out[i * ROW..(i + 1) * ROW].copy_from_slice(&e);
        }
        self.last = last;
        self.stood = stood;
        PackedFloat32Array::from(out)
    }
}
/// Whom one of them is after: one of `folk`, a brother, or nobody. on: how high somebody stands somewhere, asked only in a keep.
#[allow(clippy::too_many_arguments)]
fn pick<K: std::ops::Deref<Target = NativeKeep>>(
    up: &[f32],
    e: &[f32],
    d: &Sort,
    fort: Option<&Walls>,
    folk: &[Man],
    people: &[[f32; 3]],
    guards: &[[f32; 3]],
    goat: [f32; 3],
    keeps: &[K],
    on: impl Fn([f32; 2]) -> f32,
) -> Option<(f32, [f32; 2], Option<usize>)> {
    if e[WAY] == SAP {
        return None;
    }
    let (p, post, leash) = ([e[2], e[3]], [e[13], e[14]], e[15]);
    let all = fort.and_then(|f| f.home(post)).filter(|h| leash >= h.1 - 0.1); // called to defend a fort: all of it, not only round their post
    let held = |q: [f32; 2]| match all {
        Some((mid, far)) => len([q[0] - mid[0], q[1] - mid[1]]) <= far,
        None => leash <= 0.0 || len([q[0] - post[0], q[1] - post[1]]) <= leash,
    };
    // within a keep: only whom they can see. up: how high in the world that one stands
    let eyes = if keeps.is_empty() { 0.0 } else { on(p) + EYES };
    let clear = |q: [f32; 2], up: Option<f32>| {
        keeps.is_empty() || seen(keeps, [p[0], p[1], eyes], [q[0], q[1], up.unwrap_or_else(|| on(q)) + EYES])
    };
    // whoever keeps a post sees only who comes near it: so they never stand at the end of the leash, one step to and one step fro
    let near = |of: &[[f32; 3]], up: &[f32], within: f32| {
        let mut best = None;
        let mut bd = within;
        for (i, o) in of.iter().enumerate() {
            let q = len([o[0] - p[0], o[1] - p[1]]);
            if q < bd && held([o[0], o[1]]) && clear([o[0], o[1]], up.get(i).copied()) {
                bd = q;
                best = Some((q, [o[0], o[1]], i));
            }
        }
        best
    };
    let see = if e[WAY] == HUNT && leash <= 0.0 && e[18] <= 0.0 {
        f32::MAX
    } else if e[WAY] == WALL {
        d.see.min(6.0)
    } else {
        d.see
    };
    let foe = near(people, up, see).map(|f| (f.0, f.1, Some(f.2)));
    let g = [goat[0], goat[1]];
    let far = len([g[0] - p[0], g[1] - p[1]]);
    if far <= goat[2] && held(g) && clear(g, None) {
        return Some((far, g, folk.iter().position(|m| len([m.at[0] - g[0], m.at[1] - g[1]]) < 0.1)));
    }
    if d.far() {
        return foe;
    } // a watchman goes only so far from his tower: an archer who stopped to shoot at him would stand out there for good
    near(guards, &[], foe.map_or(12.0, |f| f.0.min(12.0))).map(|f| (f.0, f.1, None)).or(foe)
}
/// Gives out the turns: at one person no more than `ring` strike hand to hand, and as many shoot. Champions first, then whoever is near and has waited long. Whoever has struck and is ready
/// for more makes room for another, if one waits.
fn hand_out(
    sorts: &[Sort],
    f: &Fight,
    rows: &mut [f32],
    folk: &[Man],
    fort: Option<&Walls>,
    at: &[Option<(f32, [f32; 2], Option<usize>)>],
) {
    let n = rows.len() / ROW;
    for m in 0..folk.len() {
        for shoots in [false, true] {
            let mut busy = 0;
            let mut wait: Vec<(f32, usize)> = vec![];
            let mut done = vec![];
            for i in 0..n {
                let Some((far, _, Some(who))) = at[i] else { continue };
                if who != m {
                    continue;
                }
                let e = &mut rows[i * ROW..(i + 1) * ROW];
                let d = &sorts[e[1] as usize];
                if !d.waits || d.far() != shoots {
                    continue;
                }
                let within = if shoots { d.range } else { f.round + WAIT };
                let blind = !fort.is_none_or(|w| w.sees([e[2], e[3]], folk[m].at));
                if e[TURN] > 0.0 && (far > within || blind && e[5] == WALK) {
                    e[TURN] = 0.0;
                }
                if e[TURN] == 2.0 && e[5] == WALK && e[7] <= NEXT {
                    e[TURN] = 0.0;
                    done.push((far, i));
                    continue;
                }
                if e[TURN] > 0.0 || e[5] == WIND || e[5] == GUARD && e[OWES] > 0.0 {
                    busy += 1;
                } else if e[5] == WALK && far <= within && !blind {
                    wait.push((far + e[7] * 3.0 + e[TURN] * 2.0 - if d.first { 100.0 } else { 0.0 }, i));
                }
            }
            for v in [&mut wait, &mut done] {
                v.sort_by(|a, b| a.0.total_cmp(&b.0));
            }
            for (_, i) in wait.iter().chain(&done).take(f.ring.saturating_sub(busy)) {
                rows[i * ROW + TURN] = 1.0;
            }
        }
    }
}
/// Those who walk as a wall keep level: how fast each goes, of its speed. Whoever is ahead of the others nearby waits for them.
fn march(rows: &[f32]) -> Vec<f32> {
    let n = rows.len() / ROW;
    let row = |i: usize| &rows[i * ROW..(i + 1) * ROW];
    let mut out = vec![1.0; n];
    for i in 0..n {
        let e = row(i);
        if e[WAY] != WALL {
            continue;
        }
        let mut ahead = 0.0;
        let mut k = 0.0;
        for o in 0..n {
            let q = row(o);
            let d = [e[2] - q[2], e[3] - q[3]];
            if q[WAY] == WALL && len(d) < LINE {
                ahead += -e[4].sin() * d[0] - e[4].cos() * d[1];
                k += 1.0;
            }
        }
        out[i] = MARCH * (1.0 - ahead / k * 0.2).clamp(0.3, 1.5);
    }
    out
}
impl NativeFoes {
    /// Whom each of them is after, see `pick`.
    fn who<K: std::ops::Deref<Target = NativeKeep>>(
        &self,
        e: &[f32],
        d: &Sort,
        c: &Scene,
        keeps: &[K],
    ) -> Option<(f32, [f32; 2], Option<usize>)> {
        pick(&self.up, e, d, c.fort, c.folk, c.people, c.guards, c.goat, keeps, |q| ground(keeps, c.land, q))
    }
    /// Gives out the turns, see `hand_out`. -> whom each is after.
    fn turns<K: std::ops::Deref<Target = NativeKeep>>(
        &self,
        rows: &mut [f32],
        c: &Scene,
        keeps: &[K],
    ) -> Vec<Option<(f32, [f32; 2], Option<usize>)>> {
        let n = rows.len() / ROW;
        let at: Vec<_> = (0..n)
            .map(|i| {
                let e = &rows[i * ROW..(i + 1) * ROW];
                self.sorts.get(e[1] as usize).and_then(|d| self.who(e, d, c, keeps))
            })
            .collect();
        hand_out(&self.sorts, &self.f, rows, c.folk, c.fort, &at);
        at
    }
    fn one(
        &self,
        e: &mut [f32; ROW],
        p: &mut [f32; 2],
        d: &Sort,
        dt: f32,
        c: &Scene,
        who: Option<(f32, [f32; 2], Option<usize>)>,
        march: f32,
        crowd: bool,
        keep: Option<&mut NativeKeep>,
        memory: Option<[f32; 2]>,
    ) {
        let fac = c.fac;
        let f = &self.f;
        if e[5] == STAGGER {
            if e[6] > 0.9 {
                e[5] = WALK;
            }
            return;
        }
        if e[5] == OPEN {
            if e[6] >= f.open {
                e[5] = WALK;
            }
            return;
        }
        if e[5] == ASIDE {
            let k = (dt / (LEAP - e[6] + dt).max(dt)).min(1.0);
            let q = [p[0] + (e[8] - p[0]) * k, p[1] + (e[9] - p[1]) * k];
            if self.free(*p, q, c) {
                *p = q;
            }
            if e[6] >= LEAP - 0.001 {
                e[5] = WALK;
            }
            return;
        }
        if e[5] == WIND {
            if e[6] >= d.wind {
                e[5] = STRUCK;
                e[7] = d.cd;
                e[6] = 0.0;
            }
            return;
        }
        if e[5] == GUARD {
            // whoever struck it has an answer coming as soon as it is down, and only then are they open
            let near = nearest(*p, c.people, d.range + 1.0).filter(|q| c.sees(*p, q.1));
            if let Some((_, q)) = near {
                e[4] = turn(e[4], (p[0] - q[0]).atan2(p[1] - q[1]), dt * 7.0);
            }
            if e[6] < f.up {
                return;
            }
            e[6] = 0.0;
            if let (Some((_, q)), true) = (near, e[OWES] > 0.0) {
                e[5] = WIND;
                e[8] = q[0];
                e[9] = q[1];
                e[11] = 1.0;
            } else {
                e[5] = OPEN;
                e[OWES] = 0.0;
            }
            return;
        }
        // somebody before them draws back for a slow blow: out of its reach
        if d.steps && e[HEART] > 0.0 && e[AGAIN] <= 0.0 {
            if let Some(m) =
                c.folk.iter().find(|m| m.draws && len([m.at[0] - p[0], m.at[1] - p[1]]) < REACH && front(m, *p))
            {
                let q = away(m.at, *p, e[0] as i32, f.aside);
                e[5] = ASIDE;
                e[6] = 0.0;
                e[AGAIN] = f.again;
                e[8] = q[0];
                e[9] = q[1];
                return;
            }
        }
        // the scapegoat, else somebody close by, else what they came for, else the nearest building worth burning
        let (post, leash) = ([e[13], e[14]], e[15]);
        let man = who.and_then(|w| w.2);
        let who = who.map(|w| (len([w.1[0] - p[0], w.1[1] - p[1]]), w.1));
        let held = |q: [f32; 2]| leash <= 0.0 || len([q[0] - post[0], q[1] - post[1]]) <= leash;
        let aim = if who.is_some() {
            None
        } else if let Some(m) = memory.filter(|m| held(*m)) {
            Some((m, 1.0))
        } else if leash > 0.0 {
            Some((post, POST))
        } else if e[18] > 0.0 {
            Some(([e[16], e[17]], e[18]))
        } else {
            None
        };
        if let Some((q, _)) = aim.filter(|(q, reach)| len([q[0] - p[0], q[1] - p[1]]) <= *reach && c.sees(*p, *q)) {
            if leash <= 0.0 {
                e[4] = turn(e[4], (p[0] - q[0]).atan2(p[1] - q[1]), dt * 7.0);
            }
            return;
        }
        let (bd, to) = match who.or(aim.map(|(q, _)| (1e9, q))) {
            Some(w) => w,
            None => {
                let place = fac.place(e[10] as i64).or_else(|| {
                    let first = match e[WAY] {
                        WALL => c.walls,
                        SAP => c.works,
                        _ => &[],
                    };
                    let id = first
                        .iter()
                        .map(|v| (len([v.x - p[0], v.y - p[1]]), v.z))
                        .min_by(|a, b| a.0.total_cmp(&b.0))
                        .map_or_else(|| fac.prey(p[0], p[1]), |q| q.1 as i64);
                    e[10] = id as f32;
                    fac.place(id)
                });
                match place {
                    Some((x, z, size)) => ((len([x - p[0], z - p[1]]) - size).max(0.0), [x, z]),
                    None => (1e9, [0.0; 2]),
                }
            }
        };
        // who strikes looks at what they strike, who walks in a keep looks where the way goes. road: where that is, way: straight there
        let seen = who.is_none() || c.sees(*p, to);
        let dir = [to[0] - p[0], to[1] - p[1]];
        let way = unit(dir);
        let mut road = way;
        if let Some(k) = keep.filter(|_| bd > d.range * 0.85) {
            let w = k.k.way(k.to_map(*p), k.to_map(to));
            let w = k.to_world(w);
            let w = [w[0] - p[0], w[1] - p[1]];
            road = if len(w) > 1e-3 { unit(w) } else { [0.0; 2] };
        }
        if let Some(q) = c.fort.map(|f| f.next(*p, to)).filter(|q| *q != to) {
            road = unit([q[0] - p[0], q[1] - p[1]]);
        } // where the straight way is shut, they walk the one through the gates
        let face = if c.fort.is_some() && seen && len(dir) <= d.range { way } else { road };
        if len(face) > 0.0 {
            e[4] = turn(e[4], (-face[0]).atan2(-face[1]), dt * 7.0);
        }
        let wind = |e: &mut [f32; ROW]| {
            e[5] = WIND;
            e[6] = 0.0;
            e[8] = to[0];
            e[9] = to[1];
            e[11] = if who.is_some() { 1.0 } else { 0.0 };
        };
        if d.range <= 0.0 {
            if len(dir) > OFF {
                self.walk(e, p, d, dt, road, c, march);
            }
            return;
        }
        // whoever shoots from a post in a fort keeps it, and shoots when they see
        if d.far() && man.is_some() && leash > 0.0 && c.fort.is_some_and(|f| f.home(post).is_some()) {
            if seen && bd <= d.range * 0.97 {
                if e[7] <= 0.0 && e[TURN] == 1.0 {
                    wind(e);
                }
                return;
            }
            if len([post[0] - p[0], post[1] - p[1]]) > POST {
                let q = c.fort.map_or(post, |f| f.next(*p, post));
                self.walk(e, p, d, dt, unit([q[0] - p[0], q[1] - p[1]]), c, 1.0);
            }
            return;
        }
        if e[WAY] == SHOOT && d.far() {
            if seen && bd <= d.range * 0.97 && e[7] <= 0.0 && (e[TURN] == 1.0 || man.is_none()) {
                wind(e);
                return;
            }
            if who.is_some() && seen && bd < NEARER {
                let q = [p[0] - way[0] * d.speed * dt, p[1] - way[1] * d.speed * dt];
                if self.free(*p, q, c) {
                    *p = q;
                }
                return;
            }
            if seen && bd <= FARTHER {
                return;
            }
            self.walk(e, p, d, dt, road, c, march);
            return;
        }
        // not their turn: round to the back, and wait there. Also while they get their breath, if they are not alone
        if let Some(m) = man.filter(|_| seen && d.waits && !d.far()) {
            let m = &c.folk[m];
            if e[TURN] <= 0.0 {
                if bd < f.round + 0.8 {
                    self.circle(p, d, dt, m, f.round, way, c);
                    return;
                }
            } else if crowd && bd <= d.range * 0.85 && e[7] > 0.3 {
                self.circle(p, d, dt, m, d.range * 0.8, way, c);
                return;
            }
        }
        if seen && bd <= d.range * 0.85 {
            if e[7] <= 0.0 && (e[TURN] == 1.0 || man.is_none() || !d.waits) {
                wind(e);
            }
            return;
        }
        self.walk(e, p, d, dt, road, c, if who.is_some() { 1.0 } else { march });
    }
    /// Can they stand there, and get there from here?
    fn free(&self, p: [f32; 2], q: [f32; 2], c: &Scene) -> bool {
        c.fac.id_on(q[0], q[1]).is_none_or(|id| c.fac.low(id))
            && c.fac.wall_between(p, q, c.land.height(q[0], q[1])).is_none()
    }
    /// Along a circle round somebody, the shorter way to their back. Once behind them they stand, and what keeps them apart from each other spreads them.
    fn circle(&self, p: &mut [f32; 2], d: &Sort, dt: f32, m: &Man, round: f32, way: [f32; 2], c: &Scene) {
        let l = len([p[0] - m.at[0], p[1] - m.at[1]]);
        let off = turn(0.0, (p[0] - m.at[0]).atan2(p[1] - m.at[1]) - m.look, PI); // 0: right behind them
        let by = if off.abs() > 0.5 { -off.signum() } else { 0.0 };
        let side = [-way[1] * by, way[0] * by];
        let k = d.speed * 0.6 * dt;
        let back = (round - l).clamp(-k, d.speed * dt);
        let q = [p[0] + side[0] * k - way[0] * back, p[1] + side[1] * k - way[1] * back];
        if self.free(*p, q, c) {
            *p = q;
        }
    }
    /// One step that way: round what is not worth it, and through what is.
    fn walk(&self, e: &mut [f32; ROW], p: &mut [f32; 2], d: &Sort, dt: f32, way: [f32; 2], c: &Scene, pace: f32) {
        let (fac, land) = (c.fac, c.land);
        let v = d.speed * pace;
        let step = [way[0] * v * dt, way[1] * v * dt];
        let on = |k: f32| [p[0] + way[0] * k, p[1] + way[1] * k];
        let a = on(1.0);
        let hit = fac.wall_between(*p, a, land.height(a[0], a[1])).or_else(|| {
            let q = on(1.2);
            fac.id_on(q[0], q[1])
        });
        e[12] = if e[12] > 0.0 { (e[12] - dt).max(0.0) } else { (e[12] + dt).min(0.0) };
        if let Some(id) = hit {
            if fac.safe(id) {
                // not worth burning: they go round it and keep to the side they began with
                let (x, z, _) = fac.place(id).unwrap_or_default();
                let side = if e[12] != 0.0 {
                    e[12].signum()
                } else if step[0] * (z - p[1]) - step[1] * (x - p[0]) >= 0.0 {
                    -1.0
                } else {
                    1.0
                };
                e[12] = side * 3.0;
                for a in [0.6f32, 1.1, 1.6, 2.2, 2.8] {
                    let (s, c) = (a * side).sin_cos();
                    let w = [way[0] * c - way[1] * s, way[0] * s + way[1] * c];
                    if fac.id_on(p[0] + w[0] * 1.2, p[1] + w[1] * 1.2).is_none() {
                        p[0] += w[0] * v * dt;
                        p[1] += w[1] * v * dt;
                        return;
                    }
                }
                e[12] = -e[12];
                return;
            }
            if !fac.low(id) {
                if e[7] <= 0.0 && d.range > 0.0 {
                    let (x, z, _) = fac.place(id).unwrap_or_default();
                    e[10] = id as f32;
                    e[5] = WIND;
                    e[6] = 0.0;
                    e[8] = x;
                    e[9] = z;
                    e[11] = 0.0;
                }
                return;
            }
        }
        p[0] += step[0];
        p[1] += step[1];
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const SWORD: Sort =
        Sort { speed: 3.0, range: 2.0, wind: 0.6, cd: 2.0, see: 20.0, steps: false, waits: true, first: false };
    const BOW: Sort = Sort { range: 18.0, ..SWORD };
    const FIGHT: Fight = Fight { up: 1.1, open: 0.9, aside: 2.4, again: 5.0, ring: 2, round: 4.5 };
    /// A raider of sort 0 at a place, after whatever `way` says, keeping no post.
    fn raider(x: f32, z: f32, way: f32) -> [f32; ROW] {
        let mut e = [0.0; ROW];
        e[2] = x;
        e[3] = z;
        e[WAY] = way;
        e
    }
    fn whom(e: &[f32], d: &Sort, people: &[[f32; 2]], guards: &[[f32; 2]], goat: [f32; 3]) -> Option<[f32; 2]> {
        let folk: Vec<Man> = people.iter().map(|&at| Man { at, look: 0.0, draws: false }).collect();
        let up = |l: &[[f32; 2]]| l.iter().map(|p| [p[0], p[1], 0.0]).collect::<Vec<_>>();
        pick::<&NativeKeep>(&[], e, d, None, &folk, &up(people), &up(guards), goat, &[], |_| 0.0).map(|w| w.1)
    }
    const NO_GOAT: [f32; 3] = [0.0, 0.0, -1.0];

    #[test]
    fn they_go_for_the_nearest_they_can_see() {
        let e = raider(0.0, 0.0, 0.0);
        let two = [[15.0, 0.0], [0.0, -9.0]];
        assert_eq!(whom(&e, &SWORD, &two, &[], NO_GOAT), Some([0.0, -9.0]));
        assert_eq!(whom(&e, &SWORD, &[[21.0, 0.0]], &[], NO_GOAT), None, "out of sight");
        assert_eq!(
            whom(&raider(0.0, 0.0, HUNT), &SWORD, &[[500.0, 0.0]], &[], NO_GOAT),
            Some([500.0, 0.0]),
            "a hunter knows where they are"
        );
        assert_eq!(
            whom(&raider(0.0, 0.0, WALL), &SWORD, &[[8.0, 0.0]], &[], NO_GOAT),
            None,
            "a wall of them looks only just ahead"
        );
        assert_eq!(
            whom(&raider(0.0, 0.0, SAP), &SWORD, &two, &[], NO_GOAT),
            None,
            "a saboteur is after the works alone"
        );
    }
    #[test]
    fn the_scapegoat_and_the_brothers_draw_them() {
        let e = raider(0.0, 0.0, 0.0);
        let man = [[5.0, 0.0]];
        assert_eq!(
            whom(&e, &SWORD, &man, &[], [0.0, 30.0, 40.0]),
            Some([0.0, 30.0]),
            "whoever bears the blame, near or far"
        );
        assert_eq!(
            whom(&e, &SWORD, &man, &[], [0.0, 30.0, 10.0]),
            Some([5.0, 0.0]),
            "unless the blame does not reach that far"
        );
        assert_eq!(whom(&e, &SWORD, &man, &[[0.0, 3.0]], NO_GOAT), Some([0.0, 3.0]), "a brother nearer than the man");
        assert_eq!(whom(&e, &SWORD, &man, &[[0.0, 7.0]], NO_GOAT), Some([5.0, 0.0]));
        assert_eq!(whom(&e, &BOW, &man, &[[0.0, 3.0]], NO_GOAT), Some([5.0, 0.0]), "archers leave the brothers be");
    }
    #[test]
    fn a_guard_follows_only_as_far_as_the_leash() {
        let mut e = raider(8.0, 0.0, 0.0);
        e[15] = 10.0; // post at the middle
        assert_eq!(whom(&e, &SWORD, &[[11.0, 0.0]], &[], NO_GOAT), None);
        assert_eq!(whom(&e, &SWORD, &[[9.5, 0.0]], &[], NO_GOAT), Some([9.5, 0.0]));
        assert_eq!(
            whom(&e, &SWORD, &[[9.0, 0.0]], &[], [30.0, 0.0, 40.0]),
            Some([9.0, 0.0]),
            "nor does the blame pull them off it"
        );
    }
    /// Who of `rows` may strike, all of them after one man at the middle.
    fn turns(sorts: &[Sort], rows: &mut [f32]) -> Vec<f32> {
        let folk = [Man { at: [0.0, 0.0], look: 0.0, draws: false }];
        let at: Vec<_> =
            rows.as_chunks::<ROW>().0.iter().map(|e| Some((len([e[2], e[3]]), [0.0, 0.0], Some(0)))).collect();
        hand_out(sorts, &FIGHT, rows, &folk, None, &at);
        rows.as_chunks::<ROW>().0.iter().map(|e| e[TURN]).collect()
    }
    #[test]
    fn two_strike_at_a_time_and_as_many_shoot() {
        let mut rows: Vec<f32> = [5.0, 2.0, 3.0, 4.0, 20.0].iter().flat_map(|&x| raider(x, 0.0, 0.0)).collect();
        assert_eq!(
            turns(&[SWORD], &mut rows),
            [0.0, 1.0, 1.0, 0.0, 0.0],
            "the two nearest, and nobody else while they have it"
        );
        assert_eq!(turns(&[SWORD], &mut rows), [0.0, 1.0, 1.0, 0.0, 0.0]);
        let mut rows: Vec<f32> = [2.0, 3.0, 4.0, 10.0, 12.0, 14.0]
            .iter()
            .enumerate()
            .flat_map(|(i, &x)| {
                let mut e = raider(x, 0.0, 0.0);
                e[1] = (i / 3) as f32;
                e
            })
            .collect();
        assert_eq!(turns(&[SWORD, BOW], &mut rows), [1.0, 1.0, 0.0, 1.0, 1.0, 0.0]);
    }
    #[test]
    fn champions_and_the_patient_go_first() {
        let mut rows: Vec<f32> = [2.0, 3.0, 8.0]
            .iter()
            .enumerate()
            .flat_map(|(i, &x)| {
                let mut e = raider(x, 0.0, 0.0);
                e[1] = (i == 2) as i32 as f32;
                e
            })
            .collect();
        assert_eq!(turns(&[SWORD, Sort { first: true, ..SWORD }], &mut rows), [1.0, 0.0, 1.0]);
        let mut rows: Vec<f32> = [2.0, 3.0, 6.0].iter().flat_map(|&x| raider(x, 0.0, 0.0)).collect();
        rows[2 * ROW + TURN] = -10.0; // has waited ten seconds
        assert_eq!(turns(&[SWORD], &mut rows), [1.0, 0.0, 1.0]);
    }
    /// Whoever has struck makes room for the one behind. With nobody waiting they go again.
    #[test]
    fn a_turn_passes_on() {
        let mut rows: Vec<f32> = [2.0, 3.0, 4.0].iter().flat_map(|&x| raider(x, 0.0, 0.0)).collect();
        rows[TURN] = 2.0;
        rows[ROW + TURN] = 1.0;
        assert_eq!(turns(&[SWORD], &mut rows), [0.0, 1.0, 1.0]);
        let mut rows: Vec<f32> = [2.0, 3.0].iter().flat_map(|&x| raider(x, 0.0, 0.0)).collect();
        rows[TURN] = 2.0;
        rows[ROW + TURN] = 1.0;
        assert_eq!(turns(&[SWORD], &mut rows), [1.0, 1.0]);
        let mut rows = raider(30.0, 0.0, 0.0).to_vec();
        rows[TURN] = 1.0;
        assert_eq!(turns(&[SWORD], &mut rows), [0.0], "too far off to hold on to it");
    }
    /// They come round the short way, and no faster than allowed.
    #[test]
    fn they_turn_only_so_fast() {
        let near = |a: f32, b: f32| assert!((a - b).sin().abs() < 1e-4 && (a - b).cos() > 0.0, "{a} {b}");
        near(turn(0.0, 2.0, 0.5), 0.5);
        near(turn(0.0, -2.0, 0.5), -0.5);
        near(turn(0.0, 0.3, 0.5), 0.3);
        near(turn(3.0, -3.0, 0.1), 3.1);
        near(turn(-3.0, 3.0, 0.1), -3.1);
        near(turn(3.0, -3.0, 1.0), -3.0);
    }
    /// A step aside ends out of reach of the slow blow, whose reach is 3.6 m, and is as long as a step is at least.
    #[test]
    fn a_step_aside_clears_the_blow() {
        for (d, id) in [(0.5, 1), (2.0, 2), (3.5, 3), (4.1, 4)] {
            let q = away([10.0, 10.0], [10.0 + d, 10.0], id, 2.4);
            assert!(
                len([q[0] - 10.0, q[1] - 10.0]) > 4.4 && len([q[0] - 10.0 - d, q[1] - 10.0]) >= 2.4 - 1e-4,
                "{d}: {q:?}"
            );
            assert_eq!(q[1] > 10.0, id % 2 == 0, "each keeps their side");
        }
    }
    #[test]
    fn a_wall_of_them_keeps_level() {
        let mut rows: Vec<f32> =
            [(0.0, -6.0), (2.0, 0.0), (4.0, 0.0)].iter().flat_map(|&(x, z)| raider(x, z, WALL)).collect();
        rows.extend(raider(0.0, 3.0, 0.0));
        let m = march(&rows); // all of them look towards -z
        assert!(m[0] < MARCH && m[1] > MARCH && m[1] == m[2], "the one ahead waits: {m:?}");
        assert_eq!(m[3], 1.0, "others walk as they like");
    }
}
