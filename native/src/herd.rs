//! The beasts of the field: where they come, graze, lie and flee, and how a tame one keeps to its person. The host walks all of them in steps of
//! 0.2 s and packs those a player can see. Names, taming and what each is good for stand in scripts/sim/parts/beasts.gd, the numbers in `Data.HERD`
//! and `Data.BEASTS`. `NativeHerdView` shows what was told of them: scripts/client/features/beasts.gd.
use crate::dice::Dice;
use crate::factory::NativeFactory;
use crate::land::NativeLand;
use crate::terrain::NativeTerrain;
use crate::track::{head, turn, NativeBeat};
use godot::prelude::*;
use rustc_hash::FxHashSet;
use std::collections::VecDeque;
use std::f32::consts::TAU;

type P2 = [f32; 2];
const LAMB: usize = 0;
const DOVE: usize = 4;
const RAVEN: usize = 5;
const LION: usize = 7; // places in `Data.BEASTS`
const SMALL: std::ops::RangeInclusive<usize> = 2..=RAVEN; // fox, hare and the birds: nobody sees them among flowers
const STAND: u8 = 0;
const GRAZE: u8 = 1;
const WALK: u8 = 2;
const RUN: u8 = 3;
const LIE: u8 = 4;
const FLY: u8 = 5;
const TURN: f32 = TAU / 9.0;
const EDGE: f32 = 930.0;
const CIRCLE: f32 = 4.0;
const ALOFT: f32 = 6.0; // metres: how a bird waits over a place
const WAY: f32 = 90.0; // seconds after which one that has not come to somebody by then gives it up
const MOST: usize = 119; // rows in one packet of 1200 bytes

/// What the beasts ask of the world.
pub trait Ground {
    fn height(&self, p: P2) -> f32;
    fn rock(&self, p: P2) -> bool;
    fn life(&self, p: P2) -> f32;
    /// Height of open water.
    fn level(&self) -> f32;
    /// It is frozen there: what stands on it stands on the water, not in it.
    fn ice(&self, _p: P2) -> bool {
        false
    }
    /// The height of the water that is in the way there.
    fn sea(&self, p: P2) -> f32 {
        if self.ice(p) {
            -999.0
        } else {
            self.level()
        }
    }
    /// The nearest machine within r metres: how far, and its middle.
    fn machine(&self, p: P2, r: f32) -> Option<(f32, P2)>;
    /// Something stands there that nobody walks over.
    fn built(&self, p: P2) -> bool;
    /// A bed of flowers, higher than the small ones.
    fn flowers(&self, p: P2) -> bool;
    /// Golden track: anybody walks over it, and nobody stops there.
    fn track(&self, p: P2) -> bool;
    /// The wall of a room between two places less than a tile apart.
    fn wall(&self, a: P2, b: P2) -> bool;
}
fn off(a: P2, b: P2) -> f32 {
    (b[0] - a[0]).hypot(b[1] - a[1])
}
fn unit(v: P2) -> P2 {
    let l = v[0].hypot(v[1]);
    if l > 1e-4 {
        [v[0] / l, v[1] / l]
    } else {
        [0.0, 1.0]
    }
}
fn way(a: P2, b: P2) -> P2 {
    unit([b[0] - a[0], b[1] - a[1]])
}
fn on(a: P2, w: P2, by: f32) -> P2 {
    [a[0] + w[0] * by, a[1] + w[1] * by]
}
fn turned(w: P2, a: f32) -> P2 {
    let (s, c) = a.sin_cos();
    [w[0] * c - w[1] * s, w[0] * s + w[1] * c]
}
/// The nearest free place on this side of every wall, or `p` where there is none within 12 m.
fn out(g: &impl Ground, p: P2) -> P2 {
    for k in 1..=24 {
        for i in 0..16 {
            let w = turned([1.0, 0.0], i as f32 * TAU / 16.0);
            let q = on(p, w, k as f32 * 0.5);
            if !g.built(q) && (0..k).all(|j| !g.wall(on(p, w, j as f32 * 0.5), on(p, w, (j + 1) as f32 * 0.5))) {
                return q;
            }
        }
    }
    p
}
fn tile(p: P2) -> (i32, i32) {
    ((p[0] * 0.5).floor() as i32, (p[1] * 0.5).floor() as i32)
}
/// Metres up for a metre along.
fn slope(g: &impl Ground, p: P2) -> f32 {
    (g.height([p[0] + 1.0, p[1]]) - g.height([p[0] - 1.0, p[1]]))
        .hypot(g.height([p[0], p[1] + 1.0]) - g.height([p[0], p[1] - 1.0]))
        * 0.5
}
fn between(d: &mut Dice, a: f32, b: f32) -> f32 {
    a + (b - a) * d.roll()
}

#[derive(Clone, Default)]
struct Beast {
    id: u16,
    kind: usize,
    group: u32,
    p: P2,
    yaw: f32,
    up: f32,
    gait: u8,
    owner: i64,
    goal: Option<P2>,
    left: f32,
    veer: f32,
    bare: f32, // left: seconds of what it does now. veer: the side it goes round things by, while it does
    bed: Option<P2>,
    errand: Option<(P2, f32)>,
    back: bool,
    best: f32,
    stuck: f32, // back: on the way home from an errand. best: how near it has come
}
impl Beast {
    fn bird(&self) -> bool {
        self.kind == DOVE || self.kind == RAVEN
    }
    fn high(&self) -> f32 {
        3.0 + (self.id as f32 * 0.618).fract() * 6.0
    }
    fn lift(&mut self, to: f32, dt: f32) {
        self.up += (to - self.up).clamp(-4.0 * dt, 5.0 * dt);
    }
    fn face(&mut self, w: P2, dt: f32) {
        let to = (-w[0]).atan2(-w[1]);
        let d = (to - self.yaw + TAU * 1.5).rem_euclid(TAU) - TAU * 0.5;
        self.yaw += d.clamp(-9.0 * dt, 9.0 * dt);
    }
    /// It stays where it is, and what it wanted is forgotten.
    fn wait(&mut self, dt: f32) {
        self.goal = None;
        self.veer = 0.0;
        self.left = self.left.max(1.0);
        self.lift(0.0, dt);
        if self.up > 0.1 {
            self.gait = FLY;
        } else {
            self.up = 0.0;
            if matches!(self.gait, WALK | RUN | FLY) {
                self.gait = STAND;
            }
        }
    }
    /// How it moves at this pace, or `still` when it does not.
    fn gait_at(&mut self, pace: f32, still: u8) {
        self.gait = if self.up > 0.1 {
            FLY
        } else if pace > 3.0 {
            RUN
        } else if pace > 0.05 {
            WALK
        } else {
            still
        };
    }
    /// One step. Where it may not end it turns by 40 degrees, up to 8 times, and keeps to the side it began with. False: it stands.
    fn go(&mut self, w: P2, by: f32, dt: f32, may: impl Fn(P2, P2) -> bool) -> bool {
        let side = if self.veer < 0.0 { -1.0 } else { 1.0 };
        let firm = self.veer != 0.0;
        for k in 0..9 {
            let n = if firm {
                if k < 5 {
                    k as f32
                } else {
                    4.0 - k as f32
                }
            } else {
                ((k + 1) / 2) as f32 * if k % 2 == 1 { 1.0 } else { -1.0 }
            } * side;
            let to = turned(w, n * TURN);
            let q = on(self.p, to, by);
            if !may(self.p, q) {
                continue;
            }
            self.veer = if n != 0.0 {
                n.signum()
            } else if self.veer > 0.0 {
                (self.veer - dt * 1.5).max(0.0)
            } else {
                (self.veer + dt * 1.5).min(0.0)
            };
            self.p = q;
            self.face(to, dt);
            return true;
        }
        false
    }
}
#[derive(Clone, Default)]
struct Group {
    id: u32,
    mid: P2,
    next: f32,
    flee: f32,
    from: P2,
}
struct Person {
    peer: i64,
    p: P2,
    foot: bool,
    meet: bool,
    way: P2,
    moved: f32,
} // meet: could be met by the first beast, see `Herd::first`
#[derive(Clone, Copy)]
struct Sort {
    few: usize,
    many: usize,
    run: f32,
}

