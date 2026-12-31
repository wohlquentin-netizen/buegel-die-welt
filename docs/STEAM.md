# Steam-Schicht (Etappe 6)

**GodotSteam ist nicht Teil dieses Projekts.** Es wird nichts vorgetäuscht: Ohne die Erweiterung läuft das Spiel vollständig offline, und der Steam-Adapter merkt sich Erfolge nur lokal. Dieses Dokument beschreibt, was vorbereitet ist und wie eine echte Aktivierung später aussieht.

## Was vorbereitet ist

Der Autoload `SteamBridge` (`scripts/core/steam_bridge.gd`) kapselt alle Steam-Aufrufe an einer Stelle.

- **Erkennung:** `detect()` prüft `Engine.has_singleton("Steam")`. Nur wenn die GodotSteam-Erweiterung installiert und aktiv ist, ist der Adapter verfügbar.
- **Initialisierung:** `init_steam()` ruft `Steam.steamInitEx(app_id, true)` (oder `steamInit`, falls vorhanden) mit der App-ID aus `data/game_values.json`. Klappt das nicht oder läuft kein Steam-Client, fällt der Adapter auf Offline zurück und nennt den Grund in `get_reason()`.
- **Status:** `get_status()` liefert Modus (`offline` oder `steam`), Verfügbarkeit, App-ID, Grund, Anzahl bekannter, freigeschalteter und vorgemerkter Erfolge sowie den Cloud-Status.
- **Erfolge:** `evaluate_achievements(context)` wertet die Schwellenwerte aus den Spielwerten aus und schaltet passende Erfolge frei. Online geht der Erfolg direkt an Steam (`setAchievement`, danach `storeStats`). Offline wird er lokal vermerkt und in eine Warteschlange gelegt; `flush_pending()` würde die Warteschlange später an Steam nachreichen.
- **Kontext:** `context_from_completion(summary, save)` und `context_from_save(save)` bauen die Werte aus Zusammenfassung und Spielstand. Der Spielstand (`scripts/core/save_manager.gd`) meldet jeden abgeschlossenen Planeten und jeden Werkstattkauf an den Adapter; `complete_planet()` gibt die neu freigeschalteten Erfolge als `achievements_new` zurück.
- **Cloud:** `cloud_status()` und `cloud_hint()` melden den Stand ehrlich: Im Offline-Modus ist nichts aktiv; Spielstand (`user://savegame.json`) und Einstellungen (`user://settings.cfg`) bleiben lokal. Ein echter Cloud-Upload ist nicht eingebaut.

## Erfolge und Auslöser

Alle sieben Erfolge stehen mit deutschem Namen in `data/game_values.json` unter `steam.achievements`. Die Schwellenwerte stehen unter `steam.thresholds`.

| ID | Name | Auslöser | Schwelle |
| --- | --- | --- | --- |
| `FIRST_PLANET` | Erster Planet glatt gebügelt | Erster abgeschlossener Planet | 1 Planet |
| `ALL_PLANETS` | Alle sechs Planeten glatt gebügelt | Alle sechs Planeten abgeschlossen | `thresholds.all_planets` = 6 |
| `NO_BRAND` | Einen Planeten ohne Brandfleck geschafft | Abschluss mit 0 Brandflecken | 0 |
| `SILK_MASTER` | Seidenmond ohne Brandfleck geschafft | Seidenmond mit 0 Brandflecken abgeschlossen | 0 |
| `WIND_LORD` | Fünf Dampfwolken mit Windböen verjagt | Summe verjagter Dampfwolken | `thresholds.wind_lord_clouds` = 5 |
| `COMBO_MAX` | Bügel-Combo x5 erreicht | Höchste Combo im Abschluss | `thresholds.combo_max` = 5 |
| `FLEET_ADMIRAL` | Orbitflotte in der Werkstatt gekauft | Werkstattstufe 5 gekauft | `thresholds.fleet_tier` = 5 |

## Aktivierung mit GodotSteam

