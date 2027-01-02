//! Where the motes of the imbuements are born and ride: everybody's blades and every ill enemy in one pass, one buffer for one MultiMesh.
//! What moves is moved by shaders/imbue.gdshader. The numbers of how many and how big are ImbueFx's and are handed in once.
use crate::terrain::NativeTerrain;
use godot::classes::RenderingServer;
use godot::prelude::*;
use std::collections::HashMap;
use std::f32::consts::TAU;

const F: usize = 16; // floats to an instance: three rows of the transform, then the custom data
const GLOW: i64 = 2;
const FORK: i64 = 3;
const WISP: i64 = 4; // what it is: the light round a blade, lightning from place to place, a small ghost that floats off. 0 a mote

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeImbue {
    land: Option<Gd<NativeTerrain>>,
    mm: Option<Rid>,
    buf: Vec<f32>,
    held: usize,
    loose: usize,
    big: Vec<f32>,
    rate: Vec<f32>,
    ills: Vec<Vector4>,
    full: f32,
    now: f32,
    used: usize,
    next: usize,
    last: f32,
    dice: u32,
    told: [u32; 16],
    ways: [u32; 5],
    tip: HashMap<i32, Vector3>,
    base: Base<RefCounted>,
}

impl NativeImbue {
    fn roll(&mut self) -> f32 {
        let d = &mut self.dice;
        if *d == 0 {
            *d = 0x9e3779b9;
        }
        *d ^= *d << 13;
        *d ^= *d >> 17;
        *d ^= *d << 5;
        (*d >> 8) as f32 / 16_777_216.0
    }
    fn range(&mut self, a: f32, b: f32) -> f32 {
        a + (b - a) * self.roll()
    }
    fn scatter(&mut self, r: f32) -> Vector3 {
        Vector3::new(self.range(-r, r), self.range(-r, r), self.range(-r, r))
    }
    fn spray(&mut self, amount: f32) -> usize {
        let whole = amount as usize;
        whole + (self.roll() < amount - whole as f32) as usize
    }
    fn big(&self, kind: i64) -> f32 {
        self.big.get(kind as usize).copied().unwrap_or(0.1)
    }
    fn put(
        &mut self,
        i: usize,
        o: Vector3,
        v: Vector3,
        born: f32,
        life: f32,
        size: f32,
        kind: i64,
        seed: f32,
        way: i64,
        power: f32,
    ) {
        self.told[(kind as usize).min(15)] += 1;
        self.ways[(way as usize).min(4)] += 1;
        let Some(q) = self.buf.get_mut(i * F..i * F + F) else { return };
        q.copy_from_slice(&[
            v.x,
            born,
            0.0,
            o.x,
            v.y,
            life,
            0.0,
            o.y,
            v.z,
            size,
            0.0,
            o.z,
            kind as f32,
            seed,
            way as f32,
            power,
        ]);
    }
    /// One that has left: it flies by itself and is forgotten.
    fn leave(&mut self, kind: i64, o: Vector3, v: Vector3, life: f32, size: f32, way: i64) {
        let (i, seed) = (self.held + self.next, self.roll());
        self.put(i, o, v, self.now, life, size, kind, seed, way, 1.0);
        self.next = (self.next + 1) % self.loose.max(1);
        self.last = self.last.max(self.now + life);
    }
    fn ride(&mut self, kind: i64, a: Vector3, v: Vector3, size: f32, seed: f32, way: i64, power: f32) {
        if self.used >= self.held {
            return;
        }
        let born = if way == 0 { self.now - 0.3 } else { self.now }; // a loose one here is born anew every frame, so it keeps its place
        self.put(self.used, a, v, born, 1.0, size, kind, seed, way, power);
        self.used += 1;
    }
    fn upload(&self) {
        if let Some(mm) = self.mm {
            RenderingServer::singleton().multimesh_set_buffer(mm, &PackedFloat32Array::from(self.buf.as_slice()));
        }
    }
}

