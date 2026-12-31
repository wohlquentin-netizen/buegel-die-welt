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
	await _test_etappe3()
	await _test_etappe4()
	await _test_etappe5()
	await _test_etappe6()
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


func _test_etappe3() -> void:
	print("- Etappe 3: Brandflecken, Dampfwolken, Wind, Protest")
	SaveManager.reset_progress()
	check(int(GameData.meta().get("etappe", 0)) >= 3, "Spielwerte stehen auf Etappe 3 oder höher")
	var chaos := GameData.chaos_cfg()
	check(int(chaos.get("protesters_count", 0)) >= 4, "Protestierer-Anzahl ist konfiguriert")
	check(float(chaos.get("cloud_start_delay", 0.0)) > 0.0, "Wolken-Startverzögerung ist konfiguriert")
	var scene: PackedScene = load(MAIN_SCENE)
	if scene == null:
		check(false, "Hauptszene lädt für Etappe 3")
		return
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	main.start_planet("baumwollball")
	await get_tree().process_frame
	var world = main.world
	check(world.chaos_enabled, "Chaos ist aktiv")
	var snap: Dictionary = world.get_hud_snapshot()
	check(bool(snap.get("chaos_enabled", false)), "HUD meldet Chaos als aktiv")
	check(int(snap.get("protesters", 0)) == int(chaos.get("protesters_count", 6)), "Protestierende stehen auf dem Planeten")
	check(bool(snap.get("wind_ready", false)), "Windböe ist am Anfang bereit")
	main.hud.update_snapshot(snap)
	check(main.hud._chaos_panel.visible, "Chaos-Anzeige ist sichtbar")

	# Brandflecken durch Überhitzen
	world.set_interactive(true)
	world.has_hit = true
	world.hit_dir = Vector3(0.2, 0.9, 0.4).normalized()
	var safe: float = world._safe_temp()
	world.brand_risk = 0.0
	for _i in 40:
		world.heat = safe + 32.0
		var before_brands: int = int(world.planet.get_brand_count())
		world._update_chaos_hot(0.05, true, false, safe, 100.0)
		if world.planet.get_brand_count() > before_brands:
			break
	check(world.planet.get_brand_count() >= 1, "Überhitzen setzt einen Brandfleck")
	check(int(world.stats.get("brands_created", 0)) >= 1, "Brandfleck wird gezählt")
	check(str(world._last_moment.get("kind", "")) == "brand_new", "Moment für neuen Brandfleck erscheint", str(world._last_moment))
	world.brand_risk = 0.8
	world._update_chaos_hot(0.2, false, false, safe, 100.0)
	check(world.brand_risk < 0.8, "Brandrisiko kühlt ohne Überhitzen ab")

	# Reinigung mit Dampfstoß
	var brand_dir: Vector3 = world.planet.brands[0]["dir"]
	world.hit_dir = brand_dir
	var risk_before_spray: float = world.brand_risk
	world._moment_cooldowns.erase("brand_cleaned")
	world._update_chaos_hot(0.05, false, true, safe, 100.0)
	check(world.planet.get_brand_count() == 0, "Dampfstoß reinigt den Brandfleck")
	check(int(world.stats.get("brands_cleaned", 0)) >= 1, "Reinigung wird gezählt")
	check(str(world._last_moment.get("kind", "")) == "brand_cleaned", "Moment für gereinigten Fleck erscheint", str(world._last_moment))
	check(world.brand_risk < risk_before_spray, "Dampfstoß senkt das Brandrisiko")

	# Dampfwolke: Anflug, Warnung, Einschlag mit Falten und Schrumpfen
	var smooth_dir := Vector3(0.3, 0.2, 0.9).normalized()
	for _i in 12:
		world.planet.smooth_area(smooth_dir, deg_to_rad(12.0), 0.35, 0.25)
	var prog_before: float = world.planet.get_progress()
	var scale_before: float = world.planet.scale.x
	check(prog_before > 0.0, "Testfläche wurde vor dem Wolken-Test geglättet", str(prog_before))
	world._spawn_cloud()
	check(world.clouds.size() == 1, "Dampfwolke wird gestartet")
	check(int(world.stats.get("clouds_spawned", 0)) == 1, "Wolke wird gezählt")
	var cloud_dir: Vector3 = world.clouds[0]["dir"]
	check(cloud_dir.angle_to(smooth_dir) < deg_to_rad(22.0), "Dampfwolke zielt auf geglättete Stelle", "%.1f Grad" % rad_to_deg(cloud_dir.angle_to(smooth_dir)))
	world.clouds[0]["t"] = 0.7
	check(bool(world.get_hud_snapshot().get("clouds_warning", false)), "HUD warnt vor naher Dampfwolke")
	for _i in 30:
		world._update_clouds(0.5)
		if world.clouds.is_empty():
			break
	check(world.clouds.is_empty(), "Dampfwolke schlägt ein")
	check(int(world.stats.get("clouds_hit", 0)) == 1, "Wolken-Einschlag wird gezählt")
	check(absf(world.planet.scale.x - maxf(0.85, scale_before - 0.03)) < 0.001, "Planet läuft durch Wolke ein", str(world.planet.scale.x))
	check(world.planet.get_progress() < prog_before, "Wolke drückt neue Falten in den Planeten", "%.4f -> %.4f" % [prog_before, world.planet.get_progress()])
	check(str(world._last_moment.get("kind", "")) == "cloud_hit", "Moment für Wolken-Einschlag erscheint", str(world._last_moment))

	# Windböe pustet Wolke weg
	world._moment_cooldowns.erase("cloud_hit")
	world._spawn_cloud()
	check(world.clouds.size() == 1, "Zweite Dampfwolke ist unterwegs")
	world.request_wind()
	check(world.clouds.is_empty(), "Windböe pustet die Dampfwolke weg")
	check(int(world.stats.get("clouds_blown", 0)) == 1, "Weggepustete Wolke wird gezählt")
	check(str(world._last_moment.get("kind", "")) == "cloud_wind", "Moment für Windböe erscheint", str(world._last_moment))
	check(not bool(world.get_hud_snapshot().get("wind_ready", true)), "Windböe lädt nach")
	world.request_wind()
	check(int(world.stats.get("clouds_blown", 0)) == 1, "Windböe ist während der Abklingzeit gesperrt")
	for _i in 8:
		world._update_chaos(0.5)
	check(bool(world.get_hud_snapshot().get("wind_ready", false)), "Windböe ist nach der Abklingzeit wieder bereit")
	world._moment_cooldowns.erase("no_cloud")
	world.request_wind()
	check(str(world._last_moment.get("kind", "")) == "no_cloud", "Windböe ohne Wolke meldet sich", str(world._last_moment))
	for _i in 8:
		world._update_chaos(0.5)

	# Dampfstoß wehrt Wolke ab
	world._spawn_cloud()
	world.spraying = true
	world.has_hit = true
	world.hit_dir = world.clouds[0]["dir"]
	world._update_clouds(0.05)
	check(world.clouds.is_empty(), "Dampfstoß lässt Dampfwolke platzen")
	check(int(world.stats.get("clouds_blown", 0)) == 2, "Abgewehrte Wolke wird gezählt")
	world.spraying = false

	# Protestierende: Spruch und Flucht
	check(not world.protesters.is_empty(), "Protestierende sind unterwegs")
	var prot: Dictionary = world.protesters[0]
	world._moment_cooldowns.erase("protest_line")
	world._protest_speak_timer = 0.0
	world._update_protest_speech(0.05)
	check(str(world._last_moment.get("kind", "")) == "protest_line", "Protestierer rufen einen Spruch", str(world._last_moment))
	check(str(world._last_moment.get("text", "")).contains("„"), "Spruch wird in den Moment eingebaut")
	var scatter_before := int(world.stats.get("protesters_scattered", 0))
	world.pressing = true
	world.has_hit = true
	world.hit_dir = prot["dir"]
	world._moment_cooldowns.erase("protest_scare")
	world._update_protesters(0.1)
	check(str(prot.get("state", "")) == "scatter", "Bügeln verscheucht Protestierende")
	check(int(world.stats.get("protesters_scattered", 0)) == scatter_before + 1, "Flucht wird gezählt")
	check(str(world._last_moment.get("kind", "")) == "protest_scare", "Moment für verscheuchte Proteste erscheint", str(world._last_moment))
	world.pressing = false
	for _i in 25:
		world._update_protesters(0.1)
	check(str(prot.get("state", "walk")) == "walk", "Protestierende kehren nach der Flucht zurück")
	main.hud.update_snapshot(world.get_hud_snapshot())
	check(main.hud._chaos_brands_value.text == "0", "HUD zeigt saubere Brandflecken-Anzahl")
	check(main.hud._chaos_clouds_value.text == "0", "HUD zeigt keine aktive Dampfwolke")
	main.show_main_menu()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	SaveManager.reset_progress()


