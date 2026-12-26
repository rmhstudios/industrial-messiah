class_name Verses
## What the chronicle says, in the words of the King James Bible or as if it were. A new happening gets a row here, or a place in
## QUIET, see `test_verses`.
## {who}: who did it. {other}: the second name, the last thing told. {what}: the thing. {n}: how often. {day}: the ordinal.

## key -> [weight, wordings]. Weight 0: never chosen at dusk, only said by `Chronicles.tell`. A row with a reference behind it has a
## line from there, word for word up to where a name is put in. Never "improve" those.
const ROWS := {
	starved = [100, ["And it came to pass in the {day} day, that {who} removed the stream, and the fires went cold.", "And {who} took away the water, and knew not what drank thereof; and the hearths were still.", "Then said the smelters one to another, Where is our bread? For {who} had removed it."]],
	horn_eaten = [100, ["And {who} sounded the ram's horn, and the serpent hearkened; and it had respect unto the harvester.", "And {who} called, and he that was called came hungry.", "There was a horn, and there was a serpent, and there was a harvester; and {who} had the horn."]],
	ate = [100, ["And {who} did eat, and {what} came upon them all.", "And {who} saw that the fruit was pleasant to the eyes; and they that ate not paid also.", "And they said unto {who}, What is this that thou hast done?"]],   # Gen 3:13
	flood = [90, ["And the rain was upon the earth forty days and forty nights.", "And {who} said, It will be but a shower.", "And the waters prevailed, and the cottage was a boat, and not a good one."]],   # Gen 7:12
	giant_lost = [70, ["And {what} went down into the deep grass, and came not up.", "And they mourned for {what} many days, for the price thereof was great.", "How are the mighty fallen in the midst of the battle!"]],   # 2 Sam 1:25
	friend_sold = [65, ["And {who} sold {other} for twenty pieces of silver, and thought it a fair price.", "And {other} was brought down to the Tower; and {who} counted the silver twice.", "And {who} knew not {other}, for there was silver in the matter."]],
	named = [60, ["And {who} called it {other}; and that was the name thereof.", "And the beast was brought unto {who}, and answered to {other} ever after, having no choice.", "And {who} looked upon it and said, {other}. And no man could unsay it."]],
	rank = [55, ["And they were called {what} from that day.", "And it was told in the four lands that these were {what}.", "In the {day} day they were exalted, and {who} asked whether there was a hat."]],
	worm_slain = [55, ["And {who} smote the serpent, and the grass had peace.", "And the serpent lay a hundred cubits long, and {who} stood upon it to be seen.", "And {who} slew it, and spake of it at supper, and the day after also."]],
	called = [50, ["And {who} cried with a loud voice; and {other} came forth, and asked what day it was.", "And {other} was carried home of {who}, who complained of the weight.", "And {other} lived; and {who} will not let it be forgotten."]],
	swallowed = [50, ["And the serpent swallowed up {who}, and liked it not.", "And {who} was in the belly, and spake much, and the serpent was troubled.", "And they sought {who}, and found the serpent smiling."]],
	freed = [40, ["And {who} was cast out upon the dry land, and no man stood near.", "And the serpent repented of {who}.", "And {who} came forth, and washed, and washed again."]],
	raid_lost = [50, ["And {what} went through the garden as through standing corn.", "And they fled, and called it a going back.", "Pride goeth before destruction, and an haughty spirit before a fall."]],   # Prov 16:18
	worm_ridden = [45, ["And {who} sat upon the serpent, and it went whither {who} would, for the most part.", "And {who} rode, and the beasts of the field stood still to see it.", "And {who} said, It is quite tame; and was seen no more until evening."]],
	game = [45, ["And {who} had the wreath, and wore it to meat.", "The race is not to the swift, nor the battle to the strong: but {who} had it.", "And {who} prevailed, and was humble for the space of an hour."]],   # Eccl 9:11
	raid_won = [40, ["And {what} came up against them, and went home fewer.", "And they were scattered before {who}, who had been at supper.", "And {what} came one way, and fled seven ways."]],
	plague = [40, ["And there was {what} in all the garden, and {who} stood in the midst of it.", "And {what} came, and stayed not for asking.", "And they said, This is {what}; and no man wondered any more."]],
	rested = [35, ["And on the seventh day they laid down their tools, and the garden was heard.", "To every thing there is a season.", "And they rested; and {who} slept until noon."]],   # Eccl 3:1
	eaten = [35, ["And the serpent took a harvester at noonday, and left not a wheel.", "And {who} went out full and came home on foot.", "And there was one harvester fewer, and one serpent content."]],
	fell = [16, ["And {who} fell {n} times, and rose, and said it was the ground.", "For a just man falleth seven times, and riseth up again: and {who} is not yet at seven.", "And {who} stood in the way of a sword, and was moved."]],   # Prov 24:16
	research = [14, ["And they sought out {what}, and found it.", "And he that increaseth knowledge increaseth sorrow: and they knew {what}.", "And {who} read by night, and in the morning there was {what}."]],   # Eccl 1:18
	joined = [14, ["And there came one out of the east whose name was {who}, and asked where the water was.", "And {who} was added unto them.", "And {who} came into the garden, and touched all things."]],
	horn = [10, ["And {who} blew the horn, that the serpent might know the hour.", "And the horn was sounded of {who}, and it was not music.", "And {who} lifted up the horn {n} times."]],
	lost = [9, ["And {what} was thrown down, and there was smoke.", "And they counted what was left, and it was soon done.", "The smoke of the country went up as the smoke of a furnace."]],   # Gen 19:28
	raid = [7, ["And {what} stood afar off, and sharpened that which they had.", "And a noise was heard, and it was {what}.", "And {what} came uninvited, as is their way."]],
	smote = [18, ["And {who} smote {other} with the jawbone of an ass, and {other} flew.", "And {other} had said a thing, and {who} had a jawbone.", "With the jawbone of an ass, heaps upon heaps: and {other} was the heap."]],   # Judg 15:16
	belled = [22, ["And {who} had hanged bells upon {other}, and {other} knew it not.", "And {other} went forth with a sound of bells, and marvelled at the silence of men.", "And all heard {other} coming; and {who} said nothing."]],
	parry = [6, ["And {who} turned aside the blade {n} times, and smiled.", "And they struck at {who}, and struck brass.", "And {who} was not where the sword was."]],
	removed = [5, ["Remove not the ancient landmark, which thy fathers have set.", "And {who} pulled down {what}, and said, It was in the way.", "And that which was built was unbuilt; ask of {who}."]],   # Prov 22:28
	sold = [5, ["It is naught, it is naught, saith the buyer: but when he is gone his way, then he boasteth.", "And {who} went up to market with {what} talents, and down again richer.", "And {who} sold, and the merchants smiled also."]],   # Prov 20:14
	built = [4, ["And {who} set up {what}, and saw that it leaned but a little.", "Go to, let us build us a city and a tower.", "And {who} builded {n} works, and swept up after none."]],   # Gen 11:4
	goat = [0, ["And the lot fell upon {who}; and they put horns upon the head of {who}.", "And they laid it all upon {who}, who had it coming, or had not.", "And all the hands pointed one way, and {who} stood at the end of them."]],
	vindicated = [0, ["And the goat bore their iniquities, and was not found wanting.", "And the horns fell from {who}, and no man met the eyes of {who}.", "And they that had pointed at {who} looked upon their sandals."]],
}
const NOTHING := "And there was evening, and there was morning."
const QUIET := ["rose", "ripe", "swung"]   ## never told, not even counted
const GREAT := ["rank", "raid_won", "worm_slain", "worm_ridden", "ate", "friend_sold", "named", "flood"]   ## each makes a page the moment it happens
const _FIRST := ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth", "eleventh", "twelfth", "thirteenth", "fourteenth", "fifteenth", "sixteenth", "seventeenth", "eighteenth", "nineteenth"]
const _TENS := ["", "", "twent", "thirt", "fort", "fift", "sixt", "sevent", "eight", "ninet"]
const _COUNT := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]

