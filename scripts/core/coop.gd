extends Node
## Koop-Grundgerüst für bis zu vier Spieler (Etappe 6).
## Nur Architektur und Protokoll: Der Host ist alleinige Autorität über Planet, Chaos und Belohnungen.
## Ein echter Transport (ENet oder Steam-Lobby) ist bewusst nicht enthalten; Frames sind JSON-Dictionaries.

const MSG_HELLO := "hello"
const MSG_WELCOME := "welcome"
const MSG_INPUT := "input"
const MSG_SNAPSHOT := "snapshot"
const MSG_PING := "ping"
const MSG_BYE := "bye"

const MAX_FRAME_BYTES := 512

var _slots: Array = []
var _seed := 0
var _planet_id := ""
var _tick := 0
var _inputs_applied := 0
var _rejected := 0


func _ready() -> void:
	reset_lobby(0, "")


# ---------------------------------------------------------------------------
# Konfiguration
# ---------------------------------------------------------------------------

func max_players() -> int:
	return clampi(int(GameData.coop_cfg().get("max_players", 4)), 1, 8)


func protocol_version() -> int:
	return int(GameData.coop_cfg().get("protocol_version", 1))


func snapshot_version() -> int:
	return int(GameData.coop_cfg().get("snapshot_version", 1))


func tick_rate() -> int:
	return maxi(1, int(GameData.coop_cfg().get("tick_rate", 30)))


func slot_colors() -> Array:
	return (GameData.coop_cfg().get("slot_colors", []) as Array).duplicate()


func slot_names() -> Array:
	return (GameData.coop_cfg().get("slot_names", []) as Array).duplicate()


func _grace_ticks() -> int:
	return int(ceil(float(GameData.coop_cfg().get("reconnect_grace_seconds", 20.0)) * float(tick_rate())))


# ---------------------------------------------------------------------------
# Lobby und Plätze
# ---------------------------------------------------------------------------

func reset_lobby(lobby_seed: int, p_planet_id: String) -> void:
	_slots.clear()
	var colors: Array = slot_colors()
	var names: Array = slot_names()
	var count := max_players()
	for i in count:
		var color := str(colors[i]) if i < colors.size() else "#ff6b57"
		var default_name := str(names[i]) if i < names.size() else "Spieler %d" % (i + 1)
		_slots.append({
			"slot": i,
			"occupied": false,
			"name": "",
			"default_name": default_name,
			"color": color,
			"peer_id": -1,
			"seq": 0,
			"token": 0,
			"disconnected_at_tick": -1,
			"last_name": "",
			"last_peer_id": -1,
			"last_input_tick": -1
		})
	_seed = lobby_seed
	_planet_id = p_planet_id
	_tick = 0
	_inputs_applied = 0
	_rejected = 0


func get_slots() -> Array:
	return _slots.duplicate(true)


func get_slot(slot: int) -> Dictionary:
	if slot < 0 or slot >= _slots.size():
		return {}
	return (_slots[slot] as Dictionary).duplicate(true)


func player_count() -> int:
	var count := 0
	for s in _slots:
		if bool((s as Dictionary).get("occupied", false)):
			count += 1
	return count


func find_free_slot() -> int:
	for i in _slots.size():
		if not bool((_slots[i] as Dictionary).get("occupied", false)):
			return i
	return -1


func get_tick() -> int:
	return _tick


func set_tick(value: int) -> void:
	_tick = maxi(0, value)


func host_seed() -> int:
	return _seed


func get_planet_id() -> String:
	return _planet_id


func get_inputs_applied() -> int:
	return _inputs_applied


func get_rejected_count() -> int:
	return _rejected


