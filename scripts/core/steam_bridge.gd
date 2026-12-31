extends Node
## Optionale Steam-Schicht (Etappe 6).
## GodotSteam ist NICHT Teil des Projekts. Ohne die Erweiterung arbeitet der Adapter im Offline-Modus
## und merkt sich Erfolge lokal. Aktivierungshinweise stehen in docs/STEAM.md.

const SINGLETON_NAME := "Steam"
const MODE_OFFLINE := "offline"
const MODE_STEAM := "steam"

var _available := false
var _initialized := false
var _online := false
var _reason := "GodotSteam nicht gefunden – Offline-Modus"
var _unlocked: Dictionary = {}
var _pending: Array = []


func _ready() -> void:
	reset()


func reset() -> void:
	_unlocked.clear()
	_pending.clear()
	_initialized = false
	_online = false
	detect()
	if _available:
		init_steam()


func detect() -> bool:
	_available = Engine.has_singleton(SINGLETON_NAME)
	if not _available:
		_initialized = false
		_online = false
		_reason = "GodotSteam nicht gefunden – Offline-Modus"
	return _available


func init_steam() -> Dictionary:
	if not _available:
		return {"ok": false, "mode": MODE_OFFLINE, "reason": _reason, "app_id": _app_id()}
	var steam: Object = Engine.get_singleton(SINGLETON_NAME)
	if steam == null:
		_available = false
		_initialized = false
		_online = false
		_reason = "Steam-Singleton nicht verfügbar – Offline-Modus"
		return {"ok": false, "mode": MODE_OFFLINE, "reason": _reason, "app_id": _app_id()}
	var status_code := -1
	var verbal := ""
	if steam.has_method("steamInitEx"):
		var res: Variant = steam.call("steamInitEx", _app_id(), true)
		if typeof(res) == TYPE_DICTIONARY:
			status_code = int((res as Dictionary).get("status", -1))
			verbal = str((res as Dictionary).get("verbal", ""))
		elif typeof(res) == TYPE_INT:
			status_code = int(res)
	elif steam.has_method("steamInit"):
		var started: Variant = steam.call("steamInit", true, _app_id())
		status_code = 0 if bool(started) else -1
	if status_code == 0:
		_initialized = true
		_online = true
		_reason = "Steam läuft (App-ID %d)." % _app_id()
	else:
		_initialized = false
		_online = false
		_reason = "Steam-Initialisierung fehlgeschlagen%s – Offline-Modus" % ((": " + verbal) if verbal != "" else "")
	return {"ok": _online, "mode": get_mode(), "reason": _reason, "app_id": _app_id()}


func is_available() -> bool:
	return _available


func is_online() -> bool:
	return _online


func is_offline() -> bool:
	return not _online


func get_mode() -> String:
	return MODE_STEAM if _online else MODE_OFFLINE


func get_reason() -> String:
	return _reason


func _app_id() -> int:
	return int(GameData.steam_cfg().get("app_id", 480))


func get_status() -> Dictionary:
	return {
		"mode": get_mode(),
		"available": _available,
		"online": _online,
		"initialized": _initialized,
		"app_id": _app_id(),
		"reason": _reason,
		"achievements_known": achievement_ids().size(),
		"achievements_unlocked": _unlocked.size(),
		"achievements_pending": _pending.size(),
		"cloud": cloud_status()
	}


# ---------------------------------------------------------------------------
# Erfolge
# ---------------------------------------------------------------------------

func achievement_ids() -> Array:
	var cfg: Dictionary = GameData.steam_cfg().get("achievements", {})
	return cfg.keys()


func achievement_title(achievement_id: String) -> String:
	var cfg: Dictionary = GameData.steam_cfg().get("achievements", {})
	return str(cfg.get(achievement_id, ""))


func is_unlocked(achievement_id: String) -> bool:
	return _unlocked.has(achievement_id)


func get_unlocked_ids() -> Array:
	return _unlocked.keys()


func get_pending_achievements() -> Array:
	return _pending.duplicate()


func unlock_achievement(achievement_id: String, source: String = "spiel") -> Dictionary:
	var cfg: Dictionary = GameData.steam_cfg().get("achievements", {})
	if not cfg.has(achievement_id):
		return {"ok": false, "reason": "unbekannter_erfolg", "achievement": achievement_id}
	var title := str(cfg[achievement_id])
	if _unlocked.has(achievement_id):
		return {"ok": true, "already": true, "queued": false, "mode": get_mode(), "achievement": achievement_id, "title": title}
	var sent := false
	if _online:
		var steam: Object = Engine.get_singleton(SINGLETON_NAME)
		if steam != null and steam.has_method("setAchievement"):
			var res: Variant = steam.call("setAchievement", achievement_id)
			sent = bool(res) if typeof(res) == TYPE_BOOL else true
			if sent and steam.has_method("storeStats"):
				steam.call("storeStats")
		if not sent:
			_online = false
			_reason = "Steam hat den Erfolg nicht angenommen – Offline-Modus"
	if sent:
		_unlocked[achievement_id] = {"mode": MODE_STEAM, "source": source}
		return {"ok": true, "already": false, "queued": false, "mode": MODE_STEAM, "achievement": achievement_id, "title": title}
	_unlocked[achievement_id] = {"mode": MODE_OFFLINE, "source": source}
	if not _pending.has(achievement_id):
		_pending.append(achievement_id)
	return {"ok": true, "already": false, "queued": true, "mode": MODE_OFFLINE, "achievement": achievement_id, "title": title}


