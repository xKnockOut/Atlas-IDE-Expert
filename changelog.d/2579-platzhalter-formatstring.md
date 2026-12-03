### Neu

- Vervollständigung: Nach `%` im Formatstring von `Format`, `FmtStr` und eigenen Formatroutinen öffnet sich die Liste mit Platzhaltern passend zum Typ des zugehörigen Arguments (`%d`/`%x` bei Ganzzahlen, `%.2f`/`%n` bei Gleitkomma, `%s` bei Text) und einer Beispielausgabe nach den Formateinstellungen des Systems (`Double → '1,234.50'`). Ohne Argument kommen alle Platzhalter, im Dokument häufige zuerst. Abschaltbar mit `completion.formatSpecifiers` (#2579).
