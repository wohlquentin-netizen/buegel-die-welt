extends Node
## Prozedurale Klänge: keine externen Audiodateien nötig. Alles wird beim Start erzeugt.

const RATE := 22050
const TAU_F := TAU

var _sounds: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer
var _iron: AudioStreamPlayer
var _next_player := 0
var _rng := RandomNumberGenerator.new()
var _iron_active := false
var _ducked := false


func _ready() -> void:
	_rng.seed = 987654321
	_build_sounds()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "Effekte"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Musik"
	_music.stream = _sounds.get("music")
	_music.volume_db = float(GameData.audio_cfg().get("music_volume_db", -7.0))
	add_child(_music)
	_ambience = AudioStreamPlayer.new()
	_ambience.bus = "Musik"
	_ambience.stream = _sounds.get("ambience")
	_ambience.volume_db = float(GameData.audio_cfg().get("ambience_volume_db", -17.0))
	add_child(_ambience)
	_iron = AudioStreamPlayer.new()
	_iron.bus = "Effekte"
	_iron.stream = _sounds.get("iron_loop")
	add_child(_iron)
	play_music()


func play_music() -> void:
	if _music != null and not _music.playing:
		_music.play()
	if _ambience != null and not _ambience.playing:
		_ambience.play()


func stop_music() -> void:
	if _music != null:
		_music.stop()
	if _ambience != null:
		_ambience.stop()


func is_music_playing() -> bool:
	return _music != null and _music.playing


func is_ambience_playing() -> bool:
	return _ambience != null and _ambience.playing


func is_ducked() -> bool:
	return _ducked


func set_duck(paused: bool) -> void:
	if _ducked == paused:
		return
	_ducked = paused
	var cfg := GameData.audio_cfg()
	var music_db := float(cfg.get("music_volume_db", -7.0))
	var ambience_db := float(cfg.get("ambience_volume_db", -17.0))
	if _music != null:
		_music.volume_db = music_db + (float(cfg.get("music_paused_db", -12.0)) if paused else 0.0)
	if _ambience != null:
		_ambience.volume_db = ambience_db + (float(cfg.get("ambience_paused_db", -8.0)) if paused else 0.0)


func get_stream(sound: String) -> AudioStream:
	if not _sounds.has(sound):
		return null
	return _sounds[sound] as AudioStream


func has_sound(sound: String) -> bool:
	return _sounds.has(sound)


func get_sound_names() -> Array:
	return _sounds.keys()


func play_sfx(sound: String, pitch: float = 1.0, volume_offset: float = 0.0) -> void:
	if not _sounds.has(sound) or _players.is_empty():
		return
	var chosen: AudioStreamPlayer = null
	for i in _players.size():
		var idx := (_next_player + i) % _players.size()
		if not _players[idx].playing:
			chosen = _players[idx]
			_next_player = (idx + 1) % _players.size()
			break
	if chosen == null:
		chosen = _players[_next_player]
		_next_player = (_next_player + 1) % _players.size()
	chosen.stream = _sounds[sound]
	chosen.pitch_scale = clampf(pitch, 0.3, 3.0)
	chosen.volume_db = float(GameData.audio_cfg().get("sfx_volume_db", -2.0)) + volume_offset
	chosen.play()


func set_iron_loop(active: bool, heat_ratio: float = 0.0, intensity: float = 0.0) -> void:
	_iron_active = active
	if _iron == null:
		return
	if active:
		if not _iron.playing:
			_iron.play()
		_iron.pitch_scale = 0.88 + clampf(heat_ratio, 0.0, 1.0) * 0.35
		_iron.volume_db = float(GameData.audio_cfg().get("iron_loop_volume_db", -15.0)) + clampf(intensity, 0.0, 1.0) * 5.0
	elif _iron.playing:
		_iron.stop()


# ---------------------------------------------------------------------------
# Erzeugung
# ---------------------------------------------------------------------------

