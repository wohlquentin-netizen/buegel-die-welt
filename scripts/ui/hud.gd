extends Control
## Spiel-HUD. Zeigt Glättung, Eisen, Hitze, Dampf, Chaos, Tipps und große Momente.
## Streamer-Ansicht vergrößert den letzten Moment und hält die Anzeige ruhig.

signal pause_requested

const MOMENT_HOLD := 4.4
const MOMENT_HOLD_STREAMER := 8.5

var _snapshot: Dictionary = {}
var _is_streamer := false
var _built := false
var _last_moment_text := ""
var _last_moment_kind := ""
var _streamer_pulse := 0.0

# Kopfbereich
var _goal_panel: PanelContainer
var _planet_dot: Panel
var _planet_title: Label
var _fabric_chip: PanelContainer
var _fabric_label: Label
var _planet_index_label: Label
var _progress_panel: PanelContainer
var _progress_percent: Label
var _progress_bar: StatBar
var _progress_hint: Label
var _buttons_value: Label
var _timer_value: Label
var _pause_button: Button

# Eisen-Panel
var _tool_panel: PanelContainer
var _tool_tier_label: Label
var _tool_name: Label
var _heat_value: Label
var _heat_hint: Label
var _heat_bar: StatBar
var _steam_value: Label
var _steam_bar: StatBar
var _combo_label: Label
var _helpers_label: Label

# Chaos-Panel
var _chaos_panel: PanelContainer
var _chaos_brands_value: Label
var _chaos_shrink_value: Label
var _chaos_clouds_value: Label
var _chaos_protest_value: Label
var _wind_value: Label
var _wind_bar: StatBar
var _cloud_warning_label: Label

# Unten
var _hint_wrap: CenterContainer
var _hint_label: Label
var _controls_panel: PanelContainer
var _tutorial_panel: PanelContainer
var _tutorial_title: Label
var _tutorial_text: Label
var _tutorial_step_label: Label
var _moment_panel: PanelContainer
var _moment_heading: Label
var _moment_label: Label
var _moment_time_left := 0.0
var _moment_tween: Tween
var _moment_panel_style: StyleBoxFlat

# Streamer & Abschluss
var _streamer_badge: PanelContainer
var _streamer_dot: Panel
var _finish_banner: Label
var _finish_tween: Tween
var _finish_subtitle: Label

# Ereignis-Feed & Ticker (Etappe 4)
var _feed: Array = []
var _elapsed := 0.0
var _feed_panel: PanelContainer
var _feed_rows: Array = []
var _ticker_panel: PanelContainer
var _ticker_style: StyleBoxFlat
var _ticker_time: Label
var _ticker_label: Label
var _ticker_stats: Label
var _ticker_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not _built:
		_build()


func build() -> void:
	if not _built:
		_build()


func _hud_style(radius: int = 20, alpha: float = 0.9, border: Color = Color(0.55, 0.67, 0.98, 0.26), pad_x: int = 18, pad_y: int = 12) -> StyleBoxFlat:
	return UiKit.style_box(Color(0.055, 0.095, 0.235, alpha), radius, border, 1, pad_x, pad_y, 12, 5)


func _dot(color: Color, diameter: int) -> Panel:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(diameter, diameter)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiKit.style_box(color, int(diameter * 0.5), Color(1, 1, 1, 0.35), 2, 0, 0, 0, 0))
	return p


func _build() -> void:
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_top_bar()
	_build_tool_panel()
	_build_chaos_panel()
	_build_bottom_elements()
	_build_streamer_and_finish()
	visible = false


