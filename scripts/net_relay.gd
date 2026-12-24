extends "res://scripts/net_link.gd"

# Over the internet. Both games connect out to a small relay (server/relay.py) that passes packets along.
# One player gets a 4-letter code, the other types it.

const LETTERS := "BCDFGHJKLMNPQRSTVWXZ" # no vowels, so codes never spell anything
const CONNECT_TIMEOUT := 8.0

var code := ""
var _ws := WebSocketPeer.new()
var _asked := false
var _wait := 0.0

func open(url: String, join_code := "") -> void:
	is_host = join_code == ""
	code = join_code
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 65536
	status = Status.WAITING
	if _ws.connect_to_url(url) != OK:
		_fail("NO INTERNET")

static func valid_code(c: String) -> bool:
	if c.length() != 4:
		return false
	for ch in c:
		if not LETTERS.contains(ch):
			return false
	return true

func poll(delta: float) -> void:
	if status == Status.CLOSED or status == Status.IDLE:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_CONNECTING:
			_wait += delta
			if _wait > CONNECT_TIMEOUT:
				_fail("NO INTERNET")
		WebSocketPeer.STATE_OPEN:
			if not _asked:
				_asked = true
				_ws.set_no_delay(true)
				_ws.send_text("NEW" if is_host else "JOIN " + code)
			for i in 64:
				if _ws.get_available_packet_count() <= 0 or status == Status.CLOSED:
					break
				var bytes := _ws.get_packet()
				if _ws.was_string_packet():
					_told(bytes.get_string_from_ascii())
				elif status == Status.OPEN:
					_receive(bytes)
		WebSocketPeer.STATE_CLOSED:
			_fail("" if status == Status.OPEN else ("NO INTERNET" if problem == "" else problem))

func _told(text: String) -> void:
	if text.begins_with("CODE ") and is_host and valid_code(text.substr(5)):
		code = text.substr(5)
	elif text == "PEER":
		status = Status.OPEN
	elif text == "NOROOM":
		_fail("WRONG CODE")
	elif text == "GONE":
		_fail("")
	elif text == "BUSY":
		_fail("TRY LATER")

func send(bytes: PackedByteArray, _reliable := true) -> void:
	if status == Status.OPEN and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		# On a stuck connection old positions are worthless, so skip them instead of queueing.
		if _reliable or _ws.get_current_outbound_buffered_amount() < 8192:
			_ws.send(bytes)

func close() -> void:
	if _ws.get_ready_state() != WebSocketPeer.STATE_CLOSED:
		_ws.close()
		_ws.poll()
	status = Status.CLOSED

func _fail(why: String) -> void:
	problem = why
	close()
