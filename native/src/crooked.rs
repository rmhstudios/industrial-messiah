//! The crooked serpent (Isaiah 27:1): one, three times as large as those of the grass. Its body is not dragged after its head as theirs is (worm.rs): each of
//! the things it does is a line it lies along, so that the host, every machine and a picture of it agree about where it is. Lengths here are in units of the
//! models in tools/blender/serpent.py, which are those of the other serpents, and `unit` makes metres of them.
use crate::terrain::NativeTerrain;
use godot::prelude::*;
use std::f32::consts::TAU;

const SIZE: f32 = 1.75; // as in worm.rs: models are built smaller, so that `big` means the same for both
const RINGS: usize = 25;
const PARTS: usize = RINGS + 1; // the neck, then the rings
const NECK: f32 = 1.9; // from where the head is joined to the middle of the neck
const GAP: f32 = 3.1;
const REST: f32 = 2.1; // how high the middle of a ring lies when it rests on the ground
const STEPS: usize = 6; // samples of a line between two of its points

fn s(a: f32, b: f32, x: f32) -> f32 { crate::noise::smooth(a, b, x) }
fn mix(a: f32, b: f32, k: f32) -> f32 { a + (b - a) * k }
/// A zigzag from -1 to 1 once in every 1 of `x`, its corners only just rounded: what makes it crooked.
fn kink(x: f32) -> f32 { ((x * TAU).sin() * 0.97).asin() / 0.97f32.asin() }
/// How thick ring `k` is, against the thickest.
fn taper(k: usize) -> f32 { 1.0 - 0.60 * ((k as f32 - 12.0) / (PARTS as f32 - 13.0)).clamp(0.0, 1.0).powf(1.3) }

/// Where each part lies, in units behind the head, and how thick it is there. The last is the tail, whose own middle is its front.
fn places() -> [(f32, f32); PARTS + 1] {
    let mut o = [(0.0, 1.0); PARTS + 1]; let mut at = NECK;
    for k in 0..PARTS { let t = if k == 0 { 0.96 } else { taper(k) }; o[k] = (at, t); at += GAP * mix(t, taper(k + 1), 0.5); }
    let t = taper(PARTS - 1); o[PARTS] = (at - GAP * t + 3.2 * t, t); o
}

/// A line through points, head first, walked by its length. Past the last one it goes straight on.
struct Line { p: Vec<Vector3>, far: Vec<f32> }
impl Line {
    fn through(k: &[Vector3]) -> Line {
        let n = k.len(); let g = |i: isize| k[i.clamp(0, n as isize - 1) as usize]; let mut p = Vec::with_capacity(n * STEPS);
        for i in 0..n - 1 {
            let (a, b, c, d) = (g(i as isize - 1), g(i as isize), g(i as isize + 1), g(i as isize + 2));
            for j in 0..STEPS { let t = j as f32 / STEPS as f32; p.push((b * 2.0 + (c - a) * t + (a * 2.0 - b * 5.0 + c * 4.0 - d) * (t * t) + (b * 3.0 - a - c * 3.0 + d) * (t * t * t)) * 0.5); }
        }
        p.push(k[n - 1]); Line::of(p)
    }
    fn of(p: Vec<Vector3>) -> Line { let mut far = vec![0.0]; for i in 1..p.len() { far.push(far[i - 1] + p[i].distance_to(p[i - 1])); } Line { p, far } }
    fn at(&self, x: f32) -> Vector3 {
        let n = self.p.len(); let i = self.far.partition_point(|&v| v < x);
        if i == 0 { return self.p[0] + (self.p[0] - self.p[1]).try_normalized().unwrap_or(Vector3::FORWARD) * -x.min(0.0); }
        if i >= n { return self.p[n - 1] + (self.p[n - 1] - self.p[n - 2]).try_normalized().unwrap_or(Vector3::BACK) * (x - self.far[n - 1]); }
        self.p[i - 1].lerp(self.p[i], (x - self.far[i - 1]) / (self.far[i] - self.far[i - 1]).max(1e-5))
    }
}

/// What it does, worked out: the line of its body (x right, y above how it would rest, -z ahead), where its head looks, and how far it has its jaws open and its eyes shut.
struct Pose { line: Line, look: Vector3, jaw: f32, shut: f32, roll: f32 }

