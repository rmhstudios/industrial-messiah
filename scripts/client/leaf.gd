class_name Leaf extends Control
## One illuminated page: a moment in a painted border, the words the chronicle has for it and the day. 1600 by 2000, scale the node to show
## it smaller. The border with its window and the gilded square is assets/textures/page.png, painted by tools/art/page.py to these numbers.

const SIZE := Vector2i(1600, 2000); const PIC := Rect2(140, 170, 1320, 990); const GILT := Rect2(140, 1230, 300, 300)   ## the picture, and the square of the first letter
const BESIDE := 470.0; const RIGHT := 1460.0; const LOW := 1780.0   ## words start here beside the square, end here, and no lower
const CAPITAL := 300; const SIZES := [64, 52, 44]; const FOOT := 46
var _paper: Texture2D = load("res://assets/textures/page.png"); var pic: Texture2D; var line := ""; var day := 0

func _init(p: Texture2D = null, l := "", d := 0) -> void:
	pic = p; line = l; day = d; size = SIZE; mouse_filter = Control.MOUSE_FILTER_IGNORE; texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func show_(p: Texture2D, l: String, d: int) -> void: pic = p; line = l; day = d; queue_redraw()

static func _font() -> Font: return UI.font("title", 600)
static func _wide(t: String, px: int) -> float: return _font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
## Where the words go after the first letter: {px, rows = [[Vector2, String]], fits}. The largest letters that have room.
static func lay(t: String) -> Dictionary:
	var r := {}; for px: int in SIZES: r = _lay(t.substr(1), px); if r.fits: break
	return r
static func _lay(t: String, px: int) -> Dictionary:
	var rows := []; var high := px * 1.16; var y := GILT.position.y; var row := ""; var left := t.split(" ", false)
	while left or row != "":
		var beside := y < GILT.end.y; var x := BESIDE if beside else GILT.position.x; var more := "" if left.is_empty() else (left[0] if row == "" else row + " " + left[0])
		if more != "" and _wide(more, px) <= RIGHT - x: row = more; left.remove_at(0); continue
		if row == "":   # a name without a gap that is wider than the page
			var n := left[0].length() - 1; while n > 1 and _wide(left[0].left(n), px) > RIGHT - x: n -= 1
			row = left[0].left(n); left[0] = left[0].substr(n)
		rows.append([Vector2(x, y), row]); row = ""; y += high
	return {px = px, rows = rows, fits = rows.is_empty() or rows[-1][0].y + px <= LOW}

func _draw() -> void:
	if pic: draw_texture_rect(pic, PIC, false)
	draw_texture_rect(_paper, Rect2(Vector2.ZERO, SIZE), false)
	var f := _font(); var a := line.left(1); draw_string(f, Vector2(GILT.get_center().x - _wide(a, CAPITAL) * 0.5, GILT.end.y - 58.0), a, HORIZONTAL_ALIGNMENT_LEFT, -1, CAPITAL, UI.BONE)
	var l := lay(line); for r in l.rows: draw_string(f, r[0] + Vector2(0, l.px * 0.86), r[1], HORIZONTAL_ALIGNMENT_LEFT, -1, l.px, UI.BONE)
	if day: draw_string(f, Vector2(PIC.position.x, LOW + 72.0), "the %s day" % Verses.ordinal(day), HORIZONTAL_ALIGNMENT_CENTER, PIC.size.x, FOOT, UI.DIM)

## Where a page is kept. Only plain letters of the key come into the name, and nothing is written over.
static func file(d: int, key: String) -> String:
	var k := ""; for c in key.to_lower(): if c in "abcdefghijklmnopqrstuvwxyz0123456789_": k += c
	var t := Time.get_time_dict_from_system(); var at := "user://pages/day-%03d-%s-%02d%02d%02d" % [d, k, t.hour, t.minute, t.second]; var to := at + ".png"; var n := 2
	while FileAccess.file_exists(to): to = "%s-%d.png" % [at, n]; n += 1
	return to
## Any picture becomes a page's size. Slow, so not on the main thread.
static func write(img: Image, path: String) -> Error:
	if img == null or img.is_empty(): return ERR_INVALID_DATA
	var e := DirAccess.make_dir_recursive_absolute(path.get_base_dir()); if e != OK: return e
	var i: Image = img.duplicate(); if i.is_compressed(): i.decompress()
	i.clear_mipmaps(); i.convert(Image.FORMAT_RGB8); if i.get_size() != SIZE: i.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
	return i.save_png(path)
