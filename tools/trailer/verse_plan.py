"""The 60 second painted trailer: when everything happens. Shared by verse_score.py and verse_cut.py. One beat is one second is one tick
of the clock. A shot is ('shot', name in shots.gd, seconds). A card is ('card', words, verse, seconds): white on black, the verse set
like a time of day. Words are the King James text, which nobody owns."""
FPS = 24
CUT = [
 ('clock','', 2.0), ('card','In the beginning','1:1',1.0), ('card','Let there be','1:3',.5), ('card','light','1:3',.5),                       # 0
 ('shot','tr_dawn',4.0), ('card','it was very good','1:31',1.0), ('shot','tr_holy',3.0),                                                      # 4
 ('card','A time to be born','3:2',1.0), ('shot','tr_walk',3.0), ('card','a time to plant','3:2',.75), ('card','subdue it','1:28',.25), ('shot','tr_first',3.0),   # 12
 ('card','a time to build up','3:3',1.0), ('shot','tr_base',3.0), ('shot','tr_belts',1.5), ('card','let us','11:3',.25), ('card','make','11:3',.125), ('card','brick','11:3',.125), ('shot','tr_shade',2.0), ('card','a tower whose top may reach unto heaven','11:4',1.0), ('shot','tr_fall',3.0),   # 20
 ('card','Ye shall','3:5',.25), ('card','be as','3:5',.25), ('card','gods','3:5',.5), ('shot','tr_serpent',3.5), ('card','a wheel','1:16',.25), ('card','in the middle of','1:16',.125), ('card','a wheel','1:16',.125), ('shot','tr_craft',3.0),   # 32
 ('card','Where','3:9',.25), ('card','art','3:9',.25), ('card','thou','3:9',.5), ('shot','tr_wrath',2.0), ('card','thorns','3:18',.125), ('card','thistles','3:18',.125), ('card','sweat','3:19',.125), ('card','dust','3:19',.125), ('shot','tr_eyes',1.5), ('card','a flaming sword','3:24',.5), ('shot','tr_parry',1.5),   # 40
 ('card','time no longer','10:6',2.0), ('shot','tr_throne',5.0), ('card','Behold','21:5',.5), ('card','I make all things new','21:5',1.5), ('title','',4.0)]
AT, t = [], 0.0
for c in CUT: AT.append(t); t += c[-1]
TOTAL = t
def shot(n): return next(AT[i] for i, c in enumerate(CUT) if c[0] == 'shot' and c[1] == n)
if __name__ == '__main__':
    for a, c in zip(AT, CUT): print('%6.3f' % a, c)
    print('TOTAL', TOTAL, 'filmed', sum(c[2] for c in CUT if c[0] == 'shot'))
