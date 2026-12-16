### Geändert
- Prüfregel `exception-rewrapped` läuft jetzt im Standardprofil statt nur in `strict`; Atlas selbst wirft an den 30 betroffenen Stellen (JSON-RPC-, MCP-, Projekt- und Dateifehler) die übersetzte Ausnahme mit `Exception.RaiseOuterException`, die ursprüngliche bleibt als `InnerException` mit Aufrufstapel erhalten (#3919).

### Behoben
- Der Kontrollflussgraph behandelt `Exception.RaiseOuterException(…)` und `ThrowOuterException(…)` wie `raise`: `result-not-set` meldete eine Funktion, deren Handler so umpackt, fälschlich als möglicherweise ohne Result (#3919).

### Tests
- DUnitX-Tests: `TFileBatch` und `TDprojReader` behalten den ursprünglichen Fehler in der Meldung und als `InnerException`; `result-not-set` schweigt nach `RaiseOuterException`/`ThrowOuterException` im Handler (#3919).
