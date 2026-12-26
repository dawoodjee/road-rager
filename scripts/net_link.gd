extends RefCounted

# Carries small packets between two games. Nothing in here knows about racing.
# Every link has the same four calls: poll(delta), send(bytes, reliable), close(), and take().
# `status` moves IDLE -> SEARCHING / WAITING -> OPEN -> CLOSED, and never backwards.

enum Status { IDLE, SEARCHING, WAITING, OPEN, CLOSED }

const MAX_PACKET := 2048
const MAX_INBOX := 256

var status := Status.IDLE
var is_host := false
var is_pack := false # more than one other player, see net_pack.gd
var problem := "" # short text for the player when something went wrong
var inbox: Array[PackedByteArray] = []

func poll(_delta: float) -> void:
	pass

func send(_bytes: PackedByteArray, _reliable := true) -> void:
	pass

func close() -> void:
	status = Status.CLOSED

func take() -> Array[PackedByteArray]:
	var out := inbox
	inbox = []
	return out

func _receive(bytes: PackedByteArray) -> void:
	if bytes.size() > 0 and bytes.size() <= MAX_PACKET and inbox.size() < MAX_INBOX:
		inbox.append(bytes)

# ─── WHO IS WHO ───────────────────────────────────────────────────────────────
# Every player has a number. With two, the host is 0 and the guest is 1.

func me() -> int:
	return 0 if is_host else 1

func others() -> Array[int]:
	return [1 - me()]

func send_to(_who: int, bytes: PackedByteArray, reliable := true) -> void:
	send(bytes, reliable)

# What came in, with the number of the sender: [[number, bytes], ...]
func take_all() -> Array:
	var out: Array = []
	for bytes in take():
		out.append([1 - me(), bytes])
	return out

# Who left since the last time you asked. With two the link itself closes instead.
func gone() -> Array[int]:
	return []

func drop(_who: int) -> void:
	close()