func _test_etappe4() -> void:
	print("- Etappe 4: Ereignis-Feed, Zeitraffer, Bügel-Zeugnis, Streamer-Ansicht")
	SaveManager.reset_progress()
	Settings.set_streamer_mode(false)
	check(int(GameData.meta().get("etappe", 0)) >= 4, "Spielwerte stehen auf Etappe 4 oder höher")
	var show := GameData.show_cfg()
	check(int(show.get("feed_max", 0)) >= 3 and int(show.get("feed_lines", 0)) >= 2, "Feed-Größen sind konfiguriert")
	check(int(show.get("certificate_width", 0)) >= 800, "Zeugnis-Breite ist konfiguriert")

	# Zeitraffer-Fallback ohne echte Aufnahmen
	var fb: Array = Timelapse.build_fallback_frames(GameData.timelapse_cfg(), Color(0.35, 0.72, 1.0))
	check(fb.size() == 2 and fb[0] is Texture2D and fb[1] is Texture2D, "Zeitraffer-Fallback liefert zwei Bilder")
	var img_a: Image = (fb[0] as Texture2D).get_image()
	var img_b: Image = (fb[1] as Texture2D).get_image()
	check(img_a != null and not img_a.is_empty() and img_a.get_width() == int(GameData.timelapse_cfg().get("fallback_width", 280)), "Vorher-Bild hat gültige Größe")
	check(img_a.get_data() != img_b.get_data(), "Vorher- und Nachher-Bild unterscheiden sich")
	check(bool(Timelapse.collect_frames([], GameData.timelapse_cfg(), Color(0.35, 0.72, 1.0)).get("is_fallback", false)), "Ohne Aufnahmen nutzt der Zeitraffer den Fallback")

	var scene: PackedScene = load(MAIN_SCENE)
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	main.start_planet("baumwollball")
	await get_tree().process_frame
	await get_tree().process_frame
	var world = main.world
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		world._capture_frame()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		world._capture_frame()
	var tl: Dictionary = world.get_timelapse_frames()
	var tl_frames: Array = tl.get("frames", [])
	check(tl_frames.size() >= 2, "Welt liefert mindestens zwei Zeitraffer-Bilder")
	if DisplayServer.get_name() == "headless":
		check(bool(tl.get("is_fallback", false)), "Headless nutzt den Zeitraffer-Fallback")
	else:
		check(not bool(tl.get("is_fallback", true)), "Mit Renderer kommen echte Aufnahmen")

	# Ereignis-Feed im normalen Spiel
	main.hud.update_snapshot(world.get_hud_snapshot())
	check(main.hud.get_feed_count() >= 1, "Der Start-Moment landet im Ereignis-Feed", str(main.hud.get_feed_count()))
	main.hud.show_moment("Combo x3! Die Falten zittern.", "combo_up")
	var feed_texts: Array = main.hud.get_feed_texts()
	check(feed_texts.size() >= 1 and str(feed_texts[0]) == "Combo x3! Die Falten zittern.", "Neuester Moment steht oben im Feed", str(feed_texts))
	var feed_max := int(show.get("feed_max", 6))
	for i in feed_max + 4:
		main.hud.show_moment("Testmoment %d" % i, "info")
	check(main.hud.get_feed_count() == feed_max, "Feed ist auf feed_max begrenzt", str(main.hud.get_feed_count()))
	var visible_lines: Array = main.hud.get_visible_feed_lines()
	check(visible_lines.size() == int(show.get("feed_lines", 3)), "Feed zeigt die konfigurierte Zeilenzahl", str(visible_lines.size()))
	check(visible_lines.size() >= 1 and str(visible_lines[0]).contains("Testmoment"), "Feed-Zeile enthält den Momenttext", str(visible_lines))
	check(main.hud.is_feed_panel_visible(), "Ereignis-Feed ist im normalen Spiel sichtbar")
	check(not main.hud.is_ticker_visible(), "Ticker ist im normalen Spiel verborgen")

	# Streamer-Ansicht umschalten
	Settings.set_streamer_mode(true)
	main.hud.update_snapshot(world.get_hud_snapshot())
	check(main.hud.is_streamer_active(), "Streamer-Ansicht ist aktiv")
	check(main.hud.is_ticker_visible(), "Großer Ticker erscheint in der Streamer-Ansicht")
	check(not main.hud.is_tool_panel_visible(), "Eisen-Panel ist in der Streamer-Ansicht ausgeblendet")
	check(not main.hud.is_chaos_panel_visible(), "Chaos-Panel ist in der Streamer-Ansicht ausgeblendet")
	check(not main.hud.is_feed_panel_visible(), "Kleiner Feed ist in der Streamer-Ansicht ausgeblendet")
	check(main.hud.get_ticker_text() == main.hud._last_moment_text, "Ticker zeigt den letzten Moment", main.hud.get_ticker_text())
	check(main.hud._ticker_stats.text.contains("BRANDFLECKEN"), "Ticker zeigt die Live-Lage", main.hud._ticker_stats.text)
	main.hud.show_moment("WUSCH! Dampfwolke weggepustet.", "cloud_wind")
	check(main.hud.get_ticker_text() == "WUSCH! Dampfwolke weggepustet.", "Ticker übernimmt einen neuen Moment")
	check(main.hud._moment_panel.visible, "Live-Moment bleibt in der Streamer-Ansicht sichtbar")
	Settings.set_streamer_mode(false)
	main.hud.update_snapshot(world.get_hud_snapshot())
	check(not main.hud.is_streamer_active() and not main.hud.is_ticker_visible(), "Streamer-Ansicht lässt sich wieder abschalten")
	check(main.hud.is_tool_panel_visible() and main.hud.is_feed_panel_visible(), "Normale Anzeige kommt zurück")

	# Bügel-Zeugnis bauen und Zeitraffer abspielen
	var sample_summary := {
		"planet_id": "baumwollball", "elapsed_time": 42.0, "max_combo": 4,
		"brands_active": 0, "brands_created": 2, "shrink_pct": 0.0, "clouds_blown": 1, "clouds_hit": 0,
		"payout": {"base": 100, "total": 150, "stars": 3, "time_bonus": true, "clean_bonus": true, "no_cloud_bonus": true, "combo_ratio": 0.75, "replay": false},
		"save_result": {"new_best": true}, "stars": 3
	}
	var card: Control = CertificateCard.build_card(sample_summary, tl, {})
	check(card != null and card.has_meta("certificate_kind") and str(card.get_meta("certificate_kind")) == "buegel-zeugnis", "Bügel-Zeugnis-Karte wird gebaut")
	var lapse: Variant = card.get_meta("timelapse_view", null) if card != null else null
	check(lapse is TimelapseView, "Zeugnis enthält die Zeitraffer-Ansicht")
	if lapse is TimelapseView:
		var view := lapse as TimelapseView
		check(view.frame_count() >= 2, "Zeitraffer-Ansicht hat Bilder")
		view.play()
		check(view.is_playing(), "Zeitraffer lässt sich abspielen")
		for _i in view.frame_count() + 1:
			view._process(1.0)
		check(not view.is_playing() and view.get_displayed_texture() == tl_frames[tl_frames.size() - 1], "Zeitraffer endet auf dem Nachher-Bild")
	if card != null:
		card.free()

	# PNG-Export (Headless: grafischer Fallback; mit Renderer: Karte als Bild)
	var export_path := "user://zeugnisse/test-zeugnis.png"
	var abs_export := ProjectSettings.globalize_path(export_path)
	if FileAccess.file_exists(export_path):
		DirAccess.remove_absolute(abs_export)
	var res: Dictionary = await CertificateCard.export_png(sample_summary, tl, export_path)
	check(bool(res.get("ok", false)), "PNG-Export meldet Erfolg", str(res))
	check(FileAccess.file_exists(export_path), "PNG-Datei liegt auf der Festplatte")
	var saved := Image.load_from_file(abs_export)
	check(saved != null and saved.get_width() == int(show.get("certificate_width", 1040)), "Exportierte PNG hat die Zeugnis-Breite", str(saved.get_width()) if saved != null else "null")
	if DisplayServer.get_name() == "headless":
		check(bool(res.get("fallback", false)), "Headless-Export nutzt den grafischen Fallback")

	# Kompletter Abschluss mit Zeugnis und Export über den Hauptablauf
	world.set_interactive(true)
	world.cfg_c["finish_hold_time"] = 0.2
	world.planet.force_complete_instant()
	await get_tree().create_timer(0.8).timeout
	check(main.app_state == "result" and main.active_modal == "result", "Abschluss öffnet das Bügel-Zeugnis")
	check(main._certificate_card != null and main._certificate_card.has_meta("certificate_kind"), "Ergebnis-Overlay zeigt die Zeugnis-Karte")
	var res2: Dictionary = await main.export_certificate()
	check(bool(res2.get("ok", false)), "Zeugnis-Export über den Hauptablauf klappt", str(res2))
	var planet_export := CertificateCard.default_export_path("baumwollball")
	check(FileAccess.file_exists(planet_export), "Zeugnis-Datei des Planeten existiert")
	check(main._certificate_status != null and main._certificate_status.text.contains("PNG gespeichert"), "Statuszeile meldet den Export", main._certificate_status.text if main._certificate_status != null else "null")
	main.show_main_menu()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	DirAccess.remove_absolute(abs_export)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(planet_export))
	SaveManager.reset_progress()


