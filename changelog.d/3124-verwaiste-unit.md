### Neu

- Prüfregel `project-unit-orphan` (Hinweis, Standard aus): meldet `.pas` im Projektordner, die weder eingetragen noch über `uses` erreicht sind. Mit `scope` `projectGroup` zählen auch die anderen Projekte der Gruppe; `ignore` nimmt Ordner oder Dateien aus (#3124).
