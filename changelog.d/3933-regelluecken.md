### Neu
- Regellücken: `AtlasServer --rule-gaps <Compilerausgabe> --check <Projekt>` nennt die Meldungen eines Delphi-Baus, zu denen der Prüflauf keinen passenden Atlas-Befund hat (Code → Regel wie bei `explain_compiler_message`, Zeilenfenster, verschobene Stellen); Text, JSON oder Issue-Entwurf je Code (`--format markdown`), mit `--rule-gaps-store <Datei>` lokal 90 Tage gesammelt (#3933).
### Tests
- DUnitX-Tests für Vergleich (Treffer, Meldung mit Befund, verschobene Stelle, unbekannter Code, Ausnahmen), Speicher, Gruppen, JSON, Issue-Entwurf und `--rule-gaps` (#3933).
