extends Node
## Hauptablauf: Menü, Planet starten, HUD, Pause, Einstellungen, Ergebnis.
## Etappe 1: ein Planet, ein Eisen. Weitere Menüs und die Show folgen in den nächsten Etappen.

@onready var stage_container: SubViewportContainer = $Stage
@onready var world_viewport: SubViewport = $Stage/WorldViewport
@onready var world = $Stage/WorldViewport/World
@onready var ui_layer: CanvasLayer = $UI

var app_state := "menu"
var active_modal := ""
var _settings_return_to_pause := false
var _help_from_pause := false
var _workshop_from_pause := false
var _reset_armed := false
var _tip_index := 0

var ui_root: Control
var hud
var menu_root: Control
var overlay_root: Control
var _backdrop: Control
var _last_summary: Dictionary = {}
var _last_frames_data: Dictionary = {}
var _certificate_card: Control
var _certificate_status: Label
var _last_export_result: Dictionary = {}
var _pause_tip_label: Label
var _help_panel: PanelContainer
var _reset_button: Button


func _ready() -> void:
	world.setup_viewport(world_viewport)
	world_viewport.msaa_3d = Viewport.MSAA_2X
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.connect("moment", Callable(self, "_on_world_moment"))
	world.connect("level_completed", Callable(self, "_on_level_completed"))
	world.connect("finish_started", Callable(self, "_on_finish_started"))
	Settings.connect("changed", Callable(self, "_on_settings_changed"))

	_build_ui_skeleton()
	AudioManager.play_music()
	show_main_menu()


func _build_ui_skeleton() -> void:
	ui_root = Control.new()
	ui_root.name = "UIRoot"
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(ui_root)
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	hud = preload("res://scripts/ui/hud.gd").new()
	hud.name = "HUD"
	ui_root.add_child(hud)
	hud.build()
	hud.visible = false
	hud.pause_requested.connect(_on_pause_pressed)

	menu_root = Control.new()
	menu_root.name = "Menü"
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(menu_root)
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	overlay_root = Control.new()
	overlay_root.name = "Overlays"
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(overlay_root)
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if stage_container == null or world_viewport == null:
		return
	var csize := stage_container.size
	if csize.x > 1.0 and csize.y > 1.0:
		var local := stage_container.get_local_mouse_position()
		var scaled := Vector2(local.x / csize.x * world_viewport.size.x, local.y / csize.y * world_viewport.size.y)
		world.set_pointer(scaled)
	var interactive := app_state == "playing" and active_modal == ""
	world.set_interactive(interactive)
	if app_state == "playing":
		hud.update_snapshot(world.get_hud_snapshot())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			if key_event.keycode == KEY_ESCAPE:
				_on_escape()
				get_viewport().set_input_as_handled()
				return
			if key_event.keycode == KEY_F1 and app_state == "playing" and (active_modal == "" or active_modal == "pause"):
				open_help()
				get_viewport().set_input_as_handled()
				return
			if key_event.keycode == KEY_TAB and app_state == "playing" and active_modal == "":
				_toggle_streamer()
				get_viewport().set_input_as_handled()
				return
			if key_event.keycode == KEY_SPACE and app_state == "playing" and active_modal == "":
				world.call("request_wind")
			if key_event.keycode == KEY_B and app_state == "playing" and active_modal == "":
				open_workshop()
				get_viewport().set_input_as_handled()
				return
	if app_state == "playing" and active_modal == "":
		world.forward_input(event)


func _on_escape() -> void:
	if active_modal == "settings":
		close_modal()
	elif active_modal == "help":
		close_modal()
	elif active_modal == "planets":
		close_modal()
	elif active_modal == "workshop":
		close_modal()
	elif active_modal == "pause":
		_resume_from_pause()
	elif active_modal == "" and app_state == "playing":
		open_pause()
	elif active_modal == "" and app_state == "menu":
		pass


func _toggle_streamer() -> void:
	Settings.set_streamer_mode(not Settings.streamer_mode)
	AudioManager.play_sfx("select")


func _on_settings_changed() -> void:
	_apply_text_scale()
	if app_state == "playing":
		hud.update_snapshot(world.get_hud_snapshot())


