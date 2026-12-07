extends Node

var enabled: bool = true
var _sfx_players: Array[AudioStreamPlayer] = []
var _ambient_player: AudioStreamPlayer
var _tones: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_players.append(p)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.volume_db = -22.0
	add_child(_ambient_player)

	_tones["ui_click"] = _synth_tone(660.0, 0.07, 0.25, true)
	_tones["footstep"] = _synth_noise_step(0.08, 0.18)
	_tones["dialogue"] = _synth_tone(528.0, 0.12, 0.22, true)
	_tones["temple_bell"] = _synth_bell(432.0, 1.4, 0.45)
	_tones["scroll_collect"] = _synth_chord([523.25, 659.25, 783.99], 0.55, 0.35)
	_tones["mission_complete"] = _synth_chord([440.0, 554.37, 659.25, 880.0], 0.9, 0.38)
	_tones["wind_ambience"] = _synth_wind_loop(2.0, 0.08)

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled and _ambient_player.playing:
		_ambient_player.stop()

func start_village_ambience() -> void:
	if not enabled:
		return
	if _tones.has("wind_ambience") and not _ambient_player.playing:
		_ambient_player.stream = _tones["wind_ambience"]
		_ambient_player.play()

func play_sfx(key: String, volume_db: float = -6.0) -> void:
	if not enabled or not _tones.has(key):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _tones[key]
			p.volume_db = volume_db
			p.play()
			return
	_sfx_players[0].stream = _tones[key]
	_sfx_players[0].volume_db = volume_db
	_sfx_players[0].play()

func _synth_tone(freq: float, duration: float, amp: float, decay: bool) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := (1.0 - t / duration) if decay else 1.0
		var sample := int(clamp(sin(TAU * freq * t) * amp * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _synth_bell(freq: float, duration: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 3.2)
		var val := sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 2.0 * t) * 0.25 + sin(TAU * freq * 3.01 * t) * 0.1
		var sample := int(clamp(val * amp * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _synth_chord(freqs: Array, duration: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var env := exp(-t * 2.6)
		var sum := 0.0
		for f in freqs:
			sum += sin(TAU * float(f) * t)
		sum /= max(1, freqs.size())
		var sample := int(clamp(sum * amp * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _synth_noise_step(duration: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(count):
		var t := float(i) / float(rate)
		var env := (1.0 - t / duration)
		var thud := sin(TAU * 110.0 * t) * 0.5 + rng.randf_range(-0.5, 0.5) * 0.5
		var sample := int(clamp(thud * amp * env, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _synth_wind_loop(duration: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var mod := 0.65 + 0.35 * sin(TAU * 0.5 * t)
		lp = lerp(lp, rng.randf_range(-1.0, 1.0), 0.08)
		var sample := int(clamp(lp * amp * mod, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav
