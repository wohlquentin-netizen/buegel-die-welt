# Koop-Architektur (Etappe 6)

Dieses Dokument beschreibt das Grundgerüst für Online-Koop mit bis zu vier Spielern.
**Wichtig:** Es gibt in Etappe 6 bewusst noch keinen Netzwerkmodus. Es gibt keine Verbindung, keine Lobby-Suche und keinen Transport. Vorhanden sind Plätze, Protokoll, Host-Autorität, deterministische Seeds und die Snapshot-Schnittstelle, damit ein späterer Transport (ENet oder Steam-Lobby) nur noch aufgesetzt werden muss.

## Grundregeln

- **Host ist die einzige Autorität.** Nur der Host verändert Planet, Falten, Chaos (Brandflecken, Dampfwolken, Proteste), Combo und Belohnungen.
- **Vier feste Plätze** mit den Nummern 0 bis 3. Farbe und Standardname jedes Platzes stehen in `data/game_values.json` unter `coop.slot_colors` und `coop.slot_names`.
- **Client-Eingaben sind Vorschläge.** Der Host prüft jeden Eingabe-Frame und lehnt ungültige oder verdächtige Frames ab.
- **Gemeinsamer Start:** Die Lobby hat einen Seed. Daraus werden Planet-Seed und Event-Seed deterministisch abgeleitet.
- **Kein Cheaten durch Spätbeitritt:** Ein Spätbeitritt bekommt einen Snapshot, den nur der Host erzeugen darf.

## Werte in `data/game_values.json`

| Schlüssel | Bedeutung | Wert |
| --- | --- | --- |
| `coop.max_players` | Anzahl der Plätze | 4 |
| `coop.protocol_version` | Version des Nachrichtenprotokolls | 1 |
| `coop.snapshot_version` | Version des Snapshots | 1 |
| `coop.tick_rate` | Host-Ticks pro Sekunde | 30 |
| `coop.default_port` | Vorgemerkter Port für einen späteren ENet-Transport | 24680 |
| `coop.max_input_age_ticks` | So viele Ticks darf ein Eingabe-Frame alt sein | 30 |
| `coop.max_future_ticks` | So weit darf ein Frame in der Zukunft liegen | 2 |
| `coop.reconnect_grace_seconds` | Gnadenzeit für eine Wiederverbindung | 20,0 |
| `coop.max_name_length` | Längster Spielername | 16 |
| `coop.seed_salt` | Salz für die Seed-Ableitung | 7719 |
| `coop.transport` | Hinweistext zum fehlenden Transport | „nicht verbunden (ENet oder Steam-Lobby folgt)“ |

## Aufbau im Code

Das Grundgerüst ist der Autoload `Coop` in `scripts/core/coop.gd`. Die Planet-Schnittstelle liegt in `scripts/game/planet.gd` (`export_state`, `import_state`).

### Plätze und Lobby

- `reset_lobby(seed, planet_id)` legt vier freie Plätze an und setzt Tick, Seed und Planet.
- `join(slot, name, peer_id)` belegt einen Platz. Leere Namen werden durch den Standardnamen ersetzt, zu lange Namen gekürzt. Ein Peer kann nur einen Platz haben.
- `auto_join(name, peer_id)` nimmt den ersten freien Platz oder meldet `lobby_voll`.
- `leave(slot)` gibt den Platz frei und merkt sich Name, Peer und Wiederverbindungs-Code.
- `reconnect(slot, token, peer_id)` stellt den Platz innerhalb der Gnadenzeit wieder her.
- `lobby_summary()` liefert eine Übersicht für eine spätere Lobby-Anzeige.

### Nachrichten

Jede Nachricht ist ein JSON-Objekt mit `v` (Protokollversion) und `type`.

| Typ | Richtung | Zweck |
| --- | --- | --- |
| `hello` | Client → Host | Beitrittswunsch (kommt in Etappe 6 nur als Typ vor) |
| `welcome` | Host → Client | Bestätigung mit Platz, Farbe und Code |
| `input` | Client → Host | Eingabe-Frame pro Tick |
| `snapshot` | Host → Client | Weltzustand für Spätbeitritt oder Abgleich |
| `ping` | beide | Lebenszeichen |
| `bye` | beide | Verlassen |

`decode_frame(text)` prüft JSON-Form, Version und Typ. Unbekannte Typen und falsche Versionen werden abgelehnt.

### Eingabe-Frame

`make_input_frame(slot, seq, tick, aim, lmb, rmb, wind)` erzeugt:

```json
{"v":1,"type":"input","slot":1,"seq":42,"tick":1337,"aim":[0.52,0.48],"lmb":true,"rmb":false,"wind":false}
```

- `seq` ist eine je Platz streng steigende Sequenznummer.
- `tick` ist der Client-Tick, in dem die Eingabe entstand.
- `aim` ist die Mausposition auf dem Planeten-Bildschirm, auf 0 bis 1 begrenzt.
- `lmb`, `rmb`, `wind` sind Wahr/Falsch-Flags für Bügeln, Dampfstoß und Windböe.
- Ein Frame bleibt unter 512 Bytes.

### Prüfung durch den Host

`host_accept_input(frame)` und `host_accept_encoded(text)` prüfen in dieser Reihenfolge:

1. Version gleich `protocol_version`.
2. Typ ist `input`.
3. Platz und Sequenz sind Zahlen; der Platz existiert und ist besetzt.
4. Sequenz ist größer als die letzte Sequenz des Platzes (Replay-Schutz).
5. Tick liegt im Fenster `host_tick - max_input_age_ticks` bis `host_tick + max_future_ticks`.
6. Ziel besteht aus zwei Zahlen; der Host begrenzt sie auf 0 bis 1.
7. `lmb`, `rmb` und `wind` sind echte Wahr/Falsch-Werte.

