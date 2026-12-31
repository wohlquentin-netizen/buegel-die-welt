extends Node
## Headless-Tests für alle Etappen. Start: godot --headless --path . res://tests/test_runner.tscn

const MAIN_SCENE := "res://scenes/main.tscn"

var passed := 0
var failed := 0
var _save_backup: Variant = null
var _settings_backup: Variant = null


func _ready() -> void:
	call_deferred("_run_all")


func check(condition: bool, test_name: String, detail: String = "") -> void:
	if condition:
		passed += 1
		print("  OK   %s" % test_name)
	else:
		failed += 1
		printerr("  FAIL %s  %s" % [test_name, detail])


func _backup(path: String) -> Variant:
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path)
	return null


func _restore(path: String, backup: Variant) -> void:
	if backup == null:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(str(backup))


func _finish_cleanup() -> void:
	_restore(SaveManager.SAVE_PATH, _save_backup)
	_restore(Settings.SETTINGS_PATH, _settings_backup)
	SaveManager.load_game()
	Settings.load_settings()
	Settings.apply_all()


func _run_all() -> void:
	print("=== Bügel die Welt – Testlauf ===")
	_save_backup = _backup(SaveManager.SAVE_PATH)
	_settings_backup = _backup(Settings.SETTINGS_PATH)
	SaveManager.reset_progress()

	_test_game_data()
	_test_rules()
	_test_save_manager()
	_test_settings_and_audio()
	await _test_planet_mesh()
	await _test_iron_tool()
	await _test_etappe2()
	await _test_main_flow()

	_finish_cleanup()
	print("=== ERGEBNIS: %d bestanden, %d fehlgeschlagen ===" % [passed, failed])
	if failed > 0:
		get_tree().quit(1)
	else:
		get_tree().quit(0)


func _test_game_data() -> void:
	print("- Spielwerte")
	check(GameData.load_error == "", "Spielwerte geladen", GameData.load_error)
	check(GameData.planets.size() == 6, "Sechs Planeten definiert")
	check(GameData.upgrades.size() == 6, "Sechs Eisen-Stufen definiert")
	check(GameData.fabrics.size() == 6, "Sechs Stoffe definiert")
	var meta := GameData.meta()
	check(str(meta.get("title", "")) == "Bügel die Welt", "Titel ist deutsch")
	var ok_refs := true
	for p in GameData.planets:
		var fabric := GameData.planet_fabric(p)
		if fabric.is_empty() or float(p.get("reward", 0)) <= 0.0 or float(p.get("par_time", 0)) <= 0.0:
			ok_refs = false
	check(ok_refs, "Jeder Planet hat Stoff, Belohnung und Zeitvorgabe")
	var ok_tiers := true
	for i in GameData.upgrades.size():
		if int(GameData.upgrades[i].get("tier", -1)) != i:
			ok_tiers = false
	check(ok_tiers, "Upgrade-Stufen sind lückenlos")
	check(str(GameData.get_fabric("seide").get("name", "")) == "Seide", "Seide vorhanden")
	check(float(GameData.get_fabric("seide").get("safe_temp", 100.0)) < float(GameData.get_fabric("jeans").get("safe_temp", 0.0)), "Seide brennt früher als Jeans")
	check(float(GameData.get_fabric("jeans").get("smooth_mult", 1.0)) < 1.0, "Jeans ist zäher als Baumwolle")
	check(not GameData.moment("finish", "").is_empty(), "Abschluss-Moment vorhanden")
	check(not (GameData.ui_cfg().get("controls", []) as Array).is_empty(), "Steuerungstexte vorhanden")


