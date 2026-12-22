### Neu
- Reiter „Stabilität“ im Fenster „Atlas-Diagnose“ (#4016): zeigt das Stabilitätsbuch als Balken je Tag mit Versionsgrenzen, als Tabelle je Atlas- und Delphi-Version (Tage, Abstürze, Hänger über 1 s, Abschaltungen, Neustarts des Servers, interne Compilerfehler) und mit den Ereignissen des gewählten Tags. Filter nach Zeitraum, Version und Art; „Bericht kopieren“ und „Verlauf leeren …“ mit Rückfrage. Doppelklick auf einen Hänger zeigt ihn im Reiter „Hänger“, solange er dort noch steht. Der Reiter braucht `diagnosticMode.pluginTimings` nicht.

### Geändert
- Fenster „Atlas-Diagnose“: Passen die Reiter nicht nebeneinander, stehen sie in mehreren Zeilen, statt rechts aus dem Fenster zu laufen (#4016).

### Tests
- Tests für Auswertung, Texte, Filter, Zustände und Höhenrechnung des Reiters „Stabilität“, die Spaltenrechnung der gezeichneten Tabellen, ihre Bedienung mit der Tastatur und die Anbindung des Reiters (#4016).
