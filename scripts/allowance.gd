class_name Allowance
## How much one guest may ask of the host. See "How much a guest may ask" in docs/networking/trust.md.
## No game that works comes near it: what a line held back for ten seconds still fits in at once.

const RATE := 60.0; const BURST := 600.0            ## requests a second, and how many at once
const CHAT_RATE := 1.0; const CHAT_BURST := 10.0    ## the same for words to everybody
const BYTES := 65536                                ## the largest request. A whole tablet as text has 24576 letters
const PATIENCE := 3000                              ## so many too many without a rest, and the game is broken or means harm
enum { YES, NO, QUIET, OUT }                        ## QUIET: the first word too many, worth a word to whoever wrote it

## asked: peer -> [requests left, words left, when last, how many were too many, whether they were told]
static func ask(asked: Dictionary, id: int, act: String, args: Array, now: float) -> int:
	var f: Array = asked.get_or_add(id, [BURST, CHAT_BURST, now, 0, false]); var dt: float = now - f[2]; f[2] = now
	f[0] = minf(BURST, f[0] + dt * RATE); f[1] = minf(CHAT_BURST, f[1] + dt * CHAT_RATE)
	if f[0] >= BURST: f[3] = 0
	if f[1] >= 2.0: f[4] = false
	if f[0] < 1.0:
		f[3] += 1; return OUT if f[3] >= PATIENCE else NO
	f[0] -= 1.0; if var_to_bytes(args).size() > BYTES: return NO
	if act != "chat": return YES
	if f[1] >= 1.0: f[1] -= 1.0; return YES
	var told: bool = f[4]; f[4] = true; return NO if told else QUIET
