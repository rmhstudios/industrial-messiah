//! Which tiles are indoors, for questions about thousands of them. The rule is `Factory.indoors`, test_rooms_twice holds both together.
use rustc_hash::FxHashMap;

const FLOOR: u8 = 1;
const ROOF: u8 = 2;
const MOST: usize = 400; // tiles of the largest room

#[derive(Default)]
pub struct Rooms {
    tiles: FxHashMap<(i32, i32), u8>,
    known: FxHashMap<(i32, i32), bool>,
}
impl Rooms {
    /// A piece was put there or taken away. slot: 0 floor, 1 roof, 2 wall on the west edge, 3 on the north one.
    pub fn piece(&mut self, x: i32, y: i32, slot: u8, door: bool, on: bool) {
        let bits = match slot {
            0 => FLOOR,
            1 => ROOF,
            n => (4 | if door { 8 } else { 0 }) << ((n - 2) * 2),
        };
        let clear = match slot {
            0 => FLOOR,
            1 => ROOF,
            n => 12 << ((n - 2) * 2),
        };
        let t = self.tiles.entry((x, y)).or_insert(0);
        *t &= !clear;
        if on {
            *t |= bits;
        }
        if *t == 0 {
            self.tiles.remove(&(x, y));
        }
        self.known.clear();
    }
    fn has(&self, x: i32, y: i32) -> u8 {
        self.tiles.get(&(x, y)).copied().unwrap_or(0)
    }
    /// A wall on the west edge of a tile, or on its north one: 0 none, 1 a wall, 2 a doorway.
    pub fn wall(&self, x: i32, y: i32, north: bool) -> u8 {
        match self.has(x, y) >> if north { 4 } else { 2 } & 3 {
            0 => 0,
            n if n & 2 != 0 => 2,
            _ => 1,
        }
    }
    pub fn indoors(&mut self, x: i32, y: i32) -> bool {
        if self.has(x, y) & (FLOOR | ROOF) != FLOOR | ROOF {
            return false;
        }
        if let Some(&k) = self.known.get(&(x, y)) {
            return k;
        }
        let mut seen = vec![(x, y)];
        let mut met = rustc_hash::FxHashSet::default();
        met.insert((x, y));
        let mut i = 0;
        let (mut open, mut door) = (false, false);
        while i < seen.len() && !open {
            let (x, y) = seen[i];
            i += 1;
            if self.has(x, y) & (FLOOR | ROOF) != FLOOR | ROOF || seen.len() > MOST {
                open = true;
                break;
            }
            for (n, wall) in [
                ((x + 1, y), self.has(x + 1, y) >> 2 & 3),
                ((x, y + 1), self.has(x, y + 1) >> 4 & 3),
                ((x - 1, y), self.has(x, y) >> 2 & 3),
                ((x, y - 1), self.has(x, y) >> 4 & 3),
            ] {
                if wall != 0 {
                    door |= wall & 2 != 0;
                } else if met.insert(n) {
                    seen.push(n);
                }
            }
        }
        for t in seen {
            self.known.insert(t, !open && door);
        }
        !open && door
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn a_room_needs_everything() {
        let mut r = Rooms::default();
        for (x, y) in [(5, 5), (6, 5)] {
            r.piece(x, y, 0, false, true);
            r.piece(x, y, 1, false, true);
            r.piece(x, y, 3, false, true);
            r.piece(x, y + 1, 3, false, true);
        }
        r.piece(5, 5, 2, true, true);
        assert!(!r.indoors(5, 5));
        r.piece(7, 5, 2, false, true);
        assert!(r.indoors(5, 5) && r.indoors(6, 5) && !r.indoors(7, 5) && !r.indoors(5, 4));
        r.piece(5, 5, 2, true, false);
        r.piece(5, 5, 2, false, true);
        assert!(!r.indoors(6, 5), "no doorway");
        r.piece(5, 5, 2, true, true);
        assert!(r.indoors(6, 5));
        r.piece(6, 5, 1, false, false);
        assert!(!r.indoors(5, 5), "no roof");
    }
    #[test]
    fn a_plain_is_no_room() {
        let mut r = Rooms::default();
        for x in 0..30 {
            for y in 0..30 {
                r.piece(x, y, 0, false, true);
                r.piece(x, y, 1, false, true);
            }
        }
        assert!(!r.indoors(15, 15) && !r.indoors(0, 0));
    }
}
