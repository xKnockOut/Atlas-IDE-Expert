### Behoben
- AtlasServer: Ein Korpuslauf (`run_corpus`) und die Suche nach dem auslösenden Commit oder der auslösenden Änderung (`find_breaking_commit`, `find_breaking_change`) geben ihren Speicher danach vollständig frei; bisher blieb je Aufruf unter 1 KB liegen.

### Tests
- Sechs Testklassen lassen beim Beenden keinen Speicher mehr liegen: Referenzkreise über anonyme Methoden und nicht beendete Abläufe.
