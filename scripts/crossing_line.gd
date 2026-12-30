class_name CrossingLine
extends RefCounted
## How two players behind home routers find each other: the crossing of the site tells each where the other is seen from outside, and passes their packets on
## where that is not enough. What it says and hears, byte by byte: "Online worlds" in docs/NETWORKING.md. Nothing in here ever shows an address to a player.

const WORD := "RMHX"
const PUNCH := 1600   ## ms for the straight way through both routers. ENet calls again after half a second, and by then the host has opened his
const LINE := 5000    ## ms for the way through the crossing
const STRAIGHT := 4000; const ASK := 6000   ## ms for the addresses of the host's own network, and until the host has called the crossing
## Tokens go as the letters they are.
static func packet(kind: String, token := "", port := -1) -> PackedByteArray:
	var b := (WORD + kind + token).to_ascii_buffer(); if port >= 0: b.append(port >> 8); b.append(port & 255)
	return b
## {kind, port, at: [address, port] or []} of what the crossing says, {} for anything else.
static func read(b: PackedByteArray) -> Dictionary:
	if b.size() < 5 or b.slice(0, 4).get_string_from_ascii() != WORD: return {}
	var k := char(b[4]); if not k in ["g", "l"]: return {kind = k, port = 0, at = []}
	if b.size() < 8 or b.size() < 8 + b[7]: return {}
	return {kind = k, port = b[5] << 8 | b[6], at = place(b.slice(8, 8 + b[7]).get_string_from_ascii())}
## Only a bare address with a port: nobody can have us look up names.
static func place(t: String) -> Array: var q := Invite.parse(t, 0); return q if q and q[1] > 0 and String(q[0]).is_valid_ip_address() else []
static func sane(c: Variant) -> bool: return c is Dictionary and c.get("host") is String and c.host != "" and c.get("token") is String and c.token != "" and int(c.get("port", 0)) in range(1, 65536)

## The address of the crossing, looked up without anybody waiting.
class Name_:
	var ip := ""; var _q := -1
	func _init(host: String) -> void:
		if host.is_valid_ip_address(): ip = host
		else: _q = IP.resolve_hostname_queue_item(host, IP.TYPE_IPV4)
	func ready() -> bool:
		if ip == "" and _q >= 0 and IP.get_resolve_item_status(_q) != IP.RESOLVER_STATUS_WAITING: ip = IP.get_resolve_item_address(_q); IP.erase_resolve_item(_q); _q = -1
		return ip != ""

## The host's end: keeps the crossing told where he is, and answers for every guest who comes by there. `poll` it every frame.
class Host:
	var c: Dictionary; var enet: ENetConnection; var name_: Name_; var u := PacketPeerUDP.new(); var known := false; var _next := 0; var lines := {}   ## lines: port -> [when it began, when we spoke last, how often]
	func _init(crossing: Dictionary, game: ENetConnection) -> void: c = crossing; enet = game; name_ = Name_.new(c.host); u.bind(0, "0.0.0.0")
	func poll() -> void:
		if not name_.ready(): return
		var now := Time.get_ticks_msec(); if now >= _next: _next = now + (5000 if known else 1000); _tell(CrossingLine.packet("H", c.token)); enet.socket_send(name_.ip, c.port, CrossingLine.packet("S", c.token))
		while u.get_available_packet_count() > 0:
			var b := u.get_packet(); if u.get_packet_ip() != name_.ip or u.get_packet_port() != int(c.port): continue
			var q := CrossingLine.read(b); if q.is_empty(): continue
			known = true; if q.kind != "l": continue
			_tell(CrossingLine.packet("L", "", q.port)); lines[q.port] = [now, 0, 0]; if q.at: enet.socket_send(q.at[0], q.at[1], CrossingLine.packet("P"))
		for p: int in lines.keys():
			var l: Array = lines[p]; if now - l[0] > 30000 and not _there(p): lines.erase(p); continue
			if now - l[1] >= (60 if l[2] < 3 else 15000): l[1] = now; l[2] += 1; enet.socket_send(name_.ip, p, CrossingLine.packet("B", c.token))
	func _tell(b: PackedByteArray) -> void: u.set_dest_address(name_.ip, c.port); u.put_packet(b)
	func _there(port: int) -> bool: return enet.get_peers().any(func(p: ENetPacketPeer): return p.is_active() and p.get_remote_port() == port)
	func close() -> void: u.close()

