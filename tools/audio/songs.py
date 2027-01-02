"""Two songs with words, both from the Aramaic of the book of Daniel (Westminster Leningrad Codex, public domain; the words are not changed).
PIANO=folder KOKORO=folder python tools/audio/songs.py [blessed throne]   writes assets/audio/music_*.ogg
blessed: Daniel 2:20-22, one woman, later a few beside her, for the night. throne: Daniel 7:9-10, one man, then all of them, for a great rank.
The meaning and the letters are in docs/wiki/songs.md. A line is eight ticks of the clock, sixteen halves; see sing.parse for how it is written."""
import os, sys, subprocess
import numpy as np
from scipy.signal import resample_poly
from keys import *
import sing as S
OUT = os.path.dirname(os.path.abspath(__file__))+'/../../assets/audio/'; LEVEL = {'blessed': .33, 'throne': .60}
# ---- the words. A woman's range, from the A under middle C to the F sharp above it
BLESSED = [
    "le:B3.1 he:D4.1 ^ve_:F#4.3 ^shmeh_:E4.3 di_:D4.1 'e:C#4.1 la:D4.1 ^ha_:B3.5",                                                             # lehevé shméh di elahá
    "me:B3.1 va:D4.1 ^rakh_:E4.4 min_:D4.1 'al:C#4.1 ^ma_:C#4.2 ve:B3.1 'ad_:C#4.1 'al:B3.1 ^ma_:A3.3",                                        # mevarákh min almá ve'ad almá
    "di_:B3.1 khokh:B3.1 me:D4.1 ^ta_:D4.3 'u:C#4.1 ge:D4.1 vur:E4.1 ^ta_:F#4.3 di_:E4.1 ^leh_:E4.1 ^hi_:D4.2",                                # di khokhmetá ugevurtá di léh hí
    "ve:B3.1 ^hu_:D4.1 me:D4.1 hash:D4.1 ^ne_:C#4.2 'i:B3.1 da:C#4.1 nay:C#4.1 ^ya_:E4.2 ve:D4.1 zim:C#4.1 nay:D4.1 ^ya_:C#4.2",               # vehú mehashné idanayyá vezimnayyá
    "me:B3.1 ha':D4.1 ^de_:D4.2 mal:C#4.1 ^khin_:B3.3 'u:D4.1 me:E4.1 ha:E4.1 ^kem_:F#4.1 mal:E4.1 ^khin_:D4.3",                               # meha'dé malkhín umehakém malkhín
    "ya:B3.1 ^hev_:E4.2 khokh:E4.1 me:D4.1 ^ta_:E4.3 le:D4.1 kha:E4.1 ki:D4.1 ^min_:B3.5",                                                     # yahév khokhmetá lekhakimín
    "'u:A3.1 man:C#4.1 de:E4.1 ^'a_:E4.3 le:D4.1 yad:C#4.1 ^'e_:D4.2 vi:C#4.1 ^na_:B3.5",                                                      # umande'á leyad'é viná
    "^hu_:D4.1 ga:C#4.1 ^le_:D4.2 'a:B3.1 mi:A3.1 ka:B3.1 ^ta_:B3.2 'um:B3.1 sat:D4.1 te:E4.1 ra:D4.1 ^ta_:E4.3",                              # hú galé amikatá umsatteratá
    "ya:C#4.1 ^da_:F#4.3 ^ma_:E4.2 va:C#4.1 kha:D4.1 sho:C#4.1 ^kha_:B3.7",                                                                    # yadá má vakhashokhá
    "'un:B3.1 ho:D4.1 ^ra_:F#4.2+E4.2 'i:D4.1 ^meh_:F#4.3 she:E4.1 ^re_:D4.5"]                                                                 # unhorá imméh sheré
