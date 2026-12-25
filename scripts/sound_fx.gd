class_name SoundFX
extends Node

# All audio is synthesised once at start-up into short WAV clips, then played by normal
# players. That lets sounds overlap, costs almost nothing per frame, and works on the web,
# where real-time generation crackles.

enum MusicMode { NONE, SCENIC, BOSS_INTRO, BOSS_FIGHT }

const RATE := 22050
const MASTER_DB := -7.5
const VOICES := 8
const GUARD := 32

# Coastal progression (Am7 -> Fmaj7 -> Cmaj7 -> G) in Hz
const SCENIC_BASS: Array[float] = [110.0, 87.31, 130.81, 98.0]
const SCENIC_ARP := [
	[220.0, 261.63, 329.63, 392.0],
	[174.61, 220.0, 261.63, 329.63],
	[261.63, 329.63, 392.0, 493.88],
	[196.0, 246.94, 293.66, 392.0],
]
const BOSS_RIFF: Array[float] = [146.83, 146.83, 293.66, 146.83, 116.54, 116.54, 130.81, 164.81]
const INTRO_NOTES: Array[float] = [146.83, 146.83, 174.61, 207.65, 220.0, 293.66]

# name: [start Hz, end Hz, seconds, noise 0..1, volume]
const SWEEPS := {
	"pickup_ev": [520.0, 1180.0, 0.14, 0.0, 0.28],
	"pickup_gas": [340.0, 680.0, 0.13, 0.12, 0.28],
	"near_ev": [780.0, 420.0, 0.11, 0.05, 0.2],
	"near_gas": [260.0, 520.0, 0.11, 0.2, 0.22],
	"scrape": [190.0, 95.0, 0.12, 0.72, 0.3],
	"shunt": [280.0, 82.0, 0.16, 0.65, 0.4],
	"takedown": [420.0, 56.0, 0.38, 0.78, 0.54],
	"boost_ev": [280.0, 920.0, 0.24, 0.1, 0.28],
	"boost_gas": [140.0, 460.0, 0.26, 0.42, 0.32],
	"long_view": [460.0, 1340.0, 0.26, 0.0, 0.28],
	"damage": [195.0, 42.0, 0.36, 0.88, 0.48],
	"pothole": [150.0, 62.0, 0.15, 0.75, 0.34],
	"tire_flat": [310.0, 75.0, 0.42, 0.9, 0.44],
	"tire_inflated": [360.0, 960.0, 0.22, 0.12, 0.28],
	"heal": [420.0, 1080.0, 0.28, 0.0, 0.3],
	"horn": [390.0, 370.0, 0.28, 0.15, 0.4],
	"oil_slip": [240.0, 110.0, 0.2, 0.55, 0.26],
	"wreck_blast": [130.0, 34.0, 0.55, 0.92, 0.56],
	"crash": [160.0, 48.0, 0.32, 0.85, 0.4],
	"win": [440.0, 880.0, 0.38, 0.0, 0.34],
	"siren": [620.0, 470.0, 0.3, 0.0, 0.13],
	"siren_low": [470.0, 620.0, 0.3, 0.0, 0.13],
	"missile": [240.0, 980.0, 0.42, 0.5, 0.36],
	"robot": [900.0, 120.0, 0.34, 0.35, 0.36],
	"zap": [1300.0, 520.0, 0.1, 0.1, 0.16],
	"tick": [620.0, 600.0, 0.07, 0.0, 0.22],
	"star": [700.0, 1400.0, 0.16, 0.0, 0.26],
}

var enabled := true:
	set(v):
		enabled = v
		_refresh()

# 0 to 1. Everything that is not music counts as an effect.
var music_volume := 1.0:
	set(v):
		music_volume = clampf(v, 0.0, 1.0)
		if _music != null:
			_music.volume_db = _db(music_volume)
var effects_volume := 1.0:
	set(v):
		effects_volume = clampf(v, 0.0, 1.0)
		for p in _voices:
			p.volume_db = _db(effects_volume)
		if _tire != null:
			_tire.volume_db = _db(effects_volume)

# Squared, because ears hear half the number as nearly full.
static func _db(volume: float) -> float:
	return MASTER_DB + linear_to_db(maxf(0.0001, volume * volume))

