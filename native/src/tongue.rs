//! The tongue of angels, a sung language of our own. Hears where the syllables of a voice begin, how high, how loud and how long
//! they are, and speaks syllables of the invented language in that rhythm and melody. No recognition of any kind: which
//! word comes next is drawn by lot, so nothing of what was said is left in the sound.
//!
//! It still sounds like the speaker, because the beats of the vocal cords are theirs: single periods of the voice with
//! its words filtered out (the residual of linear prediction), taken from earlier vowels and set at the pitch of now.
//! The throat length and the colour of the microphone are measured and kept as well. See "Voices" in docs/networking/voices.md.
use crate::dice::Dice;
use std::f32::consts::{PI, TAU};

pub const SR: f32 = 16000.0;
/// Samples handled at once: 10 ms.
pub const HOP: usize = 160;
/// Hops the speech lags behind the voice, so that the start of a syllable is known when it is due.
pub const LAG: usize = 6;

// ---------------------------------------------------------------- the language
/// Words, with syllables apart. Particles come first, they join the others. Meanings are in docs/networking/voices.md.
const PARTICLES: usize = 7;
#[rustfmt::skip]
const WORDS: [&str; 52] = [
    "e", "la", "o", "vi", "an", "mu", "sha",
    "a-mi-ye", "lo-rin", "ve-la", "su-ri", "fe-nu", "ho-lu", "ni-ma", "shu-lo", "me-ri-vo", "o-ne-sil", "yu-ne", "li-fa", "dho-ra",
    "ta-mi", "ne-so", "o-ra-vi", "li-nu", "va-rosh", "se-li-ne", "ma-ye", "i-lo", "ha-ni", "lu-dhe", "nor", "mil", "re-no",
    "bo-lu-me", "fa-ri-yo", "a-lu-ve", "sho-re-na", "du-mi-ra", "yo-la-me", "ke-lu", "hu-ri", "me-lo", "no-va",
    "la-ru", "ti-ni", "be-ro", "o-ri", "u-ne", "a-ma-li", "so-fe", "ri-ve", "yal",
];
#[derive(Clone, Copy, PartialEq, Debug)]
#[rustfmt::skip]
pub enum Con { None, B, D, K, T, Dh, F, V, S, Sh, H, L, M, N, R, Y }
#[derive(Clone, Copy, Debug)]
pub struct Syl {
    pub on: Con,
    pub v: usize,
    pub coda: Con,
}
/// First three formants of the vowels a, e, i, o, u in a man's throat. Open and far forward, as in singing.
const VOWELS: [[f32; 3]; 5] = [
    [770.0, 1240.0, 2600.0],
    [470.0, 1920.0, 2620.0],
    [305.0, 2220.0, 2950.0],
    [460.0, 850.0, 2520.0],
    [330.0, 800.0, 2400.0],
];
pub fn syllable(s: &str) -> Syl {
    #[rustfmt::skip]
    const NAMES: [(&str, Con); 15] = [("dh", Con::Dh), ("sh", Con::Sh), ("b", Con::B), ("d", Con::D), ("k", Con::K), ("t", Con::T), ("f", Con::F), ("v", Con::V), ("s", Con::S), ("h", Con::H), ("l", Con::L), ("m", Con::M), ("n", Con::N), ("r", Con::R), ("y", Con::Y)];
    let con = |t: &str| NAMES.iter().find(|q| t.starts_with(q.0)).map_or(Con::None, |q| q.1);
    let at = s.find(['a', 'e', 'i', 'o', 'u']).unwrap_or(0);
    Syl {
        on: if at > 0 { con(s) } else { Con::None },
        v: "aeiou".find(&s[at..at + 1]).unwrap_or(0),
        coda: con(s[at + 1..].trim_start_matches(['a', 'e', 'i', 'o', 'u'])),
    }
}
/// Goes on speaking for ever: a word, now and then a particle, never the same word twice in a row.
struct Speech {
    left: Vec<Syl>,
    last: usize,
}
impl Speech {
    fn next(&mut self, d: &mut Dice) -> Syl {
        if self.left.is_empty() {
            let mut w = self.last;
            while w == self.last {
                w = if self.last >= PARTICLES && d.roll() < 0.3 {
                    d.next() as usize % PARTICLES
                } else {
                    PARTICLES + d.next() as usize % (WORDS.len() - PARTICLES)
                };
            }
            self.last = w;
            self.left = WORDS[w].split('-').rev().map(syllable).collect();
        }
        self.left.pop().unwrap()
    }
}

