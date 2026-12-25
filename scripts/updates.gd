extends Node

# Asks our own site which version is the newest, so the menu can say so in one quiet line.
# It sends nothing about the player, never interrupts, and no answer simply means no line.

const SITE := preload("res://scripts/duel.gd").SITE
const FILES := "https://github.com/dawoodjee/road-rager/releases/" # the only place an app update may come from
const WAIT := 3600.0 # seconds between questions

var on_page := OS.has_feature("web")
var newest := "" # set only when it is newer than this game
var link := ""
var _asked := -WAIT
var _http: HTTPRequest

static func wanted() -> bool:
	return not OS.is_debug_build() and (OS.has_feature("web") or OS.has_feature("android"))

static func mine() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	_http.body_size_limit = 4096
	_http.request_completed.connect(_answered)
	add_child(_http)
	look()

func look() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _http == null or now - _asked < WAIT:
		return
	_asked = now
	var url := "https://" + SITE.get_base_dir() + "/version.json"
	if on_page:
		url = str(JavaScriptBridge.eval("new URL('../version.json', document.baseURI).href", true))
	_http.cancel_request()
	_http.request(url + "?t=%d" % int(Time.get_unix_time_from_system() / 60.0))

func _answered(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		hear(body)

func hear(body: PackedByteArray) -> void:
	if body.is_empty() or body.size() > 4096 or body.has(0) or body.has(0xff) or body.has(0xfe):
		return
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var said: Variant = json.data.get("version")
	if typeof(said) != TYPE_STRING or not newer(said, mine()):
		return
	newest = said
	var file: Variant = json.data.get("android")
	link = file if typeof(file) == TYPE_STRING and (file as String).begins_with(FILES) else FILES + "latest"

# Four numbers with dots, or it is not a version.
static func parts(v: String) -> Array[int]:
	var out: Array[int] = []
	for p in v.split("."):
		if p.length() > 6 or not p.is_valid_int() or p.to_int() < 0:
			return []
		out.append(p.to_int())
	return out if out.size() == 4 else ([] as Array[int])

static func newer(a: String, b: String) -> bool:
	var x := parts(a)
	var y := parts(b)
	if x.is_empty() or y.is_empty():
		return false
	for i in 4:
		if x[i] != y[i]:
			return x[i] > y[i]
	return false

# The app opens the download. The page fetches the new game past every cache and starts again. Stars stay.
func fetch() -> void:
	if on_page:
		JavaScriptBridge.eval("""(async function(){
			try { for (const r of await navigator.serviceWorker.getRegistrations()) await r.unregister(); } catch (e) {}
			try { for (const k of await caches.keys()) await caches.delete(k); } catch (e) {}
			try { await Promise.all(['index.pck','index.js','index.wasm.gz'].map(f => fetch(f, {cache: 'reload'}))); } catch (e) {}
			location.reload();
		})()""", true)
	elif link != "":
		OS.shell_open(link)
