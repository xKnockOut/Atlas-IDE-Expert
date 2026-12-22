### Neu
- Sprint-Kachel mit YouTrack: Der Burndown folgt dem Bericht, den YouTrack zum Sprint führt, und sinkt damit auch, wenn Issues aus dem Sprint genommen oder Schätzungen verkleinert werden. Der Tooltip je Tag nennt „YouTrack-Bericht“. Atlas liest den Bericht nur, legt keinen an und lässt keinen neu rechnen. Ohne lesbaren Bericht, bei einem Board mit Cumulative Flow und bei GitHub rechnet Atlas wie bisher selbst. Abschaltbar mit `issues.sprint.report` (#2441)

### Tests
- DUnitX-Tests zum Sprint-Bericht mit Beispielantworten: Lesen und Ablehnen der Antworten, nur GET, gemeinsame Zeitgrenze, Zuordnung der Berichtstage zu den Sprinttagen, Anschluss der eigenen Rechnung bei einem überholten Bericht, Zwischenspeicher und Einstellung (#2441)