// ---------------------------------------------------------------- listening
/// What is known about 10 ms of the voice.
#[derive(Clone, Copy, Default)]
struct Heard {
    level: f32, // loudness, linear
    song: f32,  // loudness of what carries syllables, in dB
    pitch: f32, // Hz, or 0 without a tone
    on: bool,
    first: bool, // a syllable begins here
}
#[derive(Clone, Copy, Default)]
pub struct Biquad {
    b: [f32; 3],
    a: [f32; 2],
    z: [f32; 2],
}
impl Biquad {
    pub fn run(&mut self, x: f32) -> f32 {
        let y = self.b[0] * x + self.z[0];
        self.z[0] = self.b[1] * x - self.a[0] * y + self.z[1];
        self.z[1] = self.b[2] * x - self.a[1] * y;
        y
    }
    pub fn high(f: f32, q: f32) -> Self {
        let (s, c) = (TAU * f / SR).sin_cos();
        let al = s / (2.0 * q);
        let n = 1.0 / (1.0 + al);
        Biquad {
            b: [(1.0 + c) * 0.5 * n, -(1.0 + c) * n, (1.0 + c) * 0.5 * n],
            a: [-2.0 * c * n, (1.0 - al) * n],
            z: [0.0; 2],
        }
    }
    pub fn low(f: f32, q: f32) -> Self {
        let (s, c) = (TAU * f / SR).sin_cos();
        let al = s / (2.0 * q);
        let n = 1.0 / (1.0 + al);
        Biquad {
            b: [(1.0 - c) * 0.5 * n, (1.0 - c) * n, (1.0 - c) * 0.5 * n],
            a: [-2.0 * c * n, (1.0 - al) * n],
            z: [0.0; 2],
        }
    }
    /// Lets a band through, as loud as it is in its middle.
    pub fn band(f: f32, w: f32) -> Self {
        let (s, c) = (TAU * f / SR).sin_cos();
        let al = s * w / (2.0 * f);
        let n = 1.0 / (1.0 + al);
        Biquad { b: [al * n, 0.0, -al * n], a: [-2.0 * c * n, (1.0 - al) * n], z: [0.0; 2] }
    }
    /// Takes over how another one sounds, without a click.
    pub fn tune(&mut self, f: Biquad) {
        (self.b, self.a) = (f.b, f.a);
    }
    /// Raises or lowers a band, or everything above it.
    fn shape(&mut self, f: f32, q: f32, db: f32, shelf: bool) {
        let a = 10f32.powf(db / 40.0);
        let (s, c) = (TAU * f / SR).sin_cos();
        let al = s / (2.0 * q);
        let (b0, b1, b2, a0, a1, a2) = if shelf {
            let k = 2.0 * a.sqrt() * al;
            (
                a * (a + 1.0 + (a - 1.0) * c + k),
                -2.0 * a * (a - 1.0 + (a + 1.0) * c),
                a * (a + 1.0 + (a - 1.0) * c - k),
                a + 1.0 - (a - 1.0) * c + k,
                2.0 * (a - 1.0 - (a + 1.0) * c),
                a + 1.0 - (a - 1.0) * c - k,
            )
        } else {
            (1.0 + al * a, -2.0 * c, 1.0 - al * a, 1.0 + al / a, -2.0 * c, 1.0 - al / a)
        };
        self.b = [b0 / a0, b1 / a0, b2 / a0];
        self.a = [a1 / a0, a2 / a0];
    }
    /// A resonance of the throat, 1 at 0 Hz.
    fn ring(&mut self, f: f32, w: f32) {
        let r = (-PI * w / SR).exp();
        self.a = [-2.0 * r * (TAU * f.min(7600.0) / SR).cos(), r * r];
        self.b = [1.0 + self.a[0] + self.a[1], 0.0, 0.0];
    }
}
/// Predictor of the given order for a windowed stretch of voice.
fn predict(x: &[f32], a: &mut [f32; ORDER + 1]) {
    let mut r = [0f32; ORDER + 1];
    for (k, q) in r.iter_mut().enumerate() {
        *q = x[k..].iter().zip(x).map(|(a, b)| a * b).sum();
    }
    r[0] = r[0] * 1.0005 + 1e-9;
    *a = [0.0; ORDER + 1];
    a[0] = 1.0;
    let mut e = r[0];
    for i in 1..=ORDER {
        let k = -(0..i).map(|j| a[j] * r[i - j]).sum::<f32>() / e;
        let b = *a;
        for j in 1..=i {
            a[j] = b[j] + k * b[i - j];
        }
        e *= 1.0 - k * k;
    }
}
const ORDER: usize = 18;
const PAST: usize = 1024;
const SPAN: usize = 480; // 30 ms, what one look at the throat takes in
const BEATS: usize = 64;
const MID: usize = 80; // samples to either side of a beat's snap that all beats are compared over
const SAME: f32 = 0.9;
const DULL: f32 = 0.88;
/// One beat of the vocal cords, two periods long and faded at both ends.
#[derive(Clone)]
struct Beat {
    t: f32,
    w: Vec<f32>,
}

