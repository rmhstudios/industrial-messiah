class_name Wiki
## The wiki of `docs/wiki`, read inside the game: its pages as blocks, the search over them and the page that tells of a thing in the garden.
## No nodes and no UI, see `scripts/client/wiki_view.gd` for the window.

const DIR := "res://docs/wiki/"
const REPO := "https://github.com/rmhstudios/industrial-messiah/"

## One row on each line, by the alphabet. Where `about` leads: "page#slug" or "page". `tools/lint_wiki.py` finds those that are gone.
const BUILDINGS := {
	airfield = "giants-and-flight",
	altar = "wonders#from-the-offering-to-the-call",
	assembler = "factory#machines",
	bakehouse = "farming#the-house-of-bread",
	barracks = "defence#watchmen",
	beacon = "chariots#several-chariots",
	bed = "staying-alive#dying-and-waking",
	belt1 = "factory#streams",
	belt2 = "factory#streams",
	belt3 = "factory#streams",
	catapult = "buildings#faith",
	cord = "scarlet-cords#building",
	crate = "factory#stores",
	derrick = "manna-and-ranks#ways-to-gather",
	dock = "harvesters#seraph-perch",
	door = "buildings#rooms-and-roofs",
	field = "farming#growing",
	floor = "buildings#rooms-and-roofs",
	fold = "farming#growing",
	garage = "harvesters#buying-one",
	generator = "factory#power",
	grove = "land#olive-groves",
	harbour = "ships#what-you-need",
	harpoon = "defence#great-bows",
	hatch = "flood#the-gopher-ark",
	hive = "farming#growing",
	hoist = "caverns#seams-and-the-hoist",
	hub = "factory#stores",
	jacob = "clouds#up",
	jetty = "fishing#out-in-a-boat",
	lampstand = "defence#lampstands",
	law = "commandments#carving",
	mast = "trade#the-mast",
	mill = "farming#the-manna-mill",
	miner = "factory#machines",
	nest = "birds#the-nest",
	pad = "harvesters#unloading",
	panel = "buildings#rooms-and-roofs",
	pillar = "caverns#digging",
	port = "factory#stores",
	pot = "clouds#drifts-of-manna",
	potter = "servants#waking-them",
	rack = "factory#stores",
	reactor = "factory#power",
	refinery = "factory#machines",
	repair = "defence#mending",
	rod = "clouds#lightning",
	roof = "buildings#rooms-and-roofs",
	room = "buildings#rooms-and-roofs",
	sandpump = "factory#machines",
	seine = "fishing#from-bank-to-bank",
	seller = "trade#tower-of-babel",
	shack = "factory#stores",
	shaft = "caverns#the-way-in",
	shrine = "pilgrims#what-they-give",
	silo = "factory#stores",
	smelter = "factory#machines",
	solar = "factory#power",
	sorter = "factory#parting-of-waters-discerning-eye-burrow",
	splitter = "factory#parting-of-waters-discerning-eye-burrow",
	statue = "pilgrims#the-colossus",
	stop = "chariots#stops",
	study = "research#how-to-learn",
	table = "farming#a-feast",
	temple = "temple#the-site",
	tent = "tent",
	thumper = "serpents#deep-grass-and-the-rams-horn",
	track = "chariots#tracks",
	trophy_antlers = "trophies",
	trophy_anvil = "trophies",
	trophy_bed = "trophies",
	trophy_manna = "trophies",
	trophy_skin = "trophies",
	trophy_veils = "trophies",
	tunnel = "factory#parting-of-waters-discerning-eye-burrow",
	turbine = "factory#power",
	turret = "defence#watching-eyes",
	vineyard = "farming#growing",
	wall = "defence#bulwarks",
	window = "buildings#rooms-and-roofs",
	windtrap = "factory#machines",
	workshop = "research#gear",
	worm_pen = "serpents#serpent-baskets",
}
const THINGS := {
	agag = "keeps#agag",
	agag_shade = "keeps#agag",
	airlifter = "giants-and-flight#the-cherub",
	ark = "flood#the-gopher-ark",
	behemoth = "giants-and-flight#the-two-giants",
	brood = "crooked-serpent#when-it-bows",
	carryall = "harvesters#seraph-perch",
	champion = "combat#what-each-enemy-asks-for",
	boat = "fishing#out-in-a-boat",
	chariot = "chariots#your-first-line",
	chief0 = "raids#their-leader",
	chief1 = "raids#their-leader",
	chief2 = "raids#their-leader",
	chief3 = "raids#their-leader",
	cover = "raids#pison-the-toll",
	crooked = "crooked-serpent#the-fight",
	dove = "birds#flying",
	duelist = "combat#what-each-enemy-asks-for",
	eagle = "birds#the-claws-of-the-eagle",
	enemy = "raids#how-each-house-attacks",
	guard = "defence#watchmen",
	gunner = "combat#what-each-enemy-asks-for",
	harvester = "harvesters#driving-and-digging",
	leviathan = "giants-and-flight#the-two-giants",
	nimrod = "keeps#nimrod",
	og = "keeps#og-of-bashan",
	old = "serpents#the-old-serpent",
	raider = "combat#what-each-enemy-asks-for",
	saboteur = "combat#what-each-enemy-asks-for",
	thopter = "giants-and-flight#wheel-of-eyes",
	tubal = "keeps#tubal-cain",
	works = "held-ground#manna-works",
	worm = "serpents#when-one-comes",
	wreck = "harvesters#lost-harvesters",
}
const BEASTS := "beasts#the-eight-kinds"
const WINDOWS := {
	airfield = "giants-and-flight",
	away = "while-you-were-away",
	beasts = "beasts#taming",
	build = "buildings#search-and-favourites",
	callings = "callings#the-gifts",
	chariots = "chariots#orders",
	chronicles = "scapegoat-and-chronicle#the-chronicle",
	crew = "multiplayer#the-host",
	damage = "raids#what-they-broke",
	deeds = "deeds#the-list",
	flood = "flood#the-gopher-ark",
	games = "seventh-day#games",
	garage = "harvesters#buying-one",
	harbour = "ships#sending-a-ship",
	invite = "multiplayer#your-online-world",
	jetty = "fishing#out-in-a-boat",
	keep = "keeps#caskets-and-the-angel",
	law = "commandments#carving",
	likeness = "looks-and-dye#your-likeness",
	machine = "factory#machines",
	map = "staying-alive#the-world-and-the-map",
	market = "trade#prices",
	nest = "birds#the-nest",
	orders = "harvesters#orders",
	pins = "staying-alive#pins",
	recipes = "items-and-recipes#the-book-of-recipes",
	research = "research#how-to-learn",
	rules = "multiplayer#the-host",
	scrolls = "scrolls",
	seasons = "seasons",
	servants = "servants#what-they-do",
	settings = "settings#all-settings",
	stores = "factory#stores",
	tablets = "tablets",
	tasks = "staying-alive#tasks",
	temple = "temple#bringing-goods",
	tidings = "controls#windows",
	wonders = "wonders#from-the-offering-to-the-call",
	workshop = "research#gear",
}
const FEATURES := {
	bearer = "combat#the-banner",
	beasts = "beasts#naming",
	bells = "pranks-and-rescue#golden-bells",
	callings = "callings#the-gifts",
	captains = "keeps#when-the-captain-has-fallen",
	caravan = "trade#merchants",
	carry = "pranks-and-rescue#carrying-and-throwing",
	caverns = "caverns#the-way-in",
	clouds = "clouds#up",
	chariots = "chariots#driving-by-hand",
	cords = "scarlet-cords#riding",
	duel = "combat#duels",
	flood = "flood#calling-the-rain",
	fruit = "forbidden-fruit#eating",
	jawbone = "combat#the-jawbone-of-an-ass",
	keep = "keeps#inside",
	lazarus = "pranks-and-rescue#fallen",
	multitude = "pilgrims#feeding-a-shrine",
	plagues = "plagues",
	provision = "farming#food-to-carry",
	scrolls = "scrolls",
	serpent = "crooked-serpent#waking-it",
	servants = "servants#chests",
	strongholds = "held-ground#taking-it",
	tablets = "tablets#laying",
	temple = "temple#bringing-goods",
	village = "behemoth-village#getting-up",
	watchmen = "defence#take-them-along",
	wonders = "wonders#part-the-waters",
}
const ITEMS := "items-and-recipes#items"

