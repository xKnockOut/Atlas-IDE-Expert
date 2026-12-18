### Neu
- Begleitänderungen im MCP-Modus (#3921): `get_diagnostics` meldet bei Regeln in `coChange` auch `co-change-missing`, gegenüber den nicht eingecheckten Änderungen oder (neues Argument `base`) seit der Abzweigung von einer Basis; mit `file` nur für diese Datei, ohne Git oder SVN steht ein Hinweis statt der Prüfung da. `prepare_commit` hängt fehlende Begleitänderungen an die geänderte Datei.
### Tests
- DUnitX-Tests für die Anbindung von `coChange` an `get_diagnostics` und `prepare_commit` (Treffer, Partner geändert, ohne Regeln keine Frage an die Versionsverwaltung, ohne Arbeitskopie Hinweis, Filter auf eine Datei, Zusammenführen mit den geänderten Dateien) (#3921).