func join(slot: int, player_name: String, peer_id: int) -> Dictionary:
	if slot < 0 or slot >= _slots.size():
		return _fail("slot_ungueltig", "Diesen Platz gibt es nicht (0 bis %d)." % (_slots.size() - 1))
	if peer_id < 0:
		return _fail("peer_ungueltig", "Der Peer hat keine gültige Kennung.")
	var s: Dictionary = _slots[slot]
	if bool(s.get("occupied", false)):
		return _fail("slot_belegt", "Platz %d ist schon besetzt." % slot)
	for i in _slots.size():
		var other: Dictionary = _slots[i]
		if i != slot and bool(other.get("occupied", false)) and int(other.get("peer_id", -1)) == peer_id:
			return _fail("peer_schon_da", "Dieser Peer sitzt schon auf einem anderen Platz.")
	var max_len := maxi(1, int(GameData.coop_cfg().get("max_name_length", 16)))
	var clean := player_name.strip_edges()
	if clean == "":
		clean = str(s.get("default_name", "Spieler %d" % (slot + 1)))
	if clean.length() > max_len:
		clean = clean.substr(0, max_len)
	var token := mix_seed(slot + 1, peer_id + 7, _tick + 3)
	s["occupied"] = true
	s["name"] = clean
	s["peer_id"] = peer_id
	s["seq"] = 0
	s["token"] = token
	s["disconnected_at_tick"] = -1
	s["last_input_tick"] = -1
	return {
		"ok": true,
		"slot": slot,
		"color": str(s.get("color", "#ffffff")),
		"name": clean,
		"token": token,
		"protocol": protocol_version(),
		"tick": _tick
	}


func auto_join(player_name: String, peer_id: int) -> Dictionary:
	var free := find_free_slot()
	if free < 0:
		return _fail("lobby_voll", "Alle %d Plätze sind besetzt." % _slots.size())
	return join(free, player_name, peer_id)


func leave(slot: int) -> Dictionary:
	if slot < 0 or slot >= _slots.size():
		return _fail("slot_ungueltig", "Diesen Platz gibt es nicht.")
	var s: Dictionary = _slots[slot]
	if not bool(s.get("occupied", false)):
		return _fail("slot_frei", "Auf Platz %d sitzt niemand." % slot)
	s["last_name"] = str(s.get("name", ""))
	s["last_peer_id"] = int(s.get("peer_id", -1))
	s["disconnected_at_tick"] = _tick
	s["occupied"] = false
	s["peer_id"] = -1
	s["name"] = ""
	return {"ok": true, "slot": slot, "reconnect_until_tick": _tick + _grace_ticks()}


func reconnect(slot: int, token: int, peer_id: int) -> Dictionary:
	if slot < 0 or slot >= _slots.size():
		return _fail("slot_ungueltig", "Diesen Platz gibt es nicht.")
	var s: Dictionary = _slots[slot]
	if bool(s.get("occupied", false)):
		return _fail("slot_belegt", "Platz %d ist schon wieder besetzt." % slot)
	var saved_token := int(s.get("token", 0))
	if saved_token == 0 or int(s.get("disconnected_at_tick", -1)) < 0:
		return _fail("kein_reconnect", "Für Platz %d gibt es keine offene Verbindung." % slot)
	if token != saved_token:
		return _fail("token_ungueltig", "Der Wiederverbindungs-Code passt nicht zu Platz %d." % slot)
	if _tick - int(s.get("disconnected_at_tick", 0)) > _grace_ticks():
		return _fail("zeit_abgelaufen", "Die Wiederverbindungszeit für Platz %d ist abgelaufen." % slot)
	if peer_id < 0:
		return _fail("peer_ungueltig", "Der Peer hat keine gültige Kennung.")
	s["occupied"] = true
	s["name"] = str(s.get("last_name", s.get("default_name", "Spieler %d" % (slot + 1))))
	s["peer_id"] = peer_id
	s["disconnected_at_tick"] = -1
	s["seq"] = 0
	return {"ok": true, "slot": slot, "name": str(s.get("name", "")), "token": saved_token, "tick": _tick}


func lobby_summary() -> Dictionary:
	return {
		"authority": "host",
		"protocol": protocol_version(),
		"snapshot_version": snapshot_version(),
		"tick_rate": tick_rate(),
		"tick": _tick,
		"planet_id": _planet_id,
		"seed": _seed,
		"players": player_count(),
		"max_players": max_players(),
		"slots": get_slots(),
		"transport": str(GameData.coop_cfg().get("transport", "nicht verbunden (ENet oder Steam-Lobby folgt)")),
		"transport_connected": false
	}


