class_name CertificateCard
extends RefCounted
## „Bügel-Zeugnis“: Abschlusskarte mit Sternen, Werten, Vorher/Nachher-Zeitraffer und PNG-Export.

const KIND := "buegel-zeugnis"


static func paper_cell(title: String, value: String, accent: Color = UiKit.INK) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.94, 0.88, 0.76, 0.9), 14, Color(0.07, 0.1, 0.22, 0.12), 1, 14, 8, 0, 0))
	var v := UiKit.make_vbox(1)
	cell.add_child(v)
	v.add_child(UiKit.make_label(title, 12, UiKit.INK_SOFT, "body"))
	var val := UiKit.make_label(value, 21, accent, "body", HORIZONTAL_ALIGNMENT_LEFT, false, 0)
	val.clip_text = true
	val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(val)
	return cell


static func payout_breakdown(payout: Dictionary) -> String:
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


static func build_card(summary: Dictionary, frames_data: Dictionary, actions: Dictionary = {}) -> PanelContainer:
	var show := GameData.show_cfg()
	var planet_id := str(summary.get("planet_id", ""))
	var planet := GameData.get_planet(planet_id)
	var payout: Dictionary = summary.get("payout", {})
	var save_result: Dictionary = summary.get("save_result", {})
	var stars := int(summary.get("stars", 1))

	var panel := UiKit.make_panel("paper")
	panel.name = "BuegelZeugnis"
	panel.set_meta("certificate_kind", KIND)
	panel.custom_minimum_size = Vector2(int(show.get("certificate_width", 1040)), 0)
	var margin := UiKit.make_margin(26, 16, 26, 16)
	panel.add_child(margin)
	var v := UiKit.make_vbox(7)
	margin.add_child(v)

	# Kopf: Titel, Planet, Note, Sterne
	var head := UiKit.make_hbox(16)
	v.add_child(head)
	var titles := UiKit.make_vbox(1)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var chip_wrap := HBoxContainer.new()
	chip_wrap.add_theme_constant_override("separation", 0)
	titles.add_child(chip_wrap)
	chip_wrap.add_child(UiKit.make_chip("BÜGEL-ZEUGNIS  ·  ETAPPE %d" % int(GameData.meta().get("etappe", 1)), UiKit.INK, UiKit.CREAM, 13))
	titles.add_child(UiKit.make_title("GLATT!", 54, UiKit.CORAL, HORIZONTAL_ALIGNMENT_LEFT, 0))
	titles.add_child(UiKit.make_label("%s  ·  %s" % [str(planet.get("name", "")), GameData.get_grade_title(stars)], 22, UiKit.INK, "body", HORIZONTAL_ALIGNMENT_LEFT, false, 0))
	titles.add_child(UiKit.make_label(str(planet.get("complete_quip", "")), 14, UiKit.INK_SOFT, "body", HORIZONTAL_ALIGNMENT_LEFT, true, 0))

	var star_box := UiKit.make_vbox(2)
	star_box.size_flags_horizontal = Control.SIZE_SHRINK_END
	star_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(star_box)
	var stars_row := StarsRow.new()
	stars_row.star_size = 40.0
	stars_row.custom_minimum_size = Vector2(148, 46)
	stars_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	star_box.add_child(stars_row)
	stars_row.set_stars(stars)
	if not actions.is_empty():
		stars_row.animate_in()
	star_box.add_child(UiKit.make_label("%d VON %d STERNEN" % [stars, int(GameData.rewards_cfg().get("max_stars", 3))], 12, UiKit.INK_SOFT, "body", HORIZONTAL_ALIGNMENT_CENTER, false, 0))

	v.add_child(UiKit.make_divider(Color(0.07, 0.1, 0.22, 0.14), 2))

	# Mitte: Werte und Auszahlung links, Zeitraffer rechts
	var mid := UiKit.make_hbox(14)
	v.add_child(mid)
	var left := UiKit.make_vbox(7)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(left)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	var time_text := UiKit.format_time(float(summary.get("elapsed_time", 0.0)))
	if bool(save_result.get("new_best", false)):
		time_text += "  ·  Rekord!"
	grid.add_child(paper_cell("ZEIT", time_text))
	grid.add_child(paper_cell("BESTE COMBO", "x%d" % int(summary.get("max_combo", 1)), UiKit.CORAL))
	grid.add_child(paper_cell("BRANDFLECKEN", "%d aktiv  ·  %d neu" % [int(summary.get("brands_active", 0)), int(summary.get("brands_created", 0))], UiKit.CORAL if int(summary.get("brands_active", 0)) > 0 else UiKit.INK))
	grid.add_child(paper_cell("EINGELAUFEN", "%d %%" % int(round(float(summary.get("shrink_pct", 0.0)) * 100.0))))
	left.add_child(paper_cell("DAMPFWOLKEN", "%d abgewehrt  ·  %d eingeschlagen" % [int(summary.get("clouds_blown", 0)), int(summary.get("clouds_hit", 0))]))

	var pay_panel := PanelContainer.new()
	pay_panel.add_theme_stylebox_override("panel", UiKit.style_box(UiKit.INK, 16, Color(1.0, 0.82, 0.4, 0.25), 2, 16, 9, 8, 4))
	left.add_child(pay_panel)
	var pay_h := UiKit.make_hbox(10)
	pay_panel.add_child(pay_h)
	var pay_info := UiKit.make_vbox(1)
	pay_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay_h.add_child(pay_info)
	pay_info.add_child(UiKit.make_label("AUSZAHLUNG", 12, UiKit.MUTED, "body"))
	var breakdown_label := UiKit.make_label(payout_breakdown(payout), 11, Color(0.8, 0.85, 0.95), "body")
	breakdown_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pay_info.add_child(breakdown_label)
	var pay_value := UiKit.make_title("+%d KNÖPFE" % int(payout.get("total", 0)), 30, UiKit.YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, 5)
	pay_h.add_child(pay_value)

	var lapse_panel := PanelContainer.new()
	lapse_panel.custom_minimum_size = Vector2(424, 0)
	lapse_panel.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.9, 0.84, 0.72, 0.92), 18, Color(0.07, 0.1, 0.22, 0.14), 1, 12, 10, 0, 0))
	mid.add_child(lapse_panel)
	var lapse := TimelapseView.new()
	lapse.name = "Zeitraffer"
	lapse_panel.add_child(lapse)
	lapse.setup(frames_data)
	panel.set_meta("timelapse_view", lapse)

	# Fuß: Aktionen (nicht auf der Export-Kopie)
	if not actions.is_empty():
		v.add_child(UiKit.make_spacer(0, 1))
		var foot := UiKit.make_hbox(8)
		foot.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(foot)
		var again_btn := UiKit.make_button("NOCHMAL BÜGELN", "secondary", Vector2(206, 44), 17)
		if actions.has("on_again"):
			again_btn.pressed.connect(actions["on_again"])
		foot.add_child(again_btn)
		var shop_btn := UiKit.make_button("WERKSTATT", "yellow", Vector2(154, 44), 17)
		if actions.has("on_workshop"):
			shop_btn.pressed.connect(actions["on_workshop"])
		foot.add_child(shop_btn)
		var export_btn := UiKit.make_button("ZEUGNIS ALS PNG", "sky", Vector2(206, 44), 17)
		if actions.has("on_export"):
			export_btn.pressed.connect(actions["on_export"])
		foot.add_child(export_btn)
		var menu_btn := UiKit.make_button("HAUPTMENÜ", "primary", Vector2(172, 44), 17)
		if actions.has("on_menu"):
			menu_btn.pressed.connect(actions["on_menu"])
		foot.add_child(menu_btn)
		var status := UiKit.make_label("", 12, UiKit.INK_SOFT, "body", HORIZONTAL_ALIGNMENT_CENTER, false, 0)
		status.clip_text = true
		status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(status)
		panel.set_meta("again_button", again_btn)
		panel.set_meta("export_button", export_btn)
		panel.set_meta("status_label", status)
	return panel


