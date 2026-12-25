"""The game's music: PIANO=folder python tools/audio/music.py [title calm night work battle]. Soft piano over a clock that beats once a
second, every track a loop of assets/audio/music_*.ogg. The instruments and the tune are in keys.py."""
import subprocess, sys
from keys import *
OUT = os.path.dirname(os.path.abspath(__file__))+'/../../assets/audio/'
def verse(s, t, tune, under, vel=.42, low=.20, shift=0, box=0, end=None, step=.5, g=1.0, thin=False):
    for i, (a, b) in enumerate(zip(tune, under)): s.broken(t+i*4*step, [n and midi(n)+shift for n in (b if not thin else (b[0], None, b[2], None))], step, 4, low, g=g); s.line(t+i*4*step, end if end and i == 7 else a, vel, step, g, shift, box)
def title():
    s = Score(116, 1); s.clock(0, 116, .20); s.wind(0, 116, .012)
    for i, n in enumerate((None,'A5',None,'F#5',None,'A5',None,'E5','D5',None,'F#5',None,'E5',None,None,None)): n and s.key(i, n, .24, 3)   # it answers the clock
    s.chord(8, ('D3','A3'), .14, 4); s.chord(12, ('A2','E3'), .14, 4); pass
    verse(s, 16, TUNE, UNDER, .36, .13, thin=True); verse(s, 32, TUNE, UNDER, .40, .15, end=HOME); verse(s, 48, ANSWER, BELOW, .42, .16); verse(s, 64, TUNE, UNDER, .44, .17)
    s.choir(46, 20, ['D4','A4'], .012, 5, 6); s.strings(63, 20, ['D3','A3','F#4'], .013, 5, 6, 900); verse(s, 80, ANSWER, BELOW, .34, .13, thin=True)
    for i, (c, n) in enumerate(((('G2','D3','B3'),'F#5'), (('A2','E3','C#4'),'E5'), (('B2','F#3','D4'),'D5'), (('G2','D3','G3'),'B4'), (('D3','A3','D4'),'A4'))): s.chord(96+i*3.0, c, .15, 4.5); s.key(96.5+i*3.0, n, .25, 4)
    return s
