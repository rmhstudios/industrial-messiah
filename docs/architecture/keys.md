# Keys and controllers

**A key for the game itself**: one row in `Binds.ACTIONS` (`scripts/client/keys.gd`) and its name in `PlayerDeeds.command` (`scripts/client/player/deeds.gd`) or `HUD.command`. Never ask for a `KEY_`: the player may have chosen another. `Binds.action(event)` says what a key, mouse button or turn of the wheel is for, `Player.key(a)` and `Player.held(a)` whether it is down. Only what the player has changed is saved.

**A key for a feature**: one row in `Pad.EXTRA`, in the same commit as the feature, and its name in the feature's `command`. Nothing else: `Player`, `HUD`, the controller, hints with `{dye}` and the page *Keys* of the settings read the row, and the player can move it.

```gdscript
static var EXTRA := {
	dye = [KEY_U, "x", false, "Dye your robe"],  # U, or View + X. The fourth entry names it on the page, where the name itself reads badly
	tablets = [KEY_O, "l3", true],     # opens a window, so it also counts while another is open
	jawbone = [KEY_4, "swap", false],  # no button of its own: Y does it too, hints say Y
}
```

`Player.held("dye")` is true while it is held, and `released` says when that ends. A key that is only ever held goes into `Binds.HELD` too, so that nobody puts two keys on it. `test_features` fails for a key that another action has where both count, for a button that is taken, and for a row that no script in `scripts/client/features/` answers. A key without a feature does nothing, and its button under View still opens the map. Tests put rows of their own into `Pad.EXTRA`.

**Keys that can be changed** (`scripts/client/keys.gd`, `Binds`): the one table of what a key, a mouse button and the wheel do, with where each action counts (on foot, at a wheel or mount, both). An action has a first and an optional second code (`code(a, i)`, `codes(a)`); `SECOND` gives the preset second ones, which give way to whoever takes them. A mouse code is its `MouseButton`. `fits` keeps the wheel from what is held, and the left and right button from what the HUD does over windows. Menus, dragging and the map read the left button and the wheel directly. Ask `Binds.down("jump")` or `Player.key("jump")` for what is held and `Binds.action(event)` for a press, never `KEY_` itself: the player may have moved it. Two keys together go before one alone. A new action of the game's own is one row in `Binds.ACTIONS` and a branch in `PlayerInput.take_event` or `HUD._unhandled_input`. The controller keeps `Pad.MAP` as it is and exchanges buttons in front of it, one exchange table each for on foot, vehicles and View held. `settings.cfg` holds only what differs, in the sections `keys` (first), `keys2` (second, 0 for emptied) and `pad`, and leaves out what it does not know.
