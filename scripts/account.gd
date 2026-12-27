extends Node

# Signing in with Google, so that progress follows you from device to device. The game never needs it.
# The Google part happens on our own page in the browser. We open it with the checksum of a secret, and with the secret we
# pick up a key. The server keeps a Google account number and the progress below, nothing about who you are.
# Two devices agree by taking the best of both: nothing you have reached is ever lost.

const SITE := preload("res://scripts/duel.gd").SITE
const SaveManager := preload("res://scripts/save_manager.gd")
const FILE := "account.json"
const WAIT := 600.0 # seconds to finish signing in, as on the server
const MOST: Array[String] = ["coins", "runs", "best_score", "best_stars", "best_endless_m", "stages_cleared", "total_near_misses", "total_takedowns", "duels", "duel_wins"]
const DIGITS: Array[String] = ["levels", "medals", "scenes"]

var m # the game
var open := false # the panel
var key := "" # of this device, "" when signed out
var secret := "" # while the page is open
var revision := 0
var saved_at := 0 # clock time of the last answer
var trouble := false # the last try got no answer
var gone := false # signed out from somewhere else
var sure := false # asked once about deleting
# Google's own logo, in its own colours, on the white button with the thin grey edge that Google asks for. Never redraw,
# recolour or stretch it: https://developers.google.com/identity/branding-guidelines
const LOGO := """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">
<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>
<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>
<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>
<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>
</svg>"""
var _logo: ImageTexture
var _logo_px := 0
var wire := Callable() # tests put a pretend server here: wire.call(what, body) -> [code, answer]
var _http: HTTPRequest
var _busy := ""
var _busy_for := 0.0
var _sent := ""
var _agreed := "" # the progress that the server has
var _next := 0.0 # seconds until the next question
var _tries := 0
var _left := 0.0
var _rounds := 0

static func wanted() -> bool:
	return not OS.is_debug_build() and (OS.has_feature("web") or OS.has_feature("android"))

func _init(game) -> void:
	m = game
	var kept: Variant = m.save._read_with_backup(_path(), TYPE_DICTIONARY)
	if kept != null:
		key = _hex(kept.get("key"))
		revision = SaveManager.coerce(kept.get("revision"), 0)
		saved_at = SaveManager.coerce(kept.get("saved_at"), 0)

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	_http.body_size_limit = 65536
	_http.request_completed.connect(_answered)
	add_child(_http)
	if m.on_web and not wire.is_valid(): # back from the page, in the same tab
		secret = _hex(JavaScriptBridge.eval("(function(){try{return sessionStorage.getItem('rager_sign_in')||''}catch(e){return ''}})()", true))
		_left = WAIT if secret != "" else 0.0
		open = secret != "" and key == ""

func _path() -> String:
	return m.save._save_path.get_base_dir().path_join(FILE)

static func _hex(v: Variant) -> String:
	return v if typeof(v) == TYPE_STRING and (v as String).length() == 64 and (v as String).is_valid_hex_number() else ""

func _keep() -> void:
	m.save._write_safely(_path(), JSON.stringify({"key": key, "revision": revision, "saved_at": saved_at}))

# ─── PROGRESS ─────────────────────────────────────────────────────────────────

func progress() -> Dictionary:
	var out := {"best_time_ms": int(m.save.data["best_time_ms"]), "bow": bool(m.save.data["bow"]), "villains": (m.save.data["villains"] as Dictionary).duplicate(), "unlocked_cars": (m.save.data["unlocked_cars"] as Array).duplicate()}
	for k in MOST:
		out[k] = int(m.save.data[k])
	for k in DIGITS:
		out[k] = str(m.save.data[k])
	return out