func _aim_pointer_at_biggest_wrinkle(world) -> bool:
	var planet = world.planet
	if planet == null:
		return false
	var best_i := -1
	var best := 0.0
	var remaining: PackedFloat32Array = planet.remaining
	var weights: PackedFloat32Array = planet.weights
	for i in remaining.size():
		var v: float = remaining[i] * weights[i]
		if v > best:
			best = v
			best_i = i
	if best_i < 0:
		return false
	var d: Vector3 = planet.dirs[best_i]
	world.cam_yaw = atan2(d.x, d.z)
	world.cam_pitch = clampf(asin(clampf(d.y, -1.0, 1.0)), 0.06, 1.1)
	world._update_camera(0.0, true)
	var hit_r: float = planet.radius * planet.scale.x * (1.0 + planet.relief * 0.92 + 0.02)
	var world_pt: Vector3 = planet.to_global(d * hit_r)
	if world.camera.is_position_behind(world_pt):
		return false
	world.set_pointer(world.camera.unproject_position(world_pt))
	return true


func _simulate_full_playthrough(world, max_steps: int) -> Dictionary:
	world.interactive = true
	world.virtual_mouse_active = true
	world.virtual_lmb = false
	world.virtual_rmb = false
	var safe: float = world._safe_temp()
	var delta := 0.1
	var steps := 0
	for _i in max_steps:
		if world.mode != "play" or world.planet.is_complete():
			break
		var aimed: bool = _aim_pointer_at_biggest_wrinkle(world)
		var hot: bool = world.heat > safe * 0.9
		world.virtual_lmb = aimed and not hot
		world.virtual_rmb = aimed and hot
		world._update_play_input(delta)
		world._update_beginner_tips(delta)
		steps += 1
	world.virtual_lmb = false
	world.virtual_rmb = false
	world.virtual_mouse_active = false
	return {"steps": steps, "complete": world.planet.is_complete(), "progress": world.planet.get_progress()}


