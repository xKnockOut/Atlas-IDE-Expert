### Neu

- Fenster „Auswerten“: Strg+F7 im Rumpf einer with-Anweisung stellt dem Ausdruck die with-Variable voran, wenn sein erster Name zu ihr gehört (`Caption` in `with Form1 do` → `Form1.Caption`, verschachtelt `Form1.Edit1.Text`). Ob der Name dazugehört, prüft die Namensauflösung des Servers (neue Anfrage `atlas/qualifyWithExpression`); lokale Namen, ein Element mit unbekanntem Typ oder mit Aufruf lassen den Ausdruck unverändert. Abschaltbar mit `debug.evaluateWindow.qualifyWith` (Vorgabe an) (#3491).