func _build_top_bar() -> void:
	var top_bar := HBoxContainer.new()
	top_bar.name = "LeisteOben"
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 20
	top_bar.offset_right = -20
	top_bar.offset_top = 14
	top_bar.offset_bottom = 132
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_bar)

	# Zielkarte links
	_goal_panel = PanelContainer.new()
	_goal_panel.custom_minimum_size = Vector2(372, 0)
	_goal_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_goal_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_goal_panel.add_theme_stylebox_override("panel", _hud_style(22, 0.9, Color(0.55, 0.67, 0.98, 0.3), 16, 10))
	_goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(_goal_panel)
	var goal_h := UiKit.make_hbox(13)
	goal_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_panel.add_child(goal_h)
	_planet_dot = _dot(UiKit.SKY, 48)
	_planet_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	goal_h.add_child(_planet_dot)
	var goal_v := UiKit.make_vbox(2)
	goal_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	goal_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_h.add_child(goal_v)
	_planet_title = UiKit.make_title("BAUMWOLLBALL", 33, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 7)
	_planet_title.clip_text = true
	goal_v.add_child(_planet_title)
	var sub_row := UiKit.make_hbox(8)
	sub_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	goal_v.add_child(sub_row)
	_fabric_chip = PanelContainer.new()
	_fabric_chip.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.35, 0.72, 1.0, 0.2), 999, Color(0.42, 0.82, 1.0, 0.55), 1, 11, 3, 0, 0))
	_fabric_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_row.add_child(_fabric_chip)
	_fabric_label = UiKit.make_label("BAUMWOLLE", 14, UiKit.CREAM, "body")
	_fabric_chip.add_child(_fabric_label)
	_planet_index_label = UiKit.make_label("PLANET 1/6", 14, UiKit.MUTED, "body")
	sub_row.add_child(_planet_index_label)

	# Fortschritt Mitte
	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_wrap)
	_progress_panel = PanelContainer.new()
	_progress_panel.custom_minimum_size = Vector2(458, 0)
	_progress_panel.add_theme_stylebox_override("panel", _hud_style(22, 0.92, Color(1.0, 0.82, 0.4, 0.36), 20, 10))
	_progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_wrap.add_child(_progress_panel)
	var prog_v := UiKit.make_vbox(5)
	prog_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_panel.add_child(prog_v)
	var prog_top := UiKit.make_hbox(8)
	prog_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_v.add_child(prog_top)
	var prog_title := UiKit.make_label("BÜGELGRAD", 15, UiKit.MUTED, "body")
	prog_top.add_child(prog_title)
	var prog_spacer := Control.new()
	prog_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog_top.add_child(prog_spacer)
	_progress_percent = UiKit.make_title("0 %", 34, UiKit.CREAM, HORIZONTAL_ALIGNMENT_RIGHT, 6)
	prog_top.add_child(_progress_percent)
	_progress_bar = StatBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 23)
	_progress_bar.corner_radius = 11
	_progress_bar.marker = -1.0
	_progress_bar.use_gradient = true
	_progress_bar.fill_color = UiKit.SKY
	_progress_bar.fill_color_b = UiKit.MINT
	prog_v.add_child(_progress_bar)
	_progress_hint = UiKit.make_label("Halte die linke Maustaste und bügle die Falten platt.", 15, Color(0.82, 0.87, 0.96), "body")
	_progress_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_progress_hint.custom_minimum_size = Vector2(0, 20)
	prog_v.add_child(_progress_hint)

	# Status rechts
	var right_wrap := HBoxContainer.new()
	right_wrap.custom_minimum_size = Vector2(372, 0)
	right_wrap.alignment = BoxContainer.ALIGNMENT_END
	right_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_wrap.add_theme_constant_override("separation", 10)
	right_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(right_wrap)

	var buttons_panel := PanelContainer.new()
	buttons_panel.add_theme_stylebox_override("panel", _hud_style(18, 0.9, Color(1.0, 0.82, 0.4, 0.35), 14, 8))
	buttons_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_wrap.add_child(buttons_panel)
	var bh := UiKit.make_hbox(9)
	bh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons_panel.add_child(bh)
	var coin_dot := _dot(UiKit.YELLOW, 20)
	coin_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(coin_dot)
	var bv := UiKit.make_vbox(0)
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bh.add_child(bv)
	bv.add_child(UiKit.make_label("KNÖPFE", 12, UiKit.MUTED, "body"))
	_buttons_value = UiKit.make_title("0", 29, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 5)
	bv.add_child(_buttons_value)

	var timer_panel := PanelContainer.new()
	timer_panel.add_theme_stylebox_override("panel", _hud_style(18, 0.9, Color(0.55, 0.67, 0.98, 0.28), 14, 8))
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_wrap.add_child(timer_panel)
	var tv := UiKit.make_vbox(0)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_child(tv)
	tv.add_child(UiKit.make_label("ZEIT", 12, UiKit.MUTED, "body"))
	_timer_value = UiKit.make_title("0:00", 29, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 5)
	tv.add_child(_timer_value)

	_pause_button = UiKit.make_button("PAUSE", "secondary", Vector2(94, 58), 17)
	_pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_button.tooltip_text = "Pause (Esc)"
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	right_wrap.add_child(_pause_button)