Jede Ablehnung zählt der Host mit und nennt einen Grund (zum Beispiel `alter_frame`, `zu_alt`, `zu_neu`, `slot_frei`, `ziel_ungueltig`, `flag_ungueltig`). Angenommene Frames landen am Platz (`seq`, `last_input_tick`, `last_input`). Das Anwenden auf den Planeten (mehrere Eisen, gemeinsames Bügeln) ist Aufgabe des späteren Transports und der Spielschleife.

## Deterministische Seeds

Der Host erzeugt Zufall nur aus Seeds, damit alle Spieler dieselben Ereignisse sehen:

- `Coop.planet_seed(planet_id, lobby_seed)` mischt den Planeten-Seed aus den Spielwerten, den Lobby-Seed und `coop.seed_salt`.
- `Coop.event_seed(tick, salt)` liefert den Zufall für ein Ereignis in einem Tick, zum Beispiel Dampfwolken, Protest-Sprüche oder Automatik-Bewegungen.
- `Coop.mix_seed(a, b, c)` ist eine feste, rein ganzzahlige Mischfunktion und liefert immer eine positive Zahl.

Gleiche Eingaben ergeben auf jedem Rechner denselben Wert. Der bestehende `level_seed` in `game_world.gd` bleibt für den Einzelspieler erhalten; ein späterer Koop-Start kann ihn aus `planet_seed()` setzen.

## Snapshot für Spätbeitritt

Der Host erfasst den Zustand und verpackt ihn:

```gdscript
var state := Coop.capture_world_state(world)
Coop.set_tick(host_tick)
var snap := Coop.make_snapshot(state)
var text := Coop.encode_snapshot(snap)
```

Der Snapshot enthält:

- `v` (Snapshot-Version), `protocol`, `authority: "host"`, `tick`, `planet_id`, `seed`
- `slots` (alle vier Plätze)
- `state`: Planet-ID, Level-Seed, Zeit, Hitze, Dampf, Combo, Max-Combo, Schrumpfung, Zufallsstand als Text, Statistik sowie den Planeten-Zustand aus `IronPlanet.export_state()`:
  - `remaining`: alle Faltenstände als Base64 (PackedFloat32Array)
  - `brands`: Brandflecken mit Richtung als Zahlentripel, Stärke und Radius
  - `next_brand_id`

Der Client prüft mit `validate_snapshot()` (Version, Protokoll, `authority == "host"`, Tick, Seed, Zustand, Platzliste) und stellt mit `Coop.apply_snapshot(snap, world)` wieder her:

- `IronPlanet.import_state()` prüft Länge und Inhalt der Falten Daten, setzt Brandflecken, berechnet die gewichtete Restfalte neu und baut das Mesh neu.
- `Coop.apply_world_state()` setzt zusätzlich Zeit, Hitze, Dampf, Combo, Statistik, Zufallsstand und Schrumpfung. Ein Zustand für einen anderen Planeten oder mit kaputten Daten wird abgelehnt und verändert die Welt nicht.

Der Snapshot ist als JSON einige zehntausend Zeichen groß (Falten als Base64) und ist für einen späteren Abgleich über das Netz gedacht, nicht für jeden Tick.

## Ablauf eines späteren Online-Spiels

1. Host startet Lobby mit Seed und Planet (`reset_lobby`, `join(0, Hostname, peer_id)`).
2. Clients verbinden sich (Transport), schicken `hello`; Host antwortet mit `join()` bzw. `welcome` oder `reconnect()`.
3. Host startet die Welt, setzt Tick 0 und verteilt Eingabe-Frames pro Tick.
4. Host prüft Frames mit `host_accept_input()`, wendet sie an und verschickt in festen Abständen Zustandsabgleiche.
5. Spätbeitritt: Host schickt `make_snapshot()`; Client prüft und wendet `apply_snapshot()` an.
6. Verbindungsabbruch: `leave()`; innerhalb der Gnadenzeit darf der Client mit Platznummer und Code über `reconnect()` zurück.
7. Spielende: Der Host berechnet Belohnungen und Speicherstände je Platz.

## Was noch fehlt (bewusst)

- Transport (ENet mit `default_port` oder Steam-Lobby über `SteamBridge`/GodotSteam).
- Lobby-Oberfläche und Einladungen.
- Mehrere Eisen in einer Welt (jeder Platz mit eigener Kamera und eigenem Zeiger; der Host wendet die Frames an).
- Zustandsabgleich für laufende Wolken, Proteste und Automatik (als Events mit `event_seed` geplant).
- Rollen für den Host-Wechsel und Beitrittsprüfung über Steam.

## Tests

Die Testsuite prüft in `_test_etappe6()`: vier Plätze, Farben und Namen aus den Spielwerten, Beitritt, Ablehnung besetzter oder ungültiger Plätze, fünfter Spieler, Standardname, Namenskürzung, doppelter Peer, Lobby-Übersicht, Frame-Kodierung und -Dekodierung, alle Host-Prüfungen (Replay, zu alt, zu neu, freier Platz, Zielbegrenzung, kaputtes Ziel, falsche Flags, kaputte Frames), Verlassen, Reconnect mit falschem Code, auf besetztem Platz, mit abgelaufener Zeit und ohne offene Verbindung, deterministische Seeds, Snapshot mit der echten Welt (Erfassen, Kodieren, Prüfen, manipulierte Autorität und Version, Wiederherstellen nach Zerstören der Welt, Ablehnung fremder und kaputter Zustände) sowie die Einbindung in den Spielstand.
