# PLAN.md – Bügel die Welt

Ein herunterladbares 3D-Windows-Spiel mit Godot 4.3 (GDScript). Kein Browserspiel.
Ein zerknitterter Planet wird mit einem Bügeleisen glatt gebügelt. Falten sind Berge.
Mit Knöpfen kauft man größere Eisen, Roboter, Dampfwalzen und eine Orbitflotte.

## Leitplanken

- **Eine Werte-Datei:** Alle Spielwerte (Planeten, Stoffe, Upgrades, Chaos, Belohnungen, Kamerawerte, Texte) liegen in `data/game_values.json`.
- **Deutsch:** Jede sichtbare Oberfläche und alle Spieltexte sind auf Deutsch.
- **Streamer-freundlich:** Sofort verständliche Bilder, große Momente, Vorher-nachher-Zeitraffer, Abschlusskarte.
- **Sauber erweiterbar:** Koop für 4 Spieler ist als Host-autoritäre Architektur vorbereitet. Steam-Funktionen kommen zuletzt.
- **Jede Etappe wird getestet:** Godot-Headless-Tests, Import, lokaler Windows-Export, GitHub-Actions-Build als ZIP. Nicht testbare Punkte werden ehrlich benannt.

## Etappen

### Etappe 1 – Ein Planet, ein Eisen, Windows-Download
- [x] Godot-4.3-Projekt, zentrale Werte-Datei und Projektgerüst
- [x] 3D-Welt: Weltraum, zerknitterter Baumwollball mit Faltenbergen, Kamera, Eisen
- [x] Kern: Linke Maustaste bügelt Falten weg, Fortschritt bis 100 %, Knöpfe, einfaches Ergebnis
- [x] Hauptmenü, HUD, Einstellungen (Lautstärke, Maus, Vollbild), Speichern
- [x] GitHub Actions: bei jedem Push automatisch Windows-EXE als ZIP bauen und als Release + Artefakt bereitstellen
- [x] Tests: Daten, Glättung, Speichern, Szenenstart, Windows-Export

### Etappe 2 – Planeten, Stoffe und Werkstatt
- [x] Sechs Planeten mit eigenen Stoffen: Baumwolle, Seide (brennt leicht), Jeans (zäh), Samt, Wolle, Leinen
- [x] Planetenauswahl mit Freischaltung, Bestzeiten und Sternen
- [x] Werkstatt mit sechs Stufen: Reisebügeleisen → Dampfbügeleisen → Dampf-Koloss → Bügelroboter → Dampfwalze → Orbitflotte
- [x] Upgrades wirken sichtbar und spielerisch: Fläche, Dampf, Automatik-Roboter, Orbit-Bügelstrahlen
- [x] Tests: Freischaltung, Kauflogik, Upgrades, Autos, Belohnungen

### Etappe 3 – Chaos
- [x] Brandflecken: Überhitzen brennt Löcher in den Stoff; Dampfstoß reinigt
- [x] Dampfwolken: fliegen den Planeten an, lassen ihn einlaufen und neue Falten wachsen; Windböe wehrt sie ab
- [x] Winzige protestierende Bewohner mit Schildern, Sprüchen, Flucht-Reaktionen und Aufgabe bei 100 %
- [x] HUD und Momente für Hitze, Dampf, Chaos, Wind und Protest
- [x] Tests: Brandrisiko, Reinigung, Wolken-Einschlag, Einlaufen, Windböe, Proteste

### Etappe 4 – Streamer-taugliche Show
- [x] Witzige Momente und Ereignis-Feed, sofort lesbar
- [x] Vorher-nachher-Zeitraffer aus echten Zwischenbildern der 3D-Welt
- [x] Abschlusskarte („Bügel-Zeugnis“) mit Sternen, Werten, Vorher/Nachher und PNG-Export
- [x] Streamer-Ansicht (Tab) mit großem Ticker, Live-Moment und aufgeräumter Anzeige
- [x] Tests: Zeitraffer-Fallback, Ergebnisberechnung, Karte, Streamer-Umschaltung

### Etappe 5 – Bedienung, Einstellungen, Feinschliff
- [x] Pause-Menü, Hilfe-/Steuerungsseite, Einsteiger-Tipps
- [x] Einstellungen vollständig: Lautstärken, Maus, Vollbild, Streamer, Tipps, Wackeln; Spielstand zurücksetzen
- [x] Soundkulisse (prozedural erzeugte Effekte und Musik) und Barrierefreiheit der Anzeigen
- [x] Fehlerbehebung aus Tests der ersten vier Etappen
- [x] Tests: Einstellungen, Pause, Tipps, Audio-Erzeugung, kompletter Durchlauf

### Etappe 6 – Koop-Grundgerüst, Steam zuletzt, Release
- [x] Koop-Architektur für 4 Spieler: Plätze, Protokoll, Host-Autorität, deterministische Seeds, Snapshot-Schnittstelle, Doku
- [x] Steam-Schicht zuletzt: optionaler Adapter, Achievement-Zuordnung, Cloud-Hinweis, Aktivierungsanleitung
- [x] README, Testbericht, finale Release-Prüfung und finales Windows-ZIP
- [x] Tests: Protokoll/Plätze, Steam-Offline-Fallback, vollständiger Testlauf, finaler Export

## Koop-Architektur (Etappe 6, umgesetzt – Details in `docs/COOP.md`)

- Host ist alleinige Autorität über Planetenzustand, Chaos und Belohnungen.
- Vier feste Plätze (0–3) mit Farbe, Name und eigenem Eisen.
- Eingaben sind kleine, versionierte Eingabe-Frames pro Tick; der Host prüft und wendet sie an.
- Der Planet startet aus einem gemeinsamen Seed; Automatik, Wolken und Proteste nutzen den Host-Zufall.
- Beitritt über Lobby, Snapshot für Spätbeitritt, Reconnect über Slot-Nummer. Transport später ENet oder Steam-Lobby.

## Steam-Schicht (Etappe 6, umgesetzt – Details in `docs/STEAM.md`)

- GodotSteam ist nicht im Projekt enthalten und wird nicht vorgetäuscht.
- Ein optionaler Adapter erkennt eine vorhandene GodotSteam-Erweiterung und fällt sonst sauber auf Offline zurück.
- Achievements sind in `data/game_values.json` zugeordnet; die Aktivierung braucht eine echte Steam-App-ID und die Steamworks-Dateien.
- Schritt-für-Schritt-Anleitung in `docs/STEAM.md`.

## Testgrenzen (ehrlich)

- Die Windows-EXE wird auf Linux gebaut und mit GitHub Actions unter Windows-nahen Bedingungen paketiert. Ein echter Start auf einem Windows-PC kann hier nur eingeschränkt oder nicht geprüft werden; das wird im Testbericht benannt.
- Audio wird erzeugt und auf gültige Streams geprüft, aber hier nicht mit Ohren beurteilt.
- Online-Koop ist bewusst nur Architektur und Protokoll, kein fertiger Netzwerkmodus.
- Echte Steam-Funktionen benötigen die Steamworks-Umgebung und werden nur als optionaler Adapter vorbereitet.