func _build_tool_panel() -> void:
	_tool_panel = PanelContainer.new()
	_tool_panel.name = "EisenPanel"
	_tool_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tool_panel.offset_left = 20
	_tool_panel.offset_top = 128
	_tool_panel.offset_right = 340
	_tool_panel.add_theme_stylebox_override("panel", _hud_style(22, 0.9, Color(0.55, 0.67, 0.98, 0.28), 18, 13))
	_tool_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tool_panel)
	var v := UiKit.make_vbox(7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tool_panel.add_child(v)

	var head := UiKit.make_hbox(8)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(head)
	head.add_child(UiKit.make_label("DEIN EISEN", 13, UiKit.MUTED, "body"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	_tool_tier_label = UiKit.make_label("STUFE 1/6", 13, UiKit.SKY, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_tool_tier_label)
	_tool_name = UiKit.make_title("REISEBÜGELEISEN", 28, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 6)
	v.add_child(_tool_name)

	var heat_row := UiKit.make_hbox(8)
	heat_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(heat_row)
	heat_row.add_child(UiKit.make_label("Temperatur", 15, UiKit.CREAM, "body"))
	var hsp := Control.new()
	hsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heat_row.add_child(hsp)
	_heat_value = UiKit.make_label("0 / 70 °C", 15, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	heat_row.add_child(_heat_value)
	_heat_bar = StatBar.new()
	_heat_bar.custom_minimum_size = Vector2(0, 18)
	_heat_bar.corner_radius = 9
	_heat_bar.marker = 0.7
	_heat_bar.marker_color = UiKit.CREAM
	_heat_bar.fill_color = UiKit.SKY
	v.add_child(_heat_bar)
	_heat_hint = UiKit.make_label("Sicher bis 70 °C", 13, UiKit.MUTED, "body")
	v.add_child(_heat_hint)

	var steam_row := UiKit.make_hbox(8)
	steam_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(steam_row)
	steam_row.add_child(UiKit.make_label("Dampf", 15, UiKit.CREAM, "body"))
	var ssp := Control.new()
	ssp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	steam_row.add_child(ssp)
	_steam_value = UiKit.make_label("80 / 80", 15, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	steam_row.add_child(_steam_value)
	_steam_bar = StatBar.new()
	_steam_bar.custom_minimum_size = Vector2(0, 12)
	_steam_bar.corner_radius = 6
	_steam_bar.marker = -1.0
	_steam_bar.fill_color = UiKit.SKY
	v.add_child(_steam_bar)

	var combo_row := UiKit.make_hbox(8)
	combo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(combo_row)
	combo_row.add_child(UiKit.make_label("Bügel-Combo", 15, UiKit.CREAM, "body"))
	var csp := Control.new()
	csp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	combo_row.add_child(csp)
	_combo_label = UiKit.make_title("x1", 30, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	combo_row.add_child(_combo_label)
	_helpers_label = UiKit.make_label("", 14, UiKit.SKY, "body")
	_helpers_label.visible = false
	v.add_child(_helpers_label)


func _chaos_row(parent: VBoxContainer, title: String, accent: Color) -> Label:
	var row := UiKit.make_hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	var dot := _dot(accent, 11)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	row.add_child(UiKit.make_label(title, 15, UiKit.CREAM, "body"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sp)
	var val := UiKit.make_label("0", 18, accent, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	row.add_child(val)
	return val


func _build_chaos_panel() -> void:
	_chaos_panel = PanelContainer.new()
	_chaos_panel.name = "ChaosPanel"
	_chaos_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_chaos_panel.offset_right = -20
	_chaos_panel.offset_left = -320
	_chaos_panel.offset_top = 128
	_chaos_panel.add_theme_stylebox_override("panel", _hud_style(22, 0.9, Color(1.0, 0.42, 0.34, 0.3), 18, 13))
	_chaos_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chaos_panel)
	var v := UiKit.make_vbox(7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chaos_panel.add_child(v)
	v.add_child(UiKit.make_label("CHAOS-BERICHT", 13, UiKit.MUTED, "body"))
	_chaos_brands_value = _chaos_row(v, "Brandflecken", UiKit.CORAL)
	_chaos_shrink_value = _chaos_row(v, "Eingelaufen", UiKit.SKY)
	_chaos_clouds_value = _chaos_row(v, "Dampfwolken", UiKit.YELLOW)
	_chaos_protest_value = _chaos_row(v, "Protestierende", UiKit.LILAC)
	v.add_child(UiKit.make_divider(Color(1, 1, 1, 0.1), 1))
	var wind_row := UiKit.make_hbox(8)
	wind_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(wind_row)
	wind_row.add_child(UiKit.make_label("Windböe [Leertaste]", 13, UiKit.MUTED, "body"))
	var wsp := Control.new()
	wsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wind_row.add_child(wsp)
	_wind_value = UiKit.make_label("BEREIT", 13, UiKit.MINT, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	wind_row.add_child(_wind_value)
	_wind_bar = StatBar.new()
	_wind_bar.custom_minimum_size = Vector2(0, 9)
	_wind_bar.corner_radius = 5
	_wind_bar.marker = -1.0
	_wind_bar.fill_color = UiKit.SKY
	v.add_child(_wind_bar)
	_cloud_warning_label = UiKit.make_title("DAMPFWOLKE IM ANFLUG!", 21, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 6)
	_cloud_warning_label.visible = false
	v.add_child(_cloud_warning_label)
	_chaos_panel.visible = false


func _build_bottom_elements() -> void:
	# Steuerungshinweis unten mittig
	_hint_wrap = CenterContainer.new()
	_hint_wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint_wrap.offset_left = 20
	_hint_wrap.offset_right = -20
	_hint_wrap.offset_top = -50
	_hint_wrap.offset_bottom = -10
	_hint_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint_wrap)
	_controls_panel = PanelContainer.new()
	var hint_style := UiKit.style_box(Color(0.04, 0.07, 0.18, 0.82), 999, Color(1, 1, 1, 0.1), 1, 18, 7, 0, 0)
	_controls_panel.add_theme_stylebox_override("panel", hint_style)
	_controls_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_wrap.add_child(_controls_panel)
	_hint_label = UiKit.make_label("LINKS: BÜGELN  ·  RECHTS: DAMPFSTOSS  ·  A/D: KAMERA  ·  ESC: PAUSE", 14, Color(0.82, 0.87, 0.96), "body", HORIZONTAL_ALIGNMENT_CENTER)
	_controls_panel.add_child(_hint_label)

	# Ereignis-Feed unten mittig (zwischen Tutorial und Momentkarte)
	_feed_panel = PanelContainer.new()
	_feed_panel.name = "EreignisFeed"
	_feed_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_feed_panel.offset_left = 440
	_feed_panel.offset_right = -440
	_feed_panel.offset_top = -206
	_feed_panel.offset_bottom = -62
	_feed_panel.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.05, 0.085, 0.21, 0.9), 20, Color(0.55, 0.67, 0.98, 0.3), 1, 14, 9, 10, 4))
	_feed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_feed_panel)
	var fv := UiKit.make_vbox(3)
	fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feed_panel.add_child(fv)
	var fh := UiKit.make_hbox(8)
	fh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fv.add_child(fh)
	fh.add_child(UiKit.make_label("EREIGNIS-FEED", 12, UiKit.MUTED, "body"))
	var fsp := Control.new()
	fsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fsp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fh.add_child(fsp)
	fh.add_child(UiKit.make_label("LIVE", 12, UiKit.CORAL, "body"))
	var feed_lines := maxi(1, int(GameData.show_cfg().get("feed_lines", 3)))
	for _i in feed_lines:
		var row := UiKit.make_label("", 14, UiKit.CREAM, "body")
		row.clip_text = true
		row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.custom_minimum_size = Vector2(0, 25)
		fv.add_child(row)
		_feed_rows.append(row)

	# Tutorial unten links
	_tutorial_panel = PanelContainer.new()
	_tutorial_panel.name = "TutorialPanel"
	_tutorial_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_tutorial_panel.offset_left = 20
	_tutorial_panel.offset_right = 430
	_tutorial_panel.offset_top = -232
	_tutorial_panel.offset_bottom = -62
	_tutorial_panel.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.08, 0.12, 0.29, 0.96), 22, Color(1.0, 0.82, 0.4, 0.7), 2, 20, 14, 14, 6))
	_tutorial_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.visible = false
	add_child(_tutorial_panel)
	var tv := UiKit.make_vbox(4)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tutorial_panel.add_child(tv)
	var th := UiKit.make_hbox(8)
	th.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(th)
	th.add_child(UiKit.make_chip("TIPP", UiKit.YELLOW, UiKit.INK, 13))
	var tsp := Control.new()
	tsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tsp)
	_tutorial_step_label = UiKit.make_label("1 / 4", 13, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	th.add_child(_tutorial_step_label)
	_tutorial_title = UiKit.make_title("FALTEN SIND BERGE", 26, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 5)
	tv.add_child(_tutorial_title)
	_tutorial_text = UiKit.make_label("", 15, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	_tutorial_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tv.add_child(_tutorial_text)

	# Momentkarte unten rechts
	_moment_panel = PanelContainer.new()
	_moment_panel.name = "MomentKarte"
	_moment_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_moment_panel.offset_left = -440
	_moment_panel.offset_right = -20
	_moment_panel.offset_top = -206
	_moment_panel.offset_bottom = -62
	_moment_panel_style = UiKit.style_box(Color(0.055, 0.095, 0.235, 0.95), 22, Color(1.0, 0.82, 0.4, 0.6), 2, 18, 12, 12, 5)
	_moment_panel.add_theme_stylebox_override("panel", _moment_panel_style)
	_moment_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moment_panel.visible = false
	add_child(_moment_panel)
	var mv := UiKit.make_vbox(4)
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_moment_panel.add_child(mv)
	_moment_heading = UiKit.make_label("MOMENT!", 13, UiKit.YELLOW, "body")
	mv.add_child(_moment_heading)
	_moment_label = UiKit.make_label("", 20, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	_moment_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mv.add_child(_moment_label)


func _build_streamer_and_finish() -> void:
	_streamer_badge = PanelContainer.new()
	_streamer_badge.name = "StreamerBadge"
	_streamer_badge.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_streamer_badge.offset_left = -190
	_streamer_badge.offset_right = 190
	_streamer_badge.offset_top = 132
	_streamer_badge.offset_bottom = 170
	_streamer_badge.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.16, 0.04, 0.07, 0.9), 999, Color(1.0, 0.3, 0.35, 0.65), 2, 16, 5, 0, 0))
	_streamer_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streamer_badge.visible = false
	add_child(_streamer_badge)
	var sh := UiKit.make_hbox(9)
	sh.alignment = BoxContainer.ALIGNMENT_CENTER
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_streamer_badge.add_child(sh)
	_streamer_dot = _dot(Color(1.0, 0.3, 0.35), 12)
	_streamer_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(_streamer_dot)
	sh.add_child(UiKit.make_label("STREAMER-ANSICHT  ·  ZIEL: 100 % GLATT", 14, UiKit.CREAM, "body"))

	# Großer Ticker unten (nur Streamer-Ansicht)
	_ticker_panel = PanelContainer.new()
	_ticker_panel.name = "StreamerTicker"
	_ticker_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_ticker_panel.offset_left = 40
	_ticker_panel.offset_right = -40
	_ticker_panel.offset_top = -124
	_ticker_panel.offset_bottom = -26
	_ticker_style = UiKit.style_box(Color(0.04, 0.07, 0.18, 0.94), 22, Color(1.0, 0.82, 0.4, 0.75), 2, 22, 12, 12, 5)
	_ticker_panel.add_theme_stylebox_override("panel", _ticker_style)
	_ticker_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticker_panel.visible = false
	add_child(_ticker_panel)
	var tk := UiKit.make_hbox(16)
	tk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ticker_panel.add_child(tk)
	_ticker_time = UiKit.make_title("0:00", 28, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 5)
	_ticker_time.custom_minimum_size = Vector2(78, 0)
	_ticker_time.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tk.add_child(_ticker_time)
	_ticker_label = UiKit.make_title(str(GameData.show_cfg().get("ticker_idle", "Bügel die Welt!")), 27, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 5)
	_ticker_label.clip_text = true
	_ticker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_ticker_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ticker_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tk.add_child(_ticker_label)
	_ticker_stats = UiKit.make_label("", 15, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_RIGHT)
	_ticker_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tk.add_child(_ticker_stats)

	_finish_banner = UiKit.make_title("GLATT!", 156, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_CENTER, 26, UiKit.INK)
	_finish_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finish_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_finish_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finish_banner.visible = false
	_finish_banner.modulate = Color(1, 1, 1, 0)
	add_child(_finish_banner)

	_finish_subtitle = UiKit.make_label("Der Planet glänzt!", 30, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_CENTER, false, 10, UiKit.INK)
	_finish_subtitle.set_anchors_preset(Control.PRESET_CENTER)
	_finish_subtitle.offset_left = -300
	_finish_subtitle.offset_right = 300
	_finish_subtitle.offset_top = 90
	_finish_subtitle.offset_bottom = 140
	_finish_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finish_subtitle.visible = false
	_finish_subtitle.modulate = Color(1, 1, 1, 0)
	add_child(_finish_subtitle)


