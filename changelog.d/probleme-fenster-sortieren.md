### Geändert
- Fenster „Atlas-Prüfung“: Der Neuaufbau der Liste sortiert die Dateinamen einmal statt bei jedem Vergleich zweier Befunde. Bei 17000 Befunden in 1700 Dateien sinkt ein Neuaufbau von 168 auf 48 ms (gemessen unter FPC); das Fenster hält den Hauptthread während einer Projektprüfung kürzer auf.

### Tests
- `DefaultSortComparesFileNamesLikeCompareText`: gleiche Reihenfolge wie CompareText, Groß-/Kleinschreibung egal.
