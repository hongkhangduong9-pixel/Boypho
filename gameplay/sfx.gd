# Âm thanh phát từ file .ogg trong assets/audio.
extends Node

const DIR := "res://assets/audio/"
const SOUNDS := ["whoosh", "turbo", "hit", "crash", "thud", "jump", "click", "over", "ding", "horn", "whistle", "brake", "alarm", "win", "scream"]
var juice: Node3D
var _snd := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _engine: AudioStreamPlayer
var _siren: AudioStreamPlayer
var _music: AudioStreamPlayer
var _mute := DisplayServer.get_name() == "headless"  # CI: không phát


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id: String in SOUNDS:
		_snd[id] = load(DIR + id + ".ogg")
	_music = _loop("music")
	_music.volume_db = -9.0
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_engine = _loop("engine")
	_siren = _loop("siren")


func _loop(id: String) -> AudioStreamPlayer:
	var stream: AudioStreamOggVorbis = load(DIR + id + ".ogg")
	stream.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = -60.0
	add_child(p)
	if not _mute:
		p.play()
	return p


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	if _mute:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _snd[id]
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func hook_buttons(root: Node) -> void:
	for b in root.find_children("*", "BaseButton", true, false):
		b.pressed.connect(play.bind("click"))


func _process(_delta: float) -> void:
	var run: bool = not get_tree().paused and juice.dead_t < 0.0
	_engine.stream_paused = not run
	_siren.stream_paused = not run or not juice.police.visible
	var ratio := clampf((juice.player.speed_kmh - 50.0) / 150.0, 0.0, 1.0)
	_engine.pitch_scale = 0.9 + ratio * 1.8
	_engine.volume_db = -10.0 + ratio * 4.0
	_siren.volume_db = lerpf(-10.0, -32.0, clampf(juice.gap, 0.0, 1.0))
