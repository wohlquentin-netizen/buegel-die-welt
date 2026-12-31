extends Node
## Spielstand in user://savegame.json. Speichert Fortschritt, Knöpfe, Upgrades und Rekorde.

const SAVE_PATH := "user://savegame.json"
const SAVE_VERSION := 1

var data: Dictionary = {}


func _ready() -> void:
	load_game()


func default_data() -> Dictionary:
	var first_id := "baumwollball"
	if not GameData.planets.is_empty():
		first_id = str(GameData.planets[0].get("id", first_id))
	return {
		"version": SAVE_VERSION,
		"buttons": 0,
		"upgrade_tier": 0,
		"unlocked_planets": [first_id],
		"completed": {},
		"last_planet": first_id,
		"totals": {
			"play_seconds": 0.0,
			"buttons_earned": 0,
			"brands": 0,
			"brands_cleaned": 0,
			"clouds_blown": 0,
			"clouds_hit": 0,
			"protests": 0,
			"planets_ironed": 0
		},
		"tutorial_done": false
	}


func load_game() -> void:
	data = default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Spielstand konnte nicht gelesen werden. Ein neuer Spielstand wird verwendet.")
		return
	data = _sanitize(parsed)


func _sanitize(loaded: Dictionary) -> Dictionary:
	var clean := default_data()
	clean["buttons"] = maxi(0, int(loaded.get("buttons", 0)))
	clean["upgrade_tier"] = clampi(int(loaded.get("upgrade_tier", 0)), 0, GameData.max_tier())
	clean["tutorial_done"] = bool(loaded.get("tutorial_done", false))

	var unlocked: Array = []
	var raw_unlocked: Variant = loaded.get("unlocked_planets", [])
	if typeof(raw_unlocked) == TYPE_ARRAY:
		for id in raw_unlocked:
			if GameData.get_planet_index(str(id)) >= 0 and not unlocked.has(str(id)):
				unlocked.append(str(id))
	if unlocked.is_empty() and not GameData.planets.is_empty():
		unlocked.append(str(GameData.planets[0].get("id", "baumwollball")))
	clean["unlocked_planets"] = unlocked

	var completed: Dictionary = {}
	var raw_completed: Variant = loaded.get("completed", {})
	if typeof(raw_completed) == TYPE_DICTIONARY:
		for id in raw_completed.keys():
			if GameData.get_planet_index(str(id)) < 0:
				continue
			var entry: Variant = raw_completed[id]
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			completed[str(id)] = {
				"clears": maxi(1, int(entry.get("clears", 1))),
				"best_time": maxf(0.0, float(entry.get("best_time", 0.0))),
				"best_stars": clampi(int(entry.get("best_stars", 1)), 1, 3),
				"best_payout": maxi(0, int(entry.get("best_payout", 0)))
			}
	clean["completed"] = completed

	var totals: Dictionary = clean["totals"]
	var raw_totals: Variant = loaded.get("totals", {})
	if typeof(raw_totals) == TYPE_DICTIONARY:
		for key in totals.keys():
			if key == "play_seconds":
				totals[key] = maxf(0.0, float(raw_totals.get(key, 0.0)))
			else:
				totals[key] = maxi(0, int(raw_totals.get(key, 0)))

	var last_id := str(loaded.get("last_planet", clean["last_planet"]))
	if GameData.get_planet_index(last_id) >= 0 and unlocked.has(last_id):
		clean["last_planet"] = last_id
	return clean


func save_game() -> bool:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Spielstand konnte nicht gespeichert werden.")
		return false
	file.store_string(JSON.stringify(data, "  "))
	return true


func has_progress() -> bool:
	if int(data.get("buttons", 0)) > 0 or int(data.get("upgrade_tier", 0)) > 0:
		return true
	if not (data.get("completed", {}) as Dictionary).is_empty():
		return true
	if (data.get("unlocked_planets", []) as Array).size() > 1:
		return true
	return false


func is_completed(planet_id: String) -> bool:
	return (data.get("completed", {}) as Dictionary).has(planet_id)


func is_unlocked(planet_id: String) -> bool:
	return (data.get("unlocked_planets", []) as Array).has(planet_id)


func get_completed(planet_id: String) -> Dictionary:
	var completed: Dictionary = data.get("completed", {})
	var entry: Variant = completed.get(planet_id, {})
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	return {}


