extends "res://scripts/net_link.gd"

# Over the internet. Both games connect out to a small relay (server/relay.py) that passes packets along.
# With a friend: one player gets a 4-letter code, the other types it. With anyone: the relay pairs whoever is looking.
# A room can also be for up to five. Then this link behaves like net_pack.gd: everyone has a number and a line in the roster.

const LETTERS := "BCDFGHJKLMNPQRSTVWXZ" # no vowels, so codes never spell anything
const CONNECT_TIMEOUT := 8.0
const HERE_EVERY := 6.0 # still looking, screen on

var code := ""
var _ws := WebSocketPeer.new()
var _asked := false
var _wait := 0.0
var anyone := false # not a room: looking for whoever is there
var seeking := false # false: only watching how many there are
var looking := -1 # how many others and you, or -1 before the first answer
var racing := 0
var _version := 0
var slot := 0
var locked := false # the race is on
var roster := {} # number -> {id, car}, only in a room for five
var _wants_five := false
var _my_id := 0
var _my_car := 0
var _inside := {} # numbers that are in the room, whether they said who they are or not
var _mail: Array = []
var _gone: Array[int] = []
const EVERYONE := 255
const WHO := 201 # game packets are always below 200
var _here := 0.0

func open(url: String, join_code := "") -> void:
	is_host = join_code == ""
	code = join_code
	_ws.inbound_buffer_size = 65536
	_ws.outbound_buffer_size = 65536
	status = Status.WAITING
	if _ws.connect_to_url(url) != OK:
		_fail("NO INTERNET")

# Who I am, for a room with more than two.
func introduce(id: int, car: int, version: int) -> void:
	_my_id = id & 0x7fffffff
	_my_car = car
	_version = version

func open_room(url: String) -> void:
	_wants_five = true
	is_pack = true
	open(url)

func open_any(url: String, version: int) -> void:
	anyone = true
	_version = version
	open(url)

func seek() -> void:
	seeking = true
	if _asked:
		_ws.send_text("ANY %d" % _version)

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
				if not OS.has_feature("web"): # a browser decides that itself, and says so as an error
					_ws.set_no_delay(true)
				_ws.send_text(("ANY %d" if seeking else "LOOK %d") % _version if anyone else "PACK %d" % _version if _wants_five else "NEW" if is_host else "JOIN %s %d" % [code, _version])
			_here += delta
			if anyone and status == Status.WAITING and _here > HERE_EVERY:
				_here = 0.0
				_ws.send_text("HERE")
			for i in 64:
				if _ws.get_available_packet_count() <= 0 or status == Status.CLOSED:
					break
				var bytes := _ws.get_packet()
				if _ws.was_string_packet():
					_told(bytes.get_string_from_ascii())
				elif status == Status.OPEN and is_pack:
					_unwrap(bytes)
				elif status == Status.OPEN:
					_receive(bytes)
		WebSocketPeer.STATE_CLOSED:
			_fail("" if status == Status.OPEN else ("NO INTERNET" if problem == "" else problem))

func _told(text: String) -> void:
	if text.begins_with("CODE ") and is_host and valid_code(text.substr(5)):
		code = text.substr(5)
	elif text == "PEER" and not anyone:
		status = Status.OPEN
	elif anyone and seeking and text in ["PEER HOST", "PEER GUEST"]:
		is_host = text == "PEER HOST"
		status = Status.OPEN
	elif anyone and text.begins_with("COUNT "):
		var parts := text.split(" ")
		if parts.size() == 3 and parts[1].is_valid_int() and parts[2].is_valid_int():
			looking = clampi(parts[1].to_int(), 0, 9999)
			racing = clampi(parts[2].to_int(), 0, 9999)
	elif text.begins_with("PACK ") and not anyone and status == Status.WAITING:
		is_pack = true
		slot = clampi(text.substr(5).to_int(), 0, 4)
		is_host = slot == 0
		roster = {slot: {"id": _my_id, "car": _my_car}}
		status = Status.OPEN
	elif text.begins_with("IN ") and is_pack:
		var who := clampi(text.substr(3).to_int(), 0, 4)
		if who != slot:
			_inside[who] = true
			_tell_who(who)
	elif text.begins_with("OUT ") and is_pack:
		_forget(text.substr(4).to_int())
	elif text == "FULL":
		_fail("RACE IS FULL")
	elif text == "OTHER":
		_fail("UPDATE BOTH GAMES")
	elif text == "GONE" and is_pack:
		_fail("RACE CLOSED")
	elif text == "NOROOM":
		_fail("NO SUCH RACE")
	elif text == "GONE":
		_fail("")
	elif text == "BUSY":
		_fail("TRY LATER")

func _tell_who(to: int) -> void:
	var b := StreamPeerBuffer.new()
	b.put_u8(WHO)
	b.put_u32(_my_id)
	b.put_u8(_my_car)
	send_to(to, b.data_array)

func _unwrap(bytes: PackedByteArray) -> void:
	if bytes.size() < 2 or bytes.size() > MAX_PACKET or not _inside.has(int(bytes[0])):
		return
	var from := int(bytes[0])
	if bytes[1] == WHO and bytes.size() == 7:
		roster[from] = {"id": bytes.decode_u32(2) & 0x7fffffff, "car": clampi(bytes[6], 0, 1)}
	elif bytes[1] < 200 and roster.has(from) and _mail.size() < MAX_INBOX * 2:
		_mail.append([from, bytes.slice(1)])

func _forget(who: int) -> void:
	_inside.erase(who)
	if roster.has(who) and who != slot:
		roster.erase(who)
		if locked:
			_gone.append(who)
			is_host = roster.keys().min() == slot

func me() -> int:
	return slot if is_pack else super.me()

func others() -> Array[int]:
	if not is_pack:
		return super.others()
	var out: Array[int] = []
	for who: int in roster:
		if who != slot:
			out.append(who)
	out.sort()
	return out

# The opener may start once everyone in the room has said who they are.
func ready() -> bool:
	return is_pack and slot == 0 and not locked and roster.size() >= 2 and roster.size() == _inside.size() + 1

func lock() -> void:
	if not locked and slot == 0:
		_ws.send_text("LOCK")
	locked = true

func gone() -> Array[int]:
	var out := _gone
	_gone = []
	return out

func take_all() -> Array:
	if not is_pack:
		return super.take_all()
	var out := _mail
	_mail = []
	return out

func drop(who: int) -> void:
	if not is_pack:
		super.drop(who)
		return
	if slot == 0 and not locked:
		_ws.send_text("DROP %d" % who)
	_forget(who)

func send_to(who: int, bytes: PackedByteArray, reliable := true) -> void:
	_push(PackedByteArray([who]) + bytes if is_pack else bytes, reliable)

func send(bytes: PackedByteArray, reliable := true) -> void:
	if is_pack and _inside.is_empty():
		return
	_push(PackedByteArray([EVERYONE]) + bytes if is_pack else bytes, reliable)

func _push(bytes: PackedByteArray, _reliable: bool) -> void:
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