func _apply_text_scale() -> void:
	if ui_root != null:
		UiKit.apply_text_scale(ui_root, Settings.large_text)


func _sync_world_state() -> void:
	var modal_blocks := active_modal != ""
	world.set_interactive(app_state == "playing" and not modal_blocks)
	var should_pause := false
	if app_state == "playing":
		should_pause = active_modal == "pause" or active_modal == "help" or (active_modal == "settings" and _settings_return_to_pause) or (active_modal == "workshop" and _workshop_from_pause)
	world.set_paused(should_pause)
	AudioManager.set_duck(app_state == "playing" and should_pause)


# ---------------------------------------------------------------------------
# Hauptmenü
# ---------------------------------------------------------------------------

func show_main_menu() -> void:
	app_state = "menu"
	active_modal = ""
	_settings_return_to_pause = false
	_help_from_pause = false
	_workshop_from_pause = false
	_reset_armed = false
	_clear_overlay()
	hud.visible = false
	menu_root.visible = true
	world.show_attract(SaveManager.get_last_planet())
	_sync_world_state()
	_build_menu()
	_apply_text_scale()
	AudioManager.play_music()


func _build_menu() -> void:
	UiKit.clear_children(menu_root)

	var grad := Gradient.new()
	grad.set_color(0, Color(0.022, 0.036, 0.095, 0.95))
	grad.set_color(1, Color(0.022, 0.036, 0.095, 0.0))
	grad.add_point(0.5, Color(0.022, 0.036, 0.095, 0.84))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 256
	gtex.height = 8
	gtex.fill_from = Vector2(0, 0.5)
	gtex.fill_to = Vector2(1, 0.5)
	var scrim := TextureRect.new()
	scrim.texture = gtex
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.anchor_right = 0.72
	scrim.anchor_bottom = 1.0
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(scrim)

	var bottom_tint := ColorRect.new()
	bottom_tint.color = Color(0.02, 0.035, 0.09, 0.42)
	bottom_tint.anchor_left = 0.0
	bottom_tint.anchor_right = 1.0
	bottom_tint.anchor_top = 0.78
	bottom_tint.anchor_bottom = 1.0
	bottom_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(bottom_tint)

	var margin := UiKit.make_margin(56, 32, 40, 22)
	menu_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size = Vector2(580, 0)
	margin.add_child(col)

	var meta := GameData.meta()
	col.add_child(UiKit.make_chip("3D-BÜGEL-ABENTEUER  ·  MAUS + TASTATUR", Color(0.12, 0.18, 0.4, 0.92), UiKit.CREAM, 14))

	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", -18)
	col.add_child(title_box)
	var title_a := UiKit.make_title("BÜGEL", 84, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 15, UiKit.INK)
	title_box.add_child(title_a)
	var title_b := UiKit.make_title("DIE WELT", 84, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 15, UiKit.INK)
	title_b.rotation_degrees = -1.5
	title_box.add_child(title_b)

	var subtitle := UiKit.make_label(str(meta.get("subtitle", "Ein Planet. Viele Falten. Zu wenig Geduld.")), 21, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, false, 6, UiKit.INK)
	col.add_child(subtitle)

	var chips := UiKit.make_hbox(8)
	col.add_child(chips)
	chips.add_child(UiKit.make_chip("ECHTES 3D", Color(0.13, 0.36, 0.32, 0.92), UiKit.CREAM, 14))
	chips.add_child(UiKit.make_chip("FÜR STREAMER", Color(0.34, 0.2, 0.42, 0.92), UiKit.CREAM, 14))
	chips.add_child(UiKit.make_chip("DEUTSCH", Color(0.42, 0.25, 0.1, 0.92), UiKit.CREAM, 14))

	col.add_child(UiKit.make_spacer(0, 8))

	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	buttons.custom_minimum_size = Vector2(372, 0)
	buttons.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(buttons)

	var start_text := "WEITERBÜGELN" if SaveManager.has_progress() else "PLANET BÜGELN"
	var start_btn := UiKit.make_button(start_text, "primary", Vector2(372, 58), 26)
	start_btn.pressed.connect(func() -> void: start_planet(SaveManager.get_last_planet()))
	buttons.add_child(start_btn)

	var planets_btn := UiKit.make_button("PLANET WÄHLEN", "sky", Vector2(372, 48), 20)
	planets_btn.pressed.connect(open_planets)
	buttons.add_child(planets_btn)

	var workshop_btn := UiKit.make_button("WERKSTATT  ·  %s KNÖPFE" % UiKit.format_number(SaveManager.get_buttons()), "yellow", Vector2(372, 48), 20)
	workshop_btn.pressed.connect(func() -> void: open_workshop())
	buttons.add_child(workshop_btn)

	var settings_btn := UiKit.make_button("EINSTELLUNGEN", "secondary", Vector2(372, 44), 19)
	settings_btn.pressed.connect(func() -> void: open_settings(false))
	buttons.add_child(settings_btn)

	var help_btn := UiKit.make_button("SO GEHT'S", "secondary", Vector2(372, 44), 19)
	help_btn.pressed.connect(open_help)
	buttons.add_child(help_btn)

	var quit_btn := UiKit.make_button("BEENDEN", "ghost", Vector2(372, 38), 17)
	quit_btn.pressed.connect(func() -> void: get_tree().quit())
	buttons.add_child(quit_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(spacer)

	var footer := UiKit.make_label("v%s  ·  Etappe %d  ·  %s" % [str(meta.get("version", "0.1.0")), int(meta.get("etappe", 1)), str(meta.get("stage_name", ""))], 14, UiKit.MUTED, "body")
	col.add_child(footer)

	start_btn.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# Planet starten & laufendes Spiel
# ---------------------------------------------------------------------------

func start_planet(planet_id: String) -> void:
	if GameData.get_planet(planet_id).is_empty():
		return
	if not SaveManager.is_unlocked(planet_id):
		AudioManager.play_sfx("deny")
		return
	var def := GameData.get_planet(planet_id)
	_clear_overlay()
	active_modal = ""
	_settings_return_to_pause = false
	_help_from_pause = false
	_workshop_from_pause = false
	_reset_armed = false
	menu_root.visible = false
	hud.reset_for_level()
	hud.visible = true
	app_state = "playing"
	world.start_level(def)
	get_viewport().gui_release_focus()
	_sync_world_state()
	_apply_text_scale()
	hud.update_snapshot(world.get_hud_snapshot())
	hud.show_moment(GameData.moment("tutorial_start", "Los geht's! Halte die linke Maustaste und bügle die Falten platt."), "tutorial_start")


func _on_pause_pressed() -> void:
	if app_state == "playing" and active_modal == "":
		open_pause()


func _on_world_moment(text: String, kind: String) -> void:
	hud.show_moment(text, kind)


func _on_finish_started() -> void:
	hud.show_finish_banner("Der Planet glänzt!")


func _on_level_completed(summary: Dictionary) -> void:
	_last_summary = summary
	var planet_id := str(summary.get("planet_id", ""))
	var def := GameData.get_planet(planet_id)
	var first_clear := not SaveManager.is_completed(planet_id)
	var payout := GameRules.calculate_payout(def, summary, GameData.rewards_cfg(), first_clear)
	var save_result := SaveManager.complete_planet(planet_id, summary, payout)
	summary["payout"] = payout
	summary["save_result"] = save_result
	summary["first_clear"] = first_clear
	summary["stars"] = int(payout.get("stars", 1))
	_last_summary = summary
	app_state = "result"
	active_modal = "result"
	_sync_world_state()
	_show_result_overlay(summary)


# ---------------------------------------------------------------------------
# Overlay-Gerüst
# ---------------------------------------------------------------------------

func _clear_overlay() -> void:
	if _backdrop != null and is_instance_valid(_backdrop):
		_backdrop.queue_free()
	_backdrop = null
	if overlay_root != null:
		UiKit.clear_children(overlay_root)
	_certificate_card = null
	_certificate_status = null
	_pause_tip_label = null
	_help_panel = null
	_reset_button = null


func _begin_overlay(alpha: float = 0.78) -> CenterContainer:
	_clear_overlay()
	_backdrop = UiKit.make_backdrop(alpha)
	overlay_root.add_child(_backdrop)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return center


func close_modal() -> void:
	if active_modal == "result":
		return
	var was_modal := active_modal
	active_modal = ""
	_clear_overlay()
	if was_modal == "settings" and _settings_return_to_pause:
		_settings_return_to_pause = false
		open_pause()
		return
	if was_modal == "help" and _help_from_pause:
		_help_from_pause = false
		open_pause()
		return
	if was_modal == "workshop" and _workshop_from_pause:
		_workshop_from_pause = false
		open_pause()
		return
	_sync_world_state()
	if was_modal == "workshop" and app_state == "result" and not _last_summary.is_empty():
		active_modal = "result"
		_show_result_overlay(_last_summary)
		return
	if app_state == "menu":
		get_viewport().gui_release_focus()


# ---------------------------------------------------------------------------
# Planetenauswahl & Werkstatt
# ---------------------------------------------------------------------------

func open_planets() -> void:
	if app_state != "menu" and not (app_state == "playing" and active_modal != ""):
		return
	active_modal = "planets"
	_sync_world_state()
	var center := _begin_overlay(0.84)
	MenuScreens.build_planet_select(center, self)
	_apply_text_scale()


func open_workshop(selected_tier: int = -1) -> void:
	if app_state != "menu" and app_state != "playing" and app_state != "result":
		return
	if active_modal == "pause":
		_workshop_from_pause = true
	elif active_modal != "workshop":
		_workshop_from_pause = false
	active_modal = "workshop"
	_sync_world_state()
	var center := _begin_overlay(0.84)
	MenuScreens.build_workshop(center, self, selected_tier)
	_apply_text_scale()


func buy_workshop_tier(tier: int) -> bool:
	if not SaveManager.buy_upgrade(tier):
		AudioManager.play_sfx("deny")
		return false
	AudioManager.play_sfx("buy")
	if world != null:
		world.call("apply_upgrade")
	if app_state == "playing":
		hud.update_snapshot(world.get_hud_snapshot())
	open_workshop(tier)
	return true


func open_pause() -> void:
	if app_state != "playing":
		return
	active_modal = "pause"
	_reset_armed = false
	_sync_world_state()
	AudioManager.play_sfx("pause")
	var center := _begin_overlay(0.72)
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(580, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(9)
	panel.add_child(v)
	v.add_child(UiKit.make_label("PAUSE", 14, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.make_title("PAUSE", 62, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 9))
	var planet_name := str(GameData.get_planet(world.planet_id).get("name", ""))
	v.add_child(UiKit.make_label("„%s“ wartet. Die Falten bleiben, wo sie sind." % planet_name, 17, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_CENTER, true))

	var tips: Array = GameData.loading_tips()
	var tip_text := ""
	if not tips.is_empty():
		tip_text = str(tips[_tip_index % tips.size()])
		_tip_index += 1
	var tip_panel := PanelContainer.new()
	tip_panel.name = "PauseTipp"
	tip_panel.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.06, 0.1, 0.24, 0.92), 14, Color(0.55, 0.67, 0.98, 0.3), 1, 14, 8, 0, 0))
	v.add_child(tip_panel)
	var tip_col := UiKit.make_vbox(2)
	tip_panel.add_child(tip_col)
	tip_col.add_child(UiKit.make_label("TIPP", 12, UiKit.SKY, "body"))
	_pause_tip_label = UiKit.make_label(tip_text, 14, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	tip_panel.set_meta("pause_tip_label", _pause_tip_label)
	tip_col.add_child(_pause_tip_label)

	var resume_btn := UiKit.make_button("WEITERBÜGELN", "primary", Vector2(480, 50), 22)
	resume_btn.pressed.connect(_resume_from_pause)
	v.add_child(resume_btn)
	var workshop_btn := UiKit.make_button("WERKSTATT  ·  %s KNÖPFE" % UiKit.format_number(SaveManager.get_buttons()), "yellow", Vector2(480, 44), 18)
	workshop_btn.pressed.connect(func() -> void: open_workshop())
	v.add_child(workshop_btn)
	var help_btn := UiKit.make_button("HILFE & STEUERUNG", "secondary", Vector2(480, 44), 18)
	help_btn.pressed.connect(open_help)
	v.add_child(help_btn)
	var settings_btn := UiKit.make_button("EINSTELLUNGEN", "secondary", Vector2(480, 44), 18)
	settings_btn.pressed.connect(func() -> void: open_settings(true))
	v.add_child(settings_btn)
	var restart_btn := UiKit.make_button("NOCHMAL VON VORN", "secondary", Vector2(480, 44), 18)
	restart_btn.pressed.connect(func() -> void: start_planet(str(world.planet_id)))
	v.add_child(restart_btn)
	var menu_btn := UiKit.make_button("ZUM HAUPTMENÜ", "ghost", Vector2(480, 38), 16)
	menu_btn.pressed.connect(show_main_menu)
	v.add_child(menu_btn)
	_apply_text_scale()
	resume_btn.call_deferred("grab_focus")


func _resume_from_pause() -> void:
	_clear_overlay()
	active_modal = ""
	_settings_return_to_pause = false
	_help_from_pause = false
	_workshop_from_pause = false
	_reset_armed = false
	_sync_world_state()
	AudioManager.play_sfx("resume")
	get_viewport().gui_release_focus()


# ---------------------------------------------------------------------------
# Einstellungen
# ---------------------------------------------------------------------------

func _section_label(text: String) -> Label:
	return UiKit.make_label(text, 14, UiKit.SKY, "body")


func _add_slider_row(parent: VBoxContainer, title: String, hint: String, minv: float, maxv: float, stepv: float, value: float, formatter: Callable, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var labels := VBoxContainer.new()
	labels.add_theme_constant_override("separation", 0)
	labels.custom_minimum_size = Vector2(250, 0)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(labels)
	labels.add_child(UiKit.make_label(title, 17, UiKit.CREAM, "body"))
	if hint != "":
		labels.add_child(UiKit.make_label(hint, 13, UiKit.MUTED, "body"))
	var slider := UiKit.make_slider(minv, maxv, stepv, value)
	slider.custom_minimum_size = Vector2(240, 32)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var value_label := UiKit.make_label(str(formatter.call(value)), 18, UiKit.YELLOW, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	value_label.custom_minimum_size = Vector2(74, 0)
	row.add_child(value_label)
	slider.value_changed.connect(func(v: float) -> void:
		on_change.call(v)
		value_label.text = str(formatter.call(v))
	)


func _style_toggle_button(btn: Button, on: bool) -> void:
	var bg := Color(0.1, 0.3, 0.25, 0.95) if on else Color(0.13, 0.2, 0.42, 0.94)
	var hover := Color(0.14, 0.38, 0.31, 0.98) if on else Color(0.18, 0.27, 0.54, 0.98)
	var pressed_bg := Color(0.07, 0.22, 0.18, 0.98) if on else Color(0.09, 0.14, 0.32, 0.98)
	var border := Color(0.24, 0.86, 0.59, 0.75) if on else Color(1, 1, 1, 0.14)
	var fg := UiKit.MINT if on else UiKit.MUTED
	btn.add_theme_stylebox_override("normal", UiKit.style_box(bg, 14, border, 2, 14, 8, 4, 2))
	btn.add_theme_stylebox_override("hover", UiKit.style_box(hover, 14, border, 2, 14, 8, 2, 1))
	btn.add_theme_stylebox_override("pressed", UiKit.style_box(pressed_bg, 14, border, 2, 14, 8, 0, 0))
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_color_override("font_focus_color", fg)


func _refresh_toggle_button(btn: Button, on: bool) -> void:
	btn.text = "AN" if on else "AUS"
	_style_toggle_button(btn, on)


func _make_toggle_cell(title: String, getter: Callable, setter: Callable) -> HBoxContainer:
	var cell := HBoxContainer.new()
	cell.add_theme_constant_override("separation", 10)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lab := UiKit.make_label(title, 16, UiKit.CREAM, "body")
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(lab)
	var btn := UiKit.make_button("AUS", "secondary", Vector2(86, 40), 16)
	_refresh_toggle_button(btn, bool(getter.call()))
	btn.pressed.connect(func() -> void:
		setter.call(not bool(getter.call()))
		_refresh_toggle_button(btn, bool(getter.call()))
	)
	cell.add_child(btn)
	return cell


func open_settings(return_to_pause: bool = false) -> void:
	if app_state == "menu" or app_state == "playing":
		_settings_return_to_pause = return_to_pause and app_state == "playing"
		active_modal = "settings"
		_reset_armed = false
		_reset_button = null
		_sync_world_state()
	else:
		return
	var center := _begin_overlay(0.8)
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(8)
	panel.add_child(v)

	var head := UiKit.make_hbox(10)
	v.add_child(head)
	var titles := UiKit.make_vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UiKit.make_title("EINSTELLUNGEN", 46, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 7))
	titles.add_child(UiKit.make_label("Alles wird sofort gespeichert.", 15, UiKit.MUTED, "body"))
	var close_x := UiKit.make_button("X", "ghost", Vector2(46, 46), 20)
	close_x.pressed.connect(close_modal)
	head.add_child(close_x)

	v.add_child(_section_label("TON"))
	_add_slider_row(v, "Gesamtlautstärke", "Alle Geräusche zusammen", 0.0, 1.0, 0.05, Settings.master_volume,
		func(val: float) -> String: return "%d %%" % int(round(val * 100.0)),
		func(val: float) -> void: Settings.set_master_volume(val))
	_add_slider_row(v, "Musik", "Die kleine Weltraum-Schleife", 0.0, 1.0, 0.05, Settings.music_volume,
		func(val: float) -> String: return "%d %%" % int(round(val * 100.0)),
		func(val: float) -> void: Settings.set_music_volume(val))
	_add_slider_row(v, "Effekte", "Bügeln, Dampf, Fanfare", 0.0, 1.0, 0.05, Settings.sfx_volume,
		func(val: float) -> String: return "%d %%" % int(round(val * 100.0)),
		func(val: float) -> void: Settings.set_sfx_volume(val))

	v.add_child(_section_label("STEUERUNG"))
	_add_slider_row(v, "Maus-Empfindlichkeit", "Für Kamera ziehen und Zoomen", 0.4, 2.2, 0.1, Settings.mouse_sensitivity,
		func(val: float) -> String: return "%.1f×" % val,
		func(val: float) -> void: Settings.set_mouse_sensitivity(val))

	v.add_child(_section_label("BILD & SPIEL"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	grid.add_child(_make_toggle_cell("Vollbild", func() -> bool: return Settings.fullscreen, func(val: bool) -> void: Settings.set_fullscreen(val)))
	grid.add_child(_make_toggle_cell("Streamer-Ansicht", func() -> bool: return Settings.streamer_mode, func(val: bool) -> void: Settings.set_streamer_mode(val)))
	grid.add_child(_make_toggle_cell("Bildschirm-Wackeln", func() -> bool: return Settings.screen_shake, func(val: bool) -> void: Settings.set_screen_shake(val)))
	grid.add_child(_make_toggle_cell("Einsteiger-Tipps", func() -> bool: return Settings.show_tips, func(val: bool) -> void: Settings.set_show_tips(val)))
	grid.add_child(_make_toggle_cell("Große Schrift", func() -> bool: return Settings.large_text, func(val: bool) -> void: Settings.set_large_text(val)))

	v.add_child(_section_label("SPIELSTAND"))
	var reset_row := UiKit.make_hbox(10)
	v.add_child(reset_row)
	var reset_hint := UiKit.make_label("Löscht Knöpfe, Upgrades, Planeten-Freischaltungen und Rekorde. Die Einstellungen bleiben.", 13, UiKit.MUTED, "body")
	reset_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_row.add_child(reset_hint)
	_reset_button = UiKit.make_button("SPIELSTAND ZURÜCKSETZEN", "ghost", Vector2(300, 42), 15)
	_reset_button.pressed.connect(press_reset_progress)
	reset_row.add_child(_reset_button)

	v.add_child(UiKit.make_spacer(0, 2))
	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var defaults_btn := UiKit.make_button("EINSTELLUNGEN ZURÜCKSETZEN", "ghost", Vector2(270, 48), 16)
	defaults_btn.pressed.connect(func() -> void:
		Settings.reset_defaults()
		open_settings(_settings_return_to_pause)
	)
	foot.add_child(defaults_btn)
	var done_btn := UiKit.make_button("FERTIG", "primary", Vector2(200, 50), 22)
	done_btn.pressed.connect(close_modal)
	foot.add_child(done_btn)
	_apply_text_scale()
	done_btn.call_deferred("grab_focus")


func _style_reset_armed(btn: Button, armed: bool) -> void:
	if not armed:
		btn.add_theme_stylebox_override("normal", UiKit.style_box(Color(1, 1, 1, 0.04), 14, Color(1, 1, 1, 0.12), 1, 14, 8, 0, 0))
		btn.add_theme_stylebox_override("hover", UiKit.style_box(Color(1, 1, 1, 0.12), 14, Color(1, 1, 1, 0.12), 1, 14, 8, 0, 0))
		btn.add_theme_stylebox_override("pressed", UiKit.style_box(Color(1, 1, 1, 0.02), 14, Color(1, 1, 1, 0.12), 1, 14, 8, 0, 0))
		btn.add_theme_color_override("font_color", UiKit.CREAM)
		btn.add_theme_color_override("font_hover_color", UiKit.CREAM)
		btn.add_theme_color_override("font_pressed_color", UiKit.CREAM)
		btn.add_theme_color_override("font_focus_color", UiKit.CREAM)
	else:
		btn.add_theme_stylebox_override("normal", UiKit.style_box(Color(0.5, 0.12, 0.16, 0.96), 14, Color(1, 0.6, 0.62, 0.8), 2, 14, 8, 0, 0))
		btn.add_theme_stylebox_override("hover", UiKit.style_box(Color(0.62, 0.16, 0.2, 0.98), 14, Color(1, 0.66, 0.68, 0.9), 2, 14, 8, 0, 0))
		btn.add_theme_stylebox_override("pressed", UiKit.style_box(Color(0.4, 0.08, 0.1, 0.98), 14, Color(1, 0.6, 0.62, 0.8), 2, 14, 8, 0, 0))
		btn.add_theme_color_override("font_color", UiKit.CREAM)
		btn.add_theme_color_override("font_hover_color", UiKit.CREAM)
		btn.add_theme_color_override("font_pressed_color", UiKit.CREAM)
		btn.add_theme_color_override("font_focus_color", UiKit.CREAM)


func press_reset_progress() -> void:
	if active_modal != "settings":
		return
	if not _reset_armed:
		_reset_armed = true
		if _reset_button != null and is_instance_valid(_reset_button):
			_reset_button.text = "WIRKLICH? ALLES GEHT VERLOREN"
			_style_reset_armed(_reset_button, true)
		AudioManager.play_sfx("deny")
		return
	_reset_armed = false
	SaveManager.reset_progress()
	_last_summary = {}
	_last_frames_data = {}
	_last_export_result = {}
	AudioManager.play_sfx("deny", 0.85)
	if app_state == "playing":
		show_main_menu()
	else:
		open_settings(_settings_return_to_pause)


# ---------------------------------------------------------------------------
# Hilfe
# ---------------------------------------------------------------------------

func open_help() -> void:
	if app_state != "menu" and app_state != "playing":
		return
	_help_from_pause = app_state == "playing"
	active_modal = "help"
	_sync_world_state()
	var center := _begin_overlay(0.8)
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(1000, 0)
	center.add_child(panel)
	_help_panel = panel
	var v := UiKit.make_vbox(8)
	panel.add_child(v)

	var head := UiKit.make_hbox(10)
	v.add_child(head)
	var titles := UiKit.make_vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UiKit.make_title("SO GEHT'S", 46, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 8))
	titles.add_child(UiKit.make_label("Ein Planet aus Stoff. Falten sind Berge. Dein Eisen macht sie platt – hoffentlich ohne Brandflecken.", 16, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true))
	var close_x := UiKit.make_button("X", "ghost", Vector2(46, 46), 20)
	close_x.pressed.connect(close_modal)
	head.add_child(close_x)

	v.add_child(UiKit.make_divider(Color(1, 1, 1, 0.12), 1))
	var body := UiKit.make_hbox(22)
	v.add_child(body)

	# Linke Spalte: Steuerung aus den Spielwerten
	var left := UiKit.make_vbox(5)
	left.custom_minimum_size = Vector2(452, 0)
	body.add_child(left)
	left.add_child(UiKit.make_label("STEUERUNG", 13, UiKit.SKY, "body"))
	var controls: Array = GameData.ui_cfg().get("controls", [])
	var stage_no := int(GameData.meta().get("etappe", 1))
	var control_count := 0
	for entry in controls:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() < 2:
			continue
		if (entry as Array).size() >= 3 and int(entry[2]) > stage_no:
			continue
		var row := UiKit.make_hbox(10)
		left.add_child(row)
		var key_chip := UiKit.make_chip(str(entry[0]), Color(0.13, 0.2, 0.43, 0.96), UiKit.YELLOW, 14)
		key_chip.custom_minimum_size = Vector2(232, 0)
		row.add_child(key_chip)
		var action := UiKit.make_label(str(entry[1]), 15, UiKit.CREAM, "body")
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(action)
		control_count += 1

	# Rechte Spalte: Tipps aus den Spielwerten
	var right := UiKit.make_vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UiKit.make_label("TIPPS FÜRS BÜGELN", 13, UiKit.SKY, "body"))
	var tips: Array = GameData.ui_cfg().get("help_tips", [])
	var tip_count := 0
	for tip in tips:
		if typeof(tip) != TYPE_DICTIONARY:
			continue
		var tip_box := UiKit.make_vbox(1)
		right.add_child(tip_box)
		tip_box.add_child(UiKit.make_label(str((tip as Dictionary).get("title", "")), 15, UiKit.YELLOW, "body"))
		var tip_text := UiKit.make_label(str((tip as Dictionary).get("text", "")), 13, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
		tip_box.add_child(tip_text)
		tip_count += 1
	panel.set_meta("help_controls", control_count)
	panel.set_meta("help_tips", tip_count)

	v.add_child(UiKit.make_divider(Color(1, 1, 1, 0.12), 1))
	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var ok_btn := UiKit.make_button("ZURÜCK ZUR PAUSE" if _help_from_pause else "ALLES KLAR", "primary", Vector2(240, 46), 20)
	ok_btn.pressed.connect(close_modal)
	foot.add_child(ok_btn)
	_apply_text_scale()
	ok_btn.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# Ergebnis: „Bügel-Zeugnis“ mit Zeitraffer und PNG-Export (Etappe 4)
# ---------------------------------------------------------------------------

func _show_result_overlay(summary: Dictionary) -> void:
	var frames_data: Dictionary = {"frames": [], "is_fallback": true}
	if world != null:
		frames_data = world.call("get_timelapse_frames")
	_last_frames_data = frames_data
	_last_export_result = {}
	var center := _begin_overlay(0.82)
	_certificate_card = CertificateCard.build_card(summary, frames_data, {
		"on_again": func() -> void: start_planet(str(summary.get("planet_id", ""))),
		"on_workshop": func() -> void: open_workshop(),
		"on_menu": func() -> void: show_main_menu(),
		"on_export": func() -> void: _on_export_pressed()
	})
	center.add_child(_certificate_card)
	_apply_text_scale()
	var status_variant: Variant = _certificate_card.get_meta("status_label", null)
	_certificate_status = status_variant as Label
	var again_variant: Variant = _certificate_card.get_meta("again_button", null)
	if again_variant is Button:
		(again_variant as Button).call_deferred("grab_focus")


func _on_export_pressed() -> void:
	await export_certificate()


func export_certificate() -> Dictionary:
	if _last_summary.is_empty():
		return {"ok": false, "path": "", "abs_path": "", "fallback": true}
	if _last_frames_data.is_empty() and world != null:
		_last_frames_data = world.call("get_timelapse_frames")
	var planet_id := str(_last_summary.get("planet_id", "planet"))
	var path := CertificateCard.default_export_path(planet_id)
	var result: Dictionary = await CertificateCard.export_png(_last_summary, _last_frames_data, path)
	_last_export_result = result
	var ok := bool(result.get("ok", false))
	if _certificate_status != null and is_instance_valid(_certificate_status):
		if ok:
			_certificate_status.text = "PNG gespeichert: %s" % str(result.get("abs_path", path))
		else:
			_certificate_status.text = "PNG-Export fehlgeschlagen."
	AudioManager.play_sfx("stamp" if ok else "deny")
	return result
