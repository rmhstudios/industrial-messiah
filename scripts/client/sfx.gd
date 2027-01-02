extends Node
## Sound. `play(name, where, volume)` picks a random variant and a free voice. `scene()` keeps one positional
## loop of each kind on whatever is nearest and picks music. Effects come from tools/audio/synth.py, music from tools/audio/music.py and songs.py.

const VOICES := 20; const LOOPS := {harvester = 90.0, thopter = 140.0, factory = 45.0, rumble = 170.0, stream = 44.0, chariot = 120.0, choir = 110.0, murmur = 28.0, locusts = 90.0, glide = 60.0, cord = 40.0, bees = 16.0}
var bank := {}; var pool: Array = []; var flat: Array = []; var loops := {}; var amb := {}; var mus: Array = []; var track := ""; var cur := 0; var _t := 0.0; var _hold := 0.0; var _last := {}; var muted := false; var rain := Vector2.ZERO; var inner := 0.0   ## 1: in the belly of a serpent, where little is heard of the world

func _ready() -> void:
	muted = DisplayServer.get_name() == "headless"; if muted: return
	_buses()
	for f in ResourceLoader.list_directory("res://assets/audio"):
		if f.ends_with(".ogg") and not f.begins_with("music_"): var n := f.trim_suffix(".ogg").rstrip("0123456789"); if not bank.has(n): bank[n] = []
		if f.ends_with(".ogg") and not f.begins_with("music_"): bank[f.trim_suffix(".ogg").rstrip("0123456789")].append(load("res://assets/audio/" + f))
	for f in ResourceLoader.list_directory("res://assets/audio"): if f.begins_with("music_") and f.ends_with(".ogg"): ResourceLoader.load_threaded_request("res://assets/audio/" + f)
	for i in VOICES: var p := AudioStreamPlayer3D.new(); p.bus = "Effects"; p.unit_size = 9.0; p.max_distance = 420.0; p.attenuation_filter_cutoff_hz = 6500.0; p.attenuation_filter_db = -18.0; add_child(p); pool.append(p)
	for i in 6: var p := AudioStreamPlayer.new(); p.bus = "Effects"; p.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(p); flat.append(p)   # clicks and music go on while the world waits
	for i in 2: var p := AudioStreamPlayer.new(); p.bus = "Music"; p.volume_db = -60.0; p.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(p); mus.append(p)
	Settings.sound.connect(_vol); _vol()
