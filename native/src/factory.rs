//! Conveyors, machines and power. Behaviour is specified by tests/rules/belts.gd (belts, logic, chain).
//! Hot state is a flat Vec in downstream-first order, so a full belt moves as one and stays in cache.
use crate::land::{dry, green, NativeLand};
use crate::rooms::Rooms;
use crate::spice::NativeSpice;
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;

const DIRS: [(i32, i32); 4] = [(1, 0), (0, 1), (-1, 0), (0, -1)];
const ROOM_H: f32 = 4.0; // Data.ROOM_H
const NONE: u32 = u32::MAX;
const EVEN: u8 = 4; // no side of a stream comes first
const FLOOR: f32 = 0.12; // however little power there is, nothing stands quite still, or what brings the fuel would never start again
const WHILE: f32 = 100.0; // ticks over which the flow of a stream is told

#[derive(Clone, Copy, PartialEq, Eq)]
#[repr(u8)]
enum Kind {
    Belt,
    Splitter,
    Sorter,
    Tunnel,
    Hoist,
    Hub,
    Crate,
    Port,
    Pad,
    Derrick,
    Miner,
    Crafter,
    Grower,
    Seller,
    Wind,
    Solar,
    Burner,
    Supplied,
    Rail,
    Stop,
    Temple,
    Rod,
    Other,
}
impl Kind {
    fn parse(s: &str) -> Kind {
        use Kind::*;
        match s {
            "belt" => Belt,
            "splitter" => Splitter,
            "sorter" => Sorter,
            "tunnel" => Tunnel,
            "hoist" => Hoist,
            "hub" => Hub,
            "crate" => Crate,
            "port" => Port,
            "pad" => Pad,
            "derrick" => Derrick,
            "miner" => Miner,
            "crafter" => Crafter,
            "grower" => Grower,
            "seller" => Seller,
            "wind" => Wind,
            "solar" => Solar,
            "burner" => Burner,
            "turret" | "harpoon" | "barracks" | "potter" => Supplied,
            "track" => Rail,
            "stop" => Stop,
            "temple" => Temple,
            "rod" => Rod,
            _ => Other,
        }
    }
    fn belt(self) -> bool {
        (self as u8) < 5
    }
    /// Two of them with nothing between that anybody sees: a burrow goes along the ground, a hoist up out of the caverns.
    fn pair(self) -> bool {
        matches!(self, Kind::Tunnel | Kind::Hoist)
    }
    /// Fills its tile and does nothing by itself.
    fn bare(self) -> bool {
        self.belt() || self == Kind::Rail
    }
}

/// A tile of the caverns, see caverns.rs.
fn deep(x: i32) -> bool {
    crate::caverns::below(x as f32 * 2.0)
}
/// A tile of the clouds, see clouds.rs.
fn aloft(x: i32) -> bool {
    crate::clouds::above(x as f32 * 2.0)
}
/// Out of the garden.
fn apart(x: i32) -> bool {
    deep(x) || aloft(x)
}
/// The tile in the garden onto which what goes from tile `at` to tile `next` falls: it is up there and `next` is no cloud. `sky` is empty until the factory knows the clouds, then nothing falls.
fn drop_of(sky: &[bool], at: (i32, i32), next: (i32, i32)) -> Option<(i32, i32)> {
    (aloft(at.0) && !sky.is_empty() && !crate::clouds::tile(next).is_some_and(|k| sky[k]))
        .then_some((next.0 - crate::clouds::ASIDE, next.1))
}

struct Recipe {
    time: f32,
    input: Vec<(u8, i32)>,
    output: Vec<(u8, i32)>,
}

/// 32 bytes: two per cache line.
#[derive(Clone)]
struct Bld {
    prog: f32,
    speed: f32,
    next: u32,
    link: u32,
    from: u32,
    x: i32,
    y: i32,
    kind: Kind,
    item: u8,
    rot: u8,
    filter: u8,
}
#[derive(Default)]
struct Mach {
    slot: u32,
    size: i32,
    power: f32,
    rate: f32,
    cap: i32,
    recipe: i32,
    product: u8,
    burn: u8,
    busy: bool,
    active: bool,
    rr: u32,
    acc: f32,
    timer: f32,
    idle: f32,
    still: f32,
    load: f32,
    inv: Vec<i32>,
    out: Vec<i32>,
    outs: Vec<u32>,
    total: i32,
    prey: f32,
    lure: f32,
    safe: bool,
    group: u8,
    air: f32,
    pace: f32,
    gift: f32,
    luck: f32,
    hinder: f32,
    /// What `gauge` tells. Items of the first output a minute: at this instant, with all the power and nothing in the way, and the running mean of the first over `ticks`. kw: what it gives, or minus what it asks for.
    now: f32,
    best: f32,
    mean: f32,
    ticks: f32,
    kw: f32,
    want: Vec<i32>, // what a temple still takes of each item. Empty for everything else
    raised: bool,
    /// What the year does to it: 1 a field or vineyard, 2 beehives, 3 a burning bush, 0 nothing.
    yearly: u8,
}
impl Mach {
    fn go(&self) -> f32 {
        self.pace * self.hinder
    }
    fn stands(&self) -> bool {
        self.hinder == 0.0
    }
    /// A rod gives its power while the charge of a bolt lasts. Says how much.
    fn discharge(&mut self, dt: f32) -> f32 {
        self.active = self.timer > 0.0;
        self.kw = 0.0;
        if self.active {
            self.timer -= dt;
            self.kw = self.power * self.hinder;
        }
        self.kw
    }
    /// The mean moves towards this instant: exact from the first tick on, later over the last 200.
    fn count(&mut self) {
        self.ticks += 1.0;
        self.mean += (self.now - self.mean) * (1.0 / self.ticks).max(1.0 / 200.0);
    }
    /// One more for the temple, if it still wants any. So nothing that comes by stream is ever too much.
    fn brought(&mut self, item: usize) -> bool {
        let Some(w) = self.want.get_mut(item).filter(|w| **w > 0) else { return false };
        *w -= 1;
        self.inv[item] += 1;
        self.total += 1;
        true
    }
    /// Takes what one piece needs and begins it, if everything is there, `no` of it is forbidden and there is room for more.
    fn begin(&mut self, rc: &Recipe, no: &[bool], dt: f32) -> bool {
        let lacks = rc.input.iter().any(|q| no[q.0 as usize] || self.inv[q.0 as usize] < q.1);
        if lacks {
            self.idle += dt;
        }
        if lacks || rc.output.iter().any(|q| self.out[q.0 as usize] >= (q.1 * 2).max(4).max(self.cap)) {
            self.active = false;
            self.acc = 0.0;
            return false;
        }
        for q in &rc.input {
            self.inv[q.0 as usize] -= q.1;
        }
        self.busy = true;
        true
    }
}
/// What a sorter sends straight on: these goods, a bit for each, or all but these.
#[derive(Clone, Copy, Default)]
struct Pick {
    these: u128,
    but: bool,
}
impl Pick {
    fn takes(self, item: u8) -> bool {
        (self.these >> item & 1 == 1) != self.but
    }
}
/// What went over a conveyor of late. at: when the last one left, gap: ticks between it and the one before, came: when the one that lies there now got on.
/// rate: goods a tick, below zero while there was but one. full: for what part of the time something lay there.
#[derive(Clone, Copy)]
struct Meter {
    rate: f32,
    full: f32,
    gap: f32,
    at: u32,
    came: u32,
    item: u8,
}
impl Default for Meter {
    fn default() -> Self {
        Meter { rate: -1.0, full: 0.0, gap: 0.0, at: 0, came: 0, item: 0 }
    }
}
impl Meter {
    /// Each stretch between two goods counts for as long as it was, so an even flow reads the same at every moment.
    fn mix(&self, gap: f32, busy: f32) -> (f32, f32) {
        let k = (-gap / WHILE).exp();
        (self.rate * k + (1.0 - k) / gap, self.full * k + (1.0 - k) * (busy / gap).min(1.0))
    }
    fn pass(&mut self, now: u32, item: u8) {
        let gap = (now - self.at) as f32;
        let busy = (now - self.came) as f32;
        if self.item == 0 || gap > 3.0 * WHILE {
            *self = Meter { at: now, item, ..Default::default() };
            return;
        }
        (self.rate, self.full) = if self.rate < 0.0 {
            (1.0 / gap.max(1.0), (busy / gap.max(1.0)).min(1.0))
        } else {
            self.mix(gap.max(1.0), busy)
        };
        self.gap = gap;
        self.at = now;
        self.item = item;
    }
    /// Goods a tick and how full, as of now. here: something lies there.
    fn read(&self, now: u32, here: bool) -> (f32, f32) {
        let gap = (now - self.at) as f32;
        let busy = if here { (now - self.came) as f32 } else { 0.0 };
        if self.item == 0 || gap > 3.0 * WHILE {
            return (0.0, here as i32 as f32);
        }
        if self.rate < 0.0 {
            return (1.0 / gap.max(WHILE), if here { 1.0 } else { 0.0 });
        }
        if gap > self.gap {
            self.mix(gap, busy)
        } else {
            (self.rate, self.full)
        }
    }
}
/// Machines by place, for whoever keeps away from them: those that touch a square of 16 m. [x, z of the middle, half a side].
#[derive(Default)]
pub struct Blocks {
    cells: FxHashMap<(i32, i32), Vec<[f32; 3]>>,
}
impl Blocks {
    pub fn fill(&mut self, all: impl Iterator<Item = [f32; 3]>) {
        self.cells.clear();
        for m in all {
            let c = |v: f32| (v / 16.0).floor() as i32;
            for j in c(m[1] - m[2])..=c(m[1] + m[2]) {
                for i in c(m[0] - m[2])..=c(m[0] + m[2]) {
                    self.cells.entry((i, j)).or_default().push(m);
                }
            }
        }
    }
    /// The nearest within r metres of its side: how far that is, and its middle.
    pub fn near(&self, x: f32, z: f32, r: f32) -> Option<(f32, [f32; 2])> {
        let c = |v: f32| (v / 16.0).floor() as i32;
        let mut best = None;
        let mut bd = r;
        for j in c(z - r)..=c(z + r) {
            for i in c(x - r)..=c(x + r) {
                for m in self.cells.get(&(i, j)).into_iter().flatten() {
                    let d = gap(m, x, z);
                    if d < bd {
                        bd = d;
                        best = Some((d, [m[0], m[1]]));
                    }
                }
            }
        }
        best
    }
}
fn gap(m: &[f32; 3], x: f32, z: f32) -> f32 {
    ((x - m[0]).abs() - m[2]).max(0.0).hypot(((z - m[1]).abs() - m[2]).max(0.0))
}
/// Where a wall stands, for whoever wants to get past it. level: the floor it stands on.
struct Wall {
    id: i64,
    level: f32,
    x: f32,
    z: f32,
}

/// Which way something faces. It comes out of saves and from other machines, and there are only four.
fn quarter(rot: i64) -> u8 {
    rot.rem_euclid(4) as u8
}
#[derive(GodotClass)]
#[class(base=RefCounted, init)]
#[cfg_attr(test, derive(Default))]
pub struct NativeFactory {
    b: Vec<Bld>,
    id_of: Vec<i64>,
    entry: Vec<bool>,
    rrs: Vec<u8>,
    slot_of: FxHashMap<i64, u32>,
    mach_of: Vec<u32>,
    free: Vec<u32>,
    live: Vec<bool>,
    slow: Vec<f32>,
    first: Vec<u8>,
    pick: Vec<Pick>,
    meter: Vec<Meter>,
    now: u32,
    m: Vec<Mach>,
    tiles: FxHashMap<(i32, i32), u32>,
    order: Vec<u32>,
    topo: bool,
    recipes: Vec<Recipe>,
    items: usize,
    walls: FxHashMap<(i32, i32, bool), Wall>,
    wall_of: FxHashMap<i64, (i32, i32, bool)>,
    rooms: Rooms,
    groves: Vec<(f32, f32)>,
    blocks: Blocks,
    sky: Vec<bool>,
    under: Vec<bool>,
    skimmed: i64,
    dearer: f32,
    skill: f32,
    lush: f32,
    ample: f32,
    thirst: f32,
    storage: Vec<i32>,
    no: Vec<bool>,
    cap: i32,
    made: Vec<i64>,
    sold: Vec<i32>,
    share: [f32; 3],
    spice: Option<Gd<NativeSpice>>,
    used: Vec<i64>,
    pumped: i64,
    #[var]
    version: i64,
    #[var]
    gen_kw: f32,
    #[var]
    draw_kw: f32,
    #[var]
    sat: f32,
    #[var]
    raw_item: i64,
    #[var]
    wet_item: i64,
    #[var]
    auto_sold: i64,
}

