### Neu
- `get_index_coverage` mit `section: "resolution"` und `--index-coverage --section resolution`: Auflösungsgüte je Unit – Zahl der Verwendungen, Anteil eindeutig aufgelöst, unsicher (inaktiver Zweig, unklare Überladung) und unaufgelöst, die zwei häufigsten Gründe; Projektsumme nach Grund (unbekannter Ausdruckstyp, `with`, unklare Überladung, Generika, inaktiver Zweig, fehlende Unit, unbekannter Bezeichner), schlechteste Units zuerst, JSON mit allen Zahlen (Teil von #3958)

### Tests
- Zählung und Gründe je Verwendung (je ein Fall für `with`, Variant, unklare Überladung, inaktiver Zweig, fehlende Unit, Generika), Übereinstimmung mit `find_references`, Bericht als Markdown und JSON, MCP-Parameter `section` und Schalter `--section` (#3958)