func evaluate_achievements(context: Dictionary) -> Array:
	var thresholds: Dictionary = GameData.steam_cfg().get("thresholds", {})
	var known := achievement_ids()
	var hits: Array = []
	var completed := int(context.get("completed_count", 0))
	var planet_done := bool(context.get("planet_completed", false))
	var brands := int(context.get("last_brands_created", -1))
	if planet_done and completed >= 1:
		hits.append("FIRST_PLANET")
	if planet_done and completed >= int(thresholds.get("all_planets", GameData.planets.size())):
		hits.append("ALL_PLANETS")
	if planet_done and brands == 0:
		hits.append("NO_BRAND")
	if planet_done and brands == 0 and str(context.get("last_planet_id", "")) == "seidenmond":
		hits.append("SILK_MASTER")
	if int(context.get("clouds_blown", 0)) >= int(thresholds.get("wind_lord_clouds", 5)):
		hits.append("WIND_LORD")
	if int(context.get("max_combo", 0)) >= int(thresholds.get("combo_max", 5)):
		hits.append("COMBO_MAX")
	if int(context.get("upgrade_tier", 0)) >= int(thresholds.get("fleet_tier", 5)):
		hits.append("FLEET_ADMIRAL")
	var newly: Array = []
	for id in hits:
		if not known.has(id) or _unlocked.has(id):
			continue
		var res := unlock_achievement(str(id), "spiel")
		if bool(res.get("ok", false)):
			newly.append(str(id))
	return newly


func flush_pending() -> int:
	if not _online or _pending.is_empty():
		return 0
	var steam: Object = Engine.get_singleton(SINGLETON_NAME)
	if steam == null or not steam.has_method("setAchievement"):
		return 0
	var sent := 0
	var rest: Array = []
	for id in _pending:
		var accepted: Variant = steam.call("setAchievement", str(id))
		if bool(accepted):
			sent += 1
			_unlocked[str(id)] = {"mode": MODE_STEAM, "source": "nachgeholt"}
		else:
			rest.append(id)
	if sent > 0 and steam.has_method("storeStats"):
		steam.call("storeStats")
	_pending = rest
	return sent


func context_from_completion(summary: Dictionary, save: Dictionary) -> Dictionary:
	var completed: Dictionary = save.get("completed", {}) if typeof(save.get("completed", {})) == TYPE_DICTIONARY else {}
	var totals: Dictionary = save.get("totals", {}) if typeof(save.get("totals", {})) == TYPE_DICTIONARY else {}
	return {
		"planet_completed": true,
		"last_planet_id": str(summary.get("planet_id", "")),
		"last_brands_created": int(summary.get("brands_created", 0)),
		"completed_count": completed.size(),
		"planets_ironed": int(totals.get("planets_ironed", 0)),
		"clouds_blown": int(totals.get("clouds_blown", 0)),
		"max_combo": int(summary.get("max_combo", 1)),
		"upgrade_tier": int(save.get("upgrade_tier", 0))
	}


func context_from_save(save: Dictionary) -> Dictionary:
	var completed: Dictionary = save.get("completed", {}) if typeof(save.get("completed", {})) == TYPE_DICTIONARY else {}
	var totals: Dictionary = save.get("totals", {}) if typeof(save.get("totals", {})) == TYPE_DICTIONARY else {}
	return {
		"planet_completed": false,
		"last_planet_id": "",
		"last_brands_created": -1,
		"completed_count": completed.size(),
		"planets_ironed": int(totals.get("planets_ironed", 0)),
		"clouds_blown": int(totals.get("clouds_blown", 0)),
		"max_combo": 0,
		"upgrade_tier": int(save.get("upgrade_tier", 0))
	}


# ---------------------------------------------------------------------------
# Cloud-Hinweis (kein Upload in dieser Etappe)
# ---------------------------------------------------------------------------

func cloud_hint() -> String:
	if _online:
		return "Steam Cloud ist verfügbar. Spielstand und Einstellungen liegen in user:// und können automatisch abgeglichen werden."
	return "Steam Cloud ist vorbereitet, aber im Offline-Modus nicht aktiv. Spielstand und Einstellungen bleiben nur lokal in user://."


func cloud_status() -> Dictionary:
	var cfg := GameData.steam_cfg()
	return {
		"enabled": bool(cfg.get("enabled", false)),
		"autosave": bool(cfg.get("cloud_autosave", false)),
		"available": _online,
		"mode": get_mode(),
		"hint": cloud_hint()
	}