HIGHER = {0: "le:D4.1 he:F#4.1 ^ve_:A4.3 ^shmeh_:G4.3 di_:F#4.1 'e:E4.1 la:F#4.1 ^ha_:D4.5",                                                # a third over the tune, for those beside her
          1: "me:D4.1 va:F#4.1 ^rakh_:G4.4 min_:F#4.1 'al:E4.1 ^ma_:E4.2 ve:D4.1 'ad_:E4.1 'al:D4.1 ^ma_:D4.3",
          9: "'un:D4.1 ho:F#4.1 ^ra_:B4.2+A4.2 'i:F#4.1 ^meh_:A4.3 she:G4.1 ^re_:F#4.5"}
THRONE = [
    "kha:A2.1 ^ze_:D3.1 ha:D3.1 ^vet_:F3.2 'ad_:E3.1 di_:D3.1 khor:D3.1 sa:D3.1 ^van_:G3.3 re:F3.1 ^miv_:D3.3",                                # khazé havét ad di khorsaván remív
    "ve:D3.1 'a:F3.1 ^tik_:F3.3 yo:G3.1 ^min_:A3.4 ye:G3.1 ^tiv_:A3.5",                                                                        # ve'atík yomín yetív
    "le:D3.1 vu:F3.1 ^sheh_:A3.3 kit:G3.1 ^lag_:A3.3 khiv:G3.1 ^var_:G3.6",                                                                    # levushéh kitlág khivvár
    "'us:F3.1 ^'ar_:F3.2 re:G3.1 ^sheh_:F3.3 ka:E3.1 'a:E3.1 ^mar_:G3.2 ne:F3.1 ^ke_:E3.4",                                                    # us'ár reshéh ka'amár neké
    "kor:A3.1 se:A3.1 ^yeh_:D4.3 she:C4.1 vi:Bb3.1 ^vin_:Bb3.3 di_:C4.1 ^nur_:D4.5",                                                           # korseyéh shevivín di núr
    "gal:C4.1 gi:C4.1 ^lo:C4.3 hi_:A3.1 ^nur_:C4.3 da:D4.1 ^lik_:C4.6",                                                                        # galgillóhi núr dalík
    "ne:Bb3.1 ^har_:D4.2 di_:C4.1 ^nur_:Bb3.2 na:A3.1 ^ged_:Bb3.2 ve:A3.1 na:G3.1 ^fek_:A3.5",                                                 # nehár di núr nagéd venafék
    "min_:D3.1 ko:F3.1 da:G3.1 ^mo:Bb3.5+A3.3 hi_:A3.5",                                                                                       # min kodamóhi
    "^'e:F#3.2 lef_:A3.1 'al:A3.1 ^fin_:D4.3 ye:C#4.1 sha:B3.1 me:A3.1 shu:F#3.1 ^neh_:G3.5",                                                  # élef alfín yeshameshunnéh
    "ve:E3.1 ri:E3.1 ^bo_:G3.2 riv:A3.1 ^van_:G3.2 ko:F#3.1 da:E3.1 ^mo:A3.2 hi_:G3.1 ye:F#3.1 ku:E3.1 ^mun_:E3.2",                            # veribbó rivván kodamóhi yekumún
    "di:D3.1 ^na_:G3.2 ye:G3.1 ^tiv_:B3.3 ve:A3.1 sif:A3.1 ^rin_:D4.2 pe:C#4.1 ^ti:A3.3 khu_:F#3.1"]                                          # diná yetív vesifrín petíkhu
UPPER = {8: "^'e:A3.2 lef_:D4.1 'al:D4.1 ^fin_:F#4.3 ye:E4.1 sha:D4.1 me:D4.1 shu:A3.1 ^neh_:B3.5",                                          # the second voice where all of them sing
         9: "ve:G3.1 ri:G3.1 ^bo_:B3.2 riv:D4.1 ^van_:B3.2 ko:A3.1 da:G3.1 ^mo:C#4.2 hi_:B3.1 ye:A3.1 ku:G3.1 ^mun_:A3.2",
         10: "di:G3.1 ^na_:B3.2 ye:B3.1 ^tiv_:D4.3 ve:C#4.1 sif:D4.1 ^rin_:F#4.2 pe:E4.1 ^ti:D4.3 khu_:A3.1"}
