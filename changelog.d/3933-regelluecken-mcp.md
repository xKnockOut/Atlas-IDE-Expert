### Neu
- MCP-Werkzeug `find_rule_gaps`: nimmt die Meldungen eines Delphi-Baus (z. B. aus `build_project`), prüft ihre Dateien mit dem heutigen Stand und nennt die Meldungen ohne passenden Atlas-Befund, je Code gruppiert; mit `store` zusammen mit den von `--rule-gaps-store` gesammelten Lücken, als Text, JSON oder Issue-Entwurf je Code. Lesend; Meldungen außerhalb des Arbeitsordners werden nur gezählt (#3933).
### Tests
- DUnitX-Tests für `find_rule_gaps`: gedeckte, ausgenommene und fehlende Meldungen, Dateien außerhalb des Arbeitsordners, Speicher (90 Tage), Formate, Fehler und der Aufruf über den MCP-Server (#3933).
