### Behoben
- Code-Abfragen: `usages` zeigt Muster und Beispiele bei Parametern mit `const`, `var` und `array of` vollständig, findet auch `case`-Marken, Werte vor einer Breitenangabe und Feldnamen in Record-Konstanten, zählt alle Namen einer Liste `A, B: T` als Deklaration und nennt bei Aufrufen ohne Klammern, Vorfahren und Vergleichen die richtige Art (#3924)
- Code-Abfragen: Das Feld `tested` erkennt Aufrufer in Testunits, statt immer „nein“ zu liefern, und sucht nur in den Testunits (#3924)
- Code-Abfragen: `usages` zerlegt nur noch Units, in denen der Name vorkommt, und braucht in großen Projekten deutlich weniger Zeit und Speicher (#3924)
- Code-Abfragen: Kurzhilfe und Wahrheitswerte erscheinen bei englischer Ausgabe ganz auf Englisch (#1351)
- MCP: Die Beschreibung von `query_code` nennt die Menge `usages`, `group by` und die Kurzform `@examples` (#3924)
- Kopierte Rümpfe: Der Hinweis zu toten Einträgen der Baseline nennt im Lauf `--check-duplicates=structure` den Befehl, der sie entfernt (#3922)
- Doku-Abdeckung: Die Meldung zur Untergrenze und das JSON runden ab wie der Bericht; mit einer Lücke steht nicht mehr 100 % da (#2428)
