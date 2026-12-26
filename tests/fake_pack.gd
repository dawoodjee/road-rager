extends "res://scripts/net_link.gd"
# Several of these joined together act like a bad network, in game time so tests run fast. See fake_link.gd.
var all := {} # number -> link, shared
var slot := 0
var roster := {}
var locked := false
var lag := 0.0
var jitter := 0.0
var loss := 0.0
var r := RandomNumberGenerator.new()
var _now := 0.0
var _flying: Array = []
var _last := {}
var _mail: Array = []
var _gone: Array[int] = []

static func group(count: int, net_seed: int, p_lag: float, p_jitter: float, p_loss: float) -> Array:
	var them := {}
	for i in count:
		var l = new()
		l.is_pack = true
		l.slot = i
		l.is_host = i == 0
		l.all = them
		l.lag = p_lag
		l.jitter = p_jitter
		l.loss = p_loss
		l.r.seed = net_seed * 10 + i
		l.status = Status.OPEN
		for k in count:
			l.roster[k] = {"id": 1000 + k, "car": k % 2, "ip": "", "port": 1}
		them[i] = l
	return them.values()

func me() -> int:
	return slot

func others() -> Array[int]:
	var out: Array[int] = []
	for k: int in roster:
		if k != slot:
			out.append(k)
	return out

func ready() -> bool:
	return is_host and not locked

func lock() -> void:
	locked = true

func gone() -> Array[int]:
	var out := _gone
	_gone = []
	return out

func take_all() -> Array:
	var out := _mail
	_mail = []
	return out

func poll(delta: float) -> void:
	_now += delta
	var rest: Array = []
	for f in _flying:
		if f[0] <= _now:
			_mail.append([f[1], f[2]])
		else:
			rest.append(f)
	_flying = rest

func send(bytes: PackedByteArray, reliable := true) -> void:
	for k in others():
		send_to(k, bytes, reliable)

func send_to(who: int, bytes: PackedByteArray, reliable := true) -> void:
	if status != Status.OPEN or not all.has(who) or not roster.has(who):
		return
	var to = all[who]
	var at: float = to._now + lag + r.randf() * jitter
	if reliable:
		at = maxf(at + (lag * 2.0 if r.randf() < loss else 0.0), float(_last.get(who, 0.0)))
		_last[who] = at
	elif r.randf() < loss:
		return
	to._flying.append([at, slot, bytes])

func _forget(who: int) -> void:
	if roster.has(who):
		roster.erase(who)
		_gone.append(who)
		is_host = roster.keys().min() == slot

func drop(who: int) -> void:
	if all.has(who):
		all[who]._forget(slot)
	_forget(who)

func close() -> void:
	status = Status.CLOSED
	all.erase(slot)
	for l in all.values():
		l._forget(slot)
