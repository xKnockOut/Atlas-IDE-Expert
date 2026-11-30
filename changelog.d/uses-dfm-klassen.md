### Behoben

- „unused-uses“ und „Alle ungenutzten entfernen“ werten jetzt die Klassen der Komponenten in der .dfm/.fmx aus: Eine Unit, deren Klasse dort angelegt wird (z. B. JvDateTimePicker für ein TJvDateTimePicker-Objekt), gilt als im interface-Teil gebraucht, auch wenn die .pas die Klasse nicht selbst nennt.
