### Neu
- Prüfung beim Beenden: Auf Wunsch schätzt der KI-Anbieter ein, welche Punkte der Checkliste die Änderung belegt (`assistants.finishCheck`, Vorgabe aus). Das Fenster „#1926 beenden“ zeigt dazu den Abschnitt „Einschätzung KI-Anbieter (Vermutung)“ mit Datei, Zeile und Grund je Punkt oder „nicht erkennbar“; Doppelklick springt zur Stelle. Die Vermutung hakt nichts ab, ändert weder Urteil noch Knöpfe, und „Beenden“ wartet nicht auf sie. An den Anbieter gehen die Punkte, die Namen der geänderten Units und Methoden und die geänderten Zeilen in gekürzter Form, nie Dateien aus `assistants.exclude`; gezeigt werden nur Stellen, die wirklich unter den gesendeten Zeilen sind (#2053)

### Geändert
- Optionsseite „KI-Assistenten“: „Nicht senden aus (Muster)“, Modell und Adresse des Anbieters lassen sich auch eintragen, wenn der KI-Schattentext aus ist; sie gelten ebenso für die einfachen Aufgaben (Issue zusammenfassen, Checkliste einschätzen) (#2053)

### Tests
- DUnitX-Tests für die Einschätzung beim Beenden, ohne Netz: Auszug der Änderungen (Methoden, Kürzung, Grenze), Aufbau der Anfrage, erfundene Stellen und unlesbare Antworten, ausgenommene Dateien (auch unter dem Pfad der IDE), eigenes Zeitlimit, Abbruch, Anbieter, der inzwischen fehlt, Abschnitt und Sprung im Fenster, `Shareable` der Quelle für einfache Aufgaben (#2053)
