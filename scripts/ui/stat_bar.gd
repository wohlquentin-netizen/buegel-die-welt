class_name StatBar
extends Control
## Runde Fortschritts-/Temperaturleiste mit optionaler Markierung.

var value := 0.0
var shown := 0.0
var fill_color := UiKit.MINT
var fill_color_b := UiKit.SKY
var bg_color := Color(0.04, 0.07, 0.17, 0.92)
var border_color := Color(1, 1, 1, 0.12)
var marker := -1.0
var marker_color := Color(1, 1, 1, 0.95)
var corner_radius := 9
var use_gradient := false
var flash := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size.y <= 1.0:
		custom_minimum_size = Vector2(160, 18)
	set_process(true)


func set_bar_value(v: float, marker_value: float = -2.0) -> void:
	var nv := clampf(v, 0.0, 1.0)
	if not is_equal_approx(nv, value):
		value = nv
	if marker_value > -2.0:
		marker = marker_value
	queue_redraw()


func snap() -> void:
	shown = value
	queue_redraw()


func set_colors(a: Color, b: Color = Color(0, 0, 0, 0), gradient: bool = false) -> void:
	if a != fill_color or (gradient and b != fill_color_b) or gradient != use_gradient:
		fill_color = a
		fill_color_b = b if b.a > 0.0 else a
		use_gradient = gradient
		queue_redraw()


func _process(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 2.5)
	if absf(shown - value) > 0.0004:
		shown = lerpf(shown, value, clampf(delta * 11.0, 0.0, 1.0))
		if absf(shown - value) < 0.0006:
			shown = value
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return
	var r := mini(corner_radius, int(h * 0.5))
	draw_style_box(UiKit.style_box(bg_color, r, border_color, 1, 0, 0, 0, 0), Rect2(Vector2.ZERO, Vector2(w, h)))

	var fill_w := shown * w
	if fill_w > 0.5:
		fill_w = clampf(fill_w, minf(2.0 * r, w), w)
		if use_gradient and fill_color_b != fill_color:
			var steps := 18
			var step_w := fill_w / float(steps)
			for i in steps:
				var t := float(i) / float(maxi(1, steps - 1))
				var col := fill_color.lerp(fill_color_b, t)
				# Die äußeren Segmente werden leicht beschnitten, damit es rund wirkt.
				var inset_top := 0.0
				var inset_bottom := 0.0
				var x0 := step_w * float(i)
				var x1 := x0 + step_w + 1.0
				if i == 0:
					inset_top = h * 0.28
					inset_bottom = h * 0.28
				elif i == 1:
					inset_top = h * 0.08
					inset_bottom = h * 0.08
				if i == steps - 1:
					inset_top = maxf(inset_top, h * 0.28)
					inset_bottom = maxf(inset_bottom, h * 0.28)
				elif i == steps - 2:
					inset_top = maxf(inset_top, h * 0.08)
					inset_bottom = maxf(inset_bottom, h * 0.08)
				draw_rect(Rect2(x0, inset_top + 1.0, x1 - x0, h - inset_top - inset_bottom - 2.0), col, true)
		else:
			draw_style_box(UiKit.style_box(fill_color, r, Color(0, 0, 0, 0), 0, 0, 0, 0, 0), Rect2(0, 0, fill_w, h))
		# Glanzstreifen oben
		var shine_w := maxf(0.0, minf(fill_w - 12.0, w - 12.0))
		if shine_w > 4.0:
			draw_style_box(UiKit.style_box(Color(1, 1, 1, 0.18), maxi(1, r - 4), Color(0, 0, 0, 0), 0, 0, 0, 0, 0), Rect2(6.0, 3.0, shine_w, maxf(2.0, h * 0.22)))
		if flash > 0.01:
			draw_style_box(UiKit.style_box(Color(1, 1, 1, 0.25 * flash), r, Color(0, 0, 0, 0), 0, 0, 0, 0, 0), Rect2(0, 0, fill_w, h))

	if marker >= 0.0 and marker <= 1.0:
		var mx := marker * w
		draw_line(Vector2(mx, -3.0), Vector2(mx, h + 3.0), Color(0.03, 0.05, 0.13, 0.9), 4.0)
		draw_line(Vector2(mx, -3.0), Vector2(mx, h + 3.0), marker_color, 2.2)
