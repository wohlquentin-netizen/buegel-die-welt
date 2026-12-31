class_name Timelapse
extends RefCounted
## Zeitraffer: echte Zwischenbilder aus der 3D-Welt oder ein prozeduraler Fallback.
## Der Fallback greift, wenn keine oder zu wenige Aufnahmen vorliegen (z. B. Headless-Testlauf).

static var _fallback_cache: Dictionary = {}


static func collect_frames(frames: Array, cfg: Dictionary, planet_color: Color) -> Dictionary:
	var real: Array = []
	for f in frames:
		if f is Texture2D:
			real.append(f)
	if real.size() >= 2:
		return {"frames": real, "is_fallback": false}
	var fb := build_fallback_frames(cfg, planet_color)
	return {"frames": fb, "is_fallback": true}


static func build_fallback_frames(cfg: Dictionary, planet_color: Color = Color(0.35, 0.72, 1.0)) -> Array:
	var w := int(cfg.get("fallback_width", 280))
	var h := int(cfg.get("fallback_height", 158))
	var before_s := clampf(float(cfg.get("fallback_before_smooth", 0.06)), 0.0, 1.0)
	var after_s := clampf(float(cfg.get("fallback_after_smooth", 1.0)), 0.0, 1.0)
	var key := "%d_%d_%s" % [w, h, planet_color.to_html(false)]
	if _fallback_cache.has(key):
		return (_fallback_cache[key] as Array).duplicate()
	var before_img := make_fallback_image(w, h, before_s, planet_color)
	var after_img := make_fallback_image(w, h, after_s, planet_color)
	var out: Array = [ImageTexture.create_from_image(before_img), ImageTexture.create_from_image(after_img)]
	_fallback_cache[key] = out
	return out.duplicate()


static func make_fallback_image(w: int, h: int, smoothness: float, planet_color: Color) -> Image:
	var img := Image.create(maxi(8, w), maxi(8, h), false, Image.FORMAT_RGBA8)
	var cw := float(img.get_width())
	var ch := float(img.get_height())
	var cx := cw * 0.5
	var cy := ch * 0.52
	var r := ch * 0.34
	var wrinkles := 1.0 - smoothness
	var base := planet_color.lightened(0.12)
	for y in img.get_height():
		var fy := float(y)
		for x in img.get_width():
			var fx := float(x)
			var t := fy / ch
			var col := Color(0.02 + 0.03 * t, 0.035 + 0.055 * t, 0.11 + 0.16 * t, 1.0)
			# Ein paar Sterne im Hintergrund
			if ((x * 73 + y * 151) % 389) == 0:
				col = Color(0.85, 0.9, 1.0, 1.0)
			var dx := (fx - cx) / r
			var dy := (fy - cy) / r
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var edge := 1.0 + wrinkles * 0.24 * (0.5 * sin(ang * 7.0) + 0.3 * sin(ang * 11.0 + 1.7) + 0.2 * sin(ang * 17.0))
			if d < edge:
				var shade := clampf(0.5 + 0.55 * (1.0 - d / maxf(0.05, edge)), 0.0, 1.0)
				var wr := wrinkles * 0.34 * (0.5 + 0.5 * sin(ang * 9.0 + d * 15.0))
				var c := base * (0.55 + 0.6 * shade)
				c = c.lerp(Color(0.06, 0.09, 0.22, 1.0), wr)
				c.a = 1.0
				col = c
			elif d < edge + 0.07:
				var glow := 1.0 - (d - edge) / 0.07
				col = col.lerp(Color(planet_color.r, planet_color.g, planet_color.b, 1.0), 0.35 * glow)
			img.set_pixel(x, y, col)
	return img
