extends Feature
## What the client knows of the flood. So far only what the host answers to `ark_list`.

var offer: Array = []   ## what could still go aboard: [part, kind, id, name, icon]

func on(m: String, d: Variant) -> bool:
	if m != "ark_list": return false
	offer = d[0]; return true
