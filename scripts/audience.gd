extends Node

# Tells our own server how races go, without saying who is playing: no name, no ID, no ads company.
# In the browser the page does the talking (its count.js). The Android app sends its own messages, and
# keeps them for later when there is no signal. Test and debug builds stay silent.
# Nothing here may ever stop a race: it only reads the game, and every failure is ignored.

const SITE := preload("res://scripts/duel.gd").SITE
const FILE := "user://audience.json"
const MOST := 60 # messages kept while offline, and sent at once
const EUROPE := ["Europe/", "Atlantic/Canary", "Atlantic/Madeira", "Atlantic/Azores", "Atlantic/Reykjavik", "Atlantic/Faroe", "Asia/Nicosia", "Asia/Famagusta", "Africa/Ceuta", "Arctic/"]

var m: Node
var on_page := OS.has_feature("web")
var path := FILE
var key := "" # random, for this visit only
var waiting: Array = [] # [what, key, facts]
var current := {} # the race being driven
var nitros := 0 # fired in this race
var _sent := 0
var _busy := false
var _http: HTTPRequest
var _since := 0 # when the time in use was last told

static func wanted() -> bool:
	return not OS.is_debug_build() and (OS.has_feature("web") or OS.has_feature("android"))

func _init(main: Node) -> void:
	m = main

func _ready() -> void:
	if on_page:
		_page("game()")
		return
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.request_completed.connect(_answered)
	add_child(_http)
	key = _random()
	_since = Time.get_ticks_msec()
	_open(_zone())
	_send()

static func _random() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()

static func _today() -> String:
	return Time.get_date_string_from_system()

# "Africa/Lusaka", or nothing if the phone won't say.
func _zone() -> String:
	return zone_here()

static func zone_here() -> String:
	if OS.has_feature("android") and Engine.has_singleton("JavaClassWrapper"):
		var zones: Variant = JavaClassWrapper.wrap("java.util.TimeZone")
		if zones != null:
			var here: Variant = zones.getDefault()
			if here != null:
				return str(here.getID())
	return ""

static func days_between(a: String, b: String) -> int:
	return maxi(0, roundi((Time.get_unix_time_from_datetime_string(b) - Time.get_unix_time_from_datetime_string(a)) / 86400.0))

static func _is_day(v: Variant) -> bool:
	return typeof(v) == TYPE_STRING and (v as String).length() == 10 and Time.get_unix_time_from_datetime_string(v) > 0

# ─── THE APP: VISITS ──────────────────────────────────────────────────────────

# The phone itself remembers the day it first played and the day it last played, and tells only how long
# ago that was. In Europe remembering anything needs a question first, so there it remembers nothing.
func _open(zone: String) -> void:
	var old: Dictionary = {}
	if FileAccess.file_exists(path):
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			old = json.data
	if typeof(old.get("waiting")) == TYPE_ARRAY:
		for w: Variant in old["waiting"]:
			if typeof(w) == TYPE_ARRAY and (w as Array).size() == 3:
				waiting.append(w)
	var known := -1
	var away := -1
	var times := 0
	var remember := zone != ""
	for place: String in EUROPE:
		if zone.begins_with(place):
			remember = false
	_memory = {}
	if remember:
		var today := _today()
		var back := _is_day(old.get("first")) and _is_day(old.get("last"))
		known = days_between(old["first"], today) if back else 0
		away = days_between(old["last"], today) if back else -1
		times = (int(old["times"]) if typeof(old.get("times")) == TYPE_FLOAT else 1) + (1 if away > 0 else 0) if back else 1
		_memory = {"first": old["first"] if back else today, "last": today, "times": times, "played": int(old["played"]) if back and typeof(old.get("played")) == TYPE_FLOAT and is_finite(old["played"]) else 0}
	_say("visit", {
		"hour": Time.get_time_dict_from_system()["hour"], "zone": zone, "language": OS.get_locale_language(), "known": known, "away": away, "times": times, "played": int(_memory.get("played", -1)),
		"tablet": DisplayServer.screen_get_size().length() / maxf(1.0, DisplayServer.screen_get_dpi()) >= 7.0,
	})
	_say("more", {"loaded": snappedf(Time.get_ticks_msec() / 1000.0, 0.1)})

