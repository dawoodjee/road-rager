extends "res://scripts/net_link.gd"

# Three to five players on the same Wi-Fi (two work as well). One player opens the race, the others join there.
# The opener hands everyone a number and the list of players. Then every game connects to every other game,
# so the race goes on whoever leaves, the opener too.

const PORT := 47630
const FIND_PORT := 47611 # where phones that look for a race ask, see net_lan.gd
const MAGIC := "RRGP"
const ASK_MAGIC := "RRGR"
const MOST := 5
const TOO_LONG := 8.0

enum Kind { JOIN = 201, ROSTER, MEET, NO, LINKED } # game packets are always below 200

var my_id := 0
var my_car := 0
var version := 0
var slot := 0
var locked := false # the race is on: nobody can join any more
var roster := {} # number -> {id, car, ip, port}

var _net: ENetConnection
var _udp := PacketPeerUDP.new()
var _port := PORT
var _peers := {} # player id -> peer
var _ids := {} # instance id of a peer -> player id
var _outs := {} # instance id of a peer I called -> its own connection: the engine allows one call for each
var _calls := {} # instance id of a peer I am calling -> player id, or 0 for the opener
var _host_id := 0
var _mail: Array = []
var _gone: Array[int] = []
var _rev := 0
var _linked := {} # number -> how far that player is: [revision, players they are connected to]
var _wait := 0.0
var _call_timer := 0.0
var _said := [] # the last LINKED I sent

func _init() -> void:
	is_pack = true

func _start(id: int, car: int, ver: int, port: int) -> bool:
	my_id = id & 0x7fffffff
	my_car = car
	version = ver
	for i in 8:
		var probe := PacketPeerUDP.new()
		var free := probe.bind(port + i * 2) == OK
		probe.close()
		if free:
			_net = ENetConnection.new()
			if _net.create_host_bound("*", port + i * 2, 8, 2) == OK:
				_port = port + i * 2
				return true
			_net = null
	_fail("TRY AGAIN")
	return false

func open(id: int, car: int, ver: int, port := PORT, find_port := FIND_PORT) -> void:
	if not _start(id, car, ver, port):
		return
	is_host = true
	slot = 0
	roster = {0: {"id": my_id, "car": car, "ip": "", "port": _port}}
	_udp.bind(find_port, "0.0.0.0")
	status = Status.OPEN

func join(id: int, car: int, ver: int, ip: String, host_port: int, port := PORT) -> void:
	if not _start(id, car, ver, port):
		return
	status = Status.WAITING
	_call(ip, host_port, 0)

func _call(ip: String, port: int, id: int) -> void:
	var out := ENetConnection.new()
	if out.create_host(1, 2) != OK:
		return
	var peer := out.connect_to_host(ip, port, 2)
	if peer == null:
		out.destroy()
		return
	_calls[peer.get_instance_id()] = id
	_outs[peer.get_instance_id()] = out

func me() -> int:
	return slot

# The players I can talk to right now.
func others() -> Array[int]:
	var out: Array[int] = []
	for s: int in roster:
		if s != slot and _peers.has(int(roster[s]["id"])):
			out.append(s)
	out.sort()
	return out

# The opener may start once everyone is connected to everyone.
func ready() -> bool:
	if not is_host or locked or roster.size() < 2 or others().size() != roster.size() - 1:
		return false
	for s: int in roster:
		if s != 0 and _linked.get(s, []) != [_rev, roster.size() - 1]:
			return false
	return true

func lock() -> void:
	locked = true
	_udp.close()

func gone() -> Array[int]:
	var out := _gone
	_gone = []
	return out

func take_all() -> Array:
	var out := _mail
	_mail = []
	return out

func poll(delta: float) -> void:
	if _net == null or status == Status.CLOSED:
		return
	_service(_net)
	for pid: int in _outs.keys():
		if _outs.has(pid):
			_service(_outs[pid])
			if _outs.has(pid) and not _calls.has(pid) and not _ids.has(pid): # hung up
				_outs[pid].destroy()
				_outs.erase(pid)
	if _net == null or status == Status.CLOSED:
		return
	if is_host and not locked:
		_answer()
	if status == Status.WAITING:
		_wait += delta
		if _wait > 5.0:
			_fail("NO ANSWER")
	elif not is_host and not locked:
		_link_up(delta)

func _service(on: ENetConnection) -> void:
	for i in 256:
		if _net == null or status == Status.CLOSED:
			return
		var ev: Array = on.service(0)
		var kind := int(ev[0])
		if kind != ENetConnection.EVENT_CONNECT and kind != ENetConnection.EVENT_DISCONNECT and kind != ENetConnection.EVENT_RECEIVE:
			return
		_event(kind, ev[1])

