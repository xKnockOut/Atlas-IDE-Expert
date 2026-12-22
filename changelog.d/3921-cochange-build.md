### Neu
- Begleitänderungen in der Build-Pipeline (#3921): Die Prüfung vor dem Kompilieren (`build.gate` = warn oder block) meldet fehlende Begleitänderungen aus `coChange` gegenüber den nicht eingecheckten Änderungen (Git und SVN) in der Atlas-Gruppe des Meldungsfensters und als Zusatz im Ablauf des Builds, erneut erst, wenn etwas dazukommt, auch beim Erzeugen einer ganzen Projektgruppe. Mit Schweregrad Fehler zählen sie wie jeder Fehler der Prüfung und stehen bei jedem Build da, die Vorgabe Warnung hält keinen Build auf; abschaltbar mit `build.gateCoChange`.
- Neuer Serverbefehl `atlas.server.coChange`: fehlende Begleitänderungen zu einem Projekt je geänderter Datei (Diagnosen wie im Editor) oder der Grund, warum nicht geprüft wurde.
### Behoben
- Pflichtdateien der Bereitstellung (`deployment.required`, #2659) galten in einer Projektgruppe nicht: Der Server nahm die Einstellungen ohne Projekt statt die der `atlas.json` des Projekts.
- Ist git oder svn nicht installiert, nennen `--changed` und die Werkzeuge mit geänderten Dateien den Grund, statt mit einer unbehandelten Ausnahme abzubrechen.
### Tests
- DUnitX-Tests für den Prüfpunkt (Fehler und Warnung, Restzeit des Zeitlimits, Schalter, einmalige Meldung auch in Projektgruppen, Hinweis je Sitzung), die Einstellungen je Projekt einer Gruppe, die Abfrage beim Server und den Serverbefehl (#3921).
