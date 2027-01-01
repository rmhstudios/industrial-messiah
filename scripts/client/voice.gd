extends Node
## Voices of the crew. Opens the microphone while it is needed, sends what is said, and plays the others: from where they
## stand while they are near, on the wind beyond. Sound is worked on in Rust (native/src/voice.rs) and never kept. With another
## tongue on, the words are gone before anything leaves this machine. See "Voices" in docs/NETWORKING.md.

const RATE := 32000.0; const SLOTS := 7; const IDLE := 20.0   ## the microphone closes this long after the last word
var w: World; var ears := []; var muted := {}; var mirror: Control; var trouble := ""   ## ears: who listens. mirror: a switch in the settings, while it is on and in view you hear yourself
var mouth: NativeMouth; var mic: NativeMic; var slots: Array = []; var level := 0.0; var live := false; var _open := false; var _last := -99.0; var _dt := 0.02; var _seed := randi(); var _told := ""; var _said := 0.0; var _fail := 0.0; var _alone := 0.0; var ahead := 0.03   ## ahead: seconds of sound kept ready. Grows when the sound system takes larger bites
var fake := Callable()   ## tests put sound here, as there is no microphone where they run: (seconds) -> PackedVector2Array

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, "Voice"); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master"); mouth = NativeMouth.at(48000.0, _seed)
	for i in SLOTS + 1: slots.append(Slot.new(self, i))
	Net.voice.connect(hear); Net.message.connect(_on); Settings.sound.connect(_opts); _opts()
var _mode := -1; var _dev := ""
func _opts() -> void:
	var i := AudioServer.get_bus_index("Voice"); AudioServer.set_bus_volume_db(i, linear_to_db(maxf(Settings.v.voice_vol, 0.0001)))
	if Settings.v.tongue: _tongue = Settings.v.tongue
	for e: NativeEar in heard.values(): e.aramaic(Settings.v.aramaic)
	if _dev != Settings.v.mic: _dev = Settings.v.mic; shut(); trouble = ""; _fail = 0.0
	if _mode != Settings.v.voice: _mode = Settings.v.voice; if w: Net.listen(_mode > 0)
## From one garden into the next people go on talking, and until that stands everybody is heard on the wind. Who listens and whom you do not want to hear stays.
var over := false: set = _over
func _over(x: bool) -> void:
	over = x; if not x and w == null: _end()
func enter(world: World) -> void:
	w = world; _glow = {}; if not over: ears = []; muted = {}
	over = false; _mode = Settings.v.voice; Net.listen(_mode > 0)
func leave(world: World) -> void:
	if w == world: w = null; if not over: _end()
func _end() -> void: ears = []; heard = {}; shut(); for s in slots: s.stop()
func _on(m: String, d: Variant) -> void:
	if m != "ears" or w == null and not over: return
	ears = d; if w and company() and _mode == 1 and not "voice" in Settings.profile.tips: Settings.profile.tips.append("voice"); Settings.save(); w.hud.toast("Hold {talk} to talk")

# ---------------------------------------------------------------- speaking
## Is anyone there who would hear me?
func company() -> bool: return (w != null or over) and Net.online and _mode > 0 and ears.any(func(id): return id != Net.my_id())
func pressed() -> bool:
	if Pad.held("talk"): return true
	var f := get_viewport().gui_get_focus_owner(); return not f is LineEdit and not Binds.grabbing and Binds.down("talk")
func mirrored() -> bool: return is_instance_valid(mirror) and mirror.on and mirror.is_visible_in_tree()
func _process(dt: float) -> void:
	_dt = maxf(minf(dt, 0.1), _dt - dt * 0.02); var now := Time.get_ticks_msec() * 0.001; var me := mirrored(); var all := company(); var key := me or all and (_mode == 2 or _mode == 1 and pressed())
	if key: _last = now
	elif w and Net.online and _mode == 1 and not all and now > _alone and pressed(): _alone = now + 15.0; w.hud.toast("Nobody is listening")
	if _open and not key and (now - _last > IDLE or not (all or me)): shut()
	elif key and not _open and now > _fail: _begin()
	live = false; if _open: _listen_in(key, me, dt)
	level = lerpf(level, 0.0, 1.0 - exp(-dt * 6.0)); _said = maxf(0.0, _said - dt)
	for s in slots: s.run(_dt)
	if w and w.figs: _shine(dt)
	if trouble != _told: _told = trouble; if trouble != "" and w and w.hud: w.hud.toast(trouble, "bad")
