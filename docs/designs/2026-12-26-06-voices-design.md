# 6. Voices, and the Confusion of Tongues

**Goal.** You hear friends where they are. And whoever overworks the Tower of Babel hears what happened in Genesis 11.

**Approaches.** Leave it to Discord (no place, no Babel), Steam voice (the game is not bound to Steam), **own voice over the game's own connection, with Opus** (chosen). Risk: sound drivers. So it is built in two steps, and the first, coder and jitter buffer without a microphone, must stand alone.

## Design

**Speak.** Hold Y. Options: *Voice* Off, Hold to speak (default), Always; *Voice volume*; *Microphone* from the list. The microphone is opened the first time somebody speaks and closed when Voice is Off. Nothing is ever recorded or written. A small mark over the head and beside the name shows who speaks. Any player can be silenced for yourself in the pause menu's list.

**Way.** 48 kHz mono, frames of 20 ms, Opus at 24 kbit/s, forward error correction on, silence not sent. Two frames per packet, own unreliable channel. The host passes them on only to those who can hear: within 60 m, or all if they are in the same vehicle. Never more than 7 speakers to one listener. The host learns nothing but passes bytes.

**Coder** in Rust, `native/src/voice.rs`: `NativeVoice` with encode, decode, a jitter buffer that aims at 60 ms and grows to 200, and concealment of gaps. A pure Rust crate or one that builds on all three systems in CI without extra tools. Its licence goes into `docs/ASSETS.md`.

**Place.** One 3D player per speaker at the head. Full to 6 m, gone at 60. Indoors (`fac.indoors`) with an echo, in vehicles and a serpent's belly muffled, both by where the *listener and speaker* are: different rooms are muffled too. Carried friends are loud.

**The confusion.** The Tower of Babel is overworked when the crew's towers sell more than the market takes: over 30 s the price paid is under 35 % of the full price for goods worth at least 2000 talents at full price. Then, at most once in 20 minutes: "*And their speech was confounded, that they understood not one another.*" For 60 s every voice is cut into syllables of 80 to 160 ms, shuffled within a second and shifted by up to three half tones, differently for each listener. Written chat has its words turned into others from a list of old sounding nonsense, the same length. Names and warnings by the game stay readable. It ends with a clear bell. No prank: it hits all.

## macOS and rights
Export presets need the microphone text. If access is refused, say so once in the option, and leave the game alone.

## Tests
Encode and decode of a tone and of recorded speech made by the synthesizer: correlation above 0.8. Jitter buffer against loss 10 %, swaps, 200 ms holes, duplicates, garbage bytes and empty packets: never a crash, never more than 200 ms behind. Relay only within 60 m, silenced and Off get nothing, rate limited to 60 packets a second each. Trigger of the confusion and its rest. `tests/net.sh` with two speaking bots on a made-up microphone stays within its traffic limit. What cannot be tested here is a real microphone: say so in the report.