/// `ring`: of a coil, in units.
fn pose_of(what: &str, t: f32, ring: f32) -> Pose {
    let v = |x: f32, y: f32, z: f32| Vector3::new(x, y, z); let sway = (t * 0.9).sin(); let breath = (t * 1.6).sin();
    // What lies behind, on the ground, in sharp bends.
    let behind = |mut front: Vec<Vector3>, z: f32| -> Vec<Vector3> { for (x, dz) in [(-4.5, 2.0), (-8.5, 6.0), (-4.0, 10.0), (4.5, 9.5), (9.5, 14.0), (5.0, 19.0), (-4.0, 18.0), (-9.0, 23.0), (-3.0, 27.0), (6.0, 28.0), (11.0, 33.0), (5.0, 38.0), (-5.0, 37.0), (-9.0, 43.0)] { front.push(v(x + 0.5 * (t * 0.7 + dz * 0.3).sin(), 0.0, z + dz)); } front };
    let (pts, look, jaw, shut, roll): (Vec<Vector3>, Vector3, f32, f32, f32) = match what {
        "rear" => (behind(vec![v(sway, 17.0 + breath * 0.3, -4.0), v(sway * 0.7, 17.0, 0.0), v(-1.2, 14.0, 4.0), v(0.3, 10.0, 2.0), v(1.6, 6.0, -1.5), v(1.0, 1.8, -0.5), v(0.3, 0.0, 4.0), v(0.0, 0.0, 9.0)], 9.0), v(sway * 0.12, -0.28, -1.0), 0.42 + 0.05 * breath, 0.0, 0.0),
        "strike" => (behind(vec![v(0.0, -0.1, -13.0), v(0.0, 1.0, -9.5), v(0.4, 5.0, -6.0), v(0.9, 7.8, -1.5), v(0.3, 6.5, 2.5), v(-0.5, 2.5, 5.0), v(0.0, 0.0, 8.0)], 8.0), v(0.05, -0.07, -1.0), 0.07, 0.25, 0.09),
        "breathe" => (behind(vec![v(sway * 0.8, 3.6 + breath * 0.2, -9.0), v(sway * 0.4, 5.0, -5.5), v(-0.6, 8.6, -1.5), v(0.8, 8.0, 2.5), v(1.0, 3.2, 5.0), v(0.0, 0.0, 8.0)], 8.0), v(sway * 0.22, -0.13, -1.0), 0.66 + 0.04 * (t * 7.0).sin(), 0.15, 0.0),
        "lay" => (vec![v(0.0, -0.25, -13.0), v(0.0, 0.0, -9.0), v(1.0, 0.7 + breath * 0.1, -5.0), v(4.5, 0.2, -2.0), v(9.5, 0.0, -2.5), v(12.5, 0.0, 2.5), v(8.5, 0.0, 6.5), v(1.5, 0.0, 5.0), v(-5.0, 0.0, 7.5), v(-8.0, 0.0, 13.0), v(-3.0, 0.0, 17.0), v(5.0, 0.0, 16.0), v(12.0, 0.0, 19.0), v(14.0, 0.0, 26.0), v(8.0, 0.0, 31.0), v(-2.0, 0.0, 29.0), v(-10.0, 0.0, 33.0)], v(-0.04, -0.03, -1.0), 0.0, 0.55 + 0.45 * s(2.0, 6.0, t), 0.14),
        "coil" => {
            // round the middle of the place, head low and turned in. What is left over when the ring is closed but for its gap lies outside.
            let r = ring.max(6.0); let most = TAU - 1.0; let mut p = Vec::with_capacity(140);
            for i in 0..140 { let d = i as f32 * 0.6; let a = d / r; let out = (a - most).max(0.0) * 7.0; let q = r + out + 1.9 * kink(d / 14.0 - t * 0.12) * s(6.0, 14.0, d); p.push(v(q * a.cos(), 4.2 * (1.0 - s(0.0, 11.0, d)), q * a.sin())); }
            let line = Line::of(p); let ahead = (line.at(0.0) - line.at(5.0)).normalized(); let in_ = -line.at(0.0).normalized(); let look = (ahead * 0.55 + in_ * 0.8 + Vector3::UP * -0.18).normalized();
            return Pose { line, look, jaw: 0.34 + 0.06 * breath, shut: 0.0, roll: 0.0 };
        }
        "swim" => {
            // under the ground, with the crown, the back and the saw on it showing. It goes straight but for its bends
            let p = (0..120).map(|i| { let d = i as f32; let u = t * 5.0 - d; v(2.7 * kink(u / 19.0) * s(0.0, 9.0, d), mix(-2.3, -3.9 + 1.7 * (u * TAU / 17.0).sin().max(0.0), s(2.0, 8.0, d)), d - 12.0) }).collect();
            return Pose { line: Line::of(p), look: v(-0.1 * (t * 5.0 * TAU / 19.0).cos(), 0.07, -1.0).normalized(), jaw: 0.0, shut: 0.1, roll: 0.0 };
        }
        _ => {
            // circle: round and round with all of it out of the ground, its bends rising in arches one after another
            let r = 17.0f32; let gone = t * 4.0;
            let p = (0..170).map(|i| { let d = i as f32 * 0.6; let u = gone - d; let a = u / r; let q = r + 2.3 * kink(u / 17.0) * s(0.0, 8.0, d); let arch = (u * TAU / 27.0 + 1.2).sin().max(0.0).powf(1.5) * 9.5 * (1.0 - s(44.0, 64.0, d)); v(q * a.cos(), mix(8.0 + 0.4 * breath, arch, s(2.0, 15.0, d)), q * a.sin()) }).collect();
            let line = Line::of(p); let ahead = (line.at(0.0) - line.at(7.0)).normalized(); let flat = Vector3::new(ahead.x, 0.0, ahead.z).normalized();
            return Pose { line, look: (flat + Vector3::UP * -0.1).normalized(), jaw: 0.16 + 0.1 * (t * 0.8).sin().max(0.0), shut: 0.0, roll: 0.0 };
        }
    };
    Pose { line: Line::through(&pts), look: look.normalized(), jaw, shut, roll }
}

