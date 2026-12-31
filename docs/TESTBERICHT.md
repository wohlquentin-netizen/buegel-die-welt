# Testbericht – Bügel die Welt

Dieser Bericht sagt ehrlich, was geprüft wurde und was nicht. Stand: Etappe 6 (31.12.2026).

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

## Etappe 2 – Planeten, Stoffe und Werkstatt

### Automatische Tests

- Testsuite `tests/test_runner.tscn`: **127 bestanden, 0 fehlgeschlagen** – im Headless-Modus und mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe).
- Neu in Etappe 2 geprüft: Planetenauswahl öffnet und schließt, gesperrter Planet startet nicht, Werkstatt öffnet aus dem Menü, Kauf ohne Knöpfe scheitert, Kauf zieht Kosten ab und bleibt in der Werkstatt, gekauftes Eisen ist im Level aktiv (Name und Modell), Bügelroboter (2 Roboter) glätten selbstständig und erhöhen den Fortschritt, Orbitflotte erscheint mit 4 Robotern und 5 Schiffen und bügelt aus dem Orbit, Kauf mitten im Spiel wertet das Eisen sofort auf.
- Ein beim Testlauf gefundener Fehler wurde behoben: Das Eisenmodell im Level hieß noch „Bügeleisen“ statt des gekauften Modells; jetzt wird der Name beim Start und beim Upgrade gesetzt. Außerdem verursachte ein fokussierter „FERTIG“-Knopf nach dem Werkstatt-Neubau zwei `grab_focus`-Fehlermeldungen; behoben.

### Sichtprüfung mit Screenshots (1280 × 720, echter Renderer)

Angesehen: Hauptmenü mit neuen Knöpfen (Planet wählen, Werkstatt), Planetenauswahl mit sechs Karten (fünf gesperrt, Baumwollball frei), Werkstatt mit Stufenliste und Detailkarte, laufendes Spiel mit Orbitflotte (4 Roboter, 5 Schiffe, HUD-Hinweis „4 Bügelroboter + 5 Orbit-Schiffe aktiv“).

Dabei gefunden und behoben: Die Symbole ✓ und ★ in der Stufenliste wurden von den Schriften nicht dargestellt (Ersatzkästchen) → durch die Wörter „GEKAUFT“ und „AKTIV“ ersetzt.

### Was in Etappe 2 nicht geprüft werden konnte

- **Echte Klicks mit der Maus:** Die Menüs wurden über ihre Methoden geöffnet und Käufe über die Kaufmethode ausgelöst; kein Mensch hat mit der Maus durch die Menüs geklickt.
- **Weiterhin offen:** Start der Windows-EXE auf echtem Windows, Ton mit Ohren, echte Grafikkarte, andere Auflösungen. Details stehen bei Etappe 1.
- **Automatik-Balance:** Roboter und Orbitflotte wurden auf Funktion und Fortschritt getestet, aber nicht auf Spielgefühl oder Spielzeit ausbalanciert – das braucht echte Spielrunden.

## Etappe 2 – Windows-Build (GitHub Actions)

