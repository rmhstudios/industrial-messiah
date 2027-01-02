//! A fault in here is an error, not the end of the game: godot-rust catches it at the call that ran into it, and that call gives nothing back.
//! Here they are counted, so that the player hears of the first one and the save from before it is kept.
use godot::prelude::*;
use std::sync::atomic::{AtomicU32, Ordering::Relaxed};
static SEEN: AtomicU32 = AtomicU32::new(0);
/// So many are written into the log. One that comes back with every frame would fill the disk.
const TOLD: u32 = 20;
/// Goes in front of what writes a fault into the log.
pub fn enter() {
    let log = std::panic::take_hook();
    std::panic::set_hook(Box::new(move |i| {
        if SEEN.fetch_add(1, Relaxed) < TOLD {
            log(i)
        }
    }));
}
/// Or the hook would stand in a library that is gone.
pub fn leave() {
    let _ = std::panic::take_hook();
}

#[derive(GodotClass)]
#[class(no_init, base = RefCounted)]
pub struct NativeFaults {}
#[godot_api]
impl NativeFaults {
    /// How many there were since the game was started.
    #[func]
    fn count() -> i64 {
        SEEN.load(Relaxed) as i64
    }
    /// One on purpose, for tests.
    #[func]
    fn cause() -> i64 {
        let v: Vec<i64> = Vec::new();
        v[Self::count() as usize]
    }
}
