# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 62 % of the time, travel, breaks for raids. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, or if any wait between purchases passes 240 minutes.

| Crew | Campaign | Longest wait |
|---|---|---|
| Solo | 39.4 h | 195 min |
| Group of 2 | 44.9 h | 217 min |
| Group of 4 | 36.2 h | 177 min |
| Group of 8 | 39.7 h | 178 min |

The bot rarely has the frames to buy a leviathan. `leviathan=31` in `tests/balance_sim.gd` hands it one at 31 h, for its money, digging half the time and lost every four hours. With it the bot also sells refined spice below its usual floor and saves fuel, so compare with a crawler that digs nothing (`rate = 0`):

| Crew | Given at | Campaign | Digs nothing |
|---|---|---|---|
| Solo | 31 h | 33.0 h | 35.9 h |
| Group of 2 | 41 h | 45.5 h | 44.3 h |
| Group of 4 | 27 h | 33.8 h | 31.9 h |
| Group of 8 | 28 h | 35.5 h | 35.4 h |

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