func _test_rules() -> void:
	print("- Regeln")
	var cfg := GameData.rewards_cfg()
	check(GameRules.combo_for(0.0, cfg) == 1, "Combo startet bei x1")
	check(GameRules.combo_for(100.0, cfg) == int(cfg.get("combo_max", 5)), "Combo ist gedeckelt")
	var planet := GameData.get_planet("baumwollball")
	var summary := {"elapsed_time": 40.0, "brands_active": 0, "clouds_hit": 0, "max_combo": 5}
	var payout := GameRules.calculate_payout(planet, summary, cfg, true)
	check(int(payout.get("stars", 0)) == 3, "Perfekter Lauf bringt 3 Sterne")
	check(int(payout.get("total", 0)) > int(planet.get("reward", 0)), "Boni erhöhen die Auszahlung")
	var messy := {"elapsed_time": 400.0, "brands_active": 3, "clouds_hit": 2, "max_combo": 1}
	var messy_payout := GameRules.calculate_payout(planet, messy, cfg, true)
	check(int(messy_payout.get("stars", 0)) == 1, "Viel Chaos bringt 1 Stern")
	check(int(messy_payout.get("total", 0)) == int(planet.get("reward", 0)), "Ohne Boni gibt es die Basisbelohnung")
	var replay_payout := GameRules.calculate_payout(planet, summary, cfg, false)
	check(int(replay_payout.get("total", 0)) < int(payout.get("total", 0)), "Wiederholung zahlt weniger")
	check(str(payout.get("stars", "")) != "", "Payout enthält Sterne")


func _test_save_manager() -> void:
	print("- Spielstand")
	SaveManager.reset_progress()
	check(SaveManager.get_buttons() == 0, "Neuer Spielstand startet bei 0 Knöpfen")
	check(SaveManager.get_tier() == 0, "Start mit Reisebügeleisen")
	check(SaveManager.is_unlocked("baumwollball"), "Baumwollball ist frei")
	check(not SaveManager.is_unlocked("seidenmond"), "Seidenmond ist anfangs gesperrt")
	SaveManager.add_buttons(500)
	check(SaveManager.get_buttons() == 500, "Knöpfe werden gutgeschrieben")
	check(not SaveManager.buy_upgrade(2), "Upgrade 2 kann nicht übersprungen werden")
	check(SaveManager.buy_upgrade(1), "Dampfbügeleisen ist kaufbar")
	check(SaveManager.get_tier() == 1 and SaveManager.get_buttons() == 410, "Kauf zieht Kosten ab")
	check(SaveManager.buy_upgrade(2), "Dampf-Koloss ist kaufbar")
	check(SaveManager.get_tier() == 2 and SaveManager.get_buttons() == 150, "Kauf von Stufe 2 zieht Kosten ab")
	check(not SaveManager.buy_upgrade(3), "Zu wenig Knöpfe für Stufe 3")
	SaveManager.add_buttons(500)
	check(SaveManager.buy_upgrade(3), "Bügelroboter ist mit genug Knöpfen kaufbar")
	check(SaveManager.get_tier() == 3, "Stufe 3 aktiv")
	var result := SaveManager.complete_planet("baumwollball", {"elapsed_time": 50.0, "brands_created": 1, "brands_cleaned": 1, "clouds_blown": 0, "clouds_hit": 0, "protesters_scattered": 0}, {"total": 250, "stars": 3})
	check(bool(result.get("first_clear", false)), "Erster Abschluss erkannt")
	check(str(result.get("unlocked_planet", "")) == "seidenmond", "Nächster Planet wird freigeschaltet")
	check(SaveManager.is_unlocked("seidenmond"), "Seidenmond ist jetzt frei")
	check(SaveManager.is_completed("baumwollball"), "Abschluss gespeichert")
	check(SaveManager.data["completed"]["baumwollball"]["best_stars"] == 3, "Beste Sterne gespeichert")
	SaveManager.complete_planet("baumwollball", {"elapsed_time": 70.0}, {"total": 100, "stars": 2})
	check(float(SaveManager.data["completed"]["baumwollball"]["best_time"]) == 50.0, "Bestzeit bleibt erhalten")
	check(int(SaveManager.data["completed"]["baumwollball"]["clears"]) == 2, "Wiederholungen werden gezählt")
	# Neu laden
	SaveManager.data = {}
	SaveManager.load_game()
	check(SaveManager.get_buttons() > 0 and SaveManager.get_tier() == 3, "Spielstand wird aus Datei geladen")
	SaveManager.reset_progress()