#[godot_api]
impl NativeImbue {
    /// big: how large the wisps of each kind are. rate: how many leave a blade at rest a second. ills: (bit, kind, a second, how high).
    #[func]
    fn setup(
        &mut self,
        mm: Rid,
        held: i64,
        loose: i64,
        full: f32,
        big: PackedFloat32Array,
        rate: PackedFloat32Array,
        ills: PackedVector4Array,
    ) {
        (self.mm, self.held, self.loose, self.full) = (Some(mm), held as usize, loose as usize, full);
        (self.big, self.rate, self.ills) = (big.to_vec(), rate.to_vec(), ills.to_vec());
        self.buf = vec![0.0; (self.held + self.loose) * F];
        self.upload();
    }
    #[func]
    fn walk_on(&mut self, land: Gd<NativeTerrain>) {
        self.land = Some(land);
    }
    /// who: (id, imbuement in the blade, the second or 0) for each, blades: as NativeFigures.blade gives them, four for each. foes: (x, z, bits, id). eyes: (x, z).
    #[func]
    fn step(
        &mut self,
        now: f32,
        dt: f32,
        cam: Vector3,
        share: f32,
        who: PackedInt32Array,
        blades: PackedVector3Array,
        foes: PackedVector4Array,
        eyes: PackedVector2Array,
    ) {
        self.now = now;
        let before = self.used;
        self.used = 0;
        let mut tips = HashMap::with_capacity(who.len() / 3);
        for (h, e) in who.as_slice().as_chunks::<3>().0.iter().zip(blades.as_slice().as_chunks::<4>().0) {
            let (id, first, second) = (h[0], h[1] as i64, h[2] as i64);
            let (a, b) = (e[0], e[1]);
            let v = b - a;
            let far = cam.distance_to(a);
            let from = self.tip.get(&id).copied().unwrap_or(b);
            let moved = b - from;
            let swung = (moved.length() / dt.max(0.001)).min(30.0);
            tips.insert(id, b);
            let outer = if second > 0 { second } else { first }; // the glow has the colour of the line along the edge
            let at = self.used;
            self.ride(outer, a, v, 0.055, e[3].dot(e[2]) / e[2].length().max(1e-4), GLOW, 1.0);
            if let (true, Some(q)) = (self.used > at, self.buf.get_mut(at * F..at * F + F)) {
                (q[2], q[6], q[10]) = (e[2].x, e[2].y, e[2].z);
            }
            if far > self.full || share < 0.05 {
                continue;
            }
            // at rest one now and then; a swing leaves a train of them, most from near the tip, that goes on a little the way the blade went
            let hard = ((swung - 3.0) * 0.1).clamp(0.0, 1.0);
            let rate = (self.rate.get(first as usize).copied().unwrap_or(1.5) + 170.0 * hard) * share;
            for n in 0..self.spray(rate * dt) {
                let r = self.roll();
                let s = if hard > 0.0 { 0.25 + 0.75 * r.sqrt() } else { 0.1 + 0.85 * r };
                let back = self.roll();
                let at = a + v * s - moved * (s * back) * hard.min(1.0);
                let kind = if second > 0 && (n % 2 == 1 || self.roll() < 0.5) { second } else { first };
                let push = if dt > 0.0 { moved * (s / dt) * 0.07 } else { Vector3::ZERO };
                let vel = push.limit_length(Some(1.6)) + self.scatter(0.22) + Vector3::new(0.0, 0.18, 0.0);
                let (o, life, size) =
                    (at + self.scatter(0.03), self.range(0.7, 1.3), self.big(kind) * self.range(0.65, 1.2));
                self.leave(kind, o, vel, life, size, if self.next % 4 == 3 { 0 } else { WISP });
            }
        }
        self.tip = tips;
        let land = self.land.clone();
        let ground = |x: f32, z: f32| land.as_ref().map_or(0.0, |l| l.bind().height(x, z));
        let ills = std::mem::take(&mut self.ills);
        for f in foes.as_slice() {
            let at = Vector3::new(f.x, ground(f.x, f.y), f.y);
            if cam.distance_to(at) > self.full * 2.5 {
                continue;
            }
            let bits = f.z as i64;
            for q in &ills {
                if bits & q.x as i64 == 0 {
                    continue;
                }
                let kind = q.y as i64;
                if kind == 14 {
                    self.ride(14, at + Vector3::new(0.0, q.w, 0.0), Vector3::ZERO, self.big(14), 0.3, 0, 1.0);
                    continue;
                }
                for _ in 0..self.spray(q.z * share.max(0.35) * dt) {
                    let an = self.roll() * TAU;
                    let out = Vector3::new(an.cos(), 0.0, an.sin());
                    let vel = if kind == 12 {
                        out * 0.1 + Vector3::new(0.0, 1.1, 0.0)
                    } else if kind == 7 || kind == 13 {
                        out * 0.15
                    } else {
                        out * 0.35 + Vector3::new(0.0, 0.25, 0.0)
                    };
                    let o = at + out * self.range(0.2, 0.45) + Vector3::new(0.0, q.w + self.range(-0.35, 0.25), 0.0);
                    let life = self.range(0.6, 1.0);
                    let size = self.big(kind) * self.range(0.65, 1.15);
                    self.leave(kind, o, vel, life, size, WISP);
                }
            }
        }
        self.ills = ills;
        for p in eyes.as_slice() {
            let at = Vector3::new(p.x, ground(p.x, p.y) + 2.25, p.y);
            self.ride(11, at, Vector3::ZERO, 0.34, 0.3, 0, 1.0);
        }
        for q in self.buf[self.used * F..before.max(self.used) * F].iter_mut() {
            *q = 0.0;
        }
        if self.used > 0 || before > 0 || now <= self.last + 0.2 {
            self.upload();
        }
    }
    #[func]
    fn mote(&mut self, kind: i64, at: Vector3, vel: Vector3, life: f32, size: f32) {
        let size = if size > 0.0 { size } else { self.big(kind) };
        self.leave(kind, at, vel, life, size, 0);
    }
    /// A fork from one place to another.
    #[func]
    fn bolt(&mut self, a: Vector3, b: Vector3, life: f32, width: f32) {
        self.leave(3, a, b - a, life, width, FORK);
    }
    /// What is in a blade bursts out near its tip.
    #[func]
    fn burst(&mut self, kind: i64, at: Vector3, count: i64) {
        for _ in 0..count {
            let d = self.scatter(1.0).normalized();
            let (vel, life) = (d * self.range(1.2, 3.4) + Vector3::new(0.0, 0.5, 0.0), self.range(0.45, 0.8));
            let size = self.big(kind) * self.range(0.8, 1.4);
            self.leave(kind, at, vel, life, size, if self.next % 3 == 2 { 0 } else { WISP });
        }
    }
    /// For tests: how often each kind was put since the last `forget`, and how many ride now.
    #[func]
    fn told(&self) -> VarDictionary {
        let mut d = VarDictionary::new();
        for (k, &n) in self.told.iter().enumerate() {
            if n > 0 {
                d.set(k as i64, n as i64);
            }
        }
        d
    }
    /// The same by what it was: 0 motes, 2 glows, 3 forks, 4 wisps.
    #[func]
    fn ways(&self) -> PackedInt32Array {
        self.ways.iter().map(|&n| n as i32).collect()
    }
    #[func]
    fn forget(&mut self) {
        self.told = [0; 16];
        self.ways = [0; 5];
    }
    #[func]
    fn riding(&self) -> i64 {
        self.used as i64
    }
}
