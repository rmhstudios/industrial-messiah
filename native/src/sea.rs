//! The great sea in the west. It lies in the wild land only: nothing here changes a point of the settled square. Everything goes by one number, how
//! many metres of open water there are to the nearest shore (below zero: of land), which is made from the shapes below and some noise.
//! An arm of it runs along the north and down the east, so that a ship from the harbour bay comes near every place out there.
use crate::net::Net;
use crate::noise::{lerp, smooth, Noise};
use crate::terrain::{HALF, INNER, N, STEP};

type P = (f32, f32);
/// Water that is there on every planet, whatever the noise says: lines with a width to both sides. A bay is a line with a wide first point.
/// [from, to, half its width there and there]. No bend is sharper than a ship can take, and every landing has 4 m of water 12 m from the shore.
const WATERS: [(P, P, f32, f32); 20] = [
    ((-1186.0, 0.0), (-1190.0, 4.0), 74.0, 74.0), ((-1190.0, 4.0), (-1420.0, 40.0), 52.0, 70.0), // the harbour bay of the mainland and its mouth
    ((-1290.0, 1728.0), (-1460.0, 1735.0), 62.0, 70.0), // the Red Sea
    ((-125.0, -1668.0), (-130.0, -1860.0), 62.0, 80.0), // Lebanon
    ((1068.0, -1572.0), (1072.0, -1690.0), 44.0, 56.0), ((1072.0, -1690.0), (1075.0, -1860.0), 56.0, 80.0), // Sinai, at the foot of the mountain
    ((-1640.0, -1880.0), (1640.0, -1880.0), 70.0, 70.0), ((-1800.0, -1700.0), (-1640.0, -1880.0), 80.0, 70.0), ((-1800.0, -1700.0), (-1800.0, 1700.0), 40.0, 40.0), ((-1800.0, 0.0), (-1420.0, 40.0), 40.0, 60.0), ((-1800.0, 1700.0), (-1460.0, 1735.0), 40.0, 60.0), // open water on the way round
    ((1640.0, -1880.0), (1735.0, -1760.0), 70.0, 64.0), ((1735.0, -1760.0), (1760.0, -1550.0), 64.0, 60.0), ((1760.0, -1550.0), (1738.0, -900.0), 60.0, 58.0), ((1738.0, -900.0), (1745.0, -400.0), 58.0, 58.0), // the arm in the east
    ((1745.0, -400.0), (1700.0, -120.0), 58.0, 54.0), ((1700.0, -120.0), (1580.0, 95.0), 54.0, 52.0), ((1580.0, 95.0), (1398.0, 205.0), 52.0, 56.0), // Jericho
    ((1795.0, -1230.0), (1800.0, -1130.0), 84.0, 70.0), ((1690.0, -640.0), (1700.0, -560.0), 88.0, 66.0), // two wide places on the way
];
/// Islands: middle, half their size, how high. The first has a bay on its east side that shelters ships from every wind but one.
type Isle = (P, f32, f32);
const ISLES: [Isle; 7] = [((-1690.0, -430.0), 92.0, 15.0), ((-1555.0, 430.0), 46.0, 9.0), ((-1880.0, 250.0), 64.0, 20.0), ((-1470.0, 830.0), 34.0, 6.0), ((-1690.0, 1130.0), 58.0, 13.0), ((-1900.0, -900.0), 40.0, 10.0), ((-1560.0, -1560.0), 52.0, 12.0)];
const HAVEN: [(P, P, f32, f32); 1] = [((-1668.0, -430.0), (-1540.0, -418.0), 38.0, 30.0)];
/// The headland on which Babel lies.
const HEAD: [(P, P, f32, f32); 2] = [((-1200.0, -1061.0), (-1516.0, -1061.0), 150.0, 120.0), ((-1516.0, -1061.0), (-1517.0, -1062.0), 172.0, 172.0)];

