class_name Invite
extends RefCounted
## Addresses: what a host gives to friends, and what they type.

static func private(ip: String) -> bool: var n := ip.split("."); return ip.begins_with("10.") or ip.begins_with("192.168.") or n[0] == "172" and int(n[1]) in range(16, 32) or n[0] == "100" and int(n[1]) in range(64, 128)
## Shared by a provider between homes, or a VPN such as Tailscale.
static func shared(ip: String) -> bool: return private(ip) and ip.begins_with("100.")
## Neither this computer, nor "no address", nor Docker. The likeliest first: a VPN and what only exists inside this computer come last. Left out they
## would leave some with nothing, because Hyper-V can put the real network behind such a name.
static func home_addresses() -> Array:
	var made_up := []; for i in IP.get_local_interfaces(): if MADE_UP.any(func(m): return m in String(i.friendly).to_lower()): made_up.append_array(i.addresses)
	return likeliest(Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254.") and not a.begins_with("172.17.")), made_up)
const MADE_UP := ["virtual", "vethernet", "vmware", "vbox", "hyper-v", "docker", "wsl", "virbr"]
static func likeliest(l: Array, made_up: Array) -> Array:
	var r := []; for k in 3: r += l.filter(func(a): return (2 if a in made_up else 1 if shared(a) else 0) == k)
	return r

const PORTS := [1024, 65535]
static func port_ok(p: int) -> bool: return p >= PORTS[0] and p <= PORTS[1]
## What somebody typed or pasted, as [address, port]. Empty: that is no address. "host", "host:24545", "1.2.3.4", "[fe80::1]:24545", "fe80::1", with spaces or a slash around.
static func parse(t: String, port: int) -> Array:
	t = t.strip_edges(); if t.contains("://"): t = t.get_slice("://", 1)
	t = t.trim_suffix("/"); var host := t; var p := ""
	if t.begins_with("["):
		host = t.get_slice("]", 0).substr(1); p = t.get_slice("]", 1) if t.contains("]") else "?"
		if p != "" and not p.begins_with(":"): return []
	elif t.count(":") == 1: host = t.get_slice(":", 0); p = ":" + t.get_slice(":", 1)
	if p != "":
		p = p.substr(1).strip_edges(); if not p.is_valid_int() or int(p) < 1 or int(p) > PORTS[1]: return []
		port = int(p)
	host = host.strip_edges(); if host == "" or " " in host or "/" in host: return []
	return [host, port]
static func written(host: String, port: int) -> String: return ("[%s]:%d" if ":" in host else "%s:%d") % [host, port]

## Our address as the internet sees it, or "". Only somebody out there can say it. These two answer such questions (STUN, RFC 5389) for anybody's calls and
## games, and learn no more than that somebody asked. Waits for up to 2 s, so ask from a thread.
const MIRRORS := [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302]]; const COOKIE := 0x2112A442
static var enough := false   ## the session is over, nobody waits for it any more
static func outside(mirrors := MIRRORS) -> String:
	var ask := question(); var u := PacketPeerUDP.new(); if u.bind(0, "0.0.0.0") != OK: return ""
	for m in mirrors: var ip := IP.resolve_hostname(m[0], IP.TYPE_IPV4); if ip != "" and u.set_dest_address(ip, m[1]) == OK: u.put_packet(ask)
	var end := Time.get_ticks_msec() + 2000; var r := ""
	while r == "" and not enough and Time.get_ticks_msec() < end:
		if u.get_available_packet_count() > 0: r = answer(u.get_packet(), ask)
		else: OS.delay_msec(10)
	u.close(); return r
static func question() -> PackedByteArray: var b := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]); b.append_array(Crypto.new().generate_random_bytes(12)); return b
## The address in an answer to `ask`, else "".
static func answer(b: PackedByteArray, ask: PackedByteArray) -> String:
	if b.size() < 20 or b[0] != 1 or b[1] != 1 or b.slice(4, 20) != ask.slice(4, 20): return ""
	var i := 20
	while i + 4 <= b.size():
		var kind := b[i] << 8 | b[i + 1]; var n := b[i + 2] << 8 | b[i + 3]; if i + 4 + n > b.size(): return ""
		if kind in [0x0001, 0x0020] and n == 8 and b[i + 5] == 1:   # plain, or hidden from routers that rewrite every address they see
			var a := []; for k in 4: a.append(str(b[i + 8 + k] ^ (b[4 + k] if kind == 0x0020 else 0)))
			return ".".join(a)
		i += 4 + n + (-n & 3)
	return ""
