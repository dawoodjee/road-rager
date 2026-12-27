extends RefCounted

# Signs beside the road: painted boards, posters, and glowing screens in the cities.
# A product is not beside the road at all: it stands in one of the story scenes, see scenes.gd.
# Now and then a small plane pulls a banner along the coast instead.
# The view comes first: one or two on a whole road, never more.
# What is on them comes from the ad pack, `ads/pack.json` with one picture for each ad. To change an ad, change its picture.
# A missing, broken or wrong picture never shows: a joke ad drawn right here takes its place.
# They stand on the sea side, where no car can go. One at a time, never over the road, and they change nothing about a race.
# How often each was properly seen is counted on this device and sent nowhere.

const PACK := "res://ads/pack.json"
const SIZES := {"board": Vector2(64, 53), "poster": Vector2(54, 71), "screen": Vector2(52, 72), "banner": Vector2(130, 14), "product": Vector2(48, 64)}
const LARGEST := 1024 # dots along one side of a picture
const MOST := 60 # ads in one pack
const COUNTED := 80 # different ads the save counts
const SEEN := 0.8 # seconds in full view before it counts
const OFF := 13.0 # from the edge of the road to the frame
const PLANE_X := 34.0 # its line, from the edge of the road: over the water, clear of the cars
const PLANE_PACE := 85.0 # how fast it draws ahead of you, in screen pixels a second
const PLANE_LONG := 172.0 # from its nose to the end of the banner
const GAP := 0.42 # of the road, between one and the next
const INK := Color("#1a2340")
const CREAM := Color("#fff3d6")

var m # the game
var dice := RandomNumberGenerator.new()
var ads: Array = [] # {id, kind, pic, frames, back}
var signs: Array = [] # {y, ad}
var next := 0.0
var plane := {} # {y, ad} while one flies
var _fly := false # the next one is a plane
var _hat := {} # kind of place -> ads still to be shown before any comes back
var _view := {} # id -> seconds in full view, below zero once it is counted
var _now := {} # ids in full view in the last picture drawn

func _init(game) -> void:
	m = game
	read(PACK)

# ─── THE PACK ─────────────────────────────────────────────────────────────────

func read(path: String, today := "") -> void:
	ads.clear()
	_hat.clear()
	if today == "":
		today = Time.get_date_string_from_system()
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	var json := JSON.new()
	if text == "" or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY or typeof(json.data.get("ads")) != TYPE_ARRAY:
		return
	for one: Variant in json.data["ads"]:
		if typeof(one) == TYPE_DICTIONARY and ads.size() < MOST:
			_take(one, path.get_base_dir(), today)

static func _word(one: Dictionary, key: String, fallback := "") -> String:
	return str(one[key]) if typeof(one.get(key)) == TYPE_STRING else fallback

func _take(one: Dictionary, folder: String, today: String) -> void:
	var id := _word(one, "id").substr(0, 24)
	var kind := _word(one, "kind", "board")
	var from := _word(one, "from")
	var until := _word(one, "until")
	if id == "" or not SIZES.has(kind) or ads.any(func(a): return a["id"] == id):
		return
	if (from != "" and today < from) or (until != "" and today > until):
		return
	var frames := clampi(int(one["frames"]), 1, 12) if typeof(one.get("frames")) == TYPE_FLOAT and is_finite(one["frames"]) else 1
	var lands: Array[String] = []
	if typeof(one.get("in")) == TYPE_ARRAY:
		for land: Variant in one["in"]:
			if typeof(land) == TYPE_STRING and lands.size() < 20:
				lands.append((land as String).to_upper())
	ads.append({"id": id, "kind": kind, "in": lands, "scene": _word(one, "scene").substr(0, 12), "name": _word(one, "name").to_upper().substr(0, 14), "pic": _picture(folder.path_join(_word(one, "picture").get_file()), kind, frames), "frames": frames})