# The best of both. Anything odd in `theirs` counts as nothing.
static func best_of(mine: Dictionary, theirs: Dictionary) -> Dictionary:
	var out := {}
	for k: String in mine:
		var a: Variant = mine[k]
		var b: Variant = SaveManager.coerce(theirs.get(k), SaveManager.DEFAULTS[k])
		if k == "best_time_ms":
			out[k] = maxi(a, b) if mini(a, b) == 0 else mini(a, b)
		elif MOST.has(k):
			out[k] = maxi(a, b)
		elif k == "bow":
			out[k] = a or b
		elif DIGITS.has(k):
			var row := ""
			for i in maxi((a as String).length(), (b as String).length()):
				row += str(maxi((a as String).substr(i, 1).to_int(), (b as String).substr(i, 1).to_int()))
			out[k] = row
		elif k == "villains":
			var all: Dictionary = (a as Dictionary).duplicate()
			for name: String in b:
				all[name] = maxi(int(all.get(name, 0)), int(b[name]))
			out[k] = all
		else:
			var list: Array = (a as Array).duplicate()
			for one: String in b:
				if not list.has(one):
					list.append(one)
			out[k] = list
	return out

func _take(theirs: Dictionary) -> void:
	var both := best_of(progress(), theirs)
	for k: String in both:
		m.save.data[k] = both[k]
	m.save.save_data()

# ─── TALKING TO THE SERVER ────────────────────────────────────────────────────

