//! What raiders do, one game tick at a time: keep arm's length, choose somebody to strike or something to burn, walk there round what is not worth it.
//! Some keep a post, some want a thing that is no building, a harvester above all: both are places in their row, and what happens there is the part `wrath`'s.
//! Whom a blow hurts stays in `Sim._enemy_strike`. Same rules as before in script, see `tests/unit.gd` test_foes.
use crate::{factory::NativeFactory, terrain::NativeTerrain};
use godot::prelude::*;
use std::f32::consts::{PI, TAU};

/// Numbers per raider, in and out: [id, sort, x, z, yaw, state, t, cd, target x, z, building, how, veer, post x, z, leash, goal x, z, reach]
/// leash: metres from the post at which nobody is worth following any more. With nobody in sight they walk back to it. 0: they keep none.
/// reach: metres from the goal at which they have it. They stand there and wait for what `Sim` makes of it. 0: they want none, and burn buildings.
pub const ROW: usize = 19;
const POST: f32 = 1.5; // metres from it that count as there
const WALK: f32 = 0.0; const WIND: f32 = 1.0; const STAGGER: f32 = 2.0; const STRUCK: f32 = 3.0; const COWED: f32 = 4.0; // STRUCK: goes on walking, and its blow lands now. COWED: a lion makes it stagger now

#[derive(Clone, Copy, Default)]
struct Sort { speed: f32, range: f32, wind: f32, cd: f32, see: f32 }

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeFoes { sorts: Vec<Sort>, base: Base<RefCounted> }

fn turn(from: f32, to: f32, by: f32) -> f32 { let d = (to - from) % TAU; let d = (2.0 * d) % TAU - d; from + by.clamp(d.abs() - PI, d.abs()) * if d >= 0.0 { 1.0 } else { -1.0 } }
fn len(v: [f32; 2]) -> f32 { (v[0] * v[0] + v[1] * v[1]).sqrt() }
fn unit(v: [f32; 2]) -> [f32; 2] { let l = len(v); if l > 0.0 { [v[0] / l, v[1] / l] } else { [0.0; 2] } }
fn nearest(at: [f32; 2], of: &[[f32; 3]], within: f32) -> Option<(f32, [f32; 2])> {
    let mut best = None; let mut bd = within; for o in of { let q = len([o[0] - at[0], o[1] - at[1]]); if q < bd { bd = q; best = Some((q, [o[0], o[1]])); } } best
}

