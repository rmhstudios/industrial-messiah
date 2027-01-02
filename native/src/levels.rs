//! Levels of detail for what is made of many small pieces: crowns of leaves, flowers, tufts. Every piece gets a rank. The further off, the fewer
//! are drawn, those of high rank first, and those that stay are larger for it, so that a crown stays as full as it was. The vertex shader says
//! how many that are, smoothly and for every plant by itself (`thinned` in shaders/levels.gdshaderinc). The meshes made here only leave out what
//! the shader has shrunk to nothing by then. So going from one to the next changes no pixel.
use crate::dice::Dice;
use crate::terrain::half;
use godot::classes::mesh::ArrayType;
use godot::prelude::*;

const TRY: usize = 10; // places asked for each piece of low rank, the one furthest from all others wins
const EVEN: usize = 700; // so many are laid out evenly, the rest as it comes

/// Which piece every vertex belongs to, and how many there are. Corners in the same place hang together.
pub fn pieces(v: &[Vector3], ix: &[i32]) -> (Vec<u32>, usize) {
    let mut up: Vec<u32> = (0..v.len() as u32).collect();
    fn top(up: &mut [u32], mut i: u32) -> u32 {
        while up[i as usize] != i {
            up[i as usize] = up[up[i as usize] as usize];
            i = up[i as usize];
        }
        i
    }
    let mut at = rustc_hash::FxHashMap::default();
    for (i, p) in v.iter().enumerate() {
        let first = *at.entry([p.x.to_bits(), p.y.to_bits(), p.z.to_bits()]).or_insert(i as u32);
        if first != i as u32 {
            let (a, b) = (top(&mut up, i as u32), top(&mut up, first));
            up[a as usize] = b;
        }
    }
    for t in ix.as_chunks::<3>().0 {
        for k in 1..3 {
            let (a, b) = (top(&mut up, t[0] as u32), top(&mut up, t[k] as u32));
            up[a as usize] = b;
        }
    }
    let mut names = rustc_hash::FxHashMap::default();
    let of: Vec<u32> = (0..v.len() as u32)
        .map(|i| {
            let t = top(&mut up, i);
            let n = names.len() as u32;
            *names.entry(t).or_insert(n)
        })
        .collect();
    (of, names.len())
}
/// The order in which pieces stay, the last to go first: spread evenly over the whole, and rather from its outside, which hides the inside.
pub fn order(at: &[Vector3]) -> Vec<u32> {
    let n = at.len();
    if n == 0 {
        return vec![];
    }
    let mid = at.iter().fold(Vector3::ZERO, |a, &b| a + b) / n as f32;
    let wide = at.iter().fold(Vector3::splat(1e-3), |a, &b| {
        let d = (b - mid).abs();
        Vector3::new(a.x.max(d.x), a.y.max(d.y), a.z.max(d.z))
    });
    let mut d = Dice::new(0x2545_f491);
    let out: Vec<f32> = at
        .iter()
        .map(|&p| {
            let q = (p - mid) / wide;
            q.length().min(1.0)
        })
        .collect();
    let mut left: Vec<(f32, u32)> =
        (0..n).map(|i| (d.roll().max(1e-6).powf(1.0 / (0.5 + 1.2 * out[i] * out[i])), i as u32)).collect();
    left.sort_by(|a, b| b.0.total_cmp(&a.0));
    let mut left: Vec<u32> = left.into_iter().map(|q| q.1).collect();
    let even = EVEN.min(n);
    let mut r: Vec<u32> = Vec::with_capacity(n);
    for k in 0..even {
        // among the next few
        let reach = (TRY * 3).min(left.len() - k);
        let mut best = (-1.0, k);
        for _ in 0..TRY {
            let j = k + (d.roll() * reach as f32) as usize;
            let p = at[left[j] as usize];
            let near = r.iter().map(|&o| p.distance_squared_to(at[o as usize])).fold(f32::MAX, f32::min);
            if near > best.0 {
                best = (near, j);
            }
        }
        left.swap(k, best.1);
        r.push(left[k]);
    }
    r.extend_from_slice(&left[even..]);
    r
}
/// A leaf is four triangles folded along its middle. From some metres off two do, with the same outline. -> the corners round the one in the middle
fn leaf(ix: &[[u32; 3]]) -> Option<[u32; 4]> {
    if ix.len() != 4 {
        return None;
    }
    let c = ix[0].iter().copied().find(|c| ix.iter().all(|t| t.contains(c)))?;
    let next = |a: u32| {
        ix.iter().find_map(|t| {
            let k = t.iter().position(|&q| q == c)?;
            (t[(k + 1) % 3] == a).then(|| t[(k + 2) % 3])
        })
    };
    let k = ix[0].iter().position(|&q| q == c)?;
    let a = ix[0][(k + 1) % 3];
    let b = next(a)?;
    let e = next(b)?;
    let f = next(e)?;
    (next(f)? == a).then_some([a, b, e, f])
}
/// A blade of grass from some metres off: its two lowest corners and its tip.
fn blade(v: &[Vector3], ix: &[[u32; 3]]) -> Option<[u32; 3]> {
    if ix.len() != 5 {
        return None;
    }
    let mut c: Vec<u32> = ix.iter().flatten().copied().collect();
    c.sort();
    c.dedup();
    if c.len() != 7 {
        return None;
    }
    c.sort_by(|&a, &b| v[a as usize].y.total_cmp(&v[b as usize].y));
    Some([c[0], c[1], c[6]])
}
/// Triangles of a piece with its corners pulled together in cells of `grain` metres.
fn coarse(v: &[Vector3], ix: &[[u32; 3]], grain: f32) -> Vec<[u32; 3]> {
    let mut cell = rustc_hash::FxHashMap::default();
    let mut seen = rustc_hash::FxHashSet::default();
    let mut at = |i: u32| {
        let p = v[i as usize] / grain;
        *cell.entry([p.x.round() as i32, p.y.round() as i32, p.z.round() as i32]).or_insert(i)
    };
    ix.iter()
        .map(|t| [at(t[0]), at(t[1]), at(t[2])])
        .filter(|t| {
            t[0] != t[1] && t[1] != t[2] && t[0] != t[2] && {
                let mut k = *t;
                k.sort();
                seen.insert(k)
            }
        })
        .collect()
}