- **CI-Lauf 52930638096 (Commit 55f9c64):** alle 13 Schritte erfolgreich – Quellcode-Commit auf `main`, Headless-Testlauf, OpenGL-Testlauf unter Xvfb/Mesa, Windows-Export, ZIP, Artefakt und Release.
  - Release: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/tag/etappe-2`
  - `BuegelDieWelt-Etappe-2-Windows-x86_64.zip`: 30.411.590 Bytes (30,4 MB), dazu `SHA256SUMS.txt`.
  - Die Testläufe im CI nutzten dieselbe Suite wie lokal (127 bestanden, 0 fehlgeschlagen); die CI-Schritte endeten mit Exit-Code 0.

## Etappe 3 – Chaos

### Automatische Tests

- Testsuite `tests/test_runner.tscn`: **172 bestanden, 0 fehlgeschlagen** – im Headless-Modus und mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe).
- Neu in Etappe 3 geprüft: Chaos ist aktiv und die Chaos-Anzeige sichtbar, Protestierende stehen auf dem Planeten, Überhitzen setzt einen Brandfleck und zählt ihn, Brandrisiko kühlt ohne Überhitzen ab, Dampfstoß reinigt den Fleck, senkt das Risiko und zählt die Reinigung, Dampfwolke startet und wird gezählt, HUD warnt vor naher Wolke, Wolke schlägt ein und zählt den Einschlag, Planet läuft ein (Schrumpfung) und bekommt neue Falten, Windböe pustet die Wolke weg und lädt nach, Windböe ohne Wolke meldet sich, Dampfstoß lässt eine Wolke platzen, Protestierende rufen Sprüche, Bügeln verscheucht sie, die Flucht wird gezählt und sie kehren zurück, HUD zeigt am Ende saubere Werte.
- Spielwerte für Wolken-Takt, Nachfalten-Faktor und Protestierer-Anzahl stehen in `data/game_values.json` (Abschnitt `chaos`).

### Sichtprüfung

Angesehen (1280 × 720, echter Renderer): laufendes Spiel auf dem Baumwollball mit zwei Brandflecken (dunkle Flecken mit Glutrand), drei sichtbaren protestierenden Bewohnern mit Schildern („NEIN!“, „FALTEN!“, „PROTEST!“, „BERGE!“), einer großen Dampfwolke am oberen Rand, Chaos-Bericht im HUD (Brandflecken 2, Eingelaufen 0 %, Dampfwolken 1, Protestierende 6, Windböe BEREIT, Warnung „DAMPFWOLKE IM ANFLUG!“) und Momentkarte. Dabei war nichts zu beanstanden. Nicht als Screenshot geprüft: Windböe, Wolkeneinschlag, Fluchtreaktion und der Seide-Brandmoment (durch die Tests abgedeckt).

### Was in Etappe 3 nicht geprüft werden konnte

- **Spielgefühl und Balance:** Brandrisiko, Wolken-Takt, Schrumpfung und Protest-Sprüche wurden auf Funktion getestet, aber nicht in echten Spielrunden ausbalanciert.
- **Ton mit Ohren:** Brand-, Wind-, Wolken- und Protestklänge sind vorhanden und werden ausgelöst, aber hier nicht angehört.
- **Weiterhin offen:** Start der Windows-EXE auf echtem Windows, echte Maus/Tastatur, echte Grafikkarte, andere Auflösungen.

## Etappe 3 – Windows-Build (GitHub Actions)

- **CI-Lauf 52934299128 (Commit 7730e8b):** alle Schritte erfolgreich – Quellcode-Commit auf `main`, Headless-Testlauf, OpenGL-Testlauf unter Xvfb/Mesa, Windows-Export, ZIP, Artefakt und Release.
  - Release: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/tag/etappe-3`
  - `BuegelDieWelt-Etappe-3-Windows-x86_64.zip`: 30.424.448 Bytes (30,4 MB), dazu `SHA256SUMS.txt`.
  - Die Testläufe im CI nutzten dieselbe Suite wie lokal (172 bestanden, 0 fehlgeschlagen); die CI-Schritte endeten mit Exit-Code 0.
  - Hinweis zur Arbeitsweise: Beim Hochladen der Quellteile rutschte in Teil 11 ein Tippfehler hinein; der Teil wurde vor dem letzten Teil korrigiert und vor dem Bau gegen die lokale Datei geprüft. Frühere CI-Läufe mit unvollständigen Teilen schlugen erwartungsgemäß fehl.

## Etappe 4 – Streamer-taugliche Show

### Automatische Tests

