extends Node
## `--watch 4`: a line every so many seconds about what the game takes and what has become more. `--blind` leaves out the 3D picture, so the rest runs fast. See tools/ci/fresh.sh.
var every := 2.0; var blind := false; var _t := 0.0; var _n := 0; var _all := 0.0; var _worst := 0.0
func _process(dt: float) -> void:
	if blind: get_viewport().disable_3d = true
	_t += dt; _all += dt; _n += 1; _worst = maxf(_worst, dt); if _t < every: return
	var mb := 1048576.0
	var i := func(k: int) -> int: return RenderingServer.get_rendering_info(k)
	var p := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION].map(i)
	print("WATCH %4.0f s  fps %.1f worst %.0f ms  scale %.2f  draws %d  tris %.2f M  video %.0f MB = textures %.0f + buffers %.0f  heap %.0f MB  nodes %d orphans %d resources %d objects %d  pipelines %s" % [_all, _n / _t, _worst * 1000.0, (Settings.scene if Settings.scene else get_viewport()).scaling_3d_scale, i.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), i.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, i.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / mb, i.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / mb, i.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / mb, OS.get_static_memory_usage() / mb, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), p])
	var now := {}; _count(get_tree().root, now); var up := []
	for k in now: if now[k] > _was.get(k, 0) and not _was.is_empty(): up.append([now[k] - _was.get(k, 0), k])
	up.sort_custom(func(a, b): return a[0] > b[0]); _was = now
	for u in up.slice(0, 6): print("  GROWS +%d  %s" % u)
	_t = 0.0; _n = 0; _worst = 0.0
var _was := {}
## How many there are of each kind of node under each kind of parent.
func _count(n: Node, d: Dictionary) -> void:
	@warning_ignore("incompatible_ternary")
	var sc = n.get_script(); var k := "%s %s in %s" % [n.get_class(), sc.resource_path.get_file() if sc else "", n.get_parent().get_path() if n.get_parent() and n.get_parent().get_child_count() > 0 else ""]
	k = _digits.sub(k, "#", true); d[k] = d.get(k, 0) + 1
	for c in n.get_children(true): _count(c, d)
var _digits := RegEx.create_from_string("[0-9]+")
