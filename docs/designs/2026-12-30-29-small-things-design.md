# 29. Seven things that make it easier, or worth telling

**Status.** Agreed, all seven. Each is small and stands by itself.

**The ledger.** A page of the stores (I), not a window more. For each good: made and used a minute over the last minute and the last ten, what is in the stores, and a line of the last ten minutes. A row that loses is marked. Open a row: which machines make it, how many of them stand still and for which of the reasons their signs show, and *Show* leads to the nearest by the marker of the guide. Counted in Rust where goods are made and taken (`factory.rs`), sent once a second and only to whoever has the page open. Talents and power are rows like the others.

**Keys that can be changed.** Settings, *Keys*: every action with its key, click and press the new one. Two actions on one key in the same situation are shown and not allowed, with an offer to swap. Escape, the mouse and the console's key stay. *As it was* for one and for all. All hints read the key from the same table (`UI.Keys`, `{action}`), so no text names a letter by itself: find those that do. A key is its place on the keyboard as now. The pad gets the same page. One table of actions for keyboard and pad.

**Take one like it.** Middle mouse on a thing: it is in your hand, with tier, turn, recipe or filter. On empty ground the last one again. Not known or not affordable: it says so, as the menu does. It sets what is built, it takes nothing.

**Take it back.** Ctrl + Z, ten steps, each of one hand's own deeds: what was built, a line, a tablet, raised, dismantled. The host does it by the same rules as anything built: goods are paid and given back in full if nothing happened to it meanwhile, otherwise it says what cannot come back. Goods that were in a machine return to it from the stores as far as they are there. Dismantled by raiders is not a deed.

**Look here.** Hold a key, point, let go: a light stands there for 8 s, in the colour of whoever sent it, with their name and what it is (a chest, a raider, a machine that waits for plates). It is on the map as well. One for each person, three in ten seconds at most. Over walls, but no further than one can see. An enemy that is pointed at keeps it while it moves. In a keep it does not show what the sender does not see.

**Keep the keep.** When a captain has fallen, the altar asks the one who struck last and the crew has 60 s to say otherwise (a vote, as for the seventh day): **let it fall** (as designed: ground and ore are free) or **let it stand**. A keep that stands is a place of yours: its gates open for you, fires burn, no enemy rises there while a bed or any machine of yours is in it, and one may build on its floors and in its court, not on its walls. Ore under it stays closed. Its walls hold raiders off, but a raid never goes there: it is no second base to defend. It can still be made to fall later, at the altar, when what you built in it is gone. Captains called back at the altar fight in it as before, and hurt no building.

**Spoils of kings.** Each captain leaves one thing for the home, once for the crew, built for nothing and movable: **Og's bed**, four sleep in it; **the veils of Agag**, three lengths to hang, they move as cloth does; **the antlers of Nimrod** above a door, with a hook for each weapon that is not carried; **the anvil of Tubal-cain**, which rings when somebody makes something at the shop. The crooked serpent's skin, forty metres, to lay out where there is room. Nothing of it makes anything stronger. Pilgrims stop before them.

## Tests

Ledger: a line of known speed reads within 5 %, closed it costs nothing. Keys: every action on another key, all hints follow, a file of settings from before loads. Undo: built and taken back a hundred times in every order nobody has gained, and two people who undo the same thing. Marks: crowded, over a bad line. A keep that stands is saved, loaded, carried through a flood as a memory only, and built in with 500 machines at no more frames than elsewhere.
