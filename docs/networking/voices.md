# Voices

| Where | What |
|---|---|
| `native/src/voice.rs` | microphone to packets, packets to the ear, the wind, the hall |
| `native/src/tongue.rs` | the tongue of angels |
| `native/src/mic.rs` | the microphone of a Mac. On other systems Godot opens it |
| `scripts/client/voice.gd` | when the microphone is open, what is played where |
| `scripts/talk.gd`, `scripts/net.gd` | what the host lets through |

**The microphone** opens with the first press of the key and closes 20 s after the last word, so that not every sentence waits for it. It never opens while voices are off or nobody in the crew listens. While it is open and the key is up, the sound is thrown away in the same frame. Nothing is written down anywhere, on any machine. *Hear yourself* in the settings opens it too, and then nothing is sent.

**A packet** is 40 ms of Opus at 16 kHz behind 3 bytes: flags with the number of the sentence, and the place in it. It carries a rough copy of the one before, which fills the gap when that is lost. Pauses are not sent. The listener waits 60 ms before the first sound, up to 240 ms on an uneven line, and goes back when it calms down. What comes too late is dropped, what is missing is carried over with the last tone, never waited for.

**The host** never opens a packet. It checks size (160 bytes at most) and kind, puts the sender's number on it itself, and passes it to those who listen. Everyone has a budget of 32 packets a second and 16 at once, everything above is dropped, and no more than 4 speak at the same time. So one player can cost another at most 55 kbit/s, whatever they send. The decoder of a listener is fed only what passes the same check, and has been tried with 400,000 broken packets.

| Crew of 8 | From the host | To the host | To a player | From a player |
|---|---|---|---|---|
| one speaks | 200 kbit/s | 28 | 28 | 28 |
| four speak, the most there can be | 790 kbit/s | 110 | 110 | 28 |

With all headers. 100 bytes of the 140 in a packet are voice. Measured by `tests/voice.sh`. Voice costs a speaker 1 to 3 % of one core, and a listener 0.2 to 0.5 % per voice.

**Near and far.** Up to 9 m a voice comes from the body of the speaker at full strength, at 42 m it is gone. From 19 m on the wind carries it: thin and airy, a breath of wind around the words, a soft echo behind them, the same everywhere. A cabin between two people halves the voice and brings the wind closer, and so does the hide of a serpent that swallowed one of them. In the same vehicle or the same belly there is neither.

**Who speaks shines.** Halo and eyes brighten with the voice (`Figures.shine`), and under the needle a small golden flame stands beside each name.

## The tongue of angels

"Though I speak with the tongues of men and of angels." *Tongue of angels* turns a voice into a sung language of our own. **It happens on the machine of the speaker, before anything is packed.** The words never leave it, so no listener, host or changed client can get them back. That is also why nobody can choose to hear them plain.

No speech is recognised. Every 10 ms the voice gives its pitch, loudness and breath, and where a syllable begins. Each of those becomes a syllable of a word drawn by lot. It is spoken with the speaker's own vocal cords, taken from their sound, through a throat of their length. So tune, rhythm, pauses and voice stay, only the words change. A held vowel begins to sway, as in singing. It adds 60 ms.

The listener adds the hall, so it costs nothing on the line: the voice doubled a little beside itself, its octave above, and an echo of about a second. See `Hall` in `voice.rs`.

Light and flowing: l, m, n, y, v and one soft tap for r. No g, q, z or anything from the back of the throat. A syllable is mostly a consonant and one of five open vowels, and words glide into each other. The words are invented. Keep them clear of real languages and of other people's books.

| Small words | e *and*, la *of*, o *the*, vi *you hear*, an *in*, mu *not*, sha *towards* |
|---|---|
| Garden | a-mi-ye *garden*, lo-rin *tree*, ve-la *water*, su-ri *light*, fe-nu *leaf*, ho-lu *wind*, ni-ma *flower*, shu-lo *river*, me-ri-vo *manna*, o-ne-sil *serpent*, yu-ne *night*, li-fa *dew*, dho-ra *earth* |
| People | ta-mi *friend*, ne-so *stranger*, o-ra-vi *elder*, li-nu *child*, va-rosh *enemy*, se-li-ne *blade*, ma-ye *home*, i-lo *eye*, ha-ni *hand*, lu-dhe *heart*, nor *strong*, mil *quiet*, re-no *asleep* |
| Work | bo-lu-me *mill*, fa-ri-yo *promise*, a-lu-ve *song*, sho-re-na *journey*, du-mi-ra *danger*, yo-la-me *bell*, ke-lu *burden*, hu-ri *go*, me-lo *wait*, no-va *sow* |
| Rest | la-ru *great*, ti-ni *small*, be-ro *old*, o-ri *gold*, u-ne *one*, a-ma-li *many*, so-fe *under*, ri-ve *listen*, yal *yes* |