func _begin() -> void:
	if fake.is_valid(): _open = true; mouth = NativeMouth.at(48000.0, _seed); return
	trouble = ""; var names := AudioServer.get_input_device_list(); var d: String = Settings.v.mic if Settings.v.mic in names else "Default"; mic = NativeMic.open(d)
	if mic: _open = true; mouth = NativeMouth.at(NativeMic.rate(), _seed); return
	if AudioServer.input_device != d: AudioServer.input_device = d
	if names.size() > 0 and AudioServer.set_input_device_active(true) == OK: _open = true; mouth = NativeMouth.at(AudioServer.get_input_mix_rate(), _seed)
	else: _lost("No microphone found")
func _lost(t: String) -> void: trouble = t; _fail = Time.get_ticks_msec() * 0.001 + 5.0; shut()   # tries again, not every frame
func shut() -> void:
	if _open and mic == null and not fake.is_valid(): AudioServer.set_input_device_active(false)
	_open = false; mic = null; live = false
func _listen_in(key: bool, me: bool, dt: float) -> void:
	var x: PackedVector2Array
	if fake.is_valid(): x = fake.call(dt)
	elif mic:
		match mic.state():
			2: _lost("The microphone is blocked. Allow it in System Settings, Privacy & Security"); return
			3: _lost("No microphone found"); return
		x = mic.take()
	else: x = AudioServer.get_input_frames(AudioServer.get_input_frames_available())
	for b in mouth.feed(x, key, Settings.v.tongue):
		if me: slots[SLOTS].take(0, b)
		else: Net.talk(b)
	live = key and mouth.live(); if live: _said = 0.35
	level = maxf(level, mouth.level())
## Opens the microphone of a Mac for a moment and says how that went. For `--server x --mic x`.
func trial() -> void:
	var m := NativeMic.open("Default"); var n := 0; for i in 30: await get_tree().create_timer(0.1).timeout; if m: n += m.take().size()
	print("MIC ", "state %d, %d samples" % [m.state(), n] if m else "left to the engine"); m = null; await get_tree().create_timer(0.5).timeout; print("MIC closed")
func swap_tongue() -> void:
	Settings.put("tongue", 0 if Settings.v.tongue else _tongue); if w: w.hud.toast(["You speak plainly", "You speak with the tongue of angels", "You speak Aramaic"][Settings.v.tongue])
var _tongue := 1   ## the one the key turns on: the last that was chosen

# ---------------------------------------------------------------- hearing
## The ear for each speaker. It is kept, as in Aramaic it knows their voice and how far the phrase has come. Your own echo stays as you send it.
var heard := {}
func ear_of(id: int, sown: int) -> NativeEar:
	if heard.has(id): heard[id].again(); return heard[id]
	var e := NativeEar.at(sown); if id: heard[id] = e; e.aramaic(Settings.v.aramaic)
	return e
func hear(id: int, b: PackedByteArray) -> void:
	if w == null and not over or _mode == 0 or muted.has(id) or id == Net.my_id(): return
	var free: Slot = null
	for i in SLOTS:
		if slots[i].who == id: slots[i].take(id, b); return
		if free == null and slots[i].who == -1: free = slots[i]
	if free: free.take(id, b)
func mute(id: int, on: bool) -> void:
	muted.erase(id); if not on: return
	muted[id] = true; for s in slots: if s.who == id: s.stop()
## Who is speaking: [id, loudness, in another tongue than they spoke]. You come first.
var staged := []   ## for pictures of the interface
func speaking() -> Array:
	if staged: return staged
	var out := []; if _said > 0.0 and w and not mirrored(): out.append([w.my_id, level, Settings.v.tongue > 0])
	for i in SLOTS: if slots[i].who != -1 and slots[i].ear.speaking(): out.append([slots[i].who, slots[i].ear.level(), slots[i].ear.foreign()])
	return out