static var _pages := {}
static var _groups: Array = []
static var _says := {}
static var _index: Array = []
static var _re := {}

static func _regex(p: String) -> RegEx:
	if not _re.has(p): _re[p] = RegEx.create_from_string(p)
	return _re[p]

static func groups() -> Array:
	if _groups: return _groups
	var out: Array = []
	for line: String in FileAccess.get_file_as_string(DIR + "README.md").split("\n"):
		if line.begins_with("## "): out.append([line.substr(3).strip_edges(), []])
		elif line.begins_with("|") and out:
			var c := _cells(line); var m := _regex("\\]\\(([\\w-]+)\\.md\\)").search(c[0])
			if m: out[-1][1].append(m.get_string(1)); _says[m.get_string(1)] = plain(runs(c[1])) if c.size() > 1 else ""
	_groups = out.filter(func(g): return not g[1].is_empty())
	return _groups

static func page(id: String) -> Dictionary:
	if _pages.has(id): return _pages[id]
	groups()
	if id == "README" or not id.is_valid_filename() or not FileAccess.file_exists(DIR + id + ".md"): return {}
	var p := parse(FileAccess.get_file_as_string(DIR + id + ".md"))
	p.id = id; p.says = _says.get(id, ""); _pages[id] = p
	return p

## {title, blocks, foot} of a page as written.
static func parse(md: String) -> Dictionary:
	var lines := _regex("(?s)<!--.*?-->").sub(md, "", true).replace("\r", "").split("\n")
	var out := {title = "", blocks = [], foot = []}; var blocks: Array = out.blocks; var seen := {}; var hide := ""; var open := {}; var i := 0
	var last := lines.size() - 1
	while last >= 0 and lines[last].strip_edges() == "": last -= 1
	if last >= 0 and lines[last].begins_with("[") and lines[last].contains("](README.md"):
		for r: Dictionary in runs(lines[last]):
			if r.get("url", "") not in ["", "README.md"]: out.foot.append([r.t, r.url])
		last -= 1
	while i <= last:
		var line: String = lines[i]; var t := line.strip_edges(); var n := blocks.size(); i += 1
		var head := _regex("^(#{1,6}) +(.+?) *$").search(line)
		var item := _regex("^ *(?:[-*]|(\\d+)\\.) +(.*)$").search(line)
		if t == "": open = {}
		elif t.begins_with("<details"):
			var m := _regex("<summary>(.*?)</summary>").search(t); hide = m.get_string(1) if m else "Spoiler"; open = {}
		elif t.begins_with("</details>"): hide = ""; open = {}
		elif t.begins_with("```"):
			var code := PackedStringArray()
			while i <= last and not lines[i].strip_edges().begins_with("```"): code.append(lines[i]); i += 1
			i += 1; open = {}
			blocks.append(_flow(code) if t.substr(3).strip_edges() == "mermaid" else {k = "code", text = "\n".join(code)})
		elif head:
			var s := slug(head.get_string(2)); var c: int = seen.get(s, 0); seen[s] = c + 1; open = {}
			if head.get_string(1).length() == 1 and out.title == "": out.title = plain(runs(head.get_string(2)))
			else: blocks.append({k = "h", level = head.get_string(1).length(), runs = runs(head.get_string(2)), slug = s if c == 0 else "%s-%d" % [s, c]})
		elif t.begins_with("|") and i <= last and _regex("^\\|?[ :|-]*-[ :|-]*$").search(lines[i].strip_edges()):
			var cols := _cells(t); var marks := _cells(lines[i]); var right: Array = []; var headed := false; var rows: Array = []; i += 1; open = {}
			for c in marks: right.append(c.ends_with(":") and not c.begins_with(":"))
			for c in cols: headed = headed or c != ""
			while i <= last and lines[i].strip_edges().begins_with("|"):
				rows.append(Array(_cells(lines[i])).map(func(c): return runs(c))); i += 1
			blocks.append({k = "table", head = Array(cols).map(func(c): return runs(c)) if headed else [], right = right, rows = rows})
		elif item:
			open = {k = "li", text = item.get_string(2), n = item.get_string(1).to_int()}; blocks.append(open)
		elif open: open.text += " " + t
		else: open = {k = "p", text = t}; blocks.append(open)
		if hide and blocks.size() > n: blocks[-1].hide = hide
	for b: Dictionary in blocks:
		if not b.k in ["p", "li"]: continue
		var text: String = b.text; b.erase("text")
		var img := _regex("^!\\[([^\\]]*)\\]\\(([^)\\s]+)\\)$").search(text) if b.k == "p" else null
		if img: b.k = "img"; b.src = img.get_string(2); b.alt = img.get_string(1)
		else: b.runs = runs(text)
	return out

