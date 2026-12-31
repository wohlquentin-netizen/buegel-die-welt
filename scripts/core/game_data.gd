extends Node
## Zentrale Spielwerte. Alle Zahlen und Texte kommen aus data/game_values.json.

const VALUES_PATH := "res://data/game_values.json"

var data: Dictionary = {}
var planets: Array = []
var upgrades: Array = []
var fabrics: Dictionary = {}
var load_error: String = ""


func _ready() -> void:
	reload()


func reload() -> void:
	load_error = ""
	data = {}
	planets = []
	upgrades = []
	fabrics = {}
	if not FileAccess.file_exists(VALUES_PATH):
		load_error = "Spielwerte-Datei fehlt: %s" % VALUES_PATH
		push_error(load_error)
		return
	var text := FileAccess.get_file_as_string(VALUES_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		load_error = "Spielwerte-Datei ist kein gültiges JSON-Objekt."
		push_error(load_error)
		return
	data = parsed
	planets = data.get("planets", [])
	upgrades = data.get("upgrades", [])
	fabrics = data.get("fabrics", {})
	if planets.is_empty() or upgrades.is_empty():
		load_error = "Spielwerte-Datei enthält keine Planeten oder Upgrades."
		push_error(load_error)


func meta() -> Dictionary:
	return data.get("meta", {})


func section(key: String) -> Dictionary:
	var value: Variant = data.get(key, {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func constants() -> Dictionary:
	return section("constants")


func camera_cfg() -> Dictionary:
	return section("camera")


func chaos_cfg() -> Dictionary:
	return section("chaos")


func rewards_cfg() -> Dictionary:
	return section("rewards")


func tutorial_cfg() -> Dictionary:
	return section("tutorial")


func timelapse_cfg() -> Dictionary:
	return section("timelapse")


func show_cfg() -> Dictionary:
	return section("show")


func audio_cfg() -> Dictionary:
	return section("audio")


func coop_cfg() -> Dictionary:
	return section("coop")


func steam_cfg() -> Dictionary:
	return section("steam")


func ui_cfg() -> Dictionary:
	return section("ui")


func moments() -> Dictionary:
	return ui_cfg().get("moments", {})


func moment(key: String, fallback: String = "") -> String:
	return str(moments().get(key, fallback))


func get_planet(planet_id: String) -> Dictionary:
	for p in planets:
		if typeof(p) == TYPE_DICTIONARY and str(p.get("id", "")) == planet_id:
			return p
	return {}


func get_planet_index(planet_id: String) -> int:
	for i in planets.size():
		if typeof(planets[i]) == TYPE_DICTIONARY and str(planets[i].get("id", "")) == planet_id:
			return i
	return -1


func get_next_planet_id(planet_id: String) -> String:
	var index := get_planet_index(planet_id)
	if index >= 0 and index + 1 < planets.size():
		return str(planets[index + 1].get("id", ""))
	return ""


func get_upgrade(tier: int) -> Dictionary:
	var t := clampi(tier, 0, upgrades.size() - 1)
	for up in upgrades:
		if int(up.get("tier", -1)) == t:
			return up
	if t >= 0 and t < upgrades.size():
		return upgrades[t]
	return {}


func max_tier() -> int:
	if upgrades.is_empty():
		return 0
	var highest := 0
	for up in upgrades:
		highest = maxi(highest, int(up.get("tier", 0)))
	return highest


func get_fabric(fabric_id: String) -> Dictionary:
	var value: Variant = fabrics.get(fabric_id, {})
	if typeof(value) == TYPE_DICTIONARY:
		return value
	return {}


func planet_fabric(planet: Dictionary) -> Dictionary:
	return get_fabric(str(planet.get("fabric", "")))


func get_grade_title(stars: int) -> String:
	var titles: Dictionary = ui_cfg().get("grade_titles", {})
	return str(titles.get(str(clampi(stars, 1, 3)), "Glattmacher"))


func loading_tips() -> Array:
	return ui_cfg().get("loading_tips", [])
