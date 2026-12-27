extends Feature
## Living and withered land as the host knows it: how much life is left where, and over which streams a thorn grew. The rules are in
## scripts/sim/parts/land.gd.

var nat := NativeLand.new()
var thorns := {}          ## stream id -> true

func hello(d: Dictionary) -> void:
	if d.has("life"): nat.fill(d.life.decompress(65536, FileAccess.COMPRESSION_ZSTD))
	thorns.clear(); for id in d.get("thorns", []): thorns[id] = true
func on(m: String, d: Variant) -> bool:
	match m:
		"land": nat.apply(d[0])
		"thorns":
			for id in d[0]: thorns[id] = true
			for id in d[1]: thorns.erase(id)
		_: return false
	return true