impl NativeFactory {
    /// For the ledger: made and used by item since the world was opened (made: since ever), manna pumped and which item that is.
    pub fn flows(&self) -> (&[i64], &[i64], i64, usize) {
        (&self.made, &self.used, self.pumped, self.raw_item as usize)
    }
    fn at(&self, x: i32, y: i32) -> u32 {
        self.tiles.get(&(x, y)).copied().unwrap_or(NONE)
    }
    // ---- for those who walk among the buildings: metres, not tiles
    pub fn stands(&self, x: f32, z: f32) -> bool {
        self.at((x * 0.5).floor() as i32, (z * 0.5).floor() as i32) != NONE
    }
    pub fn id_on(&self, x: f32, z: f32) -> Option<i64> {
        let s = self.at((x * 0.5).floor() as i32, (z * 0.5).floor() as i32);
        if s == NONE {
            None
        } else {
            Some(self.id_of[s as usize])
        }
    }
    /// The nearest machine, anything but a stream, whose side is within r metres: how far that is, and its middle.
    pub fn machine_near(&self, x: f32, z: f32, r: f32) -> Option<(f32, [f32; 2])> {
        if !self.topo {
            return self.blocks.near(x, z, r);
        } // else what was built since the last tick is not in there yet
        self.sides().map(|m| (gap(&m, x, z), [m[0], m[1]])).filter(|q| q.0 < r).min_by(|a, b| a.0.total_cmp(&b.0))
    }
    fn sides(&self) -> impl Iterator<Item = [f32; 3]> + '_ {
        self.m.iter().map(|m| {
            let (x, z) = self.mid(m);
            [x, z, m.size as f32]
        })
    }
    /// Something stands there that nobody walks over.
    pub fn blocks_at(&self, x: f32, z: f32) -> bool {
        self.id_on(x, z).is_some_and(|id| !self.low(id))
    }
    /// A tile of golden track.
    pub fn track_at(&self, x: f32, z: f32) -> bool {
        self.id_on(x, z).is_some_and(|id| self.b[self.slot_of[&id] as usize].kind == Kind::Rail)
    }
    /// Its middle and half its side.
    pub fn place(&self, id: i64) -> Option<(f32, f32, f32)> {
        if let Some(w) = self.wall_of.get(&id).and_then(|k| self.walls.get(k)) {
            return Some((w.x, w.z, 1.0));
        }
        let b = &self.b[*self.slot_of.get(&id)? as usize];
        let s = self.mach(id).map_or(1.0, |m| self.m[m].size as f32);
        Some((b.x as f32 * 2.0 + s, b.y as f32 * 2.0 + s, s))
    }
    pub fn safe(&self, id: i64) -> bool {
        self.mach(id).is_some_and(|m| self.m[m].safe)
    }
    /// So low that one steps over it, as `Factory.low`: belts and the track of the chariots.
    pub fn low(&self, id: i64) -> bool {
        self.slot_of.get(&id).is_some_and(|&s| self.b[s as usize].kind.bare())
    }
    fn best(&self, x: f32, z: f32, d: impl Fn(&Mach, f32, f32, f32) -> Option<f32>) -> i64 {
        let (mut best, mut bd) = (0, f32::MAX);
        for m in &self.m {
            let b = &self.b[m.slot as usize];
            let (cx, cz) = ((b.x * 2 + m.size) as f32, (b.y * 2 + m.size) as f32);
            if let Some(q) = d(m, cx, cz, (cx - x).hypot(cz - z)) {
                let id = self.id_of[m.slot as usize];
                if q < bd || q == bd && id < best {
                    bd = q;
                    best = id;
                }
            }
        }
        best
    }
    /// What stops a raider between two spots a step apart, seen from the ground at the second. Doors do not let them in.
    pub fn wall_between(&self, a: [f32; 2], b: [f32; 2], y: f32) -> Option<i64> {
        if self.walls.is_empty() {
            return None;
        }
        let t = |p: [f32; 2]| ((p[0] * 0.5).floor() as i32, (p[1] * 0.5).floor() as i32);
        let (t, u) = (t(a), t(b));
        let edge = |a: (i32, i32), b: (i32, i32)| {
            if a == b {
                None
            } else if a.1 == b.1 {
                self.walls.get(&(a.0.max(b.0), a.1, false))
            } else {
                self.walls.get(&(a.0, a.1.max(b.1), true))
            }
        };
        // Across a corner it goes by way of the tile whose side it meets first.
        let part = |i: usize, t: i32, u: i32| (t.max(u) as f32 * 2.0 - a[i]) / (b[i] - a[i]);
        let by =
            if t.0 != u.0 && t.1 != u.1 && part(1, t.1, u.1) < part(0, t.0, u.0) { (t.0, u.1) } else { (u.0, t.1) };
        [edge(t, by), edge(by, u)]
            .into_iter()
            .flatten()
            .find(|w| y <= w.level + ROOM_H && y >= w.level - 2.0)
            .map(|w| w.id)
    }
    /// Everything that changes the land around it: [x, z, reach, strength]. Below zero it heals.
    pub fn air(&self) -> impl Iterator<Item = (f32, f32, f32, f32)> + '_ {
        self.m.iter().filter(|m| m.air != 0.0 && !aloft(self.b[m.slot as usize].x)).map(|m| {
            let (x, z) = self.mid(m);
            (x, z, 10.0 + m.size as f32 * 5.0, m.air)
        })
    }
    fn mid(&self, m: &Mach) -> (f32, f32) {
        let b = &self.b[m.slot as usize];
        ((b.x * 2 + m.size) as f32, (b.y * 2 + m.size) as f32)
    }
    /// Where the stream in slot i pours to, if it ends over an edge of the clouds: the tile straight below.
    fn over(&self, i: usize) -> Option<(i32, i32)> {
        let b = &self.b[i];
        if !matches!(b.kind, Kind::Belt | Kind::Sorter) && !(b.kind.pair() && !self.entry[i]) {
            return None;
        }
        let d = DIRS[b.rot as usize];
        let next = (b.x + d.0, b.y + d.1);
        if self.at(next.0, next.1) != NONE {
            return None;
        }
        drop_of(&self.sky, (b.x, b.y), next)
    }
    /// Whether what goes from `from` to `to` falls out of the clouds.
    fn falls(&self, from: u32, to: u32) -> bool {
        from != NONE && to != NONE && aloft(self.b[from as usize].x) && !aloft(self.b[to as usize].x)
    }
    fn rebuild(&mut self) {
        self.topo = false;
        self.version += 1;
        self.order.clear();
        self.groves = self.m.iter().filter(|m| m.air < 0.0).map(|m| self.mid(m)).collect();
        let mut k = std::mem::take(&mut self.blocks);
        k.fill(self.sides());
        self.blocks = k;
        let mut ids: Vec<u32> = (0..self.b.len() as u32).filter(|&s| self.live[s as usize]).collect();
        ids.sort_by_key(|&s| self.id_of[s as usize]);
        for &s in &ids {
            let i = s as usize;
            self.b[i].next = NONE;
            self.b[i].link = NONE;
            self.entry[i] = false;
        }
        for &s in &ids {
            let b = self.b[s as usize].clone();
            let d = DIRS[b.rot as usize];
            if b.kind == Kind::Tunnel && self.b[s as usize].link == NONE {
                for k in 1..7 {
                    let o = self.at(b.x + d.0 * k, b.y + d.1 * k);
                    if o != NONE
                        && self.b[o as usize].kind == Kind::Tunnel
                        && self.b[o as usize].rot == b.rot
                        && self.b[o as usize].link == NONE
                    {
                        self.b[s as usize].link = o;
                        self.entry[s as usize] = true;
                        self.b[o as usize].link = s;
                        break;
                    }
                }
            }
            if b.kind == Kind::Hoist && deep(b.x) {
                let o = self.at(b.x - crate::caverns::ASIDE, b.y);
                if o != NONE && self.b[o as usize].kind == Kind::Hoist {
                    self.b[s as usize].link = o;
                    self.entry[s as usize] = true;
                    self.b[o as usize].link = s;
                }
            }
            if b.kind.belt() {
                self.b[s as usize].next = self.at(b.x + d.0, b.y + d.1);
            }
        }
        // Over an edge: what stands straight below is the next one. Not before all burrows are paired, for only their far ends pour.
        self.under.clear();
        self.under.resize(self.b.len(), false);
        for &s in &ids {
            if let Some(t) = self.over(s as usize) {
                let o = self.at(t.0, t.1);
                self.b[s as usize].next = o;
                if o != NONE {
                    self.under[o as usize] = true;
                }
            }
        }
        for mi in 0..self.m.len() {
            let (s, n) = (self.m[mi].slot as usize, self.m[mi].size);
            let (x, y) = (self.b[s].x, self.b[s].y);
            let mut outs = vec![];
            let only = (self.b[s].kind == Kind::Stop).then(|| (self.b[s].rot + 1) % 4);
            for k in 0..n {
                for (dx, dy, r) in [(n, k, 0u8), (k, n, 1), (-1, k, 2), (k, -1, 3)] {
                    if only.is_some_and(|q| q != r) {
                        continue;
                    }
                    let o = self.at(x + dx, y + dy);
                    if o == NONE || !self.b[o as usize].kind.belt() {
                        continue;
                    }
                    let q = &self.b[o as usize];
                    // A conveyor that leads away. Or one that begins here and runs along the side: it was meant for this machine.
                    let begins = || {
                        q.kind == Kind::Belt
                            && q.rot != (r + 2) % 4
                            && {
                                let d = DIRS[q.rot as usize];
                                self.at(q.x - d.0, q.y - d.1) == NONE
                            }
                            && !(0..4).any(|i| {
                                let f = self.at(q.x + DIRS[i].0, q.y + DIRS[i].1);
                                f != NONE
                                    && self.b[f as usize].kind.belt()
                                    && (self.b[f as usize].next == o || self.b[f as usize].kind == Kind::Splitter)
                            })
                    };
                    if q.rot == r || begins() {
                        outs.push(o);
                    }
                }
            }
            self.m[mi].outs = outs;
        }
        let mut seen = vec![false; self.b.len()];
        let mut chain = vec![];
        for &s in &ids {
            let mut c = s;
            chain.clear();
            while c != NONE && self.b[c as usize].kind.belt() && !seen[c as usize] {
                seen[c as usize] = true;
                chain.push(c);
                let q = &self.b[c as usize];
                c = if q.kind.pair() && self.entry[c as usize] { q.link } else { q.next };
            }
            self.order.extend(chain.iter().rev());
        }
    }
    fn accept(&mut self, s: u32, item: u8, from: u32) -> bool {
        let i = s as usize;
        let k = self.b[i].kind;
        if k.belt() {
            let b = &self.b[i];
            if b.item != 0 {
                return false;
            }
            match k {
                Kind::Belt if self.yields(i, s, from) => return false,
                Kind::Belt => {
                    if from != NONE
                        && b.next == from
                        && self.b[from as usize].kind.belt()
                        && self.b[from as usize].next == s
                    {
                        return false;
                    }
                }
                Kind::Tunnel | Kind::Hoist if b.link != NONE && !self.entry[i] && from != b.link => return false,
                _ => {}
            }
            // What falls in counts as come from behind: else a splitter would know of no side that it came from.
            let from = if self.falls(from, s) { self.beside(i, self.b[i].rot + 2) } else { from };
            let b = &mut self.b[i];
            b.item = item;
            b.prog = 0.0;
            b.from = from;
            self.meter[i].came = self.now;
            return true;
        }
        if k == Kind::Rail
            || k == Kind::Stop
                && (from == NONE || !self.left_of(i, from as usize) || ![0, item].contains(&self.b[i].filter))
        {
            return false;
        }
        let m = &mut self.m[self.mach_of[i] as usize];
        let it = item as usize;
        match k {
            Kind::Crafter | Kind::Grower => {
                if m.recipe < 0 {
                    return false;
                }
                let need = self.recipes[m.recipe as usize].input.iter().find(|q| q.0 == item).map_or(0, |q| q.1);
                if need == 0 || m.inv[it] >= (need * 3).max(4) {
                    return false;
                }
                m.inv[it] += 1;
                true
            }
            Kind::Hub => {
                if self.storage[it] >= self.cap {
                    return false;
                }
                self.storage[it] += 1;
                true
            }
            Kind::Crate | Kind::Seller => {
                if m.total >= m.cap {
                    return false;
                }
                m.inv[it] += 1;
                m.total += 1;
                true
            }
            Kind::Stop => {
                if m.total >= m.cap || m.acc < 1.0 {
                    return false;
                }
                m.acc -= 1.0;
                m.inv[it] += 1;
                m.total += 1;
                true
            }
            Kind::Temple => m.brought(it),
            Kind::Burner | Kind::Supplied => {
                if item != m.burn || m.inv[it] >= 20 {
                    return false;
                }
                m.inv[it] += 1;
                true
            }
            _ => false,
        }
    }
    fn beside(&self, i: usize, d: u8) -> u32 {
        let d = DIRS[(d & 3) as usize];
        self.at(self.b[i].x + d.0, self.b[i].y + d.1)
    }
    /// Whether what lies on conveyor `f` would go to `to`.
    fn sends(&self, f: u32, to: u32) -> bool {
        let i = f as usize;
        let b = &self.b[i];
        match b.kind {
            Kind::Belt => b.next == to,
            Kind::Tunnel | Kind::Hoist => {
                if self.entry[i] {
                    b.link == to
                } else {
                    b.next == to
                }
            }
            Kind::Splitter => b.from != to && (0..4).any(|d| self.beside(i, d) == to),
            Kind::Sorter => {
                if self.pick[i].takes(b.item) {
                    b.next == to
                } else {
                    self.beside(i, b.rot + 1) == to || self.beside(i, b.rot + 3) == to
                }
            }
            _ => false,
        }
    }
    /// Something lies on conveyor `f` that wants to go to `to` in this very tick.
    fn presses(&self, f: u32, to: u32) -> bool {
        let i = f as usize;
        let b = &self.b[i];
        b.item != 0 && self.slow[i] > 0.0 && b.prog + b.speed * self.slow[i] >= 0.999 && self.sends(f, to)
    }
    /// Another side of this conveyor comes first, and something waits there.
    fn yields(&self, i: usize, s: u32, from: u32) -> bool {
        if self.first[i] >= EVEN {
            return false;
        }
        let f = self.beside(i, self.b[i].rot + self.first[i]);
        f != NONE && f != from && self.b[f as usize].kind.belt() && self.presses(f, s)
    }
    /// The exit of a splitter that comes first is on the move. What came waits for it, unless more is pressing in behind: then that would hold up the others.
    fn bides(&self, i: usize, s: u32, o: u32) -> bool {
        let q = &self.b[o as usize];
        q.kind.belt()
            && q.item != 0
            && q.prog < 1.0
            && self.slow[o as usize] > 0.0
            && !(0..4).any(|d| {
                let f = self.beside(i, d);
                f != NONE
                    && f != o
                    && if self.b[f as usize].kind.belt() { self.presses(f, s) } else { f == self.b[i].from }
            })
    }
    /// How many bring goods onto this conveyor, and the one conveyor that does, if it is only one.
    fn feeders(&self, s: u32) -> (usize, u32) {
        let i = s as usize;
        let (mut n, mut one) = (0, NONE);
        if self.b[i].kind.pair() && !self.entry[i] && self.b[i].link != NONE {
            return (1, self.b[i].link);
        }
        if self.under.get(i) == Some(&true) {
            n += 1;
        }
        for d in 0..4 {
            let f = self.beside(i, d);
            if f == NONE || self.b[i].next == f {
                continue;
            }
            let q = &self.b[f as usize];
            let gives = match q.kind {
                Kind::Belt | Kind::Tunnel | Kind::Hoist => q.next == s && !self.entry[f as usize],
                Kind::Splitter => true,
                Kind::Sorter => q.rot != d,
                _ => {
                    let m = self.mach_of[f as usize];
                    m != NONE && self.m[m as usize].outs.contains(&s)
                }
            };
            if gives {
                n += 1;
                one = if q.kind.belt() { f } else { NONE };
            }
        }
        (n, if n == 1 { one } else { NONE })
    }
    /// The stretch of stream around a conveyor in which everything that goes in at one end comes out at the other.
    fn stretch(&self, s: u32) -> Vec<u32> {
        let plain = |s: u32| matches!(self.b[s as usize].kind, Kind::Belt | Kind::Tunnel | Kind::Hoist);
        let mut v = vec![s];
        if !plain(s) {
            return v;
        }
        let mut c = s;
        while v.len() < 24 {
            c = self.feeders(c).1;
            if c == NONE || !plain(c) || v.contains(&c) {
                break;
            }
            v.push(c);
        }
        let mut c = s;
        while v.len() < 48 {
            let i = c as usize;
            c = if self.entry[i] { self.b[i].link } else { self.b[i].next };
            if c == NONE || self.falls(i as u32, c) || !plain(c) || v.contains(&c) || self.feeders(c).0 != 1 {
                break;
            }
            v.push(c);
        }
        v
    }
    /// Whether a conveyor lies on the left of a stop that looks at its track.
    fn left_of(&self, stop: usize, belt: usize) -> bool {
        let (a, b) = (&self.b[stop], &self.b[belt]);
        let n = self.m[self.mach_of[stop] as usize].size;
        b.kind.belt()
            && match (a.rot + 3) % 4 {
                0 => b.x == a.x + n,
                1 => b.y == a.y + n,
                2 => b.x == a.x - 1,
                _ => b.y == a.y - 1,
            }
    }
    fn emit(&mut self, mi: usize, item: u8) -> bool {
        let n = self.m[mi].outs.len() as u32;
        let (rr, slot) = (self.m[mi].rr, self.m[mi].slot);
        for i in 0..n {
            let o = self.m[mi].outs[((rr + i) % n) as usize];
            if self.accept(o, item, slot) {
                self.m[mi].rr = (rr + i + 1) % n;
                return true;
            }
        }
        false
    }
    fn flush(&mut self, mi: usize, item: u8) {
        while self.m[mi].out[item as usize] > 0 && self.emit(mi, item) {
            self.m[mi].out[item as usize] -= 1;
        }
    }
    fn belts(&mut self) {
        self.now += 1;
        for oi in 0..self.order.len() {
            let s = self.order[oi];
            let i = s as usize;
            let b = &mut self.b[i];
            let slow = self.slow[i];
            if b.item == 0 || slow == 0.0 {
                continue;
            }
            if b.prog < 1.0 {
                b.prog += b.speed * slow;
                if b.prog < 0.999 {
                    continue;
                }
                b.prog = 1.0;
            }
            let (item, next, rot, x, y) = (b.item, b.next, b.rot as i32, b.x, b.y);
            let ok = match b.kind {
                Kind::Belt => next != NONE && self.accept(next, item, s),
                Kind::Tunnel | Kind::Hoist => {
                    let l = self.b[i].link;
                    if self.entry[i] {
                        self.accept(l, item, s)
                    } else {
                        next != NONE && self.accept(next, item, s)
                    }
                }
                Kind::Splitter => {
                    let from = self.b[i].from;
                    let rr = self.rrs[i] as i32;
                    let mut done = false;
                    let mut bides = false;
                    if self.first[i] < EVEN {
                        let d = (rot + self.first[i] as i32) % 4;
                        let o = self.beside(i, d as u8);
                        if o != NONE
                            && o != from
                            && !(self.b[o as usize].kind.belt() && self.b[o as usize].rot as i32 == (d + 2) % 4)
                        {
                            done = self.accept(o, item, s);
                            bides = !done && self.bides(i, s, o);
                        }
                    }
                    if !done && !bides {
                        for k in 0..4 {
                            let d = (rr + k) % 4;
                            let o = self.at(x + DIRS[d as usize].0, y + DIRS[d as usize].1);
                            if o == NONE
                                || o == from
                                || (self.b[o as usize].kind.belt() && self.b[o as usize].rot as i32 == (d + 2) % 4)
                            {
                                continue;
                            }
                            if self.accept(o, item, s) {
                                self.rrs[i] = ((d + 1) % 4) as u8;
                                done = true;
                                break;
                            }
                        }
                    }
                    done
                }
                Kind::Sorter => {
                    if self.pick[i].takes(item) {
                        next != NONE && self.accept(next, item, s)
                    } else {
                        let rr = self.rrs[i] as i32;
                        let mut done = false;
                        for k in 0..2 {
                            let d = (rot + if (rr + k) % 2 == 0 { 1 } else { 3 }) % 4;
                            let o = self.at(x + DIRS[d as usize].0, y + DIRS[d as usize].1);
                            if o == NONE
                                || (self.b[o as usize].kind.belt() && self.b[o as usize].rot as i32 == (d + 2) % 4)
                            {
                                continue;
                            }
                            if self.accept(o, item, s) {
                                self.rrs[i] = ((rr + k + 1) % 2) as u8;
                                done = true;
                                break;
                            }
                        }
                        done
                    }
                }
                _ => false,
            };
            if ok {
                let b = &mut self.b[i];
                b.item = 0;
                b.prog = 0.0;
                self.meter[i].pass(self.now, item);
            }
        }
    }
    fn power(&mut self, dt: f32, storm: f32, sun: f32) {
        let (mut g, mut need) = (0f32, [0f32; 3]);
        let thirst = 1.0 + self.thirst;
        for m in &mut self.m {
            if m.stands() {
                m.active = false;
                m.kw = 0.0;
                continue;
            }
            match self.b[m.slot as usize].kind {
                Kind::Wind => {
                    m.kw = m.power * (1.0 + storm * 0.8) * m.go();
                    g += m.kw;
                }
                Kind::Solar => {
                    m.kw = m.power * sun * m.hinder;
                    g += m.kw;
                }
                Kind::Rod => g += m.discharge(dt),
                Kind::Burner => {
                    if m.timer <= 0.0 && m.inv[m.burn as usize] > 0 {
                        m.inv[m.burn as usize] -= 1;
                        self.used[m.burn as usize] += 1;
                        m.timer = 60.0 / m.rate;
                    }
                    m.active = m.timer > 0.0;
                    m.kw = 0.0;
                    if m.active {
                        m.timer -= dt * m.load.clamp(0.15, 1.0) * if m.yearly == 3 { thirst } else { 1.0 };
                        m.kw = m.power * m.hinder;
                        g += m.kw;
                    }
                }
                k => {
                    m.kw = m.power.max(0.0);
                    if m.power > 0.0 {
                        g += m.power
                    } else if m.power < 0.0 {
                        let ask =
                            m.power * if m.active || matches!(k, Kind::Other | Kind::Supplied) { 1.0 } else { 0.2 };
                        need[m.group as usize] -= ask;
                        m.kw = ask * (1.0 + self.dearer);
                    }
                }
            }
        }
        // Each group takes what it needs before the next one gets any. With all of them in one it is as if there were none.
        let mut left = g;
        for k in 0..3 {
            need[k] *= 1.0 + self.dearer;
            self.share[k] = if need[k] <= left { 1.0 } else { left / need[k] };
            left = (left - need[k]).max(0.0);
        }
        let d: f32 = need.iter().sum();
        self.gen_kw = g;
        self.draw_kw = d;
        self.sat = if d <= g { 1.0 } else { (g / d).max(FLOOR) };
        let l = (d / g.max(1.0)).clamp(0.0, 1.0);
        for m in &mut self.m {
            m.load = l;
        }
    }
    fn craft(&mut self, mi: usize, dt: f32) {
        let r = self.m[mi].recipe;
        if r < 0 {
            self.m[mi].active = false;
            return;
        }
        let r = r as usize;
        for q in 0..self.recipes[r].output.len() {
            let it = self.recipes[r].output[q].0;
            self.flush(mi, it);
        }
        let many = self.brings(&self.m[mi]);
        let rc = &self.recipes[r];
        let m = &mut self.m[mi];
        if !m.busy {
            if !m.begin(rc, &self.no, dt) {
                return;
            }
            for q in &rc.input {
                self.used[q.0 as usize] += q.1 as i64;
            }
        }
        // What a tick is too long by counts for the next piece. Else 8 % faster would be 5 or 9, and 3 % often nothing.
        m.active = true;
        m.idle = 0.0;
        m.acc += dt / rc.time;
        if m.acc >= 1.0 {
            m.busy = false;
            m.acc -= 1.0;
            // A double harvest is not heaped higher than there is room for.
            for q in &rc.output {
                let it = q.0 as usize;
                let n = (q.1 * many).min((m.cap - m.out[it]).max(q.1));
                m.out[it] += n;
                self.made[it] += n as i64;
            }
            m.luck += m.gift;
            if m.luck >= 1.0 {
                m.luck -= 1.0;
                if let Some(q) = rc.output.first() {
                    m.out[q.0 as usize] += 1;
                    self.made[q.0 as usize] += 1;
                }
            }
        }
    }
    fn power_to(&self, mi: usize) -> f32 {
        self.share[self.m[mi].group as usize].max(FLOOR)
    }
    /// How fast the year lets it grow, how many times it brings its harvest, and how fast it eats its fuel. All 1 where the year has no say.
    fn grows(&self, m: &Mach) -> f32 {
        if m.yearly == 1 || m.yearly == 2 {
            1.0 + self.lush
        } else {
            1.0
        }
    }
    fn brings(&self, m: &Mach) -> i32 {
        if m.yearly == 1 {
            (1.0 + self.ample).round() as i32
        } else {
            1
        }
    }
    fn eats(&self, m: &Mach) -> f32 {
        if m.yearly == 3 {
            1.0 + self.thirst
        } else {
            1.0
        }
    }
    fn mach(&self, id: i64) -> Option<usize> {
        self.slot_of.get(&id).map(|&s| self.mach_of[s as usize]).filter(|&m| m != NONE).map(|m| m as usize)
    }
}

