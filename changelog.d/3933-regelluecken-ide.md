### Neu
- Regellücken in der IDE: Nach jedem Build vergleicht der laufende Atlas-Server die Meldungen des Compilers mit den Befunden der Prüfregeln und merkt sich 90 Tage lang im Datenordner von Atlas, was keine Regel meldet; gibt es Lücken, steht eine Zeile in der Meldungsansicht. Der Dialog „Atlas-Regellücken“ (*Atlas › Build › Regellücken …*) zeigt sie je Code mit Stellen und Quellzeile, springt in den Editor, kopiert einen Issue-Entwurf und entfernt Einträge. Abschaltbar mit `build.ruleGaps`; nichts wird gesendet (#3933).
- Minimalfall zu einer Compilermeldung: „Minimalfall erzeugen …“ im Dialog „Atlas-Regellücken“ verkleinert die Unit zur gewählten Stelle; ob die Meldung bleibt, zeigt ein Build mit Delphi (#3933, #2604).
### Geändert
- Speicher der Regellücken (`--rule-gaps-store`, `find_rule_gaps`): Ein neuer Bau ersetzt zu einer Datei alle gespeicherten Lücken desselben Codes, nicht nur die an derselben Zeile; verschobene Zeilen zählen damit nicht doppelt, und jetzt gedeckte Lücken fallen weg (#3933).
- `--rule-gaps` und `find_rule_gaps` ordnen genauer zu: W1035 auch am Kopf der Funktion, W1033 und W1201 bis W1208 über die ganze Datei, elf weitere Compilercodes haben ihre Regel im Katalog (`compilerCodes`). `find_rule_gaps` zählt Meldungen zu ausgeschalteten Regeln und Meldungen mit Regel in ausgeschlossenen Dateien als nicht verglichen (#3933).
### Tests
- DUnitX-Tests für den Abgleich in Abschnitten, den Serverbefehl `atlas.server.ruleGaps`, den Minimalfall zu einer Compilermeldung sowie Kern, Ablauf, Maße, Texte und Dialoge der Regellücken im Plugin (#3933).
