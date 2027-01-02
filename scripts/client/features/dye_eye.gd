class_name DyeEye extends SubViewport
## The middle of the finished picture, 9 by 9 pixels, one to one. It draws only while it is open and is read without anybody waiting for
## the graphics card: the answer to `ask` comes a few frames later.

const N := 9
const CLEAR := 3   ## frames after which a change of the interface is out of what it reads: it copies the picture of the frame before
var _pic := TextureRect.new()

## Without a screen there is no picture to read.
static func sees() -> bool: return RenderingServer.get_rendering_device() != null
func _init() -> void:
	size = Vector2i(N, N); disable_3d = true; gui_disable_input = true; render_target_update_mode = UPDATE_DISABLED
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; _pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _pic.stretch_mode = TextureRect.STRETCH_SCALE; add_child(_pic)
func _ready() -> void: if sees(): _pic.texture = get_tree().root.get_texture()
## times: UPDATE_ALWAYS until it is shut, or UPDATE_ONCE.
func open(times := UPDATE_ALWAYS) -> void: if sees(): fit(get_tree().root.size); render_target_update_mode = times
func shut() -> void: render_target_update_mode = UPDATE_DISABLED
## Lays the middle of a window of that many pixels over the nine. Not by the size of the texture: that is in units of the interface, and at
## any other scale than 1 the picture would shrink until the ring round the middle was in it.
@warning_ignore("integer_division")
func fit(window: Vector2i) -> void: _pic.size = Vector2(window); _pic.position = -Vector2((window - Vector2i(N, N)) / 2)
## to: gets the pixels, RGBA8.
func ask(to: Callable) -> void:
	fit(get_tree().root.size); RenderingServer.call_on_render_thread(_read.bind(get_texture().get_rid(), to))
static func _read(t: RID, to: Callable) -> void:   # static: the answer may come when this is long gone
	RenderingServer.get_rendering_device().texture_get_data_async(RenderingServer.texture_get_rd_texture(t), 0, func(px: PackedByteArray): _answer.call_deferred(px, to))
static func _answer(px: PackedByteArray, to: Callable) -> void: if to.is_valid(): to.call(px)
