//! Where vehicles on tracks can go. Everything built that is not low enough to roll over is a rectangle on the ground, and so is a hull,
//! turned as it stands. `depth` says how far a hull is in something, `way` leads round it all and keeps its distance where there is room.
use godot::prelude::*;
use std::cmp::Ordering;
use std::collections::BinaryHeap;

const CELL: f32 = 2.0; // metres, the tiles of the factory
const MOST: usize = 420; // cells along one side. A longer way is looked for on a coarser grid
const ROOM: [f32; 2] = [70.0, 260.0]; // metres it may lead round, beyond both ends. The second only when there is no way within the first
const YARD: f32 = 60.0; // metres round a goal that is built over in which a free spot is looked for
const SHUT: f32 = 1e9;

#[derive(Clone, Copy)]
struct Block {
    x0: f32,
    z0: f32,
    x1: f32,
    z1: f32,
    pad: bool,
}
impl Block {
    fn gap(&self, x: f32, z: f32) -> f32 {
        let dx = (self.x0 - x).max(x - self.x1).max(0.0);
        let dz = (self.z0 - z).max(z - self.z1).max(0.0);
        dx.hypot(dz)
    }
}
/// Middle, half its size, and the way it faces.
#[derive(Clone, Copy)]
struct Hull {
    x: f32,
    z: f32,
    hx: f32,
    hz: f32,
    fx: f32,
    fz: f32,
}
impl Hull {
    fn new(x: f32, z: f32, yaw: f32, hx: f32, hz: f32) -> Self {
        Hull { x, z, hx, hz, fx: -yaw.sin(), fz: -yaw.cos() }
    }
    /// Half of its shadow on an axis of length 1.
    fn on(&self, ax: f32, az: f32) -> f32 {
        (self.fx * ax + self.fz * az).abs() * self.hz + (self.fz * ax - self.fx * az).abs() * self.hx
    }
    /// Metres it would have to move to be out of the other one, 0 when they do not touch.
    fn within(&self, o: &Hull) -> f32 {
        let (dx, dz) = (o.x - self.x, o.z - self.z);
        let mut least = f32::MAX;
        for (ax, az) in [(self.fx, self.fz), (-self.fz, self.fx), (o.fx, o.fz), (-o.fz, o.fx)] {
            let over = self.on(ax, az) + o.on(ax, az) - (dx * ax + dz * az).abs();
            if over <= 0.0 {
                return 0.0;
            }
            least = least.min(over);
        }
        least
    }
}
#[derive(PartialEq)]
struct Open(f32, u32);
impl Eq for Open {}
impl PartialOrd for Open {
    fn partial_cmp(&self, o: &Self) -> Option<Ordering> {
        Some(self.cmp(o))
    }
}
impl Ord for Open {
    fn cmp(&self, o: &Self) -> Ordering {
        o.0.total_cmp(&self.0).then(o.1.cmp(&self.1))
    }
}