/// Where they may be: far from machines, rooms, water and withered land, and at first out of sight.
struct Field {
    folk: Vec<Person>,
    fear: Vec<[f32; 3]>, // fear: what frightens here and now, as [x, z, reach]
    shut: FxHashSet<(i32, i32)>,
    rows: Vec<i32>,
    n: Nums,
}
/// `Data.HERD`, where each is explained, in the order of `Data.herd_nums()`.
#[derive(Clone, Copy)]
struct Nums {
    most: usize,
    alive: f32,
    shy: f32,
    first: P2,
    gone: f32,
    quiet: f32,
    flight: f32,
    stroll: f32,
    haste: f32,
    foot: f32,
    bare: f32,
    bare_time: f32,
    lost: f32,
    stuck: f32,
    sits: P2,
    dusk: f32,
    dawn: f32,
    steep: f32,
    first_comes: f32,
    again: f32,
    meets: f32,
    lets: f32,
}
const NUMS: usize = 24;
impl Field {
    fn room_near(&self, p: P2, r: f32) -> bool {
        if self.shut.is_empty() {
            return false;
        }
        let (t, n) = (tile(p), (r * 0.5).ceil() as i32);
        (-n..=n).any(|j| (-n..=n).any(|i| self.shut.contains(&(t.0 + i, t.1 + j))))
    }
    /// Good enough for a group to live at.
    fn homely(&self, g: &impl Ground, p: P2) -> bool {
        if p[0].abs() > EDGE
            || p[1].abs() > EDGE
            || g.life(p) <= self.n.alive
            || g.rock(p)
            || g.height(p) <= g.level() + 0.4
        {
            return false;
        }
        slope(g, p) < 0.5 && g.machine(p, self.n.shy).is_none() && !self.room_near(p, self.n.shy)
    }
    /// Good enough to come to: nobody sees it happen.
    fn fresh(&self, g: &impl Ground, p: P2) -> bool {
        self.alone(p, self.n.first[0]) && self.homely(g, p)
    }
    /// How wrong a place is for a wild one, 0: not at all.
    fn ill(&self, g: &impl Ground, p: P2) -> f32 {
        let mut v = g.machine(p, self.n.shy).map_or(0.0, |(d, _)| 2.0 - d / self.n.shy);
        if !self.shut.is_empty() && self.shut.contains(&tile(p)) {
            v += 1.0;
        }
        let deep = g.sea(p) + 0.1 - g.height(p);
        if deep > 0.0 {
            v += 1.0 + deep;
        }
        let l = g.life(p);
        if l < self.n.foot {
            v += 1.0 + self.n.foot - l;
        }
        let out = p[0].abs().max(p[1].abs()) - EDGE;
        if out > 0.0 {
            v += 1.0 + out;
        }
        v + (slope(g, p) - self.n.steep).max(0.0)
    }
    /// Whoever stands in a wrong place already, because somebody built beside it or the land withered, may only get out.
    fn may(&self, g: &impl Ground, a: P2, b: P2) -> bool {
        let v = self.ill(g, b);
        if v > 0.0 {
            return v < self.ill(g, a) - 1e-4;
        }
        (g.height(b) - g.height(a)).abs() <= self.n.steep * off(a, b).max(0.5) || self.ill(g, a) > 0.0
        // a step is long enough to reach over an edge
    }
    /// Somebody there can be come to: under the sky, not among machines nor in water.
    /// Where one that comes to somebody at p can stand beside them without a fright.
    fn calm(&self, p: P2) -> bool {
        self.fear.iter().all(|q| off(p, [q[0], q[1]]) > q[2] - self.n.meets + 1.0)
    }
    /// A step that does not lead into what frightens, or leads out of it.
    fn clear(&self, a: P2, b: P2) -> bool {
        self.fear.iter().all(|q| {
            let c = [q[0], q[1]];
            off(b, c) > q[2] + 0.5 || off(b, c) > off(a, c)
        })
    }
    fn open(&self, g: &impl Ground, p: P2) -> bool {
        self.calm(p)
            && !self.room_near(p, 6.0)
            && g.machine(p, 6.0).is_none()
            && g.height(p) > g.sea(p) + 0.1
            && g.life(p) >= self.n.foot
            && slope(g, p) <= self.n.steep
            && !g.rock(p)
    }
    /// As `may`, but machines are none of its fears.
    fn passes(&self, g: &impl Ground, a: P2, b: P2) -> bool {
        self.clear(a, b)
            && !self.shut.contains(&tile(b))
            && g.height(b) > (g.sea(b) + 0.1).min(g.height(a))
            && slope(g, b) <= self.n.steep.max(slope(g, a))
            && (g.height(b) - g.height(a)).abs() <= self.n.steep * off(a, b).max(0.5)
    }
    fn alone(&self, p: P2, r: f32) -> bool {
        self.folk.iter().all(|f| off(f.p, p) >= r)
    }
    fn meet(&mut self, folk: &[f32]) {
        let had = std::mem::take(&mut self.folk);
        for c in folk.as_chunks::<4>().0 {
            let (peer, p) = (c[0] as i64, [c[1], c[2]]);
            let was = had.iter().find(|f| f.peer == peer);
            let moved = was.map_or(0.0, |f| off(f.p, p));
            self.folk.push(Person {
                peer,
                p,
                foot: c[3] > 0.5,
                meet: c[3] > 1.5,
                moved,
                way: was.map_or([0.0, 1.0], |f| if moved > 0.15 { way(f.p, p) } else { f.way }),
            });
        }
    }
    /// A free place behind somebody, on their side of every wall.
    fn beside(&self, g: &impl Ground, f: &Person) -> P2 {
        for by in [8.0f32, 6.0, 4.0, 2.0] {
            for k in 0..9 {
                let w = turned(f.way, TAU * 0.5 + TURN * ((k + 1) / 2) as f32 * if k % 2 == 1 { 1.0 } else { -1.0 });
                let q = on(f.p, w, by);
                if g.built(q) {
                    continue;
                }
                if (0..by as i32).all(|i| !g.wall(on(f.p, w, i as f32), on(f.p, w, i as f32 + 1.0))) {
                    return q;
                }
            }
        }
        f.p
    }
}

/// The wild one that has set out to somebody to be named. there: it has come to them. t: for how long it has been on its way.
#[derive(Clone, Copy)]
struct Guest {
    id: u16,
    peer: i64,
    there: bool,
    t: f32,
}

pub struct Herd {
    field: Field,
    dice: Dice,
    all: Vec<Beast>,
    groups: Vec<Group>,
    fears: Vec<[f32; 3]>,
    next: u16,
    next_group: u32,
    time: f64,
    due: f32,
    sorts: Vec<Sort>,
    alarm: bool,
    hold: Vec<i32>,
    cars: Vec<f32>,
    guest: Option<Guest>,
    till: f32,
} // till: seconds until the next guest may set out. hold: those somebody kneels beside with manna. cars: chariots that run, [x, z, metres a second in x and in z] for each car
impl Herd {
    /// nums: see `Nums`, then for every kind the smallest and the largest group and its pace.
    pub fn new(seed: u32, nums: &[f32]) -> Self {
        let n = |i: usize| nums.get(i).copied().unwrap_or(0.0);
        let mut dice = Dice::new(seed.wrapping_mul(0x9e37_79b9) ^ 0x5bd1_e994);
        for _ in 0..8 {
            dice.roll();
        }
        let sorts = nums
            .get(NUMS..)
            .unwrap_or(&[])
            .as_chunks::<3>()
            .0
            .iter()
            .map(|c| Sort { few: c[0] as usize, many: c[1] as usize, run: c[2] })
            .collect();
        let n = Nums {
            most: n(0) as usize,
            alive: n(1),
            shy: n(2),
            first: [n(3), n(4)],
            gone: n(5),
            quiet: n(6),
            flight: n(7),
            stroll: n(8),
            haste: n(9),
            foot: n(10),
            bare: n(11),
            bare_time: n(12),
            lost: n(13),
            stuck: n(14),
            sits: [n(15), n(16)],
            dusk: n(17),
            dawn: n(18),
            steep: n(19),
            first_comes: n(20),
            again: n(21),
            meets: n(22),
            lets: n(23),
        };
        let first = n.first_comes;
        let field = Field { folk: vec![], fear: vec![], shut: FxHashSet::default(), rows: vec![], n };
        Self {
            field,
            dice,
            all: vec![],
            groups: vec![],
            fears: vec![],
            next: 1,
            next_group: 1,
            time: 0.0,
            due: 0.0,
            sorts,
            alarm: false,
            hold: vec![],
            cars: vec![],
            guest: None,
            till: first,
        }
    }
    pub fn count(&self) -> usize {
        self.all.iter().filter(|b| b.owner == 0).count()
    }
    fn of(&mut self, id: i64) -> Option<&mut Beast> {
        self.all.iter_mut().find(|b| b.id as i64 == id)
    }
    fn new_group(&mut self, mid: P2) -> u32 {
        let id = self.next_group;
        self.next_group += 1;
        let next = between(&mut self.dice, 20.0, 60.0);
        self.groups.push(Group { id, mid, next, ..Default::default() });
        id
    }
    /// A group with its first beast at `at` and the others 2 to 5 m apart, where `fits` lets them. The number of the first, 0: there is no such kind.
    fn put(&mut self, kind: usize, at: P2, n: usize, fits: impl Fn(&Field, P2) -> bool) -> u16 {
        if kind >= self.sorts.len() || n == 0 {
            return 0;
        }
        let group = self.new_group(at);
        let mut had: Vec<P2> = vec![];
        let mut first = 0;
        for k in 0..n {
            let mut spot = if k == 0 { Some(at) } else { None };
            for _ in 0..12 {
                if spot.is_some() {
                    break;
                }
                let o = had[self.dice.roll_to(had.len())];
                let q = on(o, turned([1.0, 0.0], self.dice.roll() * TAU), between(&mut self.dice, 2.0, 5.0));
                if had.iter().all(|h| off(*h, q) >= 2.0) && fits(&self.field, q) {
                    spot = Some(q);
                }
            }
            let Some(p) = spot else { continue };
            while self.next == 0 || self.all.iter().any(|b| b.id == self.next) {
                self.next = self.next.wrapping_add(1);
            }
            let id = self.next;
            self.next = self.next.wrapping_add(1);
            if first == 0 {
                first = id;
            }
            had.push(p);
            let b = Beast {
                id,
                kind,
                group,
                p,
                yaw: self.dice.roll() * TAU,
                gait: GRAZE,
                left: between(&mut self.dice, 1.0, 20.0),
                ..Default::default()
            };
            self.all.push(b);
        }
        first
    }
    /// 0 lets it go: it is a group of its own then.
    fn tame(&mut self, id: i64, peer: i64) {
        let Some(p) = self.of(id).map(|b| b.p) else { return };
        let group = if peer == 0 { self.new_group(p) } else { 0 };
        if let Some(b) = self.of(id) {
            *b = Beast {
                id: b.id,
                kind: b.kind,
                p,
                yaw: b.yaw,
                up: b.up,
                gait: STAND,
                left: 2.0,
                owner: peer,
                group,
                best: f32::MAX,
                ..Default::default()
            };
        }
    }

