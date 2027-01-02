extends RefCounted
## Every test that needs a UDP port gets it here. A port drawn blindly may belong to somebody: the system hands out 32768 to 60999 (Linux) to whoever sends something, and the tests run side by side.
const FROM := 25000; const TO := 32700   ## between the fixed ports of the scripts and those the system hands out
const TRIES := 20
static var tried := 0   ## by the last `open`
static func pick() -> int: return randi_range(FROM, TO)
## start: opens the port it is given and returns what came of it, an Error or the words of `Net.host`. In use: another port. Anything else fails the test, told to its `ok`, and so do too many in use. 0 then.
static func open(start: Callable, ok: Callable) -> int:
	tried = 0
	while tried < TRIES:
		var port := pick(); tried += 1; var e := str(start.call(port)); if e in ["", str(OK)]: return port
		if not e in ["Port %d is already in use. Choose another" % port, str(ERR_CANT_CREATE), str(ERR_UNAVAILABLE)]: ok.call(false, "a port opens: %s" % e); return 0   # ENet and PacketPeerUDP
	ok.call(false, "a port opens: %d in a row in use" % TRIES); return 0
## For another process to open.
static func free_one(ok: Callable) -> int: var u := PacketPeerUDP.new(); var port := open(func(p): return u.bind(p), ok); u.close(); return port