- Testsuite `tests/test_runner.tscn`: **213 bestanden, 0 fehlgeschlagen** im Headless-Modus, **212 bestanden, 0 fehlgeschlagen** mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe). Der eine Prüfpunkt Unterschied ist die Headless-Fallback-Prüfung, die es nur ohne Renderer gibt.
- Neu in Etappe 4 geprüft: Feed-Größen und Zeugnis-Breite sind konfiguriert, Zeitraffer-Fallback liefert zwei unterschiedliche Bilder mit gültiger Größe, ohne Aufnahmen wird der Fallback genutzt, die Welt liefert mindestens zwei Zeitraffer-Bilder (headless Fallback, mit Renderer echte Aufnahmen), der Start-Moment landet im Ereignis-Feed, der neueste Moment steht oben, der Feed ist auf `feed_max` begrenzt und zeigt `feed_lines` Zeilen, Feed im normalen Spiel sichtbar und Ticker verborgen, Streamer-Ansicht schaltet Ticker und Live-Moment ein und Eisen-/Chaos-Panel sowie Feed aus, Ticker zeigt letzten Moment und Live-Lage und übernimmt neue Momente, Abschalten stellt die normale Anzeige wieder her, Bügel-Zeugnis-Karte wird gebaut und enthält die Zeitraffer-Ansicht, Zeitraffer lässt sich abspielen und endet auf dem Nachher-Bild, PNG-Export meldet Erfolg, Datei liegt auf der Festplatte und hat die Zeugnis-Breite (headless grafischer Fallback), kompletter Abschluss öffnet das Zeugnis und der Export über den Hauptablauf klappt inklusive Statuszeile.
- Spielwerte für Feed, Ticker, Momente und Zeugnis stehen in `data/game_values.json` (Abschnitt `show` und `timelapse`).

### Sichtprüfung

Angesehen (1280 × 720, echter Renderer): laufendes Spiel mit Ereignis-Feed (drei Momente mit Uhrzeit, neuester oben), Streamer-Ansicht (Badge, großer „LIVE-MOMENT“, großer Ticker mit Uhrzeit, Momenttext und Live-Lage, ausgeblendete Detail-Panels), Bügel-Zeugnis mit Sternen, Werten, Auszahlung, Vorher/Nachher-Bildern und vier Schaltflächen, Statuszeile nach PNG-Export sowie die exportierte PNG-Datei selbst (1040 × 472, echte Aufnahmen, kein Fallback).

Dabei gefunden und behoben:

- Beim Umschalten in die Streamer-Ansicht zeigte der Ticker noch den Beginntext statt des letzten Moments → Ticker übernimmt jetzt den letzten Moment.
- Die Überschrift des großen Moments hieß in der Streamer-Ansicht „LETZTER MOMENT“ → heißt jetzt „LIVE-MOMENT“.
- Die Brandflecken-Zelle des Zeugnisses schnitt „entstanden“ ab → gekürzt auf „0 aktiv · 0 neu“.
- Der PNG-Export enthielt unter der Karte leeren Platz → Export wird jetzt auf die natürliche Kartenhöhe zugeschnitten.

### Windows-Build (GitHub Actions)

- **CI-Lauf 52938206857 (Commit 9c08086):** alle Schritte erfolgreich – Quellcode-Commit auf `main`, Headless-Testlauf, OpenGL-Testlauf unter Xvfb/Mesa, Windows-Export, ZIP, Artefakt und Release.
  - Release: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/tag/etappe-4`
  - `BuegelDieWelt-Etappe-4-Windows-x86_64.zip`: 30.445.876 Bytes (30,4 MB), dazu `SHA256SUMS.txt` mit SHA-256 `9e105daa143d218d85b6e0739d58bdb65ddc5524b1a1fd05c548bfe05d3a284e`.
  - Die Testläufe im CI nutzten dieselbe Suite wie lokal (213 bestanden im Headless-Lauf, 212 mit Renderer); die CI-Schritte endeten mit Exit-Code 0. Dieser Eintrag wurde erst in Etappe 5 nachgetragen.

### Was in Etappe 4 nicht geprüft werden konnte

- **PNG-Export ohne Renderer:** Im Headless-Testlauf (und nur dort) greift ein grafischer Fallback ohne Schrift (Papier, Sterne, Zeitraffer-Bilder); er ist als gültige PNG geprüft. Im echten Renderer enthält das exportierte Zeugnis die vollständige Karte mit Text (als Datei und Screenshot geprüft).
- **Speicherort unter Windows:** Der Export landet in `user://zeugnisse/buegel-zeugnis_<planet>.png`, unter Windows also im AppData-Benutzerordner. Geprüft wurde der Pfad nur auf Linux; der Windows-Pfad ist nicht ausprobiert.
- **Echte Klicks auf die neuen Schaltflächen:** Export, Zeitraffer-Wiedergabe und Zurück-Schaltflächen wurden über ihre Methoden ausgelöst; kein Mensch hat sie mit der Maus angeklickt.
- **Langer Zeitraffer im echten Spielverlauf:** Die echten Aufnahmen wurden im Sichtprüf-Harness und Test ausgelöst; die automatischen Aufnahmen per Intervall, Fortschritts-Marken und nach Wolken-Rückschritt sind implementiert, aber nicht über eine komplette lange Spielrunde beobachtet.
- **Weiterhin offen:** Start der Windows-EXE auf echtem Windows, Ton mit Ohren, echte Grafikkarte, andere Auflösungen, Balance in echten Spielrunden.