    // ---- one step
    pub fn step(&mut self, g: &impl Ground, dt: f32, clock: f32, shut: &[i32], folk: &[f32], scares: &[f32]) {
        self.time += dt as f64;
        self.field.meet(folk);
        if shut != self.field.rows {
            self.field.rows = shut.to_vec();
            self.field.shut = shut.as_chunks::<2>().0.iter().map(|c| (c[0], c[1])).collect();
        }
        self.leave();
        self.field.fear.clear();
        self.field.fear.extend(scares.as_chunks::<3>().0.iter().filter(|c| c[2] > 0.0).map(|c| [c[0], c[1], c[2]]));
        self.fears.extend(scares.as_chunks::<3>().0.iter().map(|c| [c[0], c[1], c[2]]));
        self.fright(g);
        let night = !self.alarm && (clock > self.field.n.dusk || clock < self.field.n.dawn);
        self.wander(g, dt, night);
        self.first(g, dt, night);
        let mut all = std::mem::take(&mut self.all);
        let lambs: Vec<P2> =
            if night { all.iter().filter(|b| b.owner == 0 && b.kind == LAMB).map(|b| b.p).collect() } else { vec![] };
        for i in 0..all.len() {
            let mut b = all[i].clone();
            if self.aside(g, dt, &mut b) {
            } else if self.guest.is_some_and(|o| o.id == b.id) {
                self.visit(g, dt, &mut b);
            } else if b.owner != 0 {
                self.follow(g, dt, &mut b);
            } else {
                b.bare = if g.life(b.p) < self.field.n.bare { b.bare + dt } else { 0.0 };
                let k = self.groups.iter().position(|o| o.id == b.group);
                match k {
                    Some(k) if self.groups[k].flee > 0.0 => self.flee(g, dt, &mut b, k),
                    _ if self.hold.contains(&(b.id as i32)) => b.wait(dt),
                    Some(k) if !night => self.live(g, dt, &mut b, k, &all),
                    _ => self.sleep(g, dt, &mut b, &lambs),
                }
            }
            all[i] = b;
        }
        self.all = all;
        self.due += dt;
        if self.due >= 1.0 {
            self.due -= 1.0;
            if self.count() < self.field.n.most {
                self.come(g);
            }
        }
    }
    /// Out of the way of a chariot that comes, to the nearer side. It throws people, and never a beast.
    fn aside(&self, g: &impl Ground, dt: f32, b: &mut Beast) -> bool {
        if b.up > 2.5 {
            return false;
        }
        let to = self.cars.as_chunks::<4>().0.iter().find_map(|c| {
            let v = c[2].hypot(c[3]);
            let d = unit([c[2], c[3]]);
            let r = [b.p[0] - c[0], b.p[1] - c[1]];
            let (along, side) = (r[0] * d[0] + r[1] * d[1], r[1] * d[0] - r[0] * d[1]);
            if v < 0.5 || along < -2.0 || along > v * 1.5 + 3.0 || side.abs() > 2.6 {
                return None;
            }
            let s = if side.abs() < 0.2 && b.id.is_multiple_of(2) || side < -0.2 { -1.0 } else { 1.0 };
            Some([-d[1] * s, d[0] * s])
        });
        let Some(to) = to else { return false };
        let pace = self.sorts[b.kind].run.max(5.0);
        b.goal = None;
        b.veer = 0.0;
        b.left = b.left.max(1.0);
        let gone = b.go(to, pace * dt, dt, |a, q| !g.wall(a, q) && (!g.built(q) || g.built(a)));
        b.gait_at(if gone { pace } else { 0.0 }, STAND);
        true
    }
    fn leave(&mut self) {
        let field = &self.field;
        let n = field.n;
        self.all.retain(|b| {
            b.owner != 0 || !field.alone(b.p, n.gone) && !(b.bare >= n.bare_time && field.alone(b.p, n.lost))
        });
        let all = &self.all;
        self.groups.retain(|o| all.iter().any(|b| b.group == o.id));
    }
    /// One group at the most, of the kind there are fewest of, so that all eight are met.
    fn come(&mut self, g: &impl Ground) {
        if self.field.folk.is_empty() || self.sorts.is_empty() {
            return;
        }
        for _ in 0..12 {
            let f = self.field.folk[self.dice.roll_to(self.field.folk.len())].p;
            let c = on(
                f,
                turned([1.0, 0.0], self.dice.roll() * TAU),
                between(&mut self.dice, self.field.n.first[0], self.field.n.first[1]),
            );
            if !self.field.fresh(g, c) {
                continue;
            }
            let mut n = vec![0; self.sorts.len()];
            for b in self.all.iter().filter(|b| b.owner == 0) {
                n[b.kind] += 1;
            }
            let least = n.iter().copied().min().unwrap_or(0);
            let few: Vec<usize> = (0..n.len()).filter(|&k| n[k] == least).collect();
            let kind = few[self.dice.roll_to(few.len())];
            let s = self.sorts[kind];
            let small = SMALL.contains(&kind);
            if small && g.flowers(c) {
                continue;
            }
            let n = (s.few + self.dice.roll_to(s.many - s.few + 1)).min(self.field.n.most - self.count());
            self.put(kind, c, n, |f, q| f.fresh(g, q) && !(small && g.flowers(q)));
            return;
        }
    }
    /// "and brought them unto Adam to see what he would call them" (Genesis 2:19). While no kind has a name one wild beast at a time, never the lion,
    /// comes to somebody who could give it one. It is given up when they go away, when something scares it or when it finds no way, and some time later another sets out.
    fn first(&mut self, g: &impl Ground, dt: f32, night: bool) {
        let n = self.field.n;
        if let Some(o) = &mut self.guest {
            o.t += dt;
            let o = *o;
            let at = self
                .all
                .iter()
                .find(|b| b.id == o.id && b.owner == 0)
                .filter(|b| !self.groups.iter().any(|q| q.id == b.group && q.flee > 0.0))
                .map(|b| b.p);
            let stays = !night
                && at.is_some_and(|p| {
                    self.field.folk.iter().any(|f| {
                        f.peer == o.peer
                            && f.meet
                            && off(f.p, p) < if o.there { n.lets } else { n.gone }
                            && (o.there || self.field.calm(f.p))
                    })
                })
                && (o.there || o.t < WAY);
            if !stays {
                self.guest = None;
                self.till = n.again;
            }
            return;
        }
        if self.till > 0.0 {
            self.till -= dt;
        }
        if self.till > 0.0 || night {
            return;
        }
        let open: Vec<(i64, P2)> =
            self.field.folk.iter().filter(|f| f.meet && self.field.open(g, f.p)).map(|f| (f.peer, f.p)).collect();
        if open.is_empty() {
            return;
        }
        let (peer, to) = open[self.dice.roll_to(open.len())];
        let mut l: Vec<(f32, u16)> = self
            .all
            .iter()
            .filter(|b| {
                b.owner == 0
                    && b.kind != LION
                    && off(b.p, to) < n.first[1]
                    && self.groups.iter().any(|o| o.id == b.group && o.flee <= 0.0)
            })
            .map(|b| (off(b.p, to), b.id))
            .collect();
        if l.is_empty() {
            return;
        }
        l.sort_by(|a, b| a.0.total_cmp(&b.0));
        l.truncate(6);
        let id = l[self.dice.roll_to(l.len())].1;
        let group = self.new_group(to);
        if let Some(b) = self.of(id as i64) {
            b.group = group;
            b.goal = None;
            b.veer = 0.0;
        }
        self.guest = Some(Guest { id, peer, there: false, t: 0.0 }); // one of the nearest, for the very nearest may find no way each time
    }
    /// Up to them, slower the nearer it is, and then it stands and looks at them.
    fn visit(&mut self, g: &impl Ground, dt: f32, b: &mut Beast) {
        let Some(o) = &mut self.guest else { return };
        let Some(f) = self.field.folk.iter().find(|f| f.peer == o.peer) else { return };
        let n = self.field.n;
        let d = off(b.p, f.p);
        b.left = 4.0;
        if d > if o.there { n.meets + 2.0 } else { n.meets } {
            let fly = b.bird() && (d > 14.0 || b.up > 0.0 && d > 9.0);
            let run = self.sorts[b.kind].run;
            let pace = if fly { run * 0.7 } else { ((d - n.meets) * 0.35).clamp(n.stroll, run * 0.6) };
            if b.bird() {
                b.lift(if fly { b.high() } else { 0.0 }, dt);
            }
            let (field, by) = (&self.field, (pace * dt).min(d - n.meets + 0.05));
            if b.go(way(b.p, f.p), by, dt, |a, q| !g.wall(a, q) && (!g.built(q) || g.built(a)) && field.passes(g, a, q))
            {
                b.gait_at(pace, STAND);
                return;
            }
        } else {
            o.there = true;
        }
        b.wait(dt);
        if b.up == 0.0 {
            b.gait = STAND;
        }
        if d > 0.5 {
            b.face(way(b.p, f.p), dt * 0.4);
        }
    }
    /// Whoever hears of a scare runs with the whole group, away from it, and that is where it lives then.
    fn fright(&mut self, g: &impl Ground) {
        // calm: only somebody who stands there. near: or runs, or a machine, which is nothing to one that wants a name
        let mut l: Vec<([f32; 3], bool, bool)> = std::mem::take(&mut self.fears)
            .into_iter()
            .map(|q| ([q[0], q[1], q[2].abs()], false, q[2] < 0.0))
            .collect();
        l.extend(self.field.folk.iter().filter(|f| f.foot).map(|f| ([f.p[0], f.p[1], self.field.n.quiet], true, true)));
        let guest = self.guest.map_or(0, |o| o.id);
        for b in self.all.iter().filter(|b| b.owner == 0 && b.id != guest) {
            if let Some((d, m)) = g.machine(b.p, self.field.n.shy) {
                l.push(([m[0], m[1], off(b.p, m).max(d) + 0.1], false, true));
            }
        }
        for ([x, z, r], calm, near) in l {
            let hit: Vec<u32> = self
                .all
                .iter()
                .filter(|b| {
                    b.owner == 0
                        && off(b.p, [x, z]) < r
                        && !(near && b.id == guest)
                        && !(calm && self.hold.contains(&(b.id as i32)))
                })
                .map(|b| b.group)
                .collect();
            for o in self.groups.iter_mut().filter(|o| hit.contains(&o.id)) {
                o.from = [x, z];
                if o.flee <= 0.0 {
                    let w = way(o.from, o.mid);
                    if let Some(q) = [40.0, 30.0, 20.0, 10.0]
                        .iter()
                        .flat_map(|&by| [0.0, 1.0, -1.0, 2.0, -2.0].map(|k: f32| on(o.mid, turned(w, k * TURN), by)))
                        .find(|&q| self.field.homely(g, q))
                    {
                        o.mid = q;
                    }
                }
                o.flee = self.field.n.flight;
            }
        }
    }
    fn wander(&mut self, g: &impl Ground, dt: f32, night: bool) {
        for o in &mut self.groups {
            if o.flee > 0.0 {
                o.flee -= dt;
                continue;
            }
            if night {
                continue;
            }
            o.next -= dt;
            if o.next > 0.0 {
                continue;
            }
            o.next = between(&mut self.dice, 20.0, 60.0);
            let small = self.all.iter().any(|b| b.group == o.id && SMALL.contains(&b.kind));
            for _ in 0..8 {
                let q = on(o.mid, turned([1.0, 0.0], self.dice.roll() * TAU), between(&mut self.dice, 10.0, 25.0));
                if self.field.homely(g, q) && !(small && g.flowers(q)) {
                    o.mid = q;
                    break;
                }
            }
        }
    }
    fn flee(&mut self, g: &impl Ground, dt: f32, b: &mut Beast, k: usize) {
        let o = &self.groups[k];
        let (own, all) = (way(o.from, b.p), way(o.from, o.mid));
        let w = unit([own[0] * 2.0 + all[0], own[1] * 2.0 + all[1]]);
        let run = self.sorts[b.kind].run;
        b.goal = None;
        b.left = 1.0 + (b.id % 3) as f32;
        if b.bird() {
            b.lift(b.high(), dt);
        }
        let gone = b.go(w, run * dt, dt, |a, q| self.field.may(g, a, q));
        b.gait_at(if gone { run } else { 0.0 }, STAND);
    }
    /// They lie where the night finds them. A lion goes to the lambs first, if there are any.
    fn sleep(&mut self, g: &impl Ground, dt: f32, b: &mut Beast, lambs: &[P2]) {
        b.goal = None;
        if b.up > 0.0 {
            b.lift(0.0, dt);
            if b.up > 0.1 {
                b.gait = FLY;
                return;
            }
            b.up = 0.0;
        }
        if b.gait != LIE {
            b.stuck += dt;
        } // how long it has been looking for its place
        if b.kind == LION && b.stuck < 60.0 {
            let near =
                lambs.iter().map(|&q| (off(b.p, q), q)).filter(|q| q.0 < 80.0).min_by(|a, b| a.0.total_cmp(&b.0));
            if let Some((d, q)) = near {
                if d > if b.gait == LIE { 3.4 } else { 2.6 } {
                    let to =
                        on(q, turned(way(q, b.p), if d < 12.0 { (b.id % 3) as f32 * 0.5 - 0.5 } else { 0.0 }), 2.0);
                    if b.go(way(b.p, to), (2.4 * dt).min(off(b.p, to)), dt, |a, q| self.field.may(g, a, q)) {
                        b.gait = WALK;
                        return;
                    }
                }
            }
        }
        if b.gait != LIE {
            b.gait = LIE;
            b.stuck = 0.0;
            b.left = between(&mut self.dice, 0.0, 12.0);
        }
    }
    /// Grazes, looks up, walks to another place near the middle of its group. Birds hop, and fly when it is far.
    fn live(&mut self, g: &impl Ground, dt: f32, b: &mut Beast, k: usize, all: &[Beast]) {
        b.left = if self.alarm && b.gait == LIE { 0.0 } else { b.left - dt };
        b.stuck = 0.0;
        if let Some(to) = b.goal {
            let d = off(b.p, to);
            let fly = b.bird() && (d > 8.0 || b.up > 0.0 && d > 1.0);
            let pace = if fly { self.sorts[b.kind].run * 0.7 } else { self.field.n.stroll };
            if b.bird() {
                b.lift(if fly { b.high().min(d * 0.6) } else { 0.0 }, dt);
            }
            if d > 0.3 && b.left > 0.0 && b.go(way(b.p, to), (pace * dt).min(d), dt, |a, q| self.field.may(g, a, q)) {
                b.gait_at(pace, STAND);
                return;
            }
            b.goal = None;
            b.veer = 0.0;
            b.left = between(&mut self.dice, 6.0, 20.0);
            b.gait = GRAZE;
        }
        if b.up > 0.0 {
            b.lift(0.0, dt);
            if b.up > 0.1 {
                b.gait = FLY;
                return;
            }
            b.up = 0.0;
        }
        if matches!(b.gait, WALK | RUN | FLY) {
            b.gait = STAND;
        }
        if b.left > 0.0 {
            return;
        }
        if b.gait != STAND {
            b.gait = STAND;
            b.left = between(&mut self.dice, 1.0, 3.0);
            return;
        }
        let mid = self.groups[k].mid;
        b.gait = GRAZE;
        b.left = between(&mut self.dice, 6.0, 20.0);
        for _ in 0..8 {
            let q = on(mid, turned([1.0, 0.0], self.dice.roll() * TAU), 6.0 * self.dice.roll().sqrt());
            if self.field.ill(g, q) > 0.0
                || !self.field.alone(q, 3.0)
                || SMALL.contains(&b.kind) && g.flowers(q)
                || g.track(q)
                || all.iter().any(|o| o.id != b.id && off(o.goal.unwrap_or(o.p), q) < 1.5)
            {
                continue;
            }
            b.goal = Some(q);
            b.left = off(b.p, q) / self.field.n.stroll * 1.5 + 3.0;
            return;
        }
    }