func _new_buffer(duration: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(maxf(0.01, duration) * RATE))
	buf.fill(0.0)
	return buf


func _add_tone(buf: PackedFloat32Array, start: float, duration: float, f0: float, f1: float, amp: float, wave: String = "sine", attack: float = 0.008, release: float = 0.06) -> void:
	var n := int(duration * RATE)
	if n <= 0:
		return
	var s := int(start * RATE)
	var end_f := f1 if f1 > 0.0 else f0
	for i in n:
		var idx := s + i
		if idx < 0 or idx >= buf.size():
			continue
		var t := float(i) / float(RATE)
		var u := float(i) / float(n)
		var f := lerpf(f0, end_f, u)
		var phase := TAU_F * (f0 * t + 0.5 * (end_f - f0) * t * t / duration)
		var v := 0.0
		if wave == "tri":
			v = (2.0 / PI) * asin(sin(phase))
		elif wave == "soft":
			v = 0.72 * sin(phase) + 0.28 * sin(phase * 2.0)
		elif wave == "noise":
			v = _rng.randf_range(-1.0, 1.0)
		elif wave == "square":
			v = 0.55 * signf(sin(phase))
		else:
			v = sin(phase)
		var env := clampf(minf(t / maxf(attack, 0.0005), (duration - t) / maxf(release, 0.0005)), 0.0, 1.0)
		buf[idx] += v * amp * env


func _seq(duration: float, notes: Array, noise_layers: Array = []) -> PackedFloat32Array:
	var buf := _new_buffer(duration)
	for note in notes:
		_add_tone(buf, float(note[0]), float(note[1]), float(note[2]), float(note[3]), float(note[4]), str(note[5]), float(note[6]), float(note[7]))
	for layer in noise_layers:
		_add_tone(buf, float(layer[0]), float(layer[1]), 1.0, 1.0, float(layer[2]), "noise", float(layer[3]), float(layer[4]))
	return buf


