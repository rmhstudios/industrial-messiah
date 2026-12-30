extends Feature
## The building you point at comes into your hand, as it stands there.

func command(a: String) -> bool: return a == "copy" and false
