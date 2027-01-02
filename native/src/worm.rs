//! Sandworms: the head follows what the worm does, the body follows the way the head went, ring by ring.
//! One call per worm and frame. The rings of all worms end up in one buffer for one MultiMesh.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use rustc_hash::FxHashMap;
use std::collections::VecDeque;
use std::f32::consts::PI;

const RINGS: usize = 24;
const MAX: usize = RINGS * 8; // rings in the buffer
const W: usize = 16; // numbers per ring: a 3x4 matrix and four for the shader
const SIZE: f32 = 1.75; // models are built smaller
const R: f32 = 3.05 * SIZE;
#[allow(clippy::approx_constant)] // a height that happens to look like pi
const BACK: f32 = 3.14 * SIZE; // from the middle of a ring to the top of its plates, where a rider stands
const NECK: f32 = 5.0 * SIZE; // head to first ring
const GAP: f32 = 3.3 * SIZE * 0.98;
const RIDER: usize = 2; // the ring people stand on
const STEP: f32 = 1.0; // between two remembered points of the way

fn s(a: f32, b: f32, x: f32) -> f32 {
    crate::noise::smooth(a, b, x)
}
fn mix(a: f32, b: f32, k: f32) -> f32 {
    a + (b - a) * k
}
fn near(half: f32, dt: f32) -> f32 {
    1.0 - (-dt * half).exp()
}
fn bell(x: f32) -> f32 {
    (-x * x * 0.5).exp()
}
/// A smooth curve through (time, value) points, and how fast it changes.
fn glide(keys: &[(f32, f32)], t: f32) -> (f32, f32) {
    let n = keys.len();
    if t <= keys[0].0 {
        return (keys[0].1, 0.0);
    }
    if t >= keys[n - 1].0 {
        return (keys[n - 1].1, (keys[n - 1].1 - keys[n - 2].1) / (keys[n - 1].0 - keys[n - 2].0));
    }
    let i = keys.partition_point(|k| k.0 <= t) - 1;
    let slope = |i: usize| {
        if i == 0 {
            0.0
        } else {
            let j = (i + 1).min(n - 1);
            (keys[j].1 - keys[i - 1].1) / (keys[j].0 - keys[i - 1].0)
        }
    };
    let ((a, x), (b, y)) = (keys[i], keys[i + 1]);
    let h = b - a;
    let u = (t - a) / h;
    let (u2, u3) = (u * u, u * u * u);
    let (m, n) = (slope(i) * h, slope(i + 1) * h);
    (
        x * (2.0 * u3 - 3.0 * u2 + 1.0) + m * (u3 - 2.0 * u2 + u) + y * (3.0 * u2 - 2.0 * u3) + n * (u3 - u2),
        ((x - y) * (6.0 * u2 - 6.0 * u) + m * (3.0 * u2 - 4.0 * u + 1.0) + n * (3.0 * u2 - 2.0 * u)) / h,
    )
}
/// Which side of a ring is its back. `f` is where the animal was heading when it passed here: straight up in the leap the back looks away from that, so nothing spins round on the way over the top.
fn frame(dir: Vector3, f: Vector3, bank: f32) -> (Vector3, Vector3) {
    let up = Vector3::UP * dir.dot(f) - f * dir.y;
    let up = (up - dir * up.dot(dir))
        .try_normalized()
        .unwrap_or_else(|| Vector3::UP.cross(dir).cross(dir).try_normalized().unwrap_or(-f));
    let x = dir.cross(up);
    let up = (up + x * bank).normalized();
    (dir.cross(up).normalized(), up)
}
/// The leap, for a worm of the usual size: seconds against metres ahead and metres up. It swells, breaks through, bites at 1.1 s when the simulation does, hangs, and falls like a tower.
const AHEAD: [(f32, f32); 8] =
    [(0.0, 0.0), (0.45, 0.0), (1.1, 1.0), (1.9, 4.6), (2.7, 11.5), (3.5, 20.0), (4.25, 26.0), (5.0, 30.5)];
const LEAP: [(f32, f32); 7] =
    [(0.45, -6.4), (1.1, 7.0), (1.9, 19.0), (2.7, 24.0), (3.5, 18.0), (4.25, 2.3), (5.0, 3.0)];
const SLAM: f32 = 4.25;
const CYCLE: f32 = 18.0; // metres it crawls from one contraction to the next
const BELLY: usize = 11; // the ring that whoever is swallowed ends up in
const REACH: f32 = 1.45; // metres a ring slides ahead of the crawl and back, so that it nearly stands still when it presses down

/// On top of ring `k`: where somebody stands, up away from the hide, -Z along the body to the head.
fn top(ring: &[Vector3; RINGS], up: &[Vector3; RINGS], fat: &[f32; RINGS], big: f32, k: usize) -> Transform3D {
    let d = (ring[k - 1] - ring[k + 1]).try_normalized().unwrap_or(Vector3::FORWARD);
    let x = d.cross(up[k]).try_normalized().unwrap_or(Vector3::RIGHT);
    Transform3D::new(Basis::from_cols(x, x.cross(d), -d), ring[k] + up[k] * (BACK * fat[k] * big))
}

