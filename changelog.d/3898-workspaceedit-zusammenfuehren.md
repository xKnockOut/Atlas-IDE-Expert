### Behoben
- Massenkorrektur und veraltete Aufrufe: Die Änderungen weiterer Dateien werden über `TApplyEdit.MergeChanges` übernommen, das die URIs als Paare liest; fehlt `changes`, gibt es eine Ausnahme mit Meldung statt einer Zugriffsverletzung (#3898).

### Tests
- WorkspaceEdit: Zusammenführen von URIs mit Punkten und Ausnahme ohne `changes` (#3898).
