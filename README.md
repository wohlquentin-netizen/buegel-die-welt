# Bügel die Welt

Ein herunterladbares 3D-Spiel für Windows, gebaut mit Godot 4.3 und GDScript.
Ein zerknitterter Planet, Berge aus Falten, ein Bügeleisen – und winzige Bewohner, die ihre Falten verteidigen wollen.

## Windows-Download

Jede Etappe wird automatisch von GitHub Actions getestet, als Windows-EXE exportiert und als ZIP veröffentlicht:

- Releases: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases`
- Neueste Etappe: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/latest`
- Jeder Build liegt zusätzlich als Actions-Artefakt bereit.

ZIP entpacken und `BuegelDieWelt.exe` starten. Keine Installation nötig.

## Aktueller Stand

**Etappe 6 – Koop-Grundgerüst, Steam-Schicht, Release (Version 1.0.0)**

- Koop-Grundgerüst für vier Spieler (Autoload `Coop`): vier Plätze mit Farbe und Standardname, Lobby mit Seed, Beitritt, Verlassen und Wiederverbindung mit Gnadenzeit
- Protokoll v1 mit versionierten Eingabe-Frames; der Host prüft Version, Platz, Sequenz, Tick-Fenster, Ziel und Flags und lehnt ungültige Frames mit Grund ab
- Deterministische Seeds für Planet und Ereignisse, Snapshot-Schnittstelle mit Host-Autorität (Spätbeitritt) inklusive Export und Import des Planeten-Zustands
- Steam-Adapter (Autoload `SteamBridge`): erkennt GodotSteam, startet offline sauber, merkt sieben Erfolge offline vor und meldet Cloud ehrlich als inaktiv; GodotSteam selbst ist nicht eingebunden
- Spielstand meldet Abschluss und Werkstattkauf an den Steam-Adapter; neue Erfolge kommen mit `complete_planet()` zurück
- **Kein Online-Modus:** Es gibt noch keinen Transport und keine Lobby-Oberfläche – nur die Architektur. Details in [docs/COOP.md](docs/COOP.md) und [docs/STEAM.md](docs/STEAM.md)
- 3D-Weltraum mit zerknitterten Planeten, Faltenbergen und Atmosphäre
- Sechs Planeten mit eigenen Stoffen: Baumwolle, Seide (brennt leicht), Jeans (zäh), Samt, Wolle, Leinen
- Planetenauswahl mit Freischaltung, Bestzeiten und Sternen
- Werkstatt mit sechs Stufen: Reisebügeleisen, Dampfbügeleisen, Dampf-Koloss, Bügelroboter, Dampfwalze, Orbitflotte
- Bügelroboter und Orbitflotte bügeln automatisch mit; Kauf auch mitten im Spiel (Taste B)
- Chaos: Überhitzen brennt Brandflecken in den Stoff, der Dampfstoß reinigt sie wieder
- Dampfwolken fliegen den Planeten an, lassen ihn einlaufen und drücken neue Falten hinein; die Windböe (Leertaste) und der Dampfstoß wehren sie ab
- Winzige protestierende Bewohner mit Schildern, Sprüchen und Fluchtreaktionen; bei 100 % geben sie auf
- Bügeln mit linker Maustaste, Temperatur, Dampfstoß (rechte Maustaste), Combo
- Ereignis-Feed: die letzten witzigen Momente mit Uhrzeit, sofort lesbar unten in der Mitte
- Vorher-nachher-Zeitraffer aus echten Zwischenbildern der 3D-Welt (inkl. sauberem Fallback, wenn keine Aufnahmen vorliegen)
- Abschlusskarte „Bügel-Zeugnis“ mit Sternen, Werten, Auszahlung, Zeitraffer-Wiedergabe und „Zeugnis als PNG“-Export
- Streamer-Ansicht (Tab): großer Ticker mit Live-Lage, großer Live-Moment, aufgeräumte Anzeige ohne Detail-Panels
- Pause-Menü mit wechselndem Einsteiger-Tipp, Hilfe & Steuerung, Einstellungen, Werkstatt, Neustart und Hauptmenü
- Hilfe- und Steuerungsseite (auch aus der Pause und mit F1) mit allen Steuerungen und fünf Tipps
- Einsteiger-Tipps als Ablauf (Bügeln, Temperatur, Dampfwolken, Kamera), abschaltbar und einmalig gespeichert
- Einstellungen: Lautstärken, Maus-Empfindlichkeit, Vollbild, Streamer-Ansicht, Bildschirm-Wackeln, Einsteiger-Tipps, Große Schrift, Standard wiederherstellen und Spielstand zurücksetzen mit Sicherheitsabfrage
- Soundkulisse: prozedurale Weltraum-Kulisse unter der Musik, neue Klänge für Pause, Weiter und Tipp, leisere Musik in der Pause
- Hauptmenü, HUD mit Chaos-Anzeige, Pause, Einstellungen, Hilfe, Speichern
- Automatischer Windows-Build als ZIP (GitHub Actions), Release `etappe-6`

Alle sechs Etappen sind umgesetzt; der Etappenplan steht in [PLAN.md](PLAN.md).

## Steuerung

| Eingabe | Wirkung |
| --- | --- |
| Linke Maustaste halten | Bügeln |
| Rechte Maustaste halten | Dampfstoß (kühlt, reinigt Brandflecken, lässt Dampfwolken platzen) |
| Leertaste | Windböe gegen Dampfwolken |
| A / D oder Pfeiltasten | Kamera drehen |
| Mittlere Maustaste ziehen | Kamera frei drehen |
| Mausrad | Zoom |
| B | Werkstatt öffnen |
| Esc | Pause / Menü |
| Tab | Streamer-Ansicht mit Ticker und Live-Moment |
| F1 | Hilfe & Steuerung (auch aus der Pause) |

## Projekt

- Engine: Godot 4.3 (GL Compatibility), GDScript, 3D
- Alle Spielwerte: `data/game_values.json`
- Szenenstart: `scenes/main.tscn`
- Tests: `godot --headless --path . res://tests/test_runner.tscn`
- Koop-Architektur: `docs/COOP.md`
- Steam-Schicht: `docs/STEAM.md`
- Windows-Export: `tools/build_windows.sh`
- Schriften: Bangers und Varela Round (SIL Open Font License), werden von `tools/fetch_fonts.sh` geladen.

## Ehrliche Testgrenzen

- Der Windows-Export wird auf Linux mit den offiziellen Godot-Vorlagen gebaut. Ein echter Start auf einem Windows-PC ist in dieser Umgebung nicht möglich und wird in `docs/TESTBERICHT.md` benannt.
- Audio wird erzeugt und auf gültige Streams geprüft, hier aber nicht mit Ohren beurteilt.
- Online-Koop ist nur als Architektur vorhanden: kein Transport, kein Netzwerkbetrieb und keine Lobby-Oberfläche; geprüft sind Plätze, Protokoll, Host-Prüfungen, Seeds und Snapshots.
- Steam ist nur offline geprüft: GodotSteam ist nicht eingebunden, es gibt keinen Test mit laufendem Steam-Client, keinen Steamworks-Eintrag und keine echte Cloud.
