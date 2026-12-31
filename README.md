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

**Etappe 1 – Ein Planet, ein Eisen, Windows-Download**

- 3D-Weltraum mit zerknittertem Baumwollball, Faltenbergen und Atmosphäre
- Bügeln mit der linken Maustaste, Temperatur, Dampfstoß (rechte Maustaste), Combo
- Hauptmenü, HUD, Pause, Einstellungen, Hilfe, Speichern, Ergebnisanzeige
- Automatischer Windows-Build als ZIP (GitHub Actions)

Die nächsten Etappen (Planeten & Werkstatt, Chaos, Streamer-Show, Feinschliff, Koop-Grundgerüst & Steam-Schicht) stehen in [PLAN.md](PLAN.md).

## Steuerung

| Eingabe | Wirkung |
| --- | --- |
| Linke Maustaste halten | Bügeln |
| Rechte Maustaste halten | Dampfstoß (kühlt, reinigt später Brandflecken) |
| A / D oder Pfeiltasten | Kamera drehen |
| Mittlere Maustaste ziehen | Kamera frei drehen |
| Mausrad | Zoom |
| Esc | Pause / Menü |
| Tab | Streamer-Ansicht (ab Etappe 4) |

## Projekt

- Engine: Godot 4.3 (GL Compatibility), GDScript, 3D
- Alle Spielwerte: `data/game_values.json`
- Szenenstart: `scenes/main.tscn`
- Tests: `godot --headless --path . res://tests/test_runner.tscn`
- Windows-Export: `tools/build_windows.sh`
- Schriften: Bangers und Varela Round (SIL Open Font License), werden von `tools/fetch_fonts.sh` geladen.

## Ehrliche Testgrenzen

- Der Windows-Export wird auf Linux mit den offiziellen Godot-Vorlagen gebaut. Ein echter Start auf einem Windows-PC ist in dieser Umgebung nicht möglich und wird in `docs/TESTBERICHT.md` benannt.
- Audio wird erzeugt und auf gültige Streams geprüft, hier aber nicht mit Ohren beurteilt.
