### Neu
- MCP-Werkzeug `get_notes` (#3335): Lesezeichen (#622, #1104) und persönliche Notizen (#545) des Projekts für den KI-Assistenten, nach Datei und Zeile, je mit dem Symbol um die Zeile aus dem Index, gefiltert nach `unit`, `file`, `symbol` und `kinds`, als Markdown oder JSON. Nur lesend: Zeilen werden im Speicher gegen den aktuellen Text neu verankert, die Ablage bleibt unverändert. Notizen sind privat und gehen nur mit der neuen Einstellung `mcp.notes` (Vorgabe aus) hinaus; sonst liefert das Werkzeug nur Lesezeichen und sagt das. Abschaltbar über `mcp.disabledTools`.

### Geändert
- Zeilenanker, Methodenanker und der Methodenwechsel-Lexer liegen jetzt in `Atlas.Text` (`Atlas.Text.Anchors.*`, `Atlas.Text.PascalScan.MethodToggle`, `Atlas.Text.PascalScan.Conditionals`), damit Plugin und Server Lesezeichen und Notizen gleich verankern; das Auflösen gespeicherter Pfade mit `$(BDS)` teilen sie über `TPortablePaths.Resolve` (#3335).
