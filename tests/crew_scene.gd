class_name CrewScene
extends RefCounted
## One scene for two players, see tests/crew.sh. tests/crew/NAME.gd extends this. Both parts run at the same time, each in its own game;
## `b` is the bot that plays, see tests/crew_bot.gd. They keep in step with b.mark("x") on one side and await b.wait_mark("x") on the other.

func host(_b) -> void: pass
func guest(_b) -> void: pass
