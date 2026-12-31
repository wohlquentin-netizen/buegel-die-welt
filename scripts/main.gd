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

var ui_root: Control
var hud
var menu_root: Control
var overlay_root: Control
var _backdrop: Control
var _last_summary: Dictionary = {}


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
	if app_state == "playing":
		hud.update_snapshot(world.get_hud_snapshot())


func _sync_world_state() -> void:
	var modal_blocks := active_modal != ""
	world.set_interactive(app_state == "playing" and not modal_blocks)
	if app_state == "playing":
		var should_pause := active_modal == "pause" or (active_modal == "settings" and _settings_return_to_pause)
		world.set_paused(should_pause)
	else:
		world.set_paused(false)


# ---------------------------------------------------------------------------
# Hauptmenü
# ---------------------------------------------------------------------------

func show_main_menu() -> void:
	app_state = "menu"
	active_modal = ""
	_settings_return_to_pause = false
	_clear_overlay()
	hud.visible = false
	menu_root.visible = true
	world.show_attract(SaveManager.get_last_planet())
	_sync_world_state()
	_build_menu()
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
	menu_root.visible = false
	hud.reset_for_level()
	hud.visible = true
	app_state = "playing"
	world.start_level(def)
	get_viewport().gui_release_focus()
	_sync_world_state()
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
	if active_modal == "settings" and _settings_return_to_pause:
		_settings_return_to_pause = false
		open_pause()
		return
	var was_workshop := active_modal == "workshop"
	_clear_overlay()
	active_modal = ""
	_sync_world_state()
	if was_workshop and app_state == "result" and not _last_summary.is_empty():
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


