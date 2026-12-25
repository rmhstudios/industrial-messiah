"""The score of the painted trailer: PIANO=folder python verse_score.py OUT.wav. A soft piano, a clock that ticks once a second from the
first frame, and nothing else until there is a reason. Timing comes from verse_plan.py, instruments and tune from tools/audio/keys.py."""
import sys; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../audio')
from keys import *
from verse_plan import AT, CUT, TOTAL, shot
s = Score(TOTAL, 7); stop = next(a for a, c in zip(AT, CUT) if c[1] == 'time no longer'); W = shot('tr_wrath')
card = {c[1]: a for a, c in zip(AT, CUT) if c[0] == 'card'}
# ---- the clock: once a second, twice when we build in a hurry, four times in the wrath, and then not at all
s.clock(0, 20, .34); s.clock(20, 32, .30); s.clock(32, W, .32); s.clock(W, stop, .30, .5); [s.tick(W+i*.25, True, .12+.006*i, (-.5,.5)[i % 2]) for i in range(int((stop-W)*4)) if i % 2]
s.tick(TOTAL-4, False, .30); s.tick(TOTAL-3, True, .24); s.tick(TOTAL-2, False, .22); s.tick(TOTAL-.95, True, .34)
# ---- in the beginning: single notes answering it
for t, n, v in ((1,'A5',.24),(2,'D3',.20),(2.5,'F#5',.26),(3.0,'E5',.26),(3.5,'A5',.34)): s.key(t, n, v, 4)
s.chord(3.5, ('A2','E3','C#4'), .24, 1, .03); s.shimmer(2.6, 1.4, .10); s.wind(4, 16, .02)
# ---- the garden: the whole tune, once, simply
for i in range(8): s.broken(4+i*2, UNDER[i], .5, 4, .21+.01*(i > 3)); s.line(4+i*2, TUNE[i], .44+.01*i)
s.choir(4, 9, ['D4','A4'], .020, 3, 4); s.choir(12, 8.4, ['D4','G4','B4'], .022, 3, 2)
# ---- we build: the left hand becomes a machine, the tune goes on over it and does not notice
P = [('D3','A3','D4','F#4'), ('Bb2','F3','D4','F4'), ('C3','G3','E4','G4')]; UP = [[('F#5',2),('A5',1),('B5',1),('A5',2),('D6',2)], [('D6',2),('C6',1),('Bb5',1),('A5',2),('F5',2)], [('G5',2),('A5',1),('Bb5',1),('C6',2),('E6',2)]]
for k in range(3):
    for i in range(16): s.key(20+k*4+i*.25, P[k][(0,2,1,3)[i % 4]], .22+.03*k+.07*(i % 4 == 0), .7, 1, .28, .005)
    s.key(20+k*4, midi(P[k][0])-12, .34, 4); s.line(20+k*4, UP[k], .48+.05*k); s.strings(19.8+k*4, 4.6, [midi(P[k][0])-12, P[k][0], P[k][1]], .035+.010*k, .8, .8, 900); s.choir(19.8+k*4, 4.6, P[k][2:], .022+.010*k, .8, .9, 'ah')
