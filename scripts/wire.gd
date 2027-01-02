class_name Wire
## Packs the many small position updates into bytes. Every packet stays below 1200 bytes, so the internet never splits one.

const KINDS := ["harvester", "thopter", "worm", "enemy", "guard", "wreck", "airlifter", "chariot", "ark", "dove", "eagle", "boat"]
const STATES := ["", "idle", "seek", "go", "dig", "home", "unload", "approach", "emerge", "circle", "ride", "leave", "walk", "wind", "stagger", "fight", "away", "fly", "out", "land", "thrown", "wait", "low", "roam", "seized", "guard", "open", "aside"]
static var SUBS: Array = [""] + Data.ENEMIES.keys().filter(func(k): return k != "works") + Data.BIG + Data.LENT + ["works", "crooked", "brood"]   # by number: only ever append. No more than 16 kinds, 64 states and 256 of these: their numbers share bytes with other things
const MOST := 1150         ## bytes in one packet about what moves
## What is not there takes no room: half of all rows have no driver, nothing in the hold and no height. Sent up to 30 times a second to everybody, so
## each byte of a row is 2 kbit/s for every guest with a full crew. Places are whole numbers of 24 bits, finer than a millimetre.
const FAR := 4096.0        ## metres. Nothing is farther out
## Whether a guest can mean this. Every number is one, and every place is on the planet or beside it. What is not would stay in the world for good:
## a harvester that is left at NAN is still there after the next load. Nobody is asked whether they cheat, see `Sim.trust`.
static func sane(v: Variant) -> bool:
	match typeof(v):
		TYPE_FLOAT: return is_finite(v)
		TYPE_VECTOR2: return v.is_finite() and maxf(absf(v.x), absf(v.y)) <= FAR
		TYPE_VECTOR3: return v.is_finite() and maxf(maxf(absf(v.x), absf(v.y)), absf(v.z)) <= FAR
		TYPE_ARRAY: return v.all(sane)
		TYPE_DICTIONARY: return v.keys().all(sane) and v.values().all(sane)
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY: return Array(v).all(sane)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2I, TYPE_VECTOR3I, TYPE_RECT2I, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_STRING_ARRAY: return true
	return false   # no game sends anything else. A request that brings a new kind of value does nothing until it is named above
## The same for the word of where somebody is, see `Net._apply_state`. By place in it: what has to be a number.
const NUMBERS := [Rows.Stands.YAW, Rows.Stands.PITCH, Rows.Stands.ANIM, Rows.Stands.FLAGS, Rows.Stands.VEHICLE_Y, Rows.Stands.VEHICLE_YAW, Rows.Stands.TIME, Rows.Stands.STEERED, Rows.Stands.LOOK]
static func stands(s: Array) -> bool:
	return s.size() > Rows.Stands.LOOK and s[Rows.Stands.POS] is Vector3 and s[Rows.Stands.VEHICLE_POS] is Vector2 and sane(s) and NUMBERS.all(func(i): return s[i] is float or s[i] is int) and absf(s[Rows.Stands.VEHICLE_Y]) <= FAR
static func _place(s: StreamPeerBuffer, x: float) -> void: var n := clampi(roundi((x + FAR) * 2048.0), 0, 0xffffff); s.put_u16(n & 0xffff); s.put_u8(n >> 16)
static func _placed(s: StreamPeerBuffer) -> float: var n := s.get_u16(); return (n | s.get_u8() << 16) / 2048.0 - FAR
static func _angle(s: StreamPeerBuffer, a: float) -> void: s.put_u16(posmod(roundi(a * 65536.0 / TAU), 65536))
static func _angled(s: StreamPeerBuffer) -> float: return wrapf(s.get_u16() * TAU / 65536.0, -PI, PI)

## rows as made by Sim.views.ent_snapshot(). An empty world still sends one packet, so that things can disappear.
static func pack_ents(stamp: float, rows: Array) -> Array[PackedByteArray]:
	var parts: Array = [[0, PackedByteArray()]]
	for a in rows:
		var s := StreamPeerBuffer.new(); s.put_u8(KINDS.find(a[Rows.Ent.KIND]) | int(a[Rows.Ent.FLAG]) << 4 | int(a[Rows.Ent.AUTO]) << 5 | int(a[Rows.Ent.DRIVER] != 0) << 6 | int(a[Rows.Ent.HOPPER] != 0.0) << 7); s.put_u8(SUBS.find(a[Rows.Ent.SUB])); s.put_u8(STATES.find(a[Rows.Ent.STATE]) | int(a[Rows.Ent.HIGH] != 0.0) << 6 | int(a[Rows.Ent.HOUSE] != -1) << 7)
		s.put_u16(a[Rows.Ent.ID] & 0xffff); s.put_u8(a[Rows.Ent.ID] >> 16); _place(s, a[Rows.Ent.X]); _place(s, a[Rows.Ent.Z]); _angle(s, a[Rows.Ent.YAW]); s.put_half(a[Rows.Ent.T]); s.put_u8(int(clampf(ceilf(a[Rows.Ent.HEALTH] * 255.0), 0.0, 255.0)))
		if a[Rows.Ent.DRIVER] != 0: s.put_32(a[Rows.Ent.DRIVER])
		if a[Rows.Ent.HOPPER] != 0.0: s.put_float(a[Rows.Ent.HOPPER])
		if a[Rows.Ent.HIGH] != 0.0: s.put_float(a[Rows.Ent.HIGH])
		if a[Rows.Ent.HOUSE] != -1: s.put_8(a[Rows.Ent.HOUSE])
		if parts[-1][1].size() + s.data_array.size() > MOST: parts.append([0, PackedByteArray()])
		parts[-1][0] += 1; parts[-1][1].append_array(s.data_array)
	var r: Array[PackedByteArray] = []
	for k in parts.size(): var s := StreamPeerBuffer.new(); s.put_double(stamp); s.put_u8(k); s.put_u8(parts.size()); s.put_u8(parts[k][0]); r.append(s.data_array + parts[k][1])
	return r