static func default_export_path(planet_id: String) -> String:
	var show := GameData.show_cfg()
	return "user://%s/%s_%s.png" % [str(show.get("certificate_export_folder", "zeugnisse")), str(show.get("certificate_file_prefix", "buegel-zeugnis")), planet_id]


static func export_png(summary: Dictionary, frames_data: Dictionary, path: String) -> Dictionary:
	var cfg_w := int(GameData.show_cfg().get("certificate_width", 1040))
	var cfg_h := int(GameData.show_cfg().get("certificate_height", 640))
	var used_fallback := false
	var img: Image = null
	var tree := Engine.get_main_loop() as SceneTree
	if DisplayServer.get_name() != "headless" and tree != null:
		var vp := SubViewport.new()
		vp.size = Vector2i(cfg_w, cfg_h)
		vp.transparent_bg = false
		vp.disable_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		tree.root.add_child(vp)
		var card := build_card(summary, frames_data, {})
		vp.add_child(card)
		card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await tree.process_frame
		await tree.process_frame
		var natural_h := int(card.get_combined_minimum_size().y)
		if natural_h >= 240 and natural_h != vp.size.y:
			vp.size = Vector2i(cfg_w, natural_h)
			await tree.process_frame
		await RenderingServer.frame_post_draw
		var tex := vp.get_texture()
		if tex != null:
			var shot := tex.get_image()
			if shot != null and not shot.is_empty():
				img = shot
		vp.queue_free()
	if img == null:
		used_fallback = true
		img = build_fallback_image(summary, frames_data, cfg_w, cfg_h)
	var abs_path := ProjectSettings.globalize_path(path)
	var dir_path := abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var err := img.save_png(abs_path)
	return {
		"ok": err == OK,
		"path": path,
		"abs_path": abs_path,
		"fallback": used_fallback,
		"width": img.get_width(),
		"height": img.get_height()
	}