func _make_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _build_sounds() -> void:
	_sounds.clear()
	_sounds["click"] = _make_wav(_seq(0.09, [[0.0, 0.075, 640.0, 880.0, 0.2, "tri", 0.004, 0.05]]), false)
	_sounds["select"] = _make_wav(_seq(0.1, [[0.0, 0.09, 520.0, 760.0, 0.16, "sine", 0.004, 0.06]]), false)
	_sounds["pop"] = _make_wav(_seq(0.14, [[0.0, 0.13, 300.0, 760.0, 0.22, "sine", 0.004, 0.09]]), false)
	_sounds["coin"] = _make_wav(_seq(0.32, [
		[0.0, 0.09, 988.0, 988.0, 0.2, "tri", 0.004, 0.05],
		[0.075, 0.22, 1319.0, 1319.0, 0.2, "tri", 0.004, 0.16]
	]), false)
	_sounds["buy"] = _make_wav(_seq(0.75, [
		[0.0, 0.14, 523.25, 523.25, 0.18, "tri", 0.005, 0.08],
		[0.08, 0.14, 659.25, 659.25, 0.18, "tri", 0.005, 0.08],
		[0.16, 0.14, 783.99, 783.99, 0.18, "tri", 0.005, 0.08],
		[0.24, 0.42, 1046.5, 1046.5, 0.2, "tri", 0.005, 0.3],
		[0.24, 0.42, 523.25, 523.25, 0.08, "sine", 0.01, 0.3]
	]), false)
	_sounds["combo"] = _make_wav(_seq(0.48, [
		[0.0, 0.1, 659.25, 659.25, 0.16, "tri", 0.004, 0.06],
		[0.08, 0.1, 880.0, 880.0, 0.16, "tri", 0.004, 0.06],
		[0.16, 0.26, 1318.5, 1318.5, 0.18, "tri", 0.004, 0.18]
	]), false)
	_sounds["fanfare"] = _make_wav(_seq(1.65, [
		[0.0, 0.14, 523.25, 523.25, 0.18, "tri", 0.004, 0.08],
		[0.13, 0.14, 659.25, 659.25, 0.18, "tri", 0.004, 0.08],
		[0.26, 0.14, 783.99, 783.99, 0.18, "tri", 0.004, 0.08],
		[0.39, 0.2, 1046.5, 1046.5, 0.2, "tri", 0.004, 0.1],
		[0.6, 0.95, 1318.5, 1318.5, 0.2, "tri", 0.004, 0.75],
		[0.6, 0.95, 659.25, 659.25, 0.09, "sine", 0.01, 0.75],
		[0.6, 0.95, 783.99, 783.99, 0.09, "sine", 0.01, 0.75],
		[0.6, 0.95, 1046.5, 1046.5, 0.08, "sine", 0.01, 0.75]
	], [[0.6, 0.5, 0.025, 0.005, 0.4]]), false)
	_sounds["burn"] = _make_wav(_seq(0.45, [
		[0.0, 0.35, 150.0, 70.0, 0.25, "soft", 0.005, 0.25]
	], [[0.0, 0.4, 0.28, 0.005, 0.33]]), false)
	_sounds["hiss"] = _make_wav(_seq(0.55, [], [[0.0, 0.52, 0.16, 0.025, 0.42]]), false)
	_sounds["wind"] = _make_wav(_seq(0.85, [
		[0.0, 0.75, 620.0, 160.0, 0.08, "sine", 0.08, 0.4]
	], [[0.0, 0.82, 0.24, 0.1, 0.45]]), false)
	_sounds["cloud"] = _make_wav(_seq(0.85, [
		[0.0, 0.7, 310.0, 85.0, 0.28, "soft", 0.01, 0.35],
		[0.04, 0.45, 440.0, 120.0, 0.12, "tri", 0.01, 0.3]
	], [[0.0, 0.6, 0.12, 0.02, 0.4]]), false)
	_sounds["squeak"] = _make_wav(_seq(0.3, [
		[0.0, 0.12, 1150.0, 1700.0, 0.14, "sine", 0.006, 0.04],
		[0.12, 0.14, 1600.0, 1250.0, 0.12, "sine", 0.006, 0.07]
	]), false)
	_sounds["stamp"] = _make_wav(_seq(0.3, [
		[0.0, 0.26, 130.0, 58.0, 0.34, "sine", 0.003, 0.2],
		[0.0, 0.05, 900.0, 400.0, 0.12, "noise", 0.002, 0.04]
	]), false)
	_sounds["steam"] = _make_wav(_seq(0.7, [], [[0.0, 0.65, 0.18, 0.02, 0.4]]), false)
	_sounds["whoosh"] = _make_wav(_seq(0.5, [
		[0.0, 0.42, 180.0, 780.0, 0.12, "sine", 0.06, 0.2]
	], [[0.0, 0.46, 0.16, 0.05, 0.28]]), false)
	_sounds["deny"] = _make_wav(_seq(0.22, [
		[0.0, 0.1, 220.0, 190.0, 0.18, "square", 0.005, 0.04],
		[0.12, 0.1, 190.0, 160.0, 0.16, "square", 0.005, 0.05]
	]), false)
	_sounds["pause"] = _make_wav(_seq(0.28, [
		[0.0, 0.12, 520.0, 520.0, 0.16, "soft", 0.006, 0.08],
		[0.1, 0.16, 390.0, 390.0, 0.15, "soft", 0.006, 0.12]
	]), false)
	_sounds["resume"] = _make_wav(_seq(0.28, [
		[0.0, 0.12, 390.0, 390.0, 0.15, "soft", 0.006, 0.08],
		[0.1, 0.16, 523.25, 523.25, 0.16, "soft", 0.006, 0.12]
	]), false)
	_sounds["tip"] = _make_wav(_seq(0.34, [
		[0.0, 0.1, 880.0, 880.0, 0.14, "tri", 0.004, 0.06],
		[0.09, 0.2, 1174.66, 1174.66, 0.13, "tri", 0.004, 0.14]
	]), false)
	_sounds["iron_loop"] = _make_wav(_build_iron_loop(), true)
	_sounds["music"] = _make_wav(_build_music(), true)
	_sounds["ambience"] = _make_wav(_build_ambience(), true)


