### Behoben
- type-too-large: Ein Array über alle Int64 (`array[0..High(Int64)]`) ließ die Regel am Überlauf beim Zählen der Elemente scheitern (mit Überlaufprüfung `EIntOverflow`, ohne sie blieb der Typ still); jetzt gilt es als über 1 PB groß (Teil von #3990)

### Tests
- `--changed`, `--changed-lines` und Begleitänderungen mit echtem git: nur geänderte Dateien (auch über eine geänderte Include-Datei), nur Treffer bzw. Korrekturen und Formatabweichungen in geänderten Zeilen, `coChange` mit und ohne Basis (Teil von #3990)
- `--check-duplicates` als JSON (neue Kopien je Fassung, tote Einträge, strukturgleiche Kopien mit Token und Namen), unlesbare Baseline und andere Mindestlänge bzw. -größe, `exclude` der Regel; `--timings` mit und ohne Datei; SARIF nennt Baseline-Einträge gelöschter Dateien als „absent“ (Teil von #3990)
- Prüfregeln: type-too-large (Varianten, Mengen, Teilbereiche, Typen aus dem Index, Bruchteile von GB), invalid-var-argument bei lokalen Routinen, constant-initializer-mismatch (Aufzählung als Index, Platzhalter nil und Low(…)), file-encoding-unsupported (Rechenzeichen, Vollbreitenzeichen, französische Anführungszeichen), null-compare mit Null links, naming-prefix mit Interfaces aus dem Index, `{$UNSAFECODE}` in deprecated-symbol, pair-without-finally mit späterem finally (Teil von #3990)