func _buses() -> void:
	for b in ["Music", "Effects"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master"); var f := AudioEffectLowPassFilter.new(); f.db = AudioEffectFilter.FILTER_12DB; f.resonance = 0.3; AudioServer.add_bus_effect(AudioServer.bus_count - 1, f); AudioServer.set_bus_effect_enabled(AudioServer.bus_count - 1, 0, false)
## The ears are under water, 0 to 1 of the way: the world is dull there, the music a little, the voices of friends are not. Above it the filters are switched off. See Depths.
const DULL := {Effects = 520.0, Music = 2400.0}; const OPEN := 18000.0; var sunk := 0.0
func sink(x: float) -> void:
	if x == sunk: return
	sunk = x
	for b: String in DULL: var i := AudioServer.get_bus_index(b); if i >= 0: (AudioServer.get_bus_effect(i, 0) as AudioEffectLowPassFilter).cutoff_hz = OPEN * pow(DULL[b] / OPEN, x); AudioServer.set_bus_effect_enabled(i, 0, x > 0.0)
## A headset can change its sampling rate while we play: a call starts, or macOS enters full screen. The sound system then
## sometimes stops asking for sound. Choosing the output again wakes it. That can take a moment, so it is tried less and less often.
var _quiet := 0.0; var _again := 1.5
func _process(dt: float) -> void:
	_quiet += dt; if muted or _quiet < _again: return
	if AudioServer.get_time_since_last_mix() < 1.0: _again = 1.5; return
	_quiet = 0.0; _again = minf(_again * 2.0, 60.0); var d := AudioServer.output_device; AudioServer.output_device = "Default"; if d != "Default": AudioServer.output_device = d
const LOUD := 0.32   ## what 100 % is: half as loud to the ear as the files are
## How loud the music or the effects are now. Voices have their own bus, so the crew is heard in the background too.
func loud(b: String) -> float: return 0.0 if Settings.v.hush and Settings.away else LOUD * (Settings.v.music if b == "Music" else Settings.v.sfx)
func _vol() -> void: _bus("Master", Settings.v.master); for b in ["Music", "Effects"]: _bus(b, loud(b))
func _bus(b: String, x: float) -> void: var i := AudioServer.get_bus_index(b); AudioServer.set_bus_volume_db(i, linear_to_db(maxf(x, 0.0001))); AudioServer.set_bus_mute(i, x <= 0.001)

## Sounds that warn, in words, for whoever does not hear them. `heard` tells of each, with its place or null.
const CAPTIONS := {wormsign = "A serpent stirs", worm_roar = "A serpent roars", rumble = "The ground rumbles", wings = "Great wings beat", horn = "A war horn", drum = "A ram's horn", raven = "A raven cries out", lion = "A lion roars", locusts = "Locusts swarm", bell = "A bell", dart = "Shots", explode = "Something bursts", thunder = "Thunder"}
signal heard(text: String, at: Variant)
func caption(n: String, at = null) -> void: if Settings.v.captions and CAPTIONS.has(n): heard.emit(CAPTIONS[n], at)

func play(n: String, at = null, vol := 1.0, pitch := 1.0) -> void:
	caption(n, at); if muted or not bank.has(n): return
	var now := Time.get_ticks_msec(); if now - _last.get(n, -999) < 35: return
	_last[n] = now; var s: AudioStream = bank[n].pick_random(); var list := flat if at == null else pool; var p = list[0]
	for q in list: if not q.playing: p = q; break
	p.stream = s; p.volume_db = linear_to_db(maxf(vol, 0.01)) - (4.0 if at == null else 0.0); p.pitch_scale = pitch * (1.0 if at == null else randf_range(0.93, 1.07)); if at != null: p.position = at; p.unit_size = 34.0 if n in ["ripe", "worm_roar", "wormsign", "explode", "thopter", "drum", "cry"] else 9.0
	p.play(); list.erase(p); list.append(p)

func _loop(n: String, pos: Vector3, vol: float, pitch := 1.0) -> void:
	if not loops.has(n): var emitter := AudioStreamPlayer3D.new(); emitter.bus = "Effects"; var s: AudioStreamOggVorbis = bank[n][0]; s.loop = true; emitter.stream = s; emitter.unit_size = 14.0; emitter.max_distance = LOOPS[n] * 3.0; emitter.volume_db = -60.0; add_child(emitter); loops[n] = emitter
	var p: AudioStreamPlayer3D = loops[n]; p.position = p.position.lerp(pos, 0.5) if p.playing and p.position.distance_to(pos) < 40.0 else pos; p.volume_db = lerpf(p.volume_db, linear_to_db(maxf(vol, 0.001)), 0.3); p.pitch_scale = pitch; if vol > 0.01 and not p.playing: p.play()
	elif vol <= 0.01 and p.volume_db < -50.0: p.stop()
func _amb(n: String, vol: float) -> void:
	if not amb.has(n): var p := AudioStreamPlayer.new(); p.bus = "Effects"; var s: AudioStreamOggVorbis = bank[n][0]; s.loop = true; p.stream = s; p.volume_db = -60.0; add_child(p); amb[n] = p; p.play()
	amb[n].volume_db = lerpf(amb[n].volume_db, linear_to_db(maxf(vol, 0.001)), 0.12)
## At once, for where nobody calls `scene` any more.
func still(n: String) -> void: if amb.has(n): amb[n].stop(); amb[n].queue_free(); amb.erase(n)

## The world is gone, and with it whatever hummed in it. The wind blows on.
func leave() -> void: inner = 0.0; sink(0.0); still("rumble"); rain = Vector2.ZERO; still("rain"); still("rain_wood"); for p: AudioStreamPlayer3D in loops.values(): p.stop()

func scene(w: World, dt: float) -> void:
	_t += dt; if muted or _t < 0.1: return
	_t = 0.0; var c := w.cam_pos(); var alt := c.y - w.terrain.height(c.x, c.z); var out := 0.1 if w.player.within or Data.below(c.x) else 1.0 - 0.85 * sunk; _amb("wind", (0.16 + clampf(alt * 0.006, 0, 0.3) + absf(w.player.vspd) * 0.004) * out); _amb("storm", w.sky.storm * 0.8 * out); _amb("belly", 0.7 * inner); _amb("birds", 0.30 * w.birdsong() * out * float(not Data.apart(c.x)) * (1.0 - inner) * clampf(1.0 - alt / 60.0, 0.0, 1.0))
	for i in 2: var n: String = ["rain", "rain_wood"][i]; if bank.has(n) and (rain[i] > 0.0 or amb.has(n)): _amb(n, rain[i])   # out in it, and under planks
	if sunk > 0.0 or amb.has("rumble"): _amb("rumble", 0.45 * sunk); if sunk == 0.0 and amb.rumble.volume_db < -45.0: still("rumble")   # the weight of the water
	var near := {}; var danger := 0; var beast := false
	for e in w.ents.view.values():
		var k: String = {harvester = "harvester", thopter = "thopter", airlifter = "thopter", worm = "rumble", chariot = "chariot", dove = "glide", eagle = "glide"}.get(e.kind, ""); var p := Vector3(e.pos.x, w.terrain.height(e.pos.x, e.pos.y) + 2.0, e.pos.y); var d := p.distance_to(c); if e.kind == "enemy" and e.sub != "works" and d < 70.0 and not w.feature("wrath").hides(e) and not w.feature("strongholds").hides(e) or e.kind == "worm" and not Brood.ours(e.sub) and e.state in ["approach", "emerge"] and d < 200.0: danger += 1; beast = beast or e.kind == "worm"
		if k == "" or not bank.has(k) or e.kind == "worm" and e.state == "pen" or k == "chariot" and e.hopper < 0.5: continue
		if e.kind in Data.FLIES and not e.driver and e.state != "home" or e.kind == "harvester" and not e.driver and not e.auto: continue
		if k == "glide":   # the air over its feathers, the faster the louder and higher
			p.y = e.get("yy", p.y); d = p.distance_to(c); var fast := clampf(Vector2(e.spd, e.get("climb", 0.0)).length() / 60.0, 0.0, 1.0); if fast > 0.05 and d < near.get(k, [LOOPS[k]])[0]: near[k] = [d, p, null, 0.75 + 0.6 * fast, fast]
			continue
		if d < near.get(k, [LOOPS[k]])[0]: near[k] = [d, p, e] if k != "chariot" else [d, p, null, 0.8 + e.hopper / 14.0 * 0.35]
	for e in w.ents.view.values(): if e.get("lift"): var d: float = e.lift.position.distance_to(c); if d < near.get("thopter", [LOOPS.thopter])[0]: near.thopter = [d, e.lift.position, null, 0.55 if e.sub else 0.75]   # flying cranes: the same beat, slower
	var best := LOOPS.factory; for b in w.fac.machines: var d := Vector3(b.center().x, c.y, b.center().y).distance_to(c); if d < best and b.active: best = d; near.factory = [d, Vector3(b.center().x, c.y - 2.0, b.center().y), null]
	var wet := _water(w, c); if wet.z < LOOPS.stream: near.stream = [wet.z, Vector3(wet.x, w.terrain.height(wet.x, wet.y) + 0.3, wet.y), null]
	var wall: Array = w.feature("wonders").view.heard(c); if wall and wall[0] < near.get("stream", [LOOPS.stream])[0]: near.stream = [wall[0], wall[1], null]
	var cloud: Vector2 = w.feature("plagues").swarm(); if cloud.is_finite(): var p := w.terrain.at(cloud) + Vector3.UP * 4.0; var d := maxf(p.distance_to(c) - 14.0, 0.0); if d < LOOPS.locusts: near.locusts = [d, p, null]
	var line: Array = w.feature("cords").heard_at(c); if line and line[0] < LOOPS.cord: near.cord = line
	var hive: Array = w.feature("farm").hum(c); if hive: near.bees = hive
	var many = w.feature("multitude"); var sounds: Array = many.heard_at() if many else []
	for i in sounds.size(): if sounds[i][0].is_finite(): near[["choir", "murmur"][i]] = [0.0, sounds[i][0], null, 1.0, sounds[i][1]]
	for k in LOOPS: var n: Array = near.get(k, []); if n: _loop(k, n[1], {harvester = 0.8, thopter = 0.9, factory = 0.35, rumble = 1.3, stream = 0.5, chariot = 0.7, choir = 0.55, murmur = 0.4, locusts = 0.7, glide = 1.0, cord = 0.6, bees = 0.5}[k] * (n[4] if n.size() > 4 else 1.0), (n[3] if n.size() > 3 else 1.0) + (absf(w.player.vspd) * 0.006 if n[2] and n[2].id == w.player.vehicle else 0.0))
	for k in ["rumble", "locusts"]: if near.has(k): caption(k, near[k][1])
	for k in LOOPS: if not near.has(k) and loops.has(k): _loop(k, loops[k].position, 0.0)
	_hold = maxf(_hold - 0.1, 0.0); var night: bool = w.sky.clock < 0.21 or w.sky.clock > 0.82; var raid: bool = w.st.get("raid") and w.st.raid.get("state", "") != "warn"; var want := fight(raid, beast) if danger > 0 or raid else "deliver" if _praying else ("calm" if w.resting() else nightly() if night else ("work" if near.has("factory") and w.fac.machines.size() > 14 else "calm"))
	if want in FIGHTS or want == "deliver" or _hold <= 0.0: if want != track: music(want); _hold = 25.0 if want == "battle" else 0.0 if want == "deliver" else 45.0
	if want == "stand": _hold = LINE - fposmod(mus[cur].get_playback_position(), LINE)   # the raid may be over at any moment, and then they still finish their line

## The nearest water that runs, a river or a stream somebody laid: (x, z, metres).
func _water(w: World, c: Vector3) -> Vector3:
	var best: Vector3 = w.garden.nat.shore(Vector2(c.x, c.z), LOOPS.stream); var t := Vector2i(floori(c.x * 0.5), floori(c.z * 0.5))
	for j in range(-6, 7): for i in range(-6, 7):
		var b: Factory.B = w.fac.at(t + Vector2i(i, j)); if b == null or b.kind != "belt": continue
		var q := b.center(); var d := q.distance_to(Vector2(c.x, c.z)); if d < best.z: best = Vector3(q.x, q.y, d)
	return best

## The night has two pieces, one of them sung, and they take turns: a new night has the other.
const NIGHTS := ["night", "blessed"]; var _night := 0
func nightly() -> String:
	if track not in NIGHTS and _hold <= 0.0: _night = 1 - _night
	return NIGHTS[_night]
## A song that is sung once, from its first word to its last. Only a fight cuts it short. How long it lasts is `SONGS`.
const SONGS := {throne = 142.0}
func sing(n: String) -> void:
	if track in FIGHTS or _praying: return
	music(n); _hold = SONGS[n]
## A raid has two pieces, and they take turns: it begins with the song, and each is heard to its end. A serpent ends the song at once, any other end lets it finish its line.
const FIGHTS := {stand = 151.2, battle = 64.0}; const LINE := 7.2; var _fight := ""   ## LINE: seconds of a line of the song
func fight(raid: bool, beast: bool) -> String:
	if _praying and not beast: return "deliver"
	var at: float = mus[cur].get_playback_position() if mus and track == _fight else 0.0; var over: bool = track == _fight and _ends(at)
	if not raid: _fight = "stand" if track == "stand" and not beast and LINE - fposmod(at, LINE) > 0.3 else ""; return _fight if _fight else "battle"
	if beast: _fight = "battle"
	elif _fight == "": _fight = "stand"
	elif over: _fight = "battle" if _fight == "stand" else "stand"
	return _fight
func _ends(at: float) -> bool: return at > FIGHTS[_fight] - 1.0
## So many people pray, you among them: one voice sings, and with each friend beside you more are heard. 0: you got up, and it fades. Only a serpent is louder.
var _praying := 0; var _vow: AudioStreamSynchronized; var _fade: Tween
func pray(n: int) -> void: _praying = maxi(n, 0); if _vow: _vow.set_sync_stream_volume(1, beside(_praying))
## How loud those beside him are, in dB.
static func beside(n: int) -> float: return -60.0 if n < 2 else [-9.0, -5.0, -2.5, 0.0][mini(n, 5) - 2]
## The voice and those beside it are two files, played as one.
func vow() -> AudioStream:
	if _vow == null:
		_vow = AudioStreamSynchronized.new(); _vow.stream_count = 2
		for i in 2: var s: AudioStreamOggVorbis = load("res://assets/audio/music_deliver%s.ogg" % ["", "_many"][i]); s.loop = true; _vow.set_sync_stream(i, s)
	pray(_praying); return _vow
func music(n: String) -> void:
	if muted or n == track: return
	var path := "res://assets/audio/music_%s.ogg" % n; if not ResourceLoader.exists(path): return
	var slow := {deliver = 0.5, stand = 0.6, battle = 1.2}.get(n, 5.0) as float; var gone := 1.8 if track == "deliver" or n == "deliver" else slow * 1.2
	track = n; var old = mus[cur]; cur = 1 - cur; var p = mus[cur]; var s: AudioStream = vow() if n == "deliver" else ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(path); if n != "deliver": s.loop = n != "trailer" and not SONGS.has(n)
	if _fade: _fade.kill()   # whoever kneels and rises again at once would be faded out and in by two at the same time
	p.stream = s; p.volume_db = -40.0; p.play(); _fade = create_tween().set_parallel(); _fade.tween_property(p, "volume_db", -9.0, slow); _fade.tween_property(old, "volume_db", -60.0, gone); _fade.chain().tween_callback(func(): if old != mus[cur]: old.stop())