func _event(kind: int, peer: ENetPacketPeer) -> void:
	var pid := peer.get_instance_id()
	if kind == ENetConnection.EVENT_CONNECT:
		peer.set_timeout(8, 3000, 6000)
		if _calls.has(pid): # I called them, so I say who I am
			var b := _msg(Kind.JOIN if int(_calls[pid]) == 0 else Kind.MEET)
			b.put_u8(version)
			b.put_u32(my_id)
			b.put_u8(my_car)
			b.put_u16(_port)
			peer.send(0, b.data_array, ENetPacketPeer.FLAG_RELIABLE)
			if int(_calls[pid]) != 0:
				_know(peer, int(_calls[pid]))
				_calls.erase(pid)
	elif kind == ENetConnection.EVENT_DISCONNECT:
		var called := int(_calls.get(pid, -1))
		_calls.erase(pid)
		if called == 0:
			_fail("NO ANSWER")
		elif _ids.has(pid):
			_forget(int(_ids[pid]), pid)
	else:
		var bytes := peer.get_packet()
		if bytes.size() == 0 or bytes.size() > MAX_PACKET:
			return
		if bytes[0] >= 200:
			_talk(peer, pid, bytes)
		elif _ids.has(pid):
			var from := _slot_of(int(_ids[pid]))
			if from >= 0 and _mail.size() < MAX_INBOX * 2:
				_mail.append([from, bytes])

func _know(peer: ENetPacketPeer, id: int) -> void:
	_peers[id] = peer
	_ids[peer.get_instance_id()] = id

func _slot_of(id: int) -> int:
	for s: int in roster:
		if int(roster[s]["id"]) == id:
			return s
	return -1

func _forget(id: int, pid: int) -> void:
	_ids.erase(pid)
	if not _peers.has(id) or _peers[id].get_instance_id() != pid:
		return # an older connection of someone who is back
	_peers.erase(id)
	var s := _slot_of(id)
	if s < 0:
		return
	if locked:
		roster.erase(s)
		_gone.append(s)
		is_host = roster.keys().min() == slot
	elif is_host:
		roster.erase(s)
		_send_roster()
	elif id == _host_id:
		_fail("RACE CLOSED")