# The picture, or null when it is not there, cannot be read, is far too big, or has the wrong shape.
func _picture(path: String, kind: String, frames: int) -> Texture2D:
	if not path.get_extension() in ["png", "webp", "jpg"] or not ResourceLoader.exists(path, "Texture2D"):
		return null
	var pic := load(path) as Texture2D
	if pic == null or pic.get_width() < 8 or pic.get_height() < 8 or pic.get_width() > LARGEST or pic.get_height() > LARGEST:
		return null
	var want: Vector2 = SIZES[kind]
	var shape := float(pic.get_width()) / float(frames) / float(pic.get_height())
	return pic if absf(shape / (want.x / want.y) - 1.0) < 0.08 else null

# What can hang here. A board or a screen is from this country when the pack has one, and artists and planes go everywhere.
func _fits_here(kinds: Array[String], country: String) -> Array:
	var out: Array = []
	for kind in kinds:
		var all := ads.filter(func(a): return a["kind"] == kind)
		var home := all.filter(func(a): return country in a["in"])
		var free := all.filter(func(a): return (a["in"] as Array).is_empty())
		out.append_array(home if not home.is_empty() and kind in ["board", "screen"] else home + free)
	return out

# Every ad gets its turn before one comes back.
func _draw_one(kinds: Array[String]) -> Dictionary:
	var country := str(m._road().get("country", ""))
	var place := "+".join(kinds) + country
	var left: Array = _hat.get(place, [])
	if left.is_empty():
		left = _fits_here(kinds, country)
		for i in range(left.size() - 1, 0, -1):
			var j := dice.randi_range(0, i)
			var keep: Dictionary = left[i]
			left[i] = left[j]
			left[j] = keep
	_hat[place] = left
	return left.pop_back() if not left.is_empty() else {"id": "house", "kind": "board", "pic": null, "frames": 1}

# ─── ALONG THE ROAD ───────────────────────────────────────────────────────────

func start() -> void:
	dice.randomize() # no race depends on it, and everybody gets to see them all
	signs.clear()
	plane = {}
	_view.clear()
	_now.clear()
	next = m.distance + _road() * dice.randf_range(0.2, 0.4)

func plan_ahead() -> void:
	next = m.distance + _road() * GAP

# How long this road is, for spreading them out. An endless one counts as several.
func _road() -> float:
	return clampf(m.stage_len, 2000.0, 8000.0)

func _land_ok() -> bool:
	return m.eras.here == "" and not m.scenery.land(m._style()) in ["tunnel", "avenue", "square"]

# Its frame, on a straight road. Drawing adds the bend.
func rect_of(one: Dictionary) -> Rect2:
	var size: Vector2 = SIZES[one["ad"]["kind"]]
	return Rect2(Vector2(m.ROAD_RIGHT + OFF, float(one["y"]) - size.y), size)

# Is there room between the road and the edge of the screen? The coast bends, so not everywhere.
func fits(y: float, kind: String) -> bool:
	return m.ROAD_RIGHT + OFF + SIZES[kind].x + 3.0 + maxf(0.0, maxf(m.bend_at(y), m.bend_at(y - SIZES[kind].y))) <= m.W + m._ox()

func near(y: float) -> bool:
	return signs.any(func(one): return absf(float(one["y"]) - 40.0 - y) < 90.0)

func put(y: float, ad := {}) -> Dictionary:
	if ad.is_empty():
		var kinds: Array[String] = ["board", "poster"]
		if m.scenery.land(m._style()) == "city":
			kinds = ["board", "screen"]
		ad = _draw_one(kinds)
	var one := {"y": y, "ad": ad}
	signs.append(one)
	return one

func step(delta: float, dy: float) -> void:
	if not _land_ok():
		signs.clear()
		plane = {}
	elif m.distance >= next:
		var y: float = m._world_bounds().position.y - 20.0
		var ahead: float = (m.player_y - y) / m.PX_PER_M
		var free: bool = signs.is_empty() and plane.is_empty() and m.distance + ahead < m.stage_len - 30.0 and not is_finite(m.gate_y)
		if free and ((_fly and take_off()) or fits(y, "board")):
			if plane.is_empty():
				put(y)
			_fly = dice.randf() < 0.28
			next = m.distance + _road() * dice.randf_range(GAP, GAP + 0.1)
		else:
			next = m.distance + 25.0
	coast(delta, dy)
	if m.state == m.State.PLAYING:
		_count(delta)

