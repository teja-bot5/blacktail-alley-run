class_name Sfx
extends Node
## Plays the pre-rendered audio in assets/audio (made by tools/make_audio.py).
## Music is three loop-locked stems; the game fades them with how the run feels.

const LEVELS := [0.0, -9.0, -80.0]
const LEVEL_NAMES := ["ON", "LOW", "OFF"]
const SOUNDS := {
	"step": [preload("res://assets/audio/step0.ogg"), preload("res://assets/audio/step1.ogg"), preload("res://assets/audio/step2.ogg")],
	"jump": [preload("res://assets/audio/jump.ogg")], "flip": [preload("res://assets/audio/flip.ogg")],
	"land": [preload("res://assets/audio/land.ogg")], "slide": [preload("res://assets/audio/slide.ogg")],
	"fish": [preload("res://assets/audio/fish.ogg")], "milk": [preload("res://assets/audio/milk.ogg")],
	"hit": [preload("res://assets/audio/hit.ogg")], "smash": [preload("res://assets/audio/smash.ogg")],
	"boing": [preload("res://assets/audio/boing.ogg")], "close": [preload("res://assets/audio/close.ogg")],
	"zoom": [preload("res://assets/audio/zoom.ogg")], "mission": [preload("res://assets/audio/mission.ogg")],
	"tap": [preload("res://assets/audio/tap.ogg")], "over": [preload("res://assets/audio/over.ogg")],
	"flap": [preload("res://assets/audio/flap.ogg")],
}
const STEMS := [preload("res://assets/audio/music_base.ogg"), preload("res://assets/audio/music_lead.ogg"), preload("res://assets/audio/music_drive.ogg")]

var level := 0
var mix := [0.35, 0.0, 0.0]  # target loudness of each stem, 0..1
var _now := [0.0, 0.0, 0.0]
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_sync = AudioStreamSynchronized.new()
	_sync.stream_count = STEMS.size()
	for i in STEMS.size():
		STEMS[i].loop = true
		_sync.set_sync_stream(i, STEMS[i])
		_sync.set_sync_stream_volume(i, -60.0)
	_music = AudioStreamPlayer.new()
	_music.stream = _sync
	_music.volume_db = -11.0
	add_child(_music)
	_music.play()
	var amb := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = preload("res://assets/audio/ambience.ogg")
	s.loop = true
	amb.stream = s
	amb.volume_db = -17.0
	add_child(amb)
	amb.play()


func _process(dt: float) -> void:
	for i in 3:
		_now[i] = move_toward(_now[i], mix[i], dt * 0.9)
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(_now[i], 0.001)))


func play(sound: String, vol_db := 0.0, jitter := 0.0, pitch := 1.0) -> void:
	var p := _players[_next]  # round-robin: the newest sound always gets heard
	_next = (_next + 1) % _players.size()
	var set_: Array = SOUNDS[sound]
	p.stream = set_[randi() % set_.size()]
	p.volume_db = vol_db
	p.pitch_scale = pitch * (1.0 + randf_range(-jitter, jitter))
	p.play()


func set_level(l: int) -> void:
	level = l
	AudioServer.set_bus_volume_db(0, LEVELS[level])
	AudioServer.set_bus_mute(0, level == LEVELS.size() - 1)


func cycle_level() -> int:
	set_level((level + 1) % LEVELS.size())
	return level
