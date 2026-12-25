# Game design

**One planet, one number, no end.** The spice you have ever taken sits at the top of the screen from the first hour on, and it only climbs. It makes your rank. The model is *How They Built the Pyramids*: a huge visible goal, tiny first steps, and each new tool making the last hour's work look quaint. The last rank is a milestone, not an ending: steps come after it for ever, and each makes the market a little deeper.

**Fields recover.** An emptied field fills up again in `Data.REGROW` seconds, `STORM_GROW` times faster in a storm. So a field is something to come back to, not to use up. One field cannot feed a big factory, which is why the next charter still matters.

## The loop

1. Pitch a shack on the rock where you landed. Nothing else stands on this planet.
2. Carry spice by hand. It is slow on purpose, so the first machine feels like a miracle.
3. Sell, research, automate the step that hurts most.
4. Success raises the threat: digging draws worms, wealth draws raids.
5. A new prophecy rank opens an erg, a machine or a problem.

There are 17 ranks from *Offworlder* to *Lissan al-Gaib*. They unlock by share of planet extracted (`Data.PROPHECIES`), early ones minutes apart, late ones hours apart.

## The first half hour

`Data` holds the guide: 27 steps, one new idea each, in the order a player needs them. Hands, selling, first miner, belt, smelter, power, then refining, assembling, and at last a worm.

- A step names the goal and marks the place in the world and on the radar. It does not list keys the player has used before.
- A gauge appears when it first matters.
- Nothing waits for the guide. Whoever runs ahead skips the steps already done.
- A new port keeps back goods that buildings are made of (`Data.port_keep`), so nobody ships away the parts for the next step by accident.
- `tests/play.sh` plays all of it with real keys. It should take 30 to 35 minutes.

## The deeps

Regions of deep sand, marked on map and radar. A drumstake planted there always calls a worm, which is the way to ride one. Anywhere else it draws worms away from the harvesters.

## Lost harvesters

Five wrecks smoke in the dunes, 300 to 820 m from the landing (`Data.WRECKS`). Drive up, hook one on, tow it home. Near the stores it is taken apart: its old spice counts toward your rank, and the parts are yours. The first needs only a harvester and carries a new player from rank 1 to rank 2, where four identical trips used to be. The others hold what the factory cannot make yet, so exploring always pays in spice and parts.

The drag is slow (6.5 m/s) and as loud as digging, and the worm comes for the harvester, not the wreck. Letting go of the cable keeps the harvester fast. What you leave behind waits where it lies.

## Pillars and how they are served

| Pillar | Mechanics |
|---|---|
| Hands first, then machines | Sifter, driveable harvester, autopilot. Belts, smelters, refineries, assemblers, orbital lift |
| The desert is alive | Machines and running raise worm sign. Rock is safe. Sandwalking is silent. Worms can be fled, killed, fed in pens, ridden. The giant harvesters wake an old one: call the one airlifter in time. The leviathan dies of a bite, the behemoth limps home |
| People want what you have | Four houses with their own raid mix. Contracts and gifts raise standing and make raids rarer |
| Home is what you build | Shack, then floors, walls, windows, doors and roofs, or a whole room at once. Rooms keep the storm and the sun out. A bunk is where you wake. Racks and silos are your stores, a mast brings the buyers |
| Work has a place | Reading is free everywhere, doing needs its station: learning at a research station, harvesters at a garage, ornithopters and giants at an airfield, personal gear at a workshop. Materials always come out of the stores, stations need no power and nothing can break them, so nobody is ever locked out. `Sim._at` is the one check |
| Damage is a chore, not a loss | Raiders and worms break walls and machines, never a bunk or what is in your stores. Rubble marks what stood there, and mending raises it again for half its price |
| Fighting is timing | Shields stop fast cuts. A held, slow blade gets through. Late guards parry. Rolling dodges |
| Nobody gets stuck | Dismantling refunds everything. The hand press in the shack makes plates, wire and gears out of ore. A trade mast sells basics at four times value. Dying costs time, not progress |
| Bring friends | More people means a bigger planet, dearer research, larger raids. Anyone may join or leave at any time |

## Raids

One every 33 to 48 minutes while no house is a friend. A house at a standing of 40 counts half, one at 80 hardly at all, down to a fourth of the raids (`Sim.hostility`). They do not get bigger for being rarer.

The first raid is about four people and none has a shield, because nothing has asked for the slow blade yet. `Data.raid_size` sets the curve. `tests/raid.sh` sends a fighter who only runs up and swings against ranks 3, 5 and 8. They must win, falling at most once in the first raid.

## Tone

Deadpan. The prophecy is about throughput. Text is short and never explains the joke.

## Secrets (spoilers)

Walk with broken steps for a minute. Kneel to the duck. Find the pyramid, the box and the monkey. Die ten times. Enter an old code. Arrive with a famous name. Stand on the highest rock at midnight. After the last rank, a second planet waits with 1.7 times the spice.