/// Which side is its back where it goes along `d`, having `f` as the way it is heading: upright, the back looks away from what it faces.
fn frame(d: Vector3, f: Vector3, roll: f32) -> Basis {
    let up = Vector3::UP * d.dot(f) - f * d.y; let up = (up - d * up.dot(d)).try_normalized().unwrap_or_else(|| Vector3::UP.cross(d).cross(d).try_normalized().unwrap_or(-f));
    let x = d.cross(up).normalized(); let up = (up + x * roll).normalized(); Basis::from_cols(d.cross(up).normalized(), up, -d)
}

/// Everything about it in one frame of one machine, in metres, with the ground at 0 under it: the head, the parts behind it and the tail.
struct Shape { head: Transform3D, part: [Transform3D; PARTS + 1], jaw: f32, shut: f32 }
fn shape(what: &str, t: f32, big: f32, ring: f32) -> Shape {
    let unit = SIZE * big; let pose = pose_of(what, t, ring / unit); let places = places(); let ahead = Vector3::FORWARD;
    let at = |d: f32, thick: f32| -> Vector3 { let q = pose.line.at(d); Vector3::new(q.x, q.y + REST * thick, q.z) * unit };
    let flat = |d: Vector3| -> Vector3 { let q = Vector3::new(d.x, 0.0, d.z); let k = s(0.3, 0.75, q.length()); ahead.lerp(q.try_normalized().unwrap_or(ahead), k).try_normalized().unwrap_or(ahead) };
    let head = at(0.0, 1.0); let b = frame(pose.look, flat(pose.look), pose.roll);
    let mut part = [Transform3D::IDENTITY; PARTS + 1];
    for (k, &(d, thick)) in places.iter().enumerate() {
        let way = (at(d - 1.6 * thick, thick) - at(d + 1.6 * thick, thick)).try_normalized().unwrap_or(ahead);
        let q = if k == 0 { at(d, thick).lerp(head - pose.look * (d * unit), 0.35) } else { at(d, thick) };   // the neck goes on where the skull ends
        let way = if k == 0 { way.lerp(pose.look, 0.5).normalized() } else { way };
        let b = frame(way, flat(way), if k < PARTS && k > 0 { 0.11 * (k as f32 * 2.4).sin() } else { 0.0 });   // no two plates of its back stand quite alike
        part[k] = Transform3D::new(b * Basis::from_scale(Vector3::splat(unit * thick)), q);
    }
    Shape { head: Transform3D::new(b * Basis::from_scale(Vector3::splat(unit)), head), part, jaw: pose.jaw, shut: pose.shut }
}

