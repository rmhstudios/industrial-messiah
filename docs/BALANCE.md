# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 62 % of the time, travel, breaks for raids. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, or if any wait between purchases passes 240 minutes.

| Crew | To the last rank | Longest wait | Spice in the 10 h after it |
|---|---|---|---|
| Solo | 40.2 h | 195 min | 22 % of the start |
| Group of 2 | 35.4 h | 180 min | 24 % |
| Group of 4 | 34.4 h | 204 min | 27 % |
| Group of 8 | 38.6 h | 194 min | 22 % |

The game does not end there. Fields grow back (`REGROW`, storms not counted here), so the model also plays ten hours past the last rank and fails if less than 10 % of the first load comes in.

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
