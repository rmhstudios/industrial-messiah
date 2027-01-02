# Interface and words

## Interface

Pages of an illuminated book, not a computer.

- **Paper carries, plum writes.** `UI.INK` is the paper and `UI.BONE` the ink: the names are older than the look. Coral marks what is chosen, and always carries dark letters.
- **Orange letters are a figure that matters**: the counter, money, a title. Use `UI.AMBER`. `UI.SPICE` and `UI.EYES` are too light to write with on paper: letters take `UI.SPICE_PEN` and `UI.EYES_PEN`. Disabled letters and the line round a field are `UI.FADED`. `tests/view/hues.gd` holds the pairs.
- Manna is grain in a hopper. The serpent is an arc that comes round the compass. Health is a tally of blocks. See `UI.Gauge`.
- **A thing is on screen only while it matters.** Health while hurt or armed, a key until it is known. F1 shows everything (`HUD.whole`). A new gauge or plate says when it matters, in `_show_known`.
- **Plates hang from the edges**, never float. News comes down from the top. The middle of the view stays free. While a window is open the plates step aside.
- **Letters.** Forum for titles and the words of the menu, the letters of the name of the game. Nunito for everything else. Nothing under 13. Letters straight on the garden have a pale edge.
- **Everything holds still** unless its value moves. Shaders move water, needle and grain (`shaders/gauge.gdshader`), scripts only pass new values. Plates (`plate.gdshader`) are one quad each. Buttons and cards are `UI.box`, one mesh each and sharp at every size.
- **Loading screens** are black with a white verse, a quiet clock underneath.
- Sounds are small wooden ticks, never beeps.

**Goods are told apart by shape, never by colour alone:** many share a colour, and some players see fewer. Each has its own drawing in `scripts/client/goods.gd`, a few large flat shapes that still read at 14 px, and `tests/view/goods.gd` fails for a good without one, or one whose shadow is nearly that of another. A new good: a row in `Data.ITEMS`, then its shapes under the same key, then look at it small and large.

`tools/shot.sh OUT 1600x900 ui` shows every situation and every window. `EXTRA="--hud x --only main,map --bg OUT/x.png"` takes a few of them over a picture, which is much quicker. Menu pictures come from `tools/blender/icons.py`, which reads the colours from `Mats`.

### Windows and letters

- **One frame.** `hud._fit` makes a window as large as its page wishes (`Page.size`, `Feature.page_size`) and its content needs, at most as large as there is room. Then the lists in scroll containers give way and scroll. Only what still does not fit is shrunk, and `tests/ui.sh` fails below 0.9 of the set size. So a page states a wish, not a height that must be.
- **Five sizes of letters:** `UI.NOTE` (15, the smallest), `TEXT`, `LEAD`, `TITLE`, `GREAT`. Colours are named in `ui.gd`. `tools/lint_ui.py` checks both. A figure across the whole picture may be larger and says `# sign`.

## Words on screen

How words are written, and which word is used for what: `docs/TEXT.md`. Here is which of them to leave out.

Most things need no explanation. Add words only when a player would otherwise get something wrong or miss it.

- **No eyebrows.** Do not put a small label above a title, a card or a line of text. `UI.caps` is for naming a group in a list, or a number that means nothing alone. Each use is listed in `HEADINGS` in `tools/lint_text.py`.
- **Do not restate.** If the name, icon, value or control already says it, leave the description `""`. This goes for buildings, technologies, settings, windows, tooltips and placeholders.
- **Do explain what cannot be guessed:** rates, limits, costs, side effects, where something must stand, what else it needs, and jargon such as SDFGI.
- **Put units on the value** ("260 m"), not in a sentence below it.
- **Prefer a control to an instruction.** The map has a *Charters* button, not a line that says where charters are.
- **Say it once.** A window does not repeat the tooltip. If only part of a description is useful there, set `panel` next to `desc` in `scripts/data/`.
- **Tutorial goals, warnings, empty states and errors stay.** They say what to do next. Keep them to one short sentence.
- **A good is always `UI.Chip.make(item)`.** It says its name to the mouse by itself, and `recipes` opens the book at it. So it needs no `tooltip_text`, in no window.
- **A joke or a line of lore is fine** in ranks and deeds. Research says what it gives.

| Element | Redundant | Better |
|---|---|---|
| Granaries (research) | More room in your stores. | *(empty)* |
| Bulwark | Raiders have to cut through it. | *(empty)* |
| View distance | Metres. | *(empty, the value reads "1600 m")* |
| Watching eye | Shoots raiders. Halos stop half the damage. | Halos stop half the damage. |
| Manna derrick | | Drains the manna under it, 36 a minute. Hums, and serpents can hear it. *(keep)* |
