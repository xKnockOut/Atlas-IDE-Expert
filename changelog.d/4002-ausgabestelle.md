### Neu
- Ausgabestellen für das Ereignisprotokoll (Server-Teil): `find_output_source` und `atlas.server.findOutputSource` nehmen `outputRoutines` (z. B. `["TLogger.Warn", "Log"]`) und liefern dann nur die Stellen, die eine Ausgabezeile `OutputDebugString` oder einem eigenen Logger übergeben, auch durch `Format` und `PChar` hindurch, mit Aufruf, umgebender Routine und „gleicher Text“ vor Mustern mit Platzhaltern; Zeitstempel und Ebene vor dem Text stören nicht (Teil von #4002)

### Tests
- Aufruf um ein Literal (Format, StrFmt, Typumwandlung, Verkettung, Listen), Ausgabe-Routinen, Routine aus den Implementierungssymbolen, Rangfolge gleich vor Muster, zwei Stellen mit gleichem Muster, Präfix einer Logzeile, Anfrage und Antwort über LSP und MCP (Teil von #4002)
