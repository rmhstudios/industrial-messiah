class_name Wire
## Packs the many small position updates into bytes. Every packet stays below 1200 bytes, so the internet never splits one.

const KINDS := ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter", "chariot", "ark"]
const STATES := ["", "idle", "seek", "go", "dig", "home", "unload", "approach", "emerge", "circle", "ride", "leave", "walk", "wind", "stagger", "fight", "away", "fly", "out", "land", "thrown", "wait", "low", "roam"]
static var SUBS: Array = [""] + Data.ENEMIES.keys() + Data.BIG + Data.LENT   # by number: only ever append
const ROWS := 32

## rows as made by Sim.ent_snapshot(). An empty world still sends one packet, so that things can disappear.
static func pack_ents(stamp: float, rows: Array) -> Array[PackedByteArray]:
	var r: Array[PackedByteArray] = []; var parts := maxi(1, ceili(rows.size() / float(ROWS)))
	for k in parts:
		var s := StreamPeerBuffer.new(); var part := rows.slice(k * ROWS, (k + 1) * ROWS); s.put_double(stamp); s.put_u8(k); s.put_u8(parts); s.put_u8(part.size())
		for a in part:
			s.put_u32(a[0]); s.put_u8(KINDS.find(a[1])); s.put_u8(SUBS.find(a[2])); s.put_float(a[3]); s.put_float(a[4]); s.put_half(wrapf(a[5], -PI, PI)); s.put_u8(STATES.find(a[6])); s.put_half(a[7]); s.put_u8(int(clampf(ceilf(a[8] * 255.0), 0.0, 255.0)))
			s.put_32(a[9]); s.put_float(a[10]); s.put_float(a[11]); s.put_8(a[13]); s.put_u8(int(a[12]) | (int(a[14]) << 1))
		r.append(s.data_array)
	return r
static func unpack_ents(b: PackedByteArray) -> Array:   ## [stamp, rows, part, parts]
	var s := StreamPeerBuffer.new(); s.data_array = b; var stamp := s.get_double(); var k := s.get_u8(); var parts := s.get_u8(); var rows := []
	for i in s.get_u8():
		var a := [s.get_u32(), KINDS[s.get_u8()], SUBS[s.get_u8()], s.get_float(), s.get_float(), s.get_half(), STATES[s.get_u8()], s.get_half(), s.get_u8() / 255.0, s.get_32(), s.get_float(), s.get_float(), false, s.get_8(), false]
		var bits := s.get_u8(); a[12] = bits & 1 > 0; a[14] = bits & 2 > 0; rows.append(a)
	return [stamp, rows, k, parts]
static func pack_people(rows: Array) -> PackedByteArray:
	var s := StreamPeerBuffer.new(); s.put_u8(rows.size())
	for a in rows:
		s.put_32(a[0]); for i in 3: s.put_float(a[1][i])
		s.put_half(wrapf(a[2], -PI, PI)); s.put_half(a[3]); s.put_u8(a[4]); s.put_u32(a[5]); s.put_u32(a[6]); s.put_u8(int(a[7]) | (int(a[8]) << 1)); s.put_double(a[9]); for i in 3: s.put_float(a[10][i])
		s.put_float(a[11]); s.put_half(wrapf(a[12], -PI, PI)); s.put_32(a[13]); s.put_u8(a[14])
	return s.data_array
static func unpack_people(b: PackedByteArray) -> Array:
	var s := StreamPeerBuffer.new(); s.data_array = b; var rows := []
	for i in s.get_u8():
		var a := [s.get_32(), Vector3(s.get_float(), s.get_float(), s.get_float()), s.get_half(), s.get_half(), s.get_u8(), s.get_u32(), s.get_u32()]; var bits := s.get_u8()
		a.append_array([bits & 1 > 0, bits & 2 > 0, s.get_double(), Vector3(s.get_float(), s.get_float(), s.get_float()), s.get_float(), s.get_half(), s.get_32(), s.get_u8()]); rows.append(a)
	return rows