static func unpack_ents(b: PackedByteArray) -> Array:   ## [stamp, rows, part, parts]
	var s := StreamPeerBuffer.new(); s.data_array = b; var stamp := s.get_double(); var k := s.get_u8(); var parts := s.get_u8(); var rows := []
	for i in s.get_u8():
		var f := s.get_u8(); var sub := s.get_u8(); var g := s.get_u8(); var id := s.get_u16(); id |= s.get_u8() << 16
		# In the order of `Rows.Ent`.
		var a := [id, KINDS[f & 15], SUBS[sub], _placed(s), _placed(s), _angled(s), STATES[g & 63], s.get_half(), s.get_u8() / 255.0]
		a.append_array([s.get_32() if f & 64 else 0, s.get_float() if f & 128 else 0.0, s.get_float() if g & 64 else 0.0, f & 16 > 0, s.get_8() if g & 128 else -1, f & 32 > 0]); rows.append(a)
	return [stamp, rows, k, parts]
## What somebody steers and what holds them is only there when it is so. Then the weapon in hand, see `Arms.byte`, and what only it can do while that goes on.
static func pack_people(rows: Array) -> PackedByteArray:
	var s := StreamPeerBuffer.new(); s.put_u8(rows.size())
	for a in rows:
		var steers: bool = a[Rows.Person.VEHICLE] != 0 or a[Rows.Person.WORM] != 0; s.put_u8(int(a[Rows.Person.DEAD]) | int(a[Rows.Person.SHIELD]) << 1 | int(a[Rows.Person.VEHICLE] != 0) << 2 | int(a[Rows.Person.WORM] != 0) << 3 | int(a[Rows.Person.ON] != 0 or a[Rows.Person.SEAT] != 0) << 4 | int(a[Rows.Person.ONLY] != 0) << 5)
		s.put_32(a[Rows.Person.PEER]); for i in 3: _place(s, a[Rows.Person.POS][i])
		_angle(s, a[Rows.Person.YAW]); _angle(s, a[Rows.Person.LOOK]); s.put_8(clampi(roundi(a[Rows.Person.PITCH] * 80.0), -127, 127)); s.put_u8(a[Rows.Person.ANIM]); s.put_u32(clampi(roundi(a[Rows.Person.STAMP] * 8192.0), 0, 0xffffffff))
		if a[Rows.Person.VEHICLE]: s.put_u32(a[Rows.Person.VEHICLE])
		if a[Rows.Person.WORM]: s.put_u32(a[Rows.Person.WORM])
		if steers: for i in 3: _place(s, a[Rows.Person.STEER][i])
		if steers: _angle(s, a[Rows.Person.STEER_YAW])
		if a[Rows.Person.ON] or a[Rows.Person.SEAT]: s.put_32(a[Rows.Person.ON]); s.put_u8(a[Rows.Person.SEAT])
		s.put_u8(a[Rows.Person.ARM]); if a[Rows.Person.ONLY]: s.put_u8(a[Rows.Person.ONLY])
	return s.data_array
static func unpack_people(b: PackedByteArray) -> Array:
	var s := StreamPeerBuffer.new(); s.data_array = b; var rows := []
	for i in s.get_u8():
		var f := s.get_u8(); var id := s.get_32(); var at := Vector3(_placed(s), _placed(s), _placed(s)); var yaw := _angled(s); var look := _angled(s); var pitch := s.get_8() / 80.0; var anim := s.get_u8(); var stamp := s.get_u32() / 8192.0
		# In the order of `Rows.Person`.
		var a := [id, at, yaw, pitch, anim, s.get_u32() if f & 4 else 0, s.get_u32() if f & 8 else 0, f & 1 > 0, f & 2 > 0, stamp]
		a.append_array([Vector3(_placed(s), _placed(s), _placed(s)), _angled(s)] if f & 12 else [Vector3.ZERO, 0.0]); a.append(look); a.append_array([s.get_32(), s.get_u8()] if f & 16 else [0, 0]); a.append(s.get_u8()); a.append(s.get_u8() if f & 32 else 0); rows.append(a)
	return rows

## What has changed from `a` to `b`: [what is new or other, what is gone, the same for every dictionary in both]. Empty when nothing has.
static func diff(a: Dictionary, b: Dictionary) -> Array:
	var put := {}; var gone := []; var inner := {}
	for k in b:
		if a.has(k) and a[k] is Dictionary and b[k] is Dictionary:
			var q := diff(a[k], b[k]); if q: inner[k] = q
		elif not a.has(k) or typeof(a[k]) != typeof(b[k]) or a[k] != b[k]: put[k] = b[k]
	for k in a: if not b.has(k): gone.append(k)
	return [put, gone, inner] if put or gone or inner else []
static func patch(a: Dictionary, d: Array) -> void:
	if d.is_empty(): return
	a.merge(d[0], true); for k in d[1]: a.erase(k)
	for k in d[2]: if a.get(k) is Dictionary: patch(a[k], d[2][k])