# A plane comes up from behind, when the pack has a banner for it.
func take_off(ad := {}) -> bool:
	if ad.is_empty():
		if not ads.any(func(a): return a["kind"] == "banner" and a["pic"] != null):
			return false
		var kinds: Array[String] = ["banner"]
		ad = _draw_one(kinds)
	if ad["pic"] == null:
		return false
	plane = {"y": m._vp().y + 40.0, "ad": ad}
	return true

func coast(delta: float, dy: float) -> void:
	if not plane.is_empty():
		plane["y"] = float(plane["y"]) - PLANE_PACE * delta
		if not float(plane["y"]) > m._world_bounds().position.y - PLANE_LONG - 40.0:
			plane = {}
	var bottom: float = m._world_bounds().end.y + 120.0
	for i in range(signs.size() - 1, -1, -1):
		signs[i]["y"] = float(signs[i]["y"]) + dy
		if not float(signs[i]["y"]) <= bottom: # gone by, or not a number
			signs.remove_at(i)

# ─── COUNTING ─────────────────────────────────────────────────────────────────

func _count(delta: float) -> void:
	for id: String in _view.keys():
		if not _now.has(id):
			_view.erase(id)
	for id: String in _now:
		var t := float(_view.get(id, 0.0))
		if t < 0.0:
			continue
		_view[id] = t + delta
		if t + delta >= SEEN:
			_view[id] = -1.0
			saw(id) # written with the result of the race

# Whole on the screen, and below the top bar.
func _in_view(box: Rect2) -> bool:
	var shift := Vector2(m.bend_x, 0.0)
	var pivot: Vector2 = m._zoom_pivot()
	var a: Vector2 = pivot + (box.position + shift - pivot) * m.world_zoom
	var b: Vector2 = pivot + (box.end + shift - pivot) * m.world_zoom
	return a.y > m._hud_h() and b.y < m._vp().y and a.x >= -m._ox() - 1.0 and b.x <= m.W + m._ox() + 1.0

# ─── DRAWING ──────────────────────────────────────────────────────────────────

func fresh_picture() -> void:
	_now.clear()

func draw() -> void:
	if m.state == m.State.TITLE or m.state == m.State.MAP or m.state == m.State.LOBBY:
		return
	for one: Dictionary in signs:
		m._on_bend(float(one["y"]))
		_stand(rect_of(one), one["ad"])
	m._off_bend()

# Above everything on the ground. The banner follows the coast like a ribbon, and reads from below.
func draw_plane() -> void:
	if plane.is_empty() or m.state == m.State.TITLE or m.state == m.State.MAP or m.state == m.State.LOBBY:
		return
	var x: float = m.ROAD_RIGHT + PLANE_X
	var y := float(plane["y"])
	var ad: Dictionary = plane["ad"]
	var pic := _sharp(ad, SIZES["banner"].x)
	var n := 13
	var step_y: float = SIZES["banner"].x / float(n)
	var tail := y + PLANE_LONG
	for shade in 2: # first the shadow of all of it, then the thing itself
		for k in n: # k counts from the end of the banner towards the plane
			var at := Vector2(x + sin(m.wave_time * 3.0 - float(k) * 0.55) * 1.6, tail - step_y * (float(k) + 0.5))
			m._on_bend(at.y)
			m._set_world_transform(at + (Vector2(9.0, 13.0) if shade == 0 else Vector2.ZERO), -PI * 0.5)
			var bit := Rect2(-step_y * 0.5 - 0.3, -7.0, step_y + 0.6, 14.0)
			if shade == 0:
				m.draw_rect(bit, Color(0, 0, 0, 0.13))
			else:
				m.draw_rect(bit.grow_individual(0.0, 1.5, 0.0, 1.5), INK)
				m.draw_texture_rect_region(pic, bit, Rect2(float(pic.get_width()) * float(k) / float(n), 0.0, float(pic.get_width()) / float(n), pic.get_height()))
		m._on_bend(y)
		if shade == 1:
			m.draw_line(Vector2(x, y + 12.0), Vector2(x, tail - SIZES["banner"].x), INK, 1.5)
		_plane_body(Vector2(x, y) + (Vector2(9.0, 13.0) if shade == 0 else Vector2.ZERO), shade == 0)
	m._on_bend(y + PLANE_LONG * 0.5)
	if _in_view(Rect2(x - 7.0, tail - SIZES["banner"].x, 14.0, SIZES["banner"].x)):
		_now[ad["id"]] = true
	m._off_bend()