func _talk(peer: ENetPacketPeer, pid: int, bytes: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	var kind := b.get_u8()
	if kind == Kind.JOIN and is_host and bytes.size() == 9:
		var ver := b.get_u8()
		var id := b.get_u32() & 0x7fffffff
		var car := clampi(b.get_u8(), 0, 1)
		var port := b.get_u16()
		var s := _slot_of(id)
		if s < 0:
			s = 1
			while roster.has(s):
				s += 1
		if ver != version or locked or s == 0 or s >= MOST:
			var no := _msg(Kind.NO)
			no.put_u8(1 if ver != version else 2)
			peer.send(0, no.data_array, ENetPacketPeer.FLAG_RELIABLE)
			peer.peer_disconnect_later()
			return
		_know(peer, id)
		roster[s] = {"id": id, "car": car, "ip": peer.get_remote_address(), "port": port}
		_send_roster()
	elif kind == Kind.MEET and bytes.size() == 9 and not locked:
		if b.get_u8() == version:
			_know(peer, b.get_u32() & 0x7fffffff)
	elif kind == Kind.NO and _calls.has(pid) and bytes.size() == 2:
		_fail("UPDATE BOTH GAMES" if b.get_u8() == 1 else "RACE IS FULL")
	elif kind == Kind.ROSTER and not is_host and not locked and (int(_calls.get(pid, -1)) == 0 or int(_ids.get(pid, 0)) == _host_id):
		_read_roster(peer, pid, b, bytes.size())
	elif kind == Kind.LINKED and is_host and bytes.size() == 3 and _ids.has(pid):
		_linked[_slot_of(int(_ids[pid]))] = [b.get_u8(), b.get_u8()]

func _send_roster() -> void:
	_rev = (_rev + 1) % 250
	for s: int in roster:
		if s == slot:
			continue
		var b := _msg(Kind.ROSTER)
		b.put_u8(_rev)
		b.put_u8(s)
		b.put_u8(roster.size())
		for k: int in roster:
			b.put_u8(k)
			b.put_u32(int(roster[k]["id"]))
			b.put_u8(int(roster[k]["car"]))
			b.put_u16(int(roster[k]["port"]))
			b.put_utf8_string(str(roster[k]["ip"]))
		_peers[int(roster[s]["id"])].send(0, b.data_array, ENetPacketPeer.FLAG_RELIABLE)

func _read_roster(peer: ENetPacketPeer, pid: int, b: StreamPeerBuffer, size: int) -> void:
	if size < 4:
		return
	var rev := b.get_u8()
	var mine := b.get_u8()
	var count := b.get_u8()
	var fresh := {}
	for i in count:
		if size - b.get_position() < 12:
			return
		var s := b.get_u8()
		var one := {"id": b.get_u32() & 0x7fffffff, "car": clampi(b.get_u8(), 0, 1), "port": b.get_u16()}
		var length := b.get_u32()
		if length > 45 or size - b.get_position() < length or s >= MOST:
			return
		one["ip"] = b.get_utf8_string(length) if length > 0 else ""
		fresh[s] = one
	if not fresh.has(0) or not fresh.has(mine) or mine == 0 or int(fresh[mine]["id"]) != my_id:
		return
	_rev = rev
	slot = mine
	roster = fresh
	if _calls.has(pid):
		_calls.erase(pid)
		_host_id = int(fresh[0]["id"])
		_know(peer, _host_id)
	status = Status.OPEN
	_wait = 0.0
	_call_timer = 0.0

# The later player calls the earlier ones, again and again until it works.
func _link_up(delta: float) -> void:
	var missing := false
	_call_timer -= delta
	for s: int in roster:
		var id := int(roster[s]["id"])
		if s == 0 or s >= slot or _peers.has(id):
			continue
		missing = true
		if _call_timer <= 0.0 and not _calls.values().has(id) and str(roster[s]["ip"]).is_valid_ip_address():
			_call(str(roster[s]["ip"]), int(roster[s]["port"]), id)
	if _call_timer <= 0.0:
		_call_timer = 1.0
	_wait = _wait + delta if missing else 0.0
	if _wait > TOO_LONG:
		_fail("NO ANSWER")
		return
	var now := [_rev, others().size()]
	if now != _said and _peers.has(_host_id):
		_said = now
		var b := _msg(Kind.LINKED)
		b.put_u8(_rev)
		b.put_u8(others().size())
		_peers[_host_id].send(0, b.data_array, ENetPacketPeer.FLAG_RELIABLE)

# Phones that look for a race ask around. Say that this one is open.
func _answer() -> void:
	for i in 64:
		if _udp.get_available_packet_count() <= 0:
			return
		var bytes := _udp.get_packet()
		if bytes.size() != 13 or bytes.slice(0, 4) != ASK_MAGIC.to_ascii_buffer() or bytes[5] != 1 or roster.size() >= MOST:
			continue
		var ip := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		var b := StreamPeerBuffer.new()
		b.put_data(MAGIC.to_ascii_buffer())
		b.put_u8(version)
		b.put_u32(my_id)
		b.put_u8(my_car)
		b.put_u8(roster.size())
		b.put_u16(_port)
		_udp.set_dest_address(ip, port)
		_udp.put_packet(b.data_array)

func _msg(kind: int) -> StreamPeerBuffer:
	var b := StreamPeerBuffer.new()
	b.put_u8(kind)
	return b

func send(bytes: PackedByteArray, reliable := true) -> void:
	for s in others():
		send_to(s, bytes, reliable)

func send_to(who: int, bytes: PackedByteArray, reliable := true) -> void:
	if status != Status.OPEN or not roster.has(who):
		return
	var peer: ENetPacketPeer = _peers.get(int(roster[who]["id"]))
	if peer != null and peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		peer.send(0 if reliable else 1, bytes, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)

# Someone has been silent for too long.
func drop(who: int) -> void:
	if roster.has(who) and _peers.has(int(roster[who]["id"])):
		var peer: ENetPacketPeer = _peers[int(roster[who]["id"])]
		peer.peer_disconnect_now()
		_forget(int(roster[who]["id"]), peer.get_instance_id())

func close() -> void:
	for id: int in _peers:
		if _peers[id].get_state() == ENetPacketPeer.STATE_CONNECTED:
			_peers[id].peer_disconnect_now()
	_peers.clear()
	_ids.clear()
	_calls.clear()
	for out: ENetConnection in _outs.values():
		out.destroy()
	_outs.clear()
	if _net != null:
		_net.destroy()
		_net = null
	_udp.close()
	status = Status.CLOSED

func _fail(why: String) -> void:
	problem = why
	close()