# ---------------------------------------------------------------------------
# Aktualisierung
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _built or not visible:
		return
	_streamer_pulse += delta
	if _streamer_badge.visible:
		var a := 0.55 + 0.45 * (0.5 + 0.5 * sin(_streamer_pulse * 5.0))
		_streamer_dot.modulate = Color(1, 1, 1, a)
	if _cloud_warning_label.visible:
		var pulse := 0.72 + 0.28 * sin(_streamer_pulse * 8.0)
		_cloud_warning_label.modulate = Color(1, 1, 1, pulse)
	if _moment_time_left > 0.0:
		_moment_time_left -= delta
		if _moment_time_left <= 0.0 and not _is_streamer:
			_moment_panel.visible = false


func update_snapshot(snap: Dictionary) -> void:
	if not _built:
		_build()
	_snapshot = snap
	if not visible:
		return
	var streamer := bool(Settings.streamer_mode)
	if streamer != _is_streamer:
		_apply_streamer_layout(streamer)
	_elapsed = float(snap.get("time", _elapsed))
	_tool_panel.visible = not _is_streamer

	# Kopf
	var p_title := str(snap.get("planet_name", "")).to_upper()
	if _planet_title.text != p_title:
		_planet_title.text = p_title
	var fcol := UiKit.color_from_hex(str(snap.get("fabric_color", "#58b7ff")), UiKit.SKY)
	_planet_dot.add_theme_stylebox_override("panel", UiKit.style_box(fcol, 24, Color(1, 1, 1, 0.45), 2, 0, 0, 6, 2))
	var fabric_text := str(snap.get("fabric_name", "")).to_upper()
	if _fabric_label.text != fabric_text:
		_fabric_label.text = fabric_text
	_fabric_chip.add_theme_stylebox_override("panel", UiKit.style_box(Color(fcol.r * 0.32, fcol.g * 0.32, fcol.b * 0.32, 0.9), 999, Color(fcol.r, fcol.g, fcol.b, 0.7), 1, 11, 3, 0, 0))
	var index_text := "PLANET %d/%d" % [int(snap.get("planet_index", 1)), int(snap.get("planet_total", 6))]
	if _planet_index_label.text != index_text:
		_planet_index_label.text = index_text

	var prog := float(snap.get("progress", 0.0))
	_progress_bar.set_bar_value(prog)
	_progress_percent.text = "%d %%" % int(round(prog * 100.0))
	var hint := _progress_hint_text(snap, prog)
	if _progress_hint.text != hint:
		_progress_hint.text = hint
	var buttons_text := UiKit.format_number(int(snap.get("buttons_total", 0)))
	if _buttons_value.text != buttons_text:
		_buttons_value.text = buttons_text
	var time_text := str(snap.get("time_text", "0:00"))
	if _timer_value.text != time_text:
		_timer_value.text = time_text

	# Eisen
	_tool_name.text = str(snap.get("upgrade_name", "Reisebügeleisen")).to_upper()
	_tool_tier_label.text = "STUFE %d/%d" % [int(snap.get("upgrade_tier", 0)) + 1, GameData.upgrades.size()]
	var heat_ratio := float(snap.get("heat_ratio", 0.0))
	var safe_ratio := float(snap.get("safe_ratio", 0.7))
	var overheated := bool(snap.get("overheated", false))
	_heat_bar.set_bar_value(heat_ratio, safe_ratio)
	var hcol := UiKit.MINT.lerp(UiKit.YELLOW, clampf(heat_ratio / maxf(0.05, safe_ratio), 0.0, 1.0) * 0.55)
	if heat_ratio > safe_ratio:
		hcol = UiKit.YELLOW.lerp(UiKit.DANGER, clampf((heat_ratio - safe_ratio) / maxf(0.05, 1.0 - safe_ratio), 0.0, 1.0))
	_heat_bar.set_colors(hcol)
	_heat_value.text = "%d / %d °C" % [int(round(float(snap.get("heat", 0.0)))), int(round(float(snap.get("safe_temp", 70.0))))]
	_heat_value.add_theme_color_override("font_color", UiKit.DANGER if overheated else UiKit.CREAM)
	if bool(snap.get("spraying", false)):
		_heat_hint.text = "Dampfstoß aktiv – das Eisen kühlt."
		_heat_hint.add_theme_color_override("font_color", UiKit.SKY)
	elif overheated:
		_heat_hint.text = "Zu heiß! Rechtsklick kühlt mit Dampf."
		_heat_hint.add_theme_color_override("font_color", UiKit.DANGER)
	else:
		_heat_hint.text = "Sicher bis %d °C" % int(round(float(snap.get("safe_temp", 70.0))))
		_heat_hint.add_theme_color_override("font_color", UiKit.MUTED)

	_steam_bar.set_bar_value(float(snap.get("steam_ratio", 1.0)))
	_steam_bar.set_colors(UiKit.SKY if float(snap.get("steam_ratio", 1.0)) > 0.18 else UiKit.MUTED)
	_steam_value.text = "%d / %d" % [int(round(float(snap.get("steam", 80.0)))), int(round(float(snap.get("steam_max", 80.0))))]

	var combo_val := int(snap.get("combo", 1))
	_combo_label.text = "x%d" % combo_val
	_combo_label.add_theme_color_override("font_color", UiKit.YELLOW if combo_val > 1 else UiKit.MUTED)
	var pop := float(snap.get("combo_pop", 0.0))
	_combo_label.pivot_offset = _combo_label.size * 0.5
	_combo_label.scale = Vector2.ONE * (1.0 + 0.22 * pop)

	var helpers := _helpers_text(snap)
	_helpers_label.visible = helpers != ""
	if helpers != "":
		_helpers_label.text = helpers

	# Chaos
	var chaos_on := bool(snap.get("chaos_enabled", false))
	_chaos_panel.visible = chaos_on and not _is_streamer
	if _is_streamer:
		_ticker_stats.text = _ticker_stats_text(snap) if chaos_on else ""
	if chaos_on:
		_chaos_brands_value.text = str(int(snap.get("brands_active", 0)))
		_chaos_shrink_value.text = "%d %%" % int(round(float(snap.get("shrink_pct", 0.0)) * 100.0))
		_chaos_clouds_value.text = str(int(snap.get("clouds_active", 0)))
		_chaos_protest_value.text = str(int(snap.get("protesters", 0)))
		var wind_cd := float(snap.get("wind_cooldown", 0.0))
		var wind_ready := bool(snap.get("wind_ready", true))
		_wind_value.text = "BEREIT" if wind_ready else "%.1f s" % maxf(0.0, wind_cd)
		_wind_value.add_theme_color_override("font_color", UiKit.MINT if wind_ready else UiKit.MUTED)
		_wind_bar.set_bar_value(1.0 if wind_ready else 1.0 - float(snap.get("wind_ratio", 0.0)))
		_wind_bar.set_colors(UiKit.MINT if wind_ready else UiKit.YELLOW)
		_cloud_warning_label.visible = bool(snap.get("clouds_warning", false))
		if _cloud_warning_label.visible and bool(snap.get("protesters", 0) > 0):
			pass

	# Unten
	_update_tutorial(snap)
	var hint_text := _controls_hint_text(snap)
	if _hint_label.text != hint_text:
		_hint_label.text = hint_text
	_controls_panel.visible = not _is_streamer
	_tutorial_panel.visible = (not _is_streamer) and bool(snap.get("tutorial_visible", false)) and str(snap.get("tutorial_step", "")) != ""

	if bool(snap.get("mode", "") == "finishing"):
		_progress_percent.text = "100 %"
		_progress_bar.set_bar_value(1.0)


