# Balance

All numbers are in `scripts/data.gd`. `tests/balance.sh` plays the whole campaign for solo and for groups of 2, 4 and 8 with a greedy bot that has human limits: 1.1 minutes per machine placed, building 62 % of the time, travel, breaks for raids. It fails outside 30 to 75 hours, if rank 3 takes over 4 hours, if any wait between purchases passes 240 minutes, or if one in the first 8 hours passes 60: that is when people decide whether to stay.

| Crew | To the last rank | Longest wait | Longest in the first 8 h | Spice in the 10 h after the last rank |
|---|---|---|---|---|
| Solo | 33.4 h | 91 min | 44 min | 71 % of the start |
| Group of 2 | 36.9 h | 101 min | 41 min | 56 % |
| Group of 4 | 32.4 h | 86 min | 41 min | 66 % |
| Group of 8 | 30.8 h | 100 min | 37 min | 66 % |

The game does not end there. Fields grow back (`REGROW`, storms not counted here), so the model also plays ten hours past the last rank and fails if less than 10 % of the first load comes in.

The bot buys both giants by itself. `idle=1` lets them stand still, which shows what they are worth:

| Crew | To the last rank, idle | $ an hour after it, idle | working |
|---|---|---|---|
| Solo | 41.8 h | 1.22 M | 1.42 M |
| Group of 2 | 55.3 h | 2.32 M | 3.25 M |
| Group of 4 | 51.8 h | 2.22 M | 2.82 M |
| Group of 8 | 46.9 h | 2.31 M | 2.59 M |

Late stores are always full, so digging more is worth nothing by itself. That is why a giant sells off-planet what the stores cannot take (`bulk`).

**This is a model, not a playtest.** It is good at finding dead ends and runaway growth. It cannot say what is fun. The long waits are all late in the game. Treat the first real playtests as more important than this table.

## Levers

| To change | Use |
|---|---|
| Time to the last rank | `RESERVE`, then `CREWS[].reserve` |
| How long a field needs to recover | `REGROW`, `STORM_GROW` |
| What a giant is worth | `bulk`, `rate` in `GIANTS` |
| Steps after the last rank | `LEGEND`, `LEGEND_DEPTH` |
| Pace of one phase | that rank's `pct`, the `cost` of its tech |
| Harvesters against factory | `HARVESTER_GROWTH`, the `value` of refined goods |
| Punishing monoculture | `MARKET_RECOVERY`: selling one thing floods its price |
| Crew scaling | `CREWS[].cost` and `raid` |

Use `tests/balance.sh --verbose` to see what the bot bought and when each rank fell.
