extends RefCounted

# Carries small packets between two games. Nothing in here knows about racing.
# Every link has the same four calls: poll(delta), send(bytes, reliable), close(), and take().
# `status` moves IDLE -> SEARCHING / WAITING -> OPEN -> CLOSED, and never backwards.

enum Status { IDLE, SEARCHING, WAITING, OPEN, CLOSED }

const MAX_PACKET := 2048
const MAX_INBOX := 256

var status := Status.IDLE
var is_host := false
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
