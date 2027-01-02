class_name Note
## The one way to write into the log. Every line has the time (UTC), how bad it is if it is bad, whose it is in capitals, and what happened:
##   21:04:07 SERVER Asher joined, 2 here
##   21:04:09 WARN SITE GET /api/worlds: no connection
## WARN: it went on without something. ERROR: somebody lost something or has to do something. Both are kept to once a minute, and the next one says how
## many were left out. What may not go in: see "The log" in docs/architecture/log.md. tests/ look for many of these lines, so search there before changing one.

const AGAIN := 60000   ## ms
static var _seen := {}   ## what -> [ms of the last one written, how many since]
static var _lock := Mutex.new()

static func info(area: String, text: String) -> void: print(line("", area, text))
## same: what makes two of them the same one, if the text has a part that always differs.
static func warn(area: String, text: String, same := text) -> void: var t := rarely("WARN", area, text, same, Time.get_ticks_msec()); if t != "": print(t)
static func error(area: String, text: String, same := text) -> void: var t := rarely("ERROR", area, text, same, Time.get_ticks_msec()); if t != "": printerr(t)

## No line can be made to look like two by a name or by an answer from outside.
static func line(bad: String, area: String, text: String) -> String: return "%s %s%s %s" % [Time.get_time_string_from_system(true), bad + " " if bad != "" else "", area, text.replace("\n", " ").strip_escapes()]
static func rarely(bad: String, area: String, text: String, same: String, ms: int) -> String:
	_lock.lock(); var k := area + " " + same; var s: Array = _seen.get(k, []); var still: bool = s.size() == 2 and ms - s[0] < AGAIN
	if still: s[1] += 1
	elif _seen.size() > 199: _seen.clear()
	if not still: _seen[k] = [ms, 0]
	_lock.unlock(); return "" if still else line(bad, area, text) + (", and %d times more before" % s[1] if s.size() == 2 and s[1] > 0 else "")