fn dict_vec(a: &PackedInt32Array, n: usize) -> Vec<i32> {
    let mut v = a.to_vec();
    v.resize(n, 0);
    v
}

#[godot_api]
impl NativeFactory {
    /// recipes: [[seconds, [item, n, item, n], [item, n]], ...] with 1-based item indices.
    #[func]
    fn setup(&mut self, items: i64, recipes: VarArray, spice: Gd<NativeSpice>, raw: i64) {
        self.items = items as usize + 1;
        self.spice = Some(spice);
        self.raw_item = raw;
        self.sat = 1.0;
        self.share = [1.0; 3];
        self.storage = vec![0; self.items];
        self.no = vec![false; self.items];
        self.made = vec![0; self.items];
        self.sold = vec![0; self.items];
        self.used = vec![0; self.items];
        let pairs = |v: PackedInt32Array| v.as_slice().chunks(2).map(|c| (c[0] as u8, c[1])).collect::<Vec<_>>();
        self.recipes = recipes
            .iter_shared()
            .map(|r| {
                let r = r.to::<VarArray>();
                Recipe { time: r.at(0).to::<f64>() as f32, input: pairs(r.at(1).to()), output: pairs(r.at(2).to()) }
            })
            .collect();
    }
    /// nums: [size, speed, power, rate, cap, product item, burn item, prey, lure, safe, air, raised, what the year does to it]. air: how much life it takes out of the land around it, below zero what it gives. prey: how far a raider thinks it is, against how far it is, 0: never burned. lure: the same for a serpent out of its pit.
    #[func]
    fn add(&mut self, id: i64, kind: GString, x: i64, y: i64, rot: i64, nums: PackedFloat32Array) {
        self.lay(id, Kind::parse(&kind.to_string()), x as i32, y as i32, rot, nums.as_slice());
    }
    /// Another tier of what stands there. Speed, power, rate and room change, what is in it, on it and set stays.
    #[func]
    fn refit(&mut self, id: i64, nums: PackedFloat32Array) {
        let n = nums.as_slice();
        let Some(&s) = self.slot_of.get(&id) else { return };
        if n.len() < 5 {
            return;
        }
        self.b[s as usize].speed = n[1];
        let k = self.b[s as usize].kind;
        if let Some(m) = self.mach(id) {
            let m = &mut self.m[m];
            m.power = n[2];
            m.rate = n[3];
            m.raised = n.get(11).is_some_and(|v| *v > 0.0);
            if !matches!(k, Kind::Port | Kind::Seller) {
                m.cap = n[4] as i32;
            }
        }
    }
    #[func]
    fn remove(&mut self, id: i64) {
        let Some(s) = self.slot_of.remove(&id) else { return };
        let i = s as usize;
        self.live[i] = false;
        self.b[i].item = 0;
        self.free.push(s);
        let mi = self.mach_of[i];
        let sz = if mi != NONE { self.m[mi as usize].size } else { 1 };
        let (x, y) = (self.b[i].x, self.b[i].y);
        for b in 0..sz {
            for a in 0..sz {
                if self.tiles.get(&(x + a, y + b)) == Some(&s) {
                    self.tiles.remove(&(x + a, y + b));
                }
            }
        }
        if mi != NONE {
            self.m.swap_remove(mi as usize);
            if (mi as usize) < self.m.len() {
                let o = self.m[mi as usize].slot;
                self.mach_of[o as usize] = mi;
            }
            self.mach_of[i] = NONE;
        }
        self.topo = true;
    }
    /// A piece of a room that stands between two tiles, on the west edge of its tile or the north one.
    #[func]
    fn add_wall(&mut self, id: i64, x: i64, y: i64, north: bool, level: f32) {
        let (i, j) = (x as i32, y as i32);
        let (dx, dz) = if north { (1.0, 0.0) } else { (0.0, 1.0) };
        self.walls.insert((i, j, north), Wall { id, level, x: i as f32 * 2.0 + dx, z: j as f32 * 2.0 + dz });
        self.wall_of.insert(id, (i, j, north));
    }
    /// Any piece of a room, by its place in `Factory.shell`, for `indoors`.
    #[func]
    fn piece(&mut self, x: i64, y: i64, slot: i64, door: bool, on: bool) {
        self.rooms.piece(x as i32, y as i32, slot as u8, door, on);
    }
    #[func]
    fn indoors(&mut self, x: i64, y: i64) -> bool {
        self.rooms.indoors(x as i32, y as i32)
    }
    /// The corners of a way on foot from a place to the side of the square of `size` tiles at (x, y), in metres: round buildings, through doorways, over streams and tracks where it is shorter, and through no water deeper
    /// than `deep` under `sea`. No further than `reach` tiles from where it begins. [INF] if there is none, empty if one is there already.
    #[func]
    fn way(
        &self,
        from: Vector2,
        x: i64,
        y: i64,
        size: i64,
        reach: i64,
        land: Gd<NativeTerrain>,
        sea: f32,
        deep: f32,
    ) -> PackedVector2Array {
        let g = land.bind();
        let t = ((from.x * 0.5).floor() as i32, (from.y * 0.5).floor() as i32);
        let cost = |t: (i32, i32)| {
            let s = self.at(t.0, t.1);
            if s != NONE {
                if self.b[s as usize].kind.bare() {
                    16
                } else {
                    0
                }
            } else if sea - g.height(t.0 as f32 * 2.0 + 1.0, t.1 as f32 * 2.0 + 1.0) > deep {
                0
            } else {
                10
            }
        };
        let barred = |a: (i32, i32), b: (i32, i32)| {
            if a.1 == b.1 {
                self.rooms.wall(a.0.max(b.0), a.1, false) == 1
            } else {
                self.rooms.wall(a.0, a.1.max(b.1), true) == 1
            }
        };
        match crate::clay::way(t, (x as i32, y as i32), size as i32, reach as i32, cost, barred) {
            None => PackedVector2Array::from(vec![Vector2::new(f32::INFINITY, f32::INFINITY)]),
            Some(w) => PackedVector2Array::from(
                crate::clay::corners(t, &w, cost, barred)
                    .into_iter()
                    .map(|t| Vector2::new(t.0 as f32 * 2.0 + 1.0, t.1 as f32 * 2.0 + 1.0))
                    .collect::<Vec<_>>(),
            ),
        }
    }
    #[func]
    fn drop_wall(&mut self, id: i64) {
        if let Some(k) = self.wall_of.remove(&id) {
            self.walls.remove(&k);
        }
    }
    /// Slows one tile or one machine, 0: it stands. Only `Factory.hinder` calls this, which knows all the causes.
    #[func]
    fn hinder(&mut self, id: i64, factor: f32) {
        let f = factor.clamp(0.0, 1.0);
        if let Some(m) = self.mach(id) {
            self.m[m].hinder = f;
        } else if let Some(&s) = self.slot_of.get(&id) {
            self.slow[s as usize] = f;
        }
    }
    /// No crafter begins anything that takes this item. What it holds of it stays, and what is under way gets done.
    #[func]
    fn forbid(&mut self, item: i64, on: bool) {
        if let Some(v) = self.no.get_mut(item.max(0) as usize) {
            *v = on;
        }
    }
    /// Takes the cloud tiles from the land, so that streams up there know where the edges are. Nothing pours before.
    #[func]
    fn clouds(&mut self, land: Gd<NativeTerrain>) {
        self.sky = land.bind().clouds.tiles();
        self.topo = true;
    }
    /// 0: that stream does not end over an edge. -1: it does, and nothing below takes anything. Else the id of what lies below.
    #[func]
    fn pours(&self, id: i64) -> i64 {
        let Some(&s) = self.slot_of.get(&id) else { return 0 };
        let Some(t) = self.over(s as usize) else { return 0 };
        let o = self.at(t.0, t.1);
        if o == NONE {
            return -1;
        }
        let i = o as usize;
        let takes = match self.b[i].kind {
            Kind::Tunnel | Kind::Hoist => self.b[i].link == NONE || self.entry[i],
            k => {
                k.belt()
                    || matches!(
                        k,
                        Kind::Hub
                            | Kind::Crate
                            | Kind::Seller
                            | Kind::Crafter
                            | Kind::Grower
                            | Kind::Temple
                            | Kind::Burner
                            | Kind::Supplied
                    )
            }
        };
        if takes {
            self.id_of[i]
        } else {
            -1
        }
    }
    /// A bolt fills a rod for so long.
    #[func]
    fn strike(&mut self, id: i64, seconds: f32) {
        if let Some(m) = self.mach(id) {
            if self.b[self.m[m].slot as usize].kind == Kind::Rod {
                self.m[m].timer = self.m[m].timer.max(seconds);
            }
        }
    }
    /// Raw manna that was gathered by hand of no harvester since somebody last asked: what golden pots make.
    #[func]
    fn take_skimmed(&mut self) -> i64 {
        std::mem::take(&mut self.skimmed)
    }
    /// Streams with something on them, but for those in the caverns and the clouds.
    #[func]
    fn laden(&self) -> PackedInt32Array {
        PackedInt32Array::from(
            (0..self.b.len())
                .filter(|&i| self.live[i] && self.b[i].kind == Kind::Belt && self.b[i].item != 0 && !apart(self.b[i].x))
                .map(|i| self.id_of[i] as i32)
                .collect::<Vec<_>>(),
        )
    }
    /// The stream nearest to a place that is none of `but`, 0: there is none.
    #[func]
    fn stream_by(&self, x: f32, z: f32, but: PackedInt32Array) -> i64 {
        let far = |i: usize| ((self.b[i].x * 2 + 1) as f32 - x).powi(2) + ((self.b[i].y * 2 + 1) as f32 - z).powi(2);
        let but = but.as_slice();
        (0..self.b.len())
            .filter(|&i| self.live[i] && self.b[i].kind == Kind::Belt && !but.contains(&(self.id_of[i] as i32)))
            .min_by(|&a, &b| far(a).total_cmp(&far(b)).then(self.id_of[a].cmp(&self.id_of[b])))
            .map_or(0, |i| self.id_of[i])
    }
    /// What the land does to each machine. n: share of crafts that give one more on living land, how much faster they are on withered land, what lilies and wind flowers gain on the one and lose on the other.
    #[func]
    fn feel(&mut self, land: Gd<NativeLand>, n: PackedFloat32Array) {
        let l = land.bind();
        let n = n.as_slice();
        if n.len() < 3 {
            return;
        }
        for i in 0..self.m.len() {
            let (kind, wet) = (self.b[self.m[i].slot as usize].kind, self.m[i].product as i64 == self.wet_item);
            if !matches!(kind, Kind::Crafter | Kind::Grower | Kind::Wind) && !(kind == Kind::Miner && wet) {
                continue;
            }
            let (x, z) = self.mid(&self.m[i]);
            let v = l.life_at(x, z);
            let (g, d) = (green(v), dry(v));
            let m = &mut self.m[i];
            (m.pace, m.gift) = if kind == Kind::Grower {
                (g, 0.0)
            } else if kind == Kind::Crafter {
                (1.0 + n[1] * d, n[0] * g)
            } else {
                (1.0 + n[2] * (g - d), 0.0)
            };
        }
    }
    /// How fast the land makes it, and in what part of its crafts it gives one more.
    #[func]
    fn felt(&self, id: i64) -> Vector2 {
        self.mach(id).map_or(Vector2::new(1.0, 0.0), |m| Vector2::new(self.m[m].pace, self.m[m].gift))
    }
    /// Streams that thorns may grow over: on land with less life than this, in the open, out of reach of every grove. Only the ones of this part of all, for a round takes many ticks.
    #[func]
    fn dry_streams(&mut self, land: Gd<NativeLand>, below: f32, part: i64, of: i64) -> PackedInt32Array {
        if self.topo {
            self.rebuild();
        }
        let l = land.bind();
        let r = l.reach().powi(2);
        let (n, of) = (self.b.len(), of.max(1) as usize);
        let part = (part.max(0) as usize).min(of - 1);
        let mut v = vec![];
        for i in n * part / of..n * (part + 1) / of {
            let b = &self.b[i];
            if !self.live[i] || b.kind != Kind::Belt || apart(b.x) {
                continue;
            }
            let (x, z) = ((b.x * 2 + 1) as f32, (b.y * 2 + 1) as f32);
            if l.life_at(x, z) < below
                && !self.groves.iter().any(|g| (g.0 - x).powi(2) + (g.1 - z).powi(2) <= r)
                && !self.rooms.indoors(b.x, b.y)
            {
                v.push(self.id_of[i] as i32);
            }
        }
        PackedInt32Array::from(v)
    }
    /// Those of these thorns that go: no stream is left under them, a grove stands within `reach` or one of `by`, flat [x, z, reach]. Of all of them, or only one part, always the same for the same thorn.
    #[func]
    fn cleared(
        &mut self,
        thorns: PackedInt32Array,
        reach: f32,
        by: PackedFloat32Array,
        part: i64,
        of: i64,
    ) -> PackedInt32Array {
        if self.topo {
            self.rebuild();
        }
        let near = |x: f32, z: f32| {
            self.groves.iter().any(|g| (g.0 - x).powi(2) + (g.1 - z).powi(2) <= reach * reach)
                || by
                    .as_slice()
                    .as_chunks::<3>()
                    .0
                    .iter()
                    .any(|q| (q[0] - x).powi(2) + (q[1] - z).powi(2) < q[2] * q[2])
        };
        PackedInt32Array::from(
            thorns
                .as_slice()
                .iter()
                .copied()
                .filter(|&id| {
                    id as i64 % of.max(1) == part
                        && self
                            .slot_of
                            .get(&(id as i64))
                            .map(|&s| &self.b[s as usize])
                            .is_none_or(|b| b.kind != Kind::Belt || near((b.x * 2 + 1) as f32, (b.y * 2 + 1) as f32))
                })
                .collect::<Vec<_>>(),
        )
    }
    /// What a raider there would burn, 0: nothing.
    #[func]
    pub fn prey(&self, x: f32, z: f32) -> i64 {
        self.best(x, z, |m, _, _, d| if m.prey > 0.0 { Some(d * m.prey) } else { None })
    }
    /// What a serpent out of its pit goes for: the harvest first, the middle of the garden last.
    #[func]
    fn lured(&self, x: f32, z: f32) -> i64 {
        self.best(x, z, |m, cx, cz, d| {
            if m.lure > 0.0 {
                Some(d * m.lure + if cx.hypot(cz) < 75.0 { 300.0 } else { 0.0 })
            } else {
                None
            }
        })
    }
    #[func]
    fn id_at(&self, x: i64, y: i64) -> i64 {
        let s = self.at(x as i32, y as i32);
        if s == NONE {
            0
        } else {
            self.id_of[s as usize]
        }
    }
    /// The first thing that stands within r tiles of one, row by row, or 0. For who asks about a whole place: tile by tile from a script that took a third of a millisecond.
    #[func]
    fn first_in(&self, x: i64, y: i64, r: i64) -> i64 {
        for dy in -r..=r {
            for dx in -r..=r {
                if dx * dx + dy * dy <= r * r {
                    let id = self.id_at(x + dx, y + dy);
                    if id != 0 {
                        return id;
                    }
                }
            }
        }
        0
    }
    #[func]
    fn set_rot(&mut self, id: i64, rot: i64) {
        if let Some(&s) = self.slot_of.get(&id) {
            self.b[s as usize].rot = quarter(rot);
            self.topo = true;
        }
    }
    #[func]
    fn set_filter(&mut self, id: i64, item: i64) {
        if let Some(&s) = self.slot_of.get(&id) {
            self.b[s as usize].filter = item as u8;
        }
    }
    /// What a sorter sends straight on, or what it does not.
    #[func]
    fn set_pick(&mut self, id: i64, items: PackedInt32Array, but: bool) {
        if let Some(&s) = self.slot_of.get(&id) {
            self.pick[s as usize] = Pick {
                these: items.as_slice().iter().filter(|&&i| i > 0 && i < 128).fold(0, |a, &i| a | 1u128 << i),
                but,
            };
        }
    }
    /// The side that comes first, in quarter turns to the right of where it runs: of a splitter an exit, of a conveyor where goods come in. -1: none.
    #[func]
    fn set_first(&mut self, id: i64, side: i64) {
        if let Some(&s) = self.slot_of.get(&id) {
            self.first[s as usize] = if (0..4).contains(&side) { side as u8 } else { EVEN };
        }
    }
    /// The sides on which conveyors and machines bring goods onto this one, or of a splitter those on which something takes them, a bit for each, as in `set_first`.
    #[func]
    fn sides_of(&mut self, id: i64) -> i64 {
        if self.topo {
            self.rebuild();
        }
        let Some(&s) = self.slot_of.get(&id) else { return 0 };
        let i = s as usize;
        let b = &self.b[i];
        let mut r = 0;
        for k in 0..4u8 {
            let d = (b.rot + k) % 4;
            let o = self.beside(i, d);
            if o == NONE {
                continue;
            }
            let q = &self.b[o as usize];
            let yes = if b.kind == Kind::Splitter {
                if q.kind.belt() {
                    q.rot != (d + 2) % 4
                } else {
                    matches!(q.kind, Kind::Hub | Kind::Crate | Kind::Seller | Kind::Crafter | Kind::Burner | Kind::Stop)
                }
            } else {
                b.next != o
                    && match q.kind {
                        Kind::Belt | Kind::Tunnel | Kind::Hoist => q.next == s && !self.entry[o as usize],
                        Kind::Splitter => true,
                        Kind::Sorter => q.rot != d,
                        _ => false,
                    }
            };
            if yes {
                r |= 1 << k;
            }
        }
        r
    }
    /// Which group of three gets its power before the others: 0 first, 2 last.
    #[func]
    fn set_group(&mut self, id: i64, group: i64) {
        if let Some(m) = self.mach(id) {
            self.m[m].group = group.clamp(0, 2) as u8;
        }
    }
    /// How much of what it needs each group gets.
    #[func]
    fn shares(&self) -> PackedFloat32Array {
        PackedFloat32Array::from(&self.share[..])
    }
    /// What flows there: goods a minute, how full it is from 0 to 1, and then every kind of good, the most frequent first. Told of the whole stretch without a fork.
    #[func]
    fn reading(&mut self, id: i64) -> PackedFloat32Array {
        if self.topo {
            self.rebuild();
        }
        let Some(&s) = self.slot_of.get(&id) else { return PackedFloat32Array::new() };
        if !self.b[s as usize].kind.belt() {
            return PackedFloat32Array::new();
        }
        let all = self.stretch(s);
        let (mut rate, mut full) = (0.0, 0.0);
        let mut n = vec![0; self.items];
        for &c in &all {
            let (b, m) = (&self.b[c as usize], &self.meter[c as usize]);
            let q = m.read(self.now, b.item != 0);
            rate += q.0;
            full += q.1;
            if b.item != 0 {
                n[b.item as usize] += 1;
            }
            if m.item != 0 && self.now - m.at < WHILE as u32 {
                n[m.item as usize] += 1;
            }
        }
        let k = 1.0 / all.len() as f32;
        let mut goods: Vec<usize> = (1..self.items).filter(|&i| n[i] > 0).collect();
        goods.sort_by_key(|&i| std::cmp::Reverse(n[i]));
        let mut v = vec![rate * k * 600.0, full * k];
        v.extend(goods.iter().map(|&i| i as f32));
        PackedFloat32Array::from(v)
    }
    /// How a machine does, empty if it is none: [items of its first output a minute as of late, the same with nothing in the way, kw it gives or minus what it asks for,
    /// part of that it gets (1.0 if it asks for nothing), how far the piece in the works is, how much it is hindered, seconds its fuel lasts at the load of now].
    #[func]
    fn gauge(&self, id: i64) -> PackedFloat32Array {
        let Some(m) = self.mach(id) else { return PackedFloat32Array::new() };
        let m = &self.m[m];
        let kind = self.b[m.slot as usize].kind;
        let share = if m.kw < 0.0 { self.share[m.group as usize] } else { 1.0 };
        let done = if m.busy && matches!(kind, Kind::Crafter | Kind::Grower) { m.acc } else { 0.0 };
        let fuel = if kind == Kind::Burner && m.rate > 0.0 {
            (m.timer.max(0.0) + m.inv[m.burn as usize] as f32 * 60.0 / m.rate)
                / (m.load.clamp(0.15, 1.0) * self.eats(m))
        } else {
            0.0
        };
        PackedFloat32Array::from(vec![m.mean, m.best, m.kw, share, done, m.hinder, fuel])
    }
    /// A port leaves this many of its item in the hub.
    #[func]
    fn set_keep(&mut self, id: i64, n: i64) {
        if let Some(m) = self.mach(id) {
            self.m[m].cap = n.max(0) as i32;
        }
    }
    /// How many of each item a temple takes from streams from now on, besides what already lies there for `fetch`.
    #[func]
    fn set_want(&mut self, id: i64, n: PackedInt32Array) {
        if let Some(m) = self.mach(id) {
            if self.b[self.m[m].slot as usize].kind == Kind::Temple {
                self.m[m].want = dict_vec(&n, self.items);
            }
        }
    }
    /// All of it asks for so many times the power.
    #[func]
    fn draw_by(&mut self, f: f32) {
        self.dearer = f - 1.0;
    }
    /// How much faster whatever is raised above the first tier crafts and digs.
    #[func]
    fn skill_by(&mut self, f: f32) {
        self.skill = f - 1.0;
    }
    /// The year, [grow, harvest, fuel]: how fast fields, vineyards and hives grow, how many times a field or vineyard brings its harvest, how fast burning bushes eat.
    #[func]
    fn season_by(&mut self, n: PackedFloat32Array) {
        if let [grow, harvest, fuel] = n.as_slice() {
            (self.lush, self.ample, self.thirst) = (grow - 1.0, harvest - 1.0, fuel - 1.0);
        }
    }
    #[func]
    fn set_recipe(&mut self, id: i64, r: i64) {
        if let Some(m) = self.mach(id) {
            let m = &mut self.m[m];
            m.recipe = r as i32;
            m.busy = false;
            m.acc = 0.0;
            m.luck = 0.0;
            (m.now, m.best, m.mean, m.ticks) = (0.0, 0.0, 0.0, 0.0);
            m.inv.iter_mut().for_each(|v| *v = 0);
        }
    }
    #[func]
    fn inv(&self, id: i64) -> PackedInt32Array {
        self.mach(id).map_or(PackedInt32Array::new(), |m| PackedInt32Array::from(self.m[m].inv.clone()))
    }
    #[func]
    fn out(&self, id: i64) -> PackedInt32Array {
        self.mach(id).map_or(PackedInt32Array::new(), |m| PackedInt32Array::from(self.m[m].out.clone()))
    }
    #[func]
    fn out_of(&self, id: i64, item: i64) -> i64 {
        self.mach(id).map_or(0, |m| self.m[m].out[item as usize] as i64)
    }
    #[func]
    fn put_inv(&mut self, id: i64, item: i64, n: i64) {
        if let Some(m) = self.mach(id) {
            self.m[m].inv[item as usize] += n as i32;
            self.m[m].total += n as i32;
        }
    }
    #[func]
    fn put_out(&mut self, id: i64, item: i64, n: i64) {
        if let Some(m) = self.mach(id) {
            self.m[m].out[item as usize] += n as i32;
        }
    }
    #[func]
    fn put_belt(&mut self, id: i64, item: i64, prog: f32) {
        if let Some(&s) = self.slot_of.get(&id) {
            self.b[s as usize].item = item as u8;
            self.b[s as usize].prog = prog;
        }
    }
    /// Into a store, no more than it has room for. Says how many went in.
    #[func]
    fn give(&mut self, id: i64, item: i64, n: i64) -> i64 {
        let Some(m) = self.mach(id) else { return 0 };
        let m = &mut self.m[m];
        if item < 1 || item as usize >= m.inv.len() {
            return 0;
        }
        let n = n.clamp(0, (m.cap - m.total).max(0) as i64);
        m.inv[item as usize] += n as i32;
        m.total += n as i32;
        n
    }
    /// Out of a store. -1 takes whatever there is, the first kind first. Says how many came out.
    #[func]
    fn fetch(&mut self, id: i64, item: i64, n: i64) -> i64 {
        let Some(m) = self.mach(id) else { return 0 };
        let m = &mut self.m[m];
        let mut left = n.max(0) as i32;
        for k in 1..m.inv.len() {
            if item == -1 || item == k as i64 {
                let q = m.inv[k].clamp(0, left);
                m.inv[k] -= q;
                m.total -= q;
                left -= q;
            }
        }
        n.max(0) - left as i64
    }
    #[func]
    fn set_inv(&mut self, id: i64, v: PackedInt32Array) {
        if let Some(m) = self.mach(id) {
            self.m[m].inv = dict_vec(&v, self.items);
            self.m[m].total = v.as_slice().iter().sum();
        }
    }
    #[func]
    fn set_out(&mut self, id: i64, v: PackedInt32Array) {
        if let Some(m) = self.mach(id) {
            self.m[m].out = dict_vec(&v, self.items);
        }
    }
    /// Defence that is led a stream, see `Data.SUPPLY`: how much it has, in pieces, what is burning included.
    #[func]
    fn supply(&self, id: i64) -> f32 {
        self.mach(id).map_or(0.0, |m| {
            let m = &self.m[m];
            m.inv[m.burn as usize] as f32 + (m.timer.max(0.0) * m.rate / 60.0)
        })
    }
    /// So many seconds with an enemy in reach: it burns what it holds. False: it had nothing.
    #[func]
    fn burn(&mut self, id: i64, seconds: f32) -> bool {
        let Some(m) = self.mach(id) else { return false };
        let m = &mut self.m[m];
        let it = m.burn as usize;
        if it == 0 || m.rate <= 0.0 {
            return false;
        }
        if m.timer <= 0.0 && m.inv[it] > 0 {
            m.inv[it] -= 1;
            m.timer += 60.0 / m.rate;
        }
        if m.timer <= 0.0 {
            return false;
        }
        m.timer -= seconds;
        true
    }
    /// Conveyor contents as (item, progress).
    #[func]
    fn belt_state(&self, id: i64) -> Vector2 {
        self.slot_of
            .get(&id)
            .map_or(Vector2::ZERO, |&s| Vector2::new(self.b[s as usize].item as f32, self.b[s as usize].prog))
    }
    /// Everything a save needs, in one call. Conveyors: ids, items, progress. Machines: ids, goods in, goods out (`items` numbers each), five state numbers each.
    #[func]
    fn snapshot(&self) -> VarArray {
        let (mut bi, mut bs, mut mi, mut inv, mut out, mut st) =
            (Vec::new(), Vec::new(), Vec::new(), Vec::new(), Vec::new(), Vec::new());
        for i in 0..self.b.len() {
            if !self.live[i] || self.b[i].kind == Kind::Rail {
                continue;
            }
            if self.mach_of[i] == NONE {
                bi.push(self.id_of[i]);
                bs.push(Vector2::new(self.b[i].item as f32, self.b[i].prog));
                continue;
            }
            let m = &self.m[self.mach_of[i] as usize];
            mi.push(self.id_of[i]);
            inv.extend_from_slice(&m.inv);
            out.extend_from_slice(&m.out);
            st.extend_from_slice(&[m.busy as i32 as f32, m.acc, m.timer, m.idle, m.rr as f32]);
        }
        varray![
            &PackedInt64Array::from(bi),
            &PackedVector2Array::from(bs),
            &PackedInt64Array::from(mi),
            &PackedInt32Array::from(inv),
            &PackedInt32Array::from(out),
            &PackedFloat32Array::from(st)
        ]
    }
    /// Save data: [busy, progress, burn timer, idle, round robin].
    #[func]
    fn mstate(&self, id: i64) -> PackedFloat32Array {
        self.mach(id).map_or(PackedFloat32Array::new(), |m| {
            let m = &self.m[m];
            PackedFloat32Array::from(vec![m.busy as i32 as f32, m.acc, m.timer, m.idle, m.rr as f32])
        })
    }
    #[func]
    fn set_mstate(&mut self, id: i64, v: PackedFloat32Array) {
        if v.len() < 5 {
            return;
        }
        if let Some(m) = self.mach(id) {
            let (v, m) = (v.as_slice(), &mut self.m[m]);
            m.busy = v[0] > 0.5;
            m.acc = v[1];
            m.timer = v[2];
            m.idle = v[3];
            m.rr = v[4] as u32;
        }
    }
    /// [active, progress, idle seconds, burn timer]
    #[func]
    fn status(&self, id: i64) -> Vector4 {
        self.mach(id).map_or(Vector4::ZERO, |m| {
            let m = &self.m[m];
            Vector4::new(m.active as i32 as f32, m.acc, m.idle, m.timer)
        })
    }
    #[func]
    fn belt_count(&mut self) -> i64 {
        if self.topo {
            self.rebuild();
        }
        self.order.len() as i64
    }
    #[func]
    fn made_all(&self) -> PackedInt64Array {
        PackedInt64Array::from(self.made.clone())
    }
    #[func]
    fn load_made(&mut self, v: PackedInt64Array) {
        self.made = v.to_vec();
        self.made.resize(self.items, 0);
    }