## A guest's way to the host: everything at once that can go at once, and whatever answers first is the line. The addresses of the host's own network each on a
## port of their own, and on one port first the straight way through both routers, then the one through the crossing. `poll` it until it says how it went.
class Way:
	var peer: ENetMultiplayerPeer; var how := ""   ## how: "" while it is on its way, "home", "straight", "line", or "none"
	var c := {}; var _t := Time.get_ticks_msec(); var _home: Array[ENetMultiplayerPeer] = []; var _out: ENetMultiplayerPeer; var _via := ""; var _due := 0
	var name_: Name_; var u: PacketPeerUDP; var _asked := 0; var _port := 0; var _said := 0; var _line := 0; var _them := []; var _over := true
	func _init(direct: Array, crossing: Variant) -> void:
		for a in direct.slice(0, 6): var q := CrossingLine.place(str(a)); var p := _call(q[0], q[1], 0) if q else null; if p: _home.append(p)
		if CrossingLine.sane(crossing): c = crossing; name_ = Name_.new(c.host); u = PacketPeerUDP.new(); _over = u.bind(0, "0.0.0.0") != OK; _port = u.get_local_port()
	func _call(ip: String, port: int, from: int) -> ENetMultiplayerPeer:
		var p := ENetMultiplayerPeer.new(); if p.create_client(ip, port, 0, 0, 0, from) != OK: return null
		p.host.compress(ENetConnection.COMPRESS_RANGE_CODER); return p
	func poll() -> String:
		if how != "": return how
		var now := Time.get_ticks_msec(); if not _over: _across(now)
		if _here(_out): return _is(_out, _via)
		for p in _home: if _here(p): return _is(p, "home")
		if _over and (now - _t > STRAIGHT or _home.is_empty()): return _is(null, "none")
		return ""
	func _here(p: ENetMultiplayerPeer) -> bool:
		if p == null or p.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: return false
		p.poll(); return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	func _is(p: ENetMultiplayerPeer, by: String) -> String:
		for o in _home + [_out]: if o and o != p: o.close()
		if u: u.close()
		_over = true; peer = p; how = by; return how
	func _across(now: int) -> void:
		if _via == "line": if now > _due: _over = true; _out.close()
		if _via != "" and (_via == "line" or now <= _due): return
		if _via == "straight": _out.close(); _by_line(now); return
		if not name_.ready(): if now - _t > ASK: _over = true
		if name_.ip == "" or _over: return
		while _line == 0 and u.get_available_packet_count() > 0:
			var b := u.get_packet(); if u.get_packet_ip() != name_.ip: continue
			var q := CrossingLine.read(b); if q and q.kind == "g" and q.port > 0: _line = q.port; _them = q.at; _asked = 0
		if _line == 0:
			if now - _t > ASK: _over = true
			elif now >= _asked: _asked = now + 500; u.set_dest_address(name_.ip, c.port); u.put_packet(CrossingLine.packet("G", c.token))
			return
		if _said < 3:   # so that the crossing knows us there, should we need it
			if now >= _asked: _asked = now + 30; _said += 1; u.set_dest_address(name_.ip, _line); u.put_packet(CrossingLine.packet("B", c.token))
			return
		u.close(); if _them.is_empty(): _by_line(now); return
		_via = "straight"; _due = now + PUNCH; _out = _call(_them[0], _them[1], _port); if _out == null: _by_line(now)
	func _by_line(now: int) -> void: _via = "line"; _due = now + LINE; _out = _call(name_.ip, _line, _port); if _out == null: _over = true
	func stop() -> void: if how == "": _is(null, "none")
