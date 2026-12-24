# Game design

**One planet, one number.** The amount of spice left in the sand sits at the top of the screen from the first minute to the last, and it only goes down. That is the whole game's promise: you can see the end from the start, and it looks impossible. The model is *How They Built the Pyramids*: a huge visible goal, tiny first steps, and each new tool making the last hour's work look quaint.

## The loop

1. Carry spice by hand. It is slow on purpose, so the first machine feels like a miracle.
2. Sell, research, automate the step that hurts most.
3. Success raises the threat: digging draws worms, wealth draws raids.
4. A new prophecy rank opens an erg, a machine or a problem.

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

## Pillars and how they are served

| Pillar | Mechanics |
|---|---|
| Hands first, then machines | Sifter, driveable harvester, autopilot. Belts, smelters, refineries, assemblers, orbital lift |
| The desert is alive | Machines and running raise worm sign. Rock is safe. Sandwalking is silent. Worms can be fled, killed, fed in pens, ridden |
| People want what you have | Four houses with their own raid mix. Contracts and gifts raise standing and make raids rarer |
| Fighting is timing | Shields stop fast cuts. A held, slow blade gets through. Late guards parry. Rolling dodges |
| Nobody gets stuck | Dismantling refunds everything. The hub sells basics at four times value. Dying costs time, not progress |
| Bring friends | More people means a bigger planet, dearer research, larger raids. Anyone may join or leave at any time |

## Tone

Deadpan. The prophecy is about throughput. Text is short and never explains the joke.

## Secrets (spoilers)

Walk with broken steps for a minute. Kneel to the duck. Find the pyramid, the box and the monkey. Die ten times. Enter an old code. Arrive with a famous name. Stand on the highest rock at midnight. After the end, a second planet waits with 1.7 times the spice.