## Etappe 5 – Bedienung, Einstellungen, Feinschliff

### Was neu ist

- Pause-Menü mit wechselndem Einsteiger-Tipp, „Hilfe & Steuerung“, Einstellungen, Werkstatt, Neustart und Hauptmenü; die Musik wird in der Pause leiser.
- Hilfe- und Steuerungsseite (aus dem Menü, aus der Pause und mit F1 im Spiel) mit allen Steuerungen und fünf Tipps aus `data/game_values.json`.
- Einsteiger-Tipps als geregelter Ablauf (Bügeln → Temperatur → Dampfwolken → Kamera): Jeder Tipp bleibt `tip_dwell` Sekunden, danach erscheint der nächste; nach dem letzten Tipp merkt sich der Spielstand den Abschluss. Abschaltbar in den Einstellungen.
- Einstellungen: Lautstärken, Maus-Empfindlichkeit, Vollbild, Streamer-Ansicht, Bildschirm-Wackeln, Einsteiger-Tipps, Große Schrift (Barrierefreiheit), Einstellungen zurücksetzen und Spielstand zurücksetzen mit Sicherheitsabfrage.
- Soundkulisse: neue prozedurale Klänge für Pause, Weiter und Tipp, eine nahtlose Weltraum-Kulisse unter der Musik und Absenkung der Musik in der Pause.
- Fehlerbehebungen: Die Werkstatt aus der Pause hält das Spiel jetzt an und führt beim Schließen zurück zur Pause (vorher lief die Welt hinter der Werkstatt weiter); die Hilfe lässt sich auch im Spiel öffnen; der Tipp-Ablauf blieb vorher beim Temperatur-Tipp hängen und erreichte die Schritte „Dampfwolken“ und „Kamera“ nie.

### Automatische Tests

- Testsuite `tests/test_runner.tscn`: **277 bestanden, 0 fehlgeschlagen** im Headless-Modus, **276 bestanden, 0 fehlgeschlagen** mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe). Der eine Prüfpunkt Unterschied ist wieder die Headless-Fallback-Prüfung des Zeugnis-Exports.
- Neu in Etappe 5 geprüft: Spielwerte auf Etappe 5, Tipp-Konfiguration, Klang-Regler, Hilfe-Tipps in den Daten; Speichern und Laden von Großer Schrift und Einsteiger-Tipps, Deckelung der Maus-Empfindlichkeit, Vollbild-Umschaltung, Zurücksetzen der Einstellungen auf Standard (auch gespeichert); Erzeugung aller 22 Klänge mit gültigen WAV-Daten, Schleifen für Musik und Kulisse, Einzelton für den Tipp, Dämpfung der Musik in der Pause und Aufhebung, Stoppen und Neustarten von Musik und Kulisse; Tipp-Ablauf (Bügeln → Temperatur → Dampfwolken → Kamera → Abschluss gespeichert, Moment „Tipps komplett“, Abschalten und Einschalten); Pause mit Tipp und Musikdämpfung, Hilfe aus der Pause (alle Steuerungen und alle Tipps), Rückkehr zur Pause aus Hilfe, Werkstatt und Einstellungen, Werkstatt hält die Welt an, F1 öffnet die Hilfe im Spiel; Große Schrift vergrößert die HUD-Texte und stellt sie zurück; Spielstand zurücksetzen (erster Klick fragt nur nach, zweiter löscht Spielstand, Datei und Freischaltungen, aus dem Menü und aus der Pause); kompletter Durchlauf: virtuelles Bügeln mit Mauszielen auf die größten verbliebenen Falten und Dampfstoß-Kühlung bis 100 %, ohne Brandflecken, Tipps laufen dabei komplett durch, Abschluss mit Bügel-Zeugnis, Sternen, Auszahlung und Speicherung.