func _test_etappe5() -> void:
	print("- Etappe 5: Einstellungen, Pause, Hilfe, Tipps, Audio, kompletter Durchlauf")
	SaveManager.reset_progress()
	Settings.set_large_text(false)
	Settings.set_show_tips(true)
	Settings.set_streamer_mode(false)
	check(int(GameData.meta().get("etappe", 0)) >= 5, "Spielwerte stehen auf Etappe 5 oder höher")
	var tut_cfg := GameData.tutorial_cfg()
	check(float(tut_cfg.get("tip_dwell", 0.0)) > 0.0, "Tipp-Verweildauer ist konfiguriert")
	var audio_cfg := GameData.audio_cfg()
	check(audio_cfg.has("ambience_volume_db") and audio_cfg.has("music_paused_db"), "Klang-Regler für Kulisse und Pause sind konfiguriert")
	var help_tips: Array = GameData.ui_cfg().get("help_tips", [])
	check(help_tips.size() >= 4, "Hilfe-Tipps stehen in den Spielwerten", str(help_tips.size()))

	# Einstellungen: gespeichert, geladen, Standard
	Settings.large_text = true
	Settings.save_settings()
	Settings.large_text = false
	Settings.load_settings()
	check(Settings.large_text, "Große Schrift wird gespeichert und geladen")
	Settings.set_show_tips(false)
	Settings.load_settings()
	check(not Settings.show_tips, "Einsteiger-Tipps werden gespeichert und geladen")
	Settings.set_show_tips(true)
	Settings.set_mouse_sensitivity(9.0)
	check(absf(Settings.mouse_sensitivity - 2.2) < 0.001, "Maus-Empfindlichkeit ist gedeckelt")
	Settings.set_mouse_sensitivity(1.0)
	Settings.set_fullscreen(true)
	Settings.set_fullscreen(false)
	check(not Settings.fullscreen, "Vollbild lässt sich umschalten")
	Settings.set_large_text(true)
	Settings.reset_defaults()
	check(not Settings.large_text and Settings.show_tips and Settings.screen_shake and absf(Settings.mouse_sensitivity - 1.0) < 0.001, "Einstellungen lassen sich auf Standard zurücksetzen")
	Settings.load_settings()
	check(not Settings.large_text and Settings.show_tips, "Zurückgesetzte Einstellungen sind gespeichert")

	# Audio-Erzeugung
	var needed := ["click", "select", "pop", "coin", "buy", "combo", "fanfare", "burn", "hiss", "wind", "cloud", "squeak", "stamp", "steam", "whoosh", "deny", "pause", "resume", "tip", "iron_loop", "music", "ambience"]
	var missing: Array = []
	for sound in needed:
		if not AudioManager.has_sound(sound):
			missing.append(sound)
	check(missing.is_empty(), "Alle Klänge inklusive Pause, Tipp und Kulisse wurden erzeugt", str(missing))
	var bad_stream := ""
	for sound in needed:
		var st: AudioStream = AudioManager.get_stream(sound)
		if not (st is AudioStreamWAV) or (st as AudioStreamWAV).data.size() < 64:
			bad_stream = sound
			break
	check(bad_stream == "", "Jeder Klang hat gültige WAV-Daten", bad_stream)
	var amb: AudioStreamWAV = AudioManager.get_stream("ambience") as AudioStreamWAV
	check(amb != null and amb.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Weltraum-Kulisse läuft als Schleife")
	var mus: AudioStreamWAV = AudioManager.get_stream("music") as AudioStreamWAV
	check(mus != null and mus.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Musik läuft als Schleife")
	var tip_snd: AudioStreamWAV = AudioManager.get_stream("tip") as AudioStreamWAV
	check(tip_snd != null and tip_snd.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Tipp-Klang ist ein Einzelton")
	for sound in ["pause", "resume", "tip"]:
		AudioManager.play_sfx(sound)
	AudioManager.play_music()
	check(AudioManager.is_music_playing() and AudioManager.is_ambience_playing(), "Musik und Kulisse spielen")
	var music_db_before := float(audio_cfg.get("music_volume_db", -7.0))
	AudioManager.set_duck(true)
	check(AudioManager.is_ducked() and absf(AudioManager._music.volume_db - (music_db_before + float(audio_cfg.get("music_paused_db", -12.0)))) < 0.01, "Pause dämpft die Musik")
	AudioManager.set_duck(false)
	check(not AudioManager.is_ducked() and absf(AudioManager._music.volume_db - music_db_before) < 0.01, "Weiter hebt die Dämpfung auf")
	AudioManager.stop_music()
	check(not AudioManager.is_music_playing() and not AudioManager.is_ambience_playing(), "Musik und Kulisse lassen sich stoppen")
	AudioManager.play_music()
	check(AudioManager.is_music_playing() and AudioManager.is_ambience_playing(), "Musik und Kulisse starten wieder")

	var scene: PackedScene = load(MAIN_SCENE)
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	check(main.app_state == "menu", "Spiel startet im Menü")
	main.start_planet("baumwollball")
	await get_tree().process_frame
	await get_tree().process_frame
	var world = main.world

	# Einsteiger-Tipps
	var dwell_orig := float(world.cfg_tutorial.get("tip_dwell", 8.0))
	var wind_orig := float(world.cfg_tutorial.get("tip_wind_progress", 0.18))
	var cam_orig := float(world.cfg_tutorial.get("tip_camera_progress", 0.34))
	world.cfg_tutorial["tip_dwell"] = 0.5
	world.cfg_tutorial["tip_wind_progress"] = 0.0
	world.cfg_tutorial["tip_camera_progress"] = 0.0
	var snap: Dictionary = world.get_hud_snapshot()
	check(str(snap.get("tutorial_step", "")) == "iron" and bool(snap.get("tutorial_visible", false)), "Erster Tipp zeigt das Bügeln")
	world._first_iron_done = true
	world._update_beginner_tips(0.1)
	snap = world.get_hud_snapshot()
	check(str(snap.get("tutorial_step", "")) == "heat", "Nach dem ersten Zug kommt der Temperatur-Tipp", str(snap.get("tutorial_step", "")))
	world._update_beginner_tips(0.6)
	check(world._current_tutorial_step() == "wind", "Danach folgt der Dampfwolken-Tipp", world._current_tutorial_step())
	world._update_beginner_tips(0.6)
	check(world._current_tutorial_step() == "camera", "Danach folgt der Kamera-Tipp", world._current_tutorial_step())
	world._update_beginner_tips(0.6)
	check(bool(SaveManager.data.get("tutorial_done", false)), "Nach allen Tipps wird der Abschluss gespeichert")
	snap = world.get_hud_snapshot()
	check(not bool(snap.get("tutorial_visible", true)) and str(snap.get("tutorial_step", "x")) == "", "Tipps verschwinden nach dem Abschluss")
	var feed5: Array = main.hud.get_feed_texts()
	check(feed5.size() >= 1 and str(feed5[0]).contains("Tipps komplett"), "Abschluss der Tipps erscheint als Moment", str(feed5[0]) if feed5.size() > 0 else "leer")
	SaveManager.reset_progress()
	Settings.set_show_tips(false)
	main.start_planet("baumwollball")
	await get_tree().process_frame
	snap = main.world.get_hud_snapshot()
	check(not bool(snap.get("tutorial_visible", true)) and str(snap.get("tutorial_step", "x")) == "", "Einsteiger-Tipps lassen sich in den Einstellungen abschalten")
	Settings.set_show_tips(true)
	main.world._update_beginner_tips(0.1)
	check(bool(main.world.get_hud_snapshot().get("tutorial_visible", false)), "Eingeschaltete Tipps erscheinen wieder")
	main.world.cfg_tutorial["tip_dwell"] = dwell_orig
	main.world.cfg_tutorial["tip_wind_progress"] = wind_orig
	main.world.cfg_tutorial["tip_camera_progress"] = cam_orig
	world = main.world

	# Pause mit Tipp, Hilfe, Werkstatt-Rückkehr
	main.open_pause()
	await get_tree().process_frame
	check(main.active_modal == "pause" and world.paused, "Pause öffnet und hält die Welt an")
	check(AudioManager.is_ducked(), "Pause dämpft die Musik")
	var tip_a: String = main._pause_tip_label.text if main._pause_tip_label != null else ""
	check(tip_a != "" and (GameData.loading_tips() as Array).has(tip_a), "Pause zeigt einen Einsteiger-Tipp", tip_a)
	main._resume_from_pause()
	await get_tree().process_frame
	check(main.active_modal == "" and not world.paused and not AudioManager.is_ducked(), "Weiter setzt Spiel und Musik fort")
	main.open_pause()
	await get_tree().process_frame
	var tip_b: String = main._pause_tip_label.text if main._pause_tip_label != null else ""
	check(tip_b != "" and tip_b != tip_a, "Der Pausen-Tipp wechselt", tip_b)
	main.open_help()
	await get_tree().process_frame
	check(main.active_modal == "help" and world.paused and AudioManager.is_ducked(), "Hilfe aus der Pause hält das Spiel an")
	var expected_controls := 0
	for entry in GameData.ui_cfg().get("controls", []):
		if typeof(entry) == TYPE_ARRAY and (entry as Array).size() >= 2 and ((entry as Array).size() < 3 or int(entry[2]) <= int(GameData.meta().get("etappe", 1))):
			expected_controls += 1
	check(main._help_panel != null and int(main._help_panel.get_meta("help_controls", -1)) == expected_controls, "Hilfe zeigt alle Steuerungen", str(main._help_panel.get_meta("help_controls", -1)) if main._help_panel != null else "null")
	check(main._help_panel != null and int(main._help_panel.get_meta("help_tips", -1)) == help_tips.size(), "Hilfe zeigt alle Tipps")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "pause" and world.paused, "Hilfe schließt zurück zur Pause")
	main.open_workshop()
	await get_tree().process_frame
	check(main.active_modal == "workshop" and world.paused, "Werkstatt aus der Pause hält die Welt weiter an")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "pause" and main.app_state == "playing" and world.paused, "Werkstatt schließt zurück zur Pause")
	main._resume_from_pause()
	await get_tree().process_frame
	check(main.active_modal == "" and not world.paused, "Nach der Pause läuft es weiter")
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	main._unhandled_input(f1)
	await get_tree().process_frame
	check(main.active_modal == "help" and world.paused, "F1 öffnet die Hilfe mitten im Spiel")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "pause", "F1-Hilfe schließt zurück zur Pause")
	main.open_settings(true)
	await get_tree().process_frame
	check(main.active_modal == "settings" and world.paused and main._reset_button != null, "Einstellungen aus der Pause halten das Spiel an")
	main.close_modal()
	await get_tree().process_frame
	check(main.active_modal == "pause" and world.paused, "Einstellungen schließen zurück zur Pause")
	main._resume_from_pause()
	await get_tree().process_frame

	# Große Schrift
	var title_l: Label = main.hud._planet_title
	var base_fs := int(title_l.get_meta("base_fs", 0))
	var normal_fs := title_l.get_theme_font_size("font_size")
	Settings.set_large_text(true)
	check(base_fs > 0 and title_l.get_theme_font_size("font_size") == UiKit.scaled_font_size(base_fs, true) and title_l.get_theme_font_size("font_size") > normal_fs, "Große Schrift vergrößert die HUD-Texte")
	Settings.set_large_text(false)
	check(title_l.get_theme_font_size("font_size") == normal_fs, "Normale Schrift stellt die HUD-Texte zurück")

	# Spielstand zurücksetzen mit Sicherheitsabfrage
	main.show_main_menu()
	await get_tree().process_frame
	SaveManager.reset_progress()
	SaveManager.add_buttons(500)
	SaveManager.complete_planet("baumwollball", {"elapsed_time": 30.0}, {"total": 200, "stars": 3})
	SaveManager.buy_upgrade(1)
	check(SaveManager.has_progress() and SaveManager.get_tier() == 1 and SaveManager.is_unlocked("seidenmond"), "Testfortschritt angelegt")
	main.show_main_menu()
	await get_tree().process_frame
	main.open_settings(false)
	await get_tree().process_frame
	main.press_reset_progress()
	check(main._reset_armed and SaveManager.has_progress(), "Erster Klick fragt nur nach")
	check(main._reset_button != null and main._reset_button.text.contains("WIRKLICH"), "Warnung erscheint auf der Schaltfläche", main._reset_button.text if main._reset_button != null else "null")
	main.press_reset_progress()
	await get_tree().process_frame
	check(not SaveManager.has_progress() and SaveManager.get_buttons() == 0 and SaveManager.get_tier() == 0, "Zweiter Klick löscht den Spielstand")
	check(SaveManager.is_unlocked("baumwollball") and not SaveManager.is_unlocked("seidenmond"), "Nur der erste Planet bleibt frei")
	check(main.app_state == "menu" and main.active_modal == "settings", "Nach dem Zurücksetzen im Menü bleiben die Einstellungen offen")
	check(main._reset_button != null and main._reset_button.text == "SPIELSTAND ZURÜCKSETZEN", "Zurücksetzen-Schaltfläche ist wieder entschärft")
	var saved_after: Variant = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.SAVE_PATH))
	check(typeof(saved_after) == TYPE_DICTIONARY and int((saved_after as Dictionary).get("buttons", -1)) == 0 and ((saved_after as Dictionary).get("completed", {}) as Dictionary).is_empty(), "Zurückgesetzter Spielstand steht in der Datei")
	main.close_modal()
	await get_tree().process_frame
	check(main.app_state == "menu" and main.active_modal == "", "Einstellungen schließen im Menü")
	SaveManager.add_buttons(50)
	main.start_planet("baumwollball")
	await get_tree().process_frame
	main.open_pause()
	await get_tree().process_frame
	main.open_settings(true)
	await get_tree().process_frame
	main.press_reset_progress()
	main.press_reset_progress()
	await get_tree().process_frame
	check(main.app_state == "menu" and main.active_modal == "" and not SaveManager.has_progress(), "Zurücksetzen aus der Pause führt ins Hauptmenü")

	# Kompletter Durchlauf: virtuelles Bügeln bis 100 %, Abschluss und Zeugnis
	SaveManager.reset_progress()
	Settings.set_show_tips(true)
	main.start_planet("baumwollball")
	await get_tree().process_frame
	var run_world = main.world
	run_world.cfg_c["finish_hold_time"] = 0.3
	var run: Dictionary = _simulate_full_playthrough(run_world, 2400)
	check(bool(run.get("complete", false)), "Virtuelles Bügeln bringt den Planeten auf 100 %", str(run))
	check(int(run_world.stats.get("brands_created", -1)) == 0, "Durchlauf blieb ohne Brandflecken", str(run_world.stats.get("brands_created", -1)))
	check(bool(SaveManager.data.get("tutorial_done", false)), "Einsteiger-Tipps laufen im Durchlauf komplett durch")
	await get_tree().create_timer(1.0).timeout
	check(main.app_state == "result" and main.active_modal == "result", "Durchlauf endet im Bügel-Zeugnis", "state=%s mode=%s" % [main.app_state, run_world.mode])
	check(not main._last_summary.is_empty() and int(main._last_summary.get("stars", 0)) >= 1, "Zeugnis hat Sterne")
	check(SaveManager.is_completed("baumwollball") and SaveManager.get_buttons() > 0, "Durchlauf zahlt Knöpfe aus und wird gespeichert")
	main.show_main_menu()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	SaveManager.reset_progress()
	Settings.reset_defaults()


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


