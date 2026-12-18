### Geändert
- `metric-unit-length` zählt nur noch Codezeilen: Leerzeilen, Kommentare, XML-Doku und Direktiven zählen nicht mehr, wie schon bei `metric-method-length`. „Unit aufteilen“ (`split_unit`, `split_units`, Code-Aktion) misst Units und Deklarationen ebenso, die Grenze `maxLines` gilt für Codezeilen (#4158)
- XMLDoc: Die Eigenschaften von `TAtlasPluginSettings` (`Atlas.Plugin.Settings.Values`) übernehmen die Doku ihrer Felder aus den Bereichs-Units (#4158)

### Tests
- `CodeLinesSkipCommentsDirectivesAndBlankLines`, `UnitLengthCountsOnlyCode` und `SizesCountOnlyCode` prüfen die Zählung nur der Codezeilen; die Mutation für `metric-unit-length` im Referenzprojekt fügt Codezeilen statt Leerzeilen ein (#4158)
