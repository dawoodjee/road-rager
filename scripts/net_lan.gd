extends "res://scripts/net_link.gd"

# Same Wi-Fi. Opening the screen makes you visible and starts looking for others. No server, no typing.
# Finding: a tiny question is sent to every address on the local network and each game answers directly.
# Android often filters broadcast packets, direct ones always arrive, so both are used.

const GAME_PORT := 47610
const FIND_PORT := 47611
const MAGIC := "RRGR"
const ASK := 1
const ANSWER := 2
const CALL := 3 # "you connect to me"
const FORGET_AFTER := 5.0
const ASK_EVERY := 1.5
const CONNECT_TIMEOUT := 5.0

var my_id := 0
var my_car := 0
var version := 0
var found := {} # id -> {ip, port, car, age}
var packs := {} # races for up to five that are open: id -> {ip, port, car, count, age}

var _udp := PacketPeerUDP.new()
var _server: ENetConnection
var _client: ENetConnection
var _peer: ENetPacketPeer
var _peer_id := 0
var _target_id := 0
var _wait := 0.0
var _ask_timer := 0.0
var _game_port := GAME_PORT
var _find_port := FIND_PORT
var _targets: Array[String] = []

func open(id: int, car: int, ver: int, game_port := GAME_PORT, find_port := FIND_PORT, targets: Array[String] = []) -> void:
	my_id = id & 0x7fffffff
	my_car = car
	version = ver
	_game_port = game_port
	_find_port = find_port
	_targets = targets
	for i in 8: # another copy on this computer may hold the first ones
		var probe := PacketPeerUDP.new()
		var free := probe.bind(game_port + i * 2) == OK
		probe.close()
		if free:
			_server = ENetConnection.new()
			if _server.create_host_bound("*", game_port + i * 2, 4, 2) == OK:
				_game_port = game_port + i * 2
				break
			_server = null
	if _udp.bind(find_port, "0.0.0.0") != OK:
		_udp.bind(0, "0.0.0.0") # can still look for others
	_udp.set_broadcast_enabled(true)
	status = Status.SEARCHING
	if local_addresses().is_empty() and targets.is_empty():
		problem = "NO WI-FI"

static func local_addresses() -> Array[String]:
	var out: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10."):
			out.append(ip)
		elif ip.begins_with("172."):
			var second := int(ip.get_slice(".", 1))
			if second >= 16 and second <= 31:
				out.append(ip)
	return out

# The lower id always hosts. So when both players tap at once, there is still only one connection.
func join(id: int) -> void:
	if status != Status.SEARCHING or not found.has(id) or _target_id == id:
		return
	_drop_client()
	_target_id = id
	_wait = 0.0
	problem = ""
	if my_id < id:
		_call()
		return
	_client = ENetConnection.new()
	if _client.create_host(1, 2) != OK:
		_client = null
		return
	_client.connect_to_host(str(found[id]["ip"]), int(found[id]["port"]), 2, my_id)

func _call() -> void:
	if found.has(_target_id):
		_send_to(str(found[_target_id]["ip"]), int(found[_target_id]["udp"]), _note(CALL))

func is_joining() -> bool:
	return _target_id != 0 and status == Status.SEARCHING

func poll(delta: float) -> void:
	if status == Status.CLOSED or status == Status.IDLE:
		return
	if status == Status.SEARCHING:
		_find(delta)
		if _target_id != 0:
			_wait += delta
			if _wait > CONNECT_TIMEOUT:
				problem = "NO ANSWER"
				_drop_client()
	if _server != null:
		_service(_server, true)
	if _client != null:
		_service(_client, false)

func _service(host: ENetConnection, hosting: bool) -> void:
	for i in 64:
		if status == Status.CLOSED or (host != _server and host != _client):
			return
		var ev: Array = host.service(0)
		var kind := int(ev[0])
		var peer: ENetPacketPeer = ev[1]
		if kind == ENetConnection.EVENT_CONNECT:
			if hosting and status == Status.OPEN:
				peer.peer_disconnect_now() # already racing someone
				continue
			if hosting:
				_drop_client()
			_peer = peer
			_peer_id = peer.get_instance_id()
			_peer.set_timeout(8, 3000, 6000)
			is_host = hosting
			problem = ""
			status = Status.OPEN
			_udp.close()
		elif kind == ENetConnection.EVENT_DISCONNECT:
			if peer != null and _peer_id == peer.get_instance_id():
				status = Status.CLOSED
				return
			if not hosting and status == Status.SEARCHING:
				problem = "NO ANSWER"
				_drop_client()
				return
		elif kind == ENetConnection.EVENT_RECEIVE:
			var bytes := peer.get_packet()
			if _peer_id == peer.get_instance_id():
				_receive(bytes)
		else:
			return