for n in ('let us','make','brick'): s.chord(card[n], ('D3','D4','A4'), .55, .3, .0)
s.boom(shot('tr_fall'), .14)
# ---- the serpent asks: three notes, twice, and a wrong one
S = shot('tr_serpent')-1; s.chord(S, ('G1','D2','Bb2'), .40, 5, .02); s.strings(S, 5.0, ['G1','D2'], .05, .6, .9, 600); s.choir(S+.8, 4, ['D4','Eb4'], .020, 1, 1, 'oh')
for t, n, v in ((0,'D5',.42),(.25,'Eb5',.42),(.5,'G5',.50),(1.5,'D5',.36),(2,'Eb5',.36),(2.5,'G5',.42),(3.25,'F#5',.36),(3.5,'Eb5',.30),(4,'C#5',.34)): s.key(S+t, n, v, 2.5)
# ---- wheels: a scale that turns inside itself
C = shot('tr_craft')-.5; s.key(C, 'A1', .44, 4); s.strings(C, 3.7, ['A2','E3','C#4'], .045, .6, .5, 1300); s.choir(C, 3.6, ['A4','C#5','E5'], .035, .7, .6, 'ah')
for i in range(28): s.key(C+i*.125, midi('A3')+(0,4,7,12,16,19,24)[i % 7]+(0,2,0,2)[i//7], .26+.007*i, .9, 1, .4, .004)
# ---- wrath: the same tune in the wrong key
for k, n in enumerate(('Where','art','thou')): s.chord(card[n], (('D2','D3'),('C#2','C#3'),('D2','A2','D3'))[k], .62+.06*k, .9, 0)
for i in range(int((stop-W)*8)): s.key(W+i*.125, ('D2','D3','A2','D3','F2','D3','Eb2','D3')[i % 8], .40+.007*i+.10*(i % 4 == 0), .35, 1, .22, .003)
s.line(W, [('A4',3),('F4',1),('E4',1),('D4',1),('Eb4',2),('A4',2)], .74); s.line(W, [('A5',3),('F5',1),('E5',1),('D5',1),('Eb5',2),('A5',2)], .62); [s.heart(W+i*.5, .30+.02*i, 62) for i in range(int((stop-W)*2))]
s.strings(W-.2, stop-W+.2, ['D2','D3','Ab3'], .075, .4, .02, 1200); s.choir(W-.2, stop-W+.2, ['D4','Ab4','D5'], .050, 1.6, .02, 'ah'); s.boom(W, .34); s.boom(shot('tr_eyes'), .24); s.boom(shot('tr_parry'), .30); s.shimmer(stop-1.8, 1.8, .16)
# ---- no more time. Then one hand, alone, without the clock
H = shot('tr_throne')
for t, c in ((0,('D2','A2','F#3')), (2,('G2','D3','B3')), (3.5,('E2','B2','G3')), (4.5,('A2','E3','C#4'))): s.chord(H+t, c, .24, 4, .10)
s.line(H+.25, [('A5',3),('F#5',1),('G5',2),('B5',1.5),('A5',1),('G5',1),('E5',1.4)], .40, .5); s.choir(H+1.2, 5.6, ['D4','F#4','B4'], .026, 2.4, 1.4, 'oo', 12)
s.key(card['Behold'], 'C#5', .36, 2); s.key(card['I make all things new'], 'E5', .42, 2); s.key(card['I make all things new']+.75, 'A5', .48, 2); s.strings(H+4.5, 2.6, ['A1','A2','E3'], .05, 1.4, .4, 900); s.shimmer(TOTAL-5.6, 1.6, .16)
Z = TOTAL-4
for i, n in enumerate(('D2','A2','D3','F#3','A3','D4','F#4','A4','D5')): s.key(Z+i*.028, n, .46 if i in (0, 8) else .34, 6)
s.choir(Z-.1, 4.0, ['D3','A3','D4','F#4','A4'], .055, .4, 2.2, 'ah', 12); s.strings(Z-.05, 4.0, ['D2','D3','A3'], .040, .4, 2.0, 1200); s.line(Z+1, [('A5',1),('F#5',1),('D6',3)], .34)
quiet = lambda q: np.convolve(np.where((q > stop) & (q < H-.1), np.exp(-(q-stop)*2.0), 1.0), np.ones(960)/960, 'same')
m = s.done(.62, 5.5, hold=quiet); m[-int(.35*SR):] *= np.linspace(1, 0, int(.35*SR))[:, None]; m = np.tanh(m/np.percentile(np.abs(m), 99.9)*.80)*1.05; m *= .89/np.abs(m).max(); sf.write(sys.argv[1], m.astype(np.float32), SR)
print('%.2f s' % (len(m)/SR), 'dB by 2 s:', *['%.0f' % (20*np.log10(np.sqrt((m[i*SR:(i+2)*SR]**2).mean())+1e-9)) for i in range(0, int(TOTAL), 2)])
