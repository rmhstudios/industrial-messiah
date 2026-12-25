"""When everything happens in the trailer. Shared by score.py and cut.py. Seconds. Names are shots in shots.gd, None is black."""
FPS = 30
CUT = [(None,2.0),('dead',6.0),('ripple',5.0),('steps',5.5),(None,.5),('dug',3.5),('burned',3.0),('belts',2.0),('built',4.0),('drum',3.0),('hunt',3.5),('sky',4.5),(None,.5),('taken',5.5),
       ('night',3.0),('swords',2.5),('eyes',2.0),('wings',2.5),('parry',2.0),('run',4.5),('falls',4.0),(None,.5),('stand',7.0),('ride',8.0),('title',6.0),(None,.5),('behind',4.0),(None,1.5)]
AT, t = {}, 0.0
for n, d in CUT:
    if n: AT[n] = t
    t += d
TOTAL = t; LEN = {n: d for n, d in CUT if n}
# narration: line from voice.py, when it starts
VOICE = [('dead',AT['dead']+1.0),('wrong',AT['ripple']+.5),('sleeps',AT['ripple']+2.6),('dug',AT['dug']+.4),('burned',AT['burned']+.4),('built',AT['belts']+1.1),('name',AT['drum']+.1),('sky',AT['sky']+.9),
         ('collect',AT['taken']+2.3),('houses',AT['night']+.3),('burning',AT['falls']+.3),('run',AT['stand']+.9),('rise',AT['stand']+4.3),('turn',AT['behind']+.7)]