# ---- who sings. Each is a mixture, so none of them is anybody
WOMAN = {'if_sara': .8, 'pf_dora': .2}; MAN = {'em_alex': .7, 'im_nicola': .3}
WOMEN = [{'if_sara': .6, 'ef_dora': .4}, {'if_sara': .55, 'af_heart': .45}, {'if_sara': .7, 'pf_dora': .3}, {'if_sara': .6, 'bf_emma': .4}, {'if_sara': .55, 'ff_siwis': .45}]
MEN = [{'im_nicola': .8, 'pm_alex': .2}, {'em_alex': .7, 'im_nicola': .3}, {'im_nicola': .6, 'bm_george': .4}, {'im_nicola': .6, 'am_michael': .4}, {'em_alex': .5, 'am_fenrir': .5}]
class Song(Score):
    """The score with singers in it. Theirs is a track of its own, so that the instruments can make room."""
    def __init__(s, d, seed): super().__init__(d, seed); s.who = np.zeros(s.N+SR*12)
    def voice(s, t, line, mix, g=1.0, send=.34, pan=0.0, seed=1, deep=32, move=0, throat=1.0, low=110, twin=0.0):
        top = 61.0 if any('m_' in k for k in mix) else 66.3   # what the voices reach by themselves
        y = resample_poly(S.sing(line, mix, seed=seed, deep=deep, move=move, top=top, throat=throat), 2, 1); y = flt(y, low, 'high'); body = flt(y, [250, 520], 'band', 1); y = y-body*.25+flt(y, 6500, 'high', 1)*.25
        e = np.sqrt(flt(y**2, 6, o=1).clip(1e-9)); y = y*(np.clip(.085/np.maximum(e, .02), .5, 1.8)**.55)   # an even hand on the level, so that soft vowels stay in front
        for k, (at, side) in enumerate([(t, pan)]+([(t+abs(twin)*2, -pan)] if twin else [])):   # a neighbour: the same breath a little later, a little off, from the other side
            v = y if k == 0 else np.interp(np.arange(0, len(y)-1, 1+twin), np.arange(len(y)), y); a = int((at-.6)*SR); v = v[max(0, -a):]; a = max(0, a); s.who[a:a+len(v)] += np.abs(v)*g; s.put(v, a/SR, g*(.8 if twin else 1), send, side)
    def crowd(s, t, line, who, g=.5, n=8, move=0, spread=.75, low=110, seed=0):
        """n singers: several people, none on the same instant, height or throat."""
        for i in range(n):
            q = seed*100+i; R = np.random.default_rng(q+5); s.voice(t+R.normal(.012, .018), line, who[i % len(who)], g/np.sqrt(n), .62, (i/(n-1)*2-1)*spread, q+11, 24+R.integers(0, 14), move+round(float(R.normal(0, .07)), 3), round(float(R.uniform(.94, 1.07)), 3), low, float(R.choice((-1, 1))*R.uniform(.003, .006)))
    def frame(s, t, g=.25):   # a frame drum: skin, then the room
        x = T(1.1); f = 74*(1+.5*np.exp(-x*38)); s.put((np.sin(pi2*np.cumsum(f)/SR)*np.exp(-x*5.5)+flt(s.R.standard_normal(len(x)), [180, 900], 'band')*np.exp(-x*34)*.5)*np.clip(x/.002, 0, 1), t, g, .45)
def mixed(s, inst, loop, wet=.5):
    """`inst` holds the instruments alone. They go down by up to 4 dB under a voice."""
    e = flt(np.minimum(s.who, .4), 1.5, o=1).clip(0); k = 1-.37*np.clip(e/.05, 0, 1); s.dry += inst.dry*k[:, None]; s.wet += inst.wet*k[:, None]; return s.done(wet=wet, tail=4.6, loop=loop)