func _progress_hint_text(snap: Dictionary, prog: float) -> String:
	if bool(snap.get("clouds_warning", false)):
		return "Dampfwolke im Anflug! Leertaste drückt die Windböe aus."
	if bool(snap.get("spraying", false)):
		return "Dampfstoß aktiv: Das Eisen kühlt und sauberer Dampf steigt auf."
	if bool(snap.get("overheated", false)):
		return "Zu heiß! Rechtsklick gibt einen kühlenden Dampfstoß."
	if bool(snap.get("pressing", false)):
		return "Bügeln … die Falten werden weniger!"
	if prog >= 0.99:
		return "Nur noch Feinschliff!"
	if prog >= 0.75:
		return "Dreiviertel glatt! Die Zielgerade ist in Sicht."
	if prog <= 0.001:
		return "Halte die linke Maustaste und fahre über die Falten."
	return str(snap.get("fabric_tip", snap.get("planet_tip", "")))


func _helpers_text(snap: Dictionary) -> String:
	var tier := int(snap.get("upgrade_tier", 0))
	var parts: Array[String] = []
	var robots := 0
	var ships := 0
	var up := GameData.get_upgrade(tier)
	robots = int(up.get("auto_robots", 0))
	ships = int(up.get("orbit_ships", 0))
	if robots > 0:
		parts.append("%d Bügelroboter" % robots)
	if ships > 0:
		parts.append("%d Orbit-Schiffe" % ships)
	if parts.is_empty():
		return ""
	return " + ".join(parts) + " aktiv"


