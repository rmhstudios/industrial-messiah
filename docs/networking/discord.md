# Discord

`native/src/discord.rs` owns the pipe to the Discord app on its own thread. `scripts/client/discord.gd` decides what to say. No SDK, and no invitations: Discord only opens those to approved applications.

| Line | Says |
|---|---|
| First | what you do and where, then the most pressing trouble: a serpent close by, a raid, a whirlwind. `doing()`, `danger()`, `place()` |
| Second | rank and the way to the next one, crew size when others can join. `rank()` |
| Over the large picture | the garden from the second on, manna taken, buildings, streams, harvesters, talents. `works()` |
| Over the small picture | the vehicle's hopper, the pack, the machine or building in hand, raids won |

`doing()` goes from the most to the least urgent, first match wins. A new vehicle, window or activity needs a line there and one in `status()` of `tests/client_bot.gd`. Work counts for 12 s after the last move and windows after 2.5 s, so the text stays calm. `tests/discord.sh` takes a real game through every situation, beside a stand-in for the app.

**Setting it up.** The game's application lives at <https://discord.com/developers/applications>. Its name is what Discord shows after "Playing". Its *Application ID* is in `project.godot` under `discord/application_id`. The ID is public, it is not a key. Without one the feature and its setting are hidden. `MESSIAH_DISCORD_ID` overrides it for tests. The pictures come from `docs/discord/` and `assets/icons/` on `main`, so a renamed file there breaks the status of released builds.