## As GitHub and `tools/lint_wiki.py` make them.
static func slug(h: String) -> String:
	h = _regex("<[^>]+>|[`*]").sub(h, "", true)
	h = _regex("\\[([^\\]]*)\\]\\([^)]*\\)").sub(h, "$1", true).strip_edges().to_lower()
	return _regex("[^\\p{L}\\p{N}_\\- ]").sub(h, "", true).replace(" ", "-")

static func _cells(line: String) -> PackedStringArray:
	var t := line.strip_edges().trim_prefix("|"); var out := PackedStringArray(); var cell := ""; var code := false; var i := 0
	while i < t.length():
		var c := t[i]
		if c == "\\" and i + 1 < t.length(): cell += t[i + 1] if t[i + 1] == "|" else c + t[i + 1]; i += 2; continue
		if c == "`": code = not code
		if c == "|" and not code: out.append(cell.strip_edges()); cell = ""
		else: cell += c
		i += 1
	if cell.strip_edges() != "": out.append(cell.strip_edges())
	return out

static func _flow(code: PackedStringArray) -> Dictionary:
	var nodes := {}; var edges: Array = []
	for line in code:
		var ends := line.strip_edges().split("-->")
		if ends.size() < 2: continue
		var ids: Array = []
		for e in ends:
			var m := _regex("^ *(?:\\|[^|]*\\|)? *(\\w+)(?:[\\[({]+\"?(.*?)\"?[\\])}]+)? *$").search(e)
			if not m: continue
			var id := m.get_string(1); ids.append(id)
			if m.get_string(2) != "": nodes[id] = m.get_string(2)
			elif not nodes.has(id): nodes[id] = id
		for j in ids.size() - 1: edges.append([ids[j], ids[j + 1]])
	return {k = "flow", nodes = nodes, edges = edges}

