class_name Talk
## Rules for voices: what the host lets through and how loud a voice arrives. See "Voices" in docs/networking/voices.md.

const TALKERS := 4; const RATE := 32.0; const BURST := 16.0   ## a voice needs 25 packets a second. The rest is for a line that delivers in lumps
const NEAR := 9.0; const GONE := 42.0; const AFAR := 0.6   ## metres, metres, loudness

## Takes one packet from the budget of a speaker. False when it is used up, or when enough others are speaking.
static func may(flow: Dictionary, id: int, now: float) -> bool:
	var f: Array = flow.get_or_add(id, [BURST, now, -9.0]); f[0] = minf(BURST, f[0] + (now - f[1]) * RATE); f[1] = now; if f[0] < 1.0: return false
	f[0] -= 1.0; if now - f[2] > 0.4 and flow.values().filter(func(q): return now - q[2] <= 0.4).size() >= TALKERS: return false
	f[2] = now; return true
## Loudness of a voice from its place, and of the same voice carried on the wind. together: in the same vehicle. shut: a cabin between you.
static func gains(d: float, together: bool, closed: bool) -> Vector2:
	if together: return Vector2(1.0, 0.0)
	var k := 0.4 if closed else 1.0; var far := GONE * k; var near := minf(1.0, pow(NEAR / maxf(d, 0.1), 0.8)) * (1.0 - smoothstep(far * 0.6, far, d)) * (0.5 if closed else 1.0)
	return Vector2(near, AFAR * smoothstep(far * 0.45, far * 0.85, d))