// ---------------------------------------------------------------- speaking
/// Seconds a vowel is held at most, before the next syllable comes to one that goes on and on.
const HOLD: f32 = 0.6;
const WIDTH: [f32; 5] = [104.0, 117.0, 182.0, 200.0, 280.0];
/// How the mouth stands. Loudness: tone, breath through the throat, hiss at the narrow place.
#[derive(Clone, Copy)]
struct Mouth {
    f: [f32; 3],
    tone: f32,
    breath: f32,
    hiss: f32,
    band: [f32; 3], // where the hiss is and how wide, and a second band at this multiple
    beat: f32,      // trill: dips in loudness, 0 to 1
    rate: f32,      // trill: per second
    wide: f32,      // width of the resonances
    secs: f32,
    tau: f32, // seconds the mouth needs to get there
}
/// Which way the mouth goes through a syllable.
#[derive(Clone, Copy, PartialEq)]
enum Part {
    Still,
    Onset,
    Vowel,
    Coda,
}
pub struct Tongue {
    // listening
    past: [f32; PAST],
    slow: [f32; 256], // a quarter of the sampling rate, for the pitch
    lp: [Biquad; 2],
    song: [Biquad; 2],
    song_e: f32,
    loud: f32,
    stay: i32,
    pitches: [f32; 5],
    usual: f32,  // Hz, this speaker's middle pitch
    voiced: f32, // share of the last moments that had a tone. 0 is whispering
    throat: f32, // length of the throat, 1 is a man's
    seen: f32,
    top: f32,
    dip: f32,
    dip_at: usize,
    since: usize,
    was_on: bool,
    line: [Heard; LAG + 1], // the newest last
    beats: Vec<Beat>,
    beat_n: usize,
    common: [f32; 2 * MID],
    sign: f32,
    dice: Dice,
    // speaking
    speech: Speech,
    syl: Syl,
    part: Part,
    plan: Vec<Mouth>, // what is left of a consonant, the next one last
    left: f32,
    held: f32,
    peak: f32,
    long: f32,
    now: Mouth,
    goal: Mouth,
    even: f32, // makes all vowels equally loud
    even_to: f32,
    level: f32,
    hz: f32,
    sway: f32, // where the vibrato is, in turns
    due: f32,
    beat_i: usize,
    step: i32,
    out: Vec<f32>, // beats still sounding
    at: usize,
    res: [Biquad; 5],
    hiss: [Biquad; 2],
    turn: f32,
    trill: f32,
    grit: f32,
    tilt: f32,
    floor: Biquad,
    before: f32,
    drift: [f32; 3],
    // colour of the voice and of the microphone
    ears: [[Biquad; BANDS]; 2],
    mean: [[f32; BANDS]; 2],
    eq: [Biquad; BANDS],
    eq_db: [f32; BANDS],
}
const BANDS: usize = 6;
const COLOUR: [f32; BANDS] = [220.0, 500.0, 1100.0, 2100.0, 3600.0, 5600.0];

impl Tongue {
    pub fn new(seed: u32) -> Self {
        let mut dice = Dice::new(seed);
        let syl = Syl { on: Con::None, v: 0, coda: Con::None };
        let still = vowel(0, 1.0);
        let rest = Mouth { tone: 0.0, breath: 0.0, ..still };
        let mut t = Tongue {
            past: [0.0; PAST],
            slow: [0.0; 256],
            lp: [Biquad::low(900.0, 0.54), Biquad::low(900.0, 1.31)],
            song: [Biquad::high(250.0, 0.7), Biquad::low(3200.0, 0.7)],
            song_e: 0.0,
            loud: -50.0,
            stay: 0,
            pitches: [0.0; 5],
            usual: 0.0,
            voiced: 1.0,
            throat: 1.0,
            seen: 0.0,
            top: -90.0,
            dip: -90.0,
            dip_at: 0,
            since: 0,
            was_on: false,
            line: [Heard::default(); LAG + 1],
            beats: vec![],
            beat_n: 0,
            common: [0.0; 2 * MID],
            sign: 0.0,
            speech: Speech { left: vec![], last: 0 },
            syl,
            part: Part::Still,
            plan: vec![],
            left: 0.0,
            held: 0.0,
            peak: 0.0,
            long: 0.0,
            now: rest,
            goal: rest,
            even: 0.0,
            even_to: 0.0,
            level: 0.0,
            hz: 0.0,
            sway: 0.0,
            due: 0.0,
            beat_i: 0,
            step: 1,
            out: vec![0.0; 2048],
            at: 0,
            res: [Biquad::default(); 5],
            hiss: [Biquad::default(); 2],
            turn: 0.0,
            trill: 0.0,
            grit: 0.0,
            tilt: 0.0,
            floor: Biquad::high(75.0, 0.7),
            before: 0.0,
            drift: [0.0; 3],
            ears: [COLOUR.map(|f| Biquad::band(f, f * 0.6)); 2],
            mean: [[0.0; BANDS]; 2],
            eq: [Biquad { b: [1.0, 0.0, 0.0], ..Default::default() }; BANDS],
            eq_db: [0.0; BANDS],
            dice: Dice::new(1),
        };
        // until the first own vowel is heard: a plain beat with a little roughness
        for _ in 0..8 {
            let p = 130usize;
            let w = (0..2 * p)
                .map(|i| {
                    let q = i as f32 - p as f32;
                    (if q >= 0.0 {
                        (-q / 3.0).exp() * if i % 2 == 0 { 1.0 } else { -0.55 }
                    } else {
                        0.4 * (q / 9.0).exp()
                    } + dice.noise() * 0.035)
                        * hann(i, 2 * p)
                })
                .collect();
            t.keep(p as f32, w);
        }
        t.beat_n = 0;
        t.dice = dice;
        t
    }
    /// The pitch it speaks at now.
    #[cfg(test)]
    pub fn hz(&self) -> f32 {
        self.hz
    }
    pub fn sounding(&self) -> bool {
        self.part != Part::Still || self.level > 1e-4
    }
    /// The next 10 ms. on: someone speaks. The answer belongs to the moment LAG hops ago.
    pub fn run(&mut self, x: &[f32; HOP], on: bool, out: &mut [f32; HOP]) {
        self.listen(x, on);
        self.speak(out);
    }