    /// One fixed step. `storage` is company storage by item index; the updated copy is returned. `sold` is read with take_sold().
    #[func]
    fn tick(
        &mut self,
        dt: f32,
        stock: PackedInt32Array,
        cap: i64,
        boost: f32,
        storm: f32,
        sun: f32,
        drill: f32,
    ) -> PackedInt32Array {
        self.step(dt, dict_vec(&stock, self.items), cap, boost, storm, sun, drill);
        PackedInt32Array::from(self.storage.clone())
    }
    #[func]
    fn take_sold(&mut self) -> PackedInt32Array {
        let v = std::mem::replace(&mut self.sold, vec![0; self.items]);
        if v.iter().all(|&n| n == 0) {
            PackedInt32Array::new()
        } else {
            PackedInt32Array::from(v)
        }
    }
    /// Two bytes per conveyor in processing order: item, progress. This is what goes over the wire.
    #[func]
    fn belt_bytes(&mut self) -> PackedByteArray {
        if self.topo {
            self.rebuild();
        }
        let mut v = Vec::with_capacity(self.order.len() * 2);
        for &s in &self.order {
            let b = &self.b[s as usize];
            v.push(b.item);
            v.push((b.prog * 255.0) as u8);
        }
        PackedByteArray::from(v)
    }
    /// Conveyor ids in the same order as belt_bytes().
    #[func]
    fn belt_ids(&mut self) -> PackedInt32Array {
        if self.topo {
            self.rebuild();
        }
        PackedInt32Array::from(self.order.iter().map(|&s| self.id_of[s as usize] as i32).collect::<Vec<_>>())
    }
    /// Machines that have stood still for a while and why, as [id, reason]: an item number it waits for, -1 no room for what it
    /// makes, -2 nothing leads away from it, -3 nothing chosen, -4 the stores keep the rest, -5 the ground is empty, -6 no life in the land, -7 it rests in winter.
    #[func]
    fn stuck(&self) -> PackedInt32Array {
        let mut r = vec![];
        for m in &self.m {
            if m.active || m.still < 4.0 || m.stands() {
                continue;
            }
            let id = self.id_of[m.slot as usize] as i32;
            let k = self.b[m.slot as usize].kind;
            let why = match k {
                Kind::Crafter if m.recipe < 0 => -3,
                Kind::Crafter => {
                    let rc = &self.recipes[m.recipe as usize];
                    if let Some(q) = rc.input.iter().find(|q| self.no[q.0 as usize] || m.inv[q.0 as usize] < q.1) {
                        q.0 as i32
                    } else if m.outs.is_empty() {
                        -2
                    } else {
                        -1
                    }
                }
                Kind::Grower if m.pace <= 0.01 => -6,
                Kind::Grower if self.grows(m) <= 0.01 => -7,
                Kind::Grower => {
                    let rc = &self.recipes[m.recipe.max(0) as usize];
                    if let Some(q) = rc.input.iter().find(|q| self.no[q.0 as usize] || m.inv[q.0 as usize] < q.1) {
                        q.0 as i32
                    } else {
                        -1
                    }
                }
                Kind::Derrick if !m.outs.is_empty() && m.out[self.raw_item as usize] < 8 => -5,
                Kind::Miner | Kind::Derrick => {
                    if m.outs.is_empty() {
                        -2
                    } else {
                        -1
                    }
                }
                Kind::Port => {
                    if self.b[m.slot as usize].filter == 0 {
                        -3
                    } else if m.outs.is_empty() {
                        -2
                    } else if self.storage[self.b[m.slot as usize].filter as usize] <= m.cap {
                        -4
                    } else {
                        continue;
                    }
                }
                Kind::Pad => {
                    if m.outs.is_empty() && m.out[self.raw_item as usize] > 0 {
                        -2
                    } else {
                        continue;
                    }
                }
                Kind::Burner => m.burn as i32,
                _ => continue,
            };
            r.push(id);
            r.push(why);
        }
        PackedInt32Array::from(r)
    }
    /// Machines currently working, as a flat [id, active] list for client animation.
    #[func]
    fn active_ids(&self) -> PackedInt32Array {
        PackedInt32Array::from(
            self.m.iter().filter(|m| m.active).map(|m| self.id_of[m.slot as usize] as i32).collect::<Vec<_>>(),
        )
    }
}

