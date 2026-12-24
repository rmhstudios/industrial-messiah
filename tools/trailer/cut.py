"""Cuts the trailer: python tools/trailer/cut.py FOOTAGE OUT.mp4 [--audio-only]. Footage comes from film.sh. Needs numpy, pillow, ffmpeg."""
import glob, os, subprocess, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image, ImageDraw, ImageFont
SRC, OUT = sys.argv[1], sys.argv[2]; ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../..'); FPS, W, H = 24, 1280, 720
CUT = [(0,5.5),(1,5.5),(2,5.5),(3,6.3),(4,4.5),(5,5.5),(6,4.0),(7,4.3),(8,5.0),(9,3.0),(10,3.2),(11,4.7),(12,6.0),(15,3.5),(17,3.0),(13,3.5),(14,2.5),(16,9.5)]
AT, t = {}, 0.0
for n, d in CUT: AT[n] = t; t += d
END, TOTAL = t, 90.0
# text, start, end, size, letter spacing, y
CAPS = [('ONE PLANET', 1.4, 5.0, 20, 10, 673), ('EVERY GRAIN IS COUNTED', AT[1]+1.2, AT[1]+5.0, 20, 10, 673), ('BEGIN WITH YOUR HANDS', AT[2]+.9, AT[2]+5.0, 20, 10, 673), ('THEN WITH MACHINES', AT[3]+1.0, AT[3]+5.4, 20, 10, 673),
        ('THEN WITH EVERYTHING', AT[5]+.8, AT[6]+2.6, 20, 10, 673), ('UP TO EIGHT PLAYERS', AT[9]+.5, AT[10]+2.8, 20, 10, 673), ('FOUR HOUSES WANT WHAT YOU HAVE', AT[15]+.4, AT[17]+2.8, 20, 10, 673), ('BECOME WHAT WAS FORETOLD', AT[16]+.8, AT[16]+5.0, 20, 10, 673),
        ('INDUSTRIAL', 82.0, 90, 64, 30, 296), ('MESSIAH', 82.0, 90, 64, 30, 372), ('WINDOWS   MACOS   LINUX', END+.9, 90, 15, 7, 478), ('ALL SCENES CAPTURED IN ENGINE', END+1.4, 90, 11, 4, 512)]
def font(size, wght=300):
    f = ImageFont.truetype(f'{ROOT}/assets/fonts/Jost.ttf', size)
    try: f.set_variation_by_axes([wght])
    except OSError: pass
    return f
def caption(txt, size, gap, y):
    f = font(size, 250 if size > 40 else 350); w = sum(f.getlength(c)+gap for c in txt)-gap; im = Image.new('L', (W, H)); d = ImageDraw.Draw(im); x = (W-w)/2
    for c in txt: d.text((x, y), c, 255, f, anchor='lm'); x += f.getlength(c)+gap
    return np.asarray(im, np.float32)[..., None]/255
MASKS = [caption(c[0], c[3], c[4], c[5]) for c in CAPS]
_x = np.linspace(0, 1, 256); LUT = np.clip((_x + .30*(_x-.46)*(1-np.abs(2*_x-1)**2)*1.0 - .018)*1.02, 0, 1)**1.04   # gentle film curve
def frame(i):
    t = i/FPS; im = np.zeros((H, W, 3), np.float32)
    for n, d in CUT:
        if AT[n] <= t+1e-6 < AT[n]+d:
            fs = FILES[n]; k = min(int(round((t-AT[n])*FPS)), len(fs)-1); a = np.asarray(Image.open(fs[k]).convert('RGB')); a = LUT[a].astype(np.float32); g = a.mean(2, keepdims=True); a = g+(a-g)*np.array([.96,.94,1.02], np.float32); a = np.clip(a, 0, 1)
            y = (H-a.shape[0])//2; im[y:y+a.shape[0]] = a
    fade = min(1, t/1.6) if t < 1.6 else (max(0, 1-(t-(END-1.6))/1.6) if t > END-1.6 else 1)
    if t >= 82: fade *= 1-.35*min(1, (t-82)/.8)
    im *= fade
    for c, m in zip(CAPS, MASKS):
        if c[1] <= t <= c[2]:
            a = min(1, (t-c[1])/(.12 if c[3] > 40 else .7)); a *= min(1, max(0, (c[2]-t)/.6)); shade = .45 if c[3] < 40 else .2
            im = im*(1-np.clip(np.roll(m, (1, 1), (0, 1))*shade*a, 0, 1)); im = im*(1-m*a)+m*a*np.array([.96,.90,.80], np.float32)
    return (im*255+.5).astype(np.uint8).tobytes()