func _controls_hint_text(snap: Dictionary) -> String:
	var parts: Array[String] = ["LINKS: BÜGELN", "RECHTS: DAMPFSTOSS"]
	if bool(snap.get("chaos_enabled", false)):
		parts.append("LEERTASTE: WIND")
	parts.append("A/D: KAMERA")
	if bool(snap.get("workshop_enabled", false)):
		parts.append("B: WERKSTATT")
	parts.append("TAB: STREAMER")
	parts.append("F1: HILFE")
	parts.append("ESC: PAUSE")
	return "  ·  ".join(parts)


func _update_tutorial(snap: Dictionary) -> void:
	var step_key := str(snap.get("tutorial_step", ""))
	if step_key == "":
		return
	var steps: Array = GameData.tutorial_cfg().get("steps", [])
	var found: Dictionary = {}
	var found_index := 0
	for i in steps.size():
		if str((steps[i] as Dictionary).get("key", "")) == step_key:
			found = steps[i]
			found_index = i
			break
	if found.is_empty():
		return
	var title := str(found.get("title", "")).to_upper()
	if _tutorial_title.text != title:
		_tutorial_title.text = title
	var body := str(found.get("text", ""))
	if _tutorial_text.text != body:
		_tutorial_text.text = body
	_tutorial_step_label.text = "SCHRITT %d / %d" % [found_index + 1, steps.size()]


