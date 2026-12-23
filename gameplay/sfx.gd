# Âm thanh tự tổng hợp bằng code, không cần file ngoài.
extends Node

const RATE := 22050
var juice: Node3D
var _snd := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _engine: AudioStreamPlayer
var _siren: AudioStreamPlayer
var _music: AudioStreamPlayer
var _mute := DisplayServer.get_name() == "headless" or OS.has_feature("android")  # CI + chế độ an toàn


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var lp := [0.0]
	var noise := func(k: float) -> float:
		lp[0] = lerpf(lp[0], randf_range(-1.0, 1.0), k)
		return lp[0]
	_snd["whoosh"] = _wav(0.3, func(t: float) -> float: return noise.call(0.25) * sin(PI * t / 0.3) * 1.4)
	_snd["turbo"] = _wav(0.7, func(t: float) -> float: return (sin(TAU * (180.0 * t + 500.0 * t * t)) * 0.3 + noise.call(0.4) * 0.5) * (1.0 - t / 0.7))
	_snd["hit"] = _wav(0.3, func(t: float) -> float: return (sin(TAU * 110.0 * t) * 0.6 + noise.call(0.5)) * exp(-14.0 * t))
	_snd["crash"] = _wav(1.1, func(t: float) -> float: return noise.call(0.7) * exp(-4.0 * t) + sin(TAU * 55.0 * t) * 0.6 * exp(-6.0 * t) + (sin(TAU * 1730.0 * t) + sin(TAU * 2410.0 * t)) * 0.12 * exp(-5.0 * t))
	_snd["thud"] = _wav(0.2, func(t: float) -> float: return (sin(TAU * 75.0 * t) * 0.8 + noise.call(0.1)) * exp(-18.0 * t))
	_snd["jump"] = _wav(0.4, func(t: float) -> float: return sin(TAU * (300.0 * t + 900.0 * t * t)) * 0.35 * (1.0 - t / 0.4))
	_snd["click"] = _wav(0.06, func(t: float) -> float: return sin(TAU * 900.0 * t) * 0.3 * exp(-50.0 * t))
	_snd["over"] = _wav(0.9, func(t: float) -> float: return sin(TAU * [392.0, 311.0, 233.0][mini(int(t / 0.3), 2)] * t) * 0.35 * (1.0 - fmod(t, 0.3) / 0.4))
	_snd["ding"] = _wav(0.25, func(t: float) -> float: return (sin(TAU * 880.0 * t) + sin(TAU * 1320.0 * t)) * 0.2 * exp(-10.0 * t))
	_snd["horn"] = _wav(0.45, func(t: float) -> float: return (signf(sin(TAU * 415.0 * t)) + signf(sin(TAU * 523.0 * t))) * 0.14 * float(fmod(t, 0.25) < 0.18))
	_snd["whistle"] = _wav(0.5, func(t: float) -> float: return sin(TAU * 2300.0 * t + 6.0 * sin(TAU * 28.0 * t)) * 0.22)
	_snd["brake"] = _wav(0.45, func(t: float) -> float: return (sin(TAU * 1900.0 * t + 3.0 * noise.call(0.3)) * 0.12 + noise.call(0.8) * 0.15) * (1.0 - t / 0.45))
	# Nhạc nền 4 giây: trống, bass, giai điệu La thứ.
	_music = _loop(_wav(4.0, func(t: float) -> float:
		var root: float = [110.0, 87.31, 130.81, 98.0][int(t) % 4]
		var bt := fmod(t, 0.5)
		var kick := sin(TAU * (55.0 * bt + 3.0 * (1.0 - exp(-30.0 * bt)))) * exp(-12.0 * bt) * 0.5
		var hat := randf_range(-1.0, 1.0) * exp(-60.0 * fmod(t + 0.25, 0.5)) * 0.12
		var bass := sin(TAU * root * t) * 0.22 * (1.0 - fmod(t, 0.25) * 3.0)
		var note: float = root * [4.0, 5.0, 6.0, 8.0, 6.0, 5.0][int(t * 8.0) % 6]
		return kick + hat + bass + signf(sin(TAU * note * t)) * 0.07 * exp(-12.0 * fmod(t, 0.125)), true))
	_music.volume_db = -14.0
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_engine = _loop(_wav(0.5, func(t: float) -> float: return fmod(t * 60.0, 1.0) * 0.35 - 0.17 + signf(sin(TAU * 30.0 * t)) * 0.08 + sin(TAU * 120.0 * t) * 0.1, true))
	_siren = _loop(_wav(1.2, func(t: float) -> float: return sin(TAU * (660.0 * t if t < 0.6 else 880.0 * (t - 0.6))) * 0.3, true))


func _wav(dur: float, f: Callable, loop := false) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v: float = f.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
	return w


func _loop(stream: AudioStreamWAV) -> AudioStreamPlayer:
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
