class_name Errand
extends RefCounted
## One request over HTTPS, on a thread of its own, so that neither a slow site nor a dead line holds the game up, and so that it also goes on while the game
## itself waits for it, see Online.leave_now. TLS is always verified and nobody is followed to another address: what is sent along may be a key.
## `await Account.until(a.done, ms)`, then `code` is what the site said, 0 if nobody did.

const SILENT := 15000     ## ms without a byte: the line is dead
var code := 0; var body := PackedByteArray(); var head := {}   ## head: in small letters
var _th := Thread.new(); var _stop := false
static var _all: Array[Errand] = []   ## those under way. The thread holds nobody, so they are held here

## at: {tls, host, port}, see Update.address. most: bytes that an answer may have.
static func send(at: Dictionary, method: int, path: String, headers: PackedStringArray, data := PackedByteArray(), most := 1 << 20) -> Errand:
	var a := Errand.new(); _all.append(a); a._th.start(a._go.bind(at, method, path, headers, data, most)); return a
func done() -> bool: return not _th.is_alive()
## Nobody waits for it any more.
func stop() -> void: _stop = true
## The threads of those that have ended. `last`: the game ends, and what is still under way gets no more than a moment.
static func sweep(last := false) -> void:
	if last: for a in _all: a.stop()
	var end := Time.get_ticks_msec() + 300; while last and Time.get_ticks_msec() < end and _all.any(func(a): return not a.done()): OS.delay_msec(5)
	for a: Errand in _all.duplicate(): if a.done(): a._th.wait_to_finish(); _all.erase(a)

func _go(at: Dictionary, method: int, path: String, headers: PackedStringArray, data: PackedByteArray, most: int) -> void:
	var c := HTTPClient.new(); c.read_chunk_size = 1 << 16; if c.connect_to_host(at.host, at.port, TLSOptions.client() if at.tls else null) != OK: return
	if not _while(c, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]) or c.get_status() != HTTPClient.STATUS_CONNECTED: c.close(); return
	if c.request_raw(method, path, headers, data) != OK or not _while(c, [HTTPClient.STATUS_REQUESTING]) or not c.has_response(): c.close(); return
	for h in c.get_response_headers(): head[h.get_slice(":", 0).to_lower()] = h.substr(h.find(":") + 1).strip_edges()
	var heard := Time.get_ticks_msec(); var b := PackedByteArray()
	while c.get_status() == HTTPClient.STATUS_BODY:
		c.poll(); var x := c.read_response_body_chunk() if c.get_status() == HTTPClient.STATUS_BODY else PackedByteArray()
		if x.size() > 0: b.append_array(x); heard = Time.get_ticks_msec()
		else: OS.delay_msec(2)
		if _stop or b.size() > most or Time.get_ticks_msec() - heard > SILENT: c.close(); return
	var whole := c.get_response_body_length(); if whole > 0 and b.size() != whole: c.close(); return   # cut off
	body = b; code = c.get_response_code(); c.close()
func _while(c: HTTPClient, there: Array) -> bool:
	var end := Time.get_ticks_msec() + SILENT
	while c.get_status() in there:
		c.poll(); if _stop or Time.get_ticks_msec() > end: return false
		OS.delay_msec(2)
	return true
