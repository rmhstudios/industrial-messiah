class_name Invite
extends RefCounted
## Addresses for invitations. See "Discord" in docs/NETWORKING.md.

static func private(ip: String) -> bool: var n := ip.split("."); return ip.begins_with("10.") or ip.begins_with("192.168.") or n[0] == "172" and int(n[1]) in range(16, 32) or n[0] == "100" and int(n[1]) in range(64, 128)
static func home_addresses() -> Array: return Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254.") and not a.begins_with("172.17."))   # neither this computer, nor "no address", nor Docker
## Comes from outside, so nothing but addresses gets through.
static func read(t: String) -> Array:
	var r := []; for a in t.left(128).split(";", false): if a.count(":") == 1 and a.get_slice(":", 0).count(".") == 3 and a.get_slice(":", 0).is_valid_ip_address() and a.get_slice(":", 1).is_valid_int() and int(a.get_slice(":", 1)) in range(1, 65536): r.append(a)
	return r.slice(0, 5)
## Asks a public server which address we have, for routers that were set up by hand. RFC 5389.
static func ask_address() -> String:
	var ip := IP.resolve_hostname("stun.cloudflare.com", IP.TYPE_IPV4); if ip == "": return ""
	var u := PacketPeerUDP.new(); u.connect_to_host(ip, 3478); var q := PackedByteArray([0, 1, 0, 0, 0x21, 0x12, 0xA4, 0x42]); q.append_array(Crypto.new().generate_random_bytes(12))
	for k in 20:
		if k % 5 == 0: u.put_packet(q)
		OS.delay_msec(100); if u.get_available_packet_count() > 0: return read_stun(u.get_packet(), q)
	return ""
static func read_stun(b: PackedByteArray, q: PackedByteArray) -> String:
	if b.size() < 20 or b[0] != 1 or b[1] != 1 or b.slice(4, 20) != q.slice(4, 20): return ""
	var i := 20
	while i + 12 <= b.size():
		var t := b[i] << 8 | b[i + 1]; var n := b[i + 2] << 8 | b[i + 3]
		if t == 0x20 and b[i + 5] == 1: return "%d.%d.%d.%d" % [b[i + 8] ^ 0x21, b[i + 9] ^ 0x12, b[i + 10] ^ 0xA4, b[i + 11] ^ 0x42]
		i += 4 + (n + 3) / 4 * 4
	return ""
