//! Voices of the crew, from the microphone to packets and from packets to the ear. No sound is ever kept: buffers hold
//! what is on its way and nothing else. Who hears what and how loud is decided in scripts/client/voice.gd, the host
//! only passes packets on (scripts/net.gd). See "Voices" in docs/NETWORKING.md.
//!
//! A packet: flags and burst number (1 byte), place in the burst (2 bytes), 40 ms of Opus at 16 kHz.
use crate::tongue::{soft, Biquad, Dice, Lang, Tongue, HOP, LAG, SR};
use godot::prelude::*;
use std::collections::BTreeMap;
use unsafe_libopus::{self as opus, opus_decoder_ctl, opus_encoder_ctl};

/// Samples in a packet: 40 ms. Shorter ones would cost more in headers than in sound.
const FRAME: usize = 640;
const HEAD: usize = 3;
/// No packet of ours is longer. The host and every listener throw away anything that is.
pub const MOST: usize = 160;
const TONGUE: u8 = 1; // not the words of the speaker any more, whichever tongue it is
const LAST: u8 = 2;
/// First bytes of 40 ms of speech in one piece, narrow to wide. Nothing else is given to the decoder.
const KINDS: [u8; 3] = [0x10, 0x30, 0x50];
const RATE: i32 = 20000;

// ---------------------------------------------------------------- codec
struct Encoder(*mut opus::OpusEncoder);
/// The second block is a spare for trying things out.
struct Decoder(*mut opus::OpusDecoder, *mut opus::OpusDecoder);
// They are plain blocks of memory without ties to a thread, and only ever reached through &mut.
unsafe impl Send for Encoder {}
unsafe impl Send for Decoder {}
impl Encoder {
    fn new() -> Self {
        let mut e = 0;
        // SAFETY: the pointer is checked, every setting is a plain number.
        unsafe {
            let p = opus::opus_encoder_create(SR as i32, 1, opus::OPUS_APPLICATION_VOIP, &mut e);
            assert!(!p.is_null() && e == 0);
            opus_encoder_ctl!(p, opus::OPUS_SET_BITRATE_REQUEST, RATE);
            opus_encoder_ctl!(p, opus::OPUS_SET_COMPLEXITY_REQUEST, 4);
            opus_encoder_ctl!(p, opus::OPUS_SET_SIGNAL_REQUEST, opus::OPUS_SIGNAL_VOICE);
            opus_encoder_ctl!(p, opus::OPUS_SET_BANDWIDTH_REQUEST, opus::OPUS_BANDWIDTH_WIDEBAND);
            opus_encoder_ctl!(p, opus::OPUS_SET_INBAND_FEC_REQUEST, 1); // each packet carries a rough copy of the one before
            opus_encoder_ctl!(p, opus::OPUS_SET_PACKET_LOSS_PERC_REQUEST, 20); // less, and there is no copy at this rate
            opus_encoder_ctl!(p, 11002, 1000); // speech mode always, see KINDS
            Encoder(p)
        }
    }
    fn reset(&mut self) {
        // SAFETY: a live encoder.
        unsafe { opus_encoder_ctl!(self.0, opus::OPUS_RESET_STATE) };
    }
    fn run(&mut self, x: &[f32; FRAME], out: &mut Vec<u8>) -> bool {
        let mut b = [0u8; MOST - HEAD];
        // SAFETY: both buffers are as long as said.
        let n = unsafe { opus::opus_encode_float(self.0, x.as_ptr(), FRAME as i32, b.as_mut_ptr(), b.len() as i32) };
        out.extend(&b[..n.max(0) as usize]);
        n > 0 && KINDS.contains(&b[0])
    }
}
impl Drop for Encoder {
    fn drop(&mut self) {
        // SAFETY: made by create, dropped once.
        unsafe { opus::opus_encoder_destroy(self.0) }
    }
}
impl Decoder {
    fn new() -> Self {
        let one = || {
            let mut e = 0;
            // SAFETY: the pointer is checked.
            let p = unsafe { opus::opus_decoder_create(SR as i32, 1, &mut e) };
            assert!(!p.is_null() && e == 0);
            p
        };
        Decoder(one(), one())
    }
    fn reset(&mut self) {
        // SAFETY: a live decoder.
        unsafe { opus_decoder_ctl!(self.0, opus::OPUS_RESET_STATE) };
    }
    fn one(p: *mut opus::OpusDecoder, b: &[u8], copy: bool, out: &mut [f32; FRAME]) -> bool {
        // SAFETY: a live decoder, and lengths are those of the buffers.
        let n = unsafe { opus::opus_decode_float(p, b.as_ptr(), b.len() as i32, out.as_mut_ptr(), FRAME as i32, copy as i32) };
        out.iter_mut().for_each(|v| *v = if v.is_finite() { v.clamp(-1.0, 1.0) } else { 0.0 });
        n == FRAME as i32
    }
    fn run(&mut self, b: &[u8], out: &mut [f32; FRAME]) -> bool {
        Self::one(self.0, b, false, out)
    }
    /// The packet before b, from the rough copy that b carries. The copy may be missing or cover only half. The decoder
    /// then fills up with its own guess, which in this version of it is nothing but full deflection, so it is asked on
    /// the spare first and only believed when the answer is a sound.
    fn copy(&mut self, b: &[u8], out: &mut [f32; FRAME]) -> bool {
        if b[1] & 0x20 == 0 {
            return false;
        }
        // SAFETY: both are single blocks of this size with no pointers into themselves, as opus_decoder_get_size promises.
        unsafe { std::ptr::copy_nonoverlapping(self.0 as *const u8, self.1 as *mut u8, opus::opus_decoder_get_size(1) as usize) };
        if !Self::one(self.1, b, true, out) || out.chunks(FRAME / 4).any(|q| q.iter().filter(|v| v.abs() > 0.97).count() > 40) {
            return false;
        }
        std::mem::swap(&mut self.0, &mut self.1);
        true
    }
}
impl Drop for Decoder {
    fn drop(&mut self) {
        // SAFETY: made by create, dropped once.
        unsafe {
            opus::opus_decoder_destroy(self.0);
            opus::opus_decoder_destroy(self.1);
        }
    }
}
/// Carries a voice over a gap: its last period goes on, more and more quietly, and melts into what comes after.
struct Bridge {
    last: [f32; 800],
    round: Vec<f32>,
    at: usize,
    gain: f32,
}
impl Bridge {
    fn next(&mut self) -> f32 {
        let v = self.round[self.at] * self.gain;
        self.at = (self.at + 1) % self.round.len();
        self.gain *= 0.99907; // 0.55 after 40 ms
        v
    }
    fn guess(&mut self, y: &mut [f32; FRAME]) {
        if self.round.is_empty() {
            let x = &self.last;
            let sum = |l: usize| (400..800).map(|i| x[i] * x[i - l]).sum::<f32>() / (400..800).map(|i| x[i - l] * x[i - l]).sum::<f32>().max(1e-6).sqrt();
            let p = (40..280).max_by(|&a, &b| (sum(a) * (1.0 - a as f32 * 3e-4)).total_cmp(&(sum(b) * (1.0 - b as f32 * 3e-4)))).unwrap();
            self.round = x[800 - p..].to_vec();
            for i in 0..16 {
                let k = (i + 1) as f32 / 17.0; // the end leads into the beginning
                self.round[p - 16 + i] = self.round[p - 16 + i] * (1.0 - k) + x[800 - 2 * p - 16 + i + p] * k;
            }
            (self.at, self.gain) = (0, 1.0);
        }
        y.iter_mut().for_each(|v| *v = self.next());
    }
    fn real(&mut self, y: &mut [f32; FRAME]) {
        if !self.round.is_empty() {
            for (i, v) in y.iter_mut().take(96).enumerate() {
                let k = i as f32 / 96.0;
                *v = *v * k + self.next() * (1.0 - k);
            }
            self.round.clear();
        }
        self.last.copy_within(FRAME.., 0);
        self.last[800 - FRAME..].copy_from_slice(y);
    }
}

