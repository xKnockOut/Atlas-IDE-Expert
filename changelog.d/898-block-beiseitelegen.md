### Experimentell
- Änderungsmarken: Kern für „Block beiseitelegen“ (Teil von #898, noch ohne Oberfläche): Ein Block wird samt Kontextzeilen festgehalten, als Patch geschrieben und wieder eingesetzt – an der alten Stelle, verschoben nach darüber eingefügten Zeilen oder als Konflikt, wenn die Umgebung fehlt. Gleich für Git und SVN.

### Tests
- DUnitX-Tests für das Beiseitelegen (Umgebung, Patch, Wieder-Anwenden mit Versatz und Konflikt) und den Blockkopf des vereinigten Diffs (#898).