func send(bytes: PackedByteArray, reliable := true) -> void:
	if status == Status.OPEN and _peer != null and _peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		_peer.send(0 if reliable else 1, bytes, ENetPacketPeer.FLAG_RELIABLE if reliable else 0)

func close() -> void:
	if _peer != null and _peer.get_state() == ENetPacketPeer.STATE_CONNECTED:
		_peer.peer_disconnect_now()
	_peer = null
	_drop_client()
	if _server != null:
		_server.destroy()
		_server = null
	_udp.close()
	status = Status.CLOSED

func _drop_client() -> void:
	if _client != null:
		_client.destroy()
		_client = null
	_target_id = 0

# ─── FINDING EACH OTHER ───────────────────────────────────────────────────────

func _find(delta: float) -> void:
	for id in found.keys():
		found[id]["age"] = float(found[id]["age"]) + delta
		if float(found[id]["age"]) > FORGET_AFTER:
			found.erase(id)
	for id in packs.keys():
		packs[id]["age"] = float(packs[id]["age"]) + delta
		if float(packs[id]["age"]) > FORGET_AFTER:
			packs.erase(id)
	for i in 64:
		if _udp.get_available_packet_count() <= 0:
			break
		var bytes := _udp.get_packet()
		_heard(bytes, _udp.get_packet_ip(), _udp.get_packet_port())
	_ask_timer -= delta
	if _ask_timer <= 0.0:
		_ask_timer = ASK_EVERY
		_ask()
		if _target_id != 0 and _client == null:
			_call()

func _note(kind: int) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.put_data(MAGIC.to_ascii_buffer())
	b.put_u8(version)
	b.put_u8(kind)
	b.put_u32(my_id)
	b.put_u8(my_car)
	b.put_u16(_game_port if _server != null else 0)
	return b.data_array

func _ask() -> void:
	var note := _note(ASK)
	if not _targets.is_empty():
		for t in _targets:
			_send_to(t.get_slice(":", 0), int(t.get_slice(":", 1)), note)
		return
	var mine := local_addresses()
	if mine.is_empty():
		problem = "NO WI-FI"
		return
	if problem == "NO WI-FI":
		problem = ""
	_send_to("255.255.255.255", _find_port, note)
	for ip in mine.slice(0, 3):
		var base: String = ip.substr(0, ip.rfind(".") + 1)
		for n in range(1, 255):
			_send_to(base + str(n), _find_port, note)

func _send_to(ip: String, port: int, bytes: PackedByteArray) -> void:
	_udp.set_dest_address(ip, port)
	_udp.put_packet(bytes)

func _heard(bytes: PackedByteArray, ip: String, port: int) -> void:
	if bytes.size() == 13 and bytes.slice(0, 4) == "RRGP".to_ascii_buffer():
		_heard_pack(bytes, ip)
		return
	if bytes.size() != 13 or bytes.slice(0, 4) != MAGIC.to_ascii_buffer():
		return
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	b.seek(4)
	var ver := b.get_u8()
	var kind := b.get_u8()
	var id := b.get_u32()
	var car := b.get_u8()
	var game_port := b.get_u16()
	if id == my_id:
		return
	if ver != version:
		problem = "UPDATE BOTH GAMES"
		return
	if kind == ASK:
		_send_to(ip, port, _note(ANSWER))
	if game_port > 0 and (found.has(id) or found.size() < 8):
		found[id] = {"ip": ip, "port": game_port, "udp": port, "car": clampi(car, 0, 1), "age": 0.0}
	if kind == CALL and my_id > id and _client == null:
		_target_id = 0
		join(id)

func _heard_pack(bytes: PackedByteArray, ip: String) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = bytes
	b.seek(4)
	if b.get_u8() != version:
		problem = "UPDATE BOTH GAMES"
		return
	var id := b.get_u32()
	var car := clampi(b.get_u8(), 0, 1)
	var count := clampi(b.get_u8(), 1, 5)
	var port := b.get_u16()
	if id != my_id and port > 0 and (packs.has(id) or packs.size() < 8):
		found.erase(id)
		packs[id] = {"ip": ip, "port": port, "car": car, "count": count, "age": 0.0}
