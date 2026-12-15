### Neu
- `resolve_address` nimmt mit `message` die Meldung des Fehlerdialogs („Exception ERangeError in Modul X.bpl bei 0089CDC2“) und nennt Segment, Offset, Routine und Zeile, bei `ERangeError`/`EIntOverflow` die Laufzeitprüfung (`@BoundErr`, `@IntOver`), außerhalb des Moduls einen Hinweis auf Modulname und Ladeadresse, ohne Zeilennummern einen auf `DCC_MapFile=3`; dasselbe auf der Kommandozeile mit `--resolve-address <Meldung> --map <Datei> [--base <Ladeadresse>]` (#3856).
### Tests
- DUnitX-Tests für Meldung, Win64-Basis, Adresse außerhalb, Laufzeitprüfung, Map ohne Zeilen und `--resolve-address` (#3856).
