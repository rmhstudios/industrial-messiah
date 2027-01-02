# 26. Wings

**Goal.** Two made birds you fly by beating their wings. The wheel of eyes hangs in the air by itself. These do not: whoever flies one beats, glides, and looks for air that rises.

"Oh that I had wings like a dove! for then would I fly away, and be at rest." (Psalm 55:6)

## What is there already

| | Wheel of eyes | Cherub |
|---|---|---|
| From rank | 7 | 11, with a giant |
| Flies | Stands still in the air, goes up and down as it likes, never tires | The same, heavier |
| Is for | Getting about with two friends | Carrying giants |

So nobody flies before rank 7, nothing dives, and nothing in the air can touch what is on the ground. Another craft that hovers would only be a wheel with a different look.

## Approaches

A new look for the wheel (nothing new to do). Freight by air, "they lifted up the ephah between the earth and the heaven" (Zechariah 5:9): that is what chariots and streams are for. **Two birds that have to be flown, one early and light, one late and strong** (chosen).

## The birds

| In code | On screen | Rank | Image | What only it does |
|---|---|---|---|---|
| `dove` | Silver dove | 5 | "The wings of a dove covered with silver, and her feathers with yellow gold" (Psalm 68:13). An olive leaf in the beak | The first thing that flies. One person. Left alone, it flies home |
| `eagle` | Great eagle | 9 | "A great eagle with great wings, longwinged, full of feathers, which had divers colours" (Ezekiel 17:3) | The fastest thing in the garden when it stoops. One friend rides on its back. Its claws seize |

They are made things that look alive, as everything here is: ribs of gopher wood, linen, silver and gold, eyes of gold. Whoever flies one is seen on it, for there is no cabin.

**Never on screen:** ornithopter, thopter. The beast that players name is a `dove` in code too, and the game never says what it is. That stays so: the craft is always the *silver* dove.

## Flying

The nose follows your eyes. Speed is what holds you up: looking down wins it, looking up spends it.

| | Keyboard | Controller |
|---|---|---|
| Beat the wings: up and on | Space | RT |
| Beat lightly: hold speed and height | W | Stick ahead |
| Fold the wings: stoop | Ctrl | LT |
| Spread them: slow down, sink, land | S | Stick back |
| Turn harder | A, D | Stick |
| Seize, let go (eagle) | Left mouse | A |

- **Breath.** Beating uses it up, 16 s of it for the dove and 20 s for the eagle, light beating a third as fast. Gliding brings it back, standing four times as fast. Without any the wings still beat, at a third of their strength. So nobody is ever stuck, on the ground or in the air.
- **Slow is safe.** Below its slowest speed a bird does not fall, it sinks at 4 m/s under spread wings. No landing hurts anybody or breaks anything. The skill is in getting far, not in staying alive.
- **Rising air** is where it can be guessed from: over slopes that face the wind, which the trees show, and over your own fires, where the smoke goes up. There breath comes back twice as fast. A factory that smokes carries its crew into the sky, which is the first thing it ever gave the birds.
- **The ground.** A bird walks where you look, 2.5 to 3 m/s. "When they stood, they let down their wings" (Ezekiel 1:24): standing, it folds them.

## The claws

The eagle seizes who is within 7 m under it. Raiders of every kind but the champion, who is too heavy. They hang there and strike nobody. Let go, they fall: nothing up to 3 m, then 5 health for each metre. A raider from 15 m is dead, one put down softly stands there and is cross.

**Friends too**, as a prank with its three rules. It costs them seconds: they fall, tumble and get up unhurt. Everybody reads "NAME bore NAME away on eagles' wings." It is refused through `may_prank`, and rests and grows with all other pranks (`Carry.weary`, `count`). They may let go themselves with E, as from any seat.

One at a time. Whoever leaves the eagle lets go of what it holds.

## The nest

"Who are these that fly as a cloud, and as the doves to their windows?" (Isaiah 60:8) A round bowl of woven boughs on a ring of marble, dovecote windows in the ring, 5 by 5 tiles, from rank 5. Both birds are bought here and come in from afar, as wheels do. They stand in the bowl. It is a station: no power, nothing breaks it.

**The dove returns.** "The dove found no rest for the sole of her foot, and she returned" (Genesis 8:9). After 90 s with nobody within 60 m it flies to the nearest nest, or home if there is none. The eagle waits where you left it.

Whoever gets off in the air drops as from the wheel, and the bird comes down by itself.

## What it shares with everything else

- **Exile** (`flight` = 0): nobody flies either bird, whoever is up has the usual 20 s.
- **The seventh day**: birds may fly, as wheels may. Games end a flight as they do for wheels.
- **Serpents** do not hear a bird in the air, and on foot it is no louder than the wheel.
- **The flood** and saves treat them as they treat the wheel. A bird caught in the air has landed when the world is opened.
- **Raiders seized** count for a raid as long as they live. When the raid ends they go like the others.

## Numbers

`Data.BIRDS`, `Data.UPDRAFT`, two rows in `TECHS`, one in `BUILDINGS`.

| | Silver dove | Great eagle | Wheel, for comparison |
|---|---|---|---|
| Glides at | 22 m/s | 34 m/s | 46 m/s at most |
| In a full stoop | 40 m/s | 75 m/s | |
| Climbs, beating | 7 m/s | 9 m/s | 15 m/s |
| Price | 600 talents, 20 steel, 40 wire | 15000 talents, 10 motors, 4 frames | 4000 talents, 6 motors, 2 frames |
| At most | 8 | 4 | 8 |

## Screen

One gauge, the breath, beside the water while you fly. No words: it empties when you beat and fills when you glide. In the cockpit view the same stands in a glass on the yoke.

## Tests

Glide: loses the height the numbers say, and never more than 4.5 m/s of it however slow. Energy: diving and pulling up never ends higher than it began. Breath runs out, comes back, and an empty bird still takes off. A fire and a windward slope lift, a lee slope does not. The same at 30 and 144 pictures a second. Seizing: reach, champions, one at a time, falling by height, pilot who leaves, dies or loses the line, a raid that ends meanwhile. Friends: opting out, weary, leaping off, falling unhurt. The dove goes home, not while somebody is near, not in Exile. Save and load in the air and with a raider in the claws. Balance in all orders of the fruit. Two real clients: one flies, the other rides, is seized and let go.
