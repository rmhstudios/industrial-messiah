class_name Pieces
## A new version is mostly the old one: of 347 MB in 0.6.3, 36 were new. So scripts/update.gd puts the published file together from what lies here already and loads
## only the rest. Beside the file lies a list of its pieces (`parts` in tools/ci/pck.py), from the first byte to the last: a line `MD5 size` each, or `0 size` for
## zeros. Nothing in here is trusted or has to be right: what comes out counts only once its SHA-256 is the one that GitHub names, as ever.

const END := ".parts"; const MOST := 1 << 22; const COUNT := 60000   ## bytes and rows of a list. Ours have 300 KB and 7,000
const BLOCK := 1 << 20    ## so much of a program is one piece
const NEAR := 1 << 16     ## so little of our own between two pieces that are missing is loaded with them: each request takes half a second

## [[MD5, size], ...], [] if that is no list of a file of this size.
static func read(t: String, size: int) -> Array:
	if t.length() > MOST: return []
	var rows := t.split("\n", false); var r := []; var sum := 0; if rows.size() > COUNT: return []
	for l in rows:
		var q := l.split(" "); if q.size() != 2 or not (q[0] == "0" or (q[0].length() == 32 and q[0].is_valid_hex_number())) or not q[1].is_valid_int() or q[1].length() > 10 or int(q[1]) < 1: return []
		sum += int(q[1]); r.append([q[0], int(q[1])]); if sum > size: return []
	return r if sum == size else []

## {MD5 + size: [file, where in it]} of all that is in a game here: each file in its .pck, and the program in blocks. In the single exe the .pck hangs behind the program.
static func own(program: String, pck: String) -> Dictionary:
	var r := {}; var f := FileAccess.open(pck, FileAccess.READ); if f == null: return r
	var at := 0; if f.get_length() < 112: return r
	if f.get_buffer(4) != MAGIC:
		f.seek(f.get_length() - 12); var n := f.get_64(); if f.get_buffer(4) != MAGIC or n < 112 or n > f.get_length() - 12: return r
		at = f.get_length() - 12 - n; f.seek(at); if f.get_buffer(4) != MAGIC: return r
	if not f.get_32() in [3, 4]: return r   # Godot writes this file differently now
	f.seek(at + 24); var base := at + f.get_64(); f.seek(at + f.get_64()); var count := f.get_32(); if count > COUNT: return r
	for i in count:
		var n := f.get_32(); if n > 4096 or f.eof_reached(): break
		f.seek(f.get_position() + n); var o := base + f.get_64(); var size := f.get_64(); r["%s %d" % [f.get_buffer(16).hex_encode(), size]] = [pck, o]; f.get_32()
	var p := f if program == pck else FileAccess.open(program, FileAccess.READ); if p == null: return r
	var end := at if program == pck else p.get_length(); p.seek(0); var o := 0
	while o < end:
		var x := p.get_buffer(mini(BLOCK, end - o)); if x.is_empty(): break
		r["%s %d" % [md5(x), x.size()]] = [program, o]; o += x.size()
	return r
const MAGIC: PackedByteArray = [71, 68, 80, 67]   ## GDPC
static func md5(x: PackedByteArray) -> String: var h := HashingContext.new(); h.start(HashingContext.HASH_MD5); h.update(x); return h.finish().hex_encode()

## What has to be done for the file, in order: [from, to, file, where in it], file "0" for zeros and "" for what has to be loaded.
static func plan(list: Array, mine: Dictionary) -> Array:
	var r := []; var at := 0; var since := 0   # where the last one that is missing ended
	for q: Array in list:
		var to: int = at + q[1]; var here: Array = ["0", 0] if q[0] == "0" else mine.get("%s %d" % q, ["", 0])
		if here[0] == "" and r and since and at - since <= NEAR:
			while r[-1][2] != "": r.pop_back()
			r[-1][1] = to
		else: r.append([at, to, here[0], here[1]])
		if here[0] == "": since = to
		at = to
	return r
static func missing(p: Array) -> int: return p.reduce(func(s: int, q: Array) -> int: return s + (q[1] - q[0] if q[2] == "" else 0), 0)
