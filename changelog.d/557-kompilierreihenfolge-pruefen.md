### Neu
- Kompilierreihenfolge der Projektgruppe (#557): Vor jedem Gruppen-Build und mit dem Befehl „Projektgruppe prüfen“ meldet Atlas, wenn ein Projekt ein Package nutzt, das erst danach gebaut wird, und Zyklen zwischen Projekten (Schalter `build.checkGroupOrder`). Auf Befehl trägt Atlas nach Rückfrage die Abhängigkeit in die `.groupproj` ein; neuer Serverbefehl `atlas.server.groupOrder`.
