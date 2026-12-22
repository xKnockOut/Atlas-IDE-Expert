### Neu
- Die Projektprüfung im Editor übernimmt nach einem Neustart von IDE oder Server die Befunde unveränderter Dateien (#3957). Sie nutzt den Befund-Cache von `AtlasServer --check` mit eigener Datei (`project-findings-<Format>.atlasidx`) und prüft nur geänderte Units, die Units, die deren interface-Teil sehen, und die projektweiten Regeln, soweit sie die Änderung sehen können. Offene Dateien prüft sie immer. Gemessen an einem Projekt mit 800 Formularen: 14 s statt 86 s bis zum Ende der Projektprüfung nach dem Start.
- Das MCP-Werkzeug `get_diagnostics` ohne Datei nutzt den Befund-Cache ebenfalls (`mcp-findings-<Format>.atlasidx`, #3957): im selben Projekt 0,6 s nach einem Neustart des Servers statt 77 s.
- Das Fenster „Atlas-Server“ und `atlas.server.status` nennen zum letzten Prüflauf, wie viele Dateien aus dem Befund-Cache kamen, für wie viele nur projektweite Regeln neu gerechnet haben und wie viele ganz geprüft wurden, mit den Gründen (#3957).
### Geändert
- `check.cache` gilt auch für die Projektprüfung im Editor und den MCP-Server (#3957).
- Eine geänderte Bibliotheks-Unit verwirft nicht mehr den ganzen Befund-Cache: Ganz geprüft werden nur noch die Units, die sie sehen (#3957).
### Behoben
- Nach einer Änderung an `atlas.json` oder den Einstellungen des Servers zeigte die Projektprüfung für nicht geöffnete Dateien weiter die alten Befunde; jetzt prüft sie das Projekt neu (#3957).
- Die Projektprüfung begann, bevor Suchpfade und Bibliothek eingelesen waren; Regeln, die Typen anderer Units brauchen, schwiegen dann bis zur nächsten Änderung. Sie wartet jetzt auf den Index (#3957).
### Tests
- DUnitX-Tests für die gemeinsamen Schlüssel und Treffer (`Core.FindingsCache`), den Ablauf der Projektprüfung mit Cache (`Core.ProjectFindings`: Neustart, Änderung während des Laufs, fehlender Index, Sperre, Abschalten, mehrere Projekte), die Verdrahtung im Server, `get_diagnostics` mit Neustart und die Zeile im Fenster „Atlas-Server“ (#3957).
