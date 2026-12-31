extends Node
## Einstellungen mit eigener Datei user://settings.cfg. Änderungen wirken sofort.

signal changed

const SETTINGS_PATH := "user://settings.cfg"

var master_volume: float = 0.85
var music_volume: float = 0.65
var sfx_volume: float = 0.85
var mouse_sensitivity: float = 1.0
var fullscreen: bool = false
var streamer_mode: bool = false
var screen_shake: bool = true
var show_tips: bool = true
var large_text: bool = false

var _loaded := false


func _ready() -> void:
	_ensure_buses()
	load_settings()
	apply_all()


func _ensure_buses() -> void:
	for bus_name in ["Musik", "Effekte"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		_loaded = true
		return
	master_volume = clampf(float(cfg.get_value("audio", "master", master_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
	mouse_sensitivity = clampf(float(cfg.get_value("controls", "mouse_sensitivity", mouse_sensitivity)), 0.4, 2.2)
	fullscreen = bool(cfg.get_value("video", "fullscreen", fullscreen))
	streamer_mode = bool(cfg.get_value("video", "streamer_mode", streamer_mode))
	screen_shake = bool(cfg.get_value("video", "screen_shake", screen_shake))
	show_tips = bool(cfg.get_value("gameplay", "show_tips", show_tips))
	large_text = bool(cfg.get_value("accessibility", "large_text", large_text))
	_loaded = true


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("video", "fullscreen", fullscreen)
	cfg.set_value("video", "streamer_mode", streamer_mode)
	cfg.set_value("video", "screen_shake", screen_shake)
	cfg.set_value("gameplay", "show_tips", show_tips)
	cfg.set_value("accessibility", "large_text", large_text)
	cfg.save(SETTINGS_PATH)


func apply_all() -> void:
	_apply_audio()
	_apply_window()
	changed.emit()


func _apply_audio() -> void:
	_apply_bus("Master", master_volume)
	_apply_bus("Musik", music_volume)
	_apply_bus("Effekte", sfx_volume)


func _apply_bus(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_mute(idx, value <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(value, 0.001, 1.0)))


func _apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.window_get_mode()
	if fullscreen and mode != DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fullscreen and mode == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _notify_and_save() -> void:
	_apply_audio()
	save_settings()
	changed.emit()


func set_master_volume(value: float) -> void:
	master_volume = clampf(value, 0.0, 1.0)
	_notify_and_save()


func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	_notify_and_save()


func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_notify_and_save()


func set_mouse_sensitivity(value: float) -> void:
	mouse_sensitivity = clampf(value, 0.4, 2.2)
	save_settings()
	changed.emit()


func set_fullscreen(value: bool) -> void:
	fullscreen = value
	_apply_window()
	save_settings()
	changed.emit()


func set_streamer_mode(value: bool) -> void:
	streamer_mode = value
	save_settings()
	changed.emit()


func set_screen_shake(value: bool) -> void:
	screen_shake = value
	save_settings()
	changed.emit()


func set_show_tips(value: bool) -> void:
	show_tips = value
	save_settings()
	changed.emit()


func set_large_text(value: bool) -> void:
	large_text = value
	save_settings()
	changed.emit()


func reset_defaults() -> void:
	master_volume = 0.85
	music_volume = 0.65
	sfx_volume = 0.85
	mouse_sensitivity = 1.0
	fullscreen = false
	streamer_mode = false
	screen_shake = true
	show_tips = true
	large_text = false
	apply_all()
	save_settings()