// ---------------------------------------------------------------- from any sampling rate to 16 kHz
struct Down {
    step: f64,
    at: f64,
    x: Vec<f32>,
    half: usize,
    table: Vec<f32>,
}
const FINE: usize = 64;
impl Down {
    fn new(from: f64) -> Self {
        let step = from / SR as f64;
        let wide = step.max(1.0);
        let half = (12.0 * wide).ceil() as usize;
        let table = (0..=half * FINE + FINE).map(|i| {
            let t = i as f64 / FINE as f64;
            let u = t / wide * 0.94;
            let s = if u == 0.0 { 1.0 } else { (std::f64::consts::PI * u).sin() / (std::f64::consts::PI * u) };
            let w = (t / half as f64).min(1.0);
            (s * (0.5 + 0.5 * (std::f64::consts::PI * w).cos()) / wide * 0.94) as f32
        });
        Down { step, at: half as f64, x: vec![0.0; half], half, table: table.collect() }
    }
    fn run(&mut self, x: impl Iterator<Item = f32>, out: &mut Vec<f32>) {
        self.x.extend(x);
        while (self.at as usize) + self.half + 1 < self.x.len() {
            let i = self.at as usize;
            let mut s = 0.0;
            for k in i + 1 - self.half..=i + self.half {
                let d = (k as f64 - self.at).abs() * FINE as f64;
                let j = d as usize;
                let f = (d - j as f64) as f32;
                s += self.x[k] * (self.table[j] * (1.0 - f) + self.table[j + 1] * f);
            }
            out.push(s);
            self.at += self.step;
        }
        let gone = self.at as usize - self.half;
        self.x.drain(..gone);
        self.at -= gone as f64;
    }
}