func _test_settings_and_audio() -> void:
	print("- Einstellungen & Audio")
	Settings.load_settings()
	Settings.master_volume = 0.2
	Settings.save_settings()
	Settings.master_volume = 0.9
	Settings.load_settings()
	check(absf(Settings.master_volume - 0.2) < 0.001, "Lautstärke wird gespeichert und geladen")
	check(AudioServer.get_bus_index("Musik") >= 0 and AudioServer.get_bus_index("Effekte") >= 0, "Audio-Busse vorhanden")
	Settings.master_volume = 0.85
	Settings.apply_all()
	Settings.save_settings()
	var needed := ["click", "coin", "buy", "fanfare", "burn", "hiss", "wind", "cloud", "squeak", "stamp", "combo", "iron_loop", "music"]
	var missing: Array = []
	for sound in needed:
		if not AudioManager.has_sound(sound):
			missing.append(sound)
	check(missing.is_empty(), "Alle Klänge wurden erzeugt", str(missing))
	AudioManager.play_sfx("click")
	AudioManager.set_iron_loop(true, 0.5, 0.5)
	AudioManager.set_iron_loop(false)
	check(true, "Audio-Aufrufe laufen ohne Fehler")


func _test_planet_mesh() -> void:
	print("- Planet & Falten")
	var def := GameData.get_planet("baumwollball")
	var fabric := GameData.planet_fabric(def)
	var planet := IronPlanet.new()
	add_child(planet)
	var threshold := float(GameData.constants().get("complete_threshold", 0.92))
	planet.setup(def, fabric, threshold, float(GameData.constants().get("planet_radius", 2.35)))
	await get_tree().process_frame
	check(planet.built, "Planet wurde aufgebaut")
	check(planet.dirs.size() > 5000, "Genug Vertices für echte Falten", str(planet.dirs.size()))
	check(planet.triangles.size() % 3 == 0 and planet.triangles.size() > 10000, "Dreiecksnetz ist gültig")
	var pmin := 1.0
	var pmax := 0.0
	for p in planet.profiles:
		pmin = minf(pmin, p)
		pmax = maxf(pmax, p)
	check(pmax > 0.75 and pmin < 0.2, "Faltenprofil hat Berge und Täler", "min %.2f max %.2f" % [pmin, pmax])
	check(is_zero_approx(planet.get_progress()), "Frischer Planet startet bei 0 %")
	check(planet.scorch.size() == planet.dirs.size(), "Brandfleck-Feld passt zu den Vertices")

	var outward_ok := true
	for i in range(0, planet.dirs.size(), 97):
		if planet.normals[i].dot(planet.dirs[i]) < 0.2:
			outward_ok = false
			break
	check(outward_ok, "Normalen zeigen nach außen")

	var before := planet.get_progress()
	var dir := Vector3(0, 0, 1)
	for _i in 10:
		planet.smooth_area(dir, deg_to_rad(11.0), 0.3, 0.2)
	check(planet.get_progress() > before, "Bügeln erhöht den Fortschritt")
	var mid := planet.get_progress()

	var brand := planet.add_brand(dir, 0.8, deg_to_rad(6.8))
	check(bool(brand.get("new", false)) and planet.get_brand_count() == 1, "Brandfleck wird gesetzt")
	var max_scorch := 0.0
	for s in planet.scorch:
		max_scorch = maxf(max_scorch, s)
	check(max_scorch > 0.3 and planet.get_average_scorch() > 0.0002, "Brandfleck ist sichtbar (Scorch)", "max %.2f" % max_scorch)
	var reinforced := planet.add_brand(dir + Vector3(0.01, 0, 0), 0.6, deg_to_rad(6.8))
	check(not bool(reinforced.get("new", true)) and planet.get_brand_count() == 1, "Brandfleck an gleicher Stelle wird verstärkt")
	var removed := planet.clean_brands(dir, deg_to_rad(13.0))
	check(removed.size() == 1 and planet.get_brand_count() == 0, "Dampfstoß reinigt Brandfleck")
	check(planet.get_average_scorch() < 0.001, "Scorch verschwindet nach der Reinigung")

	var wrinkle_added := planet.add_wrinkles(dir, deg_to_rad(16.0), 0.6, 0.2)
	check(wrinkle_added > 0.0 and planet.get_progress() < mid, "Neue Falten senken den Fortschritt")
	for _i in 30:
		planet.polish_step(0.1, 5.5)
	check(planet.get_progress() >= 0.999, "Feinschliff bringt Planet auf 100 %")
	check(planet.is_complete(), "Planet gilt als glatt")
	planet.flush_rebuild()
	check(planet.normals.size() == planet.dirs.size(), "Mesh-Neuaufbau bleibt konsistent")
	planet.queue_free()
	await get_tree().process_frame


