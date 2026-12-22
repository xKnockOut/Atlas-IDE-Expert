### Neu
- „Meine Issues“ zeigt mit „Alle zusammen“ in der Klappliste „Projekt: … ▾“ eine Liste über alle Tracker-Projekte und Verbindungen: je Zeile eine Marke für die Quelle, „Beginnen“, Vorschau und Browser für das Projekt der Zeile, ein gemeinsamer Filter (nur offene, mir zugewiesen, Label bzw. Typ) und eine gemeinsame Sortierung (zuletzt geändert, offene zuerst, Quelle). Dasselbe Tracker-Projekt über zwei Verbindungen steht einmal da; eine nicht erreichbare Verbindung steht als Hinweis unter der Liste, die übrigen bleiben. Abschaltbar mit `issues.allTogether` (#2645)
- Fenster „Atlas-Issue“: Issue-Kennungen in Beschreibung und Kommentaren (`#42`, `owner/repo#42`, `ATL-12`) sind Links in die Vorschau des Ziels, auch aus einer anderen Verbindung mit deren Token, ohne Zugang im Browser. Dahinter steht der Zustand; unbekannte lädt Atlas nacheinander im Hintergrund nach. Codeblöcke bleiben Text. Abschaltbar mit `issues.preview.issueLinks` (#2645)

### Behoben
- „Beginnen“, „Prüfen“ und „Beenden“ in der Issue-Vorschau, der Befehlspalette und im Board gelten dem Projekt mit dem Tracker des Issues. Ein Issue aus einem anderen Repository lässt sich nicht mehr in der Arbeitskopie des gerade gewählten Projekts beginnen, und „#42“ von dort gilt nicht als das aktuelle Issue „#42“ (#2645)

### Tests
- DUnitX-Tests für Zusammenführen, Sortieren, Dubletten, Filter und Hinweise fehlgeschlagener Verbindungen mit gefälschten Anbieter-Ergebnissen ohne Netz, „zuletzt geändert“ in den Listen von GitHub und YouTrack, die Kachel „Alle zusammen“, das Erkennen der Kennungen im Markdown (nicht in Code), ihre Zuordnung zur Verbindung und das Nachladen der Zustände (#2645)
