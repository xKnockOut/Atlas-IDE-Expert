### Tests
- Sammelkorrektur über die Kommandozeile (`--fix`): Korrektur in der Kodierung der Datei, `--fix-dry-run` mit Diff ohne Schreiben, Baseline-Treffer bleiben, unverträgliche Modi, fehlende Baseline und fehlendes Ziel geben 3, Exit-Code nach den verbliebenen Treffern (Teil von #3990)
- `--affected-tests` über die Kommandozeile: unbekanntes Format, Ordner ohne Repository und fehlendes Ziel geben 3; mit echtem git nennt eine geänderte Unit ihre Testunit (`--run:` und Text), ein geändertes Testprogramm verlangt alle Tests (Teil von #3990)
- Unter FPC laufen jetzt auch `Mcp.IdeBuilds.Tests`, `Mcp.IdeEdits.Tests` (ohne unnötiges `Winapi.Windows`) und `Shell.Composition.Folders.Tests` (Pfade mit dem Trenner der Plattform) und zählen zur Testabdeckung (Teil von #3990)