# ---------------------------------------------------------------------------
# Momente
# ---------------------------------------------------------------------------

func show_moment(text: String, kind: String = "info") -> void:
	if not _built:
		_build()
	if text == "":
		return
	_last_moment_text = text
	_last_moment_kind = kind
	_moment_label.text = text
	_moment_heading.text = "LIVE-MOMENT" if _is_streamer else "MOMENT!"
	var accent := _moment_accent(kind)
	_moment_panel_style.border_color = Color(accent.r, accent.g, accent.b, 0.8)
	_moment_panel.add_theme_stylebox_override("panel", _moment_panel_style)
	_moment_panel.visible = true
	_moment_time_left = MOMENT_HOLD_STREAMER if _is_streamer else MOMENT_HOLD
	_moment_panel.modulate = Color(1.0 + 0.25, 1.0 + 0.18, 1.0 + 0.05, 1.0)
	if _moment_tween != null and _moment_tween.is_valid():
		_moment_tween.kill()
	_moment_tween = create_tween()
	_moment_tween.tween_property(_moment_panel, "modulate", Color(1, 1, 1, 1), 0.35)
	_feed.append({"text": text, "kind": kind, "time": UiKit.format_time(_elapsed)})
	var max_entries := maxi(1, int(GameData.show_cfg().get("feed_max", 6)))
	while _feed.size() > max_entries:
		_feed.remove_at(0)
	_refresh_feed()
	if _is_streamer:
		_set_ticker(text, kind, _elapsed)


func _moment_accent(kind: String) -> Color:
	if kind.contains("brand") or kind.contains("hot") or kind.contains("burn") or kind.contains("empty") or kind.contains("silk"):
		return UiKit.CORAL
	if kind.contains("cloud"):
		return UiKit.SKY
	if kind.contains("protest"):
		return UiKit.LILAC
	if kind.contains("combo") or kind.contains("finish") or kind.contains("milestone") or kind.contains("almost"):
		return UiKit.YELLOW
	return UiKit.MINT


