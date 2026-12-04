### Neu

- Herkunft einer Ausgabe in der IDE (#2613, `search.output`): Der Befehl „Atlas-Suche: Herkunft einer Ausgabe …“ nimmt eingefügte Logzeilen oder Meldungen entgegen und zeigt je Zeile die Formatmuster, resourcestrings, Texttabellen und Verkettungen, die sie erzeugt haben können, im Ergebnisfenster: mit Stelle, eingesetzten Werten („%d = 600“) und dem Text der anderen Sprache; Doppelklick springt hin. Der Server bietet dafür den Befehl `atlas.server.findOutputSource`, dieselbe Suche wie das MCP-Werkzeug `find_output_source`.
