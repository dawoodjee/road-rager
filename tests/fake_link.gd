extends "res://scripts/net_link.gd"
# Two of these joined together act like a bad network, in game time so tests run fast.
var other
var lag := 0.0
var jitter := 0.0
var loss := 0.0
var r := RandomNumberGenerator.new()
var _now := 0.0
var _flying: Array = []
var _last := 0.0 # reliable packets stay in order

static func pair(net_seed: int, p_lag: float, p_jitter: float, p_loss: float) -> Array:
	var a = new()
	var b = new()
	for l in [a, b]:
		l.lag = p_lag
		l.jitter = p_jitter
		l.loss = p_loss
		l.r.seed = net_seed
		l.status = Status.OPEN
	a.other = b
	b.other = a
	a.is_host = true
	return [a, b]

func poll(delta: float) -> void:
	_now += delta
	var rest: Array = []
	for f in _flying:
		if f[0] <= _now:
			_receive(f[1])
		else:
			rest.append(f)
	_flying = rest

func send(bytes: PackedByteArray, reliable := true) -> void:
	if status != Status.OPEN or other == null:
		return
	var at: float = other._now + lag + r.randf() * jitter
	if reliable:
		at = maxf(at + (lag * 2.0 if r.randf() < loss else 0.0), other._last)
		other._last = at
	elif r.randf() < loss:
		return
	other._flying.append([at, bytes])

func close() -> void:
	status = Status.CLOSED
	if other != null:
		other.status = Status.CLOSED
		other.other = null
		other = null
