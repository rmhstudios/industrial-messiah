# Happenings

**Happenings.** `Sim.happen(what, who, data)` tells every part. `who` is a player's name, or `""`. Parts record and count what they hear. No rule may hang on it, but five: a disaster makes the scapegoat ask the crew, what somebody did decides whom the pilgrims follow, so also whose goods they carry (`points` in `Data.MULTITUDE`), `swung` counts as a blow at the locusts, the part `village` hears that the Behemoth is lost and that somebody woke in a bed on its back, and the part `callings` learns from what somebody did (`Data.CALLINGS.*.hears`, `Data.CALLING.teach`). What the part `away` tells those who were gone is made of happenings and of nothing else: what they should hear of needs its line there.

| What | `data` | When |
|---|---|---|
| `joined` | | Somebody came |
| `grown` | | The world became one for a group. `who`: the second person who has played here for an hour |
| `built`, `removed` | type, and for tablets how many | By a player. A whole room is one `built`, of type `room` |
| `raised` | how many | Somebody raised or lowered buildings with the trowel |
| `lost` | type | A building was destroyed, nobody is named |
| `rank` | level | A new rank |
| `research` | technology | |
| `sold` | talents | A player sold at the market. What the Tower of Babel sells by itself is not told |
| `raid`, `raid_won`, `raid_lost` | house, nothing, nothing | Raiders who flee at dawn have lost, though nobody is paid for it |
| `toll` | house | `who` paid a raid to go away |
| `pact` | house | `who` struck a bargain with that house, see the part `parley` |
| `demand` | house | `who` answered a greeting, a demand, a tribute or a call for help of that house, see the part `demands` |
| `war` | house | `who` declared war on that house, see the part `war` |
| `war_on` | house | That house declared war on the crew, for a tribute refused |
| `field_taken`, `field_held` | house | The house that won a field from another, or kept it, see the part `feuds` |
| `treachery` | house | That house was struck without a war. Nobody is named |
| `works` | house | `who` broke the manna works of a house, `""` if nobody can say |
| `party`, `party_won` | house | A house sent a party to where the crew is, the crew felled it |
| `ship_sent` | [name of the garden] | `who` loaded a ship for a friend |
| `ship_traded` | [name of the garden] | A trade with that garden is done. Nobody is named: it may have been agreed while nobody was here |
| `robbed` | house | A party took a load of manna |
| `squatters`, `stronghold` | nothing, house | `who` drove a camp out of the plateau, a house off its rock |
| `retaken` | house | The house is back on it, for nothing was built there |
| `fell`, `rose` | | A player died, and stands again |
| `vision` | the kind, as in `Data.VISIONS.time` | `who`: whoever knelt first |
| `wall` | the house | `who`: the last to strike the wall that stood on clay |
| `worm_slain` | | `who`: the last player who struck it, `""` if none did |
| `worm_ridden` | | Somebody climbed on |
| `giant_lost` | sub | Behemoth or Leviathan |
| `parry` | | |
| `felled` | kind of raider | `who` struck them down, `""` if it was nobody's blow |
| `fed` | | `who` fed the pilgrims of a shrine |
| `run_over` | [name of who was thrown] | `who`: the driver of the chariot, or the chariot's name when nobody had the reins |
| `chariot_bought` | [its name] | |
| `chariot_bitten` | [its name] | `who` is `""`. A serpent let its fire burn low |
| `eaten` | `""` | A serpent cast down a harvester that is no giant. `who`: its driver or `""` |
| `horn` | | Somebody sounded a ram's horn |
| `ripe` | gift | A forbidden fruit hangs. Only the gift is told |
| `ate` | gift, curse | Somebody ate it |
| `thrown` | name | `who` threw that friend |
| `smote` | name | `who` sent that friend flying with the jawbone, or turned it upon who struck. One for each friend, though one swing is one line on screen |
| `borne` | name | `who` seized that friend with the great eagle. Once for each pair within `Data.CARRY.rest` |
| `swung` | yaw | A jawbone was swung, whether it met anybody or not |
| `belled` | name | Bells came off that friend, and `who` had pinned them. Never told before, nor when they were one's own |
| `named` | kind, name | `who` was the first to name that kind of beast. Not told when the host puts a name right: then `Beasts` tells the chronicle, which rewrites its lines (`Chronicles.beast_renamed`) |
| `rested` | | The crew rested to the end |
| `season` | [spring, summer, autumn or winter] | The year turned. `who` is `""` |
| `flood` | | The first drop falls. `who` called for it at the table |
| `game` | race, derby, hide or contest | `who` has won it. One for each winner |
| `swallowed` | | A serpent swallowed them whole |
| `freed` | how | They came out of it again: `wound`, `horn`, `rider`, `slain`, or `land` when it let them go by itself |
| `called` | name | `who` called that friend forth or raised them where they fell. Their `rose` follows |
| `plague` | kind | A plague is over, answered or by itself. `who` did most against it, `""` if nobody did anything |
| `feast` | guests | `who` sat down at a table, as the last of so many |
| `dreamed` | | `who` dreamed of fat and lean years |
| `famine` | [both goods] | `who` is `""`. The lean years begin |
| `shaft` | | A shaft into the caverns is through. `who` struck the last blow |
| `cavein` | | Dug rock without a pillar came down |
| `scroll` | how many jars are open | `who` opened a sealed jar |
| `treasury` | | `who` opened the lost treasury |
| `friend_sold` | name | `who` sold that friend to the Tower of Babel, `""` if they went by themselves |
| `temple` | [how many stages stand] | Another stage of the temple stands. `who` is `""` |
| `commanded` | what it asks, in words | `who` carved a commandment, or gave one new words |

**A new happening**: a row in `Verses.ROWS` with a weight and at least three wordings, or a place in `Verses.QUIET`. `test_verses` asks for it. If it is worth a page, also in `Verses.GREAT`. Something to be said at once and not at dusk: weight 0 and `s.parts.chronicles.tell(key, who, data)`.