#[derive(Clone, Copy, PartialEq)]
enum Does {
    Come,
    Burst,
    Circle,
    Carry,
    Go,
    Die,
}

/// How fast the simulation moves it.
fn pace(d: Does) -> f32 {
    match d {
        Does::Come => 15.0,
        Does::Circle => 9.0,
        Does::Carry => 21.0,
        Does::Go => 12.0,
        _ => 0.0,
    }
}

struct Worm {
    way: VecDeque<(Vector3, Vector3)>,
    does: Does,
    from: f32,
    high: f32,
    look: Vector3,
    aim: Vector3,
    head: Vector3,
    ring: [Vector3; RINGS],
    up: [Vector3; RINGS],
    fat: [f32; RINGS],
    gone: f32,
    yaw: f32,
    turn: f32,
    sway: f32,
    crawl: f32,
    fall: f32,
    since: f32,
    thud: f32,
    off: Vector3,
    base: Vector3,
    slip: Vector2,
    arch: f32,
    grip: Vector3,
    big: f32,
    under: bool,
    full: Vector2,
    throw: Vector2,
    beat: f32,
} // full: how much is swallowed, and at which ring. throw: the writhing, as it is and as it is to be

/// What a serpent lies on: the land, or the water of the flood.
struct Under<'a>(&'a NativeTerrain, f32);
impl Under<'_> {
    fn height(&self, x: f32, z: f32) -> f32 {
        self.0.height(x, z).max(self.1)
    }
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeWorms {
    land: Option<Gd<NativeTerrain>>,
    #[init(val = f32::NEG_INFINITY)]
    sea: f32,
    w: FxHashMap<i64, Worm>,
    xf: Vec<Transform3D>,
    buf: Vec<f32>,
    apart: FxHashMap<i64, Vec<Transform3D>>,
} // apart: whose rings somebody else draws