# sound effect, start, length (0 = whole), gain dB, fade in, fade out
S = [('wind',0,30,-9,2,3),('storm',AT[11],10,-15,1,3),('sift',AT[2]+.4,0,-8,0,0),('sift',AT[2]+2.4,0,-8,0,0),('sift',AT[2]+4.2,0,-9,0,0),('harvester',AT[3],6.6,-5,.6,1),('factory',AT[4]+1,18,-10,2,2),('thopter',AT[8],5.2,-6,.4,.6),('harvester',AT[9],3.3,-10,.4,.6),
     ('wormsign',AT[11]+.2,0,-6,0,0),('rumble',AT[11],6.5,-3,1.5,1.5),('worm_roar',AT[12]+.75,0,-1,0,0),('explode',AT[12]+.05,0,-5,0,0),('storm',AT[12],6,-11,.2,2),('rumble',AT[16],8.5,-8,1.5,2),('wind',AT[16],14,-9,1,4),('horn',AT[15]+.1,0,-7,0,0)]
S += [(f'step_sand{i%4+1}', AT[1]+.25+i*.48, 0, -7, 0, 0) for i in range(11)] + [(f'step_sand{i%4+1}', AT[10]+.1+i*.17, 0, -11, 0, 0) for i in range(17)]
S += [('explode', AT[15]+.3+i*.55, 0, -9-i%3, 0, 0) for i in range(6)] + [('dart', AT[15]+.2+i*.23, 0, -13, 0, 0) for i in range(13)]
S += [(a, AT[17]+x, 0, g, 0, 0) for a, x, g in [('parry',.5,-6),('swing1',.85,-8),('hit',1.0,-9),('swing_heavy',1.85,-6),('shield',2.05,-8)]]
S += [(a, AT[13]+x, 0, g, 0, 0) for a, x, g in [('clang',.55,-7),('swing1',1.15,-9),('hit',1.35,-8),('parry',2.05,-5),('swing_heavy',2.75,-7),('shield',2.95,-9)]] + [(a, AT[14]+x, 0, g, 0, 0) for a, x, g in [('parry',.45,-3),('swing2',.95,-8),('swing_heavy',1.35,-5),('shield',1.62,-6),('parry',2.0,-4)]]
GAIN = 0.0   # fixed gain and a limiter, no automatic levelling: the quiet start must stay quiet
def sound(out):
    A = f'{ROOT}/assets/audio/'; cmd = ['ffmpeg','-v','error','-y','-i',A+'music_trailer.ogg']; g = [f'[0]aresample=48000,aformat=channel_layouts=stereo,atrim=0:{TOTAL},volume=-1dB[m]']
    for k, (n, at, ln, db, fi, fo) in enumerate(S, 1):
        cmd += (['-stream_loop','-1','-t',str(ln)] if ln else []) + ['-i', A+n+'.ogg']; f = f'[{k}]aresample=48000,aformat=channel_layouts=stereo,volume={db}dB'
        if ln: f += f',afade=t=in:d={max(fi,.01)},afade=t=out:st={ln-max(fo,.01)}:d={max(fo,.01)}'
        g.append(f+f',adelay={int(at*1000)}:all=1[s{k}]')
    g.append('[m]'+''.join(f'[s{k}]' for k in range(1, len(S)+1))+f'amix=inputs={len(S)+1}:normalize=0,apad,atrim=0:{TOTAL},volume={GAIN}dB,alimiter=limit=0.84:attack=4:release=120:level=0,afade=t=out:st={TOTAL-1.8}:d=1.8[o]')
    subprocess.run(cmd+['-filter_complex',';'.join(g),'-map','[o]',out], check=True)
if __name__ == '__main__':
    wav = OUT+'.wav'; sound(wav)
    if '--audio-only' in sys.argv: sys.exit()
FILES = {n: sorted(glob.glob(f'{SRC}/{n:02d}/*.jpg')) for n, _ in CUT}
if __name__ == '__main__':
    for n, d in CUT:
        if len(FILES[n]) < int(d*FPS): print(f'shot {n}: {len(FILES[n])} of {int(d*FPS)} frames')
    p = subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-r',str(FPS),'-i','-','-i',wav,'-c:v','libx264','-preset','slow','-crf','20','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-movflags','+faststart','-shortest',OUT], stdin=subprocess.PIPE)
    with ProcessPoolExecutor(int(os.environ.get('JOBS', 4))) as ex:
        for b in ex.map(frame, range(int(TOTAL*FPS)), chunksize=12): p.stdin.write(b)
    p.stdin.close(); assert p.wait() == 0; os.remove(wav); print('CUT', OUT)
