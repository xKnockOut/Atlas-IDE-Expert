### Neu
- Prüfregel `merge-conflict-marker` (Gruppe „Compiler vorab“, Fehler): Ein ungelöster Konfliktblock von Git oder SVN (Zwei- und Dreiwege) ist genau ein Befund über den ganzen Block statt Syntax- und Dutzender Folgefehler. Schnellkorrekturen „Meine Fassung nehmen“, „Andere Fassung nehmen“ und „Beide Fassungen nehmen“ (nie automatisch); eine einzelne Marke ohne vollständigen Block wird ohne Korrektur gemeldet (#1892)
- Units und Formulare mit Merge-Konflikten liest Atlas mit der eigenen Fassung: Gliederung, Hover, Vervollständigung, Index und die übrigen Prüfregeln gehen im Rest der Datei weiter. Formatieren und Umbauten warten, bis der Konflikt gelöst ist (#1892)
- `--check` und das MCP-Werkzeug `get_diagnostics` finden Merge-Konflikte auch in Formularen (.dfm, .fmx), Includes und Projektdateien (.dproj, .groupproj) (#1892)

### Behoben
- `get_diagnostics`, `hook_check` und `--check` mit einer einzelnen Formular-, Include- oder Projektdatei lasen sie als Unit und meldeten Syntaxfehler; dort gilt jetzt nur `merge-conflict-marker` (#1892)

### Tests
- DUnitX-Tests für die eigene Fassung in gleicher Länge, Bereich, Änderungen und Meldung eines Blocks, das Lesen von Units und Formularen mit Konflikten, die Regel mit ihren Korrekturen, das Ausblenden der Folgefehler, Begleitdateien in `--check` und `get_diagnostics` sowie ein Fall im Referenzprojekt (#1892)