## Inline text as pieces {t, b, i, c, url, img, w}.
static func runs(md: String) -> Array:
	var out: Array = []; _inline(md, {}, out)
	return out

static func plain(pieces: Array) -> String:
	var s := ""
	for r: Dictionary in pieces: s += r.t
	return s

static func _put(out: Array, text: String, as_: Dictionary) -> void:
	if text == "": return
	if out and not out[-1].has("img"):
		var last: Dictionary = out[-1].duplicate(); last.erase("t")
		if last == as_: out[-1].t += text; return
	var r := as_.duplicate(); r.t = text; out.append(r)

static func _inline(s: String, as_: Dictionary, out: Array) -> void:
	var i := 0; var text := ""; var n := s.length()
	var mark_at := _regex("[\\\\`<\\[!*]")
	while i < n:
		var next := mark_at.search(s, i)   # plain words are taken at once, up to the next sign that could mean something
		if not next: text += s.substr(i); break
		text += s.substr(i, next.get_start() - i); i = next.get_start()
		var c := s[i]
		if c == "\\" and i + 1 < n and s[i + 1] in "\\`*_[]()|<>#!-.": text += s[i + 1]; i += 2; continue
		if c == "`":
			var end := s.find("`", i + 1)
			if end > i:
				_put(out, text, as_); text = ""; var a := as_.duplicate(); a.c = true; _put(out, s.substr(i + 1, end - i - 1), a); i = end + 1; continue
		elif c == "<" and s.substr(i, 5) == "<img ":
			var end := s.find(">", i)
			if end > i:
				_put(out, text, as_); text = ""; var tag := s.substr(i, end - i)
				var r := as_.duplicate(); r.t = ""; r.img = _attr(tag, "src"); r.w = _attr(tag, "width").to_int(); out.append(r); i = end + 1; continue
		elif c == "[" or (c == "!" and i + 1 < n and s[i + 1] == "["):
			var from := i + (1 if c == "!" else 0); var close := _close(s, from)
			if close > 0 and close + 1 < n and s[close + 1] == "(":
				var end := s.find(")", close + 2)
				if end > 0:
					_put(out, text, as_); text = ""; var url := s.substr(close + 2, end - close - 2); var a := as_.duplicate()
					if c == "!": a.t = ""; a.img = url; a.w = 0; out.append(a)
					else: a.url = url; _inline(s.substr(from + 1, close - from - 1), a, out)
					i = end + 1; continue
		elif c == "*":
			var mark := "**" if s.substr(i, 2) == "**" else "*"; var end := _mate(s, i + mark.length(), mark)
			if end > 0:
				_put(out, text, as_); text = ""; var a := as_.duplicate(); a["b" if mark == "**" else "i"] = true
				_inline(s.substr(i + mark.length(), end - i - mark.length()), a, out); i = end + mark.length(); continue
			text += mark; i += mark.length(); continue
		text += c; i += 1
	_put(out, text, as_)

