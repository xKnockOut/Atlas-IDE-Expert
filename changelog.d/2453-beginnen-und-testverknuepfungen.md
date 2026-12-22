### Behoben
- Fenster „Atlas-Issue“: Mit Tests verknüpfte Punkte der Checkliste eines YouTrack-Issues behalten ihre Tests, egal in welchem Projekt oder auf welchem Weg das Issue geöffnet wird. Bisher lagen die Verknüpfungen je YouTrack-Projekt getrennt und fehlten, wenn das Projekt nicht feststand oder ein anderes war (#2644, #2453)
- „Beginnen“ bleibt in dem Projekt, in dem geklickt wurde. Bisher konnten Rückfragen und Branch in einem anderen Projekt landen, wenn bei „Alle“ oder „Alle zusammen“ eine Zeile eines anderen Projekts angeklickt wurde, während Atlas noch prüfte, ob das Issue blockiert ist, oder es zu einer Kennung im Editor erst abfragte (#2453)
- „Beginnen“ an einer Kennung im Editor nimmt das Projekt, zu dessen Tracker die Kennung gehört, auch wenn „Meine Issues“ gerade ein anderes Tracker-Projekt zeigt. Gehört kein offenes Projekt dazu, erscheint eine Meldung, und es entsteht kein Branch (#2453)

### Tests
- DUnitX-Tests für die Ablage der Testverknüpfungen (YouTrack unabhängig vom Projekt, GitHub je Repository getrennt), für das Projekt bei „Beginnen“ (Projekt der Kennung, Wechsel während der Abfrage, fremder Tracker) und für die Entscheidungen zwischen Prüfung und Beenden: keine Prüfung, Dialog statt Rückfrage, inzwischen ein anderes oder kein Issue begonnen, Nachführen im Tracker (#2453)
