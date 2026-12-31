class_name StarsRow
extends Control
## Drei Sterne für das Bügel-Zeugnis. Selbst gezeichnet, damit keine Schriftzeichen fehlen.

var stars := 0
var max_stars := 3
var star_size := 38.0
var gap := 8.0
var pop_index := -1
var pop := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size.x <= 1.0:
		custom_minimum_size = Vector2(max_stars * star_size + (max_stars - 1) * gap + 4.0, star_size + 4.0)


func set_stars(value: int) -> void:
	stars = clampi(value, 0, max_stars)
	queue_redraw()


func snap() -> void:
	pop = 0.0
	queue_redraw()


func animate_in() -> void:
	pop = 1.0
	set_process(true)


func _process(delta: float) -> void:
	if pop > 0.0:
		pop = maxf(0.0, pop - delta * 1.8)
		queue_redraw()


func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var angle := -PI * 0.5 + float(i) * PI / 5.0
		var r := outer if i % 2 == 0 else inner
		pts.append(center + Vector2(cos(angle), sin(angle)) * r)
	return pts


func _draw() -> void:
	var total_w := float(max_stars) * star_size + float(max_stars - 1) * gap
	var start_x := (size.x - total_w) * 0.5
	for i in max_stars:
		var center := Vector2(start_x + float(i) * (star_size + gap) + star_size * 0.5, size.y * 0.5)
		var outer := star_size * 0.5
		if i < stars and pop > 0.0:
			outer *= 1.0 + 0.22 * sin(pop * PI)
		var pts := _star_points(center, outer, outer * 0.46)
		if i < stars:
			draw_colored_polygon(pts, UiKit.YELLOW)
			var closed := pts.duplicate()
			closed.append(pts[0])
			draw_polyline(closed, UiKit.INK, 3.0, true)
		else:
			draw_colored_polygon(pts, Color(0.12, 0.17, 0.34, 0.95))
			var closed_empty := pts.duplicate()
			closed_empty.append(pts[0])
			draw_polyline(closed_empty, Color(1, 1, 1, 0.22), 2.0, true)
