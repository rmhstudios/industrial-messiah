# An always-on server

You do not need one to play together: any player can host from the menu, and the world is there while they play. A server is for a crew that wants to come and go at any hour, without anyone's router being opened.

- The Linux or Windows build is the server. It needs no graphics card. Everyone must have the same version of the game.
- While nobody is on it the world stands still: no raids, no thirst, no spice either. `--awake x` keeps it going.
- It saves every three minutes, when the last one leaves and when it is stopped.

## Start

```bash
./IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Erg"
```

Let UDP 24545 through the firewall, at the provider too. Players pick *Join a crew* and type the address. The same name goes on with the same world. `--fresh` starts a new one.

## Keep it running (Linux with systemd)

Put the game in `/opt/messiah`, make a user for it, and save this as `/etc/systemd/system/messiah.service`:

```ini
[Unit]
Description=Industrial Messiah
After=network-online.target

[Service]
User=messiah
WorkingDirectory=/opt/messiah
ExecStart=/opt/messiah/IndustrialMessiah.x86_64 --headless -- --server x --port 24545 --crew 1 --name "Our Erg"
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

```bash
sudo systemctl enable --now messiah
```

Worlds are in `~/.local/share/godot/app_userdata/Industrial Messiah/saves` of that user. Copy that folder to back them up. There is no password: whoever knows the address can join.
