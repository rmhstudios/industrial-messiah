class_name CrossingLine
extends RefCounted
## The way between a host and a guest of a world online: through the crossing of the site, which passes their packets on and tells neither where the other is.
## Nobody's address leaves for another player, and nobody has to open a port. What it says and hears, byte by byte: docs/hosted-worlds.md in the repository of the site.

const WORD := "RMHX"
const SILENT := 2000; const CALL := 5000   ## ms without a word from the other side until we say again who we are, for our address may have changed, and between two calls of a host
const MUTE := 10000; const MUTED := 20000; const LINE := 5000; const ASK := 6000   ## ms until a host takes the crossing for silent, when it has never answered and later on, until the host answers on the line, and until he has called the crossing and there is one
## Tokens go as the letters they are.
static func packet(kind: String, token := "", port := -1) -> PackedByteArray:
	var b := (WORD + kind + token).to_ascii_buffer(); if port >= 0: b.append(port >> 8); b.append(port & 255)
	return b
## {kind, port} of what the crossing says, {} for anything else.
static func read(b: PackedByteArray) -> Dictionary:
	if b.size() < 5 or b.slice(0, 4).get_string_from_ascii() != WORD: return {}
	var k := char(b[4]); if not k in ["g", "l"]: return {kind = k, port = 0}
	return {kind = k, port = b[5] << 8 | b[6]} if b.size() >= 7 else {}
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
	var c: Dictionary; var enet: ENetConnection; var name_: Name_; var u := PacketPeerUDP.new(); var born := Time.get_ticks_msec(); var heard := 0; var _next := 0; var lines := {}   ## heard: when the crossing spoke last, 0 never. lines: port -> [when it began, when we spoke last, how often]
	func _init(crossing: Dictionary, game: ENetConnection) -> void: c = crossing; enet = game; name_ = Name_.new(c.host); u.bind(0, "0.0.0.0")
	## A new pass from the site. The one before runs out some day.
	func renew(crossing: Dictionary) -> void: var moved: bool = crossing.host != c.host; c = crossing; if moved: name_ = Name_.new(c.host); _next = 0
	## silent: ports of the guests who have said nothing for SILENT. Whose address has changed is heard again as soon as the crossing knows.
	func poll(silent := []) -> void:
		if not name_.ready(): return
		var now := Time.get_ticks_msec(); var well: bool = heard > 0 and now - heard < CALL + 1000 and silent.is_empty(); if now >= _next or not well and _next - now > 1000: _next = now + (CALL if well else 1000); _tell(CrossingLine.packet("H", c.token))
		while u.get_available_packet_count() > 0:
			var b := u.get_packet(); if u.get_packet_ip() != name_.ip or u.get_packet_port() != int(c.port): continue
			var q := CrossingLine.read(b); if q.is_empty(): continue
			heard = now; if q.kind != "l": continue
			_tell(CrossingLine.packet("L", "", q.port)); lines[q.port] = [now, 0, 0]
		for p: int in lines.keys():
			var l: Array = lines[p]; if now - l[0] > 30000 and not _there(p): lines.erase(p); continue
			if now - l[1] >= (60 if l[2] < 3 else 1000 if p in silent else 15000): l[1] = now; l[2] += 1; enet.socket_send(name_.ip, p, CrossingLine.packet("B", c.token))
	## We have called for long enough, and the crossing does not answer: nobody finds the way to us.
	func unheard() -> bool: return Time.get_ticks_msec() - (heard if heard else born) > (MUTED if heard else MUTE)
	func _tell(b: PackedByteArray) -> void: u.set_dest_address(name_.ip, c.port); u.put_packet(b)
	func _there(port: int) -> bool: return enet.get_peers().any(func(p: ENetPacketPeer): return p.is_active() and p.get_remote_port() == port)
	func close() -> void: u.close()

## A guest's way to the host. We ask for a line on a port of our own, say on the line who we are, and then the game goes on from that same port, for that is the
## one the crossing and our router know. `poll` it until it says how it went.
class Way:
	var peer: ENetMultiplayerPeer; var how := ""   ## how: "" while it is on its way, "line", or "none"
	var far := "away"   ## how far we got: "away", the crossing never said a word, "host", it waits for the host to call, "line", it gave us one
	var c := {}; var _t := Time.get_ticks_msec(); var _out: ENetMultiplayerPeer; var _due := 0
	var name_: Name_; var u := PacketPeerUDP.new(); var _asked := 0; var _port := 0; var _said := 0; var _line := 0; var _most := 0
	## patience: ms for all of it at most, for a try that somebody waits behind.
	func _init(crossing: Dictionary, patience := ASK + LINE) -> void:
		c = crossing; _most = patience; name_ = Name_.new(c.host); if u.bind(0, "0.0.0.0") != OK: _is(null, "none")
		_port = u.get_local_port()
	func poll() -> String:
		if how != "": return how
		var now := Time.get_ticks_msec(); if _out: return _is(_out, "line") if _here() else _is(null, "none") if now > _due else ""
		if not name_.ready() or _line == 0:
			if now - _t > mini(ASK, _most): return _is(null, "none")
			if name_.ip == "": return ""
		while _line == 0 and u.get_available_packet_count() > 0:
			var b := u.get_packet(); if u.get_packet_ip() != name_.ip: continue
			var q := CrossingLine.read(b); if q and q.kind == "w": far = "host"
			if q and q.kind == "g" and q.port > 0: _line = q.port; _asked = 0; far = "line"
		if now < _asked: return ""
		if _line == 0: _asked = now + 500; _tell(c.port, "G"); return ""
		if _said < 3: _said += 1; _asked = now + 30; _tell(_line, "B"); return ""
		u.close(); _due = mini(now + LINE, _t + _most); _out = ENetMultiplayerPeer.new(); if _out.create_client(name_.ip, _line, 0, 0, 0, _port) != OK: return _is(null, "none")
		_out.host.compress(ENetConnection.COMPRESS_RANGE_CODER); return ""
	## For a guest who is in and hears nothing: says again who we are, from the port the game goes on from, so that the crossing learns of a new address.
	func again() -> void:
		var now := Time.get_ticks_msec(); if now < _asked or peer == null or peer.host == null: return
		_asked = now + 1000; peer.host.socket_send(name_.ip, _line, CrossingLine.packet("B", c.token))
	func _tell(port: int, kind: String) -> void: u.set_dest_address(name_.ip, port); u.put_packet(CrossingLine.packet(kind, c.token))
	func _here() -> bool:
		if _out.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED: return false
		_out.poll(); return _out.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED
	func _is(p: ENetMultiplayerPeer, by: String) -> String:
		if _out and p == null: _out.close()
		u.close(); peer = p; how = by; return how
	func stop() -> void: if how == "": _is(null, "none")
