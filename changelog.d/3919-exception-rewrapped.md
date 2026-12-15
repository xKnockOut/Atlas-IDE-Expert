### Experimentell
- Prüfregel `exception-rewrapped` (Hinweis, Gruppe Exceptions, experimentell: nur im Profil `strict`): meldet im Handler `on E: … do` ein `raise X.Create(… E.Message …)` (auch `CreateFmt`, `E.ToString`), das Klasse und Aufrufstapel von `E` verliert, und schlägt `Exception.RaiseOuterException(…)` oder `raise;` vor. Still bei `RaiseOuterException`/`ThrowOuterException`, `E` als Argument und Protokollaufrufen; mit `"exception-rewrapped": "off"` abschaltbar (#3919).

### Geändert
- `generic-exception-raised` schweigt bei einer umgepackten Ausnahme; dort nennt `exception-rewrapped` beides in einer Meldung (#3919).

### Tests
- DUnitX-Test für `exception-rewrapped` mit verschachtelten Handlern (inneres `E` verdeckt das äußere; äußeres `E` im inneren `except`) (#3919).