#[derive(Default)]
struct Roads {
    all: Vec<Block>,
}
impl Roads {
    fn depth(&self, h: &Hull, giant: bool, hulls: &[Hull]) -> f32 {
        let far = h.hx.hypot(h.hz);
        let built: f32 = self
            .all
            .iter()
            .filter(|b| (giant || !b.pad) && b.gap(h.x, h.z) < far)
            .map(|b| {
                h.within(&Hull {
                    x: (b.x0 + b.x1) * 0.5,
                    z: (b.z0 + b.z1) * 0.5,
                    hx: (b.x1 - b.x0) * 0.5,
                    hz: (b.z1 - b.z0) * 0.5,
                    fx: 0.0,
                    fz: 1.0,
                })
            })
            .sum();
        built + hulls.iter().map(|o| h.within(o)).sum::<f32>()
    }
    /// Does nothing come nearer than r to the straight line?
    fn clear(&self, a: (f32, f32), b: (f32, f32), r: f32, giant: bool) -> bool {
        self.all.iter().filter(|q| giant || !q.pad).all(|q| {
            let (mut lo, mut hi) = (0.0f32, 1.0f32);
            for (p, d, x0, x1) in [(a.0, b.0 - a.0, q.x0 - r, q.x1 + r), (a.1, b.1 - a.1, q.z0 - r, q.z1 + r)] {
                if d.abs() < 1e-5 {
                    if p <= x0 || p >= x1 {
                        return true;
                    }
                    continue;
                }
                let (u, v) = ((x0 - p) / d, (x1 - p) / d);
                lo = lo.max(u.min(v));
                hi = hi.min(u.max(v));
            }
            lo >= hi
        })
    }
    /// The corners of the way, without where it begins. `hard`: metres its middle always keeps from a building, `soft`: those it would like to.
    /// If one cannot get there, it ends where one comes nearest.
    fn way(&self, a: (f32, f32), b: (f32, f32), hard: f32, soft: f32, giant: bool, hulls: &[Hull]) -> Vec<(f32, f32)> {
        let (l, there) = self.search(a, b, hard, soft, giant, hulls, ROOM[0]);
        if there {
            l
        } else {
            self.search(a, b, hard, soft, giant, hulls, ROOM[1]).0
        }
    }
    /// The same within some metres round both ends, and whether it leads as close as anything can stand.
    #[allow(clippy::too_many_arguments)]
    fn search(
        &self,
        a: (f32, f32),
        b: (f32, f32),
        hard: f32,
        soft: f32,
        giant: bool,
        hulls: &[Hull],
        room: f32,
    ) -> (Vec<(f32, f32)>, bool) {
        let (x0, z0) = (a.0.min(b.0) - room, a.1.min(b.1) - room);
        let (w, d) = ((a.0 - b.0).abs() + 2.0 * room, (a.1 - b.1).abs() + 2.0 * room);
        let mut c = CELL;
        while w.max(d) / c > MOST as f32 {
            c *= 1.5;
        }
        let (x0, z0) = ((x0 / c).floor() * c, (z0 / c).floor() * c);
        let (nx, nz) = ((w / c) as usize + 2, (d / c) as usize + 2);
        let mid = |i: usize| (x0 + ((i % nx) as f32 + 0.5) * c, z0 + ((i / nx) as f32 + 0.5) * c);
        let cell =
            |p: (f32, f32)| (((p.0 - x0) / c) as usize).min(nx - 1) + (((p.1 - z0) / c) as usize).min(nz - 1) * nx;
        let mut cost = vec![1.0f32; nx * nz];
        let mut lay = |gap: &dyn Fn(f32, f32) -> f32, lx: f32, lz: f32, hx: f32, hz: f32| {
            let at = |v: f32, o: f32, n: usize| (((v - o) / c).floor().max(0.0) as usize).min(n - 1);
            if hx + soft < x0 || hz + soft < z0 || lx - soft > x0 + nx as f32 * c || lz - soft > z0 + nz as f32 * c {
                return;
            }
            for j in at(lz - soft, z0, nz)..=at(hz + soft, z0, nz) {
                for i in at(lx - soft, x0, nx)..=at(hx + soft, x0, nx) {
                    let k = i + j * nx;
                    let p = mid(k);
                    let g = gap(p.0, p.1);
                    // Who already stands too close may leave, so near the beginning a narrow spot is only dear.
                    let v = if g <= 0.0 {
                        SHUT
                    } else if g < hard {
                        if (p.0 - a.0).hypot(p.1 - a.1) < hard + 6.0 {
                            60.0
                        } else {
                            SHUT
                        }
                    } else if g < soft {
                        1.0 + 7.0 * (soft - g) / (soft - hard).max(0.1)
                    } else {
                        1.0
                    };
                    cost[k] = cost[k].max(v);
                }
            }
        };
        for q in self.all.iter().filter(|q| (giant || !q.pad) && q.gap(a.0, a.1) > 0.0) {
            lay(&|x, z| q.gap(x, z), q.x0, q.z0, q.x1, q.z1);
        }
        for h in hulls {
            let (ex, ez) = (h.on(1.0, 0.0), h.on(0.0, 1.0));
            let h = *h;
            lay(
                &|x, z| {
                    let (dx, dz) = (x - h.x, z - h.z);
                    ((dx * h.fx + dz * h.fz).abs() - h.hz)
                        .max(0.0)
                        .hypot(((dx * h.fz - dz * h.fx).abs() - h.hx).max(0.0))
                },
                h.x - ex,
                h.z - ez,
                h.x + ex,
                h.z + ez,
            );
        }
        // Something stands on the goal, as it always does on the cottage: the free cell next to it, or everything else would be searched in vain.
        let (from, mut to) = (cell(a), cell(b));
        let on = to;
        if cost[to] >= SHUT {
            let (i, j) = ((to % nx) as i32, (to / nx) as i32);
            let mut least = f32::MAX;
            let most = (YARD / c) as i32;
            let mut r = 1;
            while r <= most && least == f32::MAX {
                for v in -r..=r {
                    for u in -r..=r {
                        if u.abs().max(v.abs()) != r {
                            continue;
                        }
                        let (x, z) = (i + u, j + v);
                        if x < 0 || z < 0 || x >= nx as i32 || z >= nz as i32 {
                            continue;
                        }
                        let k = x as usize + z as usize * nx;
                        let p = mid(k);
                        let far = (p.0 - b.0).hypot(p.1 - b.1) + 0.2 * (p.0 - a.0).hypot(p.1 - a.1);
                        if cost[k] < SHUT && far < least {
                            least = far;
                            to = k;
                        }
                    }
                }
                r += 1;
            }
        }
        let goal = mid(to);
        let left = |i: usize| {
            let p = mid(i);
            let (dx, dz) = ((p.0 - goal.0).abs() / c, (p.1 - goal.1).abs() / c);
            dx.max(dz) + 0.4142 * dx.min(dz)
        };
        cost[from] = cost[from].min(60.0);
        let mut best = vec![f32::MAX; nx * nz];
        let mut back = vec![u32::MAX; nx * nz];
        let mut open = BinaryHeap::new();
        let (mut near, mut least) = (from, left(from));
        best[from] = 0.0;
        open.push(Open(least, from as u32));
        while let Some(Open(f, i)) = open.pop() {
            let i = i as usize;
            let l = left(i);
            if f > best[i] + l + 1e-3 {
                continue;
            }
            if l < least {
                least = l;
                near = i;
            }
            if i == to {
                break;
            }
            let (x, z) = ((i % nx) as i32, (i / nx) as i32);
            for (dx, dz) in [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)] {
                let (u, v) = (x + dx, z + dz);
                if u < 0 || v < 0 || u >= nx as i32 || v >= nz as i32 {
                    continue;
                }
                let k = u as usize + v as usize * nx;
                if cost[k] >= SHUT {
                    continue;
                }
                let g = best[i]
                    + if dx != 0 && dz != 0 { std::f32::consts::SQRT_2 } else { 1.0 } * (cost[k] + cost[i]) * 0.5;
                if g < best[k] - 1e-4 {
                    best[k] = g;
                    back[k] = i as u32;
                    open.push(Open(g + left(k), k as u32));
                }
            }
        }
        let mut l = vec![near];
        while back[l[l.len() - 1]] != u32::MAX {
            l.push(back[l[l.len() - 1]] as usize);
        }
        l.reverse();
        // Straight on wherever that is no nearer to anything than the way there was.
        let mut r = Vec::new();
        let mut i = 0;
        while i + 1 < l.len() {
            let mut far = i + 1;
            let mut dear = cost[l[i]].max(cost[l[i + 1]]);
            for j in i + 2..l.len() {
                dear = dear.max(cost[l[j]]);
                let (p, q) = (mid(l[i]), mid(l[j]));
                let n = ((q.0 - p.0).hypot(q.1 - p.1) / (c * 0.5)).ceil();
                if (0..=n as usize).all(|s| {
                    cost[cell((p.0 + (q.0 - p.0) * s as f32 / n, p.1 + (q.1 - p.1) * s as f32 / n))] <= dear + 0.5
                }) {
                    far = j;
                } else if j > far + 24 {
                    break;
                }
            }
            r.push(mid(l[far]));
            i = far;
        }
        if near == on {
            r.pop();
            r.push(b);
        }
        (r, near == to)
    }
}

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub struct NativeRoads {
    r: Roads,
}
fn hulls(l: &PackedFloat32Array) -> Vec<Hull> {
    l.as_slice().as_chunks::<5>().0.iter().map(|q| Hull::new(q[0], q[1], q[2], q[3], q[4])).collect()
}
#[godot_api]
impl NativeRoads {
    /// Everything built, [x0, z0, x1, z1, 1 for a pad] each. Only a harvester may roll onto a pad, a giant may not.
    #[func]
    fn lay(&mut self, l: PackedFloat32Array) {
        self.r.all = l
            .as_slice()
            .as_chunks::<5>()
            .0
            .iter()
            .map(|q| Block { x0: q[0], z0: q[1], x1: q[2], z1: q[3], pad: q[4] > 0.0 })
            .collect();
    }
    /// Metres a hull is in what is built and in the others, [x, z, yaw, half its width, half its length] each. 0: it touches nothing.
    #[func]
    fn depth(&self, at: Vector2, yaw: f32, half: Vector2, giant: bool, others: PackedFloat32Array) -> f32 {
        self.r.depth(&Hull::new(at.x, at.y, yaw, half.x, half.y), giant, &hulls(&others))
    }
    #[func]
    fn clear(&self, a: Vector2, b: Vector2, r: f32, giant: bool) -> bool {
        self.r.clear((a.x, a.y), (b.x, b.y), r, giant)
    }
    #[func]
    fn way(
        &self,
        a: Vector2,
        b: Vector2,
        hard: f32,
        soft: f32,
        giant: bool,
        others: PackedFloat32Array,
    ) -> PackedVector2Array {
        if !a.is_finite() || !b.is_finite() {
            return PackedVector2Array::new();
        }
        self.r
            .way((a.x, a.y), (b.x, b.y), hard, soft, giant, &hulls(&others))
            .iter()
            .map(|p| Vector2::new(p.0, p.1))
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn block(x: f32, z: f32, h: f32) -> Block {
        Block { x0: x - h, z0: z - h, x1: x + h, z1: z + h, pad: false }
    }
    fn nearest(r: &Roads, a: (f32, f32), l: &[(f32, f32)]) -> f32 {
        let mut least = f32::MAX;
        let mut p = a;
        for q in l {
            for s in 0..=200 {
                let t = s as f32 / 200.0;
                let (x, z) = (p.0 + (q.0 - p.0) * t, p.1 + (q.1 - p.1) * t);
                for b in &r.all {
                    least = least.min(b.gap(x, z));
                }
            }
            p = *q;
        }
        least
    }
    #[test]
    fn keeps_its_distance() {
        let r = Roads { all: vec![block(0.0, 0.0, 10.0)] };
        let l = r.way((-80.0, 1.0), (80.0, 0.0), 5.0, 12.0, false, &[]);
        assert_eq!(*l.last().unwrap(), (80.0, 0.0));
        assert!(nearest(&r, (-80.0, 1.0), &l) > 9.0);
        assert!(l.len() < 9, "{}", l.len());
    }
    #[test]
    fn goes_through_a_gap_only_if_it_fits() {
        let mut r = Roads {
            all: (-30..=30)
                .filter(|i| *i != 3 && *i != 4 && *i != 5)
                .map(|i| block(0.0, i as f32 * 4.0, 2.0))
                .collect(),
        };
        let l = r.way((-40.0, 0.0), (40.0, 0.0), 5.0, 12.0, false, &[]);
        assert!(nearest(&r, (-40.0, 0.0), &l) >= 4.5);
        assert!(l.iter().all(|p| p.1.abs() < 60.0), "through it: {l:?}");
        r.all.push(block(0.0, 16.0, 2.0));
        let l = r.way((-40.0, 0.0), (40.0, 0.0), 5.0, 12.0, false, &[]);
        assert!(l.iter().any(|p| p.1.abs() > 120.0) && *l.last().unwrap() == (40.0, 0.0));
    }
    #[test]
    fn ends_as_near_as_it_gets_and_finds_a_way_out() {
        let mut all = vec![];
        for i in -5..=5 {
            let v = i as f32 * 4.0;
            all.extend([block(v, -20.0, 2.0), block(v, 20.0, 2.0), block(-20.0, v, 2.0), block(20.0, v, 2.0)]);
        }
        let r = Roads { all };
        let l = r.way((-90.0, 0.0), (0.0, 0.0), 5.0, 12.0, false, &[]);
        let e = *l.last().unwrap();
        assert!(e.0.abs().max(e.1.abs()) > 26.0 && e.0.hypot(e.1) < 34.0, "{e:?}");
        let l = r.way((-23.5, 0.0), (-90.0, 0.0), 5.0, 12.0, false, &[]);
        assert_eq!(*l.last().unwrap(), (-90.0, 0.0));
    }
    #[test]
    fn a_hull_is_as_deep_as_it_is() {
        let r = Roads { all: vec![block(0.0, 0.0, 2.0)] };
        let at = |x: f32, yaw: f32| r.depth(&Hull::new(x, 0.0, yaw, 3.5, 6.5), false, &[]);
        assert_eq!(at(6.0, 0.0), 0.0);
        assert!((at(5.0, 0.0) - 0.5).abs() < 1e-4);
        assert!(at(6.0, std::f32::consts::FRAC_PI_2) > 2.0);
        let a = Hull::new(0.0, 0.0, 0.0, 3.5, 6.5);
        assert_eq!(a.within(&Hull::new(7.1, 0.0, 0.0, 3.5, 6.5)), 0.0);
        assert!(a.within(&Hull::new(6.0, 0.0, 0.3, 3.5, 6.5)) > 0.9);
        let p = Roads { all: vec![Block { pad: true, ..block(0.0, 0.0, 4.0) }] };
        assert_eq!(p.depth(&a, false, &[]), 0.0);
        assert!(p.depth(&a, true, &[]) > 1.0);
    }
    #[test]
    fn a_long_way_is_quick() {
        let all =
            (0..900).map(|i| block((i % 30) as f32 * 14.0 - 210.0, (i / 30) as f32 * 14.0 - 210.0, 2.0)).collect();
        let r = Roads { all };
        let t = std::time::Instant::now();
        let l = r.way((-800.0, -300.0), (100.0, 100.0), 4.5, 12.0, false, &[]);
        println!("{:?} for {} corners", t.elapsed(), l.len());
        assert!(l.len() > 1);
    }
}
