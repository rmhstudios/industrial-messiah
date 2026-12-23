class_name RT
extends RefCounted
## Answers one question: can this machine trace rays in hardware? Used by settings and the renderer.
static func why() -> String:
	if OS.get_name() == "macOS": return "Godot has no Metal ray tracing yet."
	var rd := RenderingServer.get_rendering_device(); if rd == null: return "Needs the Forward+ renderer."
	if not rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE): return "This graphics card or driver has no Vulkan ray tracing."
	return ""
static func supported() -> bool: return why() == ""