fn corners(a: &VarArray) -> Option<(PackedVector3Array, PackedInt32Array)> {
    Some((
        a.get(ArrayType::VERTEX.ord() as usize)?.try_to().ok()?,
        a.get(ArrayType::INDEX.ord() as usize)?.try_to().ok()?,
    ))
}
/// The triangles of every piece.
fn split(v: &[Vector3], ix: &[i32]) -> (usize, Vec<Vec<[u32; 3]>>) {
    let (of, many) = pieces(v, ix);
    let mut tris = vec![vec![]; many];
    for t in ix.as_chunks::<3>().0 {
        tris[of[t[0] as usize] as usize].push([t[0] as u32, t[1] as u32, t[2] as u32]);
    }
    tris.retain(|t| !t.is_empty());
    (tris.len(), tris)
}
/// The middle of the box round a piece.
fn middle(v: &[Vector3], t: &[[u32; 3]]) -> Vector3 {
    let (mut lo, mut hi) = (Vector3::splat(f32::MAX), Vector3::splat(f32::MIN));
    for &i in t.iter().flatten() {
        let p = v[i as usize];
        lo = Vector3::new(lo.x.min(p.x), lo.y.min(p.y), lo.z.min(p.z));
        hi = Vector3::new(hi.x.max(p.x), hi.y.max(p.y), hi.z.max(p.z));
    }
    (lo + hi) * 0.5
}

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeLevels {
    base: Base<RefCounted>,
}
#[godot_api]
impl NativeLevels {
    /// The middle of each piece of a surface and its rank, for `anchors` below: the heads of flowers, when stalks and leaves are to go with them.
    #[func]
    fn heads(&self, arrays: VarArray) -> PackedVector4Array {
        let Some((v, ix)) = corners(&arrays) else { return PackedVector4Array::new() };
        let (_, tris) = split(v.as_slice(), ix.as_slice());
        let at: Vec<Vector3> = tris.iter().map(|t| middle(v.as_slice(), t)).collect();
        let n = at.len() as f32;
        PackedVector4Array::from(
            order(&at)
                .into_iter()
                .enumerate()
                .map(|(i, k)| {
                    let p = at[k as usize];
                    Vector4::new(p.x, p.y, p.z, (i as f32 + 0.5) / n)
                })
                .collect::<Vec<_>>(),
        )
    }
    /// One surface at several levels. shares: for each, how many of its pieces it has, 0 to 1, and its grain in metres: how finely their own shape is
    /// kept, 0 all of it. Pieces of more than `whole` triangles are never left out. foot: a piece goes into the ground it stands on and not into its own middle.
    /// anchors: with them every piece goes with the one that is nearest from above, and stands where that stands. -> for each level the arrays of a surface,
    /// CUSTOM0 holding in halves where the piece shrinks to and its rank, -1 for those that stay.
    #[func]
    fn thin(
        &self,
        arrays: VarArray,
        shares: PackedVector2Array,
        whole: i64,
        foot: bool,
        anchors: PackedVector4Array,
    ) -> VarArray {
        let get = |t: ArrayType| arrays.get(t.ord() as usize).unwrap_or_default();
        let mut r = VarArray::new();
        let Some((v, ix)) = corners(&arrays) else { return r };
        let Ok(n) = get(ArrayType::NORMAL).try_to::<PackedVector3Array>() else { return r };
        let c = get(ArrayType::COLOR).try_to::<PackedColorArray>().unwrap_or_default();
        let (v, n, c) = (v.as_slice(), n.as_slice(), c.as_slice());
        let (many, tris) = split(v, ix.as_slice());
        let heads = anchors.as_slice();
        let mut mid: Vec<Vector3> = tris.iter().map(|t| middle(v, t)).collect();
        let (stay, go): (Vec<u32>, Vec<u32>) = (0..many as u32).partition(|&k| tris[k as usize].len() as i64 > whole);
        let mut ranked: Vec<(u32, f32)> = stay.iter().map(|&k| (k, -1.0)).collect();
        if heads.is_empty() {
            let row = order(&go.iter().map(|&k| mid[k as usize]).collect::<Vec<_>>());
            ranked.extend(row.iter().enumerate().map(|(i, &q)| (go[q as usize], (i as f32 + 0.5) / go.len() as f32)));
        } else {
            for &k in &go {
                let m = mid[k as usize];
                let off = |h: &Vector4| (h.x - m.x).powi(2) + (h.z - m.z).powi(2);
                let h = heads.iter().min_by(|a, b| off(a).total_cmp(&off(b))).unwrap();
                mid[k as usize] = Vector3::new(h.x, 0.0, h.z);
                ranked.push((k, h.w));
            }
            ranked.sort_by(|a, b| a.1.total_cmp(&b.1));
        }
        if foot {
            for &k in &go {
                let q: Vec<Vector3> = tris[k as usize].iter().flatten().map(|&i| v[i as usize]).collect();
                let lo = q.iter().map(|p| p.y).fold(f32::MAX, f32::min);
                let low: Vec<_> = q.iter().filter(|p| p.y < lo + 0.01).collect();
                mid[k as usize] = low.iter().fold(Vector3::ZERO, |a, &&b| a + b) / low.len() as f32;
            }
        }
        for q in shares.as_slice() {
            let (share, grain) = (q.x, q.y);
            let mut new = rustc_hash::FxHashMap::default();
            let (mut nv, mut nn, mut nc, mut nx, mut ni) =
                (vec![], vec![], vec![], Vec::<u8>::new(), Vec::<i32>::new());
            for &(k, rank) in ranked.iter().take_while(|q| q.1 < share) {
                let t = &tris[k as usize];
                let m = mid[k as usize];
                let t = if grain <= 0.0 {
                    t.clone()
                } else if let Some(b) = blade(v, t) {
                    vec![b]
                } else if let Some(l) = leaf(t) {
                    let p = |i: usize| v[l[i] as usize];
                    if p(0).distance_to(p(2)) > p(1).distance_to(p(3)) {
                        vec![[l[0], l[1], l[2]], [l[0], l[2], l[3]]]
                    } else {
                        vec![[l[1], l[2], l[3]], [l[1], l[3], l[0]]]
                    }
                } else if t.len() > 4 {
                    coarse(v, t, grain)
                } else {
                    t.clone()
                };
                for i in t.into_iter().flatten() {
                    let j = *new.entry(i).or_insert_with(|| {
                        let i = i as usize;
                        nv.push(v[i]);
                        nn.push(n[i]);
                        nc.push(c.get(i).copied().unwrap_or(Color::WHITE));
                        for x in [m.x, m.y, m.z, rank] {
                            nx.extend(half(x));
                        }
                        nv.len() as i32 - 1
                    });
                    ni.push(j);
                }
            }
            let mut a = VarArray::new();
            a.resize(ArrayType::MAX.ord() as usize, &Variant::nil());
            let mut set = |t: ArrayType, x: Variant| a.set(t.ord() as usize, &x);
            set(ArrayType::VERTEX, PackedVector3Array::from(nv).to_variant());
            set(ArrayType::NORMAL, PackedVector3Array::from(nn).to_variant());
            set(ArrayType::COLOR, PackedColorArray::from(nc).to_variant());
            set(ArrayType::CUSTOM0, PackedByteArray::from(nx).to_variant());
            set(ArrayType::INDEX, PackedInt32Array::from(ni).to_variant());
            r.push(&a.to_variant());
        }
        r
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn order_takes_everything_once_and_spreads() {
        let mut d = Dice::new(7);
        let at: Vec<Vector3> = (0..3000).map(|_| Vector3::new(d.roll(), d.roll(), d.roll())).collect();
        let r = order(&at);
        let mut s = r.clone();
        s.sort();
        assert!(s.iter().enumerate().all(|(i, &k)| i == k as usize));
        // the first forty reach into every eighth of the cube
        let mut hit = [0; 8];
        for &k in &r[..40] {
            let p = at[k as usize];
            hit[(p.x > 0.5) as usize + 2 * (p.y > 0.5) as usize + 4 * (p.z > 0.5) as usize] += 1;
        }
        assert!(hit.iter().all(|&h| h > 1), "{hit:?}");
        assert!(order(&[]).is_empty());
    }
    #[test]
    fn leaf_keeps_its_outline() {
        let mut l = leaf(&[[0, 1, 2], [0, 2, 3], [1, 4, 2], [2, 4, 3]]).unwrap();
        let k = l.iter().position(|&q| q == 0).unwrap();
        l.rotate_left(k);
        assert!(l == [0, 1, 4, 3] || l == [0, 3, 4, 1], "{l:?}");
        assert!(leaf(&[[0, 1, 2], [3, 4, 5], [1, 4, 2], [2, 4, 3]]).is_none());
    }
    #[test]
    fn pieces_hang_together_where_corners_meet() {
        let v: Vec<Vector3> =
            [0.0, 1.0, 2.0, 2.0, 3.0, 4.0, 9.0, 10.0, 11.0].iter().map(|&x| Vector3::new(x, 0.0, 0.0)).collect();
        let (of, n) = pieces(&v, &[0, 1, 2, 3, 4, 5, 6, 7, 8]);
        assert_eq!(n, 2);
        assert_eq!(of[0], of[5]);
        assert_ne!(of[0], of[8]);
    }
}
