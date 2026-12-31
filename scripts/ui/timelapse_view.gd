class_name TimelapseView
extends VBoxContainer
## Zeigt Vorher/Nachher-Bilder und spielt den Zeitraffer aus echten Zwischenbildern ab.

var _before_rect: TextureRect
var _after_rect: TextureRect
var _play_button: Button
var _note_label: Label
var _frames: Array = []
var _is_fallback := true
var _playing := false
var _play_index := 0
var _play_timer := 0.0
var _step_seconds := 0.22


func _init() -> void:
	add_theme_constant_override("separation", 6)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var captions := UiKit.make_hbox(8)
	captions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(captions)
	var cap_a := UiKit.make_label("VORHER", 13, UiKit.INK_SOFT, "body")
	cap_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	captions.add_child(cap_a)
	var cap_b := UiKit.make_label("NACHHER", 13, UiKit.INK_SOFT, "body")
	cap_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	captions.add_child(cap_b)
	var images := UiKit.make_hbox(8)
	images.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(images)
	_before_rect = _make_frame_rect()
	images.add_child(_before_rect)
	_after_rect = _make_frame_rect()
	images.add_child(_after_rect)
	var foot := UiKit.make_hbox(8)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	_play_button = UiKit.make_button("ZEITRAFFER", "secondary", Vector2(132, 34), 14)
	_play_button.pressed.connect(play)
	foot.add_child(_play_button)
	_note_label = UiKit.make_label("", 12, UiKit.INK_SOFT, "body")
	_note_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_label.clip_text = true
	_note_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_note_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(_note_label)
	set_process(false)


func _make_frame_rect() -> TextureRect:
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2(190, 108)
	rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.03, 0.05, 0.14, 1.0), 12, Color(0.07, 0.1, 0.22, 0.2), 1, 0, 0, 0, 0))
	return rect


func setup(frames_data: Dictionary) -> void:
	_frames = []
	var incoming: Variant = frames_data.get("frames", [])
	if incoming is Array:
		for f in incoming:
			if f is Texture2D:
				_frames.append(f)
	_is_fallback = bool(frames_data.get("is_fallback", _frames.size() < 2))
	_step_seconds = maxf(0.04, float(GameData.timelapse_cfg().get("step_seconds", 0.22)))
	stop()
	_show_before_after()
	if _is_fallback:
		_note_label.text = "Vorschau: keine echte Aufnahme verfügbar."
		_play_button.disabled = _frames.size() < 2
	else:
		_note_label.text = "%d echte Aufnahmen aus der 3D-Welt." % _frames.size()
		_play_button.disabled = _frames.size() < 2


func _show_before_after() -> void:
	if _frames.is_empty():
		_before_rect.texture = null
		_after_rect.texture = null
		return
	_before_rect.texture = _frames[0]
	_after_rect.texture = _frames[_frames.size() - 1]


func play() -> void:
	if _frames.size() < 2:
		return
	_playing = true
	_play_index = 0
	_play_timer = 0.0
	_before_rect.texture = _frames[0]
	_after_rect.texture = _frames[1]
	set_process(true)


func stop() -> void:
	_playing = false
	_play_index = 0
	_play_timer = 0.0
	set_process(false)
	_show_before_after()


func _process(delta: float) -> void:
	if not _playing:
		return
	_play_timer += delta
	if _play_timer < _step_seconds:
		return
	_play_timer = 0.0
	_play_index += 1
	if _play_index >= _frames.size() - 1:
		_playing = false
		set_process(false)
		_after_rect.texture = _frames[_frames.size() - 1]
		return
	_after_rect.texture = _frames[_play_index]


func is_playing() -> bool:
	return _playing


func is_fallback() -> bool:
	return _is_fallback


func frame_count() -> int:
	return _frames.size()


func get_displayed_texture() -> Texture2D:
	return _after_rect.texture
