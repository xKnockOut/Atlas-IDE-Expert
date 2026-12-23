### Behoben
- `--check`: Die Prüfung einer `.dproj` übernimmt keine Befunde mehr aus einer Prüfung ihres Ordners und umgekehrt; beide prüfen mit verschiedenen Defines, sodass Befunde fehlten oder falsche erschienen
- `--check` für einen Unterordner: Änderungen an der Projektdatei darüber (`project` in `atlas.json`) und an Nachbarprojekten der Projektgruppe verwerfen den Befund-Cache
- Befund-Cache: `implicit-package-import` meldet auch nach einem neuen `uses` im `implementation`-Teil, und Regeln, die Vorfahren von Klassen nachschlagen (`interface-object-mixed`, `abstract-class-instantiated` …), rechnen nach geänderten Deklarationen in anderen Units neu
- Befund-Cache: Scheitert eine Regel mit einem Fehler (`rule-failed`), bleibt das Ergebnis nicht mehr im Cache stehen, und der Fehler geht nicht mehr verloren
- Befund-Cache: Verknüpfungen auf Ordner (Symlinks, Junctions), die im Kreis führen, halten den Lauf nicht mehr an, und viele fremde Dateien im Projektordner bremsen ihn nicht mehr
- Befund-Cache: Einträge gelöschter und umbenannter Units werden entfernt