# ---------------------------------------------------------------------------
# Deterministische Seeds (Host-Zufall)
# ---------------------------------------------------------------------------

static func mix_seed(a: int, b: int, c: int) -> int:
	var h: int = (a * 374761393 + b * 668265263 + c * 2147483647 + 1013904223) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	h = (h ^ (h >> 16)) & 0x7fffffff
	return h if h != 0 else 1


func planet_seed(p_planet_id: String, lobby_seed: int = -1) -> int:
	var s := lobby_seed if lobby_seed >= 0 else _seed
	var def := GameData.get_planet(p_planet_id)
	var base := int(def.get("seed", 101))
	return mix_seed(base, s, int(GameData.coop_cfg().get("seed_salt", 7719)))


func event_seed(tick: int, salt: int = 0) -> int:
	return mix_seed(_seed + 1, tick + 1, salt + 17)


# ---------------------------------------------------------------------------
# Protokoll: Eingabe-Frames
# ---------------------------------------------------------------------------

func make_input_frame(slot: int, seq: int, tick: int, aim: Vector2, lmb: bool, rmb: bool, wind: bool = false) -> Dictionary:
	return {
		"v": protocol_version(),
		"type": MSG_INPUT,
		"slot": slot,
		"seq": seq,
		"tick": tick,
		"aim": [clampf(aim.x, 0.0, 1.0), clampf(aim.y, 0.0, 1.0)],
		"lmb": lmb,
		"rmb": rmb,
		"wind": wind
	}


func encode_frame(frame: Dictionary) -> String:
	return JSON.stringify(frame)


