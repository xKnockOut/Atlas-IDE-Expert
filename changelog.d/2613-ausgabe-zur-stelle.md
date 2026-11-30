### Neu

- Ausgabe zur Stelle (#2613): MCP `find_output_source` führt eingefügte Ausgabe (Logzeile, Fehlermeldung, Text aus einem Bericht) auf die Stellen im Quelltext zurück, die sie erzeugt haben können: Formatmuster mit `%d`, `%s`, `%n`, `%.2f`, `%x` und Index (`%1:s`), Verkettungen, resourcestrings und Texttabellen, je Treffer mit Datei:Zeile:Spalte, eingesetzten Werten (`%d = 600`) und dem Text der anderen Sprache. Mehrere Zeilen werden je einzeln gesucht; die Muster der Projekt-Units werden gemerkt und nur für geänderte Units neu gelesen.
