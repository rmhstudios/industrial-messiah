# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 62 % of the time, travel, breaks for raids. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, or if any wait between purchases passes 240 minutes.

| Crew | Campaign | Longest wait |
|---|---|---|
| Solo | 36.4 h | 193 min |
| Group of 2 | 38.2 h | 214 min |
| Group of 4 | 35.3 h | 170 min |
| Group of 8 | 38.6 h | 218 min |

The bot never buys the leviathan by itself: it is always short of frames. `leviathan=27` in `tests/balance_sim.gd` hands it one at 27 h, for its money, digging half the time and lost every four hours:

| Crew | Given at | Campaign |
|---|---|---|
| Solo | 27 h | 31.8 h |
| Group of 2 | 29 h | 37.9 h |
| Group of 4 | 23 h | 32.1 h |
| Group of 8 | 21 h | 33.5 h |

**This is a model, not a playtest.** It is good at finding dead ends and runaway growth. It cannot say what is fun. The long waits are all late in the game. Treat the first real playtests as more important than this table.

## Levers

| To change | Use |
|---|---|
| Total length | `RESERVE`, then `CREWS[].reserve` |
| Pace of one phase | that rank's `pct`, the `cost` of its tech |
| Harvesters against factory | `HARVESTER_GROWTH`, the `value` of refined goods |
| Punishing monoculture | `MARKET_RECOVERY`: selling one thing floods its price |
| Crew scaling | `CREWS[].cost` and `raid` |

Use `tests/balance.sh --verbose` to see what the bot bought and when each rank fell.