#[godot_api]
impl NativeWorms {
    #[constant]
    const RINGS: i64 = MAX as i64;
    #[func]
    fn setup(&mut self, land: Gd<NativeTerrain>) {
        self.land = Some(land);
        self.buf = vec![0.0; MAX * W];
    }
    /// The ground a serpent moves over is never lower than that. -INF: no flood.
    #[func]
    fn sea(&mut self, y: f32) {
        self.sea = y;
    }
    /// Before the first worm of a frame.
    #[func]
    fn begin(&mut self) {
        self.xf.clear();
    }
    /// From now on the rings of that worm stay out of the common buffer: `own` gives them.
    #[func]
    fn apart(&mut self, id: i64) {
        self.apart.entry(id).or_default();
    }
    /// The rings of such a one as they were last moved, neck first.
    #[func]
    fn own(&self, id: i64) -> Array<Transform3D> {
        self.apart.get(&id).map_or_else(Array::new, |l| l.iter().copied().collect())
    }
    /// Moves one worm on. `state` is what the simulation says it does and `t` for how long, `big` how many times the usual size. Returns where the head is.
    #[func]
    fn step(&mut self, id: i64, state: GString, t: f32, at: Vector2, yaw: f32, big: f32, dt: f32) -> Transform3D {
        let (unit, thick, neck) = (SIZE * big, R * big, NECK * big);
        let long = neck + GAP * big * RINGS as f32 + 14.0 * big;
        let Some(l) = &self.land else { return Transform3D::IDENTITY };
        let l = Under(&l.bind(), self.sea);
        let dt = dt.clamp(0.0, 0.1);
        let does = match state.to_string().as_str() {
            "emerge" => Does::Burst,
            "circle" => Does::Circle,
            "ride" => Does::Carry,
            "leave" => Does::Go,
            "die" => Does::Die,
            _ => Does::Come,
        };
        let f = Vector3::new(-yaw.sin(), 0.0, -yaw.cos());
        let side = f.cross(Vector3::UP);
        let low = -thick * 1.55;
        let lie = thick * 0.5;
        let first = !self.w.contains_key(&id);
        let w = self.w.entry(id).or_insert_with(|| {
            let high = match does {
                Does::Come | Does::Burst => low,
                _ => lie,
            };
            Worm {
                way: VecDeque::new(),
                does,
                from: high,
                high,
                look: f,
                aim: f,
                head: Vector3::ZERO,
                ring: [Vector3::ZERO; RINGS],
                up: [Vector3::UP; RINGS],
                fat: [1.0; RINGS],
                gone: 0.0,
                yaw,
                turn: 0.0,
                sway: 0.0,
                crawl: 0.0,
                fall: 0.0,
                since: 0.0,
                thud: 9.0,
                off: Vector3::ZERO,
                base: Vector3::ZERO,
                slip: Vector2::ZERO,
                arch: 0.0,
                grip: Vector3::ZERO,
                big,
                under: false,
                full: Vector2::ZERO,
                throw: Vector2::ZERO,
                beat: 0.0,
            }
        });
        let fresh = first || w.does != does;
        if fresh {
            // Something this heavy does not change its pace in an instant: it lags behind the simulation, or runs on, and makes up for it.
            if !first && !matches!(does, Does::Burst) && !matches!(w.does, Does::Burst) {
                w.slip.y += pace(w.does) - pace(does);
            }
            if !first && w.does == Does::Burst && matches!(does, Does::Circle | Does::Carry) {
                w.slip.y += 6.0 * big - pace(does) + if does == Does::Carry { 6.0 } else { 3.5 } * big.sqrt();
            } // out of the fall it slides on
            w.from = w.high;
            w.does = does;
            w.base = w.off;
            w.since = 0.0;
        }
        w.since += dt;
        // Height above the ground and what the head aims for.
        let mut aim = Vector3::ZERO;
        let afloat = matches!(does, Does::Circle | Does::Carry);
        w.sway += (if does == Does::Circle {
            1.0
        } else if does == Does::Carry {
            0.55
        } else {
            0.0
        } - w.sway)
            * near(0.7, dt);
        w.arch += (if does == Does::Burst && t > 1.0 { 1.0 } else { 0.0 } - w.arch) * near(1.6, dt);
        w.crawl += (if does == Does::Circle {
            1.0
        } else if does == Does::Carry {
            0.7
        } else {
            0.5
        } - w.crawl)
            * near(1.0, dt);
        match does {
            Does::Burst => {
                let mut keys = [(0.0, w.from / big); 8];
                keys[1..].copy_from_slice(&LEAP);
                if w.from > LEAP[0].1 * big {
                    keys[1].1 = w.from / big - 1.0;
                }
                let ((y, vy), (a, va)) = (glide(&keys, t), glide(&AHEAD, t));
                w.high = y * big;
                w.off = w.base * (1.0 - s(0.0, 1.2, t)) + f * (a * big);
                aim = f * va + Vector3::UP * (vy + if t < 1.5 { 2.0 } else { 0.0 });
                if t >= SLAM && t - dt < SLAM {
                    w.thud = 0.0;
                }
            }
            Does::Go => {
                w.high = if w.from < lie * 0.2 {
                    mix(w.high, -15.0 * big, near(0.7, dt))
                } else {
                    let y = w.from / big;
                    glide(&[(0.0, y), (0.9, y + 1.5), (2.2, -1.0), (4.0, -11.0), (6.0, -15.0)], t).0 * big
                }
            }
            Does::Die => {
                w.high = {
                    let y = w.from / big;
                    glide(&[(0.0, y), (0.45, y + 0.8), (1.5, 1.4), (2.0, 1.7), (2.6, 1.4), (4.0, 0.0), (10.0, -9.0)], t)
                        .0
                        * big
                }
            }
            Does::Come => w.high = mix(w.high, low, near(1.0, dt)),
            _ => {
                w.high = mix(
                    w.high,
                    lie + (w.gone / (15.0 * big)).sin() * 0.45 * big,
                    near(0.25 + 2.0 * s(0.0, 3.0, w.since), dt),
                )
            } // up a long ramp, not a step
        }
        // The leap carries it further than the simulation knows. It gives that back slowly while it travels.
        if does != Does::Burst && does != Does::Die {
            let far = w.off.length();
            if far > 0.01 {
                w.off *= (1.0
                    - dt * (far * 0.7 + 0.1).min(if does == Does::Carry { 6.0 } else { 3.5 } * big.sqrt()) / far)
                    .max(0.0);
            }
        }
        const SOFT: f32 = 1.3;
        let (x, v) = (w.slip.x, w.slip.y);
        let u = v + SOFT * x;
        let e = (-SOFT * dt).exp();
        w.slip = Vector2::new((x + u * dt) * e, (v - u * SOFT * dt) * e);
        let mut p = Vector3::new(at.x, 0.0, at.y)
            + w.off
            + f * w.slip.x
            + side * ((w.gone / (24.0 * big)).sin() * 1.5 * big * w.sway); // it never crawls quite straight, and the whole body takes the same bends
        let g = [(-6.0, 0.2), (0.0, 0.3), (6.0, 0.3), (12.0, 0.2)].iter().fold(0.0, |s, &(x, k)| {
            let q = p + f * (x * big);
            s + l.height(q.x, q.z) * k
        });
        p.y = g + w.high; // too heavy to follow every small dune
        let spin = (yaw - w.yaw + PI).rem_euclid(PI * 2.0) - PI;
        w.yaw = yaw;
        if dt > 1e-4 {
            w.turn += ((spin / dt).clamp(-2.0, 2.0) - w.turn) * near(3.0, dt);
        }
        // The way: a new worm has one that lies straight behind it. Before a leap it bends down, where nobody sees it: it comes from below.
        if w.way.front().is_none_or(|q| q.0.distance_to(p) > 40.0 * big) {
            w.way.clear();
            w.head = p;
            for i in 0..(long / STEP) as usize {
                let mut q = p - f * (i as f32 * STEP);
                q.y = l.height(q.x, q.z) + w.high;
                w.way.push_back((q, f));
            }
        }
        if does == Does::Burst && fresh {
            let mut seen = f32::MAX;
            let mut far = 0.0;
            let mut old = p;
            for &(q, _) in &w.way {
                far += q.distance_to(old);
                old = q;
                if q.y > l.height(q.x, q.z) - thick * 1.1 {
                    seen = far;
                    break;
                }
            }
            let mut far = 0.0;
            let mut old = p;
            let (down, bend) = (10.0 * big, 17.0 * big);
            let turn = bend * PI * 0.5;
            for q in w.way.iter_mut() {
                far += q.0.distance_to(old);
                old = q.0;
                if far >= seen {
                    break;
                }
                let to = if far < down {
                    Vector3::DOWN * far
                } else if far < down + turn {
                    let a = (far - down) / bend;
                    Vector3::DOWN * (down + a.sin() * bend) - f * ((1.0 - a.cos()) * bend)
                } else {
                    Vector3::DOWN * (down + bend) - f * (bend + far - down - turn)
                };
                let k = if seen == f32::MAX { 1.0 } else { s(0.0, 50.0 * big, seen - far) };
                q.0 = q.0.lerp(p + to, k);
                if k > 0.5 {
                    q.1 = f;
                }
            }
        }
        w.gone += w.head.distance_to(p).min(6.0);
        w.head = p;
        let from = w.way[0].0;
        let gone = p - from;
        let n = (gone.length() / STEP).floor();
        if n >= 1.0 {
            let d = gone.normalized() * STEP;
            let flat = Vector3::new(d.x, 0.0, d.z);
            let way = if flat.length() > 0.35 * STEP { flat.normalized() } else { f };
            for i in 1..=n as usize {
                w.way.push_front((from + d * i as f32, way));
            }
        } // where it really went, not where the simulation says it looks
          // What still hangs in the air from the leap comes down, faster and faster, and lies on the sand. A dead one sinks into it.
        w.thud += dt;
        let mut up = false;
        if does != Does::Burst || t > 2.4 {
            w.fall = (w.fall + dt * 11.0).min(15.0 * big);
            let most = w.fall * dt;
            let mut far = 0.0;
            let mut old = p;
            let ground = if does == Does::Die { w.high.min(lie) } else { lie };
            for q in w.way.iter_mut() {
                far += q.0.distance_to(old);
                old = q.0;
                let rest = l.height(q.0.x, q.0.z) + ground;
                let over = q.0.y - rest;
                if over > 0.0 {
                    up |= over > 2.5 * big;
                    q.0.y -= (over * near(5.0, dt)).min(most) * s(0.0, 12.0 * big, far);
                }
            }
            if !up {
                w.fall = (w.fall - dt * 45.0).max(5.0).min(w.fall);
            }
        }
        let mut far = Vec::with_capacity(w.way.len() + 8);
        let mut sum = 0.0;
        let mut prev = p;
        for &(q, _) in &w.way {
            sum += prev.distance_to(q);
            far.push(sum);
            prev = q;
            if sum > long {
                break;
            }
        }
        w.way.truncate(far.len());
        let sum = sum;
        let find = |x: f32| -> (usize, f32) {
            let i = far.partition_point(|&v| v < x);
            let u = if i == 0 { 0.0 } else { far[i - 1] };
            (i, if i < far.len() { (x - u) / (far[i] - u).max(1e-4) } else { 0.0 })
        };
        let way = &w.way;
        let on = |x: f32| -> Vector3 {
            let (i, k) = find(x);
            let n = far.len();
            if i >= n {
                let e = way[n - 1].0;
                return e + (e - way[n.max(4) - 4].0).try_normalized().unwrap_or(-f) * (x - sum);
            }
            if i == 0 { p } else { way[i - 1].0 }.lerp(way[i].0, k)
        };
        // The skull looks where it goes, and a little further into a bend.
        if does != Does::Burst {
            aim =
                (p - on(7.0 * big)).try_normalized().unwrap_or(f).rotated(Vector3::UP, w.turn * 0.35 * w.sway.min(1.0))
                    + Vector3::UP * if afloat { 0.05 + (w.gone / (15.0 * big) + 0.7).sin() * 0.05 } else { 0.0 };
        }
        let nape = (p - on(neck) * 0.5 - on(neck + 5.0 * big) * 0.5).try_normalized().unwrap_or(f);
        aim = aim.try_normalized().unwrap_or(f) + nape * if does == Does::Burst { 0.8 } else { 0.35 }; // the neck lets it nod only so far
        let k = near(if does == Does::Burst { 16.0 } else { 7.0 }, dt);
        w.aim = w.aim.lerp(aim.try_normalized().unwrap_or(f), k).try_normalized().unwrap_or(f);
        w.look = w.look.lerp(w.aim, k).try_normalized().unwrap_or(f);
        let nod = w.look.angle_to(nape);
        if nod > 0.55 {
            w.look = w.look.lerp(nape, 1.0 - 0.55 / nod).try_normalized().unwrap_or(nape);
        }
        if fresh && does == Does::Burst && w.from < -thick {
            w.look = Vector3::UP;
            w.aim = Vector3::UP;
        }
        // Rings along it. A contraction runs from the neck to the tail as it covers ground: where they are close they are fat and press down, where they are far apart they are thin and slide.
        let mut need = neck;
        let mut c = [Vector3::ZERO; RINGS];
        let mut size = [unit; RINGS];
        let mut dist = [0.0; RINGS];
        let mut lift = [0.0; RINGS];
        const K: [(f32, f32); 7] = [
            (0.0, 0.2476),
            (-3.0, 0.2067),
            (3.0, 0.2067),
            (-6.0, 0.1205),
            (6.0, 0.1205),
            (-9.0, 0.0490),
            (9.0, 0.0490),
        ];
        for k in 0..RINGS {
            let soft = s(0.0, 6.0, k as f32) * w.crawl;
            let ph = w.gone * PI * 2.0 / (CYCLE * big) - need * 0.14 / big;
            let x = need - ph.sin() * REACH * big * soft;
            dist[k] = need;
            lift[k] = (0.32 * ph.cos() * soft
                + 1.5 * bell((need / big - w.thud * 48.0) / 9.0) * (-w.thud * 1.1).exp() * s(0.0, 0.25, w.thud))
                * big;
            let wide = big * (1.0 + 1.1 * w.arch);
            c[k] = K.iter().fold(Vector3::ZERO, |q, &(o, m)| q + on((x + o * wide).max(0.0)) * m); // a body this thick bends less sharply than a line
            size[k] =
                (1.0 - 0.72 * ((k as f32 - RINGS as f32 * 0.45) / (RINGS as f32 * 0.55)).max(0.0).powf(1.5)) * unit;
            need += GAP * size[k] / SIZE;
        }
        for (k, stiff) in [(0, 0.92), (1, 0.66), (2, 0.36), (3, 0.14)] {
            let line = p - w.look * (neck + GAP * big * k as f32);
            c[k] = c[k].lerp(line, stiff);
        } // the neck goes on where the skull ends
        for _ in 0..3 {
            let mut a = p - w.look * (neck - GAP * big);
            for k in 0..RINGS - 1 {
                let q = c[k];
                c[k] = q * 0.5 + (a + c[k + 1]) * 0.25;
                a = q;
            }
        }
        let swell = |k: usize| 0.45 * w.full.x * bell((k as f32 - w.full.y) / 2.2);
        w.beat += dt;
        w.throw.y *= (-2.2 * dt).exp();
        w.throw.x += (w.throw.y - w.throw.x) * near(30.0, dt);
        for k in 0..RINGS {
            let toss =
                (9.0 * w.beat - 0.8 * k as f32).sin() * 1.1 * big * w.throw.x * bell((k as f32 - BELLY as f32) / 6.0);
            let across = if w.throw.x > 1e-3 {
                (c[k.max(1) - 1] - c[(k + 1).min(RINGS - 1)]).cross(Vector3::UP).try_normalized().unwrap_or(side)
            } else {
                Vector3::ZERO
            };
            w.ring[k] = c[k] + Vector3::UP * (lift[k] + 0.4 * swell(k) * R / SIZE * size[k]) + across * toss;
            // what has swollen still lies on the ground
        }
        let mut d = [f; RINGS];
        let mut gap = [1.0; RINGS];
        let nape = p - w.look * (neck - GAP * big);
        for k in 0..RINGS {
            let a = if k == 0 { nape } else { w.ring[k - 1] };
            let b = if k + 1 < RINGS { w.ring[k + 1] } else { w.ring[k] * 2.0 - a };
            d[k] = (a - b).try_normalized().unwrap_or(f);
            gap[k] = a.distance_to(b) / (GAP * size[k] / SIZE * 2.0);
        }
        w.under = true;
        let mut mine = self.apart.get_mut(&id);
        if let Some(l) = mine.as_mut() {
            l.clear();
        }
        for k in 0..RINGS {
            let bend = d[(k + 2).min(RINGS - 1)].cross(d[k.max(2) - 2]).y * 0.25;
            let f_ = [-3.0, -1.5, 0.0, 1.5, 3.0]
                .iter()
                .fold(Vector3::ZERO, |q, o| {
                    let (i, u) = find((dist[k] + o * big).max(0.0));
                    let n = way.len() - 1;
                    q + way[i.max(1).min(n + 1) - 1].1.lerp(way[i.min(n)].1, u)
                })
                .try_normalized()
                .unwrap_or(f);
            let flat = Vector3::new(d[k].x, 0.0, d[k].z);
            let f_ =
                f_.lerp(flat.try_normalized().unwrap_or(f_), s(0.2, 0.6, flat.length())).try_normalized().unwrap_or(f_);
            let (x, up) = frame(d[k], f_, (-bend * 1.0).clamp(-0.3, 0.3) * w.sway.min(1.0));
            w.up[k] = up;
            let z = gap[k].clamp(0.8, 1.35);
            let fat = z.powf(-0.4) * (1.0 + 0.45 * w.full.x * bell((k as f32 - w.full.y) / 2.2));
            w.fat[k] = fat;
            let q = w.ring[k];
            if q.y > l.height(q.x, q.z) - size[k] * 3.1 {
                w.under = false;
            }
            let wide = size[k] * fat;
            let ring = Transform3D::new(Basis::from_cols(x * wide, up * wide, -d[k] * (size[k] * z)), q);
            if let Some(l) = mine.as_mut() {
                l.push(ring);
            } else if self.xf.len() < MAX {
                self.xf.push(ring);
            }
        }
        let (x, up) = frame(w.look, f, 0.0);
        Transform3D::new(Basis::from_cols(x * unit, up * unit, -w.look * unit), p)
    }
    /// Has the last bit of it gone under?
    #[func]
    fn under(&self, id: i64) -> bool {
        self.w.get(&id).is_none_or(|w| w.under)
    }
    /// Where the body goes through the sand, the place nearest to the head, and how far down the body that is. w is -1 if it lies on top or is all under.
    #[func]
    fn hole(&self, id: i64) -> Vector4 {
        let (Some(l), Some(w)) = (&self.land, self.w.get(&id)) else { return Vector4::new(0.0, 0.0, 0.0, -1.0) };
        let l = Under(&l.bind(), self.sea);
        let over = |q: Vector3| q.y - l.height(q.x, q.z) + 1.0;
        let mut a = w.head;
        for (k, &b) in w.ring.iter().enumerate() {
            let (u, v) = (over(a), over(b));
            if u * v < 0.0 {
                let q = a.lerp(b, u / (u - v));
                return Vector4::new(q.x, q.y + 1.0, q.z, k as f32);
            }
            a = b;
        }
        Vector4::new(0.0, 0.0, 0.0, -1.0)
    }
    /// Where a rider stands. Follows from the ring, so nobody slides over it.
    #[func]
    fn seat(&self, id: i64) -> Vector3 {
        self.w.get(&id).map_or(Vector3::ZERO, |w| top(&w.ring, &w.up, &w.fat, w.big, RIDER).origin)
    }
    /// The same on any other ring, for whoever sits behind, with the way it goes there and which side is up. Not scaled.
    #[func]
    fn back(&self, id: i64, ring: i64) -> Transform3D {
        self.w.get(&id).map_or(Transform3D::IDENTITY, |w| {
            top(&w.ring, &w.up, &w.fat, w.big, ring.clamp(1, RINGS as i64 - 2) as usize)
        })
    }
    /// Somebody is in it: from now on ring `ring` is wider, `k` from 0 to 1, and those beside it a little.
    #[func]
    fn bulge(&mut self, id: i64, k: f32, ring: f32) {
        if let Some(w) = self.w.get_mut(&id) {
            w.full = Vector2::new(k.clamp(0.0, 1.0), ring);
        }
    }
    /// Struck from inside.
    #[func]
    fn writhe(&mut self, id: i64) {
        if let Some(w) = self.w.get_mut(&id) {
            w.throw.y = 1.0;
        }
    }
    /// The middle of the ring they are in, level, looking the way it goes.
    #[func]
    fn belly(&self, id: i64) -> Transform3D {
        self.w.get(&id).map_or(Transform3D::IDENTITY, |w| {
            let d = w.ring[BELLY - 1] - w.ring[BELLY + 1];
            Transform3D::new(Basis::from_axis_angle(Vector3::UP, (-d.x).atan2(-d.z)), w.ring[BELLY])
        })
    }
    #[func]
    fn known(&self, id: i64) -> bool {
        self.w.contains_key(&id)
    }
    #[func]
    fn head(&self, id: i64) -> Vector3 {
        self.w.get(&id).map_or(Vector3::ZERO, |w| w.head)
    }
    #[func]
    fn count(&self) -> i64 {
        self.xf.len() as i64
    }
    #[func]
    fn buffer(&mut self) -> PackedFloat32Array {
        for (m, o) in self.xf.iter().zip(self.buf.as_chunks_mut::<W>().0) {
            let (b, p) = (m.basis.rows, m.origin);
            o[..12].copy_from_slice(&[
                b[0].x, b[0].y, b[0].z, p.x, b[1].x, b[1].y, b[1].z, p.y, b[2].x, b[2].y, b[2].z, p.z,
            ]);
        }
        PackedFloat32Array::from(&self.buf[..])
    }
    #[func]
    fn rings(&self) -> Array<Transform3D> {
        self.xf.iter().copied().collect()
    }
    /// Every third ring that touches the surface, with the direction it moves in: these push the sand aside.
    #[func]
    fn rubs(&self, id: i64) -> PackedVector4Array {
        let (Some(l), Some(w)) = (&self.land, self.w.get(&id)) else { return PackedVector4Array::new() };
        let l = Under(&l.bind(), self.sea);
        (0..RINGS - 1)
            .step_by(3)
            .filter(|&k| (w.ring[k].y - l.height(w.ring[k].x, w.ring[k].z)).abs() < R * w.big)
            .map(|k| {
                let (q, d) = (w.ring[k], w.ring[k] - w.ring[k + 1]);
                Vector4::new(q.x, q.y, q.z, (-d.x).atan2(-d.z))
            })
            .collect()
    }
    /// The nearest point to `p` that is at least `room` away from every hide. For the camera.
    #[func]
    fn clear(&self, p: Vector3, room: f32) -> Vector3 {
        let mut p = p;
        for w in self.w.values() {
            let r = R * w.big + room;
            if w.head.distance_to(p) > 190.0 * w.big {
                continue;
            }
            for _ in 0..2 {
                let mut a = w.head;
                for (k, &b) in w.ring.iter().enumerate() {
                    let v = b - a;
                    let t = ((p - a).dot(v) / v.length_squared().max(1e-4)).clamp(0.0, 1.0);
                    let q = a + v * t;
                    let d = p - q;
                    let far = d.length();
                    if far < r {
                        p = q + (d + w.up[k] * 0.05).try_normalized().unwrap_or(Vector3::UP) * r;
                    }
                    a = b;
                }
            }
        }
        p
    }
    /// Somebody at `from` gets hold of it. Kept as an angle round the rider's ring, so that the way up goes over the hide and never through it.
    #[func]
    fn grab(&mut self, id: i64, from: Vector3) {
        if let Some(w) = self.w.get_mut(&id) {
            let (c, u) = (w.ring[RIDER], w.up[RIDER]);
            let d = (w.ring[RIDER - 1] - w.ring[RIDER + 1]).try_normalized().unwrap_or(Vector3::FORWARD);
            let v = from - c;
            let (a, b) = (v.dot(d.cross(u)), v.dot(u));
            w.grip = Vector3::new(a.atan2(b).clamp(-1.9, 1.9), (a * a + b * b).sqrt(), v.dot(d));
        }
    }
    /// Where the climber is, `k` from 0 on the sand to 1 on top.
    #[func]
    fn climb(&self, id: i64, from: Vector3, k: f32) -> Vector3 {
        let Some(w) = self.w.get(&id) else { return from };
        let (c, u) = (w.ring[RIDER], w.up[RIDER]);
        let d = (w.ring[RIDER - 1] - w.ring[RIDER + 1]).try_normalized().unwrap_or(Vector3::FORWARD);
        let x = d.cross(u);
        let top = BACK * w.fat[RIDER] * w.big;
        let a = w.grip.x * (1.0 - s(0.2, 1.0, k));
        let r = mix(w.grip.y.max(top), top, s(0.0, 0.5, k));
        let on = c + (x * a.sin() + u * a.cos()) * r + d * (w.grip.z * (1.0 - s(0.0, 0.9, k)));
        from.lerp(on, s(0.0, 0.5, k))
    }
    /// How far, seen from above, something standing there must give way to the hides that lie on or come through the sand.
    #[func]
    fn aside(&self, p: Vector3, room: f32) -> Vector2 {
        let Some(l) = &self.land else { return Vector2::ZERO };
        let l = Under(&l.bind(), self.sea);
        let from = Vector2::new(p.x, p.z);
        let mut q = from;
        for w in self.w.values() {
            let r = R * w.big;
            if w.head.distance_to(p) > 190.0 * w.big {
                continue;
            }
            for _ in 0..3 {
                for (k, &b) in w.ring.iter().enumerate() {
                    let over = b.y - l.height(b.x, b.z);
                    if over < -r * 0.8 || over > r * 2.0 {
                        continue;
                    }
                    let v = q - Vector2::new(b.x, b.z);
                    let far = v.length();
                    let most = r * w.fat[k] + room;
                    if far >= most {
                        continue;
                    }
                    let way = if far > 0.6 {
                        v / far
                    } else {
                        let x = Vector3::UP.cross(w.up[k]).try_normalized().unwrap_or(Vector3::RIGHT);
                        Vector2::new(x.x, x.z)
                    };
                    q += way * (most - far);
                }
            }
        }
        q - from
    }
    #[func]
    fn forget(&mut self, id: i64) {
        self.w.remove(&id);
        self.apart.remove(&id);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    /// Whoever sits behind the rider sits in one line with them, a ring apart, on a serpent that lies straight.
    #[test]
    fn row_behind_the_rider() {
        let (yaw, big) = (0.7f32, 1.0);
        let f = Vector3::new(-yaw.sin(), 0.0, -yaw.cos());
        let mut ring = [Vector3::ZERO; RINGS];
        for (k, r) in ring.iter_mut().enumerate() {
            *r = -f * (NECK + GAP * k as f32);
        }
        let at = |k| top(&ring, &[Vector3::UP; RINGS], &[1.0; RINGS], big, k);
        let rider = at(RIDER).origin;
        assert!((rider.y - BACK).abs() < 1e-4);
        for k in 3..=6 {
            let (a, b) = (at(k - 1).origin, at(k));
            let step = a.distance_to(b.origin);
            assert!((5.0..6.5).contains(&step), "ring {k}: {step} m");
            let way = (rider - b.origin).normalized();
            assert!(
                way.distance_to(f) < 1e-3
                    && (-b.basis.col_c()).distance_to(f) < 1e-3
                    && (b.basis.col_b() - Vector3::UP).length() < 1e-3,
                "ring {k} is out of line"
            );
        }
    }
    /// The leap: it comes from below, is up where the simulation bites, hangs, and is down again with the slam. No jump anywhere on the way.
    #[test]
    fn the_leap_comes_from_below_and_lands() {
        let y = |t: f32| glide(&LEAP, t).0;
        let ahead = |t: f32| glide(&AHEAD, t).0;
        assert!(y(0.45) < -6.0 && y(1.1) == 7.0 && ahead(1.1) == 1.0 && y(2.7) == 24.0 && y(SLAM) < 2.5);
        let mut old = (y(0.45), ahead(0.0));
        for i in 1..=550 {
            let t = i as f32 * 0.01;
            let new = (y(t.max(0.45)), ahead(t));
            assert!(
                (new.0 - old.0).abs() < 0.3 && new.1 >= old.1 - 0.02 && new.1 - old.1 < 0.15,
                "at {t}: {old:?} {new:?}"
            );
            old = new;
        }
    }
    /// A back is up when it crawls, and over the top of the leap it does not roll round.
    #[test]
    fn the_back_stays_on_top() {
        let f = Vector3::new(0.0, 0.0, -1.0);
        assert!(frame(f, f, 0.0).1.distance_to(Vector3::UP) < 1e-4);
        let mut old = Vector3::UP;
        for i in 0..=180 {
            let a = (90.0 - i as f32).to_radians();
            let dir = f * a.cos() + Vector3::UP * a.sin();
            let (x, up) = frame(dir, f, 0.0);
            assert!(up.dot(dir).abs() < 1e-4 && x.dot(dir).abs() < 1e-4 && (x.length() - 1.0).abs() < 1e-4);
            if i > 0 {
                assert!(up.distance_to(old) < 0.05, "rolled at {i}");
            }
            old = up;
        }
    }
    /// A serpent lying straight along -z, its back `R` above its middle.
    fn straight() -> NativeWorms {
        let mut ring = [Vector3::ZERO; RINGS];
        for (k, r) in ring.iter_mut().enumerate() {
            *r = Vector3::new(0.0, 0.0, NECK + GAP * k as f32);
        }
        let worm = Worm {
            way: VecDeque::new(),
            does: Does::Circle,
            from: 0.0,
            high: 0.0,
            look: Vector3::FORWARD,
            aim: Vector3::FORWARD,
            head: Vector3::ZERO,
            ring,
            up: [Vector3::UP; RINGS],
            fat: [1.0; RINGS],
            gone: 0.0,
            yaw: 0.0,
            turn: 0.0,
            sway: 0.0,
            crawl: 0.0,
            fall: 0.0,
            since: 0.0,
            thud: 9.0,
            off: Vector3::ZERO,
            base: Vector3::ZERO,
            slip: Vector2::ZERO,
            arch: 0.0,
            grip: Vector3::ZERO,
            big: 1.0,
            under: false,
            full: Vector2::ZERO,
            throw: Vector2::ZERO,
            beat: 0.0,
        };
        let mut w = NativeWorms {
            land: None,
            sea: f32::NEG_INFINITY,
            w: FxHashMap::default(),
            xf: vec![],
            buf: vec![],
            apart: FxHashMap::default(),
        };
        w.w.insert(1, worm);
        w
    }
    /// Whoever climbs up from either side goes over the hide, never through it, and ends where a rider sits.
    #[test]
    fn the_way_up_goes_over_the_hide() {
        let mut w = straight();
        let c = w.w[&1].ring[RIDER];
        for side in [-1.0, 1.0] {
            let from = c + Vector3::new(side * (R + 1.0), -2.0, 1.0);
            w.grab(1, from);
            assert!(w.climb(1, from, 0.0).distance_to(from) < 1e-4);
            for i in 1..=50 {
                let p = w.climb(1, from, i as f32 * 0.02);
                if i >= 25 {
                    let out = Vector2::new(p.x - c.x, p.y - c.y).length();
                    assert!(out >= BACK - 0.01 && p.x * side >= -1e-4, "{side} {i}: {out}");
                }
            }
            assert!(w.climb(1, from, 1.0).distance_to(w.seat(1)) < 1e-3);
        }
    }
    /// The camera is pushed out of the hide, and left alone where there is none.
    #[test]
    fn the_camera_stays_out_of_the_hide() {
        let mut w = straight();
        let c = w.w[&1].ring[5];
        for d in
            [Vector3::new(1.0, 0.0, 0.0), Vector3::new(0.0, -2.0, 0.0), Vector3::new(R - 0.5, 0.0, 0.0), Vector3::ZERO]
        {
            let p = w.clear(c + d, 0.5);
            let off = Vector2::new(p.x - c.x, p.y - c.y).length();
            assert!(off > R + 0.4, "{d:?}: {off}");
        }
        let far = c + Vector3::new(20.0, 0.0, 0.0);
        assert_eq!(w.clear(far, 0.5), far);
        w.forget(1);
        assert_eq!(w.clear(c, 0.5), c);
    }
}