func decode_frame(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fail("kein_json", "Der Frame ist kein gültiges JSON-Objekt.")
	var d: Dictionary = parsed
	if not d.has("v") or not d.has("type"):
		return _fail("unvollstaendig", "Version oder Typ fehlt im Frame.")
	if not _is_number(d.get("v", null)):
		return _fail("version", "Die Protokollversion ist keine Zahl.")
	if int(d.get("v", -1)) != protocol_version():
		return _fail("version", "Protokollversion %s wird nicht unterstützt (erwartet %d)." % [str(d.get("v", "?")), protocol_version()])
	if typeof(d.get("type", null)) != TYPE_STRING:
		return _fail("typ_unbekannt", "Der Nachrichtentyp ist kein Text.")
	var t := str(d.get("type", ""))
	if not [MSG_HELLO, MSG_WELCOME, MSG_INPUT, MSG_SNAPSHOT, MSG_PING, MSG_BYE].has(t):
		return _fail("typ_unbekannt", "Unbekannter Nachrichtentyp: %s" % t)
	return {"ok": true, "frame": d, "type": t}


func host_accept_encoded(text: String) -> Dictionary:
	var decoded := decode_frame(text)
	if not bool(decoded.get("ok", false)):
		_rejected += 1
		return decoded
	return host_accept_input(decoded.get("frame", {}) as Dictionary)


func host_accept_input(frame: Dictionary) -> Dictionary:
	if typeof(frame) != TYPE_DICTIONARY:
		return _reject("kein_frame", "Die Eingabe ist kein Frame.")
	if not _is_number(frame.get("v", null)) or int(frame.get("v", -1)) != protocol_version():
		return _reject("version", "Falsche Protokollversion.")
	if str(frame.get("type", "")) != MSG_INPUT:
		return _reject("typ", "Der Host erwartet einen Eingabe-Frame.")
	if not _is_number(frame.get("slot", null)) or not _is_number(frame.get("seq", null)) or not _is_number(frame.get("tick", null)):
		return _reject("unvollstaendig", "Slot, Sequenz oder Tick fehlt.")
	var slot := int(frame.get("slot", -1))
	if slot < 0 or slot >= _slots.size():
		return _reject("slot_ungueltig", "Diesen Platz gibt es nicht.")
	var s: Dictionary = _slots[slot]
	if not bool(s.get("occupied", false)):
		return _reject("slot_frei", "Auf Platz %d sitzt niemand." % slot)
	var seq := int(frame.get("seq", -1))
	if seq <= int(s.get("seq", 0)):
		return _reject("alter_frame", "Sequenz %d ist nicht neuer als %d (Replay)." % [seq, int(s.get("seq", 0))])
	var tick := int(frame.get("tick", -1))
	var max_age := int(GameData.coop_cfg().get("max_input_age_ticks", 30))
	var max_future := int(GameData.coop_cfg().get("max_future_ticks", 2))
	if tick < _tick - max_age:
		return _reject("zu_alt", "Tick %d ist älter als das Host-Fenster (%d)." % [tick, _tick - max_age])
	if tick > _tick + max_future:
		return _reject("zu_neu", "Tick %d liegt zu weit in der Zukunft (Host-Tick %d)." % [tick, _tick])
	var raw_aim: Variant = frame.get("aim", null)
	if typeof(raw_aim) != TYPE_ARRAY or (raw_aim as Array).size() != 2:
		return _reject("ziel_ungueltig", "Das Ziel muss aus zwei Zahlen bestehen.")
	var aim_arr: Array = raw_aim
	if not _is_number(aim_arr[0]) or not _is_number(aim_arr[1]):
		return _reject("ziel_ungueltig", "Das Ziel enthält keine Zahlen.")
	for key in ["lmb", "rmb", "wind"]:
		if typeof(frame.get(key, false)) != TYPE_BOOL:
			return _reject("flag_ungueltig", "Das Feld %s muss wahr oder falsch sein." % key)
	var aim := Vector2(clampf(float(aim_arr[0]), 0.0, 1.0), clampf(float(aim_arr[1]), 0.0, 1.0))
	var input := {
		"aim": aim,
		"lmb": bool(frame.get("lmb", false)),
		"rmb": bool(frame.get("rmb", false)),
		"wind": bool(frame.get("wind", false))
	}
	s["seq"] = seq
	s["last_input_tick"] = tick
	s["last_input"] = {"aim": [aim.x, aim.y], "lmb": input["lmb"], "rmb": input["rmb"], "wind": input["wind"]}
	_inputs_applied += 1
	return {"ok": true, "host": true, "slot": slot, "seq": seq, "tick": tick, "host_tick": _tick, "input": input}


# ---------------------------------------------------------------------------
# Snapshot-Schnittstelle (Spätbeitritt)
# ---------------------------------------------------------------------------

func make_snapshot(state: Dictionary) -> Dictionary:
	return {
		"v": snapshot_version(),
		"protocol": protocol_version(),
		"authority": "host",
		"tick": _tick,
		"planet_id": _planet_id,
		"seed": _seed,
		"slots": get_slots(),
		"state": state.duplicate(true)
	}


func encode_snapshot(snapshot: Dictionary) -> String:
	return JSON.stringify(snapshot)


func decode_snapshot(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fail("kein_json", "Der Snapshot ist kein gültiges JSON-Objekt.")
	return {"ok": true, "snapshot": parsed}


func validate_snapshot(snapshot: Dictionary) -> Dictionary:
	if typeof(snapshot) != TYPE_DICTIONARY:
		return _fail("kein_snapshot", "Snapshot fehlt.")
	if not _is_number(snapshot.get("v", null)) or int(snapshot.get("v", -1)) != snapshot_version():
		return _fail("snapshot_version", "Snapshot-Version passt nicht.")
	if not _is_number(snapshot.get("protocol", null)) or int(snapshot.get("protocol", -1)) != protocol_version():
		return _fail("version", "Protokollversion des Snapshots passt nicht.")
	if str(snapshot.get("authority", "")) != "host":
		return _fail("keine_host_autoritaet", "Snapshots werden nur vom Host akzeptiert.")
	if not _is_number(snapshot.get("tick", null)) or int(snapshot.get("tick", -1)) < 0:
		return _fail("tick_ungueltig", "Tick fehlt oder ist negativ.")
	if not _is_number(snapshot.get("seed", null)):
		return _fail("seed_ungueltig", "Seed fehlt.")
	if typeof(snapshot.get("state", null)) != TYPE_DICTIONARY:
		return _fail("zustand_ungueltig", "Zustand fehlt.")
	var raw_slots: Variant = snapshot.get("slots", null)
	if typeof(raw_slots) != TYPE_ARRAY or (raw_slots as Array).size() != _slots.size():
		return _fail("plaetze_ungueltig", "Platzliste passt nicht zum Lobby-Format.")
	return {"ok": true, "tick": int(snapshot.get("tick", 0))}


func apply_snapshot(snapshot: Dictionary, world: Variant = null) -> Dictionary:
	var valid := validate_snapshot(snapshot)
	if not bool(valid.get("ok", false)):
		return valid
	_seed = int(snapshot.get("seed", _seed))
	_planet_id = str(snapshot.get("planet_id", _planet_id))
	_tick = int(snapshot.get("tick", _tick))
	if world == null:
		return {"ok": true, "tick": _tick, "state_applied": false}
	if not apply_world_state(world, snapshot.get("state", {}) as Dictionary):
		return _fail("zustand_abgelehnt", "Der Weltzustand passt nicht zu diesem Planeten.")
	return {"ok": true, "tick": _tick, "state_applied": true}


# ---------------------------------------------------------------------------
# Weltzustand erfassen und wiederherstellen (Host ist Autorität)
# ---------------------------------------------------------------------------

func capture_world_state(world: Variant) -> Dictionary:
	if world == null:
		return {}
	var planet: Variant = world.planet
	if planet == null:
		return {}
	return {
		"planet_id": str(world.planet_id),
		"seed": int(world.level_seed),
		"elapsed": float(world.elapsed),
		"heat": float(world.heat),
		"steam": float(world.steam),
		"combo": int(world.combo),
		"max_combo": int(world.max_combo),
		"shrink": float(planet.scale.x),
		"rng_state": str(world.rng.state),
		"stats": (world.stats as Dictionary).duplicate(true),
		"planet": planet.export_state()
	}


func apply_world_state(world: Variant, state: Dictionary) -> bool:
	if world == null:
		return false
	var planet: Variant = world.planet
	if planet == null:
		return false
	if typeof(state) != TYPE_DICTIONARY:
		return false
	if str(state.get("planet_id", "")) != str(world.planet_id):
		return false
	var p_state: Variant = state.get("planet", null)
	if typeof(p_state) != TYPE_DICTIONARY:
		return false
	if not bool(planet.import_state(p_state)):
		return false
	var heat_max := float(world.cfg_c.get("heat_max", 100.0))
	var steam_cap := float(world.upgrade.get("steam_capacity", 80.0))
	world.elapsed = maxf(0.0, float(state.get("elapsed", world.elapsed)))
	world.heat = clampf(float(state.get("heat", world.heat)), 0.0, heat_max)
	world.steam = clampf(float(state.get("steam", world.steam)), 0.0, steam_cap)
	world.combo = clampi(int(state.get("combo", world.combo)), 1, int(world.cfg_rewards.get("combo_max", 5)))
	world.max_combo = maxi(int(world.combo), int(state.get("max_combo", world.max_combo)))
	var scl := clampf(float(state.get("shrink", 1.0)), 0.8, 1.0)
	planet.scale = Vector3.ONE * scl
	var raw_stats: Variant = state.get("stats", null)
	if typeof(raw_stats) == TYPE_DICTIONARY:
		for key in (raw_stats as Dictionary).keys():
			(world.stats as Dictionary)[key] = (raw_stats as Dictionary)[key]
	if state.has("rng_state"):
		world.rng.state = int(str(state.get("rng_state", "0")))
	return true


# ---------------------------------------------------------------------------
# Hilfsfunktionen
# ---------------------------------------------------------------------------

func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


func _fail(reason: String, message: String) -> Dictionary:
	return {"ok": false, "reason": reason, "message": message}


func _reject(reason: String, message: String) -> Dictionary:
	_rejected += 1
	return {"ok": false, "reason": reason, "message": message}
