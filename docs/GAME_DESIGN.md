# Game design

**One planet, one number.** The amount of spice left in the sand sits at the top of the screen from the first minute to the last, and it only goes down. That is the whole game's promise: you can see the end from the start, and it looks impossible. The model is *How They Built the Pyramids*: a huge visible goal, tiny first steps, and each new tool making the last hour's work look quaint.

## The loop

1. Pitch a shack on the rock where you landed. Nothing else stands on this planet.
2. Carry spice by hand. It is slow on purpose, so the first machine feels like a miracle.
3. Sell, research, automate the step that hurts most.
4. Success raises the threat: digging draws worms, wealth draws raids.
5. A new prophecy rank opens an erg, a machine or a problem.

There are 17 ranks from *Offworlder* to *Lissan al-Gaib*. They unlock by share of planet extracted (`Data.PROPHECIES`), early ones minutes apart, late ones hours apart.

## Pillars and how they are served

| Pillar | Mechanics |
|---|---|
| Hands first, then machines | Sifter, driveable harvester, autopilot. Belts, smelters, refineries, assemblers, orbital lift |
| The desert is alive | Machines and running raise worm sign. Rock is safe. Sandwalking is silent. Worms can be fled, killed, fed in pens, ridden. The leviathan crawler always wakes an old one: call its airlifter in time |
| People want what you have | Four houses with their own raid mix. Contracts and gifts raise standing and make raids rarer |
| Home is what you build | Shack, then floors, walls, windows, doors and roofs, or a whole room at once. Rooms keep the storm and the sun out. A bunk is where you wake. Racks and silos are your stores, a mast brings the buyers |
| Damage is a chore, not a loss | Raiders and worms break walls and machines, never a bunk or what is in your stores. Rubble marks what stood there, and mending raises it again for half its price |
| Fighting is timing | Shields stop fast cuts. A held, slow blade gets through. Late guards parry. Rolling dodges |
| Nobody gets stuck | Dismantling refunds everything. A trade mast sells basics at four times value. Dying costs time, not progress |
| Bring friends | More people means a bigger planet, dearer research, larger raids. Anyone may join or leave at any time |

## Raids

The first raid is about four people and none has a shield, because nothing has asked for the slow blade yet. `Data.raid_size` sets the curve. `tests/raid.sh` sends a fighter who only runs up and swings against ranks 3, 5 and 8. They must win, falling at most once in the first raid.

## Tone

Deadpan. The prophecy is about throughput. Text is short and never explains the joke.

## Secrets (spoilers)

Walk without rhythm for a minute. Kneel to the duck. Find the pyramid, the box and the monkey. Die ten times. Enter an old code. Arrive with a famous name. Stand on the highest rock at midnight. After the end, a second planet waits with 1.7 times the spice.