var _memory := {}

func _say(what: String, facts: Dictionary) -> void:
	facts["day"] = _today()
	waiting.append([what, key, facts])
	if waiting.size() > MOST: # the oldest go first
		waiting = waiting.slice(-MOST)
		_sent = 0
	_keep()

func _keep() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		var all := _memory.duplicate()
		all["waiting"] = waiting
		f.store_string(JSON.stringify(all))
		f.close()

func _send() -> void:
	if _busy or waiting.is_empty() or _http == null:
		return
	_sent = waiting.size()
	var version := str(ProjectSettings.get_setting("application/config/version"))
	var headers := PackedStringArray(["Content-Type: application/json", "User-Agent: RoadRager/%s (Android)" % version])
	var url := "https://%s/api/method/audience.count.hear" % SITE.get_slice("/", 0)
	_busy = _http.request(url, headers, HTTPClient.METHOD_POST, JSON.stringify({"events": waiting})) == OK

func _answered(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_busy = false
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		waiting = waiting.slice(_sent)
		_sent = 0
		_keep()

func _tell_time() -> void:
	var now := Time.get_ticks_msec()
	var seconds := int((now - _since) / 1000.0)
	if _since > 0 and (seconds > 0 or not _did.is_empty()):
		if not _memory.is_empty(): # the phone adds up its own play time
			_memory["played"] = mini(int(_memory.get("played", 0)) + seconds, 100000000)
		_say("more", {"seconds": mini(seconds, 3600), "did": _did.duplicate()})
		_did.clear()
	_since = now

func _notification(what: int) -> void:
	if on_page or _http == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_tell_time()
		_since = 0
		_send()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_since = Time.get_ticks_msec()

# ─── WHAT THEY TAP ────────────────────────────────────────────────────────────

const TAPS := {"pick_ev": "Picked electric", "pick_gas": "Picked gas", "map": "Opened the road map", "next": "Went on to the next level", "retry": "Raced again", "pause": "Paused",
	"vs_open": "Opened two players", "vs_join": "Joined a friend", "menu": "Went to the menu", "sound_toggle": "Sound on or off", "update": "Took an update", "leave": "Went to the page about the game"}

func tapped(id: String) -> void:
	var did: String = TAPS.get("vs_join" if id.begins_with("vs_join_") else id, "")
	if did == "":
		return
	if on_page:
		_page("did(%s)" % JSON.stringify(did))
	else:
		_did.append(did)

var _did: Array[String] = []

# ─── RACES ────────────────────────────────────────────────────────────────────

func _page(call: String) -> void:
	JavaScriptBridge.eval("try{window.audience&&audience.%s}catch(e){}" % call, true)

func _tell_race() -> void:
	if on_page:
		_page("race(%s)" % JSON.stringify(current))
	else:
		_say("race", current.duplicate())
		_send()

func race_started(friend: bool) -> void:
	current = {"race": _random(), "level": 0 if friend else 100 if m.endless else int(m.level) + 1, "look": m.style_mode, "car": m.car_id, "team": m._current_car()["team"], "friend": friend, "result": "left"}
	nitros = 0
	_tell_race()

func race_ended(result: String, reason := "") -> void:
	if current.is_empty():
		return
	current.merge({
		"result": result, "reason": reason.replace("%", " percent"), "seconds": int(m.run_time), "progress": int(clampf(m.distance / m.stage_len, 0.0, 1.0) * 100.0) if not m.endless else mini(100, m.leg * 10),
		"stars": m.stars.count(true) if result == "won" else 0, "takedowns": m.takedowns, "near_misses": m.near_misses, "nitros": nitros, "crashes": m.crashes, "boss": 2 if m.boss_defeated else 1 if m.boss_spawned else 0, "fps": int(Engine.get_frames_per_second()),
	}, true)
	if not on_page:
		_tell_time()
	_tell_race()
	current = {}
