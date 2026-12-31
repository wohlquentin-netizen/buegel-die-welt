# Testbericht – Bügel die Welt

Dieser Bericht sagt ehrlich, was geprüft wurde und was nicht. Stand: Etappe 1 (31.12.2026).

## Etappe 1 – Ein Planet, ein Eisen, Windows-Download

### Automatische Tests

- Godot 4.3 (stable) importiert das Projekt ohne Skriptfehler.
- Testsuite `tests/test_runner.tscn`: **100 bestanden, 0 fehlgeschlagen**.
  - Gelaufen im Headless-Modus **und** mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe, OpenGL 4.5 Core).
  - Geprüft: Spielwerte, Regeln, Spielstand, Einstellungen/Audio-Erzeugung, Planeten-Mesh (Falten, Normalen, Glätten, Brandfleck, Reinigung, Nachfalten, Feinschliff), Eisen-Stufen 0–5, Hauptablauf (Menü, Start, Pause, Einstellungen, Hilfe, simulierte Bügel-Eingabe, Abschluss, Ergebnis, zurück ins Menü).
- Shader `planet_fabric.gdshader` und `atmosphere.gdshader` wurden im echten Renderer kompiliert und ohne Fehlermeldung dargestellt.

### Sichtprüfung mit Screenshots (1280 × 720, echter Renderer)

Angesehen und geprüft: Hauptmenü mit 3D-Planet, Hilfe, Einstellungen, laufendes Spiel mit HUD, Pause, Ergebniskarte, Streamer-Ansicht.

Dabei gefunden und behoben:

- Der Hinweis im oberen HUD-Balken wurde bei „Zu heiß!“ abgeschnitten → Text gekürzt und Umbruch aktiviert.
- Das Hilfemenü zeigte schon Tasten für spätere Etappen (Leertaste, B) → Einträge erscheinen erst ab ihrer Etappe.
- Das Bügeleisen schwebte im Attract-Modus sichtbar vor dem Menü-Planeten → dort ausgeblendet.
- `TorusMesh` verursachte im Headless-Dummy-Renderer Fehlermeldungen (`mesh_get_surface_count`) → durch eigene Ring-Meshes (`MeshFactory.make_torus`) ersetzt.

### Windows-Build

- Lokal auf Linux mit den offiziellen Godot-4.3-Exportvorlagen gebaut:
  - `BuegelDieWelt.exe`: PE32+ (GUI), x86-64, ca. 81 MB, PCK eingebettet (inkl. `data/game_values.json` und beiden Schriften).
  - ZIP `BuegelDieWelt-Etappe-1-Windows-x86_64.zip`: ca. 29 MB, SHA-256 `ff957133d67a76761c9e52cf9ffdc921c748a41cce72153f5d1d67b34c4b10a0`.
- GitHub Actions: Workflow `.github/workflows/windows-build.yml` baut bei jedem Push auf `main`/`master` Tests, Windows-EXE, ZIP, Artefakt und Release `etappe-1`.
- **Erster CI-Lauf 52925796842:** fehlgeschlagen. Der Bootstrap-Schritt spielte eine veraltete Workflow-Datei aus dem Quellarchiv ein; der Push mit `GITHUB_TOKEN` wurde deshalb abgelehnt (GitHub lässt Workflow-Änderungen damit nicht zu). Behoben: Das Archiv wird beim Entpacken ohne `.github` eingespielt.
- **Zweiter CI-Lauf 52926163713 (Commit 37c5362):** alle 13 Schritte erfolgreich – Quellcode-Commit auf `main`, Headless-Testlauf, OpenGL-Testlauf unter Xvfb/Mesa, Windows-Export, ZIP, Artefakt und Release.
  - Release: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/tag/etappe-1`
  - `BuegelDieWelt-Etappe-1-Windows-x86_64.zip`: 30.397.912 Bytes (30,4 MB), SHA-256 laut Release: `7fc9cae0a3edf9587de2b6a78a518dceb012be1268e621b4ddb1b987fcba0166`.
  - Die Testläufe im CI liefen mit derselben Suite (lokal 100 bestanden, 0 fehlgeschlagen); die CI-Schritte endeten mit Exit-Code 0.
  - Die Zahlen aus dem CI-Testprotokoll wurden nicht einzeln abgelesen; die lokalen Läufe (Headless und Xvfb) ergaben 100 bestanden, 0 fehlgeschlagen.

### Was nicht geprüft werden konnte

- **Start der Windows-EXE auf echtem Windows:** In dieser Umgebung gibt es kein Windows und kein Wine. Geprüft sind nur Export, PE-Format, Größe und Inhalt des eingebetteten Pakets.
- **Gefühl mit echter Maus/Tastatur:** Eingaben wurden über die Testschnittstelle der Welt simuliert; ein Mensch hat das Spiel nicht durchgespielt.
- **Ton mit Ohren:** Effekte und Musik werden prozedural erzeugt und sind auf gültige Streams getestet. Wie sie klingen, ist nicht beurteilt.
- **Andere Auflösungen/Seitenverhältnisse:** Sichtprüfung nur bei 1280 × 720. Das Layout ist auf Skalierung ausgelegt, aber nicht auf jedem Monitor geprüft.
- **Echte Grafikleistung:** Der Testrenderer war Software (llvmpipe), keine echte Grafikkarte.
- **Steam und Online-Koop:** Absichtlich noch nicht enthalten (Etappen 5/6 bzw. 6).