var _clips := {}
var _music_clips := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _music: AudioStreamPlayer
var _engine: AudioStreamPlayer
var _tire: AudioStreamPlayer
var _ev_loop: AudioStreamWAV
var _gas_loop: AudioStreamWAV
var _music_mode := MusicMode.NONE
var _suspended := false

func _ready() -> void:
	for id in SWEEPS:
		_clips[id] = _bake_sweep(SWEEPS[id])
	_music_clips = {
		MusicMode.SCENIC: _bake_scenic(),
		MusicMode.BOSS_INTRO: _bake_intro(),
		MusicMode.BOSS_FIGHT: _bake_boss(),
	}
	_ev_loop = _bake_engine(true)
	_gas_loop = _bake_engine(false)
	for i in VOICES:
		_voices.append(_make_player())
	_music = _make_player()
	_engine = _make_player()
	_tire = _make_player()
	_tire.stream = _bake_tire()
	music_volume = music_volume
	effects_volume = effects_volume
	_refresh()

func _make_player() -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = MASTER_DB
	add_child(p)
	return p

# ─── BAKING ───────────────────────────────────────────────────────────────────

func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	# Godot plays the sample AT loop_end before it jumps back, so loop_end must lie inside the
	# clip. One sample too far reads other memory and crashed real phones (0.1 to 0.2.2.0).
	# The clip's opening is repeated after the loop point: always in bounds, and seamless.
	var n := samples.size()
	var total := n + (GUARD if loop else 0)
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		bytes.encode_s16(i * 2, int(clampf(samples[i % n], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = n
	return wav

func _bake_sweep(p: Array) -> AudioStreamWAV:
	var n := int(float(p[2]) * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var noise := float(p[3])
	for i in n:
		var t := float(i) / float(n)
		phase += lerpf(p[0], p[1], t) / RATE
		var s := sin(phase * TAU)
		if noise > 0.0:
			s = lerpf(s, randf_range(-1.0, 1.0), noise)
		out[i] = s * (1.0 - t) * float(p[4])
	return _to_wav(out, false)

func _bake_scenic() -> AudioStreamWAV:
	var step_n := int(0.22 * RATE)
	var out := PackedFloat32Array()
	out.resize(step_n * 32)
	var bass := 0.0
	var lead := 0.0
	var k := 0
	for step in 32:
		var bar := step / 8
		var chord: Array = SCENIC_ARP[bar]
		var lf := float(chord[step % 4]) / RATE
		var bf := SCENIC_BASS[bar] / RATE
		for i in step_n:
			var t := float(i) / step_n
			bass += bf
			lead += lf
			out[k] = sin(bass * TAU) * (1.0 - t * 0.45) * 0.045 + sin(lead * TAU) * (1.0 - t * 0.8) * 0.032
			k += 1
	return _to_wav(_soften_seam(out), true)

func _bake_boss() -> AudioStreamWAV:
	var step_n := int(0.135 * RATE)
	var out := PackedFloat32Array()
	out.resize(step_n * BOSS_RIFF.size())
	var bass := 0.0
	var lead := 0.0
	var k := 0
	for step in BOSS_RIFF.size():
		var f := BOSS_RIFF[step] / RATE
		for i in step_n:
			var t := float(i) / step_n
			bass += f
			lead += f * 1.5
			var sq := 1.0 if fmod(bass, 1.0) < 0.5 else -1.0
			out[k] = sq * (1.0 - t * 0.65) * 0.068 + (sin(lead * TAU) * 0.03 if step % 4 == 2 else 0.0)
			k += 1
	return _to_wav(_soften_seam(out), true)

func _bake_intro() -> AudioStreamWAV:
	var step_n := int(0.34 * RATE)
	var last := INTRO_NOTES.size() - 1
	var out := PackedFloat32Array()
	out.resize(step_n * INTRO_NOTES.size())
	var phase := 0.0
	var k := 0
	for step in INTRO_NOTES.size():
		for i in step_n:
			var t := float(i) / step_n
			phase += INTRO_NOTES[step] / RATE
			var saw := fmod(phase, 1.0) * 2.0 - 1.0
			var env := (1.0 - t * 0.55) if step < last else (1.0 - t)
			out[k] = (saw * 0.55 + sin(phase * 2.0 * TAU) * 0.45) * env * 0.14
			k += 1
	return _to_wav(out, false)

# Whole cycles only, so the loop is seamless at any pitch.
func _bake_engine(is_ev: bool) -> AudioStreamWAV:
	var period := 200 if is_ev else 450
	var out := PackedFloat32Array()
	out.resize(period * 8)
	for i in out.size():
		var ph := float(i % period) / period
		out[i] = sin(ph * TAU) * 0.55 if is_ev else (sin(ph * TAU) * 0.7 + (ph * 2.0 - 1.0) * 0.3) * 0.68
	return _to_wav(out, true)

func _bake_tire() -> AudioStreamWAV:
	var n := int(0.14 * RATE)
	var hit := int(0.03 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in hit:
		out[i] = randf_range(-0.13, 0.13) * (1.0 - float(i) / hit)
	return _to_wav(out, true)

func _soften_seam(s: PackedFloat32Array) -> PackedFloat32Array:
	var n := 90
	for i in n:
		var g := float(i) / n
		s[i] *= g
		s[s.size() - 1 - i] *= g
	return s

# ─── PLAYBACK ─────────────────────────────────────────────────────────────────

func _audible() -> bool:
	return enabled and not _suspended and _music != null

func _refresh() -> void:
	if _music == null:
		return
	if not _audible():
		for p in _voices:
			p.stop()
		_music.stop()
		_engine.stop()
		_tire.stop()
	elif _music_mode != MusicMode.NONE and not _music.playing and _music_mode != MusicMode.BOSS_INTRO:
		_music.play()

func set_suspended(v: bool) -> void:
	if v != _suspended:
		_suspended = v
		_refresh()

func set_music(mode: int) -> void:
	if _music_mode == mode or _music == null:
		return
	_music_mode = mode as MusicMode
	_music.stop()
	if mode != MusicMode.NONE:
		_music.stream = _music_clips[mode]
		if _audible():
			_music.play()

func set_engine(active: bool, speed_norm: float, is_ev: bool, boosting: bool, flat_tire := false) -> void:
	if _engine == null:
		return
	if not active or not _audible():
		_engine.stop()
		_tire.stop()
		return
	var sp := clampf(speed_norm, 0.0, 1.4)
	var clip := _ev_loop if is_ev else _gas_loop
	if _engine.stream != clip:
		_engine.stream = clip
	var freq := 0.0
	var amp := 0.0
	if is_ev:
		freq = lerpf(110.0, 380.0, sp) + (85.0 if boosting else 0.0)
		amp = 0.1 if boosting else 0.058
	else:
		freq = lerpf(48.0, 130.0, sp) + (28.0 if boosting else 0.0)
		amp = 0.1 if boosting else 0.062
	_engine.pitch_scale = maxf(0.1, freq / (float(RATE) / (200.0 if is_ev else 450.0)))
	_engine.volume_db = _db(effects_volume) + linear_to_db(amp)
	if not _engine.playing:
		_engine.play()
	if flat_tire and not _tire.playing:
		_tire.play()
	elif not flat_tire and _tire.playing:
		_tire.stop()

func play(id: String) -> void:
	if not _audible():
		return
	var v := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	v.stream = _clips[id]
	v.play()

func play_pickup(is_ev: bool) -> void: play("pickup_ev" if is_ev else "pickup_gas")
func play_near_miss(is_ev: bool) -> void: play("near_ev" if is_ev else "near_gas")
func play_boost(is_ev: bool) -> void: play("boost_ev" if is_ev else "boost_gas")
func play_scrape() -> void: play("scrape")
func play_shunt() -> void: play("shunt")
func play_takedown() -> void: play("takedown")
func play_long_view() -> void: play("long_view")
func play_damage() -> void: play("damage")
func play_pothole() -> void: play("pothole")
func play_tire_flat() -> void: play("tire_flat")
func play_tire_inflated() -> void: play("tire_inflated")
func play_heal() -> void: play("heal")
func play_horn() -> void: play("horn")
func play_oil_slip() -> void: play("oil_slip")
func play_wreck_blast() -> void: play("wreck_blast")
func play_crash() -> void: play("crash")
func play_win() -> void: play("win")
func play_tick() -> void: play("tick")
func play_star() -> void: play("star")