    // ---- a tame one
    fn follow(&self, g: &impl Ground, dt: f32, b: &mut Beast) {
        let f = self.field.folk.iter().find(|f| f.peer == b.owner && f.foot);
        let (n, run) = (self.field.n, self.sorts[b.kind].run);
        let abed = b.bed.is_some_and(|q| off(b.p, q) < 0.5);
        if b.up < 2.5 && !abed && g.built(b.p) {
            b.p = out(g, b.p);
            b.up = 0.0;
        } // somebody built on top of it
        if f.is_none() && b.owner > 0 {
            b.errand = None;
        } // and nobody waits for what it was sent for. Below 0: the ark has called it, it belongs to nobody
        if let Some((to, stay)) = b.errand {
            let d = off(b.p, to);
            let pace = if b.owner < 0 { WALKS_IN } else { run.max(10.0) };
            if stay > 0.0 && d > if b.bird() { CIRCLE + 0.5 } else { 1.0 } && !b.back {
                if b.bird() {
                    b.lift(ALOFT, dt);
                }
                if !self.toward(g, dt, b, to, pace, to, 0.0) {
                    return;
                }
            }
            b.back = true;
            b.errand = if stay > dt { Some((to, stay - dt)) } else { None };
            b.best = f32::MAX;
            b.stuck = 0.0;
            if b.bird() {
                let w = turned(way(to, b.p), pace * 0.5 * dt / CIRCLE);
                let q = on(to, w, CIRCLE);
                b.lift(ALOFT, dt);
                b.face(way(b.p, q), dt);
                b.p = q;
                b.gait_at(pace, STAND);
            } else {
                b.gait = GRAZE;
            }
            return;
        }
        if let Some(to) = b.bed {
            let d = off(b.p, to);
            if d < 0.5 {
                b.lift(0.0, dt);
                b.stuck = 0.0;
                b.gait_at(0.0, LIE);
                return;
            }
            b.back = false;
            let pace = (d * 2.0).clamp(1.5, run);
            b.lift(if b.bird() && d > 8.0 { ALOFT } else { 0.0 }, dt);
            if self.toward(g, dt, b, to, pace, to, 0.0) {
                b.p = to;
            }
            return;
        }
        let Some(f) = f else {
            b.lift(0.0, dt);
            b.best = f32::MAX;
            b.stuck = 0.0;
            b.gait_at(0.0, if self.alarm { STAND } else { LIE });
            return;
        };
        let d = off(b.p, f.p);
        if d < 8.0 {
            b.back = false;
        }
        if d > if b.back { n.lost * 4.0 } else { n.lost } {
            b.p = self.field.beside(g, f);
            b.up = 0.0;
            b.back = false;
            b.best = f32::MAX;
            b.stuck = 0.0;
            b.gait = STAND;
            return;
        }
        let sits = b.gait == STAND || b.gait == LIE;
        if d <= n.sits[sits as usize] {
            b.lift(0.0, dt);
            b.best = f32::MAX;
            b.stuck = 0.0;
            b.veer = 0.0;
            b.gait_at(0.0, STAND);
            return;
        }
        let side = turned(f.way, if b.id.is_multiple_of(2) { TAU * 0.25 } else { -TAU * 0.25 });
        let to = on(on(f.p, f.way, -2.0), side, 1.5);
        let to = if g.wall(f.p, to) || g.built(to) { f.p } else { to };
        let pace = (off(b.p, to) * 2.2).clamp(1.5, n.haste);
        if b.bird() {
            b.lift(if d > 8.0 || b.up > 0.0 && d > 5.0 { (d * 0.4).clamp(3.0, ALOFT) } else { 0.0 }, dt);
        }
        if self.toward(g, dt, b, to, pace, f.p, f.moved) {
            b.p = self.field.beside(g, f);
            b.up = 0.0;
        }
    }
    /// Towards `to`, round what is built. True: it has got no nearer to `mark` for some time. moved: how far that went away by itself.
    fn toward(&self, g: &impl Ground, dt: f32, b: &mut Beast, to: P2, pace: f32, mark: P2, moved: f32) -> bool {
        let n = (pace * dt / 0.8).ceil().max(1.0);
        let by = pace * dt / n;
        let aloft = b.up > 2.5;
        let mut gone = 0.0;
        for _ in 0..n as i32 {
            let d = off(b.p, to);
            if d < 0.05 {
                break;
            }
            if b.go(way(b.p, to), by.min(d), dt / n, |a, q| !g.wall(a, q) && (aloft || !g.built(q) || g.built(a))) {
                gone += by.min(d);
            }
        }
        b.gait_at(gone / dt, STAND);
        if aloft && g.built(b.p) {
            b.up = b.up.max(4.0);
        }
        let d = off(b.p, mark);
        b.best += moved;
        if d < b.best - 0.5 {
            b.best = d;
            b.stuck = 0.0;
        } else {
            b.stuck += dt;
        }
        if b.stuck < self.field.n.stuck {
            return false;
        }
        b.best = f32::MAX;
        b.stuck = 0.0;
        b.veer = 0.0;
        true
    }

    // ---- told to the players
    pub fn rows(&self, eye: P2, reach: f32) -> Vec<u8> {
        let mut l: Vec<(f32, &Beast)> = self.all.iter().map(|b| (off(b.p, eye), b)).filter(|q| q.0 <= reach).collect();
        if l.is_empty() {
            return vec![];
        }
        if l.len() > MOST {
            l.sort_by(|a, b| a.0.total_cmp(&b.0));
            l.truncate(MOST);
        }
        let mut r = Vec::with_capacity(4 + l.len() * ROW);
        r.extend(((self.time * 1000.0).round() as u64 as u32).to_le_bytes());
        for (_, b) in l {
            r.extend(row(b));
        }
        r
    }
}
pub const ROW: usize = 10;
/// id u16, kind and in the highest bit whether it is tame, x and z u16 in 1/32 m from the corner of the world, yaw 256 to a turn, gait, height over the ground in 0.1 m.
fn row(b: &Beast) -> [u8; ROW] {
    let at = |v: f32| (((v + 1024.0) * 32.0).round().clamp(0.0, 65535.0) as u16).to_le_bytes();
    let (i, x, z) = (b.id.to_le_bytes(), at(b.p[0]), at(b.p[1]));
    [
        i[0],
        i[1],
        b.kind as u8 | if b.owner != 0 { 128 } else { 0 },
        x[0],
        x[1],
        z[0],
        z[1],
        (b.yaw / TAU * 256.0).round().rem_euclid(256.0) as u8,
        b.gait,
        (b.up * 10.0).round().clamp(0.0, 255.0) as u8,
    ]
}