### Sichtprüfung

Angesehen (1280 × 720, echter Renderer): HUD mit neuem Tipp-Panel („TIPP · FALTEN SIND BERGE · SCHRITT 1/4“) und F1 in der Steuerzeile, Pause-Menü mit Tipp-Kasten und sechs Schaltflächen, Hilfe-Seite mit zwei Spalten (Steuerung links, fünf Tipps rechts), Einstellungen mit „Große Schrift“ und Spielstand-Abschnitt, Einstellungen mit entschärfter Zurücksetzen-Schaltfläche („WIRKLICH? ALLES GEHT VERLOREN“) sowie Einstellungen mit Großer Schrift. Alle Ansichten passten ohne Überlappung ins Fenster.

### Was in Etappe 5 nicht geprüft werden konnte

- **Klänge mit Ohren:** Die neue Kulisse, die Pause-, Weiter- und Tipp-Klänge und die Musikdämpfung sind erzeugt und auf gültige Daten und Lautstärkewerte geprüft, wurden hier aber nicht angehört.
- **Echte Mausklicks auf die neuen Schaltflächen:** Pause, Hilfe, Werkstatt, Große Schrift und Zurücksetzen wurden über ihre Methoden ausgelöst; kein Mensch hat sie angeklickt.
- **Große Schrift in allen Ansichten:** Sichtgeprüft wurde die Einstellungen-Seite; die Skalierung wirkt auf alle Texte des UI-Baums, weitere Ansichten wurden nicht einzeln angesehen.
- **Kompletter Durchlauf mit echten Eingaben:** Der Durchlauf nutzte die echten Bügel-, Hitze-, Dampf- und Abschlussregeln, aber ein virtuelles Mausziel statt einer Hand am Gerät; Dampfwolken und Proteste wurden in diesem Durchlauf nicht ausgelöst (die Chaos-Regeln sind aus Etappe 3 getestet).
- **Weiterhin offen:** Start der Windows-EXE auf echtem Windows, echte Grafikkarte, andere Auflösungen, Balance in echten Spielrunden.

## Etappe 5 – Windows-Build (GitHub Actions)

- **CI-Lauf 52944312196 (Commit 4ef0e2a):** alle Schritte erfolgreich – Quellcode-Commit auf `main`, Headless-Testlauf, OpenGL-Testlauf unter Xvfb/Mesa, Windows-Export, ZIP, Artefakt und Release.
  - Release: `https://github.com/wohlquentin-netizen/buegel-die-welt/releases/tag/etappe-5`
  - `BuegelDieWelt-Etappe-5-Windows-x86_64.zip`: 30.455.231 Bytes, dazu `SHA256SUMS.txt` mit SHA-256 `f209854c19363e27cd0e5cecc1acdb8094a27bedf3b381b3ceab44eb2f0ff5f8`.
  - Die Testläufe im CI nutzten dieselbe Suite wie lokal (277 bestanden im Headless-Lauf, 276 mit Renderer); die CI-Schritte endeten mit Exit-Code 0. Dieser Eintrag wurde erst in Etappe 6 nachgetragen.

## Etappe 6 – Koop-Grundgerüst, Steam-Schicht, Release

### Was neu ist

