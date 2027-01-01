extends Feature
## Serpents that carry you: the crooked one itself under its rider, drawn over the bones that NativeWorms moves, and the skins that serpents
## of the grass leave behind. The rules are in scripts/sim/parts/brood.gd.

const UNIT := 1.75     ## how much larger than built the models of a serpent are drawn, as native/src/worm.rs has it
const FAR := 320.0     ## metres beyond which the plainer models will do
const MOST := 8        ## crooked ones at once, one for everybody
const RINGS := 24      ## rings of a serpent, see native/src/worm.rs
var owners := {}       ## id of a serpent -> the peer it came for
var _skins: Array = []
var _mm := {}          ## model -> [[MultiMesh, the part's place in the model]]
var _shown := {}       ## what has been shed and seen

func _ready() -> void:
	for n: String in ["head", "neck", "seg", "tail"]: for f: String in ["", "_far"]: _make(n + f, MOST * (RINGS - 2 if n == "seg" else 1))
	_make("sloughed", 16); _make("sloughed_far", 16)
func _make(n: String, cap: int) -> void:
	var l := []
	for q: Dictionary in Mats.model("serpent/" + n):
		var i := Mats.multi(q.mesh, cap); i.custom_aabb = AABB(Vector3(-1200, -80, -1200), Vector3(2400, 500, 2400)); add_child(i); l.append([i.multimesh, q.xf])
	_mm[n] = l
func _draw(n: String, at: Array) -> void:
	for q: Array in _mm[n]:
		var m: MultiMesh = q[0]; var count := mini(at.size(), m.instance_count)
		for i in count: m.set_instance_transform(i, (at[i] as Transform3D) * (q[1] as Transform3D)); m.set_instance_custom_data(i, Color(0, 1, fmod(i * 0.618, 1.0), 0))
		m.visible_instance_count = count

## Does that serpent carry you? As `Brood.answers` on the host.
func answers(e: Dictionary) -> bool: return e.sub == "young" or Brood.ours(e.sub) and owners.get(e.id, w.my_id) == w.my_id
func state(d: Dictionary) -> void: owners = d.get("o", {}); _skins = d.get("skins", [])
func warm(stand: Node3D) -> void:
	for n: String in ["head", "neck", "seg", "tail", "sloughed"]: stand.add_child(Mats.node("serpent/" + n))

func step(_dt: float) -> void:
	visible = not w.player.within
	var at := {}; for n: String in _mm: at[n] = []
	var cam := w.cam_pos()
	for e: Dictionary in w.ents.view.values() + w.ents._going:
		if e.kind != "worm" or e.sub != "crooked" or e.node == null: continue
		var rings: Array = w.ents.worms.own(e.id); if rings.size() < RINGS: continue
		var head: Transform3D = e.node.transform; var far := "_far" if head.origin.distance_to(cam) > Levels.plain(FAR) else ""
		at["head" + far].append(head); at["neck" + far].append(rings[0]); at["seg" + far].append_array(rings.slice(1, RINGS - 1)); at["tail" + far].append(rings[RINGS - 1])
	var shown := {}
	for q: Array in _skins:
		var g: float = q[3]; var p := w.terrain.at(Vector2(q[0], q[1])); var far := "_far" if p.distance_to(cam) > Levels.plain(FAR) else ""
		var key := Vector2(q[0], q[1]); shown[key] = true; if not _shown.has(key) and q[4] > Data.BROOD.skin - 2.0: w.fx.burst("petals", p + Vector3.UP * 3.0); w.fx.burst("worm", p)
		at["sloughed" + far].append(Transform3D(Basis(Vector3.UP, q[2]) * Basis.from_scale(Vector3.ONE * g), p + Vector3.DOWN * maxf(0.0, 6.0 - q[4]) * 0.5 * g))   # the garden takes it back
	_shown = shown
	for n: String in _mm: _draw(n, at[n])
