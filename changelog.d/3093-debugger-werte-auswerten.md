### Geändert

- Plugin: Im Debugger erreichen die Fenster „Auswerten“ und „Variablen“, die Vervollständigung in den Debugger-Dialogen samt Verlauf sowie die Visualisierer und die eigene Wertdarstellung ihre Logik über Verträge, die die Composition beim Anmelden füllt. Die Werttypen der Visualisierer-Arten und der Herkunft einer Darstellungsregel liegen in eigenen Contract-Units (#3093).
- Plugin: Werteverlauf, Objektmarken, Objektzählung, DataSet-Tabelle, Hover-Baum, Rückgabewerte, Logpunkt-Werte, „Parallel auswerten“ und die Gruppen der Methodenhaltepunkte erreichen ihre Logik im Debugger ebenfalls über Verträge (#3093).
- Plugin: Die Plätze der Logik für Werte und Auswertung stehen in eigenen Units (Debug.Hosting.ValuesLogic, Debug.Composition.Values) (#3093).
- Plugin: „Kein Zugriff auf Wert“ erreicht seine Logik im Debugger über einen Vertrag; die Werttypen und Projektoptionen liegen in einer eigenen Contract-Unit (#3093).