func show_finish_banner(subtitle: String = "Der Planet glänzt!") -> void:
	if not _built:
		_build()
	_finish_subtitle.text = subtitle
	_finish_banner.visible = true
	_finish_subtitle.visible = true
	_finish_banner.modulate = Color(1, 1, 1, 0)
	_finish_subtitle.modulate = Color(1, 1, 1, 0)
	_finish_banner.pivot_offset = _finish_banner.size * 0.5
	_finish_banner.scale = Vector2(0.55, 0.55)
	if _finish_tween != null and _finish_tween.is_valid():
		_finish_tween.kill()
	_finish_tween = create_tween()
	_finish_tween.set_parallel(true)
	_finish_tween.tween_property(_finish_banner, "modulate", Color(1, 1, 1, 1), 0.16)
	_finish_tween.tween_property(_finish_subtitle, "modulate", Color(1, 1, 1, 1), 0.22).set_delay(0.1)
	_finish_tween.tween_property(_finish_banner, "scale", Vector2(1.08, 1.08), 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_finish_tween.set_parallel(false)
	_finish_tween.tween_property(_finish_banner, "scale", Vector2(1.0, 1.0), 0.12)
	_finish_tween.tween_interval(0.45)
	_finish_tween.set_parallel(true)
	_finish_tween.tween_property(_finish_banner, "modulate", Color(1, 1, 1, 0), 0.22)
	_finish_tween.tween_property(_finish_subtitle, "modulate", Color(1, 1, 1, 0), 0.22)
	_finish_tween.set_parallel(false)
	_finish_tween.tween_callback(_hide_finish_banner)


func _hide_finish_banner() -> void:
	_finish_banner.visible = false
	_finish_subtitle.visible = false


# ---------------------------------------------------------------------------
# Streamer-Ansicht
# ---------------------------------------------------------------------------

func _apply_streamer_layout(streamer: bool) -> void:
	_is_streamer = streamer
	_streamer_badge.visible = streamer
	if _ticker_panel != null:
		_ticker_panel.visible = streamer
	if _tool_panel != null:
		_tool_panel.visible = not streamer
	if _feed_panel != null:
		_feed_panel.visible = not streamer
	if streamer:
		if _chaos_panel != null:
			_chaos_panel.visible = false
		_moment_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_moment_panel.offset_left = -420
		_moment_panel.offset_right = 420
		_moment_panel.offset_top = 180
		_moment_panel.offset_bottom = 336
		_moment_heading.text = "LIVE-MOMENT"
		_moment_label.add_theme_font_size_override("font_size", 26)
		if _last_moment_text != "":
			_moment_label.text = _last_moment_text
			_moment_panel_style.border_color = Color(_moment_accent(_last_moment_kind), 0.8)
			_moment_time_left = 9999.0
		else:
			_moment_label.text = "Bereit für die nächste Falte!"
			_moment_time_left = 9999.0
		_moment_panel.visible = true
		if _last_moment_text != "":
			_set_ticker(_last_moment_text, _last_moment_kind, _elapsed)
		else:
			_ticker_label.text = str(GameData.show_cfg().get("ticker_idle", "Bügel die Welt!"))
			_ticker_time.text = str(GameData.show_cfg().get("ticker_default_time", "0:00"))
	else:
		_moment_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		_moment_panel.offset_left = -440
		_moment_panel.offset_right = -20
		_moment_panel.offset_top = -206
		_moment_panel.offset_bottom = -62
		_moment_heading.text = "MOMENT!"
		_moment_label.add_theme_font_size_override("font_size", 20)
		_moment_time_left = MOMENT_HOLD if _last_moment_text != "" else 0.0
		if _moment_time_left <= 0.0:
			_moment_panel.visible = false


func _refresh_feed() -> void:
	if _feed_rows.is_empty():
		return
	var idle_text := str(GameData.show_cfg().get("feed_idle", "Noch nichts passiert. Bügle los!"))
	for i in _feed_rows.size():
		var row: Label = _feed_rows[i]
		if i == 0 and _feed.is_empty():
			row.text = idle_text
			row.add_theme_color_override("font_color", UiKit.MUTED)
			row.visible = true
		elif i < _feed.size():
			var entry: Dictionary = _feed[_feed.size() - 1 - i]
			row.text = "%s  %s" % [str(entry.get("time", "0:00")), str(entry.get("text", ""))]
			row.add_theme_color_override("font_color", _moment_accent(str(entry.get("kind", ""))).lerp(Color.WHITE, 0.25) if i == 0 else Color(0.78, 0.83, 0.93))
			row.visible = true
		else:
			row.visible = false


func _set_ticker(text: String, kind: String, time_value: float) -> void:
	if _ticker_label == null:
		return
	var accent := _moment_accent(kind)
	_ticker_time.text = UiKit.format_time(time_value)
	_ticker_label.text = text
	_ticker_label.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.35))
	_ticker_style.border_color = Color(accent.r, accent.g, accent.b, 0.8)
	if _ticker_tween != null and _ticker_tween.is_valid():
		_ticker_tween.kill()
	_ticker_label.modulate = Color(1.3, 1.2, 1.0, 1.0)
	_ticker_tween = create_tween()
	_ticker_tween.tween_property(_ticker_label, "modulate", Color(1, 1, 1, 1), 0.4)


func _ticker_stats_text(snap: Dictionary) -> String:
	var wind := "BEREIT" if bool(snap.get("wind_ready", true)) else "%.1f s" % maxf(0.0, float(snap.get("wind_cooldown", 0.0)))
	return "BRANDFLECKEN %d  ·  WOLKEN %d  ·  PROTEST %d  ·  WIND %s" % [int(snap.get("brands_active", 0)), int(snap.get("clouds_active", 0)), int(snap.get("protesters", 0)), wind]


func is_streamer_active() -> bool:
	return _is_streamer


func get_feed_texts() -> Array:
	var out: Array = []
	for i in range(_feed.size() - 1, -1, -1):
		out.append(str((_feed[i] as Dictionary).get("text", "")))
	return out


func get_feed_count() -> int:
	return _feed.size()


func get_ticker_text() -> String:
	return _ticker_label.text if _ticker_label != null else ""


func is_ticker_visible() -> bool:
	return _ticker_panel != null and _ticker_panel.visible


func is_tool_panel_visible() -> bool:
	return _tool_panel != null and _tool_panel.visible


func is_chaos_panel_visible() -> bool:
	return _chaos_panel != null and _chaos_panel.visible


func is_feed_panel_visible() -> bool:
	return _feed_panel != null and _feed_panel.visible


func get_visible_feed_lines() -> Array:
	var out: Array = []
	for row in _feed_rows:
		var l: Label = row
		if l.visible:
			out.append(l.text)
	return out


func reset_for_level() -> void:
	_moment_time_left = 0.0
	_last_moment_text = ""
	_last_moment_kind = ""
	_feed.clear()
	_elapsed = 0.0
	_refresh_feed()
	if _ticker_label != null:
		_ticker_label.text = str(GameData.show_cfg().get("ticker_idle", "Bügel die Welt!"))
		_ticker_label.add_theme_color_override("font_color", UiKit.CREAM)
		_ticker_time.text = str(GameData.show_cfg().get("ticker_default_time", "0:00"))
		_ticker_stats.text = ""
	if _moment_panel != null:
		_moment_panel.visible = _is_streamer
		if _is_streamer:
			_moment_label.text = "Bereit für die nächste Falte!"
	_hide_finish_banner()
	if _progress_bar != null:
		_progress_bar.snap()
		_progress_bar.shown = 0.0
		_progress_bar.value = 0.0
	if _buttons_value != null:
		_buttons_value.text = str(SaveManager.get_buttons())
