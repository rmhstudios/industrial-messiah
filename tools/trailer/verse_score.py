"""The score of the painted trailer: PIANO=folder python verse_score.py OUT.wav. A soft piano that flows like the water it goes with, and a
clock that ticks once a second underneath. Timing comes from verse_plan.py, instruments and tune from tools/audio/keys.py."""
import sys; sys.path.insert(0, __import__('os').path.dirname(__import__('os').path.abspath(__file__))+'/../audio')
from keys import *
from verse_plan import AT, CUT, TOTAL, shot
s = Score(TOTAL, 7); card = {c[1]: a for a, c in zip(AT, CUT) if c[0] == 'card'}; stop = card['time no longer']; H = shot('tr_throne'); Z = TOTAL-CUT[-1][-1]
A, B, C, D, S, W = shot('va_dawn'), shot('va_dawn')+16, card['a time to build up']-.5, shot('va_day'), card['Where art thou'], shot('tr_craft')
def flow(t, c, vel, up=0):   # eight soft notes a bar that rise and fall, held into one another
    n = [midi(x)+up for x in c]; n = [n[0], n[1], n[2], n[1]+12, n[2]+12, n[1]+12, n[2], n[1]]
    for i, x in enumerate(n): s.key(t+i*.25, x, vel*(1.2 if i == 0 else .86+.05*(i in (3, 4))), 2.2-i*.18, 1, .42, .008)