// ---------------------------------------------------------------- the speaker's side
/// Plain speech waits this many hops, so that its first sound is not cut off by the time it is noticed.
const WAIT: usize = 3;
pub struct Mouth {
    down: Down,
    raw: Vec<f32>,
    low: Biquad,
    gain: f32,
    floor: f32,
    hang: i32,
    key: i32,
    tongue: Tongue,
    secret: Option<Lang>,
    wait: [[f32; HOP]; WAIT],
    open: f32,
    tail: usize,
    frame: Vec<f32>,
    enc: Encoder,
    burst: u8,
    seq: u16,
    live: bool,
    pub level: f32,
}
impl Mouth {
    pub fn new(rate: f64, seed: u32) -> Self {
        Mouth {
            down: Down::new(rate), raw: vec![], low: Biquad::high(80.0, 0.7), gain: 2.0, floor: -60.0, hang: 0, key: 0, tongue: Tongue::new(seed, Lang::Angels), secret: None,
            wait: [[0.0; HOP]; WAIT], open: 0.0, tail: 0, frame: vec![], enc: Encoder::new(), burst: seed as u8, seq: 0, live: false, level: 0.0,
        }
    }
    /// talk: the key is down, or the microphone is open for good. secret: the tongue to speak instead.
    pub fn feed(&mut self, x: impl Iterator<Item = f32>, talk: bool, secret: Option<Lang>, out: &mut Vec<Vec<u8>>) {
        if secret != self.secret {
            // at once, in the middle of a word if need be: what was not sent yet is dropped
            self.frame.clear();
            self.finish(out);
            self.wait = [[0.0; HOP]; WAIT];
            (self.secret, self.tail, self.open) = (secret, 0, 0.0);
            if let Some(l) = secret { self.tongue.speak_in(l) }
        }
        let mut raw = std::mem::take(&mut self.raw);
        self.down.run(x, &mut raw);
        for h in raw.chunks_exact(HOP) {
            self.hop(h.try_into().unwrap(), talk, out);
        }
        raw.drain(..raw.len() / HOP * HOP);
        self.raw = raw;
    }
    fn hop(&mut self, x: &[f32; HOP], talk: bool, out: &mut Vec<Vec<u8>>) {
        self.key = if talk { 12 } else { self.key - 1 }; // people let go of the key a little early
        let mut x = if self.key > 0 { *x } else { [0.0; HOP] };
        x.iter_mut().for_each(|v| *v = self.low.run(*v));
        let db = 10.0 * (x.iter().map(|v| v * v).sum::<f32>() / HOP as f32 + 1e-10).log10();
        if self.key > 0 {
            self.floor = if db < self.floor { self.floor + (db - self.floor) * 0.2 } else { self.floor + 0.025 }.clamp(-75.0, -36.0);
        }
        let loud = self.key > 0 && db > (self.floor + 9.0).max(-56.0);
        self.hang = if loud { (self.hang + 12).clamp(0, 36) } else { self.hang - 1 }; // a click alone is not speech
        let on = self.key > 0 && self.hang > 12 || self.live && self.hang > 0 && self.key > 0;
        if on && loud {
            let want = 10f32.powf((-20.0 - db) / 20.0).clamp(0.5, 8.0);
            self.gain += (want - self.gain) * if want < self.gain { 0.06 } else { 0.008 };
        }
        x.iter_mut().for_each(|v| *v = soft(*v * self.gain));
        let mut y = [0f32; HOP];
        let sound;
        if self.secret.is_some() {
            self.tongue.run(&x, on, &mut y);
            sound = on || self.tongue.sounding();
        } else {
            y = self.wait[0];
            self.wait.copy_within(1.., 0);
            self.wait[WAIT - 1] = x;
            self.tail = if on { WAIT + 1 } else { self.tail.saturating_sub(1) };
            sound = self.tail > 0;
            let (a, b) = (self.open, if self.tail > 1 { 1.0 } else { 0.0 });
            y.iter_mut().enumerate().for_each(|(i, v)| *v *= a + (b - a) * (i + 1) as f32 / HOP as f32);
            self.open = b;
        }
        self.level = if sound { self.level.max((y.iter().map(|v| v * v).sum::<f32>() / HOP as f32).sqrt()) } else { 0.0 };
        if sound && !self.live {
            self.live = true;
            self.burst = self.burst.wrapping_add(1);
            self.seq = 0;
            self.enc.reset();
            self.frame.clear();
        }
        if self.live {
            self.frame.extend(y);
            if !sound {
                self.finish(out);
            } else if self.frame.len() >= FRAME {
                self.send(0, out);
            }
        }
    }
    fn send(&mut self, flags: u8, out: &mut Vec<Vec<u8>>) {
        self.frame.resize(FRAME, 0.0);
        let mut b = vec![flags | if self.secret.is_some() { TONGUE } else { 0 } | self.burst << 2];
        b.extend(self.seq.to_le_bytes());
        if self.enc.run(self.frame.as_slice().try_into().unwrap(), &mut b) {
            out.push(b);
        }
        self.seq = self.seq.wrapping_add(1);
        self.frame.clear();
    }
    fn finish(&mut self, out: &mut Vec<Vec<u8>>) {
        if self.live {
            self.send(LAST, out);
            self.live = false;
        }
    }
}