func get_buttons() -> int:
	return int(data.get("buttons", 0))


func get_tier() -> int:
	return clampi(int(data.get("upgrade_tier", 0)), 0, GameData.max_tier())


func get_current_upgrade() -> Dictionary:
	return GameData.get_upgrade(get_tier())


func get_last_planet() -> String:
	var last_id := str(data.get("last_planet", "baumwollball"))
	if not is_unlocked(last_id):
		last_id = str((data.get("unlocked_planets", ["baumwollball"]) as Array)[0])
	return last_id


func set_last_planet(planet_id: String) -> void:
	if GameData.get_planet_index(planet_id) < 0 or not is_unlocked(planet_id):
		return
	data["last_planet"] = planet_id
	save_game()


func add_buttons(amount: int) -> void:
	data["buttons"] = maxi(0, get_buttons() + amount)
	save_game()


func buy_upgrade(tier: int) -> bool:
	if tier != get_tier() + 1 or tier > GameData.max_tier():
		return false
	var upgrade := GameData.get_upgrade(tier)
	var cost := int(upgrade.get("cost", 0))
	if get_buttons() < cost:
		return false
	data["buttons"] = get_buttons() - cost
	data["upgrade_tier"] = tier
	save_game()
	SteamBridge.evaluate_achievements(SteamBridge.context_from_save(data))
	return true


func complete_planet(planet_id: String, summary: Dictionary, payout: Dictionary) -> Dictionary:
	var completed: Dictionary = data["completed"]
	var previous: Dictionary = completed.get(planet_id, {})
	var first_clear := previous.is_empty()
	var total := int(payout.get("total", 0))
	var stars := clampi(int(payout.get("stars", 1)), 1, 3)
	var time := maxf(0.0, float(summary.get("elapsed_time", 0.0)))

	var prev_best := float(previous.get("best_time", 0.0))
	var new_best := first_clear or prev_best <= 0.0 or time < prev_best
	completed[planet_id] = {
		"clears": int(previous.get("clears", 0)) + 1,
		"best_time": time if new_best else prev_best,
		"best_stars": maxi(stars, int(previous.get("best_stars", 0))),
		"best_payout": maxi(total, int(previous.get("best_payout", 0)))
	}

	data["buttons"] = get_buttons() + total
	data["last_planet"] = planet_id

	var unlocked_planet := ""
	if first_clear:
		unlocked_planet = GameData.get_next_planet_id(planet_id)
		if unlocked_planet != "" and not is_unlocked(unlocked_planet):
			(data["unlocked_planets"] as Array).append(unlocked_planet)
		data["totals"]["planets_ironed"] = int(data["totals"].get("planets_ironed", 0)) + 1

	var totals: Dictionary = data["totals"]
	totals["play_seconds"] = float(totals.get("play_seconds", 0.0)) + time
	totals["buttons_earned"] = int(totals.get("buttons_earned", 0)) + total
	totals["brands"] = int(totals.get("brands", 0)) + int(summary.get("brands_created", 0))
	totals["brands_cleaned"] = int(totals.get("brands_cleaned", 0)) + int(summary.get("brands_cleaned", 0))
	totals["clouds_blown"] = int(totals.get("clouds_blown", 0)) + int(summary.get("clouds_blown", 0))
	totals["clouds_hit"] = int(totals.get("clouds_hit", 0)) + int(summary.get("clouds_hit", 0))
	totals["protests"] = int(totals.get("protests", 0)) + int(summary.get("protesters_scattered", 0))
	save_game()

	var achievements_new: Array = SteamBridge.evaluate_achievements(SteamBridge.context_from_completion({
		"planet_id": planet_id,
		"brands_created": int(summary.get("brands_created", 0)),
		"max_combo": int(summary.get("max_combo", 1))
	}, data))

	return {
		"first_clear": first_clear,
		"new_best": new_best,
		"unlocked_planet": unlocked_planet,
		"total_buttons": get_buttons(),
		"achievements_new": achievements_new
	}


func mark_tutorial_done() -> void:
	if not bool(data.get("tutorial_done", false)):
		data["tutorial_done"] = true
		save_game()


func reset_progress() -> void:
	data = default_data()
	save_game()
