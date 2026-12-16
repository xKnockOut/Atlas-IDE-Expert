### Behoben
- Linux-Server: Das Diagnoselog zählt die Laufmarke eines noch laufenden zweiten Servers nicht mehr als abgebrochenen Lauf und löscht sie nicht (unter Linux sperrt eine offene Datei das Löschen nicht). Unter FPC: Zeichenkonstanten #$80..#$FF neben anderen Zeichen bleiben Zeichen statt `?`, `TryGetValue<TJSONObject>` auf einen Text liefert False, `Format` rückt verschachtelte JSON-Werte wie Delphi ein, `TStringBuilder.Create(Length(…))` mit leerem Text hängt nicht mehr (#3990)
- Debugger: Zahlen in der Liste ignorierter Exception-Klassen gelten unter Delphi 12 nicht mehr als Klassennamen (#3990)

### Tests
- 22 weitere Testunits laufen unter Free Pascal (Tools/Linux/FpcTests.txt); die übrigen Einträge in FpcTestsOffen.txt tragen eine Begründung, Nicht-Testunits sind aus der Liste entfernt. Das FPC-Testprogramm übersieht keine Testklassen mehr, deren Dokumentation „end;“ enthält (#3990)