func _ask(what: String, body: Dictionary) -> void:
	_busy = what
	_busy_for = 0.0
	if wire.is_valid():
		var said: Array = wire.call(what, body)
		_hear(int(said[0]), said[1])
		return
	var base := "https://%s/api/method/rager.players." % SITE.get_slice("/", 0)
	if m.on_web:
		base = str(JavaScriptBridge.eval("location.origin", true)) + "/api/method/rager.players."
	_http.cancel_request()
	if _http.request(base + what, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		_hear(0, null)

func _answered(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var said: Variant = null
	if result == HTTPRequest.RESULT_SUCCESS and not body.is_empty() and not body.has(0) and not body.has(0xff) and not body.has(0xfe):
		var json := JSON.new()
		if json.parse(body.get_string_from_utf8()) == OK and typeof(json.data) == TYPE_DICTIONARY:
			said = json.data.get("message")
	_hear(code if result == HTTPRequest.RESULT_SUCCESS else 0, said)

func _hear(code: int, said: Variant) -> void:
	var what := _busy
	_busy = ""
	var answer: Dictionary = said if typeof(said) == TYPE_DICTIONARY else {}
	trouble = answer.is_empty() or (code != 200 and code != 401)
	if trouble: # no connection, or the server has a bad day: later, and later still
		_tries = mini(_tries + 1, 6)
		_next = 5.0 * pow(2.0, float(_tries))
		return
	_tries = 0
	_next = 4.0
	match what:
		"collect":
			if key == "" and secret != "" and _hex(answer.get("key")) != "":
				key = _hex(answer["key"])
				revision = 0
				gone = false
				_agreed = ""
				_forget_secret()
				_keep()
				_next = 0.0
				m.sfx.play_star()
		"sync":
			if key == "":
				return
			if code == 401: # deleted or signed out on another device
				_sign_out_here()
				gone = true
				return
			revision = SaveManager.coerce(answer.get("revision"), 0)
			if typeof(answer.get("progress")) == TYPE_DICTIONARY:
				_take(answer["progress"])
				_rounds += 1
				_next = 0.0 if _rounds < 4 else 60.0
			else:
				_rounds = 0
				_agreed = _sent
				saved_at = int(Time.get_unix_time_from_system())
			_keep()
		"forget":
			_sign_out_here()

func _sign_out_here() -> void:
	key = ""
	revision = 0
	saved_at = 0
	sure = false
	_agreed = ""
	_keep()
	_keep() # twice, so that the backup has no key either

func _forget_secret() -> void:
	secret = ""
	_left = 0.0
	if m.on_web and not wire.is_valid():
		JavaScriptBridge.eval("try{sessionStorage.removeItem('rager_sign_in')}catch(e){}", true)

# Never during a race: the road comes first.
func step(delta: float) -> void:
	if _busy != "":
		_busy_for += delta
		if _busy_for > 25.0:
			_hear(0, null)
		return
	_next = maxf(0.0, _next - delta)
	if secret != "":
		_left -= delta
		if _left <= 0.0:
			_forget_secret()
	if _next > 0.0 or m.state in [m.State.PLAYING, m.State.COUNTDOWN, m.State.BOSS_INTRO, m.State.DYING]:
		return
	if secret != "" and key == "":
		_ask("collect", {"secret": secret})
	elif key != "":
		var now := JSON.stringify(progress())
		if now != _agreed:
			_sent = now
			_ask("sync", {"key": key, "revision": revision, "progress": progress()})

# ─── BUTTONS ──────────────────────────────────────────────────────────────────

func code() -> String:
	return secret.sha256_text().left(4).to_upper()

func _open_page() -> void:
	if wire.is_valid() or m.Gift.Share._off():
		return
	var url := "https://%s/games/rager/signin#%s" % [SITE.get_slice("/", 0), secret.sha256_text()]
	if m.on_web:
		JavaScriptBridge.eval("(function(){try{sessionStorage.setItem('rager_sign_in','%s')}catch(e){}location.assign('/games/rager/signin#%s.web')})()" % [secret, secret.sha256_text()], true)
	else:
		OS.shell_open(url)

func close() -> void:
	open = false
	sure = false

# True when the tap was for this.
func tap(id: String) -> bool:
	match id:
		"cloud_open":
			open = true
			sure = false
			if trouble:
				_next = 0.0
		"cloud_done":
			close()
		"cloud_in":
			gone = false
			if key == "":
				if secret == "":
					secret = Crypto.new().generate_random_bytes(32).hex_encode()
				_left = WAIT
				_next = 4.0
				_open_page()
		"cloud_cancel":
			_forget_secret()
		"cloud_out":
			if key != "" and _busy != "forget":
				var old := key
				_sign_out_here()
				_ask("leave", {"key": old})
		"cloud_delete":
			sure = true
		"cloud_no":
			sure = false
		"cloud_yes":
			if sure and key != "" and _busy != "forget":
				_ask("forget", {"key": key})
		_:
			return false
	return true

func input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		m._handle_ui_tap(event.position)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_P]:
		close()

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func _cloud(c: Vector2, s: float, col: Color) -> void:
	for r: Rect2 in [Rect2(-10, -2, 20, 8), Rect2(-6, -8, 9, 8), Rect2(2, -5, 6, 5), Rect2(-8, -4, 4, 4)]:
		m.draw_rect(Rect2(c + r.position * s, r.size * s), col)

func _tick(c: Vector2, s: float, col: Color) -> void:
	m.draw_polyline(PackedVector2Array([c + Vector2(-4, 0) * s, c + Vector2(-1, 3) * s, c + Vector2(5, -3) * s]), col, 2.2 * s)

func draw_button(box: Rect2) -> void:
	m.tap_buttons["cloud_open"] = box
	var face := Rect2(box.get_center() - Vector2(30.0, 30.0), Vector2(60.0, 60.0))
	var edge := StyleBoxFlat.new()
	edge.bg_color = Color("#FFFFFF")
	edge.border_color = Color("#747775")
	edge.set_border_width_all(2)
	edge.set_corner_radius_all(6)
	m.draw_style_box(edge, face)
	var px := clampi(roundi(30.0 * m.get_viewport().get_screen_transform().get_scale().x), 30, 240)
	if px != _logo_px: # as many dots as the screen has, so that it stays sharp
		_logo_px = px
		var img := Image.new()
		_logo = ImageTexture.create_from_image(img) if img.load_svg_from_string(LOGO, float(px) / 48.0) == OK else null
	if _logo != null:
		m.draw_texture_rect(_logo, Rect2(face.get_center() - Vector2(15.0, 15.0), Vector2(30.0, 30.0)), false)
	if key != "": # signed in: a mark on the corner, clear of the logo
		var at := Vector2(face.end.x - 2.0, face.position.y + 2.0)
		m.draw_circle(at, 12.0, m.INK)
		m.draw_circle(at, 10.0, m.TEAL)
		_tick(at, 1.1, m.CREAM)

func _ago() -> String:
	if trouble:
		return "NO CONNECTION. IT WILL TRY AGAIN."
	var gap := int(Time.get_unix_time_from_system()) - saved_at
	if saved_at == 0:
		return "ONE MOMENT..."
	if gap < 90:
		return "SAVED JUST NOW"
	if gap < 5400:
		return "SAVED %d MIN AGO" % (gap / 60)
	return "SAVED %d HOURS AGO" % (gap / 3600) if gap < 172800 else "SAVED %d DAYS AGO" % (gap / 86400)

func draw_panel() -> void:
	m.tap_buttons.clear()
	var cy: float = m._vp().y * 0.5
	m.draw_rect(m._full_rect(), Color(m.INK, 0.6))
	m._pixel_box(Rect2(50.0, cy - 230.0, 440.0, 470.0), m.INK, m.CREAM)
	_cloud(Vector2(270.0, cy - 158.0), 4.0, m.CREAM)
	var lines: Array[String] = []
	if key != "":
		_tick(Vector2(270.0, cy - 154.0), 3.4, m.TEAL)
		lines.assign(["DELETE EVERYTHING?", "NO CONNECTION. NOT DELETED YET." if trouble else "FROM OUR SERVER, NOT FROM HERE."] if sure else ["YOUR STARS ARE SAFE", _ago()])
	elif secret != "":
		lines = ["SIGN IN ON THE PAGE", "NO CONNECTION. IT WILL TRY AGAIN." if trouble else "IT SHOWS THIS TOO:"]
	else:
		lines = ["KEEP YOUR STARS", "YOU WERE SIGNED OUT." if gone else "ON ALL YOUR DEVICES"]
	m._say(Vector2(60.0, cy - 66.0), lines[0], HORIZONTAL_ALIGNMENT_CENTER, 420.0, 26, m.SUN)
	m._say(Vector2(60.0, cy - 30.0), lines[1], HORIZONTAL_ALIGNMENT_CENTER, 420.0, 15, m.CREAM)
	if key != "" and sure:
		m._draw_button("cloud_yes", Rect2(80.0, cy + 40.0, 180.0, 70.0), "..." if _busy == "forget" else "DELETE", m.CORAL, m.CREAM, m.INK, 22)
		m._draw_button("cloud_no", Rect2(280.0, cy + 40.0, 180.0, 70.0), "KEEP", m.TEAL, m.CREAM, m.INK, 22)
	elif key != "":
		m._draw_button("cloud_out", Rect2(80.0, cy + 40.0, 180.0, 70.0), "SIGN OUT", m.INK_SOFT, m.CREAM, m.INK, 18)
		m._draw_button("cloud_delete", Rect2(280.0, cy + 40.0, 180.0, 70.0), "DELETE", m.INK_SOFT, m.CREAM, m.INK, 18)
	elif secret != "":
		m._say(Vector2(60.0, cy + 26.0), code(), HORIZONTAL_ALIGNMENT_CENTER, 420.0, 44, m.CREAM)
		m._draw_button("cloud_in", Rect2(80.0, cy + 54.0, 180.0, 70.0), "OPEN AGAIN", m.CORAL, m.CREAM, m.INK, 18)
		m._draw_button("cloud_cancel", Rect2(280.0, cy + 54.0, 180.0, 70.0), "CANCEL", m.INK_SOFT, m.CREAM, m.INK, 18)
	else:
		m._draw_button("cloud_in", Rect2(80.0, cy + 10.0, 380.0, 76.0), "SIGN IN", m.CORAL, m.CREAM, m.INK, 30)
		m._say(Vector2(60.0, cy + 122.0), "WE KEEP NO NAME AND NO EMAIL.", HORIZONTAL_ALIGNMENT_CENTER, 420.0, 14, m.MIST)
	m._draw_button("cloud_done", Rect2(180.0, cy + 150.0, 180.0, 62.0), "OK", m.INK_SOFT, m.CREAM, m.INK, 22)
