<!-- from: scripts/report.gd scripts/client/menu.gd scripts/note.gd scripts/client/main.gd -->
# When something goes wrong

## Report it

1. Choose *Report* in the title menu. After a game that broke off, the next start offers it by itself.
2. Read what is in the report. Nothing has been sent yet.
3. Switch on *Add the save* if the problem has to do with your world. The names of your crew are in a save.
4. Choose *Save it and open GitHub*. Your folder opens with the file, your browser with the form. Say what happened and drag the file into the form.

You need an account on GitHub, and everybody can read what you write and attach there.

## What is in a report

- The log of the game: its version, your system, processor, graphics card and driver, which gardens were open, and what went wrong.
- Your settings.
- The last save you played, only if you switched it on.

The game takes out your user name, also in the names of folders, and every network address. It cannot know whether a player's name in the log tells who somebody is, so read it first.

## Where the files are

| | |
|---|---|
| Windows | `%APPDATA%\Godot\app_userdata\Industrial Messiah` |
| Linux | `~/.local/share/godot/app_userdata/Industrial Messiah` |
| Mac | `~/Library/Application Support/Godot/app_userdata/Industrial Messiah` |

Reports are in the folder `reports` there. In `logs` the log of the last game is `godot.log`, those of the four before have their time in the name.

A world that does not open: see [Settings and saves](settings.md).