// ---------------------------------------------------------------- the listener's side
/// The hall that another tongue brings along: the voice doubled a little beside itself, its octave above, and a
/// long soft echo of both. Made where it is heard, so it costs nothing on the line.
struct Hall {
    past: [f32; 2048],
    at: usize,
    turn: f32,
    lift: f32,
    rooms: [Vec<f32>; 4],
    ends: [usize; 4],
    dull: [f32; 4],
    clear: Biquad,
    left: f32,
}
impl Hall {
    fn new() -> Self {
        Hall { past: [0.0; 2048], at: 0, turn: 0.0, lift: 0.0, rooms: [571, 743, 967, 1181].map(|n| vec![0.0; n]), ends: [0; 4], dull: [0.0; 4], clear: Biquad::high(260.0, 0.7), left: 0.0 }
    }
    fn rings(&self) -> bool {
        self.left > 4e-4
    }
    fn back(&self, d: f32) -> f32 {
        let (i, f) = (d as usize, d.fract());
        let q = |k: usize| self.past[(self.at + 2048 - k) & 2047];
        q(i) * (1.0 - f) + q(i + 1) * f
    }
    /// x goes into the hall, dry is what is heard beside it.
    fn run(&mut self, x: f32, dry: f32) -> f32 {
        self.at = (self.at + 1) & 2047;
        self.past[self.at] = x;
        self.turn = (self.turn + 0.43 / SR) % 1.0;
        let (s, c) = (std::f32::consts::TAU * self.turn).sin_cos();
        let many = self.back(210.0 + 26.0 * s) + self.back(355.0 + 31.0 * c);
        // an octave up: two readers run towards now at double speed and take turns
        self.lift = (self.lift + 1.0 / 900.0) % 1.0;
        let up: f32 = [self.lift, (self.lift + 0.5) % 1.0].iter().map(|&p| self.back(2.0 + (1.0 - p) * 900.0) * (1.0 - (2.0 * p - 1.0).abs())).sum();
        let into = self.clear.run(x * 0.5 + many * 0.28 + up * 0.55);
        let mut y = [0f32; 4];
        for i in 0..4 {
            self.dull[i] += (self.rooms[i][self.ends[i]] - self.dull[i]) * 0.55;
            y[i] = self.dull[i];
        }
        let all = y.iter().sum::<f32>() * 0.5;
        for i in 0..4 {
            self.rooms[i][self.ends[i]] = into * 0.5 + (y[i] - all) * 0.8;
            self.ends[i] = (self.ends[i] + 1) % self.rooms[i].len();
        }
        let wet = y[0] - y[1] + y[2] - y[3];
        self.left = (self.left * 0.9995).max(wet.abs());
        soft(dry * 0.86 + many * 0.17 + wet * 0.34)
    }
}
/// Could this be one of ours? The host asks too, before it passes one on. It never opens them.
pub fn sane(b: &[u8]) -> bool {
    b.len() > HEAD + 3 && b.len() <= MOST && KINDS.contains(&b[HEAD])
}
#[derive(Default, Clone, Copy, Debug)]
pub struct Count {
    pub played: i64,
    pub mended: i64, // from the copy in the next packet
    pub guessed: i64,
    pub late: i64,
}
pub struct Ear {
    dec: Decoder,
    bridge: Bridge,
    box_: BTreeMap<u16, Vec<u8>>,
    later: Vec<Vec<u8>>, // the next burst, come before this one was played to its end
    burst: i32,
    next: u16,
    end: i32,
    going: bool,
    wait: usize, // samples since the first packet of a burst
    want: usize, // samples to wait before the first one is played
    gaps: usize,
    ripe: std::collections::VecDeque<f32>,
    fade: f32,
    foreign: bool,
    pub all: bool, // the listener wants everybody in Aramaic
    turned: bool,  // so this sentence, which came plain, is changed here
    tongue: Option<Box<Tongue>>, // made with the first such sentence. It knows the speaker's voice
    rest: usize,   // hops of it still to come after the last packet
    seed: u32,
    pub count: Count,
    pub level: f32,
    half: [f32; 32],
    hall: Hall,
    // carried on the wind
    air: [Biquad; 3],
    dice: Dice,
    breeze: Biquad,
    gust: [f32; 3], // how high the wind stands, how strong, and how loud it is let in
    echo: Vec<f32>,
    echo_at: usize,
    tail: usize,
}
const LEAST: usize = 960; // 60 ms
const LONGEST: usize = 3840;
const REST: usize = 40; // hops
impl Ear {
    pub fn new(seed: u32) -> Self {
        Ear {
            dec: Decoder::new(), bridge: Bridge { last: [0.0; 800], round: vec![], at: 0, gain: 0.0 }, box_: BTreeMap::new(), later: vec![], burst: -1, next: 0, end: -1, going: false, wait: 0, want: LEAST, gaps: 0, ripe: Default::default(), fade: 0.0, foreign: false, all: false, turned: false, tongue: None, rest: 0, seed, count: Count::default(), level: 0.0, half: [0.0; 32],
hall: Hall::new(), air: [Biquad::high(330.0, 0.7), Biquad::high(260.0, 0.7), Biquad::low(2300.0, 0.6)], dice: Dice::new(seed), breeze: Biquad::band(600.0, 500.0), gust: [600.0, 0.5, 0.0], echo: vec![0.0; 2720], echo_at: 0, tail: 0,
        }
    }
    /// As new, for whoever speaks again after a long pause. What the tongue has learnt about the voice stays, and so does its phrase.
    pub fn again(&mut self) {
        let (seed, all, tongue) = (self.seed, self.all, self.tongue.take());
        *self = Ear { all, tongue, ..Ear::new(seed) };
    }
    pub fn push(&mut self, b: &[u8]) -> bool {
        if !sane(b) {
            return false;
        }
        let (burst, seq) = ((b[0] >> 2) as i32, u16::from_le_bytes([b[1], b[2]]));
        if burst != self.burst {
            if self.burst >= 0 && (self.burst - burst).rem_euclid(64) < 8 {
                self.count.late += 1; // from before the pause
                return false;
            }
            if self.going && self.later.len() < 25 {
                self.later.push(b.to_vec());
                return true;
            }
            self.box_.clear();
            (self.burst, self.next, self.end, self.going, self.wait, self.gaps) = (burst, seq, -1, false, 0, 0);
            self.foreign = b[0] & TONGUE != 0;
            self.turned = self.all && !self.foreign;
        }
        if !self.going && seq < self.next {
            self.next = seq;
        }
        if seq < self.next || seq - self.next > 50 || self.box_.len() > 32 {
            self.count.late += 1;
            self.want = (self.want + 320).min(LONGEST);
            return false;
        }
        if b[0] & LAST != 0 {
            self.end = seq as i32;
        }
        self.box_.insert(seq, b[HEAD..].to_vec());
        true
    }
    pub fn speaking(&self) -> bool {
        self.going || !self.ripe.is_empty() || self.rest > 0
    }
    pub fn busy(&self) -> bool {
        self.speaking() || !self.box_.is_empty() || self.tail > 0 || self.hall.rings()
    }
    /// The next stretch at 16 kHz.
    pub fn pull(&mut self, out: &mut [f32]) {
        if !self.going && !self.later.is_empty() {
            for b in std::mem::take(&mut self.later) {
                self.push(&b);
            }
        }
        if !self.going && !self.box_.is_empty() {
            self.wait += out.len();
            if self.wait >= self.want || self.end >= 0 && self.wait >= LEAST {
                self.going = true;
                self.next = *self.box_.keys().next().unwrap();
                self.dec.reset();
                self.bridge.round.clear();
                self.bridge.last = [0.0; 800];
                if self.rest == 0 || !self.turned { self.fade = 0.0 } // else the end of the last word is still sounding
                self.rest = 0;
                self.want = (self.want - 40).max(LEAST); // a calm line earns a shorter wait
            }
        }
        while self.going && self.ripe.len() < out.len() {
            self.step();
        }
        while !self.going && self.rest > 0 && self.ripe.len() < out.len() {
            self.rest = if self.turn(&[0.0; HOP], false) || self.rest > REST - 2 * LAG { self.rest - 1 } else { 0 };
        }
        let mut e = 0.0;
        for o in out.iter_mut() {
            let v = self.ripe.pop_front();
            self.fade = if self.going || self.rest > 0 || self.ripe.len() > 80 { (self.fade + 0.0125).min(1.0) } else { (self.fade - 0.0125).max(0.0) };
            *o = v.unwrap_or(0.0) * self.fade;
            e += *o * *o;
        }
        let l = (e / out.len().max(1) as f32).sqrt();
        self.level = l.max(self.level * 0.8);
        let sung = self.foreign || self.turned;
        if sung || self.hall.rings() {
            let k = sung as i32 as f32;
            out.iter_mut().for_each(|v| *v = self.hall.run(*v * k, *v));
        }
    }
    /// Makes 40 ms: what is due, else its copy, else a guess.
    fn step(&mut self) {
        let mut y = [0f32; FRAME];
        if self.box_.len() > 8 {
            // a pile after a stall. Go on with the newest instead of lagging behind for good
            while self.box_.len() > 2 {
                self.next = self.box_.pop_first().unwrap().0.wrapping_add(1);
                self.count.late += 1;
            }
        }
        if let Some(b) = self.box_.remove(&self.next) {
            if self.dec.run(&b, &mut y) { self.bridge.real(&mut y) } else { self.bridge.guess(&mut y) }
            self.count.played += 1;
            self.gaps = 0;
            self.over();
        } else if self.box_.is_empty() {
            // nothing here yet: bridge it without giving the packet up, which makes the wait longer
            self.bridge.guess(&mut y);
            self.count.guessed += 1;
            self.gaps += 1;
            self.want = (self.want + 320).min(LONGEST);
            if self.gaps > 3 {
                self.going = false;
                self.next = self.next.saturating_add(1);
            }
        } else {
            if self.box_.get(&self.next.saturating_add(1)).is_some_and(|b| self.dec.copy(b, &mut y)) {
                self.bridge.real(&mut y);
                self.count.mended += 1;
            } else {
                self.bridge.guess(&mut y);
                self.count.guessed += 1;
            }
            self.over();
        }
        if self.turned {
            for h in y.chunks_exact(HOP) {
                let e = h.iter().map(|v| v * v).sum::<f32>() / HOP as f32;
                self.turn(h.try_into().unwrap(), e > 4e-6);
            }
            self.rest = REST;
        } else {
            self.ripe.extend(y);
        }
    }
    /// Another 10 ms through the tongue. Is it still sounding?
    fn turn(&mut self, x: &[f32; HOP], on: bool) -> bool {
        let seed = self.seed;
        let t = self.tongue.get_or_insert_with(|| Box::new(Tongue::new(seed, Lang::Aramaic)));
        let mut y = [0f32; HOP];
        t.run(x, on, &mut y);
        self.ripe.extend(y);
        t.sounding()
    }
    fn over(&mut self) {
        if self.end == self.next as i32 || self.next == u16::MAX {
            self.going = false;
            self.box_.clear();
        }
        self.next = self.next.saturating_add(1);
    }
    /// Twice the rate, so that the mixer's simple curve between samples stays below hearing.
    pub fn double(&mut self, x: &[f32], out: &mut Vec<f32>) {
        #[rustfmt::skip]
        const C: [f32; 8] = [0.6326, -0.2010, 0.1098, -0.0671, 0.0416, -0.0249, 0.0138, -0.0068]; // half-band
        for &v in x {
            self.half.copy_within(1.., 0);
            self.half[31] = v;
            let h = &self.half[16..];
            let s: f32 = (0..8).map(|k| C[k] * (h[7 - k] + h[8 + k])).sum();
            out.push(h[7]);
            out.push(s);
        }
    }
    /// The same speech from far away, carried on the wind: airy, with a breath of it around the words and a soft echo behind.
    pub fn afar(&mut self, x: &[f32], out: &mut Vec<f32>) {
        for (i, &v) in x.iter().enumerate() {
            if self.going { self.tail = 13000 } else { self.tail = self.tail.saturating_sub(1) }
            if self.tail == 0 {
                self.echo[self.echo_at] = 0.0;
                self.echo_at = (self.echo_at + 1) % self.echo.len();
                self.gust[2] = 0.0;
                out.push(0.0);
                continue;
            }
            if i % 160 == 0 {
                let (a, b) = (self.dice.noise(), self.dice.noise());
                self.gust[0] = (self.gust[0] + a * 26.0 + (620.0 - self.gust[0]) * 0.01).clamp(380.0, 950.0);
                self.gust[1] = (self.gust[1] + b * 0.05 + (0.5 - self.gust[1]) * 0.015).clamp(0.1, 1.0);
                let f = Biquad::band(self.gust[0], self.gust[0] * 0.7);
                self.breeze.tune(f);
            }
            self.gust[2] += (self.going as i32 as f32 - self.gust[2]) * 0.00016; // comes and goes within half a second
            let y = self.air.iter_mut().fold(v * 1.9, |y, f| f.run(y));
            let y = y / (1.0 + 0.6 * y.abs()) * (0.82 + 0.36 * self.gust[1]);
            let back = self.echo[self.echo_at];
            self.echo[self.echo_at] = y * 0.42 + back * 0.4;
            self.echo_at = (self.echo_at + 1) % self.echo.len();
            let n = self.dice.noise();
            out.push(soft(y + back * 0.55 + self.breeze.run(n) * 0.085 * self.gust[1] * self.gust[2]));
        }
    }
}

