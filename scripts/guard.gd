extends RefCounted
# Exception handling. GDScript has no try/catch: when a line fails, Godot leaves that function half done
# and carries on. So this catches every error as it is reported, and main.gd then repairs the race.
# It also keeps a short error log on the device and notices when the last session ended in a crash.
# Nothing is ever sent anywhere.

const LOG := "errors.log"
const MARK := "racing.txt"
const KEEP := 60 # lines

class Catcher extends Logger:
	var lock := Mutex.new() # errors can come from any thread
	var count := 0
	var notes: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, error_type: int, _traces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		lock.lock()
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1
		if notes.size() < 20:
			var note := "%s:%d %s: %s %s" % [file.get_file(), line, function, code, rationale]
			if not notes.has(note):
				notes.append(note)
		lock.unlock()

static var _catcher: Catcher

var bad_exits := 0 # races in a row that ended with the game dying
var _dir := ""
var _marked := false
var _written := {}

func _init(dir := "user://") -> void:
	_dir = dir
	if _catcher == null:
		_catcher = Catcher.new()
		OS.add_logger(_catcher)
	var path := _dir.path_join(MARK)
	if FileAccess.file_exists(path):
		bad_exits = clampi(FileAccess.get_file_as_string(path).to_int(), 0, 98) + 1
		DirAccess.remove_absolute(path)
		write("the last race ended in a crash (%d in a row)" % bad_exits)

func errors() -> int:
	_catcher.lock.lock()
	var n := _catcher.count
	_catcher.lock.unlock()
	return n

# On while a race is live, off when it is paused, over, or the app is put away.
# If the mark is still there at the next start, the game died mid-race.
func mark(on: bool) -> void:
	if on == _marked:
		return
	_marked = on
	var path := _dir.path_join(MARK)
	if on:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(str(bad_exits))
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

# Puts new errors in the log. The same error is written once a session.
func flush() -> void:
	_catcher.lock.lock()
	var notes := _catcher.notes.duplicate()
	_catcher.notes.clear()
	_catcher.lock.unlock()
	for note: String in notes:
		if not _written.has(note) and _written.size() < 40:
			_written[note] = true
			write(note)

func write(line: String) -> void:
	var path := _dir.path_join(LOG)
	var lines := PackedStringArray()
	if FileAccess.file_exists(path):
		lines = FileAccess.get_file_as_string(path).split("\n", false)
	lines.append("%s %s %s" % [Time.get_datetime_string_from_system(), ProjectSettings.get_setting("application/config/version", ""), line.replace("\n", " ").left(300)])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(lines.slice(-KEEP)) + "\n")
