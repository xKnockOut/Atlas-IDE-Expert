### Sicherheit
- Projektaufgaben, die von selbst starten (nach dem Speichern, vor dem Build, vor dem Start oder nach dem Ende des Programms eines Startprofils), laufen erst nach Zustimmung des Benutzers (F-13): Atlas fragt einmal mit Name, Befehl und Argumenten („Erlauben“, „Nicht jetzt“, „Für dieses Projekt nie“) und fragt erneut, wenn sich Befehl, Argumente, Arbeitsordner, Umgebung oder Auslöser ändern. Die Zustimmung liegt je Benutzer in `%APPDATA%\Atlas\task-trust.json`, nie im Projektordner; von Hand gestartete Aufgaben fragen nie. Unbeaufsichtigte Läufe setzen `ATLAS_TASK_TRUST=allow`.

### Geändert
- `taskRunner.runOnSave` ist in der Vorgabe aus (F-13).