func _build_ambience() -> PackedFloat32Array:
	# Ruhige Weltraum-Kulisse: weicher Orgelton mit langsamem Schimmern, nahtlos als Schleife.
	var total := 8.0
	var buf := _new_buffer(total)
	var n := buf.size()
	for i in n:
		var t := float(i) / float(RATE)
		var swell := 0.65 + 0.35 * sin(TAU_F * 0.25 * t)
		var shimmer := 0.5 + 0.5 * sin(TAU_F * 0.125 * t + 1.3)
		var low := 0.11 * sin(TAU_F * 64.0 * t) + 0.06 * sin(TAU_F * 96.0 * t) + 0.04 * sin(TAU_F * 128.0 * t)
		var high := 0.016 * sin(TAU_F * 512.0 * t) * shimmer + 0.012 * sin(TAU_F * 768.0 * t + 0.7) * (1.0 - shimmer)
		buf[i] = (low + high) * swell
	return buf


func _build_iron_loop() -> PackedFloat32Array:
	var buf := _new_buffer(1.0)
	var n := buf.size()
	for i in n:
		var t := float(i) / float(RATE)
		var pulse := 0.82 + 0.18 * sin(TAU_F * 2.0 * t)
		var v := 0.16 * sin(TAU_F * 65.0 * t) + 0.07 * sin(TAU_F * 130.0 * t) + 0.03 * sin(TAU_F * 195.0 * t)
		buf[i] = v * pulse
	return buf


func _build_music() -> PackedFloat32Array:
	var beat := 0.5625
	var total := beat * 16.0
	var buf := _new_buffer(total)
	var chord_roots := [130.81, 110.0, 87.31, 98.0]  # C3, A2, F2, G2
	var chords := [
		[261.63, 329.63, 392.0],   # C
		[220.0, 261.63, 329.63],   # Am
		[174.61, 220.0, 261.63],   # F
		[196.0, 246.94, 293.66]    # G
	]
	for c in 4:
		var start := float(c) * beat * 4.0
		var chord: Array = chords[c]
		# Warme Fläche
		for f in chord:
			_add_tone(buf, start, beat * 4.0, float(f), 0.0, 0.032, "sine", 0.12, 0.18)
		# Bass
		_add_tone(buf, start, beat * 2.0, float(chord_roots[c]), 0.0, 0.065, "soft", 0.02, 0.15)
		_add_tone(buf, start + beat * 2.0, beat * 2.0, float(chord_roots[c]), 0.0, 0.05, "soft", 0.02, 0.2)
		# Arpeggio in Achteln
		var pattern := [0, 1, 2, 1, 0, 2, 1, 2]
		for step in 8:
			var note_freq: float = float(chord[pattern[step]]) * 2.0
			var note_start := start + float(step) * beat * 0.5
			_add_tone(buf, note_start, beat * 0.46, note_freq, 0.0, 0.042, "tri", 0.01, 0.18)
		# Ganz leiser Shaker auf den Achteln
		for step in 8:
			if step % 2 == 1:
				_add_tone(buf, start + float(step) * beat * 0.5, 0.045, 1.0, 1.0, 0.014, "noise", 0.003, 0.035)
	# Sanfter Abschluss-Ton, damit die Schleife weich wirkt
	_add_tone(buf, total - beat * 1.0, beat * 0.95, 523.25, 0.0, 0.025, "sine", 0.05, 0.3)
	return buf
