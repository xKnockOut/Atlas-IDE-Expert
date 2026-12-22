### Neu
- Begleitänderungen in der Build-Pipeline (#3921): Die Prüfung vor dem Kompilieren (`build.gate` = warn oder block) meldet fehlende Begleitänderungen aus `coChange` gegenüber den nicht eingecheckten Änderungen (Git und SVN) in der Atlas-Gruppe des Meldungsfensters und als Zusatz im Ablauf des Builds, erneut erst, wenn sich etwas ändert. Mit Schweregrad Fehler zählen sie wie jeder Fehler der Prüfung, die Vorgabe Warnung hält keinen Build auf; abschaltbar mit `build.gateCoChange`.
- Neuer Serverbefehl `atlas.server.coChange`: fehlende Begleitänderungen zu einem Projekt je geänderter Datei (Diagnosen wie im Editor) oder der Grund, warum nicht geprüft wurde.
### Tests
- DUnitX-Tests für den Prüfpunkt (Fehler und Warnung, Restzeit des Zeitlimits, Schalter, einmalige Meldung je Projekt, Hinweis je Sitzung), die Abfrage beim Server und den Serverbefehl (#3921).
