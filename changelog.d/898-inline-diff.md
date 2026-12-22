### Neu
- Änderungsmarken: Ein Klick auf die Marke zeigt den alten Stand jetzt direkt am Block im Editor, unter Git und SVN gleich. Die neuen Zeilen sind hinterlegt, geänderte Wörter hervorgehoben; die Kopfzeile bietet „Zurücksetzen“, „Block stagen“, „Beiseitelegen“, „Vorige“ und „Nächste“. Esc oder ein zweiter Klick schließt. Mit `editor.gitInlineDiff` aus öffnet der Klick wie bisher das kleine Fenster (#898).
- Git: „Block stagen“ nimmt einen einzelnen geänderten Block in den Staging-Bereich auf, ohne Quelltext oder Datei zu ändern; aufgenommene Blöcke haben eine gestrichelte Marke. Abschaltbar mit `editor.gitStageHunks` (#898).
- Befehlspalette: „Block auf- oder zuklappen“, „Block zurücksetzen“ und „Block stagen“ für den Block am Cursor (#898).

### Tests
- DUnitX-Tests für Wortvergleich, Patch eines Blocks, Staging-Bereich, Lage und Fenster des Inline-Diffs (#898).