// What of the above needs no engine, so that the tests below reach it.
impl NativeFactory {
    fn lay(&mut self, id: i64, k: Kind, x: i32, y: i32, rot: i64, n: &[f32]) {
        let nb = Bld {
            prog: 0.0,
            speed: n[1],
            next: NONE,
            link: NONE,
            from: NONE,
            x,
            y,
            kind: k,
            item: 0,
            rot: quarter(rot),
            filter: 0,
        };
        let s = if let Some(s) = self.free.pop() {
            self.b[s as usize] = nb;
            s
        } else {
            self.b.push(nb);
            self.id_of.push(0);
            self.entry.push(false);
            self.rrs.push(0);
            self.mach_of.push(NONE);
            self.live.push(false);
            self.slow.push(1.0);
            self.first.push(EVEN);
            self.pick.push(Pick::default());
            self.meter.push(Meter::default());
            self.b.len() as u32 - 1
        };
        let i = s as usize;
        self.slow[i] = 1.0;
        self.first[i] = EVEN;
        self.pick[i] = Pick::default();
        self.meter[i] = Meter::default();
        self.id_of[i] = id;
        self.live[i] = true;
        self.rrs[i] = 0;
        self.mach_of[i] = NONE;
        self.slot_of.insert(id, s);
        let sz = n[0] as i32;
        if !k.bare() {
            self.mach_of[i] = self.m.len() as u32;
            self.m.push(Mach {
                slot: s,
                size: sz,
                power: n[2],
                rate: n[3],
                cap: if k == Kind::Seller { 40 } else { n[4] as i32 },
                recipe: -1,
                product: n[5] as u8,
                burn: n[6] as u8,
                busy: false,
                active: false,
                rr: 0,
                acc: 0.0,
                timer: 0.0,
                idle: 0.0,
                still: 0.0,
                load: 1.0,
                inv: vec![0; self.items],
                out: vec![0; self.items],
                outs: vec![],
                total: 0,
                prey: n.get(7).copied().unwrap_or(1.0),
                lure: n.get(8).copied().unwrap_or(1.0),
                safe: n.get(9).is_some_and(|v| *v > 0.0),
                air: n.get(10).copied().unwrap_or(0.0),
                pace: 1.0,
                gift: 0.0,
                luck: 0.0,
                hinder: 1.0,
                want: vec![],
                now: 0.0,
                best: 0.0,
                mean: 0.0,
                ticks: 0.0,
                kw: 0.0,
                group: 1,
                raised: n.get(11).is_some_and(|v| *v > 0.0),
                yearly: n.get(12).copied().unwrap_or(0.0) as u8,
            });
        }
        for b in 0..sz {
            for a in 0..sz {
                self.tiles.insert((x + a, y + b), s);
            }
        }
        self.topo = true;
    }
    fn step(&mut self, dt: f32, stock: Vec<i32>, cap: i64, boost: f32, storm: f32, sun: f32, drill: f32) {
        if self.topo {
            self.rebuild();
        }
        self.storage = stock;
        self.cap = cap as i32;
        self.belts();
        self.power(dt, storm, sun);
        let spice = self.spice.clone();
        let raw = self.raw_item as usize;
        for mi in 0..self.m.len() {
            let slot = self.m[mi].slot as usize;
            if self.m[mi].stands() {
                let m = &mut self.m[mi];
                m.now = 0.0;
                m.count();
                continue;
            }
            let sat = self.power_to(mi);
            let fast = boost * if self.m[mi].raised { 1.0 + self.skill } else { 1.0 };
            let k = sat * fast;
            match self.b[slot].kind {
                Kind::Crafter => {
                    let m = &self.m[mi];
                    let quick = if m.rate > 0.0 { m.rate } else { 1.0 };
                    self.craft(mi, dt * k * m.go() * quick); // the first tier has no rate
                    let m = &mut self.m[mi];
                    let all = usize::try_from(m.recipe)
                        .ok()
                        .map(|r| &self.recipes[r])
                        .and_then(|r| r.output.first().map(|q| 60.0 / r.time * (q.1 as f32 + m.gift)))
                        .unwrap_or(0.0)
                        * fast
                        * quick;
                    m.best = all * m.pace.max(1.0);
                    m.now = if m.active { all * sat * m.go() } else { 0.0 };
                }
                Kind::Grower => {
                    let grows = self.grows(&self.m[mi]);
                    let many = self.brings(&self.m[mi]) as f32;
                    let f = self.m[mi].go() * grows;
                    if f > 0.01 {
                        self.craft(mi, dt * f);
                    } else {
                        for q in 0..self.items {
                            self.flush(mi, q as u8);
                        }
                        self.m[mi].active = false;
                    }
                    let m = &mut self.m[mi];
                    m.best = self.recipes[m.recipe.max(0) as usize]
                        .output
                        .first()
                        .map_or(0.0, |q| 60.0 / self.recipes[m.recipe.max(0) as usize].time * q.1 as f32)
                        * grows
                        * many;
                    m.now = if m.active { m.best * m.go() } else { 0.0 };
                } // it hurries for nobody. What is ripe goes away all the same
                Kind::Miner => {
                    let p = self.m[mi].product;
                    let m = &mut self.m[mi];
                    m.active = !m.outs.is_empty() && m.out[p as usize] < 5;
                    if m.active {
                        m.acc += m.rate / 60.0 * dt * k * m.go();
                    }
                    let all = m.rate * fast;
                    m.best = all * m.pace.max(1.0);
                    m.now = if m.active { all * sat * m.go() } else { 0.0 };
                    while m.acc >= 1.0 {
                        m.acc -= 1.0;
                        m.out[p as usize] += 1;
                        self.made[p as usize] += 1;
                        if p as usize == raw {
                            self.skimmed += 1;
                        }
                    }
                    self.flush(mi, p);
                }
                Kind::Derrick => {
                    let (x, y) = ((self.b[slot].x as f32 + 1.0) * 2.0, (self.b[slot].y as f32 + 1.0) * 2.0);
                    let m = &mut self.m[mi];
                    m.active = m.out[raw] < 8 && !m.outs.is_empty();
                    m.now = 0.0;
                    if m.best == 0.0 {
                        m.best = m.rate * fast * drill;
                    }
                    if m.active {
                        if let Some(sp) = &spice {
                            let mut sp = sp.clone();
                            let mut sp = sp.bind_mut();
                            let y_at = sp.yield_at(x, y);
                            m.best = m.rate * fast * drill * y_at;
                            let want = m.rate / 60.0 * dt * k * drill * m.hinder * y_at;
                            let got = sp.take_at(x, y, want, 20.0);
                            m.acc += got;
                            m.active = got > 0.0;
                            m.now = got / dt * 60.0;
                        }
                        while m.acc >= 1.0 {
                            m.acc -= 1.0;
                            m.out[raw] += 1;
                            self.pumped += 1;
                        }
                    }
                    self.flush(mi, raw as u8);
                }
                Kind::Pad => {
                    for _ in 0..self.m[mi].outs.len() {
                        if self.m[mi].out[raw] > 0 && self.emit(mi, raw as u8) {
                            self.m[mi].out[raw] -= 1;
                        } else {
                            break;
                        }
                    }
                }
                Kind::Crate => {
                    if self.m[mi].total > 0 {
                        for it in 1..self.items {
                            if self.m[mi].inv[it] > 0 && self.emit(mi, it as u8) {
                                self.m[mi].inv[it] -= 1;
                                self.m[mi].total -= 1;
                                break;
                            }
                        }
                    }
                }
                Kind::Stop => {
                    // 5 items a second in and as many out, so that chariots pay over distance and not next door. A higher tier has its rate
                    let m = &mut self.m[mi];
                    let q = if m.rate > 0.0 { m.rate } else { 5.0 };
                    m.acc = (m.acc + dt * q).min(2.0);
                    m.timer = (m.timer + dt * q).min(2.0);
                    while self.m[mi].timer >= 1.0 {
                        let Some(it) = (1..self.items).find(|&i| self.m[mi].inv[i] > 0) else { break };
                        if !self.emit(mi, it as u8) {
                            break;
                        }
                        let m = &mut self.m[mi];
                        m.inv[it] -= 1;
                        m.total -= 1;
                        m.timer -= 1.0;
                    }
                }
                Kind::Port => {
                    let f = self.b[slot].filter;
                    if f != 0 {
                        for _ in 0..self.m[mi].outs.len() {
                            if self.storage[f as usize] > self.m[mi].cap && self.emit(mi, f) {
                                self.storage[f as usize] -= 1;
                            } else {
                                break;
                            }
                        }
                    }
                }
                Kind::Seller => {
                    let items = self.items;
                    let m = &mut self.m[mi];
                    m.timer = (m.timer + dt * 10.0 * sat).min(4.0);
                    m.active = m.total > 0;
                    while m.timer >= 1.0 {
                        m.timer -= 1.0;
                        if m.total == 0 {
                            continue;
                        }
                        for q in 0..items {
                            let it = (m.rr as usize + q) % items;
                            if m.inv[it] > 0 {
                                m.inv[it] -= 1;
                                m.total -= 1;
                                m.rr = (it as u32 + 1) % items as u32;
                                self.sold[it] += 1;
                                self.used[it] += 1;
                                self.auto_sold += 1;
                                break;
                            }
                        }
                    }
                }
                _ => {}
            }
            let m = &mut self.m[mi];
            if m.active {
                m.still = 0.0;
            } else {
                m.still += dt;
            }
            m.count();
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const WATER: u8 = 1;
    const ORE: u8 = 2;
    const OUT: usize = 3;
    fn full() -> Mach {
        Mach { inv: vec![0, 10, 10, 0], out: vec![0; 4], hinder: 1.0, pace: 1.0, ..Default::default() }
    }
    fn takes(l: &[(u8, i32)]) -> Recipe {
        Recipe { time: 1.0, input: l.to_vec(), output: vec![(OUT as u8, 1)] }
    }
    #[test]
    fn forbid_stops_only_that() {
        let (wet, dry) = (takes(&[(ORE, 2), (WATER, 1)]), takes(&[(ORE, 2)]));
        let mut no = vec![false; 4];
        no[WATER as usize] = true;
        let mut m = full();
        assert!(!m.begin(&wet, &no, 0.1));
        assert!(!m.busy && !m.active && m.idle > 0.0);
        assert_eq!(m.inv, [0, 10, 10, 0], "keeps what it holds");
        let mut d = full();
        assert!(d.begin(&dry, &no, 0.1) && d.busy);
        assert_eq!(d.inv, [0, 10, 8, 0]);
        no[WATER as usize] = false;
        assert!(m.begin(&wet, &no, 0.1));
        assert_eq!(m.inv, [0, 9, 8, 0]);
        let mut f = full();
        f.out[OUT] = 4;
        assert!(!f.begin(&dry, &no, 0.1));
        assert_eq!(f.idle, 0.0, "no room is not hunger");
    }
    #[test]
    fn streams_fall_only_over_edges_of_the_clouds() {
        let c = crate::clouds::Clouds::new(7);
        let sky = c.tiles();
        let a = crate::clouds::ASIDE;
        assert!(c.cloud((a, 0)));
        assert_eq!(drop_of(&sky, (a, 0), (a + 1, 0)), None, "on cloud it waits");
        let e = (a..a + 64).find(|&x| !c.cloud((x, 0))).unwrap();
        assert_eq!(drop_of(&sky, (e - 1, 0), (e, 0)), Some((e - a, 0)));
        assert_eq!(drop_of(&sky, (a - 64, 3), (a - 65, 3)), Some((-65, 3)), "past the square too");
        assert_eq!(drop_of(&[], (e - 1, 0), (e, 0)), None);
        assert_eq!(drop_of(&sky, (5, 0), (6, 0)), None);
        assert_eq!(drop_of(&sky, (-a, 0), (1 - a, 0)), None);
        assert!(apart(a) && apart(-a) && !apart(512) && !apart(-512));
    }
    #[test]
    fn a_rod_gives_while_its_charge_lasts() {
        let mut m = Mach { power: 40.0, hinder: 0.5, ..Default::default() };
        assert_eq!(m.discharge(1.0), 0.0);
        assert!(!m.active);
        m.timer = 1.5;
        assert_eq!((m.discharge(1.0), m.discharge(1.0), m.discharge(1.0)), (20.0, 20.0, 0.0));
        assert!(!m.active && m.kw == 0.0);
        assert!(Kind::parse("rod") == Kind::Rod && !Kind::Rod.bare());
    }
    #[test]
    fn temple_takes_what_it_wants() {
        let mut m = Mach { inv: vec![0; 4], ..Default::default() };
        assert!(!m.brought(1), "nothing was asked for");
        m.want = vec![0, 2, 0, -3];
        assert!(m.brought(1) && m.brought(1) && !m.brought(1) && !m.brought(2) && !m.brought(3) && !m.brought(99));
        assert_eq!((m.inv, m.total, m.want), (vec![0, 2, 0, 0], 2, vec![0, 0, 0, -3]));
    }

    // ---- a small world to build in: tiles, conveyors and machines of size 1 unless said
    const N: usize = 5;
    const IRON: u8 = 1;
    const COAL: u8 = 2;
    const NAIL: u8 = 3;
    const EAST: i64 = 0;
    const SOUTH: i64 = 1;
    const WEST: i64 = 2;
    const NORTH: i64 = 3;
    fn world() -> NativeFactory {
        NativeFactory {
            items: N,
            sat: 1.0,
            share: [1.0; 3],
            storage: vec![0; N],
            no: vec![false; N],
            made: vec![0; N],
            sold: vec![0; N],
            used: vec![0; N],
            recipes: vec![Recipe { time: 1.0, input: vec![(IRON, 2), (COAL, 1)], output: vec![(NAIL, 3)] }],
            ..Default::default()
        }
    }
    fn put_up(
        f: &mut NativeFactory,
        id: i64,
        kind: &str,
        x: i32,
        y: i32,
        rot: i64,
        size: i32,
        power: f32,
        rate: f32,
        cap: i32,
    ) {
        f.lay(id, Kind::parse(kind), x, y, rot, &[size as f32, 1.0, power, rate, cap as f32, 0.0, COAL as f32]);
    }
    fn stream(f: &mut NativeFactory, id: i64, kind: &str, x: i32, y: i32, rot: i64) {
        put_up(f, id, kind, x, y, rot, 1, 0.0, 0.0, 0);
    }
    fn belt(f: &mut NativeFactory, id: i64, x: i32, y: i32, rot: i64) {
        stream(f, id, "belt", x, y, rot);
    }
    fn machine(f: &mut NativeFactory, id: i64, kind: &str, x: i32, y: i32) {
        put_up(f, id, kind, x, y, 0, 1, 0.0, 0.0, 10);
    }
    fn slot(f: &NativeFactory, id: i64) -> u32 {
        f.slot_of[&id]
    }
    fn on(f: &NativeFactory, id: i64) -> u8 {
        f.b[slot(f, id) as usize].item
    }
    fn mm(f: &mut NativeFactory, id: i64) -> &mut Mach {
        let m = f.mach(id).unwrap();
        &mut f.m[m]
    }
    /// Puts something on a stream as if it came from nowhere, then lets the conveyors go round.
    fn lay_on(f: &mut NativeFactory, id: i64, item: u8) {
        f.put_belt(id, item as i64, 0.0);
    }
    fn turn(f: &mut NativeFactory) {
        if f.topo {
            f.rebuild();
        }
        f.belts();
    }
    fn take(f: &mut NativeFactory, id: i64, item: u8) -> bool {
        if f.topo {
            f.rebuild();
        }
        let s = slot(f, id);
        f.accept(s, item, NONE)
    }

    #[test]
    fn a_belt_carries_one_tile_in_as_many_ticks_as_its_speed_asks() {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        belt(&mut f, 2, 1, 0, EAST);
        f.b[0].speed = 0.5;
        lay_on(&mut f, 1, IRON);
        turn(&mut f);
        assert_eq!((on(&f, 1), on(&f, 2)), (IRON, 0));
        turn(&mut f);
        assert_eq!((on(&f, 1), on(&f, 2)), (0, IRON));
    }

    #[test]
    fn a_full_line_moves_as_one() {
        let mut f = world();
        for i in 0..4 {
            belt(&mut f, i + 1, i as i32, 0, EAST);
        }
        for i in 0..3 {
            lay_on(&mut f, i + 1, IRON + i as u8);
        }
        turn(&mut f);
        assert_eq!([on(&f, 1), on(&f, 2), on(&f, 3), on(&f, 4)], [0, IRON, IRON + 1, IRON + 2]);
    }

    #[test]
    fn a_blocked_line_stands_and_loses_nothing() {
        let mut f = world();
        for i in 0..3 {
            belt(&mut f, i + 1, i as i32, 0, EAST);
            lay_on(&mut f, i + 1, IRON + i as u8);
        }
        for _ in 0..5 {
            turn(&mut f);
        }
        assert_eq!([on(&f, 1), on(&f, 2), on(&f, 3)], [IRON, IRON + 1, IRON + 2]);
        assert!(!take(&mut f, 1, IRON), "a conveyor holds one thing");
    }

    #[test]
    fn a_stream_that_is_hindered_to_nothing_stands() {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        belt(&mut f, 2, 1, 0, EAST);
        lay_on(&mut f, 1, IRON);
        f.hinder(1, 0.0);
        for _ in 0..5 {
            turn(&mut f);
        }
        assert_eq!(on(&f, 1), IRON);
        f.hinder(1, 0.5);
        turn(&mut f);
        assert_eq!(on(&f, 2), 0);
        turn(&mut f);
        assert_eq!(on(&f, 2), IRON);
    }

    #[test]
    fn two_conveyors_head_to_head_hand_nothing_back() {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        belt(&mut f, 2, 1, 0, WEST);
        lay_on(&mut f, 1, IRON);
        for _ in 0..3 {
            turn(&mut f);
        }
        assert_eq!((on(&f, 1), on(&f, 2)), (IRON, 0));
    }

    /// A conveyor going east through (1, 0), fed from the west (id 1) and from the south (id 3).
    fn a_junction() -> NativeFactory {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        belt(&mut f, 2, 1, 0, EAST);
        belt(&mut f, 3, 1, 1, NORTH);
        f
    }

    #[test]
    fn the_side_that_comes_first_goes_first() {
        for (side, winner) in [(1, COAL), (2, IRON)] {
            let mut f = a_junction();
            f.set_first(2, side);
            lay_on(&mut f, 1, IRON);
            lay_on(&mut f, 3, COAL);
            turn(&mut f);
            assert_eq!(on(&f, 2), winner, "side {side}");
        }
        let mut f = a_junction();
        f.set_first(2, 1);
        lay_on(&mut f, 1, IRON);
        turn(&mut f);
        assert_eq!(on(&f, 2), IRON, "nothing waits there, so nobody is held up");
    }

    /// A splitter at (1, 0) fed from the west, with ways out to the east, south and north (ids 3, 4, 5).
    fn a_splitter() -> NativeFactory {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        stream(&mut f, 2, "splitter", 1, 0, EAST);
        belt(&mut f, 3, 2, 0, EAST);
        belt(&mut f, 4, 1, 1, SOUTH);
        belt(&mut f, 5, 1, -1, NORTH);
        f
    }
    /// Sends one thing into the splitter and says which way out it took, clearing it again.
    fn through(f: &mut NativeFactory) -> i64 {
        lay_on(f, 1, IRON);
        turn(f);
        assert_eq!(on(f, 2), IRON);
        turn(f);
        let out = [3, 4, 5].into_iter().find(|&i| on(f, i) != 0).unwrap_or(0);
        for i in [3, 4, 5] {
            lay_on(f, i, 0);
        }
        out
    }

    #[test]
    fn a_splitter_takes_turns_among_its_ways_out_and_never_sends_back() {
        let mut f = a_splitter();
        assert_eq!([through(&mut f), through(&mut f), through(&mut f), through(&mut f)], [3, 4, 5, 3]);
        assert_eq!(on(&f, 1), 0);
    }

    #[test]
    fn the_first_exit_of_a_splitter_takes_everything_it_can() {
        let mut f = a_splitter();
        f.set_first(2, 1);
        assert_eq!([through(&mut f), through(&mut f)], [4, 4]);
        f.hinder(4, 0.0);
        lay_on(&mut f, 4, COAL);
        let o = through(&mut f);
        assert!(o == 3 || o == 5, "a standing exit holds nothing up, it went to {o}");
    }

    #[test]
    fn a_sorter_sends_its_pick_straight_on_and_the_rest_to_the_sides_in_turn() {
        let mut f = world();
        belt(&mut f, 1, 0, 0, EAST);
        stream(&mut f, 2, "sorter", 1, 0, EAST);
        belt(&mut f, 3, 2, 0, EAST);
        belt(&mut f, 4, 1, 1, SOUTH);
        belt(&mut f, 5, 1, -1, NORTH);
        let send = |f: &mut NativeFactory, item| {
            lay_on(f, 1, item);
            turn(f);
            turn(f);
            let out = [3, 4, 5].into_iter().find(|&i| on(f, i) != 0).unwrap_or(0);
            for i in [3, 4, 5] {
                lay_on(f, i, 0);
            }
            out
        };
        let s = slot(&f, 2) as usize;
        f.pick[s] = Pick { these: 1 << IRON, but: false };
        assert_eq!(
            [send(&mut f, IRON), send(&mut f, COAL), send(&mut f, COAL), send(&mut f, COAL), send(&mut f, IRON)],
            [3, 4, 5, 4, 3]
        );
        let s = slot(&f, 2) as usize;
        f.pick[s].but = true;
        assert_eq!((send(&mut f, NAIL), send(&mut f, IRON) != 3), (3, true), "all but these");
    }

    #[test]
    fn a_burrow_reaches_at_most_six_tiles_to_one_facing_the_same_way() {
        for (far, rot, paired) in [(6, EAST, true), (7, EAST, false), (3, SOUTH, false)] {
            let mut f = world();
            stream(&mut f, 1, "tunnel", 0, 0, EAST);
            stream(&mut f, 2, "tunnel", far, 0, rot);
            f.rebuild();
            assert_eq!(f.b[0].link == slot(&f, 2), paired, "{far} tiles, turned {rot}");
        }
    }

    #[test]
    fn what_goes_into_a_burrow_comes_out_at_its_far_end_and_nowhere_else_goes_in() {
        let mut f = world();
        stream(&mut f, 1, "tunnel", 0, 0, EAST);
        stream(&mut f, 2, "tunnel", 3, 0, EAST);
        belt(&mut f, 3, 4, 0, EAST);
        assert!(!take(&mut f, 2, COAL), "the far end is no way in");
        lay_on(&mut f, 1, IRON);
        turn(&mut f);
        assert_eq!(on(&f, 2), IRON);
        turn(&mut f);
        assert_eq!(on(&f, 3), IRON);
    }

    #[test]
    fn a_hoist_goes_up_from_the_caverns_to_the_same_tile_in_the_garden() {
        let mut f = world();
        let a = crate::caverns::ASIDE;
        stream(&mut f, 1, "hoist", 5, 0, EAST);
        stream(&mut f, 2, "hoist", a + 5, 0, EAST);
        belt(&mut f, 3, 6, 0, EAST);
        lay_on(&mut f, 2, IRON);
        turn(&mut f);
        assert_eq!((on(&f, 1), on(&f, 2)), (IRON, 0));
        turn(&mut f);
        assert_eq!(on(&f, 3), IRON);
    }

    #[test]
    fn a_crafter_takes_only_what_its_recipe_asks_for_and_three_pieces_ahead() {
        let mut f = world();
        machine(&mut f, 1, "crafter", 0, 0);
        assert!(!take(&mut f, 1, IRON), "nothing is chosen");
        f.set_recipe(1, 0);
        assert!(!take(&mut f, 1, NAIL));
        for _ in 0..6 {
            assert!(take(&mut f, 1, IRON));
        }
        assert!(!take(&mut f, 1, IRON), "three times the two it needs");
        for _ in 0..4 {
            assert!(take(&mut f, 1, COAL));
        }
        assert!(!take(&mut f, 1, COAL), "never fewer than four");
    }

    #[test]
    fn a_full_chest_takes_nothing_more_and_neither_does_a_full_store() {
        let mut f = world();
        put_up(&mut f, 1, "crate", 0, 0, 0, 1, 0.0, 0.0, 2);
        machine(&mut f, 2, "hub", 3, 0);
        f.cap = 1;
        assert!(take(&mut f, 1, IRON) && take(&mut f, 1, COAL) && !take(&mut f, 1, IRON));
        assert_eq!(mm(&mut f, 1).inv, [0, 1, 1, 0, 0]);
        assert!(take(&mut f, 2, IRON) && !take(&mut f, 2, IRON));
        assert!(take(&mut f, 2, COAL), "the store's room is for each kind");
        assert_eq!(f.storage, [0, 1, 1, 0, 0]);
    }

    #[test]
    fn a_burning_bush_takes_only_its_fuel_and_no_more_than_twenty() {
        let mut f = world();
        machine(&mut f, 1, "burner", 0, 0);
        assert!(!take(&mut f, 1, IRON));
        for _ in 0..20 {
            assert!(take(&mut f, 1, COAL));
        }
        assert!(!take(&mut f, 1, COAL));
    }

    #[test]
    fn a_chariot_stop_takes_only_from_its_left_and_only_what_it_asks_for() {
        let mut f = world();
        put_up(&mut f, 1, "stop", 1, 1, EAST, 1, 0.0, 0.0, 10);
        belt(&mut f, 2, 1, 0, SOUTH);
        belt(&mut f, 3, 0, 1, EAST);
        mm(&mut f, 1).acc = 2.0;
        f.rebuild();
        let (s, north, west) = (slot(&f, 1), slot(&f, 2), slot(&f, 3));
        assert!(!f.accept(s, IRON, west) && !f.accept(s, IRON, NONE));
        assert!(f.accept(s, IRON, north));
        f.set_filter(1, COAL as i64);
        assert!(!f.accept(s, IRON, north));
        assert!(f.accept(s, COAL, north));
        assert!(!f.accept(s, COAL, north), "it had time for two");
    }

    #[test]
    fn a_stretch_ends_where_streams_join() {
        let mut f = a_junction();
        belt(&mut f, 4, 2, 0, EAST);
        belt(&mut f, 5, -1, 0, EAST);
        f.rebuild();
        let s = |f: &NativeFactory, i| slot(f, i);
        assert_eq!(f.feeders(s(&f, 2)), (2, NONE));
        assert_eq!(f.feeders(s(&f, 4)), (1, s(&f, 2)));
        assert_eq!(f.stretch(s(&f, 5)), [s(&f, 5), s(&f, 1)], "it stops before the junction");
        assert_eq!(f.stretch(s(&f, 4)), [s(&f, 4), s(&f, 2)], "and begins at it");
    }

    #[test]
    fn what_a_machine_makes_goes_out_by_each_way_in_turn_and_the_rest_stays() {
        let mut f = world();
        machine(&mut f, 1, "crafter", 0, 0);
        belt(&mut f, 2, 1, 0, EAST);
        belt(&mut f, 3, 0, 1, SOUTH);
        belt(&mut f, 4, -1, 0, EAST);
        f.rebuild();
        let m = f.mach(1).unwrap();
        assert_eq!(f.m[m].outs, [slot(&f, 2), slot(&f, 3)], "the one that leads into it takes nothing");
        assert!(f.emit(m, IRON));
        assert_eq!(on(&f, 2), IRON);
        lay_on(&mut f, 2, 0);
        assert!(f.emit(m, COAL));
        assert_eq!((on(&f, 2), on(&f, 3)), (0, COAL), "the other way is next, though the first is free again");
        lay_on(&mut f, 2, IRON);
        f.m[m].out[NAIL as usize] = 3;
        f.flush(m, NAIL);
        assert_eq!(f.m[m].out[NAIL as usize], 3);
        lay_on(&mut f, 2, 0);
        f.flush(m, NAIL);
        assert_eq!((on(&f, 2), f.m[m].out[NAIL as usize]), (NAIL, 2));
    }

    #[test]
    fn a_craft_uses_its_inputs_at_the_start_and_gives_its_output_at_the_end() {
        let mut f = world();
        machine(&mut f, 1, "crafter", 0, 0);
        f.set_recipe(1, 0);
        f.put_inv(1, IRON as i64, 2);
        f.put_inv(1, COAL as i64, 1);
        let m = f.mach(1).unwrap();
        f.craft(m, 0.75);
        assert_eq!((f.used[IRON as usize], f.used[COAL as usize], f.made[NAIL as usize]), (2, 1, 0));
        assert_eq!(f.m[m].inv, [0; N]);
        f.craft(m, 0.75);
        assert_eq!((f.m[m].out[NAIL as usize], f.made[NAIL as usize], f.m[m].busy), (3, 3, false));
        assert!((f.m[m].acc - 0.5).abs() < 1e-6, "what was too long counts for the next");
    }

    #[test]
    fn the_gift_of_the_land_adds_one_in_so_many_crafts() {
        let mut f = world();
        machine(&mut f, 1, "crafter", 0, 0);
        f.set_recipe(1, 0);
        f.put_inv(1, IRON as i64, 4);
        f.put_inv(1, COAL as i64, 2);
        let m = f.mach(1).unwrap();
        f.m[m].gift = 0.5;
        f.craft(m, 1.0);
        assert_eq!(f.m[m].out[NAIL as usize], 3);
        f.craft(m, 1.0);
        assert_eq!((f.m[m].out[NAIL as usize], f.made[NAIL as usize]), (7, 7));
    }

    #[test]
    fn a_crafter_with_no_room_for_what_it_makes_begins_nothing() {
        let mut f = world();
        put_up(&mut f, 1, "crafter", 0, 0, 0, 1, 0.0, 0.0, 2);
        f.set_recipe(1, 0);
        f.put_inv(1, IRON as i64, 2);
        f.put_inv(1, COAL as i64, 1);
        f.put_out(1, NAIL as i64, 6);
        let m = f.mach(1).unwrap();
        f.craft(m, 2.0);
        assert_eq!(
            (f.m[m].out[NAIL as usize], f.used[IRON as usize], f.m[m].busy),
            (6, 0, false),
            "room is twice a piece"
        );
        f.put_out(1, NAIL as i64, -1);
        f.craft(m, 2.0);
        assert_eq!(f.m[m].out[NAIL as usize], 8);
    }

    #[test]
    fn a_double_harvest_is_not_heaped_over_the_room_there_is() {
        let mut f = world();
        put_up(&mut f, 1, "grower", 0, 0, 0, 1, 0.0, 0.0, 10);
        f.set_recipe(1, 0);
        f.put_inv(1, IRON as i64, 2);
        f.put_inv(1, COAL as i64, 1);
        f.put_out(1, NAIL as i64, 5);
        mm(&mut f, 1).yearly = 1;
        f.ample = 1.0;
        let m = f.mach(1).unwrap();
        f.craft(m, 1.0);
        assert_eq!(f.m[m].out[NAIL as usize], 10, "six would be the harvest, five fit");
    }

    #[test]
    fn the_year_speeds_fields_and_hives_doubles_the_fields_harvest_and_hurries_the_bushes() {
        let mut f = world();
        (f.lush, f.ample, f.thirst) = (0.5, 1.0, 0.25);
        let all = [0u8, 1, 2, 3].map(|yearly| {
            let m = Mach { yearly, ..Default::default() };
            (f.grows(&m), f.brings(&m), f.eats(&m))
        });
        assert_eq!(all, [(1.0, 1, 1.0), (1.5, 2, 1.0), (1.5, 1, 1.0), (1.0, 1, 1.25)]);
    }

    #[test]
    fn power_goes_to_the_first_group_first() {
        let mut f = world();
        put_up(&mut f, 1, "solar", 0, 0, 0, 1, 10.0, 0.0, 0);
        for (id, x) in [(2, 2), (3, 4), (4, 6)] {
            put_up(&mut f, id, "turret", x, 0, 0, 1, -8.0, 0.0, 0);
        }
        f.set_group(2, 0);
        f.set_group(3, 1);
        f.set_group(4, 2);
        f.power(0.1, 0.0, 1.0);
        assert_eq!(f.share, [1.0, 0.25, 0.0]);
        assert_eq!((f.gen_kw, f.draw_kw), (10.0, 24.0));
        let at = |f: &NativeFactory, id| f.power_to(f.mach(id).unwrap());
        assert_eq!((at(&f, 2), at(&f, 3), at(&f, 4)), (1.0, 0.25, FLOOR), "nothing stands quite still");
        assert!((f.sat - 10.0 / 24.0).abs() < 1e-6);
    }

    #[test]
    fn a_crafter_at_rest_asks_for_a_fifth() {
        let mut f = world();
        put_up(&mut f, 1, "crafter", 0, 0, 0, 1, -10.0, 0.0, 0);
        f.power(0.1, 0.0, 1.0);
        assert_eq!(f.draw_kw, 2.0);
        assert_eq!(f.sat, FLOOR);
        mm(&mut f, 1).active = true;
        f.power(0.1, 0.0, 1.0);
        assert_eq!(f.draw_kw, 10.0);
        f.draw_by(1.5);
        mm(&mut f, 1).active = true;
        f.power(0.1, 0.0, 1.0);
        assert_eq!(f.draw_kw, 15.0);
    }

    #[test]
    fn a_storm_drives_the_wind_and_the_sun_the_sunflower() {
        let mut f = world();
        put_up(&mut f, 1, "wind", 0, 0, 0, 1, 10.0, 0.0, 0);
        put_up(&mut f, 2, "solar", 2, 0, 0, 1, 10.0, 0.0, 0);
        f.power(0.1, 1.0, 0.5);
        assert_eq!((mm(&mut f, 1).kw, mm(&mut f, 2).kw, f.gen_kw), (18.0, 5.0, 23.0));
        f.hinder(1, 0.0);
        f.power(0.1, 1.0, 0.5);
        assert_eq!(f.gen_kw, 5.0);
    }

    #[test]
    fn a_burning_bush_burns_one_piece_for_its_time_and_slower_when_little_is_asked() {
        let mut f = world();
        put_up(&mut f, 1, "burner", 0, 0, 0, 1, 20.0, 6.0, 0);
        f.put_inv(1, COAL as i64, 2);
        f.power(1.0, 0.0, 1.0);
        assert_eq!((f.gen_kw, f.used[COAL as usize], mm(&mut f, 1).inv[COAL as usize]), (20.0, 1, 1));
        assert_eq!(mm(&mut f, 1).timer, 9.0, "ten seconds a piece, a full second of it");
        mm(&mut f, 1).load = 0.0;
        f.power(1.0, 0.0, 1.0);
        assert!((mm(&mut f, 1).timer - 8.85).abs() < 1e-5, "{}", mm(&mut f, 1).timer);
    }

    #[test]
    fn a_step_moves_from_a_chest_onto_the_stream_and_from_the_stream_into_the_stores() {
        let mut f = world();
        machine(&mut f, 1, "crate", 0, 0);
        belt(&mut f, 2, 1, 0, EAST);
        machine(&mut f, 3, "hub", 2, 0);
        f.put_inv(1, IRON as i64, 1);
        f.step(0.1, vec![0; N], 5, 1.0, 0.0, 1.0, 1.0);
        assert_eq!((on(&f, 2), mm(&mut f, 1).total, f.storage[IRON as usize]), (IRON, 0, 0));
        f.step(0.1, vec![0; N], 5, 1.0, 0.0, 1.0, 1.0);
        assert_eq!((on(&f, 2), f.storage[IRON as usize]), (0, 1));
    }

    #[test]
    fn an_even_flow_reads_the_same_at_every_moment() {
        let mut m = Meter::default();
        for now in (10..=2000).step_by(10) {
            m.came = now - 4;
            m.pass(now, IRON);
        }
        for now in [2000, 2003, 2010] {
            let (rate, full) = m.read(now, false);
            assert!((rate - 0.1).abs() < 1e-3, "{now}: {rate}");
            assert!((full - 0.4).abs() < 0.01, "{now}: {full}");
        }
        assert!(m.read(2100, false).0 < 0.05, "a stream that stopped reads less and less");
        assert_eq!(m.read(2301, false), (0.0, 0.0));
        assert_eq!(m.read(2301, true), (0.0, 1.0));
        m.pass(2400, IRON);
        assert!(m.rate < 0.0, "after so long it starts anew");
    }

    #[test]
    fn the_mean_of_a_machine_is_exact_at_first_and_later_follows_the_last_two_hundred_ticks() {
        let mut m = Mach::default();
        for v in [10.0, 20.0, 60.0] {
            m.now = v;
            m.count();
        }
        assert!((m.mean - 30.0).abs() < 1e-4);
        m.now = 30.0;
        for _ in 0..997 {
            m.count();
        }
        m.now = 230.0;
        m.count();
        assert!((m.mean - 31.0).abs() < 1e-3, "{}", m.mean);
    }

    #[test]
    fn machines_are_found_by_their_side_across_squares() {
        let mut b = Blocks::default();
        b.fill([[15.0, 15.0, 2.0], [40.0, 15.0, 1.0]].into_iter());
        assert_eq!(b.near(19.0, 15.0, 3.0), Some((2.0, [15.0, 15.0])));
        assert_eq!(b.near(19.0, 15.0, 2.0), None, "within means nearer than");
        assert_eq!(b.near(30.0, 15.0, 20.0), Some((9.0, [40.0, 15.0])));
        b.fill(std::iter::empty());
        assert_eq!(b.near(15.0, 15.0, 5.0), None);
    }

    #[test]
    fn a_wall_stands_between_two_tiles_and_only_on_its_floor() {
        let mut f = world();
        f.add_wall(7, 1, 0, false, 0.0);
        let (a, b) = ([1.5, 0.5], [2.5, 0.5]);
        assert_eq!(f.wall_between(a, b, 0.0), Some(7));
        assert_eq!(f.wall_between(b, a, 0.0), Some(7));
        assert_eq!(f.wall_between(a, [1.5, 1.5], 0.0), None, "the same tile");
        assert_eq!(f.wall_between([1.5, 2.5], [2.5, 2.5], 0.0), None, "the next row has none");
        assert_eq!(f.wall_between([1.5, 1.5], [2.5, 2.5], 0.0), Some(7), "nor does a step across the corner get past");
        assert_eq!(f.wall_between(a, b, ROOM_H + 0.1), None);
        assert_eq!(f.wall_between(a, b, -2.1), None);
        f.drop_wall(7);
        assert_eq!(f.wall_between(a, b, 0.0), None);
    }

    #[test]
    fn a_step_across_a_corner_meets_the_walls_on_its_way_and_no_others() {
        // One step crosses the line z = 2 first, the other x = 2. (1, 1) is the tile both end on.
        let (down_first, side_first) = (([1.9, 1.95], [2.05, 2.1]), ([1.95, 1.9], [2.1, 2.05]));
        for (x, y, north, stops_down, stops_side) in [
            (1, 1, false, true, false),
            (0, 1, true, true, false),
            (1, 0, false, false, true),
            (1, 1, true, false, true),
        ] {
            let mut f = world();
            f.add_wall(7, x, y, north, 0.0);
            let met = |(a, b): ([f32; 2], [f32; 2])| {
                (f.wall_between(a, b, 0.0).is_some(), f.wall_between(b, a, 0.0).is_some())
            };
            assert_eq!(met(down_first), (stops_down, stops_down), "wall {x}, {y}, north {north}");
            assert_eq!(met(side_first), (stops_side, stops_side), "wall {x}, {y}, north {north}");
        }
    }

    #[test]
    fn what_is_taken_down_leaves_its_tiles_free_and_the_others_as_they_were() {
        let mut f = world();
        put_up(&mut f, 1, "crate", 0, 0, 0, 2, 0.0, 0.0, 10);
        machine(&mut f, 2, "hub", 4, 0);
        put_up(&mut f, 3, "crate", 6, 0, 0, 1, 0.0, 0.0, 3);
        assert_eq!(f.id_at(1, 1), 1);
        f.remove(1);
        assert_eq!((f.id_at(0, 0), f.id_at(1, 1)), (0, 0));
        assert_eq!(mm(&mut f, 3).cap, 3);
        assert_eq!(mm(&mut f, 2).cap, 10);
        belt(&mut f, 4, 1, 1, EAST);
        assert_eq!((f.id_at(1, 1), f.mach(4)), (4, None));
    }
}