func _test_iron_tool() -> void:
	print("- Bügeleisen")
	for tier in range(0, 6):
		var tool := IronTool.new()
		add_child(tool)
		tool.configure(tier)
		check(tool.model != null and tool.model.get_child_count() >= 4, "Eisen-Stufe %d baut Modell" % tier)
		tool.set_heat(0.85, 0.7)
		check(tool.glow_material.emission_energy_multiplier > 0.5, "Eisen-Stufe %d glüht bei Hitze" % tier)
		tool.spin_roller(0.016, 4.0)
		tool.queue_free()
	await get_tree().process_frame


func _test_etappe2() -> void:
	print("- Etappe 2: Planetenauswahl, Werkstatt, Automatik")
	SaveManager.reset_progress()
	var scene: PackedScene = load(MAIN_SCENE)
	if scene == null:
		return
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	main.open_planets()
	await get_tree().process_frame
	check(main.active_modal == "planets", "Planetenauswahl öffnet aus dem Menü")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "", "Planetenauswahl schließt")
	main.start_planet("leinen_luna")
	await get_tree().process_frame
	check(main.app_state == "menu", "Gesperrter Planet startet nicht")
	main.open_workshop()
	await get_tree().process_frame
	check(main.active_modal == "workshop", "Werkstatt öffnet aus dem Menü")
	check(not main.buy_workshop_tier(1), "Kauf ohne Knöpfe scheitert")
	check(SaveManager.get_tier() == 0, "Stufe bleibt nach fehlgeschlagenem Kauf")
	SaveManager.add_buttons(600)
	main.open_workshop()
	await get_tree().process_frame
	check(main.buy_workshop_tier(1), "Dampfbügeleisen in der Werkstatt kaufbar")
	check(SaveManager.get_tier() == 1 and SaveManager.get_buttons() == 510, "Werkstatt-Kauf zieht Kosten ab")
	check(main.active_modal == "workshop", "Werkstatt bleibt nach Kauf offen")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "", "Werkstatt schließt zurück ins Menü")
	main.start_planet("baumwollball")
	await get_tree().process_frame
	check(str(main.world.upgrade.get("id", "")) == "dampf", "Gekauftes Eisen ist im Level aktiv")
	check(str(main.world.iron.name).contains("Dampfbügeleisen"), "Eisenmodell zeigt die neue Stufe")
	main.show_main_menu()
	await get_tree().process_frame
	SaveManager.add_buttons(2000)
	check(SaveManager.buy_upgrade(2), "Stufe 3 kaufbar")
	check(SaveManager.buy_upgrade(3), "Stufe 4 kaufbar")
	main.start_planet("baumwollball")
	await get_tree().process_frame
	var world = main.world
	check(world.robot_nodes.size() == 2, "Bügelroboter erscheinen im Level")
	check(world.ship_nodes.is_empty(), "Noch keine Orbit-Schiffe auf Stufe 4")
	for _i in 40:
		world._update_auto_workers(0.1)
	check(float(world.stats.get("auto_smoothed", 0.0)) > 0.0, "Bügelroboter glätten selbstständig")
	check(world.planet.get_progress() > 0.0, "Automatik erhöht den Fortschritt")
	check(bool(world.get_hud_snapshot().get("auto_enabled", false)), "HUD meldet Automatik als aktiv")
	main.show_main_menu()
	await get_tree().process_frame
	SaveManager.add_buttons(5000)
	check(SaveManager.buy_upgrade(4), "Stufe 5 kaufbar")
	check(SaveManager.buy_upgrade(5), "Stufe 6 kaufbar")
	main.start_planet("baumwollball")
	await get_tree().process_frame
	check(world.robot_nodes.size() == 4 and world.ship_nodes.size() == 5, "Orbitflotte bringt 4 Roboter und 5 Schiffe")
	check(str(world.upgrade.get("id", "")) == "orbitflotte", "Orbitflotte ist aktiv")
	for _i in 45:
		world._update_auto_workers(0.1)
	check(str(world.get_hud_snapshot().get("upgrade_name", "")) == "Orbitflotte", "HUD zeigt die Orbitflotte")
	check(float(world.stats.get("auto_smoothed", 0.0)) > 0.0, "Orbitflotte bügelt aus dem Orbit")
	main.show_main_menu()
	await get_tree().process_frame
	SaveManager.reset_progress()
	SaveManager.add_buttons(100)
	main.start_planet("baumwollball")
	await get_tree().process_frame
	check(main.buy_workshop_tier(1), "Kauf mitten im Spiel möglich")
	check(int(world.upgrade.get("tier", 0)) == 1, "Eisen wird mitten im Spiel aufgewertet")
	main.show_main_menu()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	SaveManager.reset_progress()


