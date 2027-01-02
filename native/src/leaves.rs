//! Leaves that come loose. They drop from the trees near the camera, more of them in a gust or when a tree is struck, tumble down,
//! pile up where many land, drift along on water and fly up again when someone runs through. A fixed number of them: the one
//! that has lain longest falls again.
use crate::garden::NativeGarden;
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use std::f32::consts::TAU;

const PILE: usize = 128; // cells of 0.4 m around the camera, wrapped
const CELL: f32 = 0.4;
const THICK: f32 = 0.022;
const TALLEST: f32 = 0.34;
const TREES: usize = 8; // as many as the shader takes

#[derive(Clone, Copy, PartialEq)]
enum At {
    Gone,
    Air,
    Ground,
    Water,
}
#[derive(Clone, Copy)]
struct Leaf {
    p: Vector3,
    v: Vector3,
    at: At,
    age: f32,
    seed: f32,
    size: f32,
    kind: u8,
    tilt: f32,
}
#[derive(Clone, Copy)]
struct Tree {
    p: Vector3,
    size: f32,
    kind: u8,
}
#[derive(Clone, Copy)]
struct Shook {
    p: Vector3,
    power: f32,
    age: f32,
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeLeaves {
    land: Option<Gd<NativeTerrain>>,
    all: Vec<Leaf>,
    next: usize,
    trees: Vec<Tree>,
    shook: Vec<Shook>,
    due: f32,
    t: f32,
    dice: u32,
    pile: Vec<u8>,
    year: Vector4,
    base: Base<RefCounted>,
}
impl NativeLeaves {
    fn roll(&mut self) -> f32 {
        let d = &mut self.dice;
        *d ^= *d << 13;
        *d ^= *d >> 17;
        *d ^= *d << 5;
        (*d >> 8) as f32 / 16_777_216.0
    }
    fn cell(p: Vector3) -> usize {
        let w = |v: f32| (v / CELL).floor().rem_euclid(PILE as f32) as usize;
        w(p.z) * PILE + w(p.x)
    }
    fn lift(&mut self, k: usize) {
        let l = self.all[k];
        if l.at == At::Ground {
            let c = Self::cell(l.p);
            self.pile[c] = self.pile[c].saturating_sub(1);
        }
    }
    /// One leaf lets go somewhere in the crown.
    fn drop_from(&mut self, t: Tree, hard: f32) {
        if self.all.is_empty() {
            return;
        }
        let k = self.next;
        self.next = (k + 1) % self.all.len();
        self.lift(k);
        let (a, r, h) = (self.roll() * TAU, self.roll().sqrt(), self.roll());
        let (wide, low, tall) = match t.kind {
            1 => (0.9, 1.5, 8.5),
            _ => (3.0, 3.0, 2.4),
        };
        let p = t.p + Vector3::new(a.cos() * r * wide, low + h * tall, a.sin() * r * wide) * t.size;
        let v = Vector3::new(a.cos(), 0.4, a.sin()) * hard * (0.4 + h);
        let (seed, size) = (self.roll(), 0.75 + 0.5 * self.roll());
        self.all[k] = Leaf { p, v, at: At::Air, age: 0.0, seed, size, kind: t.kind, tilt: self.roll() * 0.5 };
    }
}
#[godot_api]
impl NativeLeaves {
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>, count: i64) {
        self.land = Some(land);
        self.dice = 0x02f6_e2b1;
        self.next = 0;
        self.pile = vec![0; PILE * PILE];
        self.all = vec![
            Leaf {
                p: Vector3::ZERO,
                v: Vector3::ZERO,
                at: At::Gone,
                age: 0.0,
                seed: 0.0,
                size: 0.0,
                kind: 0,
                tilt: 0.0
            };
            count.max(0) as usize
        ];
    }
    /// Trees that stand near enough to be watched: flat [x, y, z, size, kind] with 0 olive, 1 cypress, 2 pomegranate.
    #[func]
    fn stand(&mut self, at: PackedFloat32Array) {
        self.trees = at
            .as_slice()
            .as_chunks::<5>()
            .0
            .iter()
            .map(|c| Tree { p: Vector3::new(c[0], c[1], c[2]), size: c[3], kind: c[4] as u8 })
            .collect();
    }
    /// The time of year, weights as the shaders have them: petals in spring, many coloured leaves in autumn, white flakes in winter.
    #[func]
    fn season(&mut self, weights: Vector4) {
        self.year = weights;
    }
    /// Something hits the ground or a trunk: every tree within reach trembles and lets go of leaves. -> how many trees
    #[func]
    fn shake(&mut self, at: Vector3, reach: f32, power: f32) -> i64 {
        let mut n = 0;
        for t in self.trees.clone() {
            let d = Vector2::new(t.p.x - at.x, t.p.z - at.z).length();
            if d > reach {
                continue;
            }
            n += 1;
            let f = power * (1.0 - 0.7 * d / reach);
            if let Some(s) = self.shook.iter_mut().find(|s| s.p.distance_squared_to(t.p) < 0.1) {
                s.power = (s.power * (-s.age * 1.6).exp()).max(f);
                s.age = 0.0;
            } else {
                if self.shook.len() >= TREES {
                    self.shook.remove(0);
                }
                self.shook.push(Shook { p: t.p, power: f, age: 0.0 });
            }
            for _ in 0..(f * 44.0) as i32 {
                self.drop_from(t, 1.2 * f);
            }
        }
        n
    }
    /// Trees that tremble right now, for the shader: x, z, how far, seconds since.
    #[func]
    fn shaken(&self) -> PackedVector4Array {
        let mut a: Vec<Vector4> = self.shook.iter().map(|s| Vector4::new(s.p.x, s.p.z, s.power, s.age)).collect();
        a.resize(TREES, Vector4::ZERO);
        PackedVector4Array::from(a)
    }
    #[func]
    fn shaking(&self) -> i64 {
        self.shook.len() as i64
    }
    #[func]
    fn lying(&self) -> i64 {
        self.all.iter().filter(|l| l.at == At::Ground).count() as i64
    }
    /// feet: who comes through, [x, y, z, reach]. rate: leaves each tree loses per second in still air. -> transforms and colours for a MultiMesh
    #[func]
    fn step(
        &mut self,
        dt: f32,
        cam: Vector3,
        storm: f32,
        feet: PackedVector4Array,
        garden: Gd<NativeGarden>,
        rate: f32,
    ) -> PackedFloat32Array {
        let Some(land) = self.land.clone() else { return PackedFloat32Array::new() };
        let land = land.bind();
        let g = garden.bind();
        let level = g.level;
        self.t += dt;
        let t = self.t;
        let year = self.year;
        let many = 1.0 + 1.5 * year.x + 5.0 * year.z + 0.5 * year.w;
        for s in &mut self.shook {
            s.age += dt;
        }
        self.shook.retain(|s| s.power * (-s.age * 1.6).exp() > 0.03);
        let gust = 0.5 + 0.5 * (t * 0.37).sin() * (t * 0.23 + 1.0).sin();
        self.due += dt * rate * many * (0.3 + 1.4 * gust * gust + storm * 6.0) * self.trees.len().min(14) as f32;
        while self.due > 1.0 && !self.trees.is_empty() {
            self.due -= 1.0;
            let k = (self.roll() * self.trees.len() as f32) as usize % self.trees.len();
            let q = self.trees[k];
            self.drop_from(q, 0.1);
        }
        let wind = Vector3::new(0.86, 0.0, 0.34) * (0.35 + 0.9 * gust + storm * 5.0);
        let mut out = Vec::with_capacity(self.all.len() * 16);
        for k in 0..self.all.len() {
            let mut l = self.all[k];
            l.age += dt;
            let w = l.seed * TAU;
            match l.at {
                At::Gone => {}
                At::Air => {
                    let sway =
                        Vector3::new((l.age * (2.2 + l.seed) + w).sin(), 0.0, (l.age * (1.9 + l.seed) + w * 2.0).cos())
                            * 1.1;
                    let to = wind + sway + Vector3::DOWN * (0.75 + 0.35 * (l.age * (4.4 + 2.0 * l.seed) + w).sin());
                    l.v += (to - l.v) * (1.0 - (-dt * 2.4).exp());
                    l.p += l.v * dt;
                    let y = land.height(l.p.x, l.p.z);
                    if l.p.y < level && y < level {
                        l.p.y = level + 0.02;
                        l.at = At::Water;
                        l.age = 0.0;
                    } else {
                        let mut c = Self::cell(l.p);
                        let top = (self.pile[c] as f32 * THICK).min(TALLEST);
                        if l.p.y < y + top + 0.02 {
                            // a full spot sheds what lands on it to the lowest one beside it
                            for _ in 0..3 {
                                let here = self.pile[c];
                                if let Some((q, d)) = [(1.0, 0.0), (-1.0, 0.0), (0.0, 1.0), (0.0, -1.0)]
                                    .iter()
                                    .map(|o| {
                                        let q = l.p + Vector3::new(o.0 * CELL, 0.0, o.1 * CELL);
                                        (q, self.pile[Self::cell(q)])
                                    })
                                    .min_by_key(|q| q.1)
                                {
                                    if d + 2 < here {
                                        l.p = q;
                                        c = Self::cell(q);
                                    } else {
                                        break;
                                    }
                                }
                            }
                            l.p.y = land.height(l.p.x, l.p.z)
                                + 0.015
                                + 0.13 * g.life_at(Vector2::new(l.p.x, l.p.z))
                                + (self.pile[c] as f32 * THICK).min(TALLEST);
                            self.pile[c] = self.pile[c].saturating_add(1);
                            l.at = At::Ground;
                            l.age = 0.0;
                            l.v = Vector3::ZERO;
                        }
                    }
                }
                At::Ground => {
                    let mut up = Vector3::ZERO;
                    for f in feet.as_slice() {
                        let d = Vector3::new(l.p.x - f.x, 0.0, l.p.z - f.z);
                        let n = d.length();
                        if n < f.w && (l.p.y - f.y).abs() < 1.2 {
                            up = d / n.max(0.05) * 1.3 + Vector3::UP * (1.0 + l.seed * 1.3);
                            break;
                        }
                    }
                    if up == Vector3::ZERO && storm > 0.3 && l.age > 1.0 + l.seed * 5.0 {
                        up = wind * 0.6 + Vector3::UP * 1.4;
                    }
                    if up != Vector3::ZERO {
                        let c = Self::cell(l.p);
                        self.pile[c] = self.pile[c].saturating_sub(1);
                        l.v = up;
                        l.p.y += 0.04;
                        l.at = At::Air;
                        l.age = 0.0;
                    } else if l.age > 90.0 || l.p.distance_squared_to(cam) > 70.0 * 70.0 {
                        let c = Self::cell(l.p);
                        self.pile[c] = self.pile[c].saturating_sub(1);
                        l.at = At::Gone;
                    }
                }
                At::Water => {
                    let q = g.current(l.p.x, l.p.z);
                    let n = Vector3::new(l.p.x + q.x * dt, level + 0.02, l.p.z + q.y * dt);
                    if land.height(n.x, n.z) < level {
                        l.p = n;
                    }
                    if l.age > 40.0 {
                        l.at = At::Gone;
                    }
                }
            }
            self.all[k] = l;
            if l.at == At::Gone {
                out.extend([0.0; 16]);
                continue;
            }
            let turn = w + l.age
                * if l.at == At::Air {
                    2.0 + l.seed
                } else if l.at == At::Water {
                    0.25
                } else {
                    0.0
                };
            let tip = if l.at == At::Air {
                Vector2::new((l.age * 3.1 + w).sin(), (l.age * 2.3 + w).cos()) * 0.9
            } else {
                Vector2::new(l.tilt - 0.25, (l.seed - 0.5) * 0.6)
            };
            let fade = match l.at {
                At::Ground => (90.0 - l.age).clamp(0.0, 1.0),
                At::Water => (40.0 - l.age).clamp(0.0, 1.0),
                _ => (l.age * 4.0).min(1.0),
            };
            let b = Basis::from_axis_angle(Vector3::UP, turn)
                * Basis::from_axis_angle(Vector3::RIGHT, tip.x)
                * Basis::from_axis_angle(Vector3::BACK, tip.y);
            let s = l.size * fade * (1.0 + 0.2 * year.z - 0.55 * year.w);
            let (x, y, z) = (b.col_a() * s, b.col_b() * s, b.col_c() * s);
            let c = match l.kind {
                1 => [0.10, 0.42, 0.34],
                2 => [1.0, 0.44, 0.58],
                _ => {
                    if l.seed < 0.25 {
                        [0.42, 0.74, 0.46]
                    } else {
                        [1.0, 0.70, 0.22]
                    }
                }
            };
            let v = 0.85 + 0.3 * (l.seed * 7.0).fract();
            let mut c: [f32; 3] = c;
            let pick = (l.seed * 13.0).fract();
            let mut turn_to = |to: [f32; 3], w: f32| {
                for i in 0..3 {
                    c[i] += (to[i] - c[i]) * w;
                }
            };
            if year.x > 0.0 {
                turn_to(if pick < 0.5 { [1.0, 0.90, 0.88] } else { [1.0, 0.46, 0.62] }, year.x);
            }
            if year.z > 0.0 && l.kind != 1 {
                turn_to(
                    if pick < 0.35 {
                        [1.0, 0.68, 0.10]
                    } else if pick < 0.7 {
                        [0.92, 0.38, 0.05]
                    } else {
                        [0.62, 0.08, 0.08]
                    },
                    year.z,
                );
            }
            if year.w > 0.0 {
                turn_to([0.92, 0.95, 1.0], year.w);
            }
            out.extend([
                x.x,
                y.x,
                z.x,
                l.p.x - cam.x,
                x.y,
                y.y,
                z.y,
                l.p.y - cam.y,
                x.z,
                y.z,
                z.z,
                l.p.z - cam.z,
                c[0] * v,
                c[1] * v,
                c[2] * v,
                1.0,
            ]);
        }
        PackedFloat32Array::from(out)
    }
}
