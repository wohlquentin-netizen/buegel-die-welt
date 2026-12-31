class_name UiKit
extends RefCounted
## Gestaltungshelfer für ein einheitliches, comicartiges UI.

const BG_DEEP := Color(0.031, 0.051, 0.133, 1.0)
const BG_MID := Color(0.063, 0.102, 0.239, 1.0)
const PANEL := Color(0.09, 0.149, 0.322, 0.95)
const PANEL_LIGHT := Color(0.141, 0.216, 0.412, 0.94)
const PANEL_SOLID := Color(0.067, 0.11, 0.251, 0.98)
const INK := Color(0.043, 0.071, 0.188, 1.0)
const INK_SOFT := Color(0.294, 0.345, 0.478, 1.0)
const CREAM := Color(1.0, 0.957, 0.863, 1.0)
const MUTED := Color(0.663, 0.718, 0.851, 1.0)
const CORAL := Color(1.0, 0.42, 0.341, 1.0)
const CORAL_HOVER := Color(1.0, 0.533, 0.471, 1.0)
const CORAL_PRESSED := Color(0.851, 0.29, 0.231, 1.0)
const YELLOW := Color(1.0, 0.82, 0.4, 1.0)
const YELLOW_HOVER := Color(1.0, 0.878, 0.561, 1.0)
const YELLOW_PRESSED := Color(0.86, 0.66, 0.25, 1.0)
const MINT := Color(0.239, 0.863, 0.592, 1.0)
const MINT_HOVER := Color(0.42, 0.91, 0.682, 1.0)
const MINT_PRESSED := Color(0.16, 0.69, 0.455, 1.0)
const SKY := Color(0.345, 0.769, 1.0, 1.0)
const SKY_HOVER := Color(0.52, 0.84, 1.0, 1.0)
const SKY_PRESSED := Color(0.22, 0.59, 0.82, 1.0)
const LILAC := Color(0.659, 0.545, 1.0, 1.0)
const DANGER := Color(1.0, 0.278, 0.341, 1.0)
const DANGER_HOVER := Color(1.0, 0.45, 0.5, 1.0)
const DANGER_PRESSED := Color(0.8, 0.18, 0.24, 1.0)

const FONT_TITLE_PATH := "res://assets/fonts/Bangers-Regular.ttf"
const FONT_BODY_PATH := "res://assets/fonts/VarelaRound-Regular.ttf"
const TEXT_SCALE_LARGE := 1.15


static func scaled_font_size(base_size: int, large: bool) -> int:
	if not large:
		return base_size
	return int(round(float(base_size) * TEXT_SCALE_LARGE))


static func apply_text_scale(root: Node, large: bool) -> void:
	if root == null:
		return
	if root is Control and (root as Control).has_meta("base_fs"):
		var base_size := int((root as Control).get_meta("base_fs"))
		(root as Control).add_theme_font_size_override("font_size", scaled_font_size(base_size, large))
	for child in root.get_children():
		apply_text_scale(child, large)


static func title_font() -> Font:
	if ResourceLoader.exists(FONT_TITLE_PATH):
		var res: Resource = load(FONT_TITLE_PATH)
		if res is Font:
			return res
	return ThemeDB.fallback_font


static func body_font() -> Font:
	if ResourceLoader.exists(FONT_BODY_PATH):
		var res: Resource = load(FONT_BODY_PATH)
		if res is Font:
			return res
	return ThemeDB.fallback_font


