"""Records the narrator: python tools/trailer/voice.py MODEL VOICES OUTDIR. A synthetic British voice, nobody's own.
Needs kokoro-onnx, soundfile, scipy, ffmpeg with rubberband. Model files: github.com/thewh1teagle/kokoro-onnx, release model-files-v1.0 (Apache 2.0)."""
import os, subprocess, sys
import numpy as np, soundfile as sf
from kokoro_onnx import Kokoro
# name, speed, text. Each part is spoken alone, the number after it is the silence that follows
LINES = {'dead': [(.76,'They told us,',.35),(.74,'this world was dead.',0)], 'wrong': [(.72,'They were wrong.',0)],
 'sleeps': [(.80,'Something sleeps beneath the sand.',.45),(.80,'Older than our cities.',.35),(.78,'Hungrier than our machines.',0)],
 'dug': [(.74,'So we dug.',0)], 'burned': [(.74,'We burned.',0)], 'built': [(.78,'We built an empire, on borrowed ground.',0)],
 'name': [(.80,'And every heartbeat of our machines,',.30),(.72,'called its name.',0)],
 'sky': [(.74,'Now, the sky is falling.',0)], 'collect': [(.76,'And the desert has come to collect.',0)],
 'houses': [(.80,'Four houses.',.40),(.80,'One harvest.',.40),(.74,'No mercy.',0)],
 'burning': [(.78,'When everything you built is burning,',0)], 'run': [(.76,'will you run?',0)], 'rise': [(.70,'Or will you rise?',0)], 'turn': [(.68,"Don't turn around.",0)]}
def trim(x, sr):
    e = np.convolve(np.abs(x), np.ones(400)/400, 'same'); on = np.where(e > .006)[0]; a, b = max(0, on[0]-int(.02*sr)), min(len(x), on[-1]+int(.09*sr)); x = x[a:b].copy(); k = int(.012*sr); x[:k] *= np.linspace(0, 1, k); k = int(.06*sr); x[-k:] *= np.linspace(1, 0, k); return x
if __name__ == '__main__':
    k = Kokoro(sys.argv[1], sys.argv[2]); out = sys.argv[3]; os.makedirs(out, exist_ok=True); v = k.get_voice_style('bm_george')*.5+k.get_voice_style('bm_lewis')*.5
    for n, parts in LINES.items():
        L = []
        for sp, txt, gap in parts: x, sr = k.create(txt, voice=v, speed=sp, lang='en-gb'); L += [trim(x, sr), np.zeros(int(gap*sr))]
        sf.write(f'{out}/_{n}.wav', np.concatenate(L), sr)
        # a size larger than life: lower, warm, close to the microphone, with a second voice an octave below that is felt more than heard
        g = ('[0]aresample=48000,rubberband=pitch=0.90:formant=shifted,highpass=f=55,equalizer=f=130:t=q:w=0.9:g=4.5,equalizer=f=420:t=q:w=1.2:g=-3,equalizer=f=3400:t=q:w=1.0:g=3.5,deesser=i=0.35,'
             'acompressor=threshold=-24dB:ratio=4:attack=4:release=110:makeup=6dB,asplit[a][b];[b]rubberband=pitch=0.5,lowpass=f=420,volume=-13dB[c];[a][c]amix=inputs=2:normalize=0,asoftclip=type=tanh,loudnorm=I=-16:TP=-1.5:LRA=7,aresample=48000[o]')
        subprocess.run(['ffmpeg','-v','error','-y','-i',f'{out}/_{n}.wav','-filter_complex',g,'-map','[o]','-ac','1',f'{out}/{n}.wav'], check=True); os.remove(f'{out}/_{n}.wav')
        print(n, '%.2f s' % sf.info(f'{out}/{n}.wav').duration)