#[derive(GodotClass)]
#[class(init, base = RefCounted)]
pub struct NativeCrooked { land: Option<Gd<NativeTerrain>>, last: Option<Shape>, mounds: Vec<Transform3D>, unit: f32 }

#[godot_api]
impl NativeCrooked {
    #[constant] const PARTS: i64 = PARTS as i64;
    #[func] fn setup(&mut self, land: Gd<NativeTerrain>) { self.land = Some(land); }
    /// Lays it out. `what`: "circle", "rear", "strike", "coil", "swim", "breathe" or "lay", `t` for how long it has been doing that. `at` and `yaw`: the middle of its
    /// place and which way it faces there. `big`: times the size of a serpent of the grass, 3 for this one. `ring`: metres round the middle, for a coil. `dt` above 0:
    /// it goes over from how it lay a moment ago, at 0 it is there at once. Returns where the head is, scaled.
    #[func] fn pose(&mut self, what: GString, t: f32, at: Vector2, yaw: f32, big: f32, ring: f32, dt: f32) -> Transform3D {
        let mut now = shape(&what.to_string(), t, big, ring); self.unit = SIZE * big;
        let land = self.land.as_ref().map(|l| l.bind()); let ground = |q: Vector3| land.as_ref().map_or(0.0, |l| l.height(q.x, q.z));
        // Into the world, and onto the ground: each part by the height under it, the head by that under its middle.
        let turn = Transform3D::new(Basis::from_axis_angle(Vector3::UP, yaw), Vector3::new(at.x, 0.0, at.y));
        let set = |x: Transform3D, over: Vector3| -> Transform3D { let mut x = turn * x; x.origin.y += ground(turn * over); x };
        let reach = now.head.basis.col_c().normalized() * (-4.0 * self.unit); now.head = set(now.head, now.head.origin + reach);
        for p in now.part.iter_mut() { *p = set(*p, p.origin); }
        if dt > 0.0 { if let Some(old) = &self.last { let k = 1.0 - (-dt * 6.0).exp(); now.head = old.head.interpolate_with(&now.head, k); for (p, o) in now.part.iter_mut().zip(old.part) { *p = o.interpolate_with(p, k); } now.jaw = mix(old.jaw, now.jaw, k); now.shut = mix(old.shut, now.shut, k); } }
        // Where it goes through the ground the earth is heaved up.
        self.mounds.clear(); let places = places();
        for (p, &(_, thick)) in now.part.iter().zip(places.iter()) {
            let u = self.unit * thick; let over = p.origin.y - ground(p.origin); if over > u * 1.3 || over < -u * 3.5 { continue; }
            let d = -p.basis.col_c(); let way = Vector3::new(d.x, 0.0, d.z).try_normalized().unwrap_or(Vector3::FORWARD);
            for o in [-0.5f32, 0.5] { let q = p.origin + way * (GAP * u * o) + way.cross(Vector3::UP) * (u * 3.1 * o.signum()); let b = Basis::from_axis_angle(Vector3::UP, (-way.x).atan2(-way.z) + o * 0.3); self.mounds.push(Transform3D::new(b * Basis::from_scale(Vector3::new(u * 1.35, u * (0.85 + 0.3 * o), u)), Vector3::new(q.x, ground(q) - u * 0.12, q.z))); }   // thrown up to either side
        }
        let head = now.head; drop(land); self.last = Some(now); head
    }
    /// The neck and then the rings, from the head back. Scaled.
    #[func] fn body(&self) -> Array<Transform3D> { self.last.as_ref().map_or_else(Array::new, |q| q.part[..PARTS].iter().copied().collect()) }
    #[func] fn tail(&self) -> Transform3D { self.last.as_ref().map_or(Transform3D::IDENTITY, |q| q.part[PARTS]) }
    /// Where the earth is heaved up, for the mound of serpent.py.
    #[func] fn mounds(&self) -> Array<Transform3D> { self.mounds.iter().copied().collect() }
    /// How the lower jaw hangs, for the part "jaw" of the head.
    #[func] fn jaw(&self) -> Basis { Basis::from_axis_angle(Vector3::RIGHT, -self.last.as_ref().map_or(0.0, |q| q.jaw)) }
    /// The parts "lid0" to "lid3" of the head: left and right above, left and right below.
    #[func] fn lid(&self, i: i64) -> Basis {
        let side = if i % 2 == 0 { -1.0 } else { 1.0 }; let shut = self.last.as_ref().map_or(0.0, |q| q.shut.clamp(0.0, 1.0)); let n = Vector3::new(side * 0.90, 0.16, -0.40).normalized(); let (to, far) = if i < 2 { (Vector3::DOWN, 0.95) } else { (Vector3::UP, 0.55) };
        Basis::from_axis_angle(n.cross(to).normalized(), shut * far)
    }
    /// Where its breath comes out, -Z the way it goes.
    #[func] fn mouth(&self) -> Transform3D {
        self.last.as_ref().map_or(Transform3D::IDENTITY, |q| { let h = q.head; let b = h.basis.orthonormalized() * Basis::from_axis_angle(Vector3::RIGHT, -q.jaw * 0.5); Transform3D::new(b, h * Vector3::new(0.0, -0.55, -7.2)) })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    const DOES: [&str; 7] = ["circle", "rear", "strike", "coil", "swim", "breathe", "lay"];
    const M: f32 = SIZE * 3.0;
    fn lying() -> f32 { REST * M }
    /// No pose pulls it apart or folds it into itself: each part is about one ring from the next.
    #[test]
    fn whole_in_every_pose() {
        for what in DOES { for t in [0.0, 1.3, 7.0, 40.0] {
            let q = shape(what, t, 3.0, 60.0);
            for k in 1..PARTS { let d = q.part[k - 1].origin.distance_to(q.part[k].origin) / M; let want = places()[k].0 - places()[k - 1].0; assert!(d < want * 1.2 && d > want * 0.55, "{what} {t}: ring {k} is {d} from the one before, not {want}"); }
            assert!(q.head.origin.distance_to(q.part[0].origin) < 3.5 * M, "{what} {t}: the head is off");
        } }
    }
    /// Reared it stands high above what it does otherwise, struck down and laid down its head is on the ground.
    #[test]
    fn head_up_and_down() {
        assert!(shape("rear", 0.0, 3.0, 0.0).head.origin.y > 80.0);
        for what in ["strike", "lay"] { let y = shape(what, 0.0, 3.0, 0.0).head.origin.y; assert!((y - lying()).abs() < 4.0, "{what}: {y}"); }
    }
    /// A coil is a ring of the size asked for, with a way out between head and body.
    #[test]
    fn coil_round_the_middle() {
        let q = shape("coil", 0.0, 3.0, 60.0);
        for k in 2..12 { let o = q.part[k].origin; let r = Vector2::new(o.x, o.z).length(); assert!((50.0..70.0).contains(&r), "ring {k} at {r}"); }
        let way = (0..=PARTS).map(|k| q.part[k].origin).all(|o| { let a = o.z.atan2(o.x).rem_euclid(TAU); !(TAU - 0.8..TAU - 0.3).contains(&a) || Vector2::new(o.x, o.z).length() > 80.0 }); assert!(way, "no gap");
    }
    /// Swimming, only its back shows. Circling, all of it is out of the ground, arches and all.
    #[test]
    fn under_and_over() {
        let q = shape("swim", 3.0, 3.0, 0.0); assert!(q.part.iter().all(|p| p.origin.y < M * 1.5) && q.part.iter().any(|p| p.origin.y > -M * 0.5));
        let q = shape("circle", 3.0, 3.0, 0.0); assert!(q.part[..PARTS].iter().all(|p| p.origin.y > 0.5 * M)); assert!(q.part.iter().any(|p| p.origin.y > 6.0 * M), "no arch");
    }
}
