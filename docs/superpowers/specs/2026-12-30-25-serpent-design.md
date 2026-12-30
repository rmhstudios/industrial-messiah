# 25. The serpent

**Goal.** A serpent is fought to be won over, never to be killed. Who has overcome one may ride it, and it is theirs. "Thou shalt tread upon the lion and adder: the young lion and the dragon shalt thou trample under feet." (Psalm 91:13)

**Status.** The heart of it was asked for: it can be fought, only to be tamed, and riding comes from that. The pit as a second way and the numbers are a proposal.

## What it is today

Anybody with a shepherd's crook climbs on a serpent that circles, without a blow, and it tires after a while and dives (`Data.WORM_TIRE`). It can be struck while it is above the ground, it hardly answers, and at the end it dies and leaves scales and gall. So the largest thing in the garden is either a bus or a sack of parts.

## 1. The fight

It begins as today: a ram's horn in deep grass calls one, or one has come for your harvester. Whoever strikes it while it is up has begun. It stays then, and does not dive after 32 s.

| What it does | How one sees it coming | The answer |
|---|---|---|
| Rears up and strikes down where you stand | The head goes back, its shadow falls on you | Roll. The head lies on the ground for 2 s: strike it |
| Sweeps the ground with its body | It coils and one side lifts | Jump, or stand close to the head |
| Dives and comes up under you | The ground runs towards you in a furrow | Run aside. Broken steps confuse it, a horn leads it away |
| Swallows somebody whose friend is near | As today, see Jonah | As today: wound it, and it coughs them up |

- Below 60 % of its health it dives more often, below 25 % it bleeds light and turns slower.
- Each kind of weapon has its moment: the spear in the open mouth as it rears, the breaker on the head that lies down, swords along the body. A halo helps against the sweep, not against the jaws.
- It has the health of today, by rank and size of the crew. Alone with a tempered weapon 1.5 to 3 minutes. Eyes do nothing to it, a great bow does.
- It goes away if nobody is within 60 m for 20 s, and is whole again the next time.

## 2. It bows

At the end of its health it does not die. It lays its head on the ground and is still for 20 s, and it sheds its skin: **the scales and the gall of today**, so nothing is lost to the works.

- With a **shepherd's crook**, hold {use} for 3 s at its head: it is tame, and it is yours. It gets a name as other beasts do.
- Without one, or if nobody comes, it goes away in peace.
- **One for each person.** Whoever tames another lets the first go.
- Friends who fought may all tame it, one after the other within the 20 s: each then has one of its brood.

## 3. Yours

- A ram's horn in your hand, on any grass, calls yours within 10 s. It harms neither the crew nor what they built, and hears no harvester.
- **You ride as long as you like.** Letting go sends it off. The tiring is gone. Friends sit behind you as today.
- It tramples enemies on open ground, so it is an answer to a party. It goes neither on rock nor into a keep.
- No wild serpent comes within 80 m of it. That makes a rider worth something to a crew that digs.
- Hurt to the end by another or by the old serpent it dives, and comes again after 5 minutes. It is never lost.
- **A wild one can no longer be climbed.** Whoever has ridden one in a world from before has a tame one there.

## 4. The second way: raised in a pit

A serpent pit that was fed 60 serpent feed without a break has a young one that knows nobody but you. Hold {use} at the pit with a crook: it is yours. So a peaceful garden, and whoever would rather build than fight, gets there by the works alone.

## What stays

- **Rogue serpents and those of a harvester** can be overcome and tamed the same way. A great bow that overcomes one leaves scales and gall, and it goes away.
- **The old serpent** bows to nobody. At the end of its health it goes away for the rest of the day, and sheds three times as much.
- The young ones of the games, the pits, Jonah, the bells and the shepherd's crook on others' serpents.

## What changes underneath

- `Sim._worm` gets the states `fight`, `bow` and `tame`. The moves are chosen by the host, and whether they hit you is judged by your machine, as with every blow. Body, furrow and head move in Rust (`native/src`), as now.
- `Data.SERPENT` holds the numbers, `P.serpent` who has one: kept with the person like gear, with its name, and brought into the next garden.
- The guide's step *ride* becomes *Overcome a serpent, then lay the crook on it*, and `play.sh` and `opening.sh` learn it. The deed *Bruise Thy Head* is for overcoming one.
- Words: nowhere is a serpent killed any more. `worm_slain` in the scroll gets new lines.

## Tests

It never dies by a blow, whoever strikes. It yields what it did. Nobody rides without having tamed. A tame one never hurts the crew or a harvester. Each move can be escaped by whoever starts within 0.6 s, at 75 ms of line. Alone at the rank of the crook with a weapon of tier 2 it is won in under 3 minutes by a plain fighter, as in `raid.sh`. Old worlds keep their ride.