static func _attr(tag: String, name: String) -> String:
	var m := _regex(name + "=\"([^\"]*)\"").search(tag)
	return m.get_string(1) if m else ""

## The `]` that closes the `[` at `from`, or -1.
static func _close(s: String, from: int) -> int:
	var depth := 0; var i := from
	while i < s.length():
		if s[i] == "`": i = maxi(i, s.find("`", i + 1))
		elif s[i] == "[": depth += 1
		elif s[i] == "]":
			depth -= 1
			if depth == 0: return i
		i += 1
	return -1

## Where the emphasis opened before `from` ends, or -1. Code is passed over.
static func _mate(s: String, from: int, mark: String) -> int:
	if from >= s.length() or s[from] == " ": return -1
	var i := from
	while i < s.length():
		if s[i] == "`": i = maxi(i, s.find("`", i + 1))
		elif s[i] == "*":
			var two := s.substr(i, 2) == "**"
			if mark == "**" and two and s[i - 1] != " ":
				while s.substr(i + 2, 1) == "*": i += 1   # `**a *b***`: the inner one closes first
				return i
			if mark == "*" and not two and s[i - 1] != " " and i > from: return i
			if mark == "*" and two:
				var end := _mate(s, i + 2, "**")
				i = end + 1 if end > 0 else i + 1
		i += 1
	return -1

## Builds what `search` looks through. Sections that are spoilers, those inside `<details>`, are not in it.
static func ready_() -> void:
	if _index: return
	for g: Array in groups():
		for id: String in g[1]:
			var p := page(id)
			if not p: continue
			var head := ""; var at := ""; var text := PackedStringArray(); var hidden := false
			for b: Dictionary in p.blocks + [{k = "h", level = 0, runs = [], slug = ""}]:
				if b.k == "h" and b.level != 1:
					if not hidden and (head != "" or text): _section(p, at, head, " ".join(text))
					head = plain(b.runs); at = b.slug; text = PackedStringArray(); hidden = b.has("hide")
				elif not b.has("hide"): text.append(_words(b))
	# `search` must not build it twice should a page have no section
	if not _index: _index.append({page = "", slug = "", title = "", head = "", text = "", low = "", ltitle = "", lhead = "", all = ""})

static func _section(p: Dictionary, at: String, head: String, text: String) -> void:
	text = _regex("\\s+").sub(text, " ", true).strip_edges()
	var r := {page = p.id, slug = at, title = p.title, head = head, text = text, low = text.to_lower(), ltitle = String(p.title).to_lower(), lhead = head.to_lower()}
	r.all = "%s\n%s\n%s" % [r.ltitle, r.lhead, r.low]
	_index.append(r)

static func _words(b: Dictionary) -> String:
	match b.k:
		"p", "li", "h": return plain(b.runs)
		"img": return b.alt
		"code": return b.text
		"flow": return " ".join(PackedStringArray(b.nodes.values()))
	var s := PackedStringArray()
	for row: Array in [b.head] + b.rows:
		if row: s.append(", ".join(PackedStringArray(row.map(func(c): return plain(c).strip_edges()).filter(func(c): return c != ""))))
	return ". ".join(s)

static func search(text: String, most := 40) -> Array:
	var q := " ".join(text.to_lower().split(" ", false))
	if q.length() < 2: return []
	ready_()
	var words := q.split(" "); var found: Array = []
	for n in _index.size():
		var r: Dictionary = _index[n]; var all: String = r.all; var miss := false
		for w in words:
			if not all.contains(w): miss = true; break
		if miss or r.page == "": continue
		var rank := 4
		if String(r.ltitle).contains(q): rank = 0
		elif _has_all(r.ltitle, words): rank = 1
		elif _has_all(r.lhead, words): rank = 2
		elif String(r.low).contains(q): rank = 3
		found.append([rank, n])
	found.sort()
	var out: Array = []
	for f: Array in found.slice(0, most):
		var r: Dictionary = _index[f[1]]; var low: String = r.low; var at := low.find(q); var hits := 0
		for w in words:
			var i := low.find(w); hits += low.count(w)
			if not low.contains(q) and i >= 0 and (at < 0 or i < at): at = i
		out.append({page = r.page, slug = r.slug, title = r.title, head = r.head, say = _around(r.text, maxi(at, 0)), hits = hits})
	return out

static func _has_all(s: String, words: PackedStringArray) -> bool:
	for w in words:
		if not s.contains(w): return false
	return true

