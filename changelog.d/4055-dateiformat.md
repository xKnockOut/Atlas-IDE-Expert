### Neu
- Dateiformat der Delphi-Dateien prüfen und korrigieren: `AtlasServer --check <Ziel> --check-file-format` meldet `.pas`, `.dpr`, `.dpk` und `.dproj` ohne UTF-8-BOM, `.inc`/`.dfm` und diese mit anderen als CRLF oder gemischten Zeilenenden sowie ungültiges UTF-8 (mit Zeile); `=fix` ergänzt den BOM und setzt die Zeilenenden, sonst bleibt jedes Byte. `charset` und `end_of_line` aus `.editorconfig` gehen vor, Baseline-JSONs bleiben ungeprüft. Dasselbe als MCP-Werkzeug `check_file_format` (mit `fix`); die CI prüft das Repository damit (#4055)

### Behoben
- Zwei Units und zwei Projektdateien ohne UTF-8-BOM sowie ein einzelnes CR als Zeilenende in einem Test korrigiert (#4055)

### Tests
- Dateiformat: ohne BOM, LF, gemischt, leer, nur BOM, ungültiges UTF-8, UTF-16, `.editorconfig`, Lauf über einen Ordner mit Ausschlüssen, Kommandozeile und MCP-Werkzeug (#4055)