func open_workshop(selected_tier: int = -1) -> void:
	if app_state != "menu" and app_state != "playing" and app_state != "result":
		return
	active_modal = "workshop"
	_sync_world_state()
	var center := _begin_overlay(0.84)
	MenuScreens.build_workshop(center, self, selected_tier)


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
	_sync_world_state()
	var center := _begin_overlay(0.72)
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(520, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(12)
	panel.add_child(v)
	v.add_child(UiKit.make_label("PAUSE", 15, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.make_title("PAUSE", 74, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 10))
	var planet_name := str(GameData.get_planet(world.planet_id).get("name", ""))
	v.add_child(UiKit.make_label("„%s“ wartet. Die Falten bleiben, wo sie sind." % planet_name, 18, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_CENTER, true))
	v.add_child(UiKit.make_spacer(0, 4))
	var resume_btn := UiKit.make_button("WEITERBÜGELN", "primary", Vector2(420, 54), 23)
	resume_btn.pressed.connect(_resume_from_pause)
	v.add_child(resume_btn)
	var workshop_btn := UiKit.make_button("WERKSTATT  ·  %s KNÖPFE" % UiKit.format_number(SaveManager.get_buttons()), "yellow", Vector2(420, 48), 19)
	workshop_btn.pressed.connect(func() -> void: open_workshop())
	v.add_child(workshop_btn)
	var settings_btn := UiKit.make_button("EINSTELLUNGEN", "secondary", Vector2(420, 46), 19)
	settings_btn.pressed.connect(func() -> void: open_settings(true))
	v.add_child(settings_btn)
	var restart_btn := UiKit.make_button("NOCHMAL VON VORN", "secondary", Vector2(420, 46), 19)
	restart_btn.pressed.connect(func() -> void: start_planet(str(world.planet_id)))
	v.add_child(restart_btn)
	var menu_btn := UiKit.make_button("ZUM HAUPTMENÜ", "ghost", Vector2(420, 40), 17)
	menu_btn.pressed.connect(show_main_menu)
	v.add_child(menu_btn)
	resume_btn.call_deferred("grab_focus")


func _resume_from_pause() -> void:
	_clear_overlay()
	active_modal = ""
	_sync_world_state()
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

	v.add_child(UiKit.make_spacer(0, 2))
	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var reset_btn := UiKit.make_button("ZURÜCKSETZEN", "ghost", Vector2(190, 48), 17)
	reset_btn.pressed.connect(func() -> void:
		Settings.reset_defaults()
		open_settings(_settings_return_to_pause)
	)
	foot.add_child(reset_btn)
	var done_btn := UiKit.make_button("FERTIG", "primary", Vector2(200, 50), 22)
	done_btn.pressed.connect(close_modal)
	foot.add_child(done_btn)
	done_btn.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# Hilfe
# ---------------------------------------------------------------------------

func open_help() -> void:
	if app_state != "menu":
		return
	active_modal = "help"
	_sync_world_state()
	var center := _begin_overlay(0.8)
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(760, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(9)
	panel.add_child(v)
	v.add_child(UiKit.make_title("SO GEHT'S", 48, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 8))
	v.add_child(UiKit.make_label("Ein Planet aus Stoff. Falten sind Berge. Dein Eisen macht sie platt – hoffentlich ohne Brandflecken.", 17, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true))
	v.add_child(UiKit.make_divider(Color(1, 1, 1, 0.12), 1))

	var controls: Array = GameData.ui_cfg().get("controls", [])
	var stage_no := int(GameData.meta().get("etappe", 1))
	for entry in controls:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).size() < 2:
			continue
		if (entry as Array).size() >= 3 and int(entry[2]) > stage_no:
			continue
		var row := UiKit.make_hbox(12)
		v.add_child(row)
		var key_chip := UiKit.make_chip(str(entry[0]), Color(0.13, 0.2, 0.43, 0.96), UiKit.YELLOW, 15)
		key_chip.custom_minimum_size = Vector2(270, 0)
		row.add_child(key_chip)
		var action := UiKit.make_label(str(entry[1]), 16, UiKit.CREAM, "body")
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(action)

	v.add_child(UiKit.make_divider(Color(1, 1, 1, 0.12), 1))
	var tip1 := UiKit.make_label("HEISSE SACHE: Die Temperatur steigt beim Bügeln. Rechtsklick gibt einen Dampfstoß – er kühlt, putzt Brandflecken und lässt Dampfwolken platzen.", 15, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(tip1)
	var tip2 := UiKit.make_label("STOFFKUNDE: Seide brennt leicht. Jeans ist zäh. Leinen hat die hartnäckigsten Falten. Jeder Stoff will anders gebügelt werden.", 15, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(tip2)

	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var ok_btn := UiKit.make_button("ALLES KLAR", "primary", Vector2(210, 50), 22)
	ok_btn.pressed.connect(close_modal)
	foot.add_child(ok_btn)
	ok_btn.call_deferred("grab_focus")


# ---------------------------------------------------------------------------
# Ergebnis (Etappe 1: einfache Karte; wird in Etappe 4 zur Show-Karte)
# ---------------------------------------------------------------------------

func _paper_stat_cell(title: String, value: String, accent: Color = UiKit.INK) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.94, 0.88, 0.76, 0.9), 14, Color(0.07, 0.1, 0.22, 0.12), 1, 14, 8, 0, 0))
	var v := UiKit.make_vbox(1)
	cell.add_child(v)
	v.add_child(UiKit.make_label(title, 12, UiKit.INK_SOFT, "body"))
	var val := UiKit.make_label(value, 22, accent, "body")
	v.add_child(val)
	return cell


func _payout_breakdown(payout: Dictionary) -> String:
	var cfg := GameData.rewards_cfg()
	var parts: Array[String] = ["Basis %d" % int(payout.get("base", 0))]
	if bool(payout.get("replay", false)):
		parts.append("Wiederholung ×%s" % str(float(cfg.get("replay_factor", 0.45))).replace(".", ","))
	else:
		if bool(payout.get("time_bonus", false)):
			parts.append("Zeit +%d %%" % int(round(float(cfg.get("time_bonus_pct", 0.2)) * 100.0)))
		if bool(payout.get("clean_bonus", false)):
			parts.append("Sauber +%d %%" % int(round(float(cfg.get("clean_bonus_pct", 0.15)) * 100.0)))
		if bool(payout.get("no_cloud_bonus", false)):
			parts.append("Keine Wolke +%d %%" % int(round(float(cfg.get("no_cloud_bonus_pct", 0.1)) * 100.0)))
		if float(payout.get("combo_ratio", 0.0)) > 0.0:
			parts.append("Combo +%d %%" % int(round(float(cfg.get("combo_bonus_pct", 0.15)) * float(payout.get("combo_ratio", 0.0)) * 100.0)))
	return "  ·  ".join(parts)


func _show_result_overlay(summary: Dictionary) -> void:
	var planet_id := str(summary.get("planet_id", ""))
	var planet := GameData.get_planet(planet_id)
	var payout: Dictionary = summary.get("payout", {})
	var save_result: Dictionary = summary.get("save_result", {})
	var stars := int(summary.get("stars", 1))

	var center := _begin_overlay(0.82)
	var panel := UiKit.make_panel("paper")
	panel.custom_minimum_size = Vector2(660, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(8)
	panel.add_child(v)

	var chip_wrap := CenterContainer.new()
	v.add_child(chip_wrap)
	chip_wrap.add_child(UiKit.make_chip("BÜGEL-ZEUGNIS  ·  ETAPPE %d" % int(GameData.meta().get("etappe", 1)), UiKit.INK, UiKit.CREAM, 14))

	v.add_child(UiKit.make_title("GLATT!", 88, UiKit.CORAL, HORIZONTAL_ALIGNMENT_CENTER, 0))
	var stars_row := StarsRow.new()
	stars_row.star_size = 42.0
	stars_row.custom_minimum_size = Vector2(150, 48)
	stars_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(stars_row)
	stars_row.set_stars(stars)
	stars_row.animate_in()

	var grade := GameData.get_grade_title(stars)
	v.add_child(UiKit.make_label("%s  ·  %s" % [str(planet.get("name", "")), grade], 25, UiKit.INK, "body", HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.make_label(str(planet.get("complete_quip", "")), 17, UiKit.INK_SOFT, "body", HORIZONTAL_ALIGNMENT_CENTER, true, 0))
	v.add_child(UiKit.make_divider(Color(0.07, 0.1, 0.22, 0.14), 2))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var time_text := UiKit.format_time(float(summary.get("elapsed_time", 0.0)))
	if bool(save_result.get("new_best", false)):
		time_text += "  ·  Rekord!"
	grid.add_child(_paper_stat_cell("ZEIT", time_text))
	grid.add_child(_paper_stat_cell("BESTE COMBO", "x%d" % int(summary.get("max_combo", 1)), UiKit.CORAL))
	grid.add_child(_paper_stat_cell("BRANDFLECKEN", "%d aktiv  ·  %d entstanden" % [int(summary.get("brands_active", 0)), int(summary.get("brands_created", 0))], UiKit.CORAL if int(summary.get("brands_active", 0)) > 0 else UiKit.INK))
	grid.add_child(_paper_stat_cell("EINGELAUFEN", "%d %%" % int(round(float(summary.get("shrink_pct", 0.0)) * 100.0)), UiKit.INK))

	var pay_panel := PanelContainer.new()
	pay_panel.add_theme_stylebox_override("panel", UiKit.style_box(UiKit.INK, 18, Color(1.0, 0.82, 0.4, 0.25), 2, 18, 10, 8, 4))
	v.add_child(pay_panel)
	var pay_h := UiKit.make_hbox(10)
	pay_panel.add_child(pay_h)
	var pay_info := UiKit.make_vbox(1)
	pay_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay_h.add_child(pay_info)
	pay_info.add_child(UiKit.make_label("AUSZAHLUNG", 13, UiKit.MUTED, "body"))
	var breakdown := _payout_breakdown(payout)
	var breakdown_label := UiKit.make_label(breakdown, 12, Color(0.8, 0.85, 0.95), "body")
	breakdown_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pay_info.add_child(breakdown_label)
	var pay_value := UiKit.make_title("+%d KNÖPFE" % int(payout.get("total", 0)), 34, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	pay_h.add_child(pay_value)

	v.add_child(UiKit.make_spacer(0, 2))
	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(foot)
	var again_btn := UiKit.make_button("NOCHMAL BÜGELN", "secondary", Vector2(230, 50), 19)
	again_btn.pressed.connect(func() -> void: start_planet(planet_id))
	foot.add_child(again_btn)
	var shop_btn := UiKit.make_button("WERKSTATT", "yellow", Vector2(190, 50), 19)
	shop_btn.pressed.connect(func() -> void: open_workshop())
	foot.add_child(shop_btn)
	var menu_btn := UiKit.make_button("HAUPTMENÜ", "primary", Vector2(220, 50), 20)
	menu_btn.pressed.connect(show_main_menu)
	foot.add_child(menu_btn)
	again_btn.call_deferred("grab_focus")
