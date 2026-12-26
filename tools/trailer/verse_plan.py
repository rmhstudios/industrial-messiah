"""The 90 second painted trailer: when everything happens. Shared by verse_score.py and verse_cut.py. One beat is one second is one tick
of the clock. A shot is ('shot', name in shots.gd, seconds); two in a row melt into each other. A card is ('card', words, verse, seconds): white
on black, the verse set like a time of day. Words are the King James text, which nobody owns."""
FPS = 24; MELT = .5   # seconds two shots share: the first is filmed that much longer
CUT = [
 ('clock','', 2.5), ('card','In the beginning','1:1',1.5), ('card','Let there be','1:3',.75), ('card','light','1:3',.75), ('shot','va_dawn',6.0),        # 0
 ('card','a river went out of Eden','2:10',1.75), ('shot','va_ford',6.0), ('shot','va_hands',5.0),                                                     # 11.5
 ('card','to dress it and to keep it','2:15',1.75), ('shot','va_float',7.5), ('shot','va_lily',5.0),                                                   # 24.25
 ('card','a time to build up','3:3',1.5), ('shot','va_hall',4.5), ('shot','va_drill',3.5), ('shot','va_bloom',4.0),                                    # 38.5
 ('card','establish thou the work of our hands','90:17',2.0), ('shot','va_day',8.0), ('shot','va_night',4.5),                                          # 52
 ('card','Where art thou','3:9',1.25), ('shot','tr_serpent',3.25), ('card','a wheel in the middle of a wheel','1:16',1.5), ('shot','tr_craft',3.25),   # 66.5
 ('card','time no longer','10:6',1.75), ('shot','tr_throne',5.5), ('card','Behold','21:5',.75), ('card','I make all things new','21:5',1.75), ('title','',4.5)]   # 75.75
AT, t = [], 0.0
for c in CUT: AT.append(t); t += c[-1]
TOTAL = t
def shot(n): return next(AT[i] for i, c in enumerate(CUT) if c[0] == 'shot' and c[1] == n)
if __name__ == '__main__':
    for a, c in zip(AT, CUT): print('%6.3f' % a, c)
    print('TOTAL', TOTAL, 'filmed', sum(c[2] for c in CUT if c[0] == 'shot'))
