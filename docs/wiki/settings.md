<!-- from: scripts/client/settings.gd scripts/client/sfx.gd scripts/client/features/captions.gd scripts/client/hud.gd scripts/client/windows/settings.gd scripts/client/keys_page.gd scripts/saves.gd scripts/sim/parts/tally.gd scripts/update.gd scripts/core.gd scripts/news.gd -->
# Settings and saves

Settings are in the title menu and the pause menu and are kept at once. This page also tells how worlds are saved, how you get an earlier one back, and how the game updates itself.

## Keys and buttons

*Settings*, *Keys* changes which key or controller button does what. See [Controls](controls.md#changing-keys-and-buttons).

## The menu in a world

Esc opens it, or Menu on a controller.

While you play alone, the world stands still as long as it is open, also in *Settings*, *Crew* and *Journal* and in what you only read there: *Deeds*, *Chronicles*, *Recipes*, *News* and *Wiki*. Every other window lets it go on, and so do these when you open them with their own key. A controller that comes loose opens the menu too.

A world that is open to others never stops, even while nobody else is in it. The title of the menu says which it is: *Paused* or *Menu*.

| | |
|---|---|
| *Return* | back into the garden |
| *Journal* | deeds, [news](controls.md#windows), the [wiki](controls.md#the-wiki-in-the-game), and the windows that have no place of their own: [chronicles](scapegoat-and-chronicle.md), [beasts](beasts.md), [tablets](tablets.md), [recipes](items-and-recipes.md#the-book-of-recipes), [commandments](commandments.md) once their tables stand, [chariots](chariots.md) once there are tracks, games on the [seventh day](seventh-day.md) |
| *Crew* | who is here, *Invite friends*, *Your likeness*, and the *World rules* for the host |
| *Settings* | this page |
| *Save now*, *Leave world*, *Quit to desktop* | Only the host has *Save now*. The other two save by themselves |

## Picture quality

- **Automatic** is the normal choice. While it loads, the game measures how fast your computer is. It picks the best preset that keeps up with your screen, between 30 and 120 pictures a second.
- If a large base becomes too heavy, Automatic goes one preset down at the next start. Now and then it tries a higher one again.
- **Potato, Low, Medium, High, Ultra** set many options at once.
- Changing one of those options by hand makes the preset *Custom* and turns Automatic off.

If the picture stutters, choose a lower preset first. If hardware ray tracing cannot run, its row says why. Texture detail and low latency change at the next start.

## Colours you can tell apart

Two rows in *Settings*, page *Game*. Both take effect at once, and each works by itself.

**Colours** has *Usual* and three sets for eyes that see red, green or blue poorly: *Red-blind*, *Green-blind*, *Blue-blind*. A set changes what tells things apart: what can and cannot be built, the lamps of the [golden track](chariots.md), the four [houses](houses-and-raids.md) on cloth and maps, the [kinds of buildings](staying-alive.md#what-the-map-shows) on the map, and the numbers for enough and too little.

**Patterns** says the same without colour:

| Where | What you see |
|---|---|
| What cannot be built or raised, and what is about to be taken down | broad slanting stripes |
| A signal lamp | dark level bands while it is held, plain while it is free |
| Too few goods or talents, too little power | *!* before the number |
| A pin below its low mark, above its high one | ▼, ▲ |
| On the maps | enemies and serpents are diamonds, harvesters squares, watchmen triangles, the crew stays round |
| Your buildings on the map, close up | machines a slanting line, power a cross, fields a dot, streams a level line, tracks an upright one |

| House | On its cloth and flags | Round its fields on the map |
|---|---|---|
| Hiddekel | level stripes | a double line |
| Gihon | upright stripes | dashes |
| Pison | chequers | long and short |
| Euphrates | spots | dots |

![The map with patterns: each field has a line of its own round it, and the legend shows which house has which](img/patterns.jpg)

## All settings

The page *Keys* is told of under [Controls](controls.md#changing-keys-and-buttons).

*Low latency* only shows with a graphics card that has it: NVIDIA on Windows and Linux, AMD on Windows.

<!-- data:settings -->

| Page | Option |  |
|---|---|---|
| Display | **Upscaling** | FSR 2.2 and MetalFX Temporal make thin lines shimmer. MetalFX needs a Mac. |
| Display | **Render scale** | Resolution of the 3D world before upscaling. Lower is faster. |
| Display | **Dynamic resolution** | Lowers render scale to hold the target frame rate. Always on with the automatic preset. |
| Display | **Target frame rate** | Only for dynamic resolution. |
| Display | **Frame generation** | More pictures from the same graphics card. Pauses while they cannot come evenly, mostly on fast screens. |
| Display | **Low latency** | Pictures follow your hand sooner. Changes with the next start, and rests while frame generation is on. |
| Display | **Frame rate limit** |  |
| Display | **V-Sync** |  |
| Display | **Window** |  |
| Display | **Edge smoothing** | Leave off with FSR 2.2, which already does it. TAA makes thin lines shimmer. |
| Display | **Limit to 15 fps in background** |  |
| Lighting | **Shadow quality** |  |
| Lighting | **Shadow distance** |  |
| Lighting | **Bounce light** | SDFGI looks best and costs the most. |
| Lighting | **Ambient occlusion** | Contact shadows in corners. |
| Lighting | **Screen reflections** |  |
| Lighting | **Glow** |  |
| Lighting | **Volumetric haze** | Light shafts through dust and storms. |
| Lighting | **Hardware ray tracing** |  |
| Lighting | **Rays per pixel** | Only for ray tracing. Half looks the same when standing still. |
| World | **View distance** |  |
| World | **Terrain detail** |  |
| World | **Model detail** |  |
| World | **Texture detail** | Full uses 55 MB more graphics memory. Changes with the next start. |
| World | **Living ground** | Footprints, tracks and serpent wakes. |
| World | **Plants and leaves** |  |
| World | **Grass distance** | The graphics card plants it, so a strong one can show much more. |
| World | **Dust density** |  |
| World | **Pilgrims** |  |
| World | **Soft particles** | Dust fades where it touches the ground. |
| World | **Goods distance** |  |
| World | **Small building distance** | Streams, partings of waters and walls. |
| World | **People distance** |  |
| World | **Painting** | Colours and lines of a painting. 0 leaves the bare picture. |
| World | **Paint texture** | Brush strokes over everything. Screen paints the whole picture, World the things themselves. |
| World | **Wiggling outlines** | Lines are drawn anew 8 times a second. Only on what is near, so nothing far away flashes. |
| World | **Fine brush strokes** | Only for paint texture on the screen. |
| Game | **Field of view** |  |
| Game | **Guide** | Next step, its marker, and a short word when a new gauge appears. |
| Game | **On screen** |  |
| Game | **First person on foot** |  |
| Game | **First person in vehicles** |  |
| Game | **Always see yourself in third person** | The camera comes closer when something is between you and it. Off: it stays back. |
| Game | **Compass turns with you** |  |
| Game | **Map turns with you** |  |
| Controls | **Mouse sensitivity** |  |
| Controls | **Mouse, up and down** |  |
| Controls | **Invert look** |  |
| Controls | **Run** | Press: until you stop or press it again. |
| Controls | **Kneel** |  |
| Controls | **Dig** | Press: until you press again, walk off or are hit. |
| Controls | **Guard** | Press: until you press again, strike, dash or put the blade away. |
| Controls | **Stick sensitivity** |  |
| Controls | **Stick, up and down** |  |
| Controls | **Invert stick look** |  |
| Controls | **Stick dead zone** | Raise it if the view drifts by itself. |
| Controls | **Vibration** |  |
| Controls | **Button labels** |  |
| Game | **Pranks** | Friends may carry you, throw you and worse. Off: nobody can, and you cannot either. |
| Game | **Entrance scenes** |  |
| Game | **Blades** | Friends may fight you, and you them. |
| Game | **Discord status** |  |
| Game | **Automatic updates** | 50 to 450 MB each. A new version takes over with the next start. |
| Game | **Send crash reports** | The error, your system and graphics card go to RMH Studios. No names, no account. |
| Game | **Send play statistics** | How long you played, how smoothly, and the steps of the guide go to RMH Studios. No names, no account. |
| Game | **Camera shake** |  |
| Game | **Slow blows** | Time slows for a moment when a sword lands. |
| Game | **Drawn movement** | Poses change 12 times a second, like in a painted film. Off: as often as the picture. |
| Game | **Interface size** |  |
| Game | **Colours** |  |
| Game | **Patterns** | On house cloth, signal lamps, the maps and what cannot be built, so that colour never speaks alone. |
| Game | **Show performance** |  |
| Game | **Developer console** | The key left of 1 opens it. |
| Sound | **Master volume** |  |
| Sound | **Music** |  |
| Sound | **Effects** |  |
| Sound | **Captions** | Names the sounds that warn you, and where they come from. |
| Sound | **Mute in background** | You still hear the voices of your crew. |
| Sound | **Voice chat** | Hold N to talk. An open microphone needs headphones, or the others hear themselves. |
| Sound | **Voices** |  |
| Sound | **Microphone** |  |
| Sound | **Tongue of angels** | The crew hears a heavenly tongue in your voice. Your words never leave this machine. |

<!-- /data -->

**Captions** show up to three lines above your health: serpents, war horns and ram's horns, ravens and lions, locusts, bells, shots, things that burst and thunder. An arrow points to where it came from as you look now, a ring means everywhere or right beside you.

How hard the world is, pranks, plagues and who may eat the forbidden fruit are rules of the world, not settings. The host changes them in the pause menu under *Crew, World rules*. See [Multiplayer](multiplayer.md).

## Saves

- The host's computer keeps the world. It saves every minute and when you leave or quit. If it cannot save when you close the window, it says so, and only closes when you close it again. The host can also save from the pause menu.
- A [raid](houses-and-raids.md) goes on where it stood when you open the world again, and so do parties of raiders. You wake at your bed, and what you carried is in the stores.
- An [online world](multiplayer.md#your-online-world) is saved on the website instead. The game keeps its last ten saves there.
- *Continue* lists your worlds with a picture of what you saw last there. *Go* opens one.
- *Sort by* puts the last played, last opened, newest or longest played first, or goes by name. Drag a world up or down to make an order of your own. With a controller, press the dots at the left, move it, and press again.
- *…* opens the page of a world: how long it was played, its day, rank and buildings, how far its guide has come, and what each player has done there. If an older version saved the world last, the counts begin with its next save.
- There you can also rename the world, duplicate it, or delete it with all its earlier saves. The game asks before it deletes. On this computer the files go to the bin of your system, if it has one. A name may have any letters and signs.
- *Export* writes a world into a file you can give away. *Import* makes such a file a world of yours. You can also drop files on the window. To import it you need the same version of the game or a newer one.
- A new world never replaces an old one, even with the same name.
- Deeds, looks and settings belong to your computer, not to a world.

### Your worlds on your account

Sign in with RMH Studios, and your worlds are kept on your account too. You then find them under *Continue* on every computer where you sign in.

- You can have as many worlds there as you like. When you sign in, the ones on your computer go there by themselves.
- Every save goes to your computer first and to your account right after, while you play on. The save of every minute goes there every 3 minutes. Without the internet it goes there later.
- To keep a world off your account, choose *…* and *Remove from account*. It stays on your computer. *Upload to account* brings it back there.
- If somebody else signs in on your computer, your worlds do not go to their account by themselves.
- If you played one world on two computers without the internet, *Continue* shows *Played on two computers*. *Choose* lets you go on with one of them. The other one is kept under *Earlier saves*.
- The account also keeps earlier saves of each world, among them the last one from each of the three latest versions you played.
- A dedicated server keeps its world to itself.

### Going back to an earlier copy

1. In the title menu choose *Continue*.
2. Choose *…* beside the world, then *Earlier saves*.
3. Choose *Go* beside the save.

The game keeps the last 4 copies, the last one of each of the 6 latest hours and of the 7 latest days you played. The save you replace is kept as well, so you can change your mind.

- If a save is damaged or missing, the newest good copy opens and the game says so.
- If your version of the game cannot open a save that is not damaged, that save is kept for good, and the newest copy it can open is used. The game says so.
- If the file of your settings is damaged, the game goes on with an older copy of it, or with new settings if there is none, and says so in the title menu.
- If a save is damaged only here and there, the world opens and the damaged things, such as a building or a vehicle, are gone. The game says so, and the save as it was stays for good among the earlier saves.
- If a number in the world goes wrong, such as your talents or a stored amount, it goes back to what it was at the last save, and the game says so.
- After an update the world as it was before is kept as a copy.
- After a fault inside the game it goes on and says so. The last save from before the fault is kept as a copy, in case the world has suffered.
- A world saved by a newer version does not open in an older one.

## Updates

The game asks GitHub for the newest numbered version and loads it while you play. It takes over at the next start. *Update to* in the title menu does it at once. With friends in your game it loads slowly, so that the line stays free.

- *Settings*, *Game*, *Automatic updates* turns this off. Then nothing is asked.
- *Get* in the title menu instead of *Update to* means that the game cannot replace itself, and opens the page to download from. Put the game into a folder that you may write to. On a Mac, pull the app out of the disk image into *Applications*.
- *What's new* in the title menu tells what the last versions changed.
- On Steam, Steam does the updating.

## What you need

| | |
|---|---|
| Windows, Linux | a graphics card with Vulkan 1.2 |
| Mac | Apple silicon and macOS 13 or newer |
| Hardware ray tracing | RTX 20, RX 6000, Arc or newer, or any Apple chip |

Ray tracing is optional.

[All pages](README.md) · [Controls](controls.md) · [Multiplayer](multiplayer.md) · [Getting started](getting-started.md)