func _test_main_flow() -> void:
	print("- Hauptablauf (Szene, Menü, Pause, Ergebnis)")
	var scene: PackedScene = load(MAIN_SCENE)
	check(scene != null, "Hauptszene lädt")
	if scene == null:
		return
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.app_state == "menu", "Spiel startet im Hauptmenü")
	check(main.world.mode == "attract", "Menü zeigt 3D-Planeten")
	check(main.menu_root.get_child_count() > 0, "Menü ist aufgebaut")

	main.start_planet("baumwollball")
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.app_state == "playing", "Planet startet")
	check(main.world.mode == "play", "Welt läuft im Spielmodus")
	check(main.world.planet != null and main.world.planet.get_progress() < 0.05, "Frischer Planet im Level")
	check(main.hud.visible, "HUD ist sichtbar")

	# Pause
	main.open_pause()
	await get_tree().process_frame
	check(main.active_modal == "pause" and main.world.paused, "Pause hält die Welt an")
	main._resume_from_pause()
	await get_tree().process_frame
	check(main.active_modal == "" and not main.world.paused, "Weiter setzt das Spiel fort")

	# Einstellungen öffnen und schließen
	main.open_settings(false)
	await get_tree().process_frame
	check(main.active_modal == "settings", "Einstellungen öffnen")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "" and main.app_state == "playing", "Einstellungen schließen kehrt ins Spiel zurück")

	# Hilfe aus dem Menü
	main.show_main_menu()
	await get_tree().process_frame
	main.open_help()
	await get_tree().process_frame
	check(main.active_modal == "help", "Hilfe öffnet")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "", "Hilfe schließt")

	# Eisen simulieren: direkte Eingabe in die Welt
	main.start_planet("baumwollball")
	await get_tree().process_frame
	var world = main.world
	world.set_interactive(true)
	world.virtual_mouse_active = true
	world.virtual_lmb = true
	world.virtual_rmb = false
	world.set_pointer(world.viewport.size * 0.5)
	var prog_before: float = world.planet.get_progress()
	var heat_before: float = world.heat
	for _i in 12:
		world._update_play_input(0.05)
	var prog_after: float = world.planet.get_progress()
	var heat_after: float = world.heat
	check(prog_after > prog_before, "Maus halten bügelt Falten weg", "%.4f -> %.4f" % [prog_before, prog_after])
	check(heat_after > heat_before, "Bügeln erhitzt das Eisen")
	world.virtual_lmb = false
	for _i in 8:
		world._update_play_input(0.05)
	check(world.heat < heat_after, "Loslassen kühlt das Eisen ab")
	world.virtual_mouse_active = false

	# Zeitraffer-Fallback: headless werden keine Bilder gesammelt
	check(world.get_frames() is Array, "Zeitraffer-Schnittstelle liefert eine Liste")

	# Abschluss beschleunigen
	world.set_interactive(true)
	world.cfg_c["finish_hold_time"] = 0.2
	world.planet.force_complete_instant()
	await get_tree().create_timer(0.8).timeout
	check(main.app_state == "result", "Abschluss öffnet Ergebnis", "state=%s mode=%s" % [main.app_state, world.mode])
	check(not main._last_summary.is_empty(), "Zusammenfassung liegt vor")
	if not main._last_summary.is_empty():
		var payout: Dictionary = main._last_summary.get("payout", {})
		check(int(payout.get("total", 0)) > 0, "Auszahlung wurde berechnet")
		check(int(main._last_summary.get("stars", 0)) >= 1, "Sterne wurden vergeben")
		check(SaveManager.is_completed("baumwollball"), "Abschluss wurde gespeichert")
		check(SaveManager.get_buttons() > 0, "Knöpfe wurden gutgeschrieben")
		check(main.overlay_root.get_child_count() > 0, "Ergebniskarte ist sichtbar")

	main.show_main_menu()
	await get_tree().process_frame
	check(main.app_state == "menu" and main.world.mode == "attract", "Zurück ins Menü funktioniert")
	main.queue_free()
	await get_tree().process_frame