Diese Schritte sind nicht in dieser Umgebung getestet, weil hier weder GodotSteam noch ein Steam-Client läuft. Sie sind die übliche Reihenfolge für Godot 4.3.

1. **GodotSteam für Godot 4.3 besorgen:** passende Version der GodotSteam-Erweiterung (GDExtension) von der offiziellen Quelle laden und in das Projekt einbinden (Ordner `addons/godotsteam/` mit Erweiterung und der passenden Bibliothek für Windows und Linux). Die Signatur des Steam-Singletons muss `Steam` sein.
2. **Steamworks vorbereiten:** Im Steamworks-Partnerbereich eine eigene App anlegen (oder die vorhandene App-ID verwenden). Für Tests ist in den Spielwerten die App-ID `480` (Spacewar, Valves öffentliche Test-App) eingetragen; für eine echte Veröffentlichung `steam.app_id` in `data/game_values.json` auf die eigene App-ID setzen.
3. **App-ID-Datei:** Für lokale Tests `steam_appid.txt` mit der App-ID neben die ausführbare Datei legen (nicht ins Release-ZIP für Spieler).
4. **Steam-Client starten** und mit einem Account anmelden, der die App besitzt oder testen darf.
5. **Import und Start:** Projekt in Godot öffnen bzw. das Spiel starten. `SteamBridge._ready()` erkennt das Singleton, ruft `init_steam()` auf und meldet danach `mode = "steam"`.
6. **Erfolge im Partnerbereich anlegen:** Jede ID aus der Tabelle oben muss im Steamworks-Partnerbereich unter „Erfolge“ mit demselben API-Namen angelegt werden (Anzeigename, Beschreibung, Icon). Steam setzt nur Erfolge, die dort existieren.
7. **Prüfen:** `SteamBridge.get_status()` muss `online: true` liefern. Nach einem Abschluss mit 0 Brandflecken sollte `FIRST_PLANET` und `NO_BRAND` im Steam-Client erscheinen.

## Offline-Verhalten

- `detect()` findet kein Singleton: Modus `offline`, Grund „GodotSteam nicht gefunden – Offline-Modus“.
- `init_steam()` liefert `ok: false` mit demselben Grund und verändert nichts.
- `evaluate_achievements()` legt neue Erfolge in `_unlocked` und `_pending` ab; `unlock_achievement()` meldet `queued: true, mode: "offline"`.
- `flush_pending()` sendet offline nichts und gibt `0` zurück.
- Ein Neustart des Spiels leert die lokale Warteschlange wieder; sie ist bewusst nicht im Spielstand gespeichert, damit Offline-Erfolge nicht fälschlich als Steam-Erfolge gelten.

## Was noch fehlt (bewusst)

- Echte App-ID, Steamworks-Einträge und Icons für die Erfolge.
- Steam-Statistiken (Stats) über die reine Erfolgsfreischaltung hinaus.
- Steam Cloud: Spielstand und Einstellungen müssten über die Remote-Storage-Schnittstellen von GodotSteam geschrieben und gelesen werden; bisher gibt es nur den Status und den Hinweis.
- Steam-Lobby als Transport für den Koop (siehe `docs/COOP.md`); der Adapter ist dafür vorbereitet, enthält aber keine Lobby-Aufrufe.
- Ein Test mit laufendem Steam-Client und angemeldetem Account.

## Tests

Die Testsuite prüft in `_test_etappe6()`: GodotSteam ist nicht eingebunden, Offline-Start mit Grund, sauberer Offline-Rückfall von `init_steam()`, App-ID und sieben bekannte Erfolge, Ablehnung unbekannter Erfolge, leere Auswertung ohne Kontext, Freischaltung und Vormerkung von `FIRST_PLANET`, `NO_BRAND`, `SILK_MASTER`, `WIND_LORD`, `COMBO_MAX`, `ALL_PLANETS` und `FLEET_ADMIRAL`, keine doppelte Vergabe, leeres `flush_pending()` offline, Cloud-Status im Offline-Modus, Zurücksetzen sowie die Einbindung über `SaveManager.complete_planet()` und `SaveManager.buy_upgrade()`.
