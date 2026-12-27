class_name SaveManager
extends RefCounted

# Offline-first save. Three promises:
#   1. A broken or hand-edited file can never crash the game (every value is type-checked).
#   2. A crash mid-write can never lose progress (temp file, then swap, with a backup).
#   3. Unknown keys written by a newer version are kept.

const GameData := preload("res://scripts/game_data.gd")
const SCHEMA := 1
const GAME_ID := "road_rager"
const MAX_QUEUE := 200
const BIG := 2000000000

const DEFAULTS := {
	"schema": SCHEMA,
	"device_id": "",
	"display_name": "Driver",
	"selected_car": "volt_hatch",
	"control_mode": "DRAG",
	"style_mode": "VECTOR",
	"sound_enabled": true,
	"music_volume": 10, # 0 to 10
	"effects_volume": 10,
	"coins": 0,
	"runs": 0,
	"best_score": 0,
	"best_stars": 0,
	"best_time_ms": 0,
	"best_endless_m": 0,
	"stages_cleared": 0,
	"level": 0, # the one picked last
	"levels": "", # stars per level, one digit each
	"medals": "", # one digit per level: 1 when its goal is met
	"scenes": "", # story scenes already seen, one digit per level
	"nitro_left": true,
	"bow": false, # opened or gave a gift
	"total_near_misses": 0,
	"total_takedowns": 0,
	"duels": 0,
	"duel_wins": 0,
	"villains": {}, # who has met you and what beat them, see villains.gd
	"signs_seen": {}, # how often each billboard was properly seen, stays on the device
	"unlocked_cars": ["volt_hatch", "pony_gt"],
}

var data := {}
var sync_queue: Array = []
var recovered := false # true when the main file was unreadable and we fell back
var _save_path: String
var _queue_path: String

func _init(dir := "user://") -> void:
	_save_path = dir.path_join("save.json")
	_queue_path = dir.path_join("sync_queue.json")
	load_all()

func _make_uuid() -> String:
	var b := Crypto.new().generate_random_bytes(16)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var h := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]

# ─── LOAD ─────────────────────────────────────────────────────────────────────

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var bytes := f.get_buffer(f.get_length())
	f.close()
	# Binary junk would make the UTF-8 decoder complain, and is never a valid save.
	if bytes.is_empty() or bytes.has(0) or bytes.has(0xff) or bytes.has(0xfe):
		return null
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK:
		return null
	return json.data

func _read_with_backup(path: String, want_type: int) -> Variant:
	var candidates: Array[String] = [path, path + ".bak"]
	for i in candidates.size():
		var v: Variant = _read_json(candidates[i])
		if typeof(v) == want_type:
			if i > 0:
				recovered = true
			return v
	return null

# Returns `value` if it is a sane version of `fallback`'s type, else `fallback`.
static func coerce(value: Variant, fallback: Variant) -> Variant:
	match typeof(fallback):
		TYPE_INT:
			if typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_finite(value)):
				return int(clampf(float(value), 0.0, float(BIG)))
		TYPE_BOOL:
			if typeof(value) == TYPE_BOOL:
				return value
		TYPE_STRING:
			if typeof(value) == TYPE_STRING and (value as String).length() <= 200:
				return value
		TYPE_ARRAY:
			if typeof(value) == TYPE_ARRAY:
				var out: Array = []
				for item in value:
					if typeof(item) == TYPE_STRING and not out.has(item):
						out.append(item)
				for item in fallback:
					if not out.has(item):
						out.append(item)
				return out
		TYPE_DICTIONARY: # names with a count
			var counts := {}
			if typeof(value) == TYPE_DICTIONARY:
				for k in value:
					if typeof(k) == TYPE_STRING and (k as String).length() <= 24 and counts.size() < 80 and coerce(value[k], -1) != -1:
						counts[k] = coerce(value[k], -1)
			return counts
	return fallback.duplicate() if typeof(fallback) == TYPE_ARRAY else fallback

func load_all() -> void:
	recovered = false
	data = DEFAULTS.duplicate(true)
	var parsed: Variant = _read_with_backup(_save_path, TYPE_DICTIONARY)
	if parsed != null:
		for k in parsed:
			data[k] = coerce(parsed[k], DEFAULTS[k]) if DEFAULTS.has(k) else parsed[k]
	data.erase("best_ghost") # the ghost car was removed in v0.6
	if data["levels"] == "" and int(data["best_stars"]) > 0: # played before there were levels
		data["levels"] = str(clampi(int(data["best_stars"]), 1, 3))
	data["schema"] = maxi(SCHEMA, int(data["schema"]))
	if data["device_id"] == "":
		data["device_id"] = _make_uuid()
		save_data()

	sync_queue = []
	var q: Variant = _read_with_backup(_queue_path, TYPE_ARRAY)
	if q != null:
		for ev in q:
			if typeof(ev) == TYPE_DICTIONARY and typeof(ev.get("client_event_id")) == TYPE_STRING:
				ev["game_id"] = GAME_ID # runs queued under the old "road_fury" name
				sync_queue.append(ev)
		sync_queue = sync_queue.slice(-MAX_QUEUE)