func _test_etappe6() -> void:
	print("- Etappe 6: Koop-Architektur, Steam-Adapter, finaler Stand")
	SaveManager.reset_progress()
	Settings.reset_defaults()
	SteamBridge.reset()
	Coop.reset_lobby(0, "")
	var meta := GameData.meta()
	check(int(meta.get("etappe", 0)) == 6, "Spielwerte stehen auf Etappe 6", str(meta.get("etappe", 0)))
	check(str(meta.get("version", "")) == "1.0.0", "Version ist 1.0.0", str(meta.get("version", "")))
	var coop_cfg := GameData.coop_cfg()
	check(int(coop_cfg.get("max_players", 0)) == 4, "Koop ist für vier Spieler ausgelegt")
	check(int(coop_cfg.get("protocol_version", 0)) >= 1 and int(coop_cfg.get("snapshot_version", 0)) >= 1, "Protokoll- und Snapshot-Version sind gesetzt")
	check(Coop.max_players() == 4 and Coop.protocol_version() == int(coop_cfg.get("protocol_version", 1)), "Koop meldet vier Plätze und die Protokollversion")
	check(Coop.slot_colors().size() == 4 and Coop.slot_names().size() == 4, "Vier Platzfarben und Platznamen sind konfiguriert")

	# Lobby und Plätze
	Coop.reset_lobby(1234, "baumwollball")
	check(Coop.get_slots().size() == 4 and Coop.player_count() == 0, "Lobby startet mit vier freien Plätzen")
	var all_joined := true
	for i in 4:
		if not bool(Coop.join(i, "Spieler %d" % (i + 1), 10 + i).get("ok", false)):
			all_joined = false
	check(all_joined and Coop.player_count() == 4, "Vier Spieler können ihre Plätze belegen")
	var slots: Array = Coop.get_slots()
	check(str(slots[2].get("color", "")) == str(coop_cfg.get("slot_colors", [])[2]), "Jeder Platz hat seine Farbe aus den Spielwerten")
	check(str(slots[2].get("name", "")) == "Spieler 3", "Der Name wird pro Platz gespeichert")
	var full_join: Dictionary = Coop.join(0, "Zuspät", 99)
	check(not bool(full_join.get("ok", true)) and str(full_join.get("reason", "")) == "slot_belegt", "Ein besetzter Platz wird abgelehnt")
	check(str(Coop.join(4, "Daneben", 98).get("reason", "")) == "slot_ungueltig", "Ein Platz außerhalb von 0 bis 3 wird abgelehnt")
	check(str(Coop.auto_join("Fünfter", 97).get("reason", "")) == "lobby_voll", "Ein fünfter Spieler wird abgelehnt")
	Coop.reset_lobby(1234, "baumwollball")
	check(bool(Coop.join(1, "   ", 21).get("ok", false)) and str(Coop.get_slot(1).get("name", "")) == str(coop_cfg.get("slot_names", [])[1]), "Ohne Namen bekommt der Platz seinen Standardnamen")
	Coop.join(2, "Ein sehr sehr langer Spielername mit vielen Zeichen", 22)
	check(str(Coop.get_slot(2).get("name", "")).length() == int(coop_cfg.get("max_name_length", 16)), "Zu lange Namen werden gekürzt")
	Coop.reset_lobby(1234, "baumwollball")
	Coop.join(0, "Alpha", 5)
	check(str(Coop.join(1, "Beta", 5).get("reason", "")) == "peer_schon_da", "Derselbe Peer kann nicht zweimal beitreten")
	Coop.reset_lobby(2026, "seidenmond")
	Coop.join(0, "Host", 1)
	Coop.join(3, "Gast", 2)
	var lobby: Dictionary = Coop.lobby_summary()
	check(int(lobby.get("players", 0)) == 2 and int(lobby.get("max_players", 0)) == 4 and int(lobby.get("protocol", 0)) == Coop.protocol_version(), "Lobby-Übersicht meldet Plätze und Protokoll")
	check(not bool(lobby.get("transport_connected", true)) and str(lobby.get("transport", "")) != "" and str(lobby.get("authority", "")) == "host", "Lobby-Übersicht nennt Host-Autorität und fehlenden Transport")

	# Protokoll: Eingabe-Frames
	Coop.reset_lobby(77, "baumwollball")
	Coop.join(1, "Mika", 7)
	Coop.set_tick(100)
	var frame: Dictionary = Coop.make_input_frame(1, 1, 100, Vector2(0.5, 0.25), true, false, false)
	check(int(frame.get("v", 0)) == Coop.protocol_version() and str(frame.get("type", "")) == "input", "Eingabe-Frame trägt Version und Typ")
	var encoded: String = Coop.encode_frame(frame)
	check(encoded.length() < Coop.MAX_FRAME_BYTES, "Eingabe-Frame bleibt klein", str(encoded.length()))
	var decoded: Dictionary = Coop.decode_frame(encoded)
	check(bool(decoded.get("ok", false)) and str(decoded.get("type", "")) == "input", "Frame lässt sich kodieren und wieder lesen")
	check(not bool(Coop.decode_frame("kein json").get("ok", true)), "Kaputtes JSON wird abgelehnt")
	check(str(Coop.decode_frame("[1, 2, 3]").get("reason", "")) == "kein_json", "Nicht-Objekt wird abgelehnt")
	var wrong_v: Dictionary = frame.duplicate(true)
	wrong_v["v"] = "eins"
	check(str(Coop.decode_frame(Coop.encode_frame(wrong_v)).get("reason", "")) == "version", "Text als Protokollversion wird abgelehnt")
	wrong_v["v"] = Coop.protocol_version() + 1
	check(str(Coop.decode_frame(Coop.encode_frame(wrong_v)).get("reason", "")) == "version", "Falsche Protokollversion wird abgelehnt")
	var unknown_type: Dictionary = frame.duplicate(true)
	unknown_type["type"] = "zaubern"
	check(str(Coop.decode_frame(Coop.encode_frame(unknown_type)).get("reason", "")) == "typ_unbekannt", "Unbekannter Nachrichtentyp wird abgelehnt")

	# Host-Autorität
	Coop.set_tick(100)
	var accepted: Dictionary = Coop.host_accept_encoded(encoded)
	check(bool(accepted.get("ok", false)) and bool(accepted.get("host", false)) and int(accepted.get("slot", -1)) == 1, "Host nimmt gültigen Eingabe-Frame an")
	check(int(Coop.get_slot(1).get("seq", 0)) == 1 and int(Coop.get_slot(1).get("last_input_tick", -1)) == 100, "Host merkt sich Sequenz und Tick")
	check(str(Coop.host_accept_input(frame).get("reason", "")) == "alter_frame", "Doppelter Frame (Replay) wird abgelehnt")
	var stale: Dictionary = Coop.make_input_frame(1, 2, 100 - int(coop_cfg.get("max_input_age_ticks", 30)) - 1, Vector2(0.5, 0.5), true, true, false)
	check(str(Coop.host_accept_input(stale).get("reason", "")) == "zu_alt", "Zu alter Frame wird abgelehnt")
	var future: Dictionary = Coop.make_input_frame(1, 3, 100 + int(coop_cfg.get("max_future_ticks", 2)) + 1, Vector2(0.5, 0.5), true, true, false)
	check(str(Coop.host_accept_input(future).get("reason", "")) == "zu_neu", "Frame aus der Zukunft wird abgelehnt")
	var free_frame: Dictionary = Coop.make_input_frame(2, 1, 100, Vector2(0.5, 0.5), true, true, false)
	check(str(Coop.host_accept_input(free_frame).get("reason", "")) == "slot_frei", "Frame für einen freien Platz wird abgelehnt")
	var wild: Dictionary = Coop.make_input_frame(1, 4, 100, Vector2(0.5, 0.5), true, false, false)
	wild["aim"] = [5.0, -3.0]
	var clamped: Dictionary = Coop.host_accept_input(wild)
	check(bool(clamped.get("ok", false)) and (clamped.get("input", {}) as Dictionary).get("aim", Vector2.ZERO) == Vector2(1.0, 0.0), "Host begrenzt das Ziel auf 0 bis 1")
	var bad_aim: Dictionary = Coop.make_input_frame(1, 5, 100, Vector2(0.5, 0.5), true, false, false)
	bad_aim["aim"] = [0.5]
	check(str(Coop.host_accept_input(bad_aim).get("reason", "")) == "ziel_ungueltig", "Unvollständiges Ziel wird abgelehnt")
	var bad_flag: Dictionary = Coop.make_input_frame(1, 5, 100, Vector2(0.5, 0.5), true, false, false)
	bad_flag["lmb"] = "ja"
	check(str(Coop.host_accept_input(bad_flag).get("reason", "")) == "flag_ungueltig", "Nicht-boolesche Eingabe wird abgelehnt")
	check(Coop.get_rejected_count() == 6 and Coop.get_inputs_applied() == 2, "Host zählt angenommene und abgelehnte Frames", "%d/%d" % [Coop.get_inputs_applied(), Coop.get_rejected_count()])
	check(str(Coop.host_accept_encoded("Quatsch").get("reason", "")) == "kein_json", "Host lehnt kaputte Frames ab")
	check(Coop.get_rejected_count() == 7, "Auch kaputte Frames zählen als abgelehnt", str(Coop.get_rejected_count()))

	# Wiederverbindung über Platznummer und Code
	Coop.reset_lobby(88, "baumwollball")
	var rj: Dictionary = Coop.join(2, "Rita", 9)
	var token := int(rj.get("token", 0))
	var lv: Dictionary = Coop.leave(2)
	check(bool(lv.get("ok", false)) and Coop.player_count() == 0 and not bool(Coop.get_slot(2).get("occupied", true)), "Verlassen gibt den Platz frei")
	check(str(Coop.reconnect(2, token + 1, 9).get("reason", "")) == "token_ungueltig", "Falscher Wiederverbindungs-Code wird abgelehnt")
	var rc: Dictionary = Coop.reconnect(2, token, 9)
	check(bool(rc.get("ok", false)) and bool(Coop.get_slot(2).get("occupied", false)) and str(Coop.get_slot(2).get("name", "")) == "Rita", "Reconnect stellt Platz und Name wieder her")
	check(str(Coop.reconnect(2, token, 9).get("reason", "")) == "slot_belegt", "Reconnect auf besetzten Platz wird abgelehnt")
	Coop.leave(2)
	var grace_ticks := int(ceil(float(coop_cfg.get("reconnect_grace_seconds", 20.0)) * float(Coop.tick_rate())))
	Coop.set_tick(Coop.get_tick() + grace_ticks + 1)
	check(str(Coop.reconnect(2, token, 9).get("reason", "")) == "zeit_abgelaufen", "Abgelaufene Wiederverbindungszeit wird abgelehnt")
	check(str(Coop.reconnect(1, token, 8).get("reason", "")) == "kein_reconnect", "Platz ohne offene Verbindung wird abgelehnt")

	# Deterministische Seeds
	Coop.reset_lobby(1234, "baumwollball")
	var s_a := Coop.planet_seed("baumwollball")
	var s_b := Coop.planet_seed("baumwollball")
	var s_c := Coop.planet_seed("seidenmond")
	check(s_a == s_b and s_a != s_c and s_a > 0, "Planet-Seed ist pro Planet und Lobby deterministisch", "%d/%d/%d" % [s_a, s_b, s_c])
	Coop.reset_lobby(5678, "baumwollball")
	check(Coop.planet_seed("baumwollball") != s_a, "Anderer Lobby-Seed ergibt anderen Planet-Seed")
	Coop.reset_lobby(1234, "baumwollball")
	check(Coop.event_seed(12, 3) == Coop.event_seed(12, 3) and Coop.event_seed(12, 3) != Coop.event_seed(13, 3) and Coop.event_seed(12, 3) != Coop.event_seed(12, 4), "Event-Seed ist pro Tick und Salz deterministisch")
	check(Coop.mix_seed(1, 2, 3) == Coop.mix_seed(1, 2, 3) and Coop.mix_seed(1, 2, 3) != Coop.mix_seed(1, 2, 4) and Coop.mix_seed(1, 2, 3) > 0, "Seed-Mischfunktion ist stabil und liefert positive Zahlen")

	# Snapshot-Schnittstelle mit der echten Welt
	SaveManager.reset_progress()
	Settings.set_show_tips(false)
	var scene: PackedScene = load(MAIN_SCENE)
	var main: Node = scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	main.start_planet("baumwollball")
	await get_tree().process_frame
	await get_tree().process_frame
	var world = main.world
	world.set_interactive(true)
	world.virtual_mouse_active = true
	world.virtual_lmb = true
	world.set_pointer(world.viewport.size * 0.5)
	for _i in 10:
		world._update_play_input(0.05)
	world.virtual_lmb = false
	world.virtual_mouse_active = false
	world.planet.add_brand(Vector3(0.2, 0.9, 0.3).normalized(), 0.6, 0.2)
	world.planet.flush_rebuild()
	Coop.reset_lobby(4321, "baumwollball")
	Coop.join(0, "Host", 1)
	Coop.set_tick(55)
	var host_state: Dictionary = Coop.capture_world_state(world)
	check(not host_state.is_empty() and int(host_state.get("seed", 0)) == int(world.level_seed), "Host erfasst den Weltzustand mit Seed")
	var snap: Dictionary = Coop.make_snapshot(host_state)
	check(str(snap.get("authority", "")) == "host" and int(snap.get("tick", -1)) == 55 and int(snap.get("seed", -1)) == 4321, "Snapshot trägt Host-Autorität, Tick und Seed")
	var snap_text: String = Coop.encode_snapshot(snap)
	check(snap_text.length() > 1000, "Snapshot lässt sich als JSON kodieren", str(snap_text.length()))
	var back: Dictionary = Coop.decode_snapshot(snap_text)
	check(bool(back.get("ok", false)), "Snapshot lässt sich wieder lesen")
	var loaded: Dictionary = back.get("snapshot", {}) as Dictionary
	check(bool(Coop.validate_snapshot(loaded).get("ok", false)), "Gültiger Snapshot besteht die Prüfung")
	var forged: Dictionary = loaded.duplicate(true)
	forged["authority"] = "client"
	check(str(Coop.validate_snapshot(forged).get("reason", "")) == "keine_host_autoritaet", "Snapshot ohne Host-Autorität wird abgelehnt")
	var old_snap: Dictionary = loaded.duplicate(true)
	old_snap["v"] = Coop.snapshot_version() + 1
	check(str(Coop.validate_snapshot(old_snap).get("reason", "")) == "snapshot_version", "Snapshot mit falscher Version wird abgelehnt")
	var prog_before: float = world.get_progress()
	var brands_before: int = world.planet.get_brand_count()
	var heat_before: float = world.heat
	var elapsed_before: float = world.elapsed
	world.planet.force_complete_instant()
	world.heat = 88.0
	world.elapsed = 999.0
	check(world.get_progress() > 0.99 and absf(world.heat - 88.0) < 0.01 and absf(world.elapsed - 999.0) < 0.01, "Welt wurde für den Test verändert")
	var restored: Dictionary = Coop.apply_snapshot(loaded, world)
	check(bool(restored.get("ok", false)) and bool(restored.get("state_applied", false)), "Late-Join stellt den Weltzustand aus dem Snapshot her", str(restored))
	check(absf(world.get_progress() - prog_before) < 0.001 and absf(world.heat - heat_before) < 0.01 and absf(world.elapsed - elapsed_before) < 0.01, "Fortschritt, Hitze und Zeit entsprechen dem Snapshot", "%.4f/%.4f" % [world.get_progress(), prog_before])
	check(world.planet.get_brand_count() == brands_before and brands_before >= 1, "Brandflecken werden mit wiederhergestellt", str(world.planet.get_brand_count()))
	check(not Coop.apply_world_state(world, {"planet_id": "seidenmond", "planet": host_state.get("planet", {})}), "Zustand eines anderen Planeten wird abgelehnt")
	check(not Coop.apply_world_state(world, {"planet_id": "baumwollball", "planet": {"remaining": "AAAA", "brands": []}}), "Kaputter Planetenzustand wird abgelehnt")
	check(world.get_progress() > 0.0, "Welt bleibt nach abgelehntem Zustand unverändert")
	main.show_main_menu()
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame

	# Steam-Adapter: Offline-Fallback und Erfolge
	SaveManager.reset_progress()
	Settings.reset_defaults()
	SteamBridge.reset()
	check(not SteamBridge.is_available(), "GodotSteam ist nicht eingebunden (wie geplant)")
	check(not SteamBridge.is_online() and SteamBridge.get_mode() == "offline", "Steam-Adapter startet im Offline-Modus")
	check(SteamBridge.get_reason() != "", "Offline-Modus nennt einen Grund", SteamBridge.get_reason())
	var init_res: Dictionary = SteamBridge.init_steam()
	check(not bool(init_res.get("ok", true)) and str(init_res.get("mode", "")) == "offline", "Initialisierung fällt sauber auf Offline zurück", str(init_res))
	var st: Dictionary = SteamBridge.get_status()
	check(int(st.get("app_id", 0)) == int(GameData.steam_cfg().get("app_id", 480)) and int(st.get("achievements_known", 0)) == 7, "Steam-Status kennt App-ID und sieben Erfolge", str(st.get("achievements_known", 0)))
	var ach_cfg: Dictionary = GameData.steam_cfg().get("achievements", {})
	check(SteamBridge.achievement_ids().size() == ach_cfg.size() and SteamBridge.achievement_title("FIRST_PLANET") == str(ach_cfg.get("FIRST_PLANET", "")), "Erfolgsnamen stehen in den Spielwerten")
	check(not bool(SteamBridge.unlock_achievement("GIBTS_NICHT").get("ok", true)), "Unbekannter Erfolg wird abgelehnt")
	check(SteamBridge.evaluate_achievements({}).is_empty(), "Ohne Spielkontext wird kein Erfolg vergeben")
	var ctx1 := SteamBridge.context_from_completion({"planet_id": "baumwollball", "brands_created": 0, "max_combo": 2}, {"completed": {"baumwollball": {}}, "totals": {"planets_ironed": 1, "clouds_blown": 1}, "upgrade_tier": 0})
	var new1: Array = SteamBridge.evaluate_achievements(ctx1)
	check(new1.has("FIRST_PLANET") and new1.has("NO_BRAND") and not new1.has("SILK_MASTER") and not new1.has("ALL_PLANETS"), "Erster sauberer Planet vergibt FIRST_PLANET und NO_BRAND", str(new1))
	check(SteamBridge.is_unlocked("FIRST_PLANET") and SteamBridge.get_pending_achievements().size() == 2, "Erfolge werden offline vorgemerkt", str(SteamBridge.get_pending_achievements()))
	check(SteamBridge.evaluate_achievements(ctx1).is_empty(), "Derselbe Erfolg wird nicht doppelt vergeben")
	check(SteamBridge.flush_pending() == 0, "Offline gibt es nichts an Steam zu senden")
	var ctx2 := SteamBridge.context_from_completion({"planet_id": "seidenmond", "brands_created": 0, "max_combo": 3}, {"completed": {"baumwollball": {}, "seidenmond": {}}, "totals": {"planets_ironed": 2, "clouds_blown": 5}, "upgrade_tier": 0})
	var new2: Array = SteamBridge.evaluate_achievements(ctx2)
	check(new2.has("SILK_MASTER") and new2.has("WIND_LORD") and not new2.has("FIRST_PLANET"), "Seide ohne Brand und fünf Windböen schalten ihre Erfolge frei", str(new2))
	var ctx_dirty := SteamBridge.context_from_completion({"planet_id": "seidenmond", "brands_created": 2, "max_combo": 5}, {"completed": {"baumwollball": {}, "seidenmond": {}, "jeans_jupiter": {}, "samtsaturn": {}, "wolle_welt": {}, "leinen_luna": {}}, "totals": {"planets_ironed": 6, "clouds_blown": 5}, "upgrade_tier": 5})
	var new3: Array = SteamBridge.evaluate_achievements(ctx_dirty)
	check(new3.has("ALL_PLANETS") and new3.has("COMBO_MAX") and new3.has("FLEET_ADMIRAL") and not new3.has("SILK_MASTER") and not new3.has("NO_BRAND"), "Alle Planeten, Combo x5 und Orbitflotte schalten ihre Erfolge frei", str(new3))
	var all_known := true
	for id in SteamBridge.get_unlocked_ids():
		if not ach_cfg.has(str(id)):
			all_known = false
	check(all_known and SteamBridge.get_unlocked_ids().size() == 7, "Alle sieben Erfolge sind freigeschaltet und zugeordnet", str(SteamBridge.get_unlocked_ids().size()))
	var cloud: Dictionary = SteamBridge.cloud_status()
	check(bool(cloud.get("autosave", false)) and not bool(cloud.get("available", true)) and str(cloud.get("mode", "")) == "offline", "Cloud-Hinweis ist im Offline-Modus korrekt")
	SteamBridge.reset()
	check(SteamBridge.get_unlocked_ids().is_empty() and SteamBridge.get_pending_achievements().is_empty(), "Steam-Adapter lässt sich für einen neuen Lauf zurücksetzen")

	# Spielstand meldet Erfolge an Steam weiter (offline vorgemerkt)
	SaveManager.reset_progress()
	SteamBridge.reset()
	var comp_res: Dictionary = SaveManager.complete_planet("baumwollball", {"elapsed_time": 30.0, "brands_created": 0, "max_combo": 2}, {"total": 120, "stars": 3})
	check(SteamBridge.is_unlocked("FIRST_PLANET") and SteamBridge.is_unlocked("NO_BRAND"), "Abschluss über den Spielstand schaltet Erfolge frei")
	check((comp_res.get("achievements_new", []) as Array).has("FIRST_PLANET"), "Abschluss meldet neue Erfolge zurück", str(comp_res.get("achievements_new", [])))
	SaveManager.reset_progress()
	SaveManager.add_buttons(5000)
	for tier in range(1, 6):
		SaveManager.buy_upgrade(tier)
	check(SaveManager.get_tier() == 5 and SteamBridge.is_unlocked("FLEET_ADMIRAL"), "Kauf der Orbitflotte schaltet FLEET_ADMIRAL frei")
	SteamBridge.reset()
	SaveManager.reset_progress()
	Settings.reset_defaults()
	Coop.reset_lobby(0, "")

