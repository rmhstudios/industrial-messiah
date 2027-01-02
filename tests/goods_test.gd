extends Node
## Goods you can tell apart without their colour, see Goods: each has a drawing of its own, and the black shadows of two never lie on each other much.
var fails := 0; var n := 0
func ok(c: bool, what: String) -> void:
	n += 1; if not c: fails += 1; print("  FAIL ", what)
const N := 24       ## dots a side
const MOST := 0.8   ## of what two shadows cover together, how much they may share
## The shadow of a drawing: which dots of a grid its shapes cover.
static func shadow(item: String) -> PackedByteArray:
	var out := PackedByteArray(); out.resize(N * N)
	for q: Array in Goods.DRAWN[item]:
		var line: bool = q[0].begins_with("~"); var at := PackedVector2Array(); for i in range(2 if line else 1, q.size() - 1, 2): at.append(Vector2(q[i], q[i + 1]) * N / Goods.SIDE)
		for i in N * N:
			if out[i]: continue
			var p := Vector2(i % N, floorf(float(i) / N)) + Vector2(0.5, 0.5)
			if line:
				for j in at.size() - 1: if p.distance_to(Geometry2D.get_closest_point_to_segment(p, at[j], at[j + 1])) <= q[1] * 0.5 * N / Goods.SIDE: out[i] = 1
			elif q.size() == 4: out[i] = int(p.distance_to(Vector2(q[1], q[2]) * N / Goods.SIDE) <= q[3] * N / Goods.SIDE)
			else: out[i] = int(Geometry2D.is_point_in_polygon(p, at))
	return out

func test_goods_drawn() -> void:
	for k: String in Data.ITEMS: ok(Goods.DRAWN.has(k), "%s has no picture, see Goods" % k)
	for k: String in Goods.DRAWN:
		ok(Data.ITEMS.has(k), "%s is drawn and is no good" % k)
		for q: Array in Goods.DRAWN[k]:
			var line: bool = q[0].begins_with("~"); var count := q.size() - (2 if line else 1); var half: float = q[1] * 0.5 if line else q[3] if count == 3 else 0.0
			ok(q[0].lstrip("-~") in ["c", "hi", "lo"] and (count >= 4 and count % 2 == 0 if line else count == 3 or count >= 6 and count % 2 == 0), "%s: what is %s" % [k, q])
			var out := false; for i in range(2 if line else 1, 3 if count == 3 else q.size()): out = out or q[i] < half or q[i] > Goods.SIDE - half
			ok(not out, "%s leaves its square: %s" % [k, q])
		var i := Goods.texture(k).get_image(); ok(i.get_width() == Goods.PX and not i.get_used_rect().size.x < Goods.PX / 2.0, "%s comes out as a picture" % k)

func test_goods_apart() -> void:
	var of := {}; for k: String in Data.ITEMS: if Goods.DRAWN.has(k): of[k] = shadow(k)
	var nearest := [0.0, "", ""]; var keys := of.keys()
	for a in keys.size(): for b in a:
		var both := 0; var any := 0; for i in N * N: both += of[keys[a]][i] & of[keys[b]][i]; any += of[keys[a]][i] | of[keys[b]][i]
		var share := float(both) / maxi(any, 1); if share > nearest[0]: nearest = [share, keys[a], keys[b]]
		if share > MOST: ok(false, "%s and %s have one shape: %.2f" % [keys[a], keys[b], share])
	print("  the nearest two: %s and %s, %.2f" % [nearest[1], nearest[2], nearest[0]]); ok(nearest[0] > 0.0 and nearest[0] <= MOST, "told apart by shape")
