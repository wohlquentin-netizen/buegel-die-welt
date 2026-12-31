class_name MenuScreens
extends RefCounted
## Planetenauswahl und Werkstatt. Baut die Overlays; die Aktionen liegen im Main-Skript.


static func _panel_header(v: VBoxContainer, title: String, subtitle: String, chip_text: String, main: Node, chip_bg: Color = Color(0.42, 0.25, 0.1, 0.92), chip_fg: Color = UiKit.YELLOW) -> void:
	var head := UiKit.make_hbox(12)
	v.add_child(head)
	var titles := UiKit.make_vbox(0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	titles.add_child(UiKit.make_title(title, 44, UiKit.CREAM, HORIZONTAL_ALIGNMENT_LEFT, 7))
	titles.add_child(UiKit.make_label(subtitle, 15, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true))
	if chip_text != "":
		var chip := UiKit.make_chip(chip_text, chip_bg, chip_fg, 15)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(chip)
	var close_x := UiKit.make_button("X", "ghost", Vector2(46, 46), 20)
	close_x.pressed.connect(Callable(main, "close_modal"))
	head.add_child(close_x)


static func build_planet_select(center: CenterContainer, main: Node) -> void:
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(880, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(9)
	panel.add_child(v)
	_panel_header(v, "PLANET WÄHLEN", "Sechs Stoffe, sechs Charaktere. Jeder Planet will anders gebügelt werden.", "KNÖPFE: %s" % UiKit.format_number(SaveManager.get_buttons()), main)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)

	var planets: Array = GameData.planets
	for i in planets.size():
		var p: Dictionary = planets[i]
		var id := str(p.get("id", ""))
		var unlocked := SaveManager.is_unlocked(id)
		var fab := GameData.planet_fabric(p)
		var comp := SaveManager.get_completed(id)
		var accent := UiKit.color_from_hex(str(p.get("accent", "#ffd166")), UiKit.YELLOW)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.09, 0.15, 0.32, 0.96), 18, Color(accent.r, accent.g, accent.b, 0.5 if unlocked else 0.14), 2, 14, 10, 0, 0))
		grid.add_child(card)
		var cv := UiKit.make_vbox(4)
		card.add_child(cv)

		var top := UiKit.make_hbox(8)
		cv.add_child(top)
		var name_l := UiKit.make_title(str(p.get("name", "")).to_upper(), 25, UiKit.CREAM if unlocked else UiKit.MUTED, HORIZONTAL_ALIGNMENT_LEFT, 6)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		top.add_child(name_l)
		top.add_child(UiKit.make_chip("STUFE %d" % int(p.get("difficulty", 1)), Color(0.13, 0.2, 0.43, 0.95), UiKit.SKY if unlocked else UiKit.MUTED, 12))

		var info := "Stoff: %s  ·  Belohnung +%s" % [str(fab.get("name", "")), UiKit.format_number(int(p.get("reward", 0)))]
		cv.add_child(UiKit.make_label(info, 14, accent if unlocked else UiKit.MUTED, "body"))
		var tag := UiKit.make_label(str(p.get("tagline", "")), 14, UiKit.CREAM if unlocked else UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
		tag.custom_minimum_size = Vector2(0, 38)
		cv.add_child(tag)

		var foot := UiKit.make_hbox(8)
		cv.add_child(foot)
		if comp.is_empty():
			var none := UiKit.make_label("Noch nicht gebügelt", 13, UiKit.MUTED, "body")
			none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			foot.add_child(none)
		else:
			var stars := StarsRow.new()
			stars.max_stars = 3
			stars.star_size = 18.0
			stars.gap = 3.0
			stars.custom_minimum_size = Vector2(66, 22)
			foot.add_child(stars)
			stars.set_stars(int(comp.get("best_stars", 1)))
			var rec := UiKit.make_label("Bestzeit %s  ·  %d×" % [UiKit.format_time(float(comp.get("best_time", 0.0))), int(comp.get("clears", 1))], 13, UiKit.MUTED, "body")
			rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			foot.add_child(rec)

		if unlocked:
			var go := UiKit.make_button("BÜGELN", "primary" if comp.is_empty() else "mint", Vector2(122, 38), 16)
			go.pressed.connect(func() -> void: main.call("start_planet", id))
			foot.add_child(go)
		else:
			var prev_name := ""
			if i > 0:
				prev_name = str((planets[i - 1] as Dictionary).get("name", ""))
			var locked_btn := UiKit.make_button("GESPERRT", "ghost", Vector2(122, 38), 14)
			locked_btn.disabled = true
			locked_btn.tooltip_text = "Schließe zuerst %s ab." % prev_name
			foot.add_child(locked_btn)

	var hint := UiKit.make_label("Tipp: Jeder abgeschlossene Planet schaltet den nächsten frei. Sterne gibt es für sauberes, schnelles Bügeln ohne Brandflecken und Dampfwolken.", 13, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	v.add_child(hint)


static func _stat_line(parent: VBoxContainer, text: String) -> void:
	var row := UiKit.make_hbox(8)
	parent.add_child(row)
	var dot := Panel.new()
	dot.custom_minimum_size = Vector2(9, 9)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.add_theme_stylebox_override("panel", UiKit.style_box(UiKit.SKY, 5, Color(0, 0, 0, 0), 0, 0, 0, 0, 0))
	row.add_child(dot)
	row.add_child(UiKit.make_label(text, 15, UiKit.CREAM, "body"))


static func build_workshop(center: CenterContainer, main: Node, selected_tier: int) -> void:
	var panel := UiKit.make_panel("panel")
	panel.custom_minimum_size = Vector2(900, 0)
	center.add_child(panel)
	var v := UiKit.make_vbox(10)
	panel.add_child(v)
	_panel_header(v, "WERKSTATT", "Sechs Stufen: vom Reisebügeleisen bis zur Orbitflotte. Jede Stufe wirkt sofort – auch mitten im Spiel.", "KNÖPFE: %s" % UiKit.format_number(SaveManager.get_buttons()), main)

	var body := UiKit.make_hbox(14)
	v.add_child(body)

	var list := UiKit.make_vbox(7)
	list.custom_minimum_size = Vector2(300, 0)
	body.add_child(list)
	var current := SaveManager.get_tier()
	var count := GameData.upgrades.size()
	var chosen := clampi(selected_tier if selected_tier >= 0 else mini(current + 1, count - 1), 0, count - 1)
	for i in count:
		var up: Dictionary = GameData.get_upgrade(i)
		var tier_idx := i
		var text := ""
		if i < current:
			text = "GEKAUFT  ·  %s" % str(up.get("name", ""))
		elif i == current:
			text = "AKTIV  ·  %s" % str(up.get("name", ""))
		else:
			text = "%d  %s  ·  %s" % [i + 1, str(up.get("name", "")), UiKit.format_number(int(up.get("cost", 0)))]
		var kind := "sky" if i == chosen else "secondary"
		var b := UiKit.make_button(text, kind, Vector2(300, 44), 15)
		if i < current:
			b.add_theme_color_override("font_color", UiKit.MINT)
			b.add_theme_color_override("font_hover_color", UiKit.MINT)
		b.pressed.connect(func() -> void: main.call("open_workshop", tier_idx))
		list.add_child(b)
	var balance := UiKit.make_label("Nächste Stufe: %s" % (str(GameData.get_upgrade(current + 1).get("name", "—")) if current < count - 1 else "Du hast alles!"), 13, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	list.add_child(balance)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", UiKit.style_box(Color(0.06, 0.1, 0.24, 0.9), 18, Color(0.55, 0.67, 0.98, 0.28), 1, 18, 14, 0, 0))
	body.add_child(detail_panel)
	var dv := UiKit.make_vbox(7)
	detail_panel.add_child(dv)

	var up_sel: Dictionary = GameData.get_upgrade(chosen)
	var owned := chosen <= current
	var active := chosen == current
	dv.add_child(UiKit.make_label("STUFE %d VON %d" % [chosen + 1, count], 13, UiKit.SKY, "body"))
	dv.add_child(UiKit.make_title(str(up_sel.get("name", "")).to_upper(), 34, UiKit.CREAM if owned else UiKit.YELLOW, HORIZONTAL_ALIGNMENT_LEFT, 6))
	var tag_l := UiKit.make_label(str(up_sel.get("tagline", "")), 16, UiKit.YELLOW, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	dv.add_child(tag_l)
	var desc_l := UiKit.make_label(str(up_sel.get("description", "")), 14, UiKit.CREAM, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
	desc_l.custom_minimum_size = Vector2(0, 80)
	dv.add_child(desc_l)
	dv.add_child(UiKit.make_divider(Color(1, 1, 1, 0.1), 1))
	var stats: Array = up_sel.get("stats", [])
	var stats_grid := GridContainer.new()
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 18)
	stats_grid.add_theme_constant_override("v_separation", 4)
	dv.add_child(stats_grid)
	for s in stats:
		var sl := UiKit.make_label("•  %s" % str(s), 15, UiKit.MINT, "body")
		sl.custom_minimum_size = Vector2(200, 0)
		stats_grid.add_child(sl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(spacer)

	var cost := int(up_sel.get("cost", 0))
	var buy_row := UiKit.make_hbox(10)
	dv.add_child(buy_row)
	if active:
		buy_row.add_child(UiKit.make_chip("AKTIV IM EINSATZ", Color(0.1, 0.3, 0.25, 0.95), UiKit.MINT, 15))
	elif owned:
		buy_row.add_child(UiKit.make_chip("BEREITS GEKAUFT", Color(0.1, 0.3, 0.25, 0.95), UiKit.MINT, 15))
	elif chosen == current + 1:
		var affordable := SaveManager.get_buttons() >= cost
		var buy_btn := UiKit.make_button("KAUFEN  ·  %s KNÖPFE" % UiKit.format_number(cost) if affordable else "ZU WENIG KNÖPFE (%s)" % UiKit.format_number(cost), "primary" if affordable else "ghost", Vector2(300, 50), 19)
		buy_btn.disabled = not affordable
		buy_btn.pressed.connect(func() -> void: main.call("buy_workshop_tier", chosen))
		buy_row.add_child(buy_btn)
	else:
		var lock_l := UiKit.make_label("Erst Stufe %d kaufen: %s" % [chosen, str(GameData.get_upgrade(chosen - 1).get("name", ""))], 14, UiKit.MUTED, "body", HORIZONTAL_ALIGNMENT_LEFT, true)
		lock_l.custom_minimum_size = Vector2(300, 0)
		buy_row.add_child(lock_l)

	var foot := UiKit.make_hbox(10)
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	var done_btn := UiKit.make_button("FERTIG", "primary", Vector2(190, 46), 20)
	done_btn.pressed.connect(Callable(main, "close_modal"))
	foot.add_child(done_btn)
	done_btn.grab_focus()