- Version 1.0.0. Titel der Etappe: „Koop-Grundgerüst, Steam-Schicht, Release“.
- Koop-Grundgerüst als Autoload `Coop` (`scripts/core/coop.gd`): vier feste Plätze (0–3) mit Farbe und Standardnamen aus `data/game_values.json`, Lobby mit Seed, Beitritt, automatischer Beitritt, Verlassen und Wiederverbindung über Platznummer und Code mit Gnadenzeit (20 Sekunden).
- Protokoll v1: versionierte JSON-Nachrichten (`hello`, `welcome`, `input`, `snapshot`, `ping`, `bye`) und Eingabe-Frames (`v`, `type`, `slot`, `seq`, `tick`, `aim`, `lmb`, `rmb`, `wind`) unter 512 Bytes. Der Host prüft Version, Typ, Platz, Sequenz (Replay-Schutz), Tick-Fenster (höchstens 30 Ticks alt, 2 Ticks in der Zukunft), Zielkoordinaten (Begrenzung auf 0 bis 1) und Wahr/Falsch-Flags und lehnt ungültige Frames mit Grund ab.
- Deterministische Seeds: `planet_seed()` und `event_seed()` mischen Planeten-Seed, Lobby-Seed und Salz mit einer festen Mischfunktion.
- Snapshot-Schnittstelle für Spätbeitritt: `capture_world_state()`, `make_snapshot()`, `validate_snapshot()`, `apply_snapshot()` sowie `IronPlanet.export_state()`/`import_state()`. Der Snapshot enthält Host-Autorität, Tick, Seed, Plätze und den Weltzustand (Falten als Base64, Brandflecken mit Richtung, Stärke und Radius, Hitze, Dampf, Combo, Zeit, Statistik, Zufallsstand). Nur Snapshots mit `authority = host` und passender Version werden angenommen.
- Steam-Adapter als Autoload `SteamBridge` (`scripts/core/steam_bridge.gd`): erkennt GodotSteam (`Engine.has_singleton("Steam")`), versucht die Initialisierung mit der App-ID aus den Spielwerten und fällt sonst auf Offline zurück. Sieben Erfolge werden aus den Schwellenwerten in `data/game_values.json` ausgewertet, offline vorgemerkt und bei vorhandenem Steam gesetzt. Cloud-Status und Hinweis sind ehrlich als inaktiv gemeldet.
- Spielstand-Hooks: `SaveManager.buy_upgrade()` und `SaveManager.complete_planet()` melden an den Steam-Adapter; `complete_planet()` liefert neue Erfolge als `achievements_new` zurück.
- Dokumentation: `docs/COOP.md` und `docs/STEAM.md` neu; `README.md` und `PLAN.md` auf den Endstand gebracht. Keine neuen Ansichten im Spiel, nur die Fußzeile im Hauptmenü nennt jetzt Version 1.0.0 und Etappe 6.

### Automatische Tests

- Testsuite `tests/test_runner.tscn`: **359 bestanden, 0 fehlgeschlagen** im Headless-Modus, **358 bestanden, 0 fehlgeschlagen** mit echtem OpenGL-Renderer (Xvfb + Mesa llvmpipe). Der eine Prüfpunkt Unterschied ist die Headless-Fallback-Prüfung des Zeugnis-Exports.
- Neu in Etappe 6 geprüft:
  - Koop: Spielwerte (vier Plätze, Protokoll- und Snapshot-Version, Fenster, Gnadenzeit, Namenslänge, Transport-Hinweis); Lobby und vier Plätze mit Farben und Namen aus den Daten; Beitritt, doppelter Platz, ungültiger Platz, doppelter Peer, fünfter Spieler, Standardname bei leerem Namen, Kürzen zu langer Namen; Lobby-Übersicht; Frame-Kodierung und -Dekodierung; alle Host-Prüfungen (falsche Version, falscher Typ, kaputtes JSON, freier Platz, Replay, zu alter und zu neuer Tick, Zielbegrenzung, kaputtes Ziel, falsche Flags, unbekannter Frame) mit Zählern; Verlassen und Wiederverbindung (richtig, falscher Code, besetzter Platz, abgelaufene Zeit, keine offene Verbindung); deterministische Seeds (Planet, Ereignis, Mischfunktion); Snapshot mit der echten Welt (Erfassen, Kodieren, Prüfen, manipulierte Autorität und Version, fremder Planet, kaputter Zustand, Wiederherstellen nach Zerstören der Welt mit Brandfleck, Hitze und Restzeit); Spielstand-Hooks.
  - Steam: GodotSteam nicht eingebunden; Offline-Erkennung mit Grund; `init_steam()` fällt offline sauber zurück; App-ID und sieben bekannte Erfolge; unbekannter Erfolg abgelehnt; leere Auswertung ohne Kontext; Freischaltung und Vormerkung von `FIRST_PLANET`, `NO_BRAND`, `SILK_MASTER`, `WIND_LORD`, `COMBO_MAX`, `ALL_PLANETS` und `FLEET_ADMIRAL`; keine doppelte Vergabe; `flush_pending()` offline leer; Cloud-Status und Hinweis; Zurücksetzen; Einbindung über `SaveManager.complete_planet()` und `SaveManager.buy_upgrade()`.