def calm():
    s = Score(144, 2); s.wind(0, 144, .016)
    for a, b in ((16, 48), (88, 124)): [s.tick(a+i, i % 2 == 1, .12*np.sin(np.pi*(i+.5)/(b-a))**.5, (-.2, .2)[i % 2]) for i in range(b-a)]   # now and then one hears it
    H = [('D3','A3','E4','F#4'), ('G2','D3','A3','B3'), ('B2','F#3','C#4','D4'), ('G2','D3','F#3','B3'), ('E3','B3','F#4','G4'), ('A2','E3','B3','C#4')]; W = ['A5','F#5','E5','D5','B4','F#5','A4','E5','C#5','D6','B5','A5']
    for i in range(18):
        t = i*8.0; c = H[i % 6]; s.chord(t, c[:3], .17, 7.5, .09); s.key(t+1.5, c[3], .16, 6)
        if i % 3 == 2: s.line(t+2, TUNE[(i//3*2) % 8]+TUNE[(i//3*2+1) % 8], .30, .75)
        else: s.key(t+2.5, W[i*5 % 12], .28, 6); s.key(t+4.0, W[(i*5+1) % 12], .24, 6); i % 2 and s.key(t+5.5, W[(i*7+3) % 12], .20, 5)
    s.choir(60, 22, ['D4','F#4'], .010, 7, 8); s.strings(100, 24, ['G3','D4'], .012, 8, 9, 800); return s
def night():
    s = Score(136, 3); s.wind(0, 136, .02); s.clock(0, 136, .10, 2.0); H = [('B1','F#2','D3'), ('G1','D2','B2'), ('E2','B2','G3'), ('F#2','C#3','A3')]
    for i in range(17): s.chord(i*8.0, H[i % 4], .16, 8, .14)
    for t, L in ((4,[('F#5',4),('D5',2),('C#5',2),('B4',8)]), (28,[('D5',3),('E5',1),('F#5',4),('A4',8)]), (52,[('B5',4),('A5',2),('F#5',2),('G5',8)]), (76,[('E5',3),('D5',1),('C#5',4),('F#4',8)]), (100,[('F#5',4),('D5',2),('E5',2),('B4',8)])): s.line(t, L, .26, 1.0)
    for i in range(20): s.key(6+i*6.4+s.R.uniform(-1, 1), ('F#6','B6','D6','F#6','A6')[i*3 % 5], .10, 5)   # stars
    s.choir(40, 26, ['B3','F#4'], .009, 9, 10); s.choir(98, 24, ['G3','D4'], .009, 9, 10); return s
def work():
    s = Score(96, 4); s.clock(0, 96, .16)
    for i in range(192): i % 4 == 3 and s.tick(i*.5, True, .07, .35); i % 8 == 5 and s.tick(i*.5+.25, False, .05, -.35)   # small wheels in the big one
    P = [('D3','A3','D4','A3','E4','A3','D4','A3'), ('B2','F#3','D4','F#3','C#4','F#3','D4','F#3'), ('G2','D3','B3','D3','A3','D3','B3','D3'), ('A2','E3','C#4','E3','B3','E3','C#4','E3')]
    for i in range(48): p = P[(i//2) % 4]; [s.key(i*2+k*.25, n, .17+.05*(k == 0), .8, 1.0, .25, .006) for k, n in enumerate(p)]
    verse(s, 16, TUNE, UNDER, .38, .06, thin=True); verse(s, 32, ANSWER, BELOW, .40, .06, thin=True); verse(s, 64, TUNE, UNDER, .42, .06, thin=True, end=HOME); s.strings(48, 34, ['D3','A3'], .016, 8, 10, 900)
    for i in range(0, 48, 2): s.key(48+i*.5+.5, ('F#5','A5','E5','B4')[i//2 % 4], .24, 2) if i < 32 else None
    return s
def battle():
    s = Score(64, 5); s.clock(0, 64, .20, .5)
    for i in range(256): s.key(i*.25, ('D2','D3','A2','D3','F2','D3','A2','E3')[i % 8] if (i//32) % 2 == 0 else ('Bb1','D3','F2','D3','A1','E3','C#2','E3')[i % 8], .34+.10*(i % 4 == 0), .5, .9, .2, .005)
    for i in range(64): s.heart(i, .22+.06*(i % 4 == 0)); i % 4 == 3 and s.heart(i+.5, .16)
    for t, L in ((8,[('A4',3),('F4',1),('E4',2),('C#4',2),('D4',8)]), (16,[('D5',3),('F5',1),('E5',2),('C#5',2),('A4',8)]), (32,[('A5',3),('F5',1),('E5',2),('C#5',1),('E5',1),('D5',3),('F5',1),('Bb4',4)]), (40,[('G5',3),('F5',1),('A5',2),('D5',2),('Bb5',1),('A5',1),('F5',1),('E5',1),('E5',2),('A4',2)]), (52,[('D5',4),('A5',4),('E5',4),('C#5',4)])): s.line(t, L, .62, .5); s.line(t, L, .45, .5, shift=-12)
    s.choir(14, 20, ['D4','A4'], .030, 5, 5, 'ah'); s.choir(38, 24, ['D4','F4','A4'], .040, 6, 5, 'ah'); s.strings(0, 34, ['D2','A2'], .035, 3, 6, 700); s.strings(32, 32, ['D2','Bb2','F3'], .040, 5, 5, 900); return s
LEVEL = dict(title=.46, calm=.50, night=.46, work=.42, battle=.66)
if __name__ == '__main__':
    for n in sys.argv[1:] or list(LEVEL):
        x = globals()[n]().done(loop=True); x = np.tanh(x/np.percentile(np.abs(x), 99.95)*LEVEL[n]*1.05)*.98
        subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-c:a','libvorbis','-q:a','5',f'{OUT}music_{n}.ogg'], input=x.astype('<f4').tobytes(), check=True); print('MUSIC %-7s %.0f s  rms %.1f dB  seam %.4f' % (n, len(x)/SR, 20*np.log10(np.sqrt((x**2).mean())), np.abs(x[0]-x[-1]).max()), flush=True)