## The halo and the eyes of whoever speaks brighten with the voice.
var _glow := {}
func _shine(dt: float) -> void:
	for s in speaking(): _glow[s[0]] = maxf(_glow.get(s[0], 0.0), clampf(s[1] * 5.0, 0.15, 1.0))
	for id: int in _glow.keys():
		w.figs.shine(id, _glow[id]); _glow[id] -= dt * 1.6
		if _glow[id] <= 0.0: w.figs.shine(id, 0.0); _glow.erase(id)
## The body of a speaker and how loud each way.
func _place(id: int) -> Array:
	var p: Dictionary = w.ents.people.get(id, {}) if w else {}; if p.is_empty(): return [Vector3.ZERO, Vector2(0.0, Talk.AFAR)]
	var pl := w.player; var mine := _room(pl.vehicle, pl.on, pl.seat); var theirs := _room(p.get("vehicle", 0), p.get("on", 0), p.get("seat", 0)); var at: Vector3 = p.pos
	if theirs and p.get("vehicle", 0) == 0: at.y += Data.JONAH.deep   # a belly is drawn far under the serpent it belongs to
	if mine and pl.vehicle == 0: at.y -= Data.JONAH.deep
	return [at + Vector3.UP * 1.6, Talk.gains(at.distance_to(pl.pos), with(pl.vehicle, pl.on, pl.seat) != 0 and with(pl.vehicle, pl.on, pl.seat) == with(p.get("vehicle", 0), p.get("on", 0), p.get("seat", 0)), mine != 0 or theirs != 0)]
## The vehicle or the serpent whose hull or hide is around somebody, or 0.
static func _room(vehicle: int, on: int, seat: int) -> int: return vehicle if vehicle else on if on > 0 and Sim.inner(seat) else 0
## What somebody travels with, at the wheel or on a seat, below zero in its belly, or 0. Whoever walks about on a deck is not with the driver.
static func with(vehicle: int, on: int, seat: int) -> int: return vehicle if vehicle else 0 if on <= 0 or seat == Sim.WALKS else -on if Sim.inner(seat) else on

## One voice: the ear that decodes it and two ways out, made before play starts.
class Slot:
	var v; var who := -1; var ear: NativeEar; var body := AudioStreamPlayer3D.new(); var wind := AudioStreamPlayer.new(); var g := Vector2.ZERO; var quiet := 0.0; var _seed: int; var _cap := 0; var _dry := -1
	func _init(voice, i: int) -> void:
		v = voice; _seed = i + 1; ear = NativeEar.at(_seed); body.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED; body.max_db = 6.0; body.panning_strength = 0.7
		for p in [body, wind]: var s := AudioStreamGenerator.new(); s.mix_rate = RATE; s.buffer_length = 0.2; p.stream = s; p.bus = "Voice"; v.add_child(p)
	func take(id: int, b: PackedByteArray) -> void:
		if who == -1: who = id; quiet = 0.0; _dry = -1; g = v._place(id)[1] if id else Vector2(0, 1); ear = v.ear_of(id, _seed + id); _loud(); _where(); body.play(); wind.play()
		ear.push(b)
	func stop() -> void: who = -1; body.stop(); wind.stop()
	func _loud() -> void: body.volume_db = linear_to_db(maxf(g.x, 0.0001)); wind.volume_db = linear_to_db(maxf(g.y, 0.0001))
	func _where() -> void: if who > 0: body.position = v._place(who)[0]
	func run(dt: float) -> void:
		if who == -1: return
		quiet = 0.0 if ear.busy() else quiet + dt; if quiet > 0.6: stop(); return
		if who: var q: Array = v._place(who); body.position = q[0]; g = g.lerp(q[1], 0.12); _loud()
		var a := body.get_stream_playback() as AudioStreamGeneratorPlayback; var b := wind.get_stream_playback() as AudioStreamGeneratorPlayback; if a == null or b == null: return
		var room := mini(a.get_frames_available(), b.get_frames_available()); _cap = maxi(_cap, room)   # an empty buffer has the most room
		if _dry >= 0 and a.get_skips() > _dry: v.ahead = minf(v.ahead + 0.015, 0.14)
		_dry = a.get_skips(); var n := mini(int((clampf(dt * 1.6, 0.0, 0.07) + v.ahead) * RATE) - (_cap - room), room); if n <= 0: return
		var x := ear.pull(n); a.push_buffer(x); b.push_buffer(ear.far() if who else x)
