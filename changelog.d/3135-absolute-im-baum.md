### Behoben

- `absolute` wird am Syntaxbaum erkannt statt im Text: `unused-local` hält `X absolute AB` nicht mehr für eine Verwendung von `A`, und ein Kommentar oder Bezeichner mit dem Wort `absolute` im var-Abschnitt hält Prüfungen, Datenfluss und das Sortieren von var-Blöcken nicht mehr an (#3135).
