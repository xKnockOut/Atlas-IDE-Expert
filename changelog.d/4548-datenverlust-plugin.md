### Behoben
- Einstellung aus `atlas.json` entfernen (#4548): Stand vor dem entfernten Schlüssel ein `//`-Kommentar, geriet das Komma in den Kommentar, und die Datei war danach ungültig.
- Änderungsprotokoll mit unlesbarem Satz (#4549): Ein beschädigter Satz verhindert das Laden nicht mehr, und seine Nummer wird nicht erneut vergeben.
- Änderungen an ANSI-Dateien (#4550): Enthält der neue Text Zeichen, die es in der Kodierung der Datei nicht gibt, bricht Atlas vor dem Schreiben mit einer Meldung ab, statt sie durch „?“ zu ersetzen.
- Kodierung einer Datei umwandeln (#4551): „ANSI“ ist dabei jetzt die in `atlas.json` eingestellte Codepage statt immer die des Systems.
- Blockkommentar umschalten, „Neue Zeile“ und „Markierung umschließen“ (#4552) erkennen mehrzeilige Strings und ändern deren Inhalt nicht mehr.
- Neustart des Servers beim Tippen (#4553): Die offenen Dokumente werden unter der Sperre der Sitzung gelesen und wieder geöffnet.