## Goes through the wording once: what a name brings along in braces is never filled in again.
static func fill(line: String, d: Dictionary) -> String:
	var out := ""; var i := 0
	while i < line.length():
		var a := line.find("{", i); var b := line.find("}", a) if a >= 0 else -1
		if b < 0: out += line.substr(i); break
		out += line.substr(i, a - i) + str(d.get(line.substr(a + 1, b - a - 1), "")); i = b + 1
	return out.left(1).to_upper() + out.substr(1)
static func ordinal(n: int) -> String:
	if n > 0 and n < 20: return _FIRST[n]
	if n > 0 and n < 100: return _TENS[n / 10] + ("ieth" if n % 10 == 0 else "y-" + _FIRST[n % 10])
	return "%d%s" % [n, "th" if n % 100 / 10 == 1 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
static func count(n: int) -> String: return _COUNT[n] if n >= 0 and n < _COUNT.size() else str(n)
static func clean(name: String) -> String:
	var t := ""; for c in name: if c.unicode_at(0) >= 32 and (c.unicode_at(0) < 127 or c.unicode_at(0) > 159): t += c
	t = t.strip_edges(); return "a certain labourer" if t == "" else (t if t.length() <= 24 else t.left(24) + "…")
## The thing it was about, in words. Whatever it does not know stands for itself.
static func what(key: String, data: Array) -> String:
	if data.is_empty(): return "strangers" if key.begins_with("raid") else "a thing without a name"
	var x: Variant = data[-1]
	match key:
		"built", "removed", "lost": return "the " + String(Data.BUILDINGS[x].name).to_lower() if Data.BUILDINGS.has(x) else str(x)
		"rank": return Data.PROPHECIES[x].title if x is int and x >= 0 and x < Data.PROPHECIES.size() else str(x)
		"research": return Data.TECHS[x].name if Data.TECHS.has(x) else str(x)
		"raid", "raid_won", "raid_lost": return "the men of the " + Data.HOUSES[x].name if x is int and x >= 0 and x < Data.HOUSES.size() else "strangers"
		"sold": return Data.fmt(x) if x is float or x is int else str(x)
		"giant_lost": return "the " + str(x)
		"ate": return Data.FRUIT.curses[x].name if Data.FRUIT.curses.has(x) else str(x)
	return str(x)
static func words(key: String, who: String, data: Array, n: int, day: int) -> Dictionary:
	return {who = clean(who), what = what(key, data), other = clean(str(data[-1]) if data else ""), n = count(n), day = ordinal(day)}
## Once is no number to boast of: a wording that counts waits until it happened twice.
static func say(key: String, who: String, data: Array, n: int, day: int, r: RandomNumberGenerator) -> String:
	if not ROWS.has(key): return NOTHING
	var l: Array = ROWS[key][1]; if n < 2: l = l.filter(func(t): return not t.contains("{n}"))
	return fill(l[r.randi() % l.size()], words(key, who, data, n, day))
