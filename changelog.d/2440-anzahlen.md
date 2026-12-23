### Neu
- „Meine Issues“ zeigt hinter jeder Abfrage der Klappliste die Trefferzahl, vom Tracker gezählt, ohne die Issues zu laden. Abschaltbar mit `issues.counts.queries` (#2440)
- Hinter `unit …;` steht, wie viele offene Issues die Unit erwähnen, mit den ersten drei Kennungen („⚑ 3 offene Issues erwähnen diese Unit · ATL-2431, ATL-2398, …“). Ein Klick zeigt sie. Gefragt wird nur für sichtbare Units und höchstens alle zehn Minuten; ohne Treffer oder Verbindung steht nichts da. Abschaltbar mit `issues.counts.editor` (#2440)

### Tests
- DUnitX-Tests für das Zählen bei YouTrack (auch „zählt noch“) und GitHub, die Fristen je Abfrage und Unit, die Pause nach einem Fehler, die Texte und den Klick (#2440)
