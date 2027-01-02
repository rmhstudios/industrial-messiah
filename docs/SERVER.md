# An always-on server

You do not need one to play together, nor to come and go at any hour: an [online world](wiki/multiplayer.md#start-a-world-online) runs on the computer of whoever is in it, and anybody signed in with RMH Studios can start one. A server is for a crew that wants its world on a machine of its own, on a network without the internet, or without accounts.

- The Linux or Windows build is the server. It needs no graphics card. On Windows take the zip, the file *for updates: windows.zip* on the Releases page: the single exe starts itself again the first time, and whatever watches over it would believe it has ended. Everyone must have the same version of the game.
- While nobody is on it the world stands still: no raids, no manna either. `--awake x` keeps it going.
- It saves every three minutes, when the last one leaves and when it is stopped.
- Its log says when it started, who joined and left, when it has saved, rests and goes on, and whom it turned away and why. The times are UTC. No addresses are in it.

## Start

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Garden"
```

Let UDP 24545 through the firewall, at the provider too. Players pick *Worlds* in the title menu and type the address there, or behind *By address* if they are signed in. `--crew 1` begins with the numbers for a group. With `--crew 0` the world begins with those for one person and grows once a second one has played in it for an hour. The same name goes on with the same world. `--fresh` starts a new one.

Set a password, or whoever finds the address can join: `--password "..."`, or the environment variable `MESSIAH_PASSWORD`, which other users of that machine cannot see in the list of programs. Players enter it below the address. It is never sent, only a proof that they know it. The rest of the traffic is not encrypted, so do not reuse one that matters.

## Command it from the game

Give the server a word of its own, long and random, with `--rcon "..."` or the environment variable `MESSIAH_RCON`. Without one nobody can. Join, open the console with the key left of 1, and:

```
rcon_password "the word"
rcon status
rcon kick Asher
rcon say Back in five minutes
rcon save
```

The word never crosses the line. After five wrong ones that player and their address wait a minute.

What the server runs by itself for every world stands in `cfg/server.cfg`, beside the folder `saves`: one command a line, for example `sv_plagues 0`. All of them: [the console](wiki/console.md).

## Keep it running (Linux with systemd)

Put the game in `/opt/messiah`, make a user for it, and save this as `/etc/systemd/system/messiah.service`:

```ini
[Unit]
Description=Industrial Messiah
After=network-online.target

[Service]
Environment="MESSIAH_PASSWORD=choose your own"
User=messiah
WorkingDirectory=/opt/messiah
ExecStart=/opt/messiah/IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Garden"
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl enable --now messiah
```

Worlds are in `~/.local/share/godot/app_userdata/Industrial Messiah/saves` of that user. Copy that folder to back them up.

## A new version

With `--update x` the server sees to it by itself: add it at the end of `ExecStart`. It asks GitHub every hour for a newer numbered version and loads it beside the game. As soon as it is there and nobody has been on the server for ten seconds, it saves, changes over and goes on with the same world. While somebody plays it waits, for days if need be. Each step is one line in the log.

- The folder has to belong to the user the server runs as, or it can only tell you that there is a newer one: `sudo chown -R messiah /opt/messiah`.
- On Linux the process stays the same, with its PID, so systemd notices nothing. On Windows another one goes on in its place.
- If a second game or server runs from the same folder, neither changes over, and the log says that it waits. Give each its own.

By hand: stop the server, put the new build over the old one, start it again.

The players need the new version too, and their games fetch it by themselves. Whoever has another one is told which the server runs.

An older version refuses a world that a newer one has saved, and leaves it as it is. To go back, stop the server and put the last save from before the change in its place. It is the newest one with `-keep` in its name:

```bash
cd ~/.local/share/godot/app_userdata/Industrial\ Messiah/saves
```

```bash
ls -l "backups/Our Garden"
```

```bash
cp "backups/Our Garden/TIME-keep.sav" "Our Garden.sav"
```

What was built since then is not in it, so keep a copy of the newer file.