func _plane_body(at: Vector2, shade: bool) -> void:
	var dark := Color(0, 0, 0, 0.13)
	if not shade:
		m.draw_rect(Rect2(at + Vector2(-18.0, -7.0), Vector2(36.0, 10.0)), INK)
		m.draw_rect(Rect2(at + Vector2(-8.5, 9.0), Vector2(17.0, 6.0)), INK)
		m.draw_rect(Rect2(at + Vector2(-4.0, -14.0), Vector2(8.0, 29.0)), INK)
	m.draw_rect(Rect2(at + Vector2(-16.5, -5.5), Vector2(33.0, 7.0)), dark if shade else Color("#ffc94d"))
	if shade:
		m.draw_rect(Rect2(at + Vector2(-3.0, -13.0), Vector2(6.0, 7.5)), dark)
		m.draw_rect(Rect2(at + Vector2(-3.0, 1.5), Vector2(6.0, 12.0)), dark)
		return
	for side: float in [-16.5, 11.5]:
		m.draw_rect(Rect2(at + Vector2(side, -5.5), Vector2(5.0, 7.0)), Color("#ff6b4a"))
	m.draw_rect(Rect2(at + Vector2(-7.0, 10.5), Vector2(14.0, 3.0)), Color("#ff6b4a"))
	m.draw_rect(Rect2(at + Vector2(-2.5, -12.5), Vector2(5.0, 26.0)), Color("#fff3d6"))
	m.draw_rect(Rect2(at + Vector2(-2.0, -4.0), Vector2(4.0, 4.5)), Color("#3a4668"))
	var spin: float = 8.0 * absf(cos(m.wave_time * 23.0))
	m.draw_line(at + Vector2(-spin, -15.0), at + Vector2(spin, -15.0), Color(1, 1, 1, 0.75), 1.8)

func _stand(r: Rect2, ad: Dictionary) -> void:
	var foot := r.end.y + 13.0
	for x: float in [r.position.x + 10.0, r.end.x - 10.0]:
		m.draw_line(Vector2(x + 3.0, foot + 1.0), Vector2(x + 14.0, foot + 7.0), Color(0, 0, 0, 0.16), 5.0)
		m.draw_rect(Rect2(x - 3.0, r.end.y, 6.0, 13.0), INK)
		m.draw_rect(Rect2(x - 1.5, r.end.y, 2.5, 12.0), Color("#a9825a"))
	m.draw_rect(Rect2(r.position + Vector2(6.0, 8.0), r.size), Color(0, 0, 0, 0.18))
	if ad["kind"] == "screen":
		m.draw_rect(r.grow(7.0), Color(1.0, 0.9, 0.7, 0.10))
	m.draw_rect(r.grow(3.0), INK)
	m.draw_rect(r.grow(1.5), Color("#a9825a") if ad["kind"] != "screen" else Color("#3a4668"))
	show_ad(r, ad)
	if m._is_dark() and ad["kind"] != "screen": # two small lamps
		for x: float in [r.position.x + 16.0, r.end.x - 16.0]:
			m.draw_colored_polygon(PackedVector2Array([Vector2(x - 2.0, r.position.y), Vector2(x + 2.0, r.position.y), Vector2(x + 13.0, r.position.y + 24.0), Vector2(x - 13.0, r.position.y + 24.0)]), Color(1.0, 0.93, 0.7, 0.16))
			m.draw_rect(Rect2(x - 3.0, r.position.y - 6.0, 6.0, 4.0), Color("#ffe6a8"))

