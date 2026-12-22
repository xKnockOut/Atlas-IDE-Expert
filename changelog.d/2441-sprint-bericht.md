### Neu
- Sprint-Kachel mit YouTrack: Der Burndown folgt dem Bericht, den YouTrack zum Sprint führt, und sinkt damit auch, wenn Issues aus dem Sprint genommen oder Schätzungen verkleinert werden. Der Tooltip je Tag nennt „YouTrack-Bericht“. Atlas liest den Bericht nur, legt keinen an und lässt keinen neu rechnen. Ohne lesbaren Bericht, bei einem Board mit Cumulative Flow und bei GitHub rechnet Atlas wie bisher selbst. Abschaltbar mit `issues.sprint.report` (#2441)
- „Offene Zeitbuchungen“ mit YouTrack: Der neue Reiter „Diese Woche“ zeigt die Zeit, die in dieser Woche schon gebucht ist, je Issue, Arbeitstyp und Tag mit Summen, über alle Projekte des Servers. Atlas lädt sie erst, wenn der Reiter erscheint, und speichert nichts davon. Ohne offene Zeit steht der Reiter gleich vorn. Abschaltbar mit `issues.timeWeek` (#2441)

### Tests
- DUnitX-Tests zum Sprint-Bericht mit Beispielantworten: Lesen und Ablehnen der Antworten, nur GET, gemeinsame Zeitgrenze, Zuordnung der Berichtstage zu den Sprinttagen, Anschluss der eigenen Rechnung bei einem überholten Bericht, Zwischenspeicher und Einstellung (#2441)
- DUnitX-Tests zur Zeit dieser Woche: Adresse und Seiten der Abfrage, Tag unabhängig von der Zeitzone, Zeilen, Summen und Reihenfolge, Reiter im Dialog, späte Antwort nach dem Schließen, Laden mit und ohne Token und Einstellung (#2441)
