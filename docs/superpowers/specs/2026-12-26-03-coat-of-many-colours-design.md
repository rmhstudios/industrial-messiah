# 3. Coat of Many Colours

**Goal.** Everybody can be told apart at a glance, and a robe can be dyed to match a wall, a lily or a friend. It comes first because hiding, blaming and carrying all need to know who is who.

**Approaches.** Separate models per part (many draws, breaks rule 6), recoloured textures (breaks one material), **one mesh with all the variants welded in, chosen per figure in the vertex shader** (chosen: no new draw, no new texture).

## Design

A look is ten bytes, `Look` in `scripts/look.gd`: skin 0-7, face 0-5, build 0-3, hair 0-7, hair colour 0-7, beard 0-3, robe r, g, b, trim 0-7. `Look.sane(bytes)` clamps anything, `Look.of(name)` makes a stable one from a name, so nobody who never opened the page looks like anybody else.

- **Build** scales the body: slim, plain, broad, stout. Height stays, so eyes, seats and blows fit everybody.
- **Hair and beards** are pieces in `tools/blender/people.py`, tagged so the shader folds away those not chosen. 7 cuts and bald, 3 beards and none.
- **Face**: brow, nose and jaw move within limits that keep the shape readable at 10 m.
- **Robe** takes any colour, but `Look.robe(color)` keeps it off black, off pure white and off the wrath pair (saturated red with near black trim), so that nobody can be mistaken for a raider or break the picture.
- Raiders, champions and guards keep their one look. First person sleeves show your robe.

**Choosing.** A page "Your likeness" in the main menu and in the pause menu, with a figure that turns, swatches and arrows. Saved in `Settings.profile.look`, sent on joining, changed at any time. Everyone sees it at once, kept by name in the world.

**Dyeing.** Hold K: the crosshair becomes a drop with the colour under it, taken from the finished picture around the centre (average of 9 by 9 pixels). Let go: your robe takes it, with a small splash. Free, no limit. On the title and in tests without a picture it takes the colour of the thing aimed at from its material. While you hold K on another player, their robe is what you sample.

## Numbers
Ten bytes each, sent once per change, at most twice a second. Dye reaches others within a round trip, yourself at once.

## Tests
`Look.sane` on random bytes, on empty, on too long. `Look.of` differs for 8 usual names. Robe never within the forbidden colours. A look survives save, load and reconnecting. Two clients see the same look (`tests/net.sh`). `tests/frames.sh` shows no slower frame. Screenshots: 8 people side by side, front and back.

**Not here.** Hats, paid or unlockable clothes, looks for guards.