type Way = (P, P, f32, f32);
/// Not `hypot`: that is slow and may answer a little differently on another machine, while all must have the same ground.
fn root(a: f32, b: f32) -> f32 { (a * a + b * b).sqrt() }
fn within(l: &[Way], x: f32, z: f32) -> f32 {
    l.iter().map(|(a, b, r, q)| { let (dx, dz) = (b.0 - a.0, b.1 - a.1); let t = (((x - a.0) * dx + (z - a.1) * dz) / (dx * dx + dz * dz)).clamp(0.0, 1.0); lerp(*r, *q, t) - root(x - a.0 - dx * t, z - a.1 - dz * t) }).fold(f32::MIN, f32::max)
}
struct Shore { long: Noise, wide: Noise, small: Noise }
impl Shore {
    fn new(seed: i64) -> Shore { let s = (seed as i32).wrapping_mul(31); Shore { long: Noise::new(s + 43, 0.0019, 1), wide: Noise::new(s + 41, 0.0046, 2), small: Noise::new(s + 42, 0.021, 2) } }
    /// (metres of open water to the nearest shore, height of the island one stands on or 0)
    fn at(&self, (waters, isles): (&[Way], &[Isle]), [a, b, c]: [f32; 3], x: f32, z: f32) -> (f32, f32) {
        let fine = b * 5.0;
        // the open sea: headlands on both sides of the harbour bay
        let head = |m: f32| smooth(90.0, 0.0, (z - m).abs()) * 70.0;
        let west = -1315.0 - x + c * 100.0 + a * 62.0 + b * 16.0 - head(125.0) - head(-125.0); let north = -1740.0 - z + c * 75.0 + a * 48.0 + b * 14.0;
        let mut s = west.max(north); s = s.min(-within(&HEAD, x, z) + b * 9.0 + a.max(0.0) * 34.0);
        let mut high = 0.0; for &(c, r, h) in isles { let on = r + a * r * 0.28 + b * 8.0 - root(x - c.0, z - c.1); if on > -s { s = -on; high = h; } }
        s = s.max(within(&HAVEN, x, z) + fine * 0.5); // the arm in the east winds a little, but not where it ends
        let turn = smooth(1450.0, 1600.0, x) * smooth(60.0, -160.0, z); let (u, v) = if turn == 0.0 { (x, z) } else { (x + self.long.at(x * 1.5 + 700.0, z * 1.5) * 55.0 * turn, z + a * 14.0 * turn) };
        let open = within(waters, u, v) + fine * 0.4 + a.max(0.0) * 26.0; if open > s && high == 0.0 { s = open; }
        (s, if s < 0.0 { high } else { 0.0 })
    }
}
/// Metres of open sea to the nearest shore, below zero on land. Far from it in the settled square.
pub fn offshore(seed: i64, x: f32, z: f32) -> f32 { if x.abs().max(z.abs()) <= INNER { return -999.0; } if open(x, z) && ISLES.iter().all(|(c, r, _)| root(x - c.0, z - c.1) > r * 1.4 + 100.0) { return 999.0; } if far(&WATERS, x, z) { return -999.0; } let l = Shore::new(seed); l.at((&WATERS, &ISLES), [l.wide.at(x, z), l.small.at(x, z), l.long.at(x, z)], x, z).0 }
/// Surely sea or an island, whatever the noise says.
pub fn open(x: f32, z: f32) -> bool { (x < -1590.0 || z < -1900.0) && within(&HEAD, x, z) < -20.0 }
/// Surely land, and no beach either.
fn far(waters: &[Way], x: f32, z: f32) -> bool { x > -INNER + 80.0 && z > -1400.0 && within(waters, x, z) < -330.0 }
const B: usize = 32;               // points to a side of the squares that know which waters are near
const C: usize = (N - 1) / B + 1;
/// For every square the waters one of which is the nearest to any place in it, and to any that the winding of the arm in the east puts in its place.
/// And the islands it may be on or nearer to than 260 m, where the sea is as deep as it gets.
fn near() -> Vec<(Vec<Way>, Vec<Isle>)> {
    let room = 1.6 * (B as f32 * STEP * 0.71 + 75.0); (0..C * C).map(|k| { let at = |i: usize| (i as f32 + 0.5) * B as f32 * STEP - HALF; let (x, z) = (at(k % C), at(k / C));
        let how: Vec<f32> = WATERS.iter().map(|w| within(std::slice::from_ref(w), x, z)).collect(); let best = how.iter().copied().fold(f32::MIN, f32::max); (WATERS.iter().zip(how).filter(|(_, v)| *v >= best - 2.0 * room).map(|(w, _)| *w).collect(), ISLES.iter().filter(|(c, r, _)| root(x - c.0, z - c.1) < r * 1.3 + 8.4 + 260.0 + B as f32 * STEP * 0.71).copied().collect()) }).collect()
}
/// The ground of the sea, its beaches, headlands and islands. y, rock: as the land has them. level: of the water.
pub struct Sea { shore: Shore, level: f32, near: Vec<(Vec<Way>, Vec<Isle>)>, pub coast: Net<5> }
impl Sea {
  pub fn new(seed: i64, level: f32, all_cores: bool) -> Sea {
    let shore = Shore::new(seed); let coast = Net::new(all_cores, |x, z| if x.abs().max(z.abs()) < INNER - 40.0 || far(&WATERS, x - 40.0, z - 40.0) && far(&WATERS, x + 40.0, z + 40.0) { [0.0; 5] } else { [shore.wide.at(x, z), shore.small.at(x, z), shore.long.at(x, z), shore.wide.at(x + 3000.0, z), shore.wide.at(x * 1.6 - 900.0, z * 1.6)] });
    Sea { shore, level, near: near(), coast }
  }
  /// near: what `coast` says there.
  pub fn at(&self, [a, b, c, bed, cliffs]: [f32; 5], x: f32, z: f32, y: f32, rock: f32) -> (f32, f32) {
    let q = |v: f32| ((v + HALF) / (B as f32 * STEP)) as usize; let (waters, isles) = &self.near[q(z) * C + q(x)];
    let level = self.level; let edge = x.abs().max(z.abs()); if edge <= INNER || far(waters, x, z) { return (y, rock); }
    let (s, high) = self.shore.at((waters, isles), [a, b, c], x, z); if s < -190.0 { return (y, rock); }
    let rough = self.shore.small.at(x * 1.9 + 500.0, z * 1.9);
    if s >= 0.0 { // steep under water at first, so that a ship can lie near the land, then ever deeper
        let far = 12.0 + 13.0 * (0.5 + 0.5 * bed).clamp(0.0, 1.0); let deep = if s < 14.0 { s * 0.38 } else { (5.32 + (s - 14.0) * 0.095).min(far) };
        return (level + 0.2 - deep - 0.4 * rough * smooth(20.0, 60.0, s), rock * smooth(24.0, 0.0, s));
    }
    let b = -s; let beach = level + 0.2 + 0.055 * b.min(30.0) + 0.02 * (b - 30.0).max(0.0);
    if high > 0.0 { let up = smooth(8.0, 42.0, b); let r = smooth(0.35, 0.8, up + rough * 0.4); return (beach + high * up * (1.0 + 0.35 * rough), r * 0.9); }
    // where the coast is bold the land comes to the water as it is, elsewhere it runs out into a beach. At the settled square it has to be what it was
    let bold = smooth(0.10, 0.40, cliffs); let far = lerp(150.0, 22.0, bold); let w = smooth(lerp(14.0, 0.0, bold), far, b).max(1.0 - smooth(INNER + 4.0, INNER + 70.0, edge));
    (lerp(beach, y.max(level + 0.4), w), lerp(0.0, rock, smooth(0.15, 0.7, w)))
  }
}
/// What carries a swimmer or a boat back from the end of the world, m/s. There is no wall.
pub fn back(x: f32, z: f32) -> (f32, f32) { let k = |v: f32| -v.signum() * 8.0 * smooth(HALF - 110.0, HALF - 40.0, v.abs()); (k(x), k(z)) }
