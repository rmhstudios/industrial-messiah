class_name Mats
extends RefCounted
## Turns Blender material slots into game materials and caches models split into parts.

## slot: [texture, tint, uv scale, detail, bump, metallic, roughness, dust, seams]
const SLOTS := {
	hull = ["metal", Color("5f5a52"), 0.30, 1.1, 1.3, 0.3, 0.58, 0.6, 1.35], hull2 = ["metal", Color("37352f"), 0.30, 0.9, 1.2, 0.3, 0.58, 0.8, 0.9], dark = ["metal", Color("25221f"), 0.4, 0.9, 1.0, 0.5, 0.5, 0.55, 0.0],
	steel = ["rust", Color("7d7b77"), 0.4, 0.6, 0.8, 0.85, 0.38, 0.35, 0.0], concrete = ["concrete", Color("887662"), 0.16, 1.55, 1.7, 0.0, 0.9, 0.55, 2.4], concrete2 = ["concrete", Color("5c5044"), 0.16, 1.55, 1.7, 0.0, 0.9, 0.7, 0.0],
	copper = ["rust", Color("8a4a2c"), 0.5, 0.5, 0.7, 0.8, 0.42, 0.35, 0.0], gold = ["metal", Color("c79043"), 0.6, 0.4, 0.4, 1.0, 0.28, 0.12, 0.0], rubber = ["leather", Color("191715"), 0.5, 0.8, 1.5, 0.0, 0.85, 0.95, 0.0],
	glass = ["metal", Color("0d1718"), 0.5, 0.2, 0.1, 0.4, 0.10, 0.28, 0.0], cloth = ["cloth", Color("8d7c63"), 1.6, 0.8, 0.9, 0.0, 0.95, 0.55, 0.0], cloth2 = ["cloth", Color("3f3d3a"), 1.8, 0.8, 0.9, 0.0, 0.92, 0.45, 0.0],
	leather = ["leather", Color("35241a"), 1.6, 0.9, 1.0, 0.0, 0.62, 0.3, 0.0], skin = ["leather", Color("8a5d44"), 1.5, 0.25, 0.3, 0.0, 0.58, 0.05, 0.0], worm = ["hide", Color("58453a"), 0.13, 1.5, 3.2, 0.0, 0.74, 0.34, 0.0], wormin = ["hide", Color("32160f"), 0.3, 1.0, 1.6, 0.0, 0.42, 0.0, 0.0],
	tooth = ["leather", Color("d8c9a8"), 0.8, 0.5, 0.5, 0.0, 0.42, 0.05, 0.0], rock = ["rock", Color("7d5a40"), 0.18, 1.3, 2.0, 0.0, 0.95, 0.75, 0.0], spice = ["sand", Color("a84a16"), 0.8, 1.0, 1.5, 0.0, 0.7, 0.0, 0.0],
	belt = ["leather", Color("22211f"), 0.7, 0.5, 0.6, 0.0, 0.78, 0.0, 0.0], horn = ["hide", Color("3d3b3a"), 0.16, 1.25, 2.2, 0.0, 0.60, 0.26, 0.0], sail = ["cloth", Color("9a7a52"), 0.9, 0.7, 0.7, 0.0, 0.9, 0.12, 0.0],
	armour = ["metal", Color("3a3833"), 0.34, 0.8, 0.8, 0.55, 0.44, 0.30, 0.0], armour2 = ["metal", Color("232220"), 0.34, 0.8, 0.8, 0.55, 0.42, 0.34, 0.0], strut = ["metal", Color("2b2926"), 0.5, 0.7, 0.6, 0.6, 0.42, 0.14, 0.0], pit = ["metal", Color("0b0a09"), 0.5, 0.5, 0.5, 0.0, 0.95, 0.10, 0.0], film = ["metal", Color("1d1814"), 0.5, 0.0, 0.0, 0.0, 0.22, 0.0, 0.0], quilt = ["cloth", Color("4c4a47"), 2.4, 0.9, 1.1, 0.0, 0.9, 0.5, 0.0],
	house = ["cloth", Color("a8521a"), 0.8, 0.7, 0.6, 0.0, 0.85, 0.35, 0.0], wing = ["metal", Color("a39a8c"), 0.6, 0.4, 0.4, 0.35, 0.45, 0.25, 0.0], duck = ["leather", Color("e5b21c"), 0.5, 0.2, 0.2, 0.0, 0.4, 0.15, 0.0], brick = ["concrete", Color("b08d62"), 0.4, 1.0, 1.4, 0.0, 0.95, 0.5, 0.2],
	white = ["metal", Color("c7bdac"), 0.5, 0.5, 0.6, 0.1, 0.6, 0.2, 0.0], water = ["metal", Color("2f6f9a"), 0.5, 0.2, 0.2, 0.0, 0.1, 0.0, 0.0],
	stone = ["concrete", Color("8d7b66"), 0.13, 1.35, 1.6, 0.0, 0.9, 0.6, 0.0],   # concrete whose joints are modelled
	husk = ["rust", Color("6b5a4b"), 0.32, 1.1, 1.3, 0.12, 0.88, 0.95, 1.35], rust = ["rust", Color("6a4330"), 0.45, 1.0, 1.3, 0.35, 0.78, 0.5, 0.0],
	paint = ["metal", Color("c2b69c"), 0.22, 1.3, 1.6, 0.05, 0.86, 0.62, 0.0], paint2 = ["metal", Color("8b8271"), 0.22, 1.3, 1.6, 0.1, 0.82, 0.62, 0.0], oxide = ["metal", Color("96301a"), 0.22, 1.1, 1.6, 0.05, 0.82, 0.32, 0.0],
	armour_a = ["metal", Color("b9ab8e"), 0.30, 1.3, 1.6, 0.05, 0.84, 0.62, 1.55], armour_b = ["metal", Color("7f7564"), 0.30, 1.3, 1.6, 0.1, 0.80, 0.62, 1.55], armour_c = ["metal", Color("8f2f1b"), 0.30, 1.1, 1.6, 0.05, 0.80, 0.36, 1.55],   # riveted sheets a person can judge the size by
	enamel = ["metal", Color("efe4c8"), 0.5, 0.0, 0.10, 0.0, 0.45, 0.0, 0.0], pane = ["metal", Color("0d1718"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], tube = ["metal", Color("0d1718"), 0.5, 0.0, 0.0, 0.0, 0.1, 0.0, 0.0], paper = ["metal", Color("b3996b"), 0.5, 0.0, 0.0, 0.0, 0.9, 0.0, 0.0],   # shaders of their own
	glow = ["metal", Color("1a0d06"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0], glowblue = ["metal", Color("060d1a"), 0.5, 0.0, 0.0, 0.0, 0.5, 0.0, 0.0],
}
## How edges look where they are rubbed: bare metal, pale concrete, faded cloth.
const WEAR := {
	hull = [["wear", 0.8], ["wear_tint", Color("a89a88")], ["wear_metal", 0.85], ["wear_rough", 0.34]], concrete = [["wear", 0.5], ["wear_tint", Color("b49c7e")], ["wear_metal", 0.0], ["wear_rough", 0.95]],
	cloth = [["wear", 0.35], ["wear_tint", Color("a2927b")], ["wear_metal", 0.0], ["wear_rough", 0.95]], leather = [["wear", 0.6], ["wear_tint", Color("7d5e44")], ["wear_metal", 0.0], ["wear_rough", 0.5]],
	inner = [["wear", 0.0]], blade = [["wear", 0.10], ["wear_tint", Color("8d8272")], ["wear_metal", 0.85], ["wear_rough", 0.36]], armour = [["wear", 0.55], ["wear_tint", Color("8d8272")], ["wear_metal", 0.85], ["wear_rough", 0.36]], strut = [["wear", 0.12], ["wear_tint", Color("8d8272")], ["wear_metal", 0.85], ["wear_rough", 0.36]], copper = [["wear", 0.8], ["wear_tint", Color("d08d5c")], ["wear_metal", 0.95], ["wear_rough", 0.28]], white = [["wear", 0.85], ["wear_tint", Color("5a5046")], ["wear_metal", 0.2], ["wear_rough", 0.6]],
	rust = [["wear", 0.6], ["wear_tint", Color("9a6a4a")], ["wear_metal", 0.15], ["wear_rough", 0.72]],   # rubbed rust is bare and pale, never polished
	horn = [["wear", 0.45], ["wear_tint", Color("8a7458")], ["wear_metal", 0.0], ["wear_rough", 0.7]], worm = [["wear", 0.2], ["wear_tint", Color("8f7355")], ["wear_metal", 0.0], ["wear_rough", 0.8]], rock = [["wear", 0.45], ["wear_tint", Color("b08a66")], ["wear_metal", 0.0], ["wear_rough", 0.95]],
	armour_a = [["wear", 0.7], ["wear_tint", Color("4a3527")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.8], ["flake", 1.0]], armour_c = [["wear", 0.7], ["wear_tint", Color("8b7a66")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.6], ["flake", 0.9]],
	paint = [["wear", 0.6], ["wear_tint", Color("4a3527")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 1.0]], oxide = [["wear", 0.6], ["wear_tint", Color("8b7a66")], ["wear_metal", 0.4], ["wear_rough", 0.6], ["grime", 0.6]],
	skin = [["wear", 0.0]], glow = [["wear", 0.0]], glowblue = [["wear", 0.0]], glass = [["wear", 0.08], ["wear_tint", Color("6b7070")], ["wear_metal", 0.0], ["wear_rough", 0.3]],
}
const SAME := {paint2 = "paint", armour_b = "armour_a", pit = "skin", armour2 = "armour", husk = "concrete", cloth2 = "cloth", quilt = "cloth", house = "cloth", sail = "cloth", concrete2 = "concrete", stone = "concrete", brick = "concrete", rubber = "leather", belt = "leather", duck = "skin", tooth = "skin", wormin = "skin", water = "skin", spice = "skin"}
## what each part does, see clockwork() in surf.gdshaderinc. 9: the body has small moving parts of its own, made with M.rig in models.py
const ANIM := {"belt1/body": 6, "belt2/body": 6, "belt3/body": 6, "sorter/body": 6, "tunnel/body": 6, "corner_l/body": 7, "corner_r/body": 8, "derrick/drill": 12, "miner/drill": 11, "sandpump/fan": 1, "turbine/rotor": 2, "assembler/arm": 4, "thumper/ram": 3, "hub/dish": 5, "repair/arm": 16, "turret/head": 13, "harpoon/head": 18, "solar/panel": 14, "seller/pod": 15, "catapult/arm": 17, "door/leaf": 19, "harvester/tread": 10,
	"smelter/body": 9, "refinery/body": 9, "generator/body": 9, "reactor/body": 9, "windtrap/body": 9, "splitter/body": 9,
	"garage/gate": 20, "study/orrery": 21, "study/sand": 22, "workshop/ram": 23, "workshop/stone": 24, "airfield/sock": 25}
static var _tex := {}; static var _mat := {}; static var _model := {}
static var joints: ImageTexture; static var capes: ImageTexture

static func tex(n: String) -> Texture2D:
	if not _tex.has(n): _tex[n] = _fit(load("res://assets/textures/%s.png" % n))
	return _tex[n]
static func kind(m: Material) -> String:   ## the name `slot` made it by
	for k in _mat: if _mat[k] == m: return String(k).get_slice("/", 0)
	return ""
## Half size on the lowest setting: the biggest level is left out. A processor that has to draw by itself (screenshots on
## machines without a graphics card) gets them unpacked, because it would unpack every texel at every read.
static func _fit(t: Texture2D) -> Texture2D:
	if DisplayServer.get_name() == "headless": return t
	var soft := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU
	if not soft and Settings.v.tex > 0: return t
	var i := t.get_image()
	if Settings.v.tex == 0 and i.has_mipmaps(): i = Image.create_from_data(i.get_width() / 2, i.get_height() / 2, i.get_mipmap_count() > 1, i.get_format(), i.get_data().slice(i.get_mipmap_offset(1)))
	if soft and i.is_compressed(): i.decompress()
	return ImageTexture.create_from_image(i)
static func slot(n: String, anim := 0, figure := false, flies := false) -> ShaderMaterial:
	var key := "%s/%d/%s/%s" % [n, anim, figure, flies]
	if _mat.has(key): return _mat[key]
	var s: Array = SLOTS.get(n, SLOTS.hull); var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % ("figure" if figure else (n if n in ["film", "pane", "tube", "paper"] else "surf")))
	for p in [["det", tex(s[0])], ["det_n", tex(s[0] + "_n")], ["tint", s[1]], ["uv_scale", s[2]], ["detail", s[3]], ["bump", s[4]], ["metallic", s[5]], ["rough", s[6]], ["dust", s[7]], ["seams", s[8]], ["anim", anim]]: m.set_shader_parameter(p[0], p[1])
	for p in WEAR[SAME.get(n, n if WEAR.has(n) else "hull")]: m.set_shader_parameter(p[0], p[1])
	if n == "glow": m.set_shader_parameter("glow", Color(1.0, 0.44, 0.13)); m.set_shader_parameter("glow_power", 2.6)
	elif n == "glowblue": m.set_shader_parameter("glow", Color(0.22, 0.55, 1.0)); m.set_shader_parameter("glow_power", 2.4)
	m.set_shader_parameter("noise_t", tex("noise")); m.set_shader_parameter("joint", 1 if n == "concrete" else (2 if n.begins_with("hull") or n.begins_with("armour_") else 0)); m.set_shader_parameter("macro", 0.0 if n.begins_with("glow") or n in ["glass", "belt", "water"] else (1.5 if n.begins_with("concrete") else 1.0))
	if n == "belt": m.set_shader_parameter("chevrons", true)
	if flies or n in ["horn", "worm", "wormin", "tooth", "sail", "blade", "inner"]: m.set_shader_parameter("settle", 0.0)
	if n in ["paint", "paint2", "oxide", "armour_a", "armour_b", "armour_c"]: m.set_shader_parameter("settle", 0.6)
	if n == "sail": m.set_shader_parameter("through", 0.55)
	if figure:
		m.set_shader_parameter("joints", joints); m.set_shader_parameter("capes", capes); m.set_shader_parameter("house_slot", n == "house"); m.set_shader_parameter("uv_scale", s[2] * 2.0)
		if n.begins_with("cloth") or n == "house": m.set_shader_parameter("soft", true)
		m.set_shader_parameter("dust", s[7] * 0.45)
	_mat[key] = m; return m

## -> [{name, mesh, xf}] with materials assigned.
static func model(n: String, figure := false) -> Array:
	if _model.has(n): return _model[n]
	var r := []; var root: Node = (load("res://assets/models/%s.glb" % n) as PackedScene).instantiate()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var x := mi.transform; var q := mi.get_parent()
		while q is Node3D and q != root: x = q.transform * x; q = q.get_parent()
		var a: int = ANIM.get(n + "/" + mi.name, 0)
		for i in mi.mesh.get_surface_count():
			var om := mi.mesh.surface_get_material(i); mi.mesh.surface_set_material(i, slot(om.resource_name if om else "hull", a, figure, n in Lifter.KIT))
		r.append({name = String(mi.name), mesh = mi.mesh, xf = x})
	root.free(); _model[n] = r; return r

## A Node3D with one MeshInstance3D per part.
static func node(n: String) -> Node3D:
	var r := Node3D.new(); r.name = n
	for p in model(n): var m := MeshInstance3D.new(); m.name = p.name; m.mesh = p.mesh; m.transform = p.xf; r.add_child(m)
	if n == "thopter": Flyer.dress(r)
	if n == "harvester": EntView.treads(r)
	if n in Lifter.KIT: Lifter.dress(r)
	return r
static func multi(mesh: Mesh, cap: int, custom := true, colors := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.use_colors = colors; mm.mesh = mesh; mm.instance_count = cap; mm.visible_instance_count = 0
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; return i