struct World<'a> {
    t: &'a NativeTerrain,
    l: &'a NativeLand,
    f: &'a NativeFactory,
}
impl Ground for World<'_> {
    fn height(&self, p: P2) -> f32 {
        self.t.height(p[0], p[1])
    }
    fn rock(&self, p: P2) -> bool {
        self.t.is_rock(p[0], p[1])
    }
    fn life(&self, p: P2) -> f32 {
        self.l.life_at(p[0], p[1])
    }
    fn level(&self) -> f32 {
        self.l.level
    }
    fn ice(&self, p: P2) -> bool {
        self.t.frozen(p[0], p[1])
    }
    fn machine(&self, p: P2, r: f32) -> Option<(f32, P2)> {
        self.f.machine_near(p[0], p[1], r)
    }
    fn built(&self, p: P2) -> bool {
        self.f.blocks_at(p[0], p[1])
    }
    fn flowers(&self, p: P2) -> bool {
        crate::garden::bed(p[0], p[1])
    }
    fn track(&self, p: P2) -> bool {
        self.f.track_at(p[0], p[1])
    }
    fn wall(&self, a: P2, b: P2) -> bool {
        self.f.wall_between(a, b, self.t.height(b[0], b[1])).is_some()
    }
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeHerd {
    herd: Option<Herd>,
    terrain: Option<Gd<NativeTerrain>>,
    land: Option<Gd<NativeLand>>,
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeHerd {
    /// nums: `Data.herd_nums()`.
    #[func]
    fn setup(&mut self, terrain: Gd<NativeTerrain>, land: Gd<NativeLand>, seed: i64, nums: PackedFloat32Array) {
        self.herd = Some(Herd::new(seed as u32, nums.as_slice()));
        self.terrain = Some(terrain);
        self.land = Some(land);
    }
    /// clock: share of the day. shut: tiles x, y of all rooms. folk: [peer, x, z, on foot 0 or 1, or 2: no kind has a name and a beast may come to be given one] for
    /// everybody. scares: [x, z, reach], reach below zero: only somebody who runs.
    #[func]
    fn step(
        &mut self,
        dt: f32,
        clock: f32,
        fac: Gd<NativeFactory>,
        shut: PackedInt32Array,
        folk: PackedFloat32Array,
        scares: PackedFloat32Array,
    ) {
        let (Some(h), Some(t), Some(l)) = (&mut self.herd, &self.terrain, &self.land) else { return };
        h.step(
            &World { t: &t.bind(), l: &l.bind(), f: &fac.bind() },
            dt,
            clock,
            shut.as_slice(),
            folk.as_slice(),
            scares.as_slice(),
        );
    }
    /// The number of the first, the others follow. 0: no such kind.
    #[func]
    fn spawn(&mut self, kind: i64, at: Vector2, n: i64) -> i64 {
        self.herd
            .as_mut()
            .map_or(0, |h| h.put(kind.max(0) as usize, [at.x, at.y], n.clamp(0, 64) as usize, |_, _| true) as i64)
    }
    /// While it is on nobody lies down, neither wild nor tame.
    #[func]
    fn alarm(&mut self, on: bool) {
        if let Some(h) = &mut self.herd {
            h.alarm = on;
        }
    }
    /// The numbers of those that wait until this is said again: somebody kneels beside them. A scare still drives them off.
    #[func]
    fn hold(&mut self, ids: PackedInt32Array) {
        if let Some(h) = &mut self.herd {
            h.hold = ids.to_vec();
        }
    }
    /// Chariots that run on the ground until this is said again, see `Herd::cars`.
    #[func]
    fn cars(&mut self, l: PackedFloat32Array) {
        if let Some(h) = &mut self.herd {
            h.cars = l.to_vec();
        }
    }
    /// Whether a bed of flowers is there, where the small ones do not go to graze.
    #[func]
    fn flowers(at: Vector2) -> bool {
        crate::garden::bed(at.x, at.y)
    }
    /// Peer 0 sets it free. A peer goes through a float in `folk`, so it is rounded here as well.
    #[func]
    fn tame(&mut self, id: i64, peer: i64) {
        if let Some(h) = &mut self.herd {
            h.tame(id, peer as f32 as i64);
        }
    }
    #[func]
    fn remove(&mut self, id: i64) {
        if let Some(h) = &mut self.herd {
            h.all.retain(|b| b.id as i64 != id);
        }
    }
    /// A tame one goes there, stays so many seconds and comes back. It gets up from its bed for that, and forgets it when its person is not on foot.
    #[func]
    fn errand(&mut self, id: i64, at: Vector2, stay: f32) {
        if let Some(b) = self.herd.as_mut().and_then(|h| h.of(id)).filter(|b| b.owner != 0) {
            b.errand = Some(([at.x, at.y], stay.max(0.2)));
            b.back = false;
            b.best = f32::MAX;
            b.stuck = 0.0;
        }
    }
    /// Where a tame one lies until told otherwise. `Vector2.INF`: nowhere.
    #[func]
    fn bed(&mut self, id: i64, at: Vector2) {
        if let Some(b) = self.herd.as_mut().and_then(|h| h.of(id)).filter(|b| b.owner != 0) {
            b.bed = at.is_finite().then_some([at.x, at.y]);
            b.best = f32::MAX;
            b.stuck = 0.0;
        }
    }
    #[func]
    fn scare(&mut self, at: Vector2, reach: f32) {
        if let Some(h) = &mut self.herd {
            h.fears.push([at.x, at.y, reach]);
        }
    }
    /// Their numbers, the nearest first.
    #[func]
    fn near(&self, at: Vector2, reach: f32) -> PackedInt32Array {
        let Some(h) = &self.herd else { return PackedInt32Array::new() };
        let mut l: Vec<(f32, u16)> =
            h.all.iter().map(|b| (off(b.p, [at.x, at.y]), b.id)).filter(|q| q.0 <= reach).collect();
        l.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.cmp(&b.1)));
        PackedInt32Array::from(l.into_iter().map(|q| q.1 as i32).collect::<Vec<_>>())
    }
    /// [kind, x, z, yaw, gait, peer or 0], empty for a number nobody has.
    #[func]
    fn row(&self, id: i64) -> PackedFloat32Array {
        self.herd
            .as_ref()
            .and_then(|h| h.all.iter().find(|b| b.id as i64 == id))
            .map_or(PackedFloat32Array::new(), |b| {
                PackedFloat32Array::from(vec![b.kind as f32, b.p[0], b.p[1], b.yaw, b.gait as f32, b.owner as f32])
            })
    }
    /// Wild ones.
    #[func]
    fn count(&self) -> i64 {
        self.herd.as_ref().map_or(0, |h| h.count() as i64)
    }
    /// What somebody at `eye` is told, see `row`: the milliseconds since `setup` as u32, then 10 bytes for each. Empty when there is none.
    #[func]
    fn rows(&self, eye: Vector2, reach: f32) -> PackedByteArray {
        self.herd.as_ref().map_or(PackedByteArray::new(), |h| PackedByteArray::from(h.rows([eye.x, eye.y], reach)))
    }
}

// ---------------------------------------------------------------- what a player sees of them
/// Length of the legs of each kind, half the distance between front and hind legs, half that between left and right, as in tools/blender/eden.py. Metres.
const BUILD: [[f32; 3]; 8] = [
    [0.27, 0.17, 0.09],
    [0.72, 0.36, 0.12],
    [0.22, 0.17, 0.06],
    [0.13, 0.10, 0.05],
    [0.07, 0.04, 0.03],
    [0.10, 0.05, 0.04],
    [0.62, 0.36, 0.13],
    [0.46, 0.38, 0.14],
];
const BEHIND: f64 = 0.25;
const POSE: f32 = 0.35; // seconds: how late they are shown, how long a change of pose takes
const WALKS_IN: f32 = 3.0; // m/s of those the ark has called
const FORGET: f64 = 1.0;
const SILENT: f64 = 2.0; // seconds after which nobody believes in one that is not told of any more, and in all of them when nothing is told
const LEAP: f32 = 7.0; // metres in one step: it was set down there
/// The same between two rows that lie so many seconds apart.
fn leap(h: f64) -> f32 {
    LEAP.max(4.0 + 15.0 * h as f32)
}
/// Seconds for which one goes on by itself when the next row is so late. It slows down, for nobody knows where it went.
fn further(over: f64) -> f64 {
    if over < 0.4 {
        over
    } else {
        0.4 + 0.3 * (1.0 - (-(over - 0.4) / 0.3).exp())
    }
}
const SWING: f32 = 0.55; // a leg at its farthest, the shader has the same
const ROOM: usize = 40; // of one kind, as many as there are places in its MultiMesh
fn s(a: f32, b: f32, x: f32) -> f32 {
    let k = ((x - a) / (b - a)).clamp(0.0, 1.0);
    k * k * (3.0 - 2.0 * k)
}
/// Share of a step for which a foot stands on the ground. The shader has the same.
fn stands(stride: f32) -> f32 {
    0.62 - 0.40 * s(0.6, 1.0, stride)
}

