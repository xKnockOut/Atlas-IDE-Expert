### Neu
- Offene Issues zu einer Unit (`issues.mentions`, Vorgabe aus; GitHub und YouTrack): Leiste über dem Editor, wenn offene Issues die Unit, eine Klasse, eine Methode oder eine Zeile nennen, mit „Anzeigen“ und „Für diese Unit ausblenden“ (hält über einen Neustart); Marken mit der Kennung hinter den Köpfen der genannten Klassen und Methoden, mit Kurzvorschau und Strg+Klick; Befehl *Offene Issues zu dieser Unit* mit den Stellen im Ergebnisfenster. Geholt wird höchstens stündlich im Hintergrund, gemerkt werden nur Kennung, Titel und Stellen (#2139).
- Einstellungen dazu: auch Kommentare durchsuchen (`issues.mentions.comments`, Vorgabe aus) und Genauigkeit der Marken (`issues.mentions.minimumKind`: `unit`, `symbol`, `line`) (#2139).

### Tests
- Seitenweises Lesen offener Issues (GitHub, YouTrack), Zuordnung der Namen, Zwischenspeicher, Dienst, Liste, Leistentext und Kopfzeilen; Zeitmessung über 500 Issues als Benchmark (#2139).
