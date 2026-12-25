//! How fast time runs in a fight. A blow that lands stops the world for a blink, lets it crawl while the eye takes it in, and then
//! throws it forward again, a little faster than before. Counted in real seconds, so slowing the world does not slow this down.
use godot::prelude::*;

/// stop: nothing moves. low: how slow it gets, keep: for how long. back: the way to full speed. rush: how far it overshoots.
struct Beat { stop: f32, low: f32, keep: f32, back: f32, rush: f32 }
const fn b(stop: f32, low: f32, keep: f32, back: f32, rush: f32) -> Beat { Beat { stop, low, keep, back, rush } }
/// In the order of Tempo.gd callers: a quick cut lands, a heavy one, somebody falls, a parry, you are hit, a heavy blow is raised.
const KINDS: [Beat; 6] = [b(0.045, 0.32, 0.05, 0.16, 0.22), b(0.075, 0.16, 0.15, 0.28, 0.35), b(0.085, 0.12, 0.26, 0.42, 0.30), b(0.090, 0.14, 0.34, 0.36, 0.40), b(0.050, 0.42, 0.04, 0.16, 0.10), b(0.0, 0.50, 0.05, 0.05, 0.85)];

#[derive(GodotClass)]
#[class(base=RefCounted, init)]
pub struct NativeTempo { t: f32, now: usize, long: f32, #[init(val = 1.0)] scale: f32, tired: f32, heat: f32, on: bool, base: Base<RefCounted> }
#[godot_api]
impl NativeTempo {
    /// A blow of this kind lands. Blows that follow each other quickly count for less, or a brawl would never move.
    #[func]
    fn strike(&mut self, kind: i64) {
        let k = (kind.max(0) as usize).min(KINDS.len() - 1); let long = 1.0 / (1.0 + self.tired); let left = if self.on { let n = &KINDS[self.now]; (n.stop + n.keep) * self.long - self.t } else { 0.0 };
        if (KINDS[k].stop + KINDS[k].keep) * long < left { return; } self.now = k; self.t = 0.0; self.long = long; self.on = true; if k < 5 { self.tired += if k == 0 { 0.45 } else { 0.30 }; }
    }
    /// -> how fast the world runs now, 1 is as always.
    #[func]
    fn step(&mut self, real: f32) -> f32 {
        let real = real.clamp(0.0, 0.1); self.tired = (self.tired - real * 0.55).max(0.0); let mut want = 1.0;
        if self.on { self.t += real; let n = &KINDS[self.now]; let l = self.long; let (a, c, d) = (n.stop * l, (n.stop + n.keep) * l, (n.stop + n.keep) * l + n.back); let x = self.t;
            want = if x < a { 0.02 } else if x < c { n.low } else if x < d { let k = (x - c) / n.back; n.low + (1.0 + n.rush - n.low) * k * k * (3.0 - 2.0 * k) } else { let k = (x - d) / 0.14; if k >= 1.0 { self.on = false; 1.0 } else { 1.0 + n.rush * (1.0 - k) } }; }
        self.scale = want; let hot = ((1.0 - want) * 1.25).clamp(0.0, 1.0); self.heat += (hot - self.heat) * (1.0 - (-real * if hot > self.heat { 40.0 } else { 7.0 }).exp()); want
    }
    #[func] fn scale(&self) -> f32 { self.scale }
    /// 0 to 1: how much of the moment is left in the picture. For the lens and the brush.
    #[func] fn heat(&self) -> f32 { self.heat }
}