struct Told {
    t: f64,
    p: P2,
    yaw: f64,
    up: f32,
    gait: u8,
}
/// One as it is shown. graze, lie and fly run from 0 to 1 at one pace and are eased when they are drawn. shape: neck, lying or flying and the
/// moment of the step, as they were last drawn.
#[derive(Default)]
struct Shown {
    id: u16,
    kind: usize,
    tame: bool,
    way: VecDeque<Told>,
    heard: f64,
    at: Vector3,
    yaw: f64,
    up: Vector3,
    step: f64,
    stride: f32,
    neck: f32,
    lie: f32,
    fly: f32,
    shape: [f32; 3],
    old: bool,
    now: bool,
    err: P2,
    bent: f64,
} // err, bent: how far it is shown from where it is by now, because its rows came late. It catches up at 24 m/s at the most
impl Shown {
    /// Where the way leads at t, how it stands there, and whether that is known by now.
    fn place(&self, t: f64) -> (P2, f64, f32, u8) {
        let w = &self.way;
        let n = w.len() - 1;
        let one = |r: &Told| (r.p, r.yaw, r.up, r.gait);
        if n == 0 || t <= w[0].t {
            return one(&w[0]);
        }
        let slope = |i: usize| {
            let (mut a, mut b) = (i.saturating_sub(1), (i + 1).min(n));
            if off(w[a].p, w[i].p) > leap(w[i].t - w[a].t) {
                a = i;
            }
            if off(w[b].p, w[i].p) > leap(w[b].t - w[i].t) {
                b = i;
            }
            let h = (w[b].t - w[a].t).max(0.001) as f32;
            [(w[b].p[0] - w[a].p[0]) / h, (w[b].p[1] - w[a].p[1]) / h]
        };
        if t >= w[n].t {
            let over = further(t - w[n].t) as f32;
            let v = slope(n);
            return ([w[n].p[0] + v[0] * over, w[n].p[1] + v[1] * over], w[n].yaw, w[n].up, w[n].gait);
        }
        let mut i = n - 1;
        while w[i].t > t {
            i -= 1;
        }
        let (a, b) = (&w[i], &w[i + 1]);
        if off(a.p, b.p) > leap(b.t - a.t) {
            return one(a);
        }
        let h = (b.t - a.t) as f32;
        let k = ((t - a.t) / (b.t - a.t)) as f32;
        let (k2, k3) = (k * k, k * k * k);
        let (u, v) = (slope(i), slope(i + 1));
        let at = |j: usize| {
            a.p[j] * (2.0 * k3 - 3.0 * k2 + 1.0)
                + u[j] * h * (k3 - 2.0 * k2 + k)
                + b.p[j] * (3.0 * k2 - 2.0 * k3)
                + v[j] * h * (k3 - k2)
        };
        (
            [at(0), at(1)],
            a.yaw + (b.yaw - a.yaw) * k as f64,
            a.up + (b.up - a.up) * k,
            if k < 0.5 { a.gait } else { b.gait },
        )
    }
    fn go(&mut self, t: f64, dt: f32, land: &NativeTerrain, level: f32, hold: bool) {
        let (p, yaw, high, gait) = self.place(t);
        let e = self.err[0].hypot(self.err[1]);
        let left = (-dt * 3.0).exp().max(1.0 - 24.0 * dt / e.max(0.01));
        self.err = [self.err[0] * left, self.err[1] * left];
        self.bent *= left as f64;
        let (p, yaw) = ([p[0] + self.err[0], p[1] + self.err[1]], yaw + self.bent);
        let [leg, long, wide] = BUILD[self.kind];
        let was = [self.at.x, self.at.z];
        let far = off(was, p);
        let jump = self.old || far > LEAP * 0.5;
        self.old = false;
        self.yaw = yaw;
        // the ground under its four feet. A bird in the air lies level, and whoever crosses water swims
        let f = [-(yaw.sin() as f32), -(yaw.cos() as f32)];
        let r = [-f[1], f[0]];
        let g = |a: f32, b: f32| land.height(p[0] + f[0] * a + r[0] * b, p[1] + f[1] * a + r[1] * b);
        let (h0, h1, h2, h3) = (g(long, 0.0), g(-long, 0.0), g(0.0, wide), g(0.0, -wide));
        let low = level - leg * 1.1;
        let swims = (h0 + h1) * 0.5 < low;
        let calm = if high > 0.3 || swims { 0.0 } else { 1.0 };
        let (dl, dw) =
            (((h0 - h1) / (2.0 * long)).clamp(-0.8, 0.8) * calm, ((h2 - h3) / (2.0 * wide)).clamp(-0.5, 0.5) * calm);
        let up = Vector3::new(-f[0] * dl - r[0] * dw, 1.0, -f[1] * dl - r[1] * dw).normalized();
        self.up = if jump { up } else { self.up.lerp(up, 1.0 - (-dt * 12.0).exp()).normalized() };
        self.at = Vector3::new(p[0], ((h0 + h1) * 0.5).max(low) + high, p[1]);
        // legs go by the way covered
        let pace = if jump { 0.0 } else { far / dt.max(0.001) };
        let air = gait == FLY && high > 0.05;
        let want = if pace < 0.05 || air { 0.0 } else { (0.3 + 0.7 * pace / (9.8 * leg).sqrt()).min(1.0) };
        self.stride += (want - self.stride) * (1.0 - (-dt * 9.0).exp());
        let turns = if air {
            5.5 / (1.0 + 3.0 * leg) * dt
        } else if jump || self.stride < 0.05 {
            0.0
        } else {
            (far * stands(self.stride) / (2.0 * leg * (SWING * self.stride).tan())).min(4.5 * dt)
        };
        self.step = (self.step + turns as f64).fract();
        let ease = |v: &mut f32, to: f32| {
            *v = if jump { to } else { *v + (to - *v).clamp(-dt / POSE, dt / POSE) };
            s(0.0, 1.0, *v)
        };
        let (n, l, w) = (
            ease(&mut self.neck, if gait == GRAZE { 1.0 } else { 0.0 }),
            ease(&mut self.lie, if gait == LIE { 1.0 } else { 0.0 }),
            ease(&mut self.fly, if air { 1.0 } else { 0.0 }),
        );
        if !hold || jump {
            self.shape = [n, if w > 0.0 { 1.0 + w } else { l }, (self.step * 64.0).floor() as f32];
        }
    }
    /// Three rows of its place, then the custom data: see case 32 in shaders/surf.gdshaderinc. The first number is the step as it was drawn, 0 to 63, and after the point as it is.
    fn write(&self, r: &mut Vec<f32>) {
        let f = Vector3::new(-(self.yaw.sin() as f32), 0.0, -(self.yaw.cos() as f32));
        let x = f.cross(self.up).normalized();
        let z = x.cross(self.up);
        for i in 0..3 {
            r.extend([
                [x.x, x.y, x.z][i],
                [self.up.x, self.up.y, self.up.z][i],
                [z.x, z.y, z.z][i],
                [self.at.x, self.at.y, self.at.z][i],
            ]);
        }
        r.extend([self.shape[2] + self.step.min(0.999) as f32, self.stride, self.shape[0], self.shape[1]]);
    }
}