#[godot_api]
impl NativeFoes {
    /// Per sort of raider: speed, range, seconds of drawing back, seconds between blows, how far it sees people.
    #[func] fn setup(&mut self, v: PackedFloat32Array) { self.sorts = v.as_slice().chunks_exact(5).map(|c| Sort { speed: c[0], range: c[1], wind: c[2], cd: c[3], see: c[4] }).collect(); }
    /// The nearest of these points within reach: its index, or -1.
    #[func]
    fn nearest(at: PackedVector2Array, p: Vector2, within: f32) -> i64 {
        let (mut best, mut bd) = (-1, within); for (i, o) in at.as_slice().iter().enumerate() { let q = o.distance_to(p); if q < bd { bd = q; best = i as i64; } } best
    }
    /// lions: x and z of whoever has one beside them, and within how many metres raiders flinch. shy: ids of those that have flinched already.
    /// people: those on foot who live. guards: the brothers. goat: who bears the blame, x and z and from how far off raiders want nobody else.
    #[func]
    #[allow(clippy::too_many_arguments)]
    fn step(&self, dt: f32, rows: PackedFloat32Array, people: PackedVector2Array, guards: PackedVector2Array, goat: Vector3, lions: PackedVector3Array, shy: PackedInt32Array, fac: Gd<NativeFactory>, land: Gd<NativeTerrain>) -> PackedFloat32Array {
        let (fac, land) = (fac.bind(), land.bind()); let mut out = rows.as_slice().to_vec(); let n = out.len() / ROW; let flat = |v: &PackedVector2Array| v.as_slice().iter().map(|p| [p.x, p.y, 0.0]).collect::<Vec<_>>(); let (people, guards) = (flat(&people), flat(&guards));
        for i in 0..n {
            let mut e = [0.0f32; ROW]; e.copy_from_slice(&out[i * ROW..(i + 1) * ROW]); let Some(d) = self.sorts.get(e[1] as usize) else { continue }; e[6] += dt; e[7] = (e[7] - dt).max(0.0); let mut p = [e[2], e[3]];
            // arm's length from each other, also while striking, so a mob surrounds you instead of stacking up
            let mut push = [0.0f32; 2];
            for o in 0..n { if o == i { continue; } let a = [p[0] - out[o * ROW + 2], p[1] - out[o * ROW + 3]]; if a[0].abs() >= 1.9 || a[1].abs() >= 1.9 { continue; } let gap = len(a); if gap < 1.9 { let w = if gap > 0.01 { [a[0] / gap, a[1] / gap] } else { [e[0].cos(), e[0].sin()] }; push[0] += w[0] * (1.9 - gap); push[1] += w[1] * (1.9 - gap); } }
            if push != [0.0; 2] { let k = 4.5 * dt / len(push).max(1.0); let q = [p[0] + push[0] * k, p[1] + push[1] * k]; if !fac.stands(q[0], q[1]) { p = q; } }
            let ready = e[5] != WIND; self.one(&mut e, &mut p, d, dt, &people, &guards, [goat.x, goat.y, goat.z], &fac, &land);
            // a blow at a person or a building begins here, and nowhere else
            if ready && e[5] == WIND && lions.as_slice().iter().any(|l| len([l.x - p[0], l.y - p[1]]) <= l.z) && !shy.as_slice().contains(&(e[0] as i32)) { e[5] = COWED; e[7] = d.cd; }
            e[2] = p[0]; e[3] = p[1]; out[i * ROW..(i + 1) * ROW].copy_from_slice(&e);
        }
        PackedFloat32Array::from(out)
    }
}
impl NativeFoes {
    #[allow(clippy::too_many_arguments)]
    fn one(&self, e: &mut [f32; ROW], p: &mut [f32; 2], d: &Sort, dt: f32, people: &[[f32; 3]], guards: &[[f32; 3]], goat: [f32; 3], fac: &NativeFactory, land: &NativeTerrain) {
        if e[5] == STAGGER { if e[6] > 0.9 { e[5] = WALK; } return; }
        if e[5] == WIND { if e[6] >= d.wind { e[5] = STRUCK; e[7] = d.cd; e[6] = 0.0; } return; }
        // the scapegoat, else somebody close by, else what they came for, else the nearest building worth burning. Whoever keeps a post sees only who comes near it:
        // so they never stand at the end of the leash, one step to and one step fro
        let (post, leash) = ([e[13], e[14]], e[15]); let held = |q: [f32; 2]| leash <= 0.0 || len([q[0] - post[0], q[1] - post[1]]) <= leash;
        let near = |of: &[[f32; 3]], within: f32| if leash > 0.0 { nearest(*p, &of.iter().filter(|o| held([o[0], o[1]])).copied().collect::<Vec<_>>(), within) } else { nearest(*p, of, within) };
        let foe = near(people, d.see); let far = len([goat[0] - p[0], goat[1] - p[1]]);
        let who = if far <= goat[2] && held([goat[0], goat[1]]) { Some((far, [goat[0], goat[1]])) } else { near(guards, foe.map_or(12.0, |f| f.0.min(12.0))).or(foe) };
        let aim = if who.is_some() { None } else if leash > 0.0 { Some((post, POST)) } else if e[18] > 0.0 { Some(([e[16], e[17]], e[18])) } else { None };
        if let Some((q, _)) = aim.filter(|(q, reach)| len([q[0] - p[0], q[1] - p[1]]) <= *reach) { if leash <= 0.0 { e[4] = turn(e[4], (p[0] - q[0]).atan2(p[1] - q[1]), dt * 7.0); } return; }
        let (bd, to) = match who.or(aim.map(|(q, _)| (1e9, q))) { Some(w) => w, None => {
            let place = fac.place(e[10] as i64).or_else(|| { let id = fac.prey(p[0], p[1]); e[10] = id as f32; fac.place(id) });
            match place { Some((x, z, size)) => ((len([x - p[0], z - p[1]]) - size).max(0.0), [x, z]), None => (1e9, [0.0; 2]) }
        } };
        let dir = [to[0] - p[0], to[1] - p[1]]; e[4] = turn(e[4], (-dir[0]).atan2(-dir[1]), dt * 7.0);
        if bd <= d.range * 0.85 { if e[7] <= 0.0 { e[5] = WIND; e[6] = 0.0; e[8] = to[0]; e[9] = to[1]; e[11] = if who.is_some() { 1.0 } else { 0.0 }; } return; }
        let way = unit(dir); let step = [way[0] * d.speed * dt, way[1] * d.speed * dt]; let on = |k: f32| [p[0] + way[0] * k, p[1] + way[1] * k]; let a = on(1.0);
        let hit = fac.wall_between(*p, a, land.height(a[0], a[1])).or_else(|| { let q = on(1.2); fac.id_on(q[0], q[1]) });
        e[12] = if e[12] > 0.0 { (e[12] - dt).max(0.0) } else { (e[12] + dt).min(0.0) };
        if let Some(id) = hit { if fac.safe(id) {
            // not worth burning: they go round it and keep to the side they began with
            let (x, z, _) = fac.place(id).unwrap_or_default(); let side = if e[12] != 0.0 { e[12].signum() } else if step[0] * (z - p[1]) - step[1] * (x - p[0]) >= 0.0 { -1.0 } else { 1.0 }; e[12] = side * 3.0;
            for a in [0.6f32, 1.1, 1.6, 2.2, 2.8] { let (s, c) = (a * side).sin_cos(); let w = [way[0] * c - way[1] * s, way[0] * s + way[1] * c]; if fac.id_on(p[0] + w[0] * 1.2, p[1] + w[1] * 1.2).is_none() { p[0] += w[0] * d.speed * dt; p[1] += w[1] * d.speed * dt; return; } }
            e[12] = -e[12]; return;
        } if !fac.low(id) { if e[7] <= 0.0 { let (x, z, _) = fac.place(id).unwrap_or_default(); e[10] = id as f32; e[5] = WIND; e[6] = 0.0; e[8] = x; e[9] = z; e[11] = 0.0; } return; } }
        p[0] += step[0]; p[1] += step[1];
    }
}
