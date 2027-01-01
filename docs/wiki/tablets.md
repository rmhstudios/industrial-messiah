<!-- from: scripts/client/shelf.gd scripts/sim/parts/tablets.gd scripts/sim/pattern.gd scripts/client/features/tablets.gd scripts/sim/parts/plans.gd scripts/client/features/plans.gd Data.TABLET Data.TABLET_NOT Data.PLAN -->
# Tablets

A tablet keeps the pattern of something you built, so that you can lay it again in one go. Press **O** to open the page. It has two tabs: *This garden*, the list the whole crew shares, and [*Your shelf*](#your-shelf), your own tablets for every garden. *Search* finds by name, on the shelf also by folder.

## Carving

1. On *This garden*, press *Carve new*. You look [from above](controls.md#from-above) and can fly to the place.
2. Hold the left mouse button and draw a frame over what you want. A short press of the right mouse button or Esc ends it. Held, the right button turns the view.
3. Give it a name.

![A frame drawn over machines from above](img/carve.jpg)

- A frame is at most 32 × 32 tiles and holds 1,024 pieces, no further than 110 m from you.
- It takes everything that lies wholly inside, with recipes, chosen items, [tiers](tiers.md) and what a wellhouse keeps back. It does not take the goods.
- Carving costs nothing. The list holds 40 tablets.

These are left out: garden temple, cottage, Colossus, golden tracks, signal lamps, chariot stops, the [temple of Solomon](temple.md), the harbour, the hatches of the gopher ark, and shafts, pillars and hoists.

## Your shelf

Your shelf is kept on your own computer and goes with you into every garden. It holds 400 tablets.

| To get one there | |
|---|---|
| *Keep* on a tablet of this garden | a copy goes into the folder you opened last on your shelf, or into none. It reads *Kept* while the very same is there |
| *Paste* with *Your shelf* open | the text on your clipboard becomes a tablet there |

| On your shelf | |
|---|---|
| *Lay* | hangs it. If this garden lacks it, it is carved here first |
| *Carve here* | puts it into this garden's list. It reads *In this garden* while the very same is there |
| *Move* | into a folder, out of one, or into a *New folder*. A folder with nothing in it is gone |
| *Copy text* | [to send it](#sharing) |
| *Erase* | press twice. It is gone from your computer, not from any garden |
| Its name | click it, type, press Enter |

The buttons above the list open one folder, or *All*.

Each tablet is a text file, the same text *Copy text* gives, so you can hand files round and drop them in. A folder is a folder, one deep. Open the shelf again to see what you dropped in. A file that cannot be read as a tablet is left alone.

| System | Folder |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Industrial Messiah\tablets` |
| Linux | `~/.local/share/godot/app_userdata/Industrial Messiah/tablets` |
| macOS | `~/Library/Application Support/Godot/app_userdata/Industrial Messiah/tablets` |

## Laying

1. Choose a tablet in the list. You have to stand on the ground, not in a vehicle and not on the [Behemoth](behemoth-village.md).
2. You look [from above](controls.md#from-above), and its shape hangs at the mouse pointer. **R** turns it, **Z** mirrors it. **Tab** goes back to your own eyes with it.
3. The left mouse button lays it, up to 110 m from you (further for a [scribe](callings.md)). A short press of the right mouse button or Esc ends it. **Q** lays it [as a plan](#as-a-plan) instead.

- Laid at once, it costs what its pieces cost one by one, at their tiers. The card shows the sum. If the stores lack even what the first tier of everything costs, nothing is laid.
- A tier you have not learned is laid lower. If the stores cannot pay for every higher tier, the card says how many are laid a tier lower: the first pieces laid get the higher tier, as long as the goods last.
- A building that stands there already, in any tier, is skipped.
- Red pieces cannot stand there, because the place is taken or the [research](research.md) is missing. They are left out and cost nothing.
- A piece that already stands there in the same way is skipped and costs nothing. So you can lay a tablet over a base that was damaged and get what is missing.
- A stream that is there already is never replaced.
- For 20 seconds (longer for a [scribe](callings.md)) the page shows a button that takes your last laying back. You get the full price and all goods, also for tiers you raised with the trowel since.

## As a plan

Press **Q** (controller: D-pad right) while the tablet hangs, then lay it. Stores that are too empty are no obstacle: nothing is paid yet. **Q** again lays it at once.

![A house and forges laid as a plan, half built. The rest hangs as light, one stream red](img/plan.jpg)

- The pieces still to come hang as light for everybody. Each goes up by itself as soon as the stores have what it costs, wherever you all are.
- All plans together put up 2 pieces a second. At most 8 plans are built at a time.
- Floors, walls and roofs go first. Then comes what you chose to go first, then the rest.
- What comes earlier keeps its goods. A later piece only takes what no earlier one still waits for.
- A piece is paid when it goes up, at the highest tier you have learned by then, up to the carved one.
- Red pieces in the hanging shape are left out of the plan. A piece whose place is taken later turns red, waits and is tried again every 10 seconds.
- Undo and *Take back* do not reach plans.
- Plans are saved with the world.

While plans are being built, the tablets page lists them on top, with how many pieces stand and which goods the rest still lacks. Anybody may use the buttons:

| Button | What it does |
|---|---|
| *Nothing first*, *… first* | chooses the kind of building that goes before the others |
| *Move up* | puts the plan before the one above it, so it gets goods first |
| *Hold*, *Go on* | stops the plan, lets it go on |
| *Give up* | press twice. What stands stays, the rest is gone |

## The stone in your hands

*Take it up* puts the tablet into your hands as a stone. You can carry it to the place and lay it from there.

| Button | What it does |
|---|---|
| Left mouse | Lays it |
| Right mouse | Puts it down |
| E | Gives it to a friend within 2.6 m |

Drawing another weapon or getting into something puts it down as well.

The stone breaks if you land too hard, fall in a fight, are thrown or are struck with a jawbone. Everybody reads who broke it. The pattern stays in the list and can still be laid. To mend the stone, press *Carve the stone again* and stay on your knees for 5 seconds.

## Sharing

*Copy text* puts a tablet on your clipboard as text that you can send to anybody. *Paste* makes a tablet of such a text, in any garden or on [your shelf](#your-shelf). You can also pass the [files of your shelf](#your-shelf) around. Pieces that your version of the game does not know are left out. A version of the game without tiers leaves out what has one.

A tablet can go into the next garden aboard the [gopher ark](flood.md).

## Changing and erasing

In this garden's list only who carved a tablet and the host may change or erase it. On a [server](multiplayer.md) anybody who has played there for an hour may while its carver is away.

- **Rename:** click the name, type, press Enter.
- **Redraw:** draw a new frame, as for [carving](#carving). The tablet keeps its name and gets the new pattern. A short press of the right mouse button or Esc leaves the old one. What is being laid already goes on with the old pattern, and a tablet that hangs at somebody's pointer is let go.
- **Erase:** press twice.

[All pages](README.md) · [Factory](factory.md) · [Buildings](buildings.md) · [Flood](flood.md)