/// The beasts near one player, played back a quarter of a second behind what the host has told. See `swift` in scripts/net.gd.
#[derive(GodotClass)]
#[class(base=RefCounted)]
pub struct NativeHerdView {
    all: Vec<Shown>,
    beat: Gd<NativeBeat>,
    last: u32,
    time: f64,
    now: f64,
    word: f64,
    drawn: f64,
    /// Height of open water, on which they swim.
    #[var]
    level: f32,
    /// Pictures a second that poses are drawn in. 0: all.
    #[var]
    twos: f32,
    base: Base<RefCounted>,
}
#[godot_api]
impl IRefCounted for NativeHerdView {
    fn init(base: Base<RefCounted>) -> Self {
        let mut beat = NativeBeat::new_gd();
        {
            let mut b = beat.bind_mut();
            b.least = BEHIND;
            b.lag = BEHIND;
        }
        Self { all: vec![], beat, last: 0, time: -1.0, now: 0.0, word: 0.0, drawn: 0.0, level: -1e9, twos: 12.0, base }
    }
}
#[godot_api]
impl NativeHerdView {
    /// What `NativeHerd.rows` packed. The host's clock turns over after 50 days, so only differences count.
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
        let t = self.beat.bind().t;
        for r in b[4..].as_chunks::<ROW>().0 {
            let (id, kind, u) = (u16::from_le_bytes([r[0], r[1]]), (r[2] & 127) as usize, |i: usize| {
                u16::from_le_bytes([r[i], r[i + 1]]) as f32 / 32.0 - 1024.0
            });
            if kind >= BUILD.len() {
                continue;
            }
            let i = self.all.iter().position(|q| q.id == id).unwrap_or_else(|| {
                let k = self.all.partition_point(|q| q.id < id);
                self.all.insert(k, Shown { id, old: true, ..Default::default() });
                k
            });
            let q = &mut self.all[i];
            if q.kind != kind {
                q.way.clear();
                q.old = true;
            }
            q.kind = kind;
            q.tame = r[2] > 127;
            q.heard = self.now;
            let yaw = r[7] as f64 / 256.0 * std::f64::consts::TAU;
            let yaw = q.way.back().map_or(yaw, |l| l.yaw + turn(l.yaw, yaw));
            let late = q.way.back().filter(|l| q.now && !q.old && t > l.t).map(|l| (l.t, l.p));
            let was = if late.is_some() { q.place(t) } else { Default::default() };
            q.way.push_back(Told { t: self.time, p: [u(3), u(5)], yaw, up: r[9] as f32 * 0.1, gait: r[8].min(FLY) });
            if q.way.len() > 8 {
                q.way.pop_front();
            }
            if let Some((then, from)) = late {
                let to = q.way[q.way.len() - 1].p;
                if off(from, to) > leap(self.time - then) {
                    q.err = [0.0; 2];
                    q.bent = 0.0;
                } else {
                    let is = q.place(t);
                    q.err = [q.err[0] + was.0[0] - is.0[0], q.err[1] + was.0[1] - is.0[1]];
                    q.bent += was.1 - is.1;
                }
            }
        }
    }
    /// Asked once for every picture of the world. -> a bit for each kind that has something to draw.
    #[func]
    fn step(&mut self, dt: f32, terrain: Gd<NativeTerrain>) -> i64 {
        self.now += dt as f64;
        let now = self.now;
        let word = self.word;
        self.all.retain(|q| now - q.heard < if q.heard == word { SILENT } else { FORGET });
        self.beat.bind_mut().step(dt as f64);
        let t = self.beat.bind().t;
        self.drawn += dt as f64;
        let hold = self.twos > 0.0 && self.drawn < 1.0 / self.twos as f64;
        if !hold {
            self.drawn = if self.twos > 0.0 { self.drawn % (1.0 / self.twos as f64) } else { 0.0 };
        }
        let land = terrain.bind();
        let mut bits = 0;
        for q in &mut self.all {
            q.now = t >= q.way[0].t;
            if q.now {
                q.go(t, dt, &land, self.level, hold);
                bits |= 1 << q.kind;
            }
        }
        bits
    }
    /// How many of a kind there are to draw, and 16 numbers for each. Room for `ROOM`, so that the MultiMesh stays as it is.
    #[func]
    fn count(&self, kind: i64) -> i64 {
        self.all.iter().filter(|q| q.now && q.kind as i64 == kind).count().min(ROOM) as i64
    }
    #[func]
    fn buffer(&self, kind: i64) -> PackedFloat32Array {
        let mut r = Vec::with_capacity(ROOM * 16);
        for q in self.all.iter().filter(|q| q.now && q.kind as i64 == kind).take(ROOM) {
            q.write(&mut r);
        }
        r.resize(ROOM * 16, 0.0);
        PackedFloat32Array::from(r)
    }
    /// Where those of a kind stand that are drawn within so many metres. For the rays, which know no poses.
    #[func]
    fn bodies(&self, kind: i64, from: Vector3, reach: f32) -> Array<Transform3D> {
        let mut r = Vec::new();
        for q in self.all.iter().filter(|q| q.now && q.kind as i64 == kind && q.at.distance_to(from) < reach).take(ROOM)
        {
            q.write(&mut r);
        }
        // the tracer has them standing. One that lies is let down as far as `beast` in surf.gdshaderinc lets its trunk down, or it would lie in the shadow of itself
        r.as_chunks::<16>()
            .0
            .iter()
            .map(|v| {
                Transform3D::new(
                    Basis::from_rows(
                        Vector3::new(v[0], v[1], v[2]),
                        Vector3::new(v[4], v[5], v[6]),
                        Vector3::new(v[8], v[9], v[10]),
                    ),
                    Vector3::new(
                        v[3],
                        v[7] - if v[15] <= 1.0 { v[15].max(0.0) * 0.96 * BUILD[kind as usize][0] } else { 0.0 },
                        v[11],
                    ),
                )
            })
            .collect()
    }
    #[constant]
    const ROOM: i64 = ROOM as i64;
    /// [number, kind, x, y, z, whether it is somebody's] for each.
    #[func]
    fn seen(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(
            self.all
                .iter()
                .filter(|q| q.now)
                .flat_map(|q| [q.id as f32, q.kind as f32, q.at.x, q.at.y, q.at.z, q.tame as i32 as f32])
                .collect::<Vec<_>>(),
        )
    }
    #[func]
    fn runs(&self, id: i64) -> bool {
        self.all.iter().any(|q| q.id as i64 == id && q.way.back().is_some_and(|l| l.gait == RUN))
    }
    /// Length of its legs, for whoever aims at the middle of one.
    #[func]
    fn tall(kind: i64) -> f32 {
        BUILD.get(kind.max(0) as usize).map_or(0.5, |b| b[0])
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::factory::Blocks;
    /// cliff: the land rises by two metres a metre from x = 30 to 40.
    struct Flat {
        blocks: Blocks,
        cliff: bool,
    }
    impl Ground for Flat {
        fn height(&self, p: P2) -> f32 {
            2.0 + (p[0] * 0.03).sin() + if self.cliff { (p[0] - 30.0).clamp(0.0, 10.0) * 2.0 } else { 0.0 }
        }
        fn rock(&self, _: P2) -> bool {
            false
        }
        fn life(&self, _: P2) -> f32 {
            1.0
        }
        fn level(&self) -> f32 {
            0.0
        }
        fn machine(&self, p: P2, r: f32) -> Option<(f32, P2)> {
            self.blocks.near(p[0], p[1], r)
        }
        fn built(&self, p: P2) -> bool {
            self.blocks.near(p[0], p[1], 0.01).is_some()
        }
        fn flowers(&self, p: P2) -> bool {
            p[1].abs() < 20.0
        }
        fn track(&self, _: P2) -> bool {
            false
        }
        fn wall(&self, _: P2, _: P2) -> bool {
            false
        }
    }
    const NUMS: [f32; 48] = [
        28.0, 0.6, 12.0, 90.0, 190.0, 260.0, 2.0, 5.0, 1.2, 12.5, 0.45, 0.5, 60.0, 60.0, 3.0, 3.0, 3.8, 0.8, 0.24, 1.0,
        60.0, 90.0, 4.0, 14.0, 3.0, 5.0, 7.0, 2.0, 4.0, 11.0, 1.0, 2.0, 9.0, 2.0, 4.0, 10.0, 3.0, 5.0, 11.0, 1.0, 3.0,
        11.0, 1.0, 3.0, 7.0, 1.0, 2.0, 9.0,
    ];
    #[test]
    fn row_fits() {
        for x in [-1023.9f32, -0.01, 0.0, 517.33, 1023.9] {
            let b =
                Beast { id: 65535, kind: 7, p: [x, -x], yaw: 7.0, up: 9.0, gait: FLY, owner: 5, ..Default::default() };
            let r = row(&b);
            let at = |i: usize| u16::from_le_bytes([r[i], r[i + 1]]) as f32 / 32.0 - 1024.0;
            assert_eq!(u16::from_le_bytes([r[0], r[1]]), 65535);
            assert_eq!(r[2], 7 | 128);
            assert!((at(3) - x).abs() < 0.02 && (at(5) + x).abs() < 0.02, "{x}: {} {}", at(3), at(5));
            assert!((r[7] as f32 / 256.0 * TAU - (7.0 - TAU)).abs() < 0.02);
            assert_eq!([r[8], r[9]], [FLY, 90]);
        }
        let b = Beast { id: 1, kind: 0, yaw: -0.001, ..Default::default() };
        assert_eq!(row(&b)[..3], [1, 0, 0]);
        assert_eq!(row(&b)[7], 0);
    }
    /// A server runs for weeks. What is told of time stays as fine as on the first day.
    #[test]
    fn time_stays_fine() {
        let g = Flat { blocks: Blocks::default(), cliff: false };
        let mut h = Herd::new(3, &NUMS);
        let id = h.put(0, [5.0, 5.0], 1, |_, _| true);
        h.tame(id as i64, 2);
        h.time = 3.0e6;
        let folk = [2.0, 0.0, 0.0, 1.0];
        let at = |h: &Herd| u32::from_le_bytes(h.rows([0.0, 0.0], 100.0)[..4].try_into().unwrap());
        let a = at(&h);
        for _ in 0..500 {
            h.step(&g, 0.2, 0.5, &[], &folk, &[]);
        }
        assert!(at(&h).abs_diff(a + 100_000) < 5, "{} ms", at(&h) - a);
    }
    /// Chased at a bluff they run along it, not up.
    #[test]
    fn no_way_up() {
        let g = Flat { blocks: Blocks::default(), cliff: true };
        for kind in 0..8 {
            let mut h = Herd::new(3, &NUMS);
            for i in 0..4 {
                h.put(kind, [12.0, i as f32 * 6.0 - 9.0], 1, |_, _| true);
            }
            for b in &mut h.all {
                b.group = h.groups[0].id;
            }
            let first = h.groups[0].id;
            let folk = [2.0, 0.0, 0.0, 1.0];
            let mut near = 0.0f32;
            for i in 0..100 {
                h.step(&g, 0.2, 0.5, &[], &folk, &[0.0, (i % 5) as f32 * 4.0 - 8.0, 60.0]);
                h.all.retain(|b| b.group == first);
                for b in &h.all {
                    assert!(b.p[0] < 32.0, "kind {kind} is at {:?}, step {i}", b.p);
                    near = near.max(b.p[0]);
                }
            }
            assert!(near > 25.0, "kind {kind} came to it: {near}");
            assert!(
                h.all.iter().all(|b| b.p[1].abs() > 20.0),
                "and went round: {:?}",
                h.all.iter().map(|b| b.p).collect::<Vec<_>>()
            );
        }
        // whoever stands in it already gets out
        let mut h = Herd::new(3, &NUMS);
        h.put(1, [36.0, 0.0], 1, |_, _| true);
        for _ in 0..60 {
            h.step(&g, 0.2, 0.5, &[], &[2.0, 0.0, 60.0, 1.0], &[38.0, 0.0, 20.0]);
        }
        assert!(slope(&g, h.all[0].p) <= 1.0, "{:?}", h.all[0].p);
    }
    /// Beside somebody who kneels with manna they wait, on their feet or in the air, until a scare comes or the knee is off the ground.
    #[test]
    fn they_wait() {
        let g = Flat { blocks: Blocks::default(), cliff: false };
        let folk = [2.0, 1.5, 0.0, 1.0];
        for kind in 0..8 {
            let mut h = Herd::new(4, &NUMS);
            let id = h.put(kind, [0.0, 0.0], 1, |_, _| true) as i32;
            let to = Some([0.0, 60.0]);
            h.all[0].goal = to;
            h.all[0].left = 99.0;
            let far = [2.0, 0.0, -30.0, 1.0];
            for _ in 0..5 {
                h.step(&g, 0.2, 0.5, &[], &far, &[]);
            }
            let at = h.all[0].p;
            assert!(at[1] > 0.5, "kind {kind} walks: {at:?}");
            h.hold = vec![id];
            let near = [2.0, at[0] + 1.5, at[1], 1.0];
            for _ in 0..40 {
                h.step(&g, 0.2, 0.5, &[], &near, &[]);
            }
            assert!(
                off(h.all[0].p, at) < 0.01 && h.all[0].up == 0.0 && matches!(h.all[0].gait, STAND | GRAZE),
                "kind {kind} waits: {:?} {}",
                h.all[0].p,
                h.all[0].gait
            );
            h.step(&g, 0.2, 0.5, &[], &near, &[at[0], at[1] - 3.0, 14.0]);
            for _ in 0..10 {
                h.step(&g, 0.2, 0.5, &[], &near, &[]);
            }
            assert!(off(h.all[0].p, at) > 5.0, "but not when somebody comes running");
        }
        let mut h = Herd::new(4, &NUMS);
        h.put(0, [0.0, 0.0], 1, |_, _| true);
        for _ in 0..5 {
            h.step(&g, 0.2, 0.5, &[], &folk, &[]);
        }
        assert!(off(h.all[0].p, [0.0, 0.0]) > 5.0, "nobody kneels: {:?}", h.all[0].p);
    }
    /// A chariot of 12 m/s on its way through beasts of every kind, wild, tame and asleep: none of them is ever under it.
    #[test]
    fn out_of_the_way() {
        let g = Flat { blocks: Blocks::default(), cliff: false };
        for kind in 0..8 {
            for off_ in [0.0, 0.8, -1.4] {
                for tame in [false, true] {
                    let mut h = Herd::new(3, &NUMS);
                    let id = h.put(kind, [0.0, off_], 1, |_, _| true);
                    if tame {
                        h.tame(id as i64, 2);
                    }
                    let folk = [2.0, 0.0, if tame { 1.5 } else { 40.0 }, 1.0];
                    let at = h.all[0].p;
                    let mut near = f32::MAX;
                    for i in 0..60 {
                        let x = -60.0 + i as f32 * 2.4;
                        h.cars = (0..3).flat_map(|k| [x - k as f32 * 4.0, 0.0, 12.0, 0.0]).collect();
                        h.step(&g, 0.2, if i % 2 == 0 && !tame { 0.95 } else { 0.5 }, &[], &folk, &[]);
                        let b = h.all.iter().find(|b| b.id as i64 == id as i64).unwrap();
                        for k in 0..3 {
                            let c = x - k as f32 * 4.0;
                            if (b.p[0] - c).abs() < 2.0 {
                                near = near.min(b.p[1].abs());
                            }
                        }
                    }
                    assert!(near > 1.7, "kind {kind} tame {tame} from {at:?}: {near} m beside it");
                }
            }
        }
    }
    /// While nothing has a name one comes up to somebody, looks at them and is afraid of no step of theirs. One in the world, never a lion, and another after they went away.
    #[test]
    fn the_first_comes() {
        let g = Flat { blocks: Blocks::default(), cliff: false };
        let near = |h: &Herd, p: P2| {
            h.all.iter().filter(|b| off(b.p, p) < 7.0).map(|b| (b.kind, off(b.p, p))).collect::<Vec<_>>()
        };
        for kind in 0..8 {
            let mut h = Herd::new(5, &NUMS);
            h.put(kind, [90.0, 30.0], 2, |_, _| true);
            h.sorts.iter_mut().for_each(|s| {
                s.few = 0;
                s.many = 0;
            });
            h.field.n.most = 0;
            let at = [2.0, 0.0, 0.0, 2.0];
            for _ in 0..290 {
                h.step(&g, 0.2, 0.5, &[], &at, &[]);
                assert!(near(&h, [0.0, 0.0]).is_empty(), "not at once");
            }
            for _ in 0..400 {
                h.step(&g, 0.2, 0.5, &[], &at, &[]);
            }
            let l = near(&h, [0.0, 0.0]);
            if kind == LION {
                assert!(l.is_empty() && h.guest.is_none(), "no lion: {l:?}");
                continue;
            }
            assert!(l.len() == 1 && l[0].1 > 3.0 && l[0].1 < 5.0, "kind {kind} has come: {l:?}");
            let id = h.guest.unwrap().id;
            let b = h.of(id as i64).unwrap().clone();
            let w = way(b.p, [0.0, 0.0]);
            assert!(
                (-b.yaw.sin()) * w[0] + (-b.yaw.cos()) * w[1] > 0.95 && b.gait == STAND && b.up == 0.0,
                "kind {kind} looks at them: {} {}",
                b.yaw,
                b.gait
            );
            // somebody walks round it, runs, and stands a step away
            for i in 0..150 {
                let q = turned([1.4 + (i % 7) as f32 * 0.5, 0.0], i as f32 * 0.3);
                let q = [b.p[0] + q[0], b.p[1] + q[1]];
                h.step(&g, 0.2, 0.5, &[], &[2.0, q[0], q[1], 2.0], &[q[0], q[1], -14.0]);
            }
            let p = h.of(id as i64).unwrap().p;
            assert!(off(p, b.p) < 2.0, "kind {kind} stays: {} m", off(p, b.p));
            // they go away, and later one comes again
            let there = [2.0, p[0] - 40.0, p[1], 2.0];
            for _ in 0..50 {
                h.step(&g, 0.2, 0.5, &[], &there, &[]);
            }
            assert!(h.guest.is_none() && near(&h, [there[1], there[2]]).is_empty(), "kind {kind} stays where it is");
            for _ in 0..800 {
                h.step(&g, 0.2, 0.5, &[], &there, &[]);
            }
            assert_eq!(near(&h, [there[1], there[2]]).len(), 1, "kind {kind} comes again");
            // with a name in the world they are as shy as ever
            let there = [2.0, there[1], there[2], 1.0];
            h.step(&g, 0.2, 0.5, &[], &there, &[]);
            assert!(h.guest.is_none());
            for _ in 0..25 {
                h.step(&g, 0.2, 0.5, &[], &there, &[there[1], there[2], -14.0]);
            }
            assert!(near(&h, [there[1], there[2]]).is_empty(), "kind {kind} is afraid again");
        }
        // three people: one of them. A blow or a serpent drives it off all the same
        let mut h = Herd::new(6, &NUMS);
        let folk = [2.0, 0.0, 0.0, 2.0, 3.0, 60.0, 0.0, 2.0, 4.0, 0.0, 70.0, 1.0];
        let mut came = [0; 3];
        for _ in 0..6000 {
            h.step(&g, 0.2, 0.5, &[], &folk, &[]);
            let l: Vec<usize> = folk.as_chunks::<4>().0.iter().map(|f| near(&h, [f[1], f[2]]).len()).collect();
            assert!(l.iter().sum::<usize>() <= 1, "{l:?}");
            for i in 0..3 {
                came[i] += l[i];
            }
        }
        assert!(came[0] + came[1] > 1000 && came[2] == 0, "{came:?}");
        let o = h.guest.unwrap();
        let p = h.of(o.id as i64).unwrap().p;
        for i in 0..30 {
            h.step(&g, 0.2, 0.5, &[], &folk, if i < 5 { &[0.0, 0.0, 60.0, 60.0, 0.0, 60.0] } else { &[] });
        }
        assert!(h.guest.is_none() && off(h.of(o.id as i64).unwrap().p, p) > 15.0, "it runs from a serpent");
        // beside a parked Behemoth, who frightens within 41 m of his middle: nobody comes to whoever stands in there, but to somebody else, and past him to whoever stands behind him
        for kind in [LAMB, 1, 2, 3, DOVE, RAVEN, 6] {
            let hull = [0.0, 0.0, 41.5];
            let mut h = Herd::new(7, &NUMS);
            h.put(kind, [110.0, 0.0], 2, |_, _| true);
            h.sorts.iter_mut().for_each(|s| {
                s.few = 0;
                s.many = 0;
            });
            h.field.n.most = 0;
            let mut ran = 0;
            for _ in 0..900 {
                h.step(&g, 0.2, 0.5, &[], &[2.0, 15.0, 0.0, 2.0], &hull);
                ran += (h.groups.iter().any(|o| o.flee > 0.0)) as i32;
            }
            assert!(ran == 0 && h.guest.is_none(), "kind {kind} ran from the hull for {ran} steps");
            let (mut there, folk) = (0, [2.0, 15.0, 0.0, 2.0, 3.0, -52.0, 3.0, 2.0]);
            for _ in 0..1000 {
                h.step(&g, 0.2, 0.5, &[], &folk, &hull);
                ran += (h.groups.iter().any(|o| o.flee > 0.0)) as i32;
                there += (near(&h, [-52.0, 3.0]).len() == 1) as i32;
            }
            assert!(ran == 0 && there > 300, "kind {kind} came past the hull for {there} steps, ran for {ran}");
        }
        // nobody among machines, in a room or by night
        let mut g = Flat { blocks: Blocks::default(), cliff: false };
        g.blocks.fill([[4.0, 0.0, 2.0]].into_iter());
        for (shut, clock, at) in
            [(vec![], 0.5, [0.0, 0.0]), (vec![49, 0], 0.5, [100.0, 0.0]), (vec![], 0.9, [200.0, 0.0])]
        {
            let mut h = Herd::new(6, &NUMS);
            for _ in 0..1500 {
                h.step(&g, 0.2, clock, &shut, &[2.0, at[0], at[1], 2.0], &[]);
                assert!(h.guest.is_none(), "{at:?}");
            }
        }
    }
    /// Small ones graze beside the flowers, tall ones anywhere.
    #[test]
    fn out_of_the_flowers() {
        let g = Flat { blocks: Blocks::default(), cliff: false };
        for kind in [2, 3, 4, 5] {
            let mut h = Herd::new(7, &NUMS);
            h.put(kind, [0.0, 24.0], 3, |_, _| true);
            let mut goals = 0;
            for _ in 0..3000 {
                h.step(&g, 0.2, 0.5, &[], &[2.0, 0.0, 120.0, 1.0], &[]);
                h.dice.roll();
                for b in h.all.iter().filter(|b| b.kind == kind) {
                    if let Some(q) = b.goal {
                        goals += 1;
                        assert!(!g.flowers(q), "{q:?}");
                    }
                }
            }
            assert!(goals > 100);
        }
    }
    /// 36 of them, all awake and some chased, in the gaps of a base of 4800 machines.
    #[test]
    fn step_is_quick() {
        let mut g = Flat { blocks: Blocks::default(), cliff: false };
        g.blocks.fill((0..4800).map(|i| {
            let (a, b) = (i % 80, i / 80);
            [a as f32 * 8.0 - 320.0 + if a >= 40 { 90.0 } else { 0.0 }, b as f32 * 8.0 - 240.0, 2.0]
        }));
        let mut h = Herd::new(3, &NUMS);
        let mut folk = vec![];
        for i in 0..8 {
            folk.extend([i as f32 + 2.0, 32.0, i as f32 * 60.0 - 200.0, 1.0]);
        }
        let seven = [0, 1, 2, 3, 4, 5, 7];
        for i in 0..28 {
            h.put(seven[i % 7], [20.0 + (i % 3) as f32 * 12.0, i as f32 * 16.0 - 220.0], 1, |_, _| true);
        }
        for i in 0..8 {
            let id = h.put(6, [32.0, i as f32 * 60.0 - 195.0], 1, |_, _| true);
            h.tame(id as i64, i + 2);
        }
        let shut: Vec<i32> = (0..800).flat_map(|i| [i % 20 + 200, i / 20]).collect();
        let n = 2000;
        let t = std::time::Instant::now();
        for i in 0..n {
            for f in folk.as_chunks_mut::<4>().0 {
                f[2] += 0.8 * if i / 100 % 2 == 0 { 1.0 } else { -1.0 };
            }
            h.step(&g, 0.2, 0.5, &shut, &folk, &[32.0, (i % 400) as f32 - 200.0, 14.0]);
        }
        let ms = t.elapsed().as_secs_f64() * 1000.0 / n as f64;
        println!(
            "a step of {} beasts takes {ms:.4} ms, a packet {} bytes",
            h.all.len(),
            h.rows([32.0, 0.0], 250.0).len()
        );
        assert!(h.all.len() >= 30);
        if !cfg!(debug_assertions) {
            assert!(ms < 0.1, "{ms} ms");
        }
    }
}
