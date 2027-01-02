### Behoben
- `--export-scip`: Große Units dauern nicht mehr unverhältnismäßig lange; die Dauer wächst mit der Zahl der Namen statt mit deren Quadrat (#4336)
- `--export-scip`: Pfade der Dokumente stehen in der Schreibweise der Platte statt in der der `.dproj` bzw. `{$I …}` (#4336)
- `--export-scip`: Die Speichergrenze `memoryBudgetMb` lässt keine Symbole mehr weg (#4336)
- `--export-scip`: Typen, Mitglieder und Routinen in inaktiven `{$IFDEF}`-Zweigen bekommen globale Symbolnamen (#4336)
- `--export-scip`: Klassenoperatoren ohne `overload` haben je Signatur ein eigenes Symbol, und ein Rumpf mit anders qualifizierten Parametertypen behält das seiner Deklaration (#4336)
- `--export-scip` und `--doc-coverage`: Mit einer `.groupproj` als Ziel werden die Units ihrer Projekte ausgewertet statt der Gruppendatei (#4336)
- `--export-scip`: `Result` hat eine Definition am Kopf seiner Funktion (#4336)