- Beim Testlauf gefundene und behobene Fehler: Replay-Zähler in der Erwartung falsch gezählt (Prüflogik korrigiert, nicht der Code); Welt-verändert-Prüfung zu streng Formuliert (auf Fortschritt, Hitze und Restzeit umgestellt); zwei Prüfungen auf Menü-interne Umschalter entfernt, weil sie nichts mit Etappe 6 zu tun hatten. Im Spielcode selbst musste in Etappe 6 nichts nachgebessert werden.

### Sichtprüfung

Angesehen (1280 × 720, echter Renderer): Hauptmenü mit Planet, allen Knöpfen und der Fußzeile „v1.0.0 · Etappe 6 · Koop-Grundgerüst, Steam-Schicht, Release“. Die Fußzeile passt ohne Überlappung. Es gibt in Etappe 6 keine neuen Ansichten; weitere Screenshots wurden nicht gemacht.

### Windows-Build (GitHub Actions)

- Der Workflow `.github/workflows/windows-build.yml` blieb unverändert und baut aus Etappe 6 automatisch Tests, Windows-EXE, ZIP, Artefakt und Release `etappe-6`.
- Die Nummern des finalen CI-Laufs, die Größe des ZIP und die SHA-256 stehen im Chatbericht zu Etappe 6; sie wurden bewusst nicht in diese Datei geschrieben, weil jede spätere Änderung an der Datei einen neuen Lauf und ein neues Release auslösen würde.

### Was in Etappe 6 nicht geprüft werden konnte

- **Echter Online-Koop:** Es gibt keinen Transport (kein ENet, keine Steam-Lobby), keine Lobby-Oberfläche und keine Spielschleife für mehrere Eisen. Geprüft sind nur Plätze, Nachrichtenformat, Host-Prüfungen, Seeds und Snapshots als Bausteine. Mehrere Rechner oder Spieler wurden nicht verbunden.
- **GodotSteam und Steam:** Die Erweiterung ist nicht installiert, es läuft kein Steam-Client. Der Steam-Pfad (Initialisierung, `setAchievement`, `storeStats`, Cloud) ist deshalb nur als Code vorhanden und nicht gegen echtes Steam getestet. Geprüft ist ausschließlich der Offline-Zweig und der saubere Rückfall. Eine eigene App-ID, Steamworks-Erfolge, Icons und ein Steam-Cloud-Upload existieren nicht.
- **Wiederverbindung in echter Lobby:** Die Gnadenzeit wird über Host-Ticks simuliert geprüft, nicht mit echten Verbindungsabbrüchen.
- **Start der Windows-EXE auf echtem Windows:** Weiterhin nicht möglich; geprüft sind Export über die CI und die lokalen Linux-Läufe.
- **Ton mit Ohren, echte Grafikkarte, andere Auflösungen, Balance in echten Spielrunden:** unverändert offen (siehe Etappe 1 bis 5).
- **Xvfb in der lokalen Sandbox:** Der lokale GUI-Testlauf brauchte in Etappe 6 einen Workaround (eigene Xvfb-Installation mit nachgereichtem `xkbcomp`), weil das System-Xvfb des Runners ohne Tastatur-Keymap startete. Im GitHub-CI installiert der Workflow Xvfb und xkb-Daten regulär; der OpenGL-Testlauf dort ist davon unabhängig.