# Fills `r` with the ad. A taller or shorter spot shows the middle of the picture.
func show_ad(r: Rect2, ad: Dictionary) -> void:
	var pic: Texture2D = _sharp(ad, r.size.x)
	if pic == null:
		house(r)
	else:
		var frames: int = ad["frames"]
		var wide := float(pic.get_width()) / float(frames)
		var high := minf(float(pic.get_height()), wide * r.size.y / r.size.x)
		var part := Rect2(wide * float(int(m.wave_time * 2.5) % frames), (float(pic.get_height()) - high) * 0.5, wide, high)
		var tall := r.size.x * high / wide
		if tall < r.size.y - 0.5: # the spot is taller than the picture
			m.draw_rect(r, INK)
		m.draw_texture_rect_region(pic, Rect2(r.position.x, r.position.y + (r.size.y - tall) * 0.5, r.size.x, tall), part, Color("#c9cbe0") if m._is_dark() and ad["kind"] != "screen" else Color.WHITE)
	if _in_view(r):
		_now[ad["id"]] = true

# The picture at the size this screen needs, so small words stay readable. Made once, and again when the window changes.
func _sharp(ad: Dictionary, across: float) -> Texture2D:
	var pic: Texture2D = ad["pic"]
	if pic == null:
		return null
	var wide := int(roundf(across * absf(m.get_viewport().get_screen_transform().get_scale().x))) * int(ad["frames"])
	if int(ad.get("wide", 0)) == wide:
		return ad["shown"]
	ad["wide"] = wide
	ad["shown"] = pic
	if wide >= 16 and wide < pic.get_width():
		var im := pic.get_image()
		if im != null and not im.is_empty() and (not im.is_compressed() or im.decompress() == OK):
			im.resize(wide, maxi(1, int(roundf(float(pic.get_height()) * float(wide) / float(pic.get_width())))), Image.INTERPOLATE_LANCZOS)
			ad["shown"] = ImageTexture.create_from_image(im)
	return ad["shown"]

# For when there is nothing else to show.
func house(r: Rect2) -> void:
	m.draw_rect(r, Color("#e9b94a"))
	var c := r.get_center() - Vector2(0.0, 7.0)
	m.draw_arc(c, 11.0, 0.0, TAU, 20, INK, 2.5)
	for x: float in [-4.0, 4.0]:
		m.draw_circle(c + Vector2(x, -2.0), 1.8, INK)
	m.draw_arc(c, 6.0, 0.3, PI - 0.3, 8, INK, 2.0)
	m._say(Vector2(r.position.x + 2.0, r.end.y - 5.0), "YOUR AD", HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 4.0, 10, INK)

# What stands in this story scene, or nothing. The last one in the pack wins, so a sponsor goes below the joke it replaces.
func product(scene: String) -> Dictionary:
	for i in range(ads.size() - 1, -1, -1):
		if ads[i]["kind"] == "product" and ads[i]["scene"] == scene and ads[i]["pic"] != null:
			return ads[i]
	return {}

func saw(id: String) -> void:
	var seen: Dictionary = m.save.data["signs_seen"]
	if seen.has(id) or seen.size() < COUNTED:
		seen[id] = int(seen.get(id, 0)) + 1

# One for a screen on a house in the city, or nothing when the pack has none.
func for_house(id: int) -> Dictionary:
	var list := ads.filter(func(a): return a["kind"] == "screen" and a["pic"] != null)
	return list[posmod(id, list.size())] if not list.is_empty() else {}