# ---- the clock: quiet, once a second, until there is no more time
s.clock(0, 6, .24); s.clock(6, C, .15); s.clock(C, S, .17); s.clock(S, stop, .22); s.tick(Z+.5, False, .16); s.tick(Z+1.5, True, .15); s.tick(Z+2.5, False, .14); s.tick(Z+3.5, True, .20)
# ---- in the beginning: single notes that answer it
for t, n, v in ((1, 'A5', .20), (2, 'D3', .18), (2.5, 'F#5', .24), (3.25, 'E5', .24), (4, 'D5', .24), (4.75, 'A5', .32)): s.key(t, n, v, 4.5)
s.chord(4.75, ('A2', 'E3', 'C#4'), .22, 1.2, .03); s.shimmer(A-1.6, 1.6, .08); s.wind(A, D-A, .012)
# ---- the garden: the whole tune, once, simply, over running water
for i in range(8): (s.broken(A+i*2, UNDER[i], .5, 4, .20) if i < 3 else flow(A+i*2, UNDER[i], .19)); s.line(A+i*2, TUNE[i], .40+.008*i)
s.choir(A, 8.6, ['D4', 'A4'], .016, 3, 4); s.choir(A+7, 9.6, ['D4', 'G4', 'B4'], .018, 3, 2.5)
# ---- the work goes with the stream: the answer, and a music box in it
for i in range(8): flow(B+i*2, BELOW[i], .21); s.line(B+i*2, ANSWER[i], .42+.01*i, box=.014*(i > 2))
s.strings(B, 9, ['D3', 'A3'], .022, 3, 3, 900); s.strings(B+7.5, 9.2, ['A2', 'E3', 'A3'], .028, 3, 1.6, 1000); s.choir(B+4, 12.4, ['D4', 'F#4', 'A4'], .016, 4, 2)
# ---- building: the same tune, fuller, every wheel turning in time with it
for i in range(8): t = C+.0+i*2; flow(t, UNDER[i], .25+.006*i); s.key(t, midi(UNDER[i][0])-12, .30, 3); s.line(t, TUNE[i], .46+.012*i, box=.020); s.strings(t-.3, 2.9, [UNDER[i][0], UNDER[i][1]], .030+.002*i, .7, .8, 1100)
s.choir(C+8, 8.6, ['D4', 'G4', 'B4'], .026, 3, 1.4, 'oh')
# ---- a whole day in twelve seconds: the answer again, wide open, and it grows quiet as night comes
for i in range(6): t = D+i*2; k = 1-.09*max(0, i-2); flow(t, BELOW[i], .29*k); s.key(t, midi(BELOW[i][0])-12, .36*k, 3.4); s.line(t, ANSWER[i], .54*k); s.line(t, ANSWER[i], .34*k, shift=12, box=.012); s.strings(t-.3, 3.0, [BELOW[i][0], BELOW[i][1], BELOW[i][2]], .042*k, .8, .9, 1500)
s.choir(D-.2, 8.6, ['D4', 'F#4', 'A4', 'D5'], .034, 1.4, 3, 'ah'); s.shimmer(D-1.6, 1.6, .10)
# ---- a question
s.chord(S, ('B1', 'F#2', 'D3'), .34, 5, .04); s.strings(S, 5.0, ['B1', 'F#2'], .036, 1.0, 1.2, 600)
for t, n, v in ((0, 'F#5', .32), (.5, 'D5', .30), (1.25, 'C#5', .36), (2.25, 'F#5', .28), (2.75, 'D5', .28), (3.5, 'A#4', .32)): s.key(S+t, n, v, 3)
# ---- wheels within wheels: a scale that turns inside itself, and light
K = card['a wheel in the middle of a wheel']; s.key(K, 'G1', .36, 4.6); s.strings(K, stop-K, ['G2', 'D3', 'B3'], .042, .9, .5, 1300); s.choir(K+.3, stop-K-.2, ['G4', 'B4', 'D5'], .036, 1.2, .6, 'ah')
for i in range(int((stop-K)*6)): s.key(K+i/6, midi('G3')+(0, 4, 7, 11, 14, 16, 19, 16, 14, 11)[i % 10]+(0, 2)[i//10 % 2], .22+.006*i, 1.4, 1, .45, .005)
s.shimmer(stop-1.6, 1.6, .10); s.key(stop, 'A4', .30, 3); s.key(stop, 'D3', .24, 3)
# ---- no more time: one hand, alone, without the clock
for t, c in ((0, ('D2', 'A2', 'F#3')), (2, ('G2', 'D3', 'B3')), (3.5, ('E2', 'B2', 'G3')), (4.5, ('A2', 'E3', 'C#4'))): s.chord(H+t, c, .22, 4, .10)
s.line(H+.25, [('A5', 3), ('F#5', 1), ('G5', 2), ('B5', 1.5), ('A5', 1), ('G5', 1), ('E5', 1.4)], .38, .5); s.choir(H+.8, 5.8, ['D4', 'F#4', 'B4'], .026, 2.0, 1.4, 'oo', 12)
s.key(card['Behold'], 'C#5', .34, 2); N = card['I make all things new']; s.key(N, 'E5', .40, 2); s.key(N+.875, 'A5', .44, 2); s.strings(H+4.0, Z-H-3.8, ['A1', 'A2', 'E3'], .044, 1.6, .5, 900); s.shimmer(Z-1.6, 1.6, .14)
for i, n in enumerate(('D2', 'A2', 'D3', 'F#3', 'A3', 'D4', 'F#4', 'A4', 'D5')): s.key(Z+i*.035, n, .42 if i in (0, 8) else .32, 6)
s.choir(Z-.1, 4.5, ['D3', 'A3', 'D4', 'F#4', 'A4'], .050, .5, 2.6, 'ah', 12); s.strings(Z-.05, 4.5, ['D2', 'D3', 'A3'], .038, .5, 2.4, 1200); s.line(Z+1, [('A5', 1), ('F#5', 1), ('D6', 4)], .32)
m = s.done(.66, 6.0); m[-int(.6*SR):] *= np.linspace(1, 0, int(.6*SR))[:, None]; m = np.tanh(m/np.percentile(np.abs(m), 99.9)*.75)*1.05; m *= .89/np.abs(m).max(); sf.write(sys.argv[1], m.astype(np.float32), SR)
print('%.2f s' % (len(m)/SR), 'dB by 2 s:', *['%.0f' % (20*np.log10(np.sqrt((m[i*SR:(i+2)*SR]**2).mean())+1e-9)) for i in range(0, int(TOTAL), 2)])
