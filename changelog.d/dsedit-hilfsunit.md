### Behoben

- Auswerten mit Funktionsaufrufen (Tabelle einer Datenmenge, Hilfs-Unit, `SetAsString`, `Now`) brach ohne Grund ab: Atlas nahm die Meldung „läuft“, mit der der Debugger den Aufruf ausführt, als Ende der Auswertung. Damit geht auch „Wert ändern“ in der Datenmengen-Tabelle (#3024), im Bearbeiten (`dsEdit`/`dsInsert`) nur im Puffer des aktuellen Datensatzes; die Hilfs-Unit `Atlas.Debug.DataSets` setzt dann ebenfalls nur den Puffer.
- „Wert ändern“ in der Datenmengen-Tabelle scheiterte mit „AsString = ''“: Delphis Ändern einer Eigenschaft (erster Versuch) verbrauchte das Zeitbudget von 3 s. Jetzt zuerst der Setter-Aufruf, Ändern nur noch als Rückfall, und 15 s für alle Schritte.
- `debug_evaluate` (MCP) mit `sideEffects` ließ nur Getter zu, keine Funktionsaufrufe, anders als beschrieben.