def blessed():
    d = 144; s = Song(d, 41); p = Score(d, 42); p.clock(0, d, .15); p.wind(0, d, .022)
    Bm, G, Em, Fm, D, A = ('B1','F#2','D3'), ('G1','D2','B2'), ('E2','B2','G3'), ('F#2','C#3','A3'), ('D2','A2','F#3'), ('A1','E2','C#3')
    C = [(Bm,G), (Em,Fm), (G,D), (Bm,A), (G,D), (Em,G), (A,Bm), (G,Em), (Fm,Bm), (G,D)]; at = [16, 24, 32, 48, 56, 64, 72, 88, 96, 104]
    under = lambda t, c, v=.17: p.broken(t, (c[0], c[1], c[2], c[1]), 1.0, 4, v)
    def pair(t, c, v=.17): under(t, c[0], v); under(t+4, c[1], v)
    pair(0, (Bm, G)); pair(8, (Em, Fm)); p.line(4, [('F#5',2),('D5',2),('B4',4)], .22, .5, .8); p.line(8, [('E5',3),('D5',1),('C#5',4)], .20, .5, .8, box=.012)
    for i, (t, c) in enumerate(zip(at, C)):
        pair(t, c, .15); s.voice(t, BLESSED[i], WOMAN, 1.0, .36, 0, 3+i)
        if i > 2: p.strings(t, 9.5, (c[0][1], c[0][2]), .018+.003*(i > 6), 2.5, 3, 900)
    for t in (40, 80): pair(t, (Bm, G) if t == 40 else (Em, Fm)); p.line(t, [('F#5',2),('A5',2),('D6',3),('C#6',1),('B5',2),('A5',1),('F#5',1),('E5',4)], .20, .5, .8, box=.014)
    for i in (7, 8, 9): s.crowd(at[i], HIGHER.get(i, BLESSED[i]), WOMEN, .30 if i in HIGHER else .22, 4, seed=i); p.choir(at[i], 8.5, [C[i][0][2]], .010, 2, 3)
    s.crowd(104, BLESSED[9], MEN, .30, 4, -12, seed=20, low=80)
    for j, t in enumerate((112, 120)):   # once more, and now she is not alone
        c = [(Bm, G), (Em, D)][j]; pair(t, c, .18); p.strings(t, 9.5, (c[0][1], c[0][2]), .024, 2.5, 3, 1000); s.voice(t, BLESSED[j], WOMAN, .95, .36, 0, 30+j); s.crowd(t, HIGHER[j], WOMEN, .32, 5, seed=30+j); s.crowd(t, BLESSED[j], MEN, .34, 5, -12, seed=40+j, low=80)
    pair(128, (G, D), .15); p.line(128, [('D5',2),('B4',2),('A4',4)], .2, .5, .8, box=.012); under(136, Bm, .13); under(140, Fm, .11)
    return mixed(s, p, True)