static func sfx(sound: String, pitch: float = 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var am := tree.root.get_node_or_null("AudioManager")
	if am != null and am.has_method("play_sfx"):
		am.call("play_sfx", sound, pitch)


static func _click_sound(sound: String) -> void:
	sfx(sound)


static func style_box(bg: Color, radius: int = 18, border: Color = Color(0, 0, 0, 0), border_width: int = 0, pad_x: int = 20, pad_y: int = 10, shadow_size: int = 0, shadow_offset_y: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	if border_width > 0:
		sb.border_color = border
		sb.border_width_left = border_width
		sb.border_width_right = border_width
		sb.border_width_top = border_width
		sb.border_width_bottom = border_width
	if shadow_size > 0:
		sb.shadow_color = Color(0.01, 0.02, 0.06, 0.45)
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0, shadow_offset_y)
	return sb


static func make_button(text: String, kind: String = "primary", min_size: Vector2 = Vector2(280, 56), font_size: int = 24, sound: String = "click") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", body_font())
	b.add_theme_font_size_override("font_size", font_size)
	b.set_meta("base_fs", font_size)

	var bg := CORAL
	var hover := CORAL_HOVER
	var pressed := CORAL_PRESSED
	var text_color := CREAM
	var border_color := Color(1, 1, 1, 0.14)
	var border_width := 0
	var shadow := 7

	match kind:
		"secondary":
			bg = Color(0.13, 0.2, 0.42, 0.94)
			hover = Color(0.18, 0.27, 0.54, 0.98)
			pressed = Color(0.09, 0.14, 0.32, 0.98)
			text_color = CREAM
			border_color = Color(0.48, 0.63, 0.98, 0.55)
			border_width = 2
			shadow = 5
		"yellow":
			bg = YELLOW
			hover = YELLOW_HOVER
			pressed = YELLOW_PRESSED
			text_color = INK
			shadow = 6
		"mint":
			bg = MINT
			hover = MINT_HOVER
			pressed = MINT_PRESSED
			text_color = INK
			shadow = 6
		"sky":
			bg = SKY
			hover = SKY_HOVER
			pressed = SKY_PRESSED
			text_color = INK
			shadow = 6
		"danger":
			bg = DANGER
			hover = DANGER_HOVER
			pressed = DANGER_PRESSED
			text_color = CREAM
			shadow = 5
		"paper":
			bg = CREAM
			hover = Color(1, 1, 1, 1)
			pressed = Color(0.9, 0.84, 0.72, 1)
			text_color = INK
			border_color = Color(0.07, 0.1, 0.22, 0.18)
			border_width = 2
			shadow = 5
		"ghost":
			bg = Color(1, 1, 1, 0.04)
			hover = Color(1, 1, 1, 0.12)
			pressed = Color(1, 1, 1, 0.02)
			text_color = CREAM
			border_color = Color(1, 1, 1, 0.12)
			border_width = 1
			shadow = 0
		_:
			pass

	b.add_theme_stylebox_override("normal", style_box(bg, 16, border_color, border_width, 20, 10, shadow, 4 if shadow > 0 else 0))
	b.add_theme_stylebox_override("hover", style_box(hover, 16, border_color, border_width, 20, 10, maxi(1, shadow - 1), 2 if shadow > 0 else 0))
	b.add_theme_stylebox_override("pressed", style_box(pressed, 16, border_color, border_width, 20, 10, 0, 0))
	var focus_style := style_box(Color(0, 0, 0, 0), 18, YELLOW, 3, 20, 10, 0, 0)
	focus_style.expand_margin_left = 3
	focus_style.expand_margin_right = 3
	focus_style.expand_margin_top = 3
	focus_style.expand_margin_bottom = 3
	b.add_theme_stylebox_override("focus", focus_style)
	b.add_theme_stylebox_override("disabled", style_box(Color(0.16, 0.21, 0.35, 0.85), 16, Color(0.27, 0.33, 0.5, 0.7), 2, 20, 10, 0, 0))
	b.add_theme_color_override("font_color", text_color)
	b.add_theme_color_override("font_hover_color", text_color)
	b.add_theme_color_override("font_pressed_color", text_color)
	b.add_theme_color_override("font_focus_color", text_color)
	b.add_theme_color_override("font_disabled_color", Color(0.51, 0.58, 0.74, 1.0))
	b.pressed.connect(_click_sound.bind(sound))
	return b


static func make_label(text: String, font_size: int = 20, color: Color = CREAM, font_kind: String = "body", align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false, outline: int = 0, outline_color: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", title_font() if font_kind == "title" else body_font())
	l.add_theme_font_size_override("font_size", font_size)
	l.set_meta("base_fs", font_size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align as HorizontalAlignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", outline_color)
	return l


static func make_title(text: String, font_size: int = 52, color: Color = CREAM, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 10, outline_color: Color = INK) -> Label:
	var l := make_label(text, font_size, color, "title", align, false, outline, outline_color)
	return l


static func make_panel(kind: String = "panel") -> PanelContainer:
	var p := PanelContainer.new()
	match kind:
		"paper":
			p.add_theme_stylebox_override("panel", style_box(CREAM, 26, Color(0.07, 0.1, 0.22, 0.22), 3, 26, 22, 18, 8))
		"chip":
			p.add_theme_stylebox_override("panel", style_box(Color(0.08, 0.13, 0.3, 0.88), 999, Color(1, 1, 1, 0.12), 1, 14, 5, 0, 0))
		"chip_warm":
			p.add_theme_stylebox_override("panel", style_box(Color(1.0, 0.82, 0.4, 0.96), 999, Color(0.43, 0.28, 0.05, 0.25), 2, 14, 5, 0, 0))
		"soft":
			p.add_theme_stylebox_override("panel", style_box(PANEL_LIGHT, 20, Color(0.5, 0.64, 0.98, 0.28), 1, 20, 16, 8, 4))
		"header":
			p.add_theme_stylebox_override("panel", style_box(Color(0.08, 0.13, 0.3, 0.96), 22, Color(0.5, 0.64, 0.98, 0.25), 2, 26, 14, 12, 5))
		_:
			p.add_theme_stylebox_override("panel", style_box(PANEL, 24, Color(0.5, 0.64, 0.98, 0.25), 2, 24, 20, 16, 6))
	return p


static func make_chip(text: String, bg: Color = Color(0.08, 0.13, 0.3, 0.9), fg: Color = CREAM, font_size: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", style_box(bg, 999, Color(1, 1, 1, 0.16), 1, 14, 5, 0, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := make_label(text, font_size, fg, "body", HORIZONTAL_ALIGNMENT_CENTER)
	p.add_child(l)
	return p


static func make_divider(color: Color = Color(1, 1, 1, 0.12), height: int = 2) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func make_spacer(width: float = 0.0, height: float = 0.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func make_backdrop(alpha: float = 0.78) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.035, 0.09, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r


static func make_margin(left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


static func make_hbox(separation: int = 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", separation)
	return h


static func make_vbox(separation: int = 12) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", separation)
	return v


static func clear_children(node: Node) -> void:
	while node.get_child_count() > 0:
		var child := node.get_child(0)
		node.remove_child(child)
		child.queue_free()


static func format_time(seconds: float) -> String:
	var total := maxi(0, int(floor(seconds)))
	var mins := int(total / 60)
	var secs := total % 60
	return "%d:%02d" % [mins, secs]


static func format_number(value: int) -> String:
	var negative := value < 0
	var s := str(absi(value))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3, 3) + out
		s = s.substr(0, s.length() - 3)
	out = s + out
	return ("-" if negative else "") + out


static func percent_text(value: float) -> String:
	return "%d %%" % int(round(clampf(value, 0.0, 1.0) * 100.0))


static func color_from_hex(hex: String, fallback: Color = CREAM) -> Color:
	if hex == "":
		return fallback
	return Color.from_string(hex, fallback)


static func make_slider(min_value: float, max_value: float, step: float, value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = min_value
	s.max_value = max_value
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(240, 32)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_ALL

	var track := style_box(Color(0.05, 0.08, 0.19, 0.9), 8, Color(1, 1, 1, 0.12), 1, 4, 5, 0, 0)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := style_box(SKY, 8, Color(0, 0, 0, 0), 0, 4, 5, 0, 0)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", _circle_texture(24, CREAM))
	s.add_theme_icon_override("grabber_highlight", _circle_texture(26, YELLOW))
	s.add_theme_icon_override("grabber_disabled", _circle_texture(22, MUTED))
	return s


static func _circle_texture(size: int, color: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := Vector2(size * 0.5, size * 0.5)
	var r := size * 0.46
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(c)
			var a := clampf((r - d) / 1.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, a))
	return ImageTexture.create_from_image(img)
