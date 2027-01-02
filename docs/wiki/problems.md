<!-- from: scripts/report.gd scripts/tell.gd scripts/client/smooth.gd scripts/client/menu.gd scripts/client/windows/problem.gd scripts/note.gd scripts/client/main.gd -->
# When something goes wrong

## Report it

1. Choose *Report* in the title menu, or *Report a problem* in the menu while you play. After a game that broke off, the next start offers it by itself, unless you let crash reports be sent.
2. Read what is in the report. Nothing has been sent yet.
3. Switch on *Add the save* if the problem has to do with your world. While you play, your own world is saved for it as it is at that moment. In somebody else's world only they can add it. The names of your crew are in a save.
4. Choose *Save it and open GitHub*. Your folder opens with the file, your browser with the form. Say what happened and drag the file into the form.

You need an account on GitHub, and everybody can read what you write and attach there.

## What is in a report

- The log of the game: its version, your system, processor, graphics card and driver, which gardens were open, and what went wrong.
- Your settings.
- The save of the world you are in, or in the title menu of the last one you played, only if you switched it on.

The game takes out your user name, also in the names of folders, and every network address. It cannot know whether a player's name in the log tells who somebody is, so read it first.

## Crash reports and play statistics

*Settings*, *Game* has a switch for each. Both are off until you turn them on. After the first game that broke off you are asked once about crash reports, and can read the report before you answer.

| Switch | What goes to RMH Studios |
|---|---|
| *Send crash reports* | After a game that broke off, or one with errors: the version of the game, your system, processor, graphics card, driver and preset, how long the game ran, and the errors with the places in the game's code |
| *Send play statistics* | After a game of at least a minute, for each garden: the version of the game, your system and preset, how many minutes you played, the average frame rate and that of the slowest 1 in 100 pictures, how many played together, which garden it was, and which steps of the guide were finished after how much playing time. The steps come only from the computer that runs the world |

Neither has your name, your account, an address, or the name of a world. Nothing links two of them. The log says what was sent, word for word.

They go out while you are in the title menu. What could not be sent waits in the folder `unsent`, at most ten of each, and is thrown away when you turn the switch off. Crash reports are deleted after 90 days, statistics after 400.

## Where the files are

| | |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Industrial Messiah` |
| Linux | `~/.local/share/godot/app_userdata/Industrial Messiah` |
| Mac | `~/Library/Application Support/Godot/app_userdata/Industrial Messiah` |

Reports are in the folder `reports` there. In `logs` the log of the last game is `godot.log`, those of the four before have their time in the name.

A world that does not open: see [Settings and saves](settings.md).
