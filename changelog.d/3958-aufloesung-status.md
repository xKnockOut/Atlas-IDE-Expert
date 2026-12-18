### Neu
- Status des Servers mit der Auflösungsgüte der Projekt-Units (`indexResolution` in `atlas.server.status`, Zeile „Auflösung: 96 % von … Verwendungen eindeutig“): im Hintergrund gezählt, älterer Stand als `stale`, keine Zählung während eines Indexaufbaus und höchstens eine je Minute; Grundlage für das Statusfeld der IDE, abschaltbar mit `index.coverage` (Teil von #3958)

### Tests
- Zählung im Hintergrund mit älterem Stand, Pause und Indexaufbau, Abbruch der Zählung, `indexResolution` im Status und `TDocTreeJob.Peek` (#3958)
