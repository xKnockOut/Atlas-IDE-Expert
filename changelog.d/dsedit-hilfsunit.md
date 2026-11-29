### Geändert

- Datenmenge als Tabelle (#3024): Ändern im Bearbeiten (`dsEdit`/`dsInsert`) geht über die Hilfs-Unit `Atlas.Debug.DataSets`; sie setzt dann nur den Puffer des aktuellen Datensatzes, Post oder Cancel bleiben beim Programm. Ohne Hilfs-Unit nennt Atlas den Grund gleich: Der Debugger ruft keine Setter wie `AsString` auf.