    fn listen(&mut self, x: &[f32; HOP], on: bool) {
        self.past.copy_within(HOP.., 0);
        self.past[PAST - HOP..].copy_from_slice(x);
        self.slow.copy_within(HOP / 4.., 0);
        let (mut e, mut s) = (0.0, 0.0);
        for (i, &v) in x.iter().enumerate() {
            let l = self.lp[0].run(v);
            let l = self.lp[1].run(l);
            if i % 4 == 0 {
                self.slow[256 - HOP / 4 + i / 4] = l;
            }
            let b = self.song[0].run(v);
            let b = self.song[1].run(b);
            e += v * v;
            s += b * b;
        }
        self.song_e += (s / HOP as f32 - self.song_e) * 0.55;
        let mut h =
            Heard { level: (e / HOP as f32).sqrt(), song: 10.0 * (self.song_e + 1e-9).log10(), ..Default::default() };
        // breath, echo and the hum of a room between two sentences are not worth a word
        self.loud = (self.loud - 0.04).max(h.song);
        self.stay = if h.song > self.loud - 25.0 { 9 } else { self.stay - 1 };
        let on = on && self.stay > 0;
        h.on = on;
        let (p, sure) = self.pitch();
        let ok = on && sure > 0.52 && h.song > -62.0;
        self.pitches.copy_within(1.., 0);
        self.pitches[4] = if ok { p } else { 0.0 };
        let mut heard = 0.0;
        if ok {
            let mut q: Vec<f32> = self.pitches.iter().copied().filter(|x| *x > 0.0).collect();
            q.sort_by(f32::total_cmp);
            heard = q[q.len() / 2];
            self.usual += if self.usual == 0.0 { heard } else { (heard - self.usual) * 0.01 };
        }
        if on {
            self.voiced += (ok as i32 as f32 - self.voiced) * 0.012;
            if ok && sure > 0.8 && h.song > self.top - 14.0 {
                self.study(p);
            }
        }
        // a syllable starts at the bottom of a dip in loudness, or after silence
        self.line.copy_within(1.., 0);
        self.since += 1;
        self.dip_at += 1;
        self.top = self.top.max(h.song);
        if h.song < self.dip || !on {
            self.dip = h.song;
            self.dip_at = 0;
        }
        let deep = self.top - self.dip;
        if on && !self.was_on {
            h.first = true;
            (self.since, self.top, self.dip, self.dip_at) = (0, h.song, h.song, 0);
        } else if on && self.since > 10 && deep > 2.2 && h.song > self.dip + 2.2 {
            let at = LAG - self.dip_at.min(LAG);
            if at == LAG {
                h.first = true
            } else {
                self.line[at].first = true
            }
            (self.since, self.top, self.dip) = (self.dip_at, h.song, h.song);
            self.dip_at = 0;
        } else if h.song > self.dip + 1.2 && deep <= 2.2 {
            self.dip = h.song; // only a ripple
        }
        self.was_on = on;
        self.line[LAG] = h;
        self.line[LAG - 3].pitch = heard; // it was measured over the last 40 ms, so it belongs to their middle
    }
    /// Pitch in Hz and how sure that is, 0 to 1.
    fn pitch(&self) -> (f32, f32) {
        const N: usize = 150;
        let x = &self.slow;
        let end = 256 - N;
        let a = &x[end..];
        let ea: f32 = a.iter().map(|v| v * v).sum::<f32>() + 1e-7;
        let mut c = [0f32; 66];
        for (l, q) in c.iter_mut().enumerate().skip(7) {
            let b = &x[end - l..256 - l];
            let eb: f32 = b.iter().map(|v| v * v).sum::<f32>() + 1e-7;
            *q = a.iter().zip(b).map(|(a, b)| a * b).sum::<f32>() / (ea * eb).sqrt();
        }
        let (mut best, mut sure, mut how) = (0, 0.0, -9.0);
        for l in 8..65 {
            if c[l] < c[l - 1] || c[l] < c[l + 1] {
                continue;
            }
            let off = if self.usual > 0.0 { (SR / 4.0 / l as f32 / self.usual).log2().abs() } else { 0.0 };
            let far = if self.pitches[4] > 0.0 { (SR / 4.0 / l as f32 / self.pitches[4]).log2().abs() } else { 0.0 };
            let s = c[l] - l as f32 * 0.004 - 0.12 * (off - 0.5).max(0.0) - 0.1 * far.min(1.0);
            if s > how {
                (best, sure, how) = (l, c[l], s);
            }
        }
        if best == 0 {
            return (0.0, 0.0);
        }
        let (p, q, r) = (c[best - 1], c[best], c[best + 1]);
        let d = p - 2.0 * q + r;
        (SR / 4.0 / (best as f32 + if d < -1e-6 { 0.5 * (p - r) / d } else { 0.0 }), sure)
    }
    /// Learns from a clear vowel: a beat of the cords, the length of the throat, the colour.
    fn study(&mut self, hz: f32) {
        let mut x = [0f32; SPAN + ORDER];
        let from = PAST - SPAN - ORDER;
        for i in 0..SPAN + ORDER {
            x[i] = self.past[from + i] - 0.95 * self.past[from + i - 1];
        }
        let mut w = [0f32; SPAN];
        for i in 0..SPAN {
            w[i] = x[i + ORDER] * hann(i, SPAN);
        }
        let mut a = [0f32; ORDER + 1];
        predict(&w, &mut a);
        let mut r = [0f32; SPAN];
        for i in 0..SPAN {
            r[i] = (0..=ORDER).map(|k| a[k] * x[i + ORDER - k]).sum();
        }
        let t = SR / hz;
        let n = t.round() as usize;
        if 2 * n + 4 < SPAN {
            let mid = SPAN / 2;
            let k = (mid - n / 2..mid + n - n / 2).max_by(|&i, &j| r[i].abs().total_cmp(&r[j].abs())).unwrap();
            self.sign += (r[k].signum() - self.sign) * 0.1; // the cords close with a snap, always to the same side
            let s = self.sign.signum();
            let k = (mid - n / 2..mid + n - n / 2).max_by(|&i, &j| (r[i] * s).total_cmp(&(r[j] * s))).unwrap();
            // the highest point alone would jump about: take the place where it fits best on what all have in common
            let k = if self.seen < 1.0 {
                k
            } else {
                let fit =
                    |k: usize| {
                        (0..2 * MID)
                            .map(|i| {
                                if k + i >= MID && k + i - MID < SPAN {
                                    r[k + i - MID] * s * self.common[i]
                                } else {
                                    0.0
                                }
                            })
                            .sum::<f32>()
                    };
                (k.saturating_sub(n / 3)..k + n / 3).max_by(|&i, &j| fit(i).total_cmp(&fit(j))).unwrap_or(k)
            };
            if k >= n && k + n < SPAN {
                self.keep(t, (0..2 * n).map(|i| r[k - n + i] * s * hann(i, 2 * n)).collect());
            }
        }
        // the third resonance hardly depends on the vowel, only on the throat
        let gain = |f: f32| {
            let (mut re, mut im) = (0.0, 0.0);
            for (k, q) in a.iter().enumerate() {
                let (s, c) = (TAU * f / SR * k as f32).sin_cos();
                re += q * c;
                im += q * s;
            }
            -(re * re + im * im)
        };
        let g: Vec<f32> = (0..48).map(|i| gain(1900.0 + i as f32 * 40.0)).collect();
        let guess = 2600.0 * throat_of(self.usual).powf(0.6);
        if let Some(i) = (1..47).filter(|&i| g[i] > g[i - 1] && g[i] > g[i + 1]).min_by(|&i, &j| {
            (1900.0 + i as f32 * 40.0 - guess).abs().total_cmp(&(1900.0 + j as f32 * 40.0 - guess).abs())
        }) {
            self.seen += 1.0;
            let k = (1.0 / self.seen).max(0.004);
            self.throat += (((1900.0 + i as f32 * 40.0) / 2550.0 * 0.65 + throat_of(self.usual) * 0.35)
                .clamp(0.92, 1.35)
                - self.throat)
                * k;
        }
        self.colour(0, &{
            let mut c = [0f32; HOP];
            c.copy_from_slice(&self.past[PAST - HOP..]);
            c
        });
    }
    fn keep(&mut self, t: f32, mut w: Vec<f32>) {
        let even = |w: &mut [f32]| {
            let k = (t / w.iter().map(|x| x * x).sum::<f32>().max(1e-12)).sqrt();
            w.iter_mut().for_each(|x| *x *= k);
        };
        even(&mut w);
        // half of it is what all beats have in common: that is the tone, the rest is the life in it
        let k = if self.beat_n == 0 && self.beats.len() < BEATS { 0.5 } else { 0.08 };
        let (n, m) = (w.len() as i32 / 2, MID as i32);
        for i in -m..m {
            let x = if i >= -n && i < n { w[(i + n) as usize] } else { 0.0 };
            self.common[(i + m) as usize] += (x - self.common[(i + m) as usize]) * k;
        }
        for i in -n.min(m)..n.min(m) {
            let q = &mut w[(i + n) as usize];
            *q = *q * (1.0 - SAME)
                + self.common[(i + m) as usize] * SAME * hann((i + n) as usize, 2 * n as usize).powf(0.25);
        }
        even(&mut w);
        let b = Beat { t, w };
        if self.beats.len() < BEATS {
            self.beats.push(b)
        } else {
            self.beats[self.beat_n] = b
        }
        self.beat_n = (self.beat_n + 1) % BEATS;
    }
    fn colour(&mut self, who: usize, x: &[f32; HOP]) {
        let mut e = [1e-9f32; BANDS];
        for v in x {
            for (q, f) in e.iter_mut().zip(&mut self.ears[who]) {
                let y = f.run(*v);
                *q += y * y;
            }
        }
        for (m, e) in self.mean[who].iter_mut().zip(e) {
            *m = if *m == 0.0 { e } else { *m + (e - *m) * 0.006 };
        }
    }

