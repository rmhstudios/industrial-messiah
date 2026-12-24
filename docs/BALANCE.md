# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 62 % of the time, travel, breaks for raids. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, if any wait between purchases passes 240 minutes, or if one in the first 8 hours passes 60: that is when people decide whether to stay.

| Crew | To the last rank | Longest wait | Longest in the first 8 h | Spice in the 10 h after the last rank |
|---|---|---|---|---|
| Solo | 40.0 h | 179 min | 43 min | 22 % of the start |
| Group of 2 | 35.1 h | 188 min | 40 min | 23 % |
| Group of 4 | 34.4 h | 195 min | 41 min | 30 % |
| Group of 8 | 32.5 h | 126 min | 42 min | 22 % |

The game does not end there. Fields grow back (`REGROW`, storms not counted here), so the model also plays ten hours past the last rank and fails if less than 10 % of the first load comes in.

The bot rarely has the frames to buy a giant harvester. `broadback=24` and `leviathan=33` in `tests/balance_sim.gd` hand it one at that hour, for its money. Owning one also changes what the bot sells and saves, so compare with `idle=1`, where it digs nothing (in brackets):

| Crew | Given at | Broadback | Leviathan | Both |
|---|---|---|---|---|
| Solo | 24, 33 h | 33.0 h (38.7) | 35.9 h (38.7) | 33.0 h (38.7) |
| Group of 2 | 21, 29 h | 35.2 h (33.9) | 36.7 h (34.6) | 35.3 h (33.9) |
| Group of 4 | 19, 29 h | 30.5 h (34.5) | 33.6 h (34.5) | 30.4 h (34.5) |
| Group of 8 | 15, 27 h | 30.3 h (30.1) | 34.1 h (33.9) | 30.0 h (30.1) |

For groups of 2 and 8 neither pays in this model. Two or three times the digging rate changes nothing: stores, market and power are the limit.

**This is a model, not a playtest.** It is good at finding dead ends and runaway growth. It cannot say what is fun. The long waits are all late in the game. Treat the first real playtests as more important than this table.

## Levers

| To change | Use |
|---|---|
| Time to the last rank | `RESERVE`, then `CREWS[].reserve` |
| How long a field needs to recover | `REGROW`, `STORM_GROW` |
| Steps after the last rank | `LEGEND`, `LEGEND_DEPTH` |
| Pace of one phase | that rank's `pct`, the `cost` of its tech |
| Harvesters against factory | `HARVESTER_GROWTH`, the `value` of refined goods |
| Punishing monoculture | `MARKET_RECOVERY`: selling one thing floods its price |
| Crew scaling | `CREWS[].cost` and `raid` |

Use `tests/balance.sh --verbose` to see what the bot bought and when each rank fell.