// ---------------------------------------------------------------- for GDScript
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct NativeMouth {
    m: Mouth,
}
#[godot_api]
impl NativeMouth {
    #[func]
    fn at(rate: f64, seed: i64) -> Gd<Self> {
        Gd::from_object(Self { m: Mouth::new(rate.clamp(8000.0, 384000.0), seed as u32) })
    }
    /// Sound from the microphone in, packets out. tongue: 0 plain, 1 of angels, 2 Aramaic.
    #[func]
    fn feed(&mut self, x: PackedVector2Array, talk: bool, tongue: i64) -> Array<PackedByteArray> {
        let mut out = vec![];
        self.m.feed(x.as_slice().iter().map(|v| if v.x.is_finite() && v.y.is_finite() { (v.x + v.y) * 0.5 } else { 0.0 }), talk, match tongue { 1 => Some(Lang::Angels), 2 => Some(Lang::Aramaic), _ => None }, &mut out);
        out.iter().map(|b| PackedByteArray::from(b.as_slice())).collect()
    }
    #[func]
    fn live(&self) -> bool {
        self.m.live
    }
    /// How loud since the last time this was asked.
    #[func]
    fn level(&mut self) -> f32 {
        std::mem::take(&mut self.m.level)
    }
}
#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct NativeEar {
    e: Ear,
    far: PackedVector2Array,
}
#[godot_api]
impl NativeEar {
    #[func]
    fn at(seed: i64) -> Gd<Self> {
        Gd::from_object(Self { e: Ear::new(seed as u32), far: PackedVector2Array::new() })
    }
    /// As new, but with the voice still known. See `Ear::again`.
    #[func]
    fn again(&mut self) {
        self.e.again();
    }
    /// From the next sentence on: whoever speaks plainly is heard in Aramaic.
    #[func]
    fn aramaic(&mut self, on: bool) {
        self.e.all = on;
    }
    #[func]
    fn sane(b: PackedByteArray) -> bool {
        sane(b.as_slice())
    }
    #[func]
    fn push(&mut self, b: PackedByteArray) -> bool {
        self.e.push(b.as_slice())
    }
    /// The next `n` frames at 32 kHz as heard beside the speaker. `far` has the same from far away.
    #[func]
    fn pull(&mut self, n: i64) -> PackedVector2Array {
        let mut x = vec![0f32; (n.clamp(0, 32000) / 2) as usize];
        self.e.pull(&mut x);
        let (mut r, mut a, mut b) = (vec![], vec![], vec![]);
        self.e.afar(&x, &mut r);
        self.e.double(&x, &mut a);
        // far away nothing is left above 3 kHz, so a straight line between samples is enough
        for (i, v) in r.iter().enumerate() {
            b.push(if i > 0 { (r[i - 1] + v) * 0.5 } else { *v });
            b.push(*v);
        }
        let two = |x: &[f32]| x.iter().map(|v| Vector2::new(*v, *v)).collect();
        self.far = two(&b);
        two(&a)
    }
    #[func]
    fn far(&self) -> PackedVector2Array {
        self.far.clone()
    }
    /// Something is there or on its way.
    #[func]
    fn busy(&self) -> bool {
        self.e.busy()
    }
    #[func]
    fn speaking(&self) -> bool {
        self.e.speaking()
    }
    #[func]
    fn foreign(&self) -> bool {
        self.e.foreign
    }
    #[func]
    fn level(&self) -> f32 {
        self.e.level
    }
    /// Packets played, mended from the next one, guessed, and thrown away as too late.
    #[func]
    fn count(&self) -> PackedInt64Array {
        let c = self.e.count;
        PackedInt64Array::from(&[c.played, c.mended, c.guessed, c.late])
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::f32::consts::TAU;
    /// Something like speech at 48 kHz: a buzzing tone that glides, with four loud and quiet stretches a second.
    fn talk(secs: f32) -> Vec<f32> {
        let mut ph = 0.0;
        (0..(secs * 48000.0) as usize).map(|i| {
            let t = i as f32 / 48000.0;
            ph += (130.0 + 30.0 * (TAU * 0.4 * t).sin()) / 48000.0;
            let s: f32 = (1..14).map(|k| (TAU * ph * k as f32).sin() / k as f32).sum();
            s * 0.12 * (0.55 - 0.45 * (TAU * 4.0 * t).cos())
        }).collect()
    }
    fn say(m: &mut Mouth, x: &[f32], key: bool, secret: Option<Lang>) -> Vec<Vec<u8>> {
        let mut out = vec![];
        x.chunks(800).for_each(|c| m.feed(c.iter().copied(), key, secret, &mut out));
        out
    }
    /// Gives the ear one packet every 40 ms and takes the sound as it comes.
    fn hear(e: &mut Ear, p: &[Vec<u8>], lost: impl Fn(usize) -> bool) -> Vec<f32> {
        let mut out = vec![];
        for i in 0..p.len() + 60 {
            if i < p.len() && !lost(i) {
                assert!(e.push(&p[i]));
            }
            let mut y = [0f32; FRAME];
            e.pull(&mut y);
            out.extend(y);
        }
        out
    }
    fn loud(x: &[f32]) -> f32 {
        (x.iter().map(|v| v * v).sum::<f32>() / x.len() as f32).sqrt()
    }
    #[test]
    fn a_voice_arrives_plain_and_in_the_tongue_of_angels() {
        for secret in [None, Some(Lang::Angels), Some(Lang::Aramaic)] {
            let mut m = Mouth::new(48000.0, 3);
            let mut p = say(&mut m, &talk(4.0), true, secret);
            p.extend(say(&mut m, &[0.0; 48000], true, secret));
            assert!((95..120).contains(&p.len()), "{} packets", p.len());
            assert!(p.iter().all(|b| sane(b) && (b[0] & TONGUE != 0) == secret.is_some()));
            let bytes = p.iter().map(|b| b.len()).sum::<usize>() / p.len();
            assert!((40..110).contains(&bytes), "{bytes} bytes");
            let mut e = Ear::new(1);
            let y = hear(&mut e, &p, |_| false);
            assert_eq!(e.count.played, p.len() as i64);
            assert_eq!(e.count.guessed + e.count.mended + e.count.late, 0);
            assert!((0.03..0.35).contains(&loud(&y[8000..56000])), "loudness {}", loud(&y[8000..56000]));
            assert!(y.iter().all(|v| v.abs() <= 1.0) && !e.busy());
        }
    }
    /// A listener who wants Aramaic gets it from whoever speaks plainly: 60 ms later, to the last syllable, as loud, and silent at the end.
    #[test]
    fn a_listener_can_have_everybody_in_aramaic() {
        let mut m = Mouth::new(48000.0, 3);
        let mut p = say(&mut m, &talk(4.0), true, None);
        p.extend(say(&mut m, &[0.0; 48000], true, None));
        let plain = hear(&mut Ear::new(1), &p, |_| false);
        let mut e = Ear::new(1);
        e.all = true;
        let y = hear(&mut e, &p, |i| i % 11 == 5);
        let k = loud(&y[8000..56000]) / loud(&plain[8000..56000]);
        assert!((0.5..2.0).contains(&k), "{k} times as loud");
        assert!(!e.foreign && e.turned && !e.busy() && y.iter().all(|v| v.abs() <= 1.0));
        // the tongue remembers the voice when they speak again after a pause
        let had = e.tongue.as_ref().unwrap().known();
        e.again();
        assert!(had > 10.0 && e.all && e.tongue.as_ref().unwrap().known() == had && e.burst == -1);
        // what comes changed already is left alone
        let mut m = Mouth::new(48000.0, 3);
        let p = say(&mut m, &talk(2.0), true, Some(Lang::Angels));
        let (a, mut e) = (hear(&mut Ear::new(1), &p, |_| false), Ear::new(1));
        e.all = true;
        assert!(hear(&mut e, &p, |_| false) == a && e.tongue.is_none());
    }
    #[test]
    fn silence_and_a_key_that_is_up_send_nothing() {
        let mut m = Mouth::new(44100.0, 3);
        assert!(say(&mut m, &talk(2.0), false, None).is_empty());
        let mut d = Dice::new(5);
        let hiss: Vec<f32> = (0..96000).map(|_| d.noise() * 0.001).collect();
        assert!(say(&mut m, &hiss, true, None).is_empty());
    }
    #[test]
    fn the_switch_of_tongues_is_immediate() {
        let mut m = Mouth::new(48000.0, 3);
        let x = talk(3.0);
        let a = say(&mut m, &x[..60000], true, None);
        let b = say(&mut m, &x[60000..], true, Some(Lang::Angels));
        assert!(a.iter().all(|b| b[0] & TONGUE == 0));
        assert!(b[0][0] & LAST != 0, "the plain burst ends");
        assert!(b.len() > 20 && b[1..].iter().all(|b| b[0] & TONGUE != 0));
        assert!(b[1..].iter().all(|q| q[0] >> 2 != b[0][0] >> 2));
    }
    #[test]
    fn lost_packets_are_bridged() {
        let mut m = Mouth::new(48000.0, 3);
        let p = say(&mut m, &talk(6.0), true, None);
        let whole = hear(&mut Ear::new(1), &p, |_| false);
        let mut e = Ear::new(1);
        let y = hear(&mut e, &p, |i| i % 10 == 7);
        assert!(e.count.mended > e.count.guessed && e.count.mended + e.count.guessed >= p.len() as i64 / 10 - 1, "{:?}", e.count);
        let ratio = loud(&y[16000..80000]) / loud(&whole[16000..80000]);
        assert!((0.9..1.1).contains(&ratio), "{ratio}");
        // no holes: the quietest 20 ms is not quieter than without loss
        let least = |x: &[f32]| x[16000..80000].chunks(320).map(loud).fold(1.0, f32::min);
        assert!(least(&y) > least(&whole) * 0.3);
        // half of them gone, then the line is dead: it falls silent by itself
        let mut e = Ear::new(1);
        let y = hear(&mut e, &p, |i| i % 2 == 1 || i > 60);
        assert!(!e.busy() && loud(&y[y.len() - 1600..]) == 0.0);
    }
    #[test]
    fn packets_out_of_order_are_sorted() {
        let mut m = Mouth::new(48000.0, 3);
        let mut p = say(&mut m, &talk(3.0), true, None);
        (4..p.len() - 1).step_by(6).for_each(|i| p.swap(i, i + 1));
        let mut e = Ear::new(1);
        hear(&mut e, &p, |_| false);
        assert!(e.count.played >= p.len() as i64 - 2, "{:?}", e.count);
    }
    #[test]
    fn rubbish_is_harmless() {
        let mut m = Mouth::new(48000.0, 3);
        let p = say(&mut m, &talk(3.0), true, Some(Lang::Aramaic));
        let mut e = Ear::new(1);
        e.all = true;
        assert!(!e.push(&[]) && !e.push(&[1, 2]) && !e.push(&[0; 2000]) && !e.push(&[7; 40]));
        let n: usize = std::env::var("FUZZ").ok().and_then(|x| x.parse().ok()).unwrap_or(4000);
        let mut s = 1u32;
        let mut r = |n: usize| { s = s.wrapping_mul(747796405).wrapping_add(2891336453); (s >> 8) as usize % n };
        for i in 0..n {
            let mut b = p[r(p.len())].clone();
            match i % 3 {
                0 => b[HEAD + 1..].iter_mut().for_each(|v| *v = r(256) as u8),
                1 => for _ in 0..3 { let k = r(b.len()); b[k] = r(256) as u8 },
                _ => b.truncate(r(b.len() - 1) + 2),
            }
            b[1] = (i % 251) as u8;
            e.push(&b);
            let mut y = [0f32; 700];
            e.pull(&mut y);
            assert!(y.iter().all(|v| v.is_finite() && v.abs() <= 1.0));
        }
    }
    #[test]
    fn any_microphone_rate_will_do() {
        for rate in [16000.0, 44100.0, 48000.0, 96000.0] {
            let tone = |hz: f64| {
                let mut d = Down::new(rate);
                let mut y = vec![];
                let x: Vec<f32> = (0..rate as usize).map(|i| (std::f64::consts::TAU * hz * i as f64 / rate).sin() as f32).collect();
                x.chunks(777).for_each(|c| d.run(c.iter().copied(), &mut y));
                assert!((15900..=16000).contains(&y.len()), "{rate}: {}", y.len());
                loud(&y[2000..15000])
            };
            assert!((tone(1000.0) - 0.7071).abs() < 0.02, "{rate}: {}", tone(1000.0));
            if rate > 40000.0 {
                assert!(tone(10000.0) < 0.02, "{rate}: {}", tone(10000.0));
            }
        }
    }
}