def throne():
    d = 142; s = Song(d, 51); p = Song(d, 52)
    Dm, Gm, Bb, F, C, A, D, G, Em = ('D2','A2','F3'), ('G1','D2','Bb2'), ('Bb1','F2','D3'), ('F1','C2','A2'), ('C2','G2','E3'), ('A1','E2','C#3'), ('D2','A2','F#3'), ('G1','D2','B2'), ('E2','B2','G3')
    H = [(Dm,Gm), (Bb,F), (Dm,C), (Bb,A), (Dm,Bb), (F,C), (Gm,Dm), (Bb,A), (D,G), (Em,A), (G,D)]; at = [8, 16, 24, 32, 48, 56, 64, 72, 80, 88, 112]
    def bed(t, c, big, step=1.0):
        for k in (0, 1): n = c[k]; p.chord(t+4*k, (n[0], n[1]), .30+.34*big, 4.4, .02); p.strings(t+4*k-.3, 5.2, n if big < .5 else n+(midi(n[1])+12, midi(n[2])+12), .026+.040*big, .8, 1.4, 900+1500*big)
        for k in range(8): (p.frame(t+k, (.10+.24*big)*(1 if k % 4 == 0 else .55)), k % 2 and big > .6 and p.frame(t+k+.5, .10*big))
    def run(t, c, v): [p.key(t+i*.25, (lambda n: midi(n)+12*(1+(i % 8 > 3)))(c[i//16][(0, 1, 2, 1)[i % 4]]), v*(1.15 if i % 8 == 0 else .85), .8, .8) for i in range(32)]   # the wheels turning
    p.wind(0, d, .02); p.strings(0, 9, ('D2','A2'), .05, 4, 2, 800); [p.frame(t, .16) for t in (0, 3, 4, 7)]; p.choir(3, 6, ('D3','A3'), .03, 2, 2)
    big = [.05, .12, .22, .30, .50, .62, .70, .80, 1.0, 1.0, .25]
    for i, t in enumerate(at): bed(t, H[i], big[i])
    for i in range(4): s.voice(at[i], THRONE[i], MAN, 1.0, .40, 0, 60+i, low=80)
    for i in (2, 3): s.crowd(at[i], THRONE[i], MEN, .30, 4, seed=62+i, low=80)
    bed(40, (Dm, A), .45); run(40, (Dm, A), .24); p.strings(40, 8.4, ('D4','A4'), .035, 5, .6, 2200)
    for i in range(4, 8):
        run(at[i], H[i], .20+.05*(i-4)); s.voice(at[i], THRONE[i], MAN, .85, .42, 0, 60+i, low=80); s.crowd(at[i], THRONE[i], MEN, .55+.05*(i-4), 5, seed=60+i, low=80)
        if i > 4: s.crowd(at[i], THRONE[i], WOMEN, .30+.08*(i-5), 4, 12, seed=80+i)
    def all_(t, i, seed, g=1.0): s.crowd(t, THRONE[i], MEN, .78*g, 6, seed=seed, low=80); s.crowd(t, THRONE[i], WOMEN, .62*g, 4, 12, seed=seed+1); s.crowd(t, UPPER[i], WOMEN, .42*g, 4, seed=seed+2); s.voice(t, THRONE[i], MAN, .55*g, .45, 0, seed, low=80)
    for r, t0 in enumerate((80, 96)):
        for j in (0, 1): i = 8+j; t = t0+8*j; r and bed(t, H[i], 1.0); run(t, H[i], .34); p.boom(t, .34); p.bell(t, 'D4' if j == 0 else 'A3', .05, 7); all_(t, i, 100+5*j, 1+.08*r)
    s.voice(112, THRONE[10], MAN, 1.0, .46, 0, 90, low=80); p.choir(112, 8.6, ('D3','G3','B3'), .035, 1.5, 2)   # the judgment was set: it grows quiet
    bed(120, H[10], .9); run(120, H[10], .30); p.boom(120, .36); all_(120, 10, 150, 1.0)
    p.boom(128, .3); p.chord(128, ('D1','A1','D2','A2','F#3','A3','D4'), .5, 11, .03); p.strings(127.7, 10, ('D2','A2','D3','F#3','A3','D4','F#4'), .055, 1.2, 7, 2200); p.choir(127.8, 9, ('D3','A3','D4','F#4'), .05, 1, 6, 'ah'); [p.bell(128+q, n, .035, 8) for q, n in ((0, 'D4'), (2, 'A4'), (4, 'D5'))]; p.line(132, HOME, .28, .5, .8, box=.012)
    x = mixed(s, p, False, .6); k = np.arange(len(x))/SR; return x*np.clip((d-k)/3.0, 0, 1)[:, None]
if __name__ == '__main__':
    for n in sys.argv[1:] or ('blessed', 'throne'):
        x = globals()[n](); x = np.tanh(x/np.percentile(np.abs(x), 99.95)*LEVEL[n]*1.05)*.98; subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', OUT+f'music_{n}.ogg'], input=x.astype('<f4').tobytes(), check=True)
        print(n, f'{len(x)/SR:.0f}s rms {20*np.log10(np.sqrt((x**2).mean())):.1f} dB, first to last {np.abs(x[0]-x[-1]).max():.4f}')