# Puts back anything missing or of the wrong kind, and keeps the rest.
func mend() -> void:
	for k in DEFAULTS:
		data[k] = coerce(data.get(k), DEFAULTS[k])
	if data["device_id"] == "":
		data["device_id"] = _make_uuid()

# ─── SAVE ─────────────────────────────────────────────────────────────────────

func _write_safely(path: String, text: String) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok or FileAccess.get_file_as_string(tmp) != text:
		return false # disk full or read-only: the old file is still untouched
	# Only a readable file may become the backup, so junk never replaces a good one.
	if _read_json(path) != null:
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK

func save_data() -> bool:
	return _write_safely(_save_path, JSON.stringify(data, "\t"))

func save_queue() -> bool:
	return _write_safely(_queue_path, JSON.stringify(sync_queue))

# Appends an idempotent event.
func enqueue_run(payload: Dictionary) -> void:
	sync_queue.append({
		"client_event_id": _make_uuid(),
		"game_id": GAME_ID,
		"event_type": "run_complete",
		"played_at": Time.get_datetime_string_from_system(true) + "Z",
		"payload": payload,
	})
	# Keep storage bounded if someone plays offline for months.
	sync_queue = sync_queue.slice(-MAX_QUEUE)
	save_queue()

func _add(key: String, amount: int) -> void:
	data[key] = clampi(int(data[key]) + amount, 0, BIG)

func level_stars(i: int) -> int:
	var all: String = data["levels"]
	return clampi(all.substr(i, 1).to_int(), 0, 3) if i >= 0 and i < all.length() else 0

func level_open(i: int) -> bool:
	if GameData.is_trip(i): # a side trip: the stop it starts from is done
		return i < GameData.road_count() and level_stars(int(GameData.road(i)["from"])) > 0
	if i <= 0 or level_stars(i) > 0:
		return true
	var before := GameData.beside(i, -1)
	if before < 0: # the first stop of a season: the last one of the season before is done
		var row := GameData.roads_of(GameData.season(i) - 1, false)
		before = row[-1] if not row.is_empty() else -1
	return level_stars(before) > 0

func set_level_stars(i: int, count: int) -> void:
	var all := ""
	for k in maxi(i + 1, mini(200, (data["levels"] as String).length())):
		all += str(maxi(level_stars(k), clampi(count, 0, 3)) if k == i else level_stars(k))
	data["levels"] = all

func has_medal(i: int) -> bool:
	return _marked("medals", i)

func saw_scene(i: int) -> bool:
	return _marked("scenes", i)

func see_scene(i: int) -> void:
	_mark("scenes", i)
	save_data()

func _marked(key: String, i: int) -> bool:
	return i >= 0 and (data[key] as String).substr(i, 1) == "1"

func give_medal(i: int) -> void:
	_mark("medals", i)

func _mark(key: String, i: int) -> void:
	var all := ""
	for k in maxi(i + 1, mini(200, (data[key] as String).length())):
		all += "1" if k == i or _marked(key, k) else "0"
	data[key] = all

func record_run(run: Dictionary) -> Dictionary:
	var cleared := bool(run["cleared"])
	var score := int(run["score"])
	var coins := int(round(float(run["distance_m"]) / 60.0)) + int(run["near_misses"]) * 4 + int(run["takedowns"]) * 14 + (35 if cleared else 0)
	_add("coins", coins)
	_add("runs", 1)
	_add("total_near_misses", int(run["near_misses"]))
	_add("total_takedowns", int(run["takedowns"]))

	var endless := bool(run.get("endless", false)) # has its own best, in metres
	var new_best := int(run["distance_m"]) > int(data["best_endless_m"]) if endless else score > int(data["best_score"])
	if endless and new_best:
		data["best_endless_m"] = mini(int(run["distance_m"]), BIG)
	elif new_best:
		data["best_score"] = mini(score, BIG)
	data["best_stars"] = maxi(int(data["best_stars"]), int(run["stars"]))
	var level := int(run.get("level", -1))
	if cleared:
		if level >= 0:
			set_level_stars(level, int(run["stars"]))
			if bool(run.get("medal", false)):
				give_medal(level)
		_add("stages_cleared", 1)
		var prev := int(data["best_time_ms"])
		if prev == 0 or int(run["time_ms"]) < prev:
			data["best_time_ms"] = int(run["time_ms"])

	enqueue_run({
		"mode": "endless" if endless else "stage",
		"stage_id": "coast_endless" if endless else "coast_%02d" % (maxi(level, 0) + 1),
		"car_id": run["car_id"],
		"powertrain": run["team"],
		"score": score,
		"time_ms": run["time_ms"],
		"distance_m": run["distance_m"],
		"near_misses": run["near_misses"],
		"takedowns": run["takedowns"],
		"stars": run["stars"],
		"energy_left_pct": snappedf(float(run["energy_pct"]), 0.1),
		"ghost_json": null,
	})
	save_data()
	return {"coins": coins, "new_best": new_best}
