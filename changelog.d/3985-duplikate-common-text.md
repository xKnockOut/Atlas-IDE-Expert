### Geändert
- Strukturgleiche Kopien mit Stellen in `Atlas.Common` und `Atlas.Text` zusammengelegt (16 Gruppen aus #3922): Bereichsprüfungen nutzen `TTextRange.Encloses` und den neuen Vergleich `TTextRange =`, Binärsuchen über Token `TokenFrom`, Hexziffern `TTextChars.HexDigitValue`, Spalten `TTextColumns.ColumnOf`, Parametervergleich `TTextArrays.SameTexts`, Feld- und Aufrufnamen `TSyntaxNodes.FieldName`, relative Pfade `TMetricsCollector.RelativePath`; neu sind `TTextArrays.WithoutTexts`, `TTextArrays.SortTexts`, `TPascalScan.Unquoted`, `TPascalScan.WithoutQuotes` und `TSqlText.QuotedEnd` (#3985)

### Tests
- Tests für die neuen gemeinsamen Helfer `TTextArrays.WithoutTexts`, `TTextArrays.SortTexts`, `TPascalScan.Unquoted`, `TPascalScan.WithoutQuotes`, `TSqlText.QuotedEnd` und den Vergleich von `TTextRange` (#3985)
