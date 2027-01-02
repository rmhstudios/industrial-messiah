# Windows and HUD

**A window of the HUD** is a `Page` (`scripts/client/windows/page.gd`), one file each, named in `HUD.WINDOWS`, and the hud makes one of each when it is ready. `draw` fills it, `size` says afterwards how big it is, `key` when a kept one is out of date, `slot` which of its tabs it is, `back` that it leads back, `keeps` that it stays when closed. What one window alone needs lives in its page (`hud.pages.market.tab`), what several windows or features use stays on the hud. A page that holds a lambda of its own in a variable is never let go. The settings are also the main menu's: it makes that page alone and calls `build`. Any tab without a page is the window of the feature of that name.

**A window** that belongs to no feature: a file in `scripts/client/windows/` that extends `Page`, and its row in `HUD.WINDOWS`. One that turns with the shoulder buttons also stands in `HUD.ORDER`, one that leads back in `HUD.UP`.

**Something over a window.** What lies on top of an open window goes into `hud.over`. Escape and B take it away first, and the controller moves through it meanwhile.

**Beside the gauges**: add to `hud.vitals`, the row on the sill, and set `hud.keep_vitals` while it is to be seen, for new players have no gauges yet.

**News that can be read again.** Whatever `HUD.toast`, `prophecy` or `achievement` shows goes into `Tidings.lines` too. A toast about a place names it: `toast(text, kind, peer, at)`, and the line then leads there.

**Large warnings.** `Sim.warn(code, about, peer, at)` tells of a danger by a code and what it is about, never by a sentence. `scripts/client/warning.gd` has the words: with `big` they stand large under the lintel, without it at the side. A new one gets a row there.

**Captions.** A sound that warns needs a row in `Sfx.CAPTIONS`. `Sfx.play` tells `heard` of it, also with the sound off, and the feature `captions` shows it.

**Pictures without a hitch.** `features/chronicles.gd` turns a great moment into a page: the gauges are not drawn for one frame, a small viewport sees that frame one later, `texture_get_data_async` fetches it, a worker makes the picture. Its class `Press` does this for any viewport. Never call `get_image()` during play, it waits for the graphics card.

## The menu and artwork

**No world runs behind the menu.** It is a painting (`shaders/title.gdshader`) with 3D switched off, so it is there at once. Meanwhile `Ahead` reads the files of the game, one at a time. *Your likeness* stands on a `Booth`: figures, sky and light, nothing else. From the menu a world comes up in steps (`World.up`) so that the window never stops answering: `Net.hold` keeps messages in order until it stands, and our own simulation waits. Put `if soft: await _next` between long parts of `setup`. Bots, films and `--host` build it in one go.

In a world for artwork (`World.title`, `tools/trailer/still.gd`) features are there and may show things, but are never asked for a target, a key or a window and get no input. Hang controls on `w.hud`, which is hidden there.