static func build_fallback_image(summary: Dictionary, frames_data: Dictionary, w: int, h: int) -> Image:
	# Grafischer Notfall-Export ohne Schrift (Headless/Tests): Papier, Sterne, Zeitraffer-Bilder.
	var img := Image.create(maxi(320, w), maxi(240, h), false, Image.FORMAT_RGBA8)
	var cw := img.get_width()
	var ch := img.get_height()
	img.fill(Color(0.957, 0.925, 0.847, 1.0))
	img.fill_rect(Rect2i(0, 0, cw, 92), Color(0.043, 0.071, 0.188, 1.0))
	img.fill_rect(Rect2i(0, 92, cw, 8), Color(1.0, 0.42, 0.341, 1.0))
	var stars := clampi(int(summary.get("stars", 1)), 0, 3)
	for i in stars:
		_fill_circle(img, Vector2i(cw - 54 - i * 54, 46), 18, Color(1.0, 0.82, 0.4, 1.0))
	var frames: Array = frames_data.get("frames", [])
	var tex_before: Texture2D = frames[0] if frames.size() > 0 and frames[0] is Texture2D else null
	var tex_after: Texture2D = frames[frames.size() - 1] if frames.size() > 1 and frames[frames.size() - 1] is Texture2D else null
	var frame_size := Vector2i(212, 120)
	var x0 := cw - 30 - frame_size.x * 2 - 12
	var y0 := 138
	img.fill_rect(Rect2i(x0 - 6, y0 - 6, frame_size.x * 2 + 24, frame_size.y + 12), Color(0.9, 0.84, 0.72, 1.0))
	_paste_frame(img, tex_before, Rect2i(x0, y0, frame_size.x, frame_size.y))
	_paste_frame(img, tex_after, Rect2i(x0 + frame_size.x + 12, y0, frame_size.x, frame_size.y))
	# Wertebalken links
	for i in 4:
		img.fill_rect(Rect2i(40, 150 + i * 54, 430, 42), Color(0.94, 0.88, 0.76, 0.95))
	# Auszahlung
	img.fill_rect(Rect2i(40, ch - 128, cw - 80, 52), Color(0.043, 0.071, 0.188, 0.94))
	img.fill_rect(Rect2i(40, ch - 128, 14, 52), Color(1.0, 0.82, 0.4, 1.0))
	# Fußleiste
	img.fill_rect(Rect2i(40, ch - 56, cw - 80, 30), Color(1.0, 0.42, 0.341, 0.85))
	return img


static func _paste_frame(img: Image, tex: Texture2D, rect: Rect2i) -> void:
	if tex == null:
		return
	var src := tex.get_image()
	if src == null or src.is_empty():
		return
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	src.resize(rect.size.x, rect.size.y, Image.INTERPOLATE_BILINEAR)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, rect.size), rect.position)


static func _fill_circle(img: Image, center: Vector2i, radius: int, color: Color) -> void:
	var x0 := maxi(0, center.x - radius)
	var x1 := mini(img.get_width() - 1, center.x + radius)
	var y0 := maxi(0, center.y - radius)
	var y1 := mini(img.get_height() - 1, center.y + radius)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := x - center.x
			var dy := y - center.y
			if dx * dx + dy * dy <= radius * radius:
				img.set_pixel(x, y, color)
