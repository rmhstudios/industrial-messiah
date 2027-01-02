class_name RT
extends RefCounted
## Answers one question: can this machine trace rays in hardware? Used by settings and the renderer.
static var broken := ""   ## what went wrong when it was tried
static func why() -> String:
	if broken != "": return broken
	var rd := RenderingServer.get_rendering_device(); if rd == null: return "Needs the Forward+ renderer."
	if on_mac(): return "" if MacRays.can(rd.get_driver_resource(RenderingDevice.DRIVER_RESOURCE_LOGICAL_DEVICE, RID(), 0)) else "This Mac cannot trace rays."
	if not rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE): return "This graphics card or driver has no Vulkan ray tracing."
	return ""
## Godot's Metal driver cannot trace, so there our own code does. See "On a Mac" in docs/rendering/ray-tracing.md.
static func on_mac() -> bool: return RenderingServer.get_current_rendering_driver_name() == "metal"
static func supported() -> bool: return why() == ""