    // ------------------------------------------------------------ speaking
    fn speak(&mut self, out: &mut [f32; HOP]) {
        // in deep voices a beat is as long as a hop, so the bare loudness of one hop would flutter
        let mut h = self.line[0];
        let raw = std::mem::replace(&mut self.before, h.level);
        h.level = (raw + 2.0 * h.level + self.line[1].level) * 0.25;
        let was = self.level;
        self.held = if h.on { h.level.max(self.held * 0.955) } else { self.held * 0.8 };
        if h.first {
            self.begin();
        }
        self.long += 0.01;
        if self.part == Part::Vowel {
            self.peak = self.peak.max(h.song);
            // the vowel dies away: close it. One that goes on and on gets company
            if self.syl.coda != Con::None && self.long > 0.09 && (h.song < self.peak - 4.0 || !h.on) {
                self.close();
            } else if h.on && self.long > HOLD {
                self.begin();
            } else if !h.on {
                self.hush();
            }
        } else if self.part == Part::Onset && !h.on && self.level < 0.002 {
            self.hush();
        }
        // pitch: the speaker's, bridged where they have none
        if h.pitch > 0.0 {
            self.hz = if self.hz == 0.0 { h.pitch } else { self.hz * (h.pitch / self.hz).powf(0.6) };
        } else if let Some((i, q)) = self.line.iter().enumerate().find(|q| q.1.pitch > 0.0) {
            self.hz = if self.hz == 0.0 { q.pitch } else { self.hz * (q.pitch / self.hz).powf(1.0 / (i + 1) as f32) };
        } else if self.hz == 0.0 {
            self.hz = if self.usual > 0.0 { self.usual } else { 120.0 };
        }
        let whisper = (1.0 - (self.voiced - 0.06) / 0.12).clamp(0.0, 1.0);
        self.level = if self.part == Part::Still { 0.0 } else { h.level.max(self.held * 0.5) };
        for (i, o) in out.iter_mut().enumerate() {
            if i % 32 == 0 {
                self.shape(32.0 / SR);
            }
            let l = was + (self.level - was) * (i + 1) as f32 / HOP as f32;
            let y = self.sample(whisper);
            *o = self.floor.run(y) * l;
        }
        if self.part == Part::Vowel && self.level > 0.3 * self.held {
            let mut c = *out;
            c.iter_mut().for_each(|x| *x += 1e-6);
            self.colour(1, &c);
            self.match_colour();
        }
        for o in out.iter_mut() {
            for f in &mut self.eq {
                *o = f.run(*o);
            }
            *o = soft(*o);
        }
    }
    /// Slowly gives the speech the balance of high and low that the voice has.
    fn match_colour(&mut self) {
        let sum = |m: &[f32; BANDS]| m.iter().sum::<f32>();
        let (a, b) = (sum(&self.mean[0]), sum(&self.mean[1]));
        if self.seen < 20.0 || a <= 0.0 || b <= 0.0 {
            return;
        }
        for i in 0..BANDS {
            let want = (10.0 * ((self.mean[0][i] / a) / (self.mean[1][i] / b) + 1e-6).log10()).clamp(-10.0, 10.0) * 0.8;
            self.eq_db[i] += (want - self.eq_db[i]) * 0.01;
            self.eq[i].shape(COLOUR[i], 1.0, self.eq_db[i], i == BANDS - 1);
        }
    }
    fn begin(&mut self) {
        self.syl = self.speech.next(&mut self.dice);
        let v = vowel(self.syl.v, self.throat);
        self.plan = sound(self.syl.on, self.syl.v, self.throat);
        self.plan.reverse();
        (self.part, self.left, self.long, self.peak) = (Part::Onset, 0.0, 0.0, -90.0);
        self.even_to = 1.0 / throat_gain(&v, self.throat);
        if self.even == 0.0 {
            self.even = self.even_to;
            self.now.f = self.plan.last().unwrap_or(&v).f;
        }
        self.step = if self.dice.roll() < 0.5 { 1 } else { -1 };
        // beats that were made at about this pitch need the least bending
        if self.beats.len() > 1 {
            let want = SR / self.hz.max(60.0);
            let n = self.beats.len();
            let mut best = 1e9;
            for _ in 0..6 {
                let i = self.dice.next() as usize % n;
                let d = (self.beats[i].t - want).abs();
                if d < best {
                    (best, self.beat_i) = (d, i);
                }
            }
        }
    }
    fn close(&mut self) {
        self.plan = sound(self.syl.coda, self.syl.v, self.throat);
        self.plan.reverse();
        self.syl.coda = Con::None;
        (self.part, self.left) = (Part::Coda, 0.0);
    }
    fn hush(&mut self) {
        self.goal = Mouth { tone: 0.0, breath: 0.0, hiss: 0.0, tau: 0.012, ..self.goal };
        self.plan.clear();
        (self.part, self.left) = (Part::Still, 9.0);
    }
    /// Moves the mouth on by dt.
    fn shape(&mut self, dt: f32) {
        self.left -= dt;
        while self.left <= 0.0 {
            if let Some(m) = self.plan.pop() {
                self.goal = m;
                self.left += m.secs;
            } else if self.part == Part::Onset {
                self.goal = vowel(self.syl.v, self.throat);
                self.part = Part::Vowel;
                self.left = 9.0;
            } else if self.part == Part::Coda {
                if self.line[0].on {
                    self.goal = Mouth { tone: 0.35, breath: 0.1, hiss: 0.0, ..self.goal };
                    self.part = Part::Vowel;
                    self.left = 9.0
                } else {
                    self.hush()
                }
            } else {
                self.left = 9.0;
            }
        }
        let (n, g) = (&mut self.now, &self.goal);
        let k = 1.0 - (-dt / g.tau).exp();
        let q = 1.0 - (-dt / g.tau.min(0.006)).exp();
        for i in 0..3 {
            n.f[i] += (g.f[i] - n.f[i]) * k;
        }
        for (a, b) in [
            (&mut n.tone, g.tone),
            (&mut n.breath, g.breath),
            (&mut n.hiss, g.hiss),
            (&mut n.beat, g.beat),
            (&mut n.wide, g.wide),
        ] {
            *a += (b - *a) * q;
        }
        if n.hiss < 0.02 {
            n.band = g.band
        } else {
            for i in 0..3 {
                n.band[i] += (g.band[i] - n.band[i]) * k
            }
        }
        n.rate = g.rate;
        for d in &mut self.drift {
            *d += (self.dice.noise() * 0.08 - *d) * 0.02; // no mouth holds quite still
        }
        self.even += (self.even_to - self.even) * k;
        for i in 0..3 {
            self.res[i].ring(n.f[i] * (1.0 + self.drift[i]), WIDTH[i] * n.wide * self.throat);
        }
        self.res[3].ring(3450.0 * self.throat, WIDTH[3]);
        self.res[4].ring(4550.0 * self.throat, WIDTH[4]);
        for i in 0..2 {
            let f = Biquad::band(n.band[0] * if i == 0 { 1.0 } else { n.band[2] }, n.band[1] * (1.0 + i as f32));
            (self.hiss[i].b, self.hiss[i].a) = (f.b, f.a);
        }
    }
    fn sample(&mut self, whisper: f32) -> f32 {
        self.due -= 1.0;
        self.turn += 1.0;
        if self.due <= 0.0 {
            let mut t = SR / self.hz.clamp(55.0, 500.0);
            // a held vowel is sung: it begins to sway, a third of a semitone to either side
            self.sway = (self.sway + 5.1 * t / SR) % 1.0;
            t *= 1.0 + 0.019 * ((self.long - 0.12) / 0.2).clamp(0.0, 1.0) * (TAU * self.sway).sin();
            self.due += t;
            self.turn = 0.0;
            if self.now.tone > 0.01 {
                let n = self.beats.len() as i32;
                let j = self.beat_i as i32 + self.step;
                if j < 0 || j >= n || self.dice.roll() < 0.02 {
                    self.step = -self.step
                } else {
                    self.beat_i = j as usize
                }
                let b = &self.beats[self.beat_i];
                let k = (t / b.t).sqrt();
                let fr = 1.0 + (self.due - t); // between two samples
                let m = self.out.len();
                let mut last = 0.0;
                for (i, w) in b.w.iter().enumerate() {
                    self.out[(self.at + i) % m] += (w * (1.0 - fr) + last * fr) * k;
                    last = *w;
                }
            }
        }
        let tone = std::mem::take(&mut self.out[self.at]);
        self.at = (self.at + 1) % self.out.len();
        let n = &self.now;
        let hiss = self.dice.noise();
        // breath is strongest while the cords stand open
        let open = 0.55 + 0.45 * (TAU * self.turn * self.hz / SR).cos();
        self.trill = (self.trill + n.rate / SR) % 1.0;
        self.grit += (hiss - self.grit) * 0.03;
        let dip = 1.0 - n.beat * (0.5 + 0.5 * (TAU * self.trill).cos() + self.grit * 1.2).clamp(0.0, 1.0);
        let voice = 1.0 - whisper;
        let src = (tone * n.tone * voice + hiss * (n.breath * (open * voice + whisper) + 0.8 * n.tone * whisper)) * dip;
        self.tilt = src + self.tilt * DULL; // back to the balance that `study` took away
        let mut y = self.tilt * self.even;
        for r in &mut self.res {
            y = r.run(y);
        }
        let z = 0.95 * hiss * n.hiss * dip * (1.0 - 0.45 * n.tone.min(1.0) * (1.0 - open));
        y + self.hiss[0].run(z) + self.hiss[1].run(z) * 0.5
    }
}
fn hann(i: usize, n: usize) -> f32 {
    0.5 - 0.5 * (TAU * (i as f32 + 0.5) / n as f32).cos()
}
/// Never beyond 1, and untouched below 0.6.
pub fn soft(x: f32) -> f32 {
    let a = x.abs();
    if a < 0.6 {
        x
    } else {
        (0.6 + 0.39 * ((a - 0.6) / 0.39).tanh()).copysign(x)
    }
}
/// High voices come from short throats.
fn throat_of(hz: f32) -> f32 {
    if hz <= 0.0 {
        1.0
    } else {
        (hz / 118.0).powf(0.27).clamp(0.94, 1.32)
    }
}
/// Loudness of the resonances for a mouth, so that u is not three times as loud as a.
fn throat_gain(m: &Mouth, throat: f32) -> f32 {
    let mut r = [Biquad::default(); 5];
    for i in 0..5 {
        r[i].ring([m.f[0], m.f[1], m.f[2], 3450.0 * throat, 4550.0 * throat][i], WIDTH[i]);
    }
    let (mut e, mut t) = (0.0, 0.0);
    for i in 0..600 {
        t = t * DULL + if i == 0 { 1.0 } else { 0.0 };
        let y = r.iter_mut().fold(t, |x, f| f.run(x));
        e += y * y;
    }
    e.sqrt()
}
fn vowel(v: usize, throat: f32) -> Mouth {
    Mouth {
        f: VOWELS[v].map(|f| f * throat),
        tone: 1.0,
        breath: 0.07,
        hiss: 0.0,
        band: [1200.0, 500.0, 2.2],
        beat: 0.0,
        rate: 25.0,
        wide: 1.0,
        secs: 9.0,
        tau: 0.03,
    }
}
/// The movements that make a consonant next to a vowel.
fn sound(c: Con, v: usize, throat: f32) -> Vec<Mouth> {
    let near = |f: [f32; 3], k: f32| {
        let q = VOWELS[v];
        [0, 1, 2].map(|i| (f[i] + (q[i] - f[i]) * k) * throat)
    }; // the vowel shines through
    let m = |f: [f32; 3], tone: f32, breath: f32, hiss: f32, band: [f32; 3], secs: f32| Mouth {
        f,
        tone,
        breath,
        hiss,
        band: [band[0] * throat, band[1], band[2]],
        beat: 0.0,
        rate: 25.0,
        wide: 1.5,
        secs,
        tau: 0.018,
    };
    const NO: [f32; 3] = [1200.0, 500.0, 2.0];
    // lips, teeth, palate, soft palate
    let (lip, tooth, palate, back) = (
        near([260.0, 800.0, 2200.0], 0.45),
        near([280.0, 1700.0, 2600.0], 0.25),
        near([280.0, 1850.0, 2500.0], 0.3),
        near([300.0, 1500.0, 2150.0], 0.55),
    );
    let shut = |f: [f32; 3], hum: f32, secs: f32| Mouth { tau: 0.012, wide: 2.0, ..m(f, hum, 0.0, 0.0, NO, secs) };
    match c {
        Con::None => vec![Mouth { tau: 0.03, ..m(near([420.0, 1200.0, 2450.0], 0.9), 0.55, 0.12, 0.0, NO, 0.02) }], // no catch in the throat, one flows into the next
        Con::B => vec![shut(lip, 0.2, 0.034), m(lip, 0.6, 0.06, 0.08, [700.0, 900.0, 2.5], 0.008)],
        Con::D => vec![shut(tooth, 0.2, 0.03), m(tooth, 0.6, 0.06, 0.12, [3700.0, 1800.0, 1.4], 0.008)],
        Con::T => vec![shut(tooth, 0.0, 0.034), m(tooth, 0.1, 0.12, 0.34, [4000.0, 2200.0, 1.4], 0.010)],
        Con::K => vec![
            shut(back, 0.0, 0.034),
            m(back, 0.05, 0.22, 0.32, [1900.0, 700.0, 2.1], 0.012),
            m(back, 0.3, 0.25, 0.05, [1900.0, 900.0, 2.1], 0.014),
        ],
        Con::Dh => vec![m(tooth, 0.6, 0.06, 0.07, [3600.0, 2600.0, 1.6], 0.05)],
        Con::F => vec![m(lip, 0.0, 0.12, 0.2, [3400.0, 3400.0, 1.7], 0.07)],
        Con::V => vec![m(lip, 0.6, 0.05, 0.05, [3000.0, 3000.0, 1.7], 0.05)],
        Con::S => vec![m(tooth, 0.0, 0.04, 0.3, [5300.0, 2400.0, 1.25], 0.08)],
        Con::Sh => vec![m(palate, 0.0, 0.08, 0.3, [2800.0, 1300.0, 1.75], 0.085)],
        Con::H => vec![Mouth {
            wide: 2.0,
            ..m(near([700.0, 1250.0, 2450.0], 0.85), 0.12, 0.7, 0.03, [1500.0, 1200.0, 2.0], 0.055)
        }],
        Con::L => vec![Mouth { tau: 0.022, ..m(near([350.0, 1300.0, 2750.0], 0.3), 0.72, 0.03, 0.0, NO, 0.062) }],
        Con::Y => vec![Mouth { tau: 0.03, ..m(near([285.0, 2180.0, 2950.0], 0.12), 0.75, 0.04, 0.0, NO, 0.055) }],
        Con::M => {
            vec![Mouth { wide: 2.2, ..m([255.0 * throat, 1050.0 * throat, 2250.0 * throat], 0.6, 0.0, 0.0, NO, 0.065) }]
        }
        Con::N => {
            vec![Mouth { wide: 2.2, ..m([265.0 * throat, 1500.0 * throat, 2500.0 * throat], 0.6, 0.0, 0.0, NO, 0.06) }]
        }
        Con::R => vec![
            m(near([430.0, 1450.0, 2150.0], 0.5), 0.85, 0.05, 0.0, NO, 0.024),
            Mouth { tau: 0.007, ..m(near([380.0, 1550.0, 2300.0], 0.4), 0.22, 0.03, 0.0, NO, 0.017) },
        ], // one tap of the tongue
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn every_word_can_be_spoken() {
        for w in WORDS {
            for s in w.split('-') {
                let q = syllable(s);
                assert!(q.on != Con::None || "aeiou".contains(&s[..1]), "{w}");
                for c in [q.on, q.coda] {
                    let t: f32 = sound(c, q.v, 1.0).iter().map(|m| m.secs).sum();
                    assert!((0.01..0.12).contains(&t), "{w}: {t} s");
                }
            }
        }
    }
    /// The melody is the speaker's, at any height, and it falls silent with them.
    #[test]
    fn it_sings_the_speakers_melody() {
        for deep in [95.0f32, 130.0, 210.0, 280.0] {
            let mut t = Tongue::new(9);
            let (mut ph, mut off, mut n) = (0.0f32, 0.0, 0);
            let glide = |s: f32| deep * (1.0 + 0.2 * (TAU * 0.5 * s).sin());
            let mut said = 0.0;
            for h in 0..500 {
                let mut x = [0f32; HOP];
                let on = h < 400;
                for (i, v) in x.iter_mut().enumerate() {
                    let s = (h * HOP + i) as f32 / SR;
                    ph += glide(s) / SR;
                    *v = if on {
                        (1..12).map(|k| (TAU * ph * k as f32).sin() / k as f32).sum::<f32>()
                            * 0.15
                            * (0.55 - 0.45 * (TAU * 4.0 * s).cos())
                    } else {
                        0.0
                    };
                }
                let mut y = [0f32; HOP];
                t.run(&x, on, &mut y);
                assert!(y.iter().all(|v| v.abs() <= 1.0));
                if (60..400).contains(&h) {
                    off += (t.hz() / glide((h - LAG) as f32 * 0.01)).log2().abs();
                    n += 1;
                    said += y.iter().map(|v| v * v).sum::<f32>();
                }
                assert!(h < 440 || y.iter().all(|v| v.abs() < 0.002), "silent again");
            }
            assert!(off / (n as f32) < 0.03, "{deep} Hz: {} octaves off", off / n as f32);
            assert!((said / (n * HOP) as f32).sqrt() > 0.03);
        }
    }
}
