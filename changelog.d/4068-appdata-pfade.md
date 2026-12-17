### Behoben
- Ohne die Umgebungsvariable `LOCALAPPDATA` bzw. `APPDATA` (Linux, Dienste ohne Benutzerprofil) entstanden die Pfade von Plugin-Log, Ablagen, Eingängen und Einstellungen relativ zum Arbeitsordner; Testläufe legten so einen Ordner `Atlas/` im Worktree an. Die Benutzerordner liefert jetzt zentral `TAppData` (`Atlas.Text.AppData`): unter Windows unverändert `%LOCALAPPDATA%` bzw. `%APPDATA%`, ohne die Variable ein absoluter Rückfall (Windows: Systemordner; sonst `$XDG_DATA_HOME` bzw. `~/.local/share` und `$XDG_CONFIG_HOME` bzw. `~/.config`). `Tools/Check-PackageDependencies.ps1` lehnt neue direkte Zugriffe ab (#4068)

### Tests
- DUnitX-Tests für `TAppData` (Variable gesetzt, leer, Rückfall absolut), auch unter FPC (#4068)