## About 90 characters of `text` around `at`, cut between words.
static func _around(text: String, at: int) -> String:
	var from := maxi(0, mini(at - 30, text.length() - 90))
	if from > 0:
		var space := text.find(" ", from - 1)
		from = space + 1 if space >= 0 and space < at else at
	var to := mini(text.length(), from + 90)
	if to < text.length():
		var space := text.rfind(" ", to)
		if space > maxi(at, from): to = space
	return ("… " if from > 0 else "") + text.substr(from, to - from) + (" …" if to < text.length() else "")

## [page id, slug, row] for a thing in the game, or []. kind: building, thing, beast, window, feature or item.
static func about(kind: String, what: String) -> Array:
	var to := ""; var name := ""
	match kind:
		"building":
			to = BUILDINGS.get(what, ""); name = Data.BUILDINGS.get(what, {}).get("name", "")
		"thing":
			to = THINGS.get(what, ""); name = Data.ENEMIES.get(what, {}).get("name", "")
		"beast":
			if Data.BEASTS.has(what): to = BEASTS
		"window": to = WINDOWS.get(what, "")
		"feature": to = FEATURES.get(what, "")
		"item":
			if Data.ITEMS.has(what): to = ITEMS; name = Data.ITEMS[what].name
	if to == "": return []
	var id := to.get_slice("#", 0); var at := to.get_slice("#", 1) if to.contains("#") else ""
	# items are told by their row in items-and-recipes, everything else only if the section it leads to has one
	if name != "" and kind != "item" and not _has_row(page(id), at, name): name = ""
	return [id, at, name]

static func _has_row(p: Dictionary, at: String, name: String) -> bool:
	var here := at == ""
	for b: Dictionary in p.get("blocks", []):
		if b.k == "h" and at != "":
			if b.slug == at: here = true
			elif here and b.level <= 2: break
		elif here and b.k == "table":
			for row: Array in b.rows:
				for cell: Array in row:
					if plain(cell).strip_edges() == name: return true
	return false

## Where a link on page `from` leads: ["page", id, slug] or ["web", address].
static func link(from: String, url: String) -> Array:
	if _regex("^[a-z]+:").search(url): return ["web", url]
	var file := url.get_slice("#", 0); var at := url.get_slice("#", 1) if url.contains("#") else ""
	if file == "": return ["page", from, at]
	var to := "docs/wiki".path_join(file).simplify_path()
	if to.get_base_dir() == "docs/wiki" and to.ends_with(".md") and to.get_file() != "README.md": return ["page", to.get_file().get_basename(), at]
	while to.begins_with("../"): to = to.substr(3)
	return ["web", REPO + "blob/main/" + to + ("#" + at if at else "")]

static func path(src: String) -> String:
	return "res://" + "docs/wiki".path_join(src).simplify_path()

## A picture of a page, decoded from its bytes: in exports the same path holds WebP. null if it is missing. Safe on worker threads.
static func picture(src: String) -> Image:
	var file := path(src)
	if not FileAccess.file_exists(file): return null
	var bytes := FileAccess.get_file_as_bytes(file)
	if bytes.size() < 4: return null
	var img := Image.new()
	var head := bytes.slice(0, 4)
	var err := img.load_webp_from_buffer(bytes) if head == "RIFF".to_ascii_buffer() else (img.load_png_from_buffer(bytes) if head[0] == 0x89 else img.load_jpg_from_buffer(bytes))
	return img if err == OK else null

## How tall such a picture is for its width, out of its first bytes: its place on the page is kept free until it is decoded.
static func shape(src: String) -> float: return shape_of(path(src))
static func shape_of(file: String) -> float:
	var f := FileAccess.open(file, FileAccess.READ); if f == null: return 0.5625
	var b := f.get_buffer(30)
	if b.size() == 30 and b.slice(0, 4) == "RIFF".to_ascii_buffer() and b.slice(12, 16) == "VP8 ".to_ascii_buffer(): return float(b.decode_u16(28) & 0x3fff) / maxi(1, b.decode_u16(26) & 0x3fff)
	if b.size() < 30 or b[0] != 0xff or b[1] != 0xd8: return 0.5625
	f.big_endian = true; f.seek(2)
	while f.get_position() + 9 < f.get_length():   # from one part of a JPEG to the next, until the one with its size
		var mark := f.get_16(); var next := f.get_position() + f.get_16()
		if mark in [0xffc0, 0xffc1, 0xffc2]: f.get_8(); var tall := f.get_16(); return float(tall) / maxi(1, f.get_16())
		f.seek(next)
	return 0.5625
