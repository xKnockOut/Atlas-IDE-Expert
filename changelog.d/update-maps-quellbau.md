### Behoben
- AtlasUpdate (Delphi 12, Bau aus dem Quelltext): Die Map-Dateien des eigenen Baus kommen jetzt neben die BPLs, unter deren Namen. Bisher übernahm das Update nur die BPLs und löschte den Bauordner; der Einfrier-Wächter und Fehlerberichte nannten in Delphi 12 deshalb nur Adressen statt Unit, Routine und Zeile.

### Tests
- `TCommonUpdatesTests.StagesBuiltBplsWithMaps`: BPLs und Maps ersetzen die des Release-Pakets, Map des Linkers ohne Versionsendung unter dem Namen der BPL.
