### Neu
- Bau-Zwilling mit dem Kommandozeilen-Compiler (#2303): Wo die Delphi-Installation ihn erlaubt, baut der Zwilling die Projektgruppe mit MSBuild im Hintergrund und braucht keine zweite IDE und keine Einrichtung mehr. Community und Starter bauen wie bisher in der zweiten IDE. `build.twin.way` (Optionen › Compiler) legt den Weg fest: `auto` (Vorgabe), `compiler` oder `ide`; die Kopfzeile des Fensters nennt ihn.
- `AtlasServer --build <Projekt>` baut ein Projekt (auch C++) oder eine Projektgruppe ohne IDE, mit niedriger Priorität und einem Ergebnis als Text oder JSON (#2303). Dazu `--build-mode` (`build`, `make`), `--build-way`, `--build-script`, `--config` und `--platform`; Exit-Code 1, wenn ein Projekt nicht gebaut wurde.

### Geändert
- Bau-Zwilling (#2303): Das Plugin startet für jeden Lauf seinen Server statt der PowerShell; der ruft bei Bedarf `Tools/Build-Ide.ps1` auf. Ohne Eintrag in `build.twin.targets` gelten Plattform und Konfiguration, die im Projekt eingestellt sind. Fehlt das Skript, startet der Lauf trotzdem, solange der Weg nicht auf `ide` steht.

### Tests
- Baureihenfolge der Gruppe, Wahl des Wegs, Aufruf und Protokoll von MSBuild, Bericht je Projekt, Ablauf beider Wege mit nachgestellten Programmen, Schalter und Exit-Codes von `--build`, Aufruf aus dem Plugin, gemeldeter Weg im Fenster und die Einstellung `build.twin.way` (#2303).
