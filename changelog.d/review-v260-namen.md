### Behoben
- Vervollständigung: Nach einer Liste im `uses`-Abschnitt konnte die nächste Liste im Rumpf mit einer Zugriffsverletzung abbrechen oder Namen der falschen Unit zuordnen
- Vervollständigung: Mit vielen Units, `uses`-Einträgen und Unit-Namespaces kommt die Liste wieder ohne sekundenlange Pause, im Rumpf wie im `uses`-Abschnitt
- „Unit einbinden“ und Vervollständigung: `System` und `SysInit`, die der Compiler immer einbindet, werden nicht mehr zum Einbinden angeboten, etwa bei `HInstance`
- Vervollständigung, „Unit einbinden“ und Symbolsuche: Bibliotheks-Units, deren Kopfkommentar eine Zeile mit dem Wort „implementation“ beginnt, verlieren im Namensindex nicht mehr alle Namen
- Vervollständigung und „Unit einbinden“: Der Namensindex der Bibliothek kennt auch die Werte von Aufzählungen ohne Typnamen, etwa `rfReplaceAll` aus `set of (…)`, und führt Konstanten aus dem Ausdruck eines Enum-Werts nicht mehr als dessen Werte
- uses-Vervollständigung: Hängt ein Netzlaufwerk im Suchpfad, wartet nur noch die erste Liste bis zu 200 ms darauf, nicht mehr jeder Tastendruck
