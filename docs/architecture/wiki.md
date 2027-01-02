# The wiki in the game

`Wiki` (`scripts/wiki.gd`) reads `docs/wiki` itself: `page` cuts a page into blocks, `search` looks through all of them, `about(kind, what)` says which page and heading tell of a thing. It knows no nodes. `WikiView` draws the blocks, in the window of the feature `wiki` and on the title screen. The heading that was asked for is made first and shown, what stands above it follows out of sight, a few milliseconds in each frame.

Godot does not export Markdown. `addons/wiki` puts the pages and their pictures into every build, the pictures as WebP of at most 960 pixels under their old names, about 9 MB. `tools/ci/pck.py has` fails if they are missing.

A page needs nothing to appear, only its row in `docs/wiki/README.md`. **A new building, window or creature** gets a row in the tables on top of `scripts/wiki.gd`, so that F4 finds its page. `tools/lint_wiki.py` fails for a building without one and for a place that is gone. Markdown that no page has used yet needs a case in `Wiki.parse`.
