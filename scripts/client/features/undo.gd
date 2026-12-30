extends Feature
## What each person built, raised or took down last, so that they can take it back.

func command(a: String) -> bool: return a == "undo" and false
