### Neu
- Stabilitätsbuch, Kern (#4016): Ereignisse der Arten Absturz, Hänger (mit Dauer und Schwelle), Abschaltung durch die Sicherung, Server-Absturz und interner Compilerfehler als eine Zeile JSON je Ereignis (`stability.jsonl`), mit Anhängen unter kurzer Sperre für mehrere IDE-Instanzen, Aufbewahrung (älteres wird beim Aufräumen entfernt) und Überspringen beschädigter Zeilen. Projekt-, Unit- und Dateinamen kommen nicht hinein, von internen Compilerfehlern nur die Codes (z. B. `F2084 URW1147`). Auswertung je Tag (mit Versionsgrenzen) und je Atlas- und Delphi-Version (Tage, Abstürze, Hänger über 1 s, Abschaltungen, Server-Neustarts, Compilerfehler) sowie Filter nach Zeitraum, Version und Art.
- `analyze_report`: Enthält das Diagnosepaket `stability.jsonl`, hängt die Auswertung den Abschnitt „Stabilität je Version“ an (#4016).

### Tests
- Tests für Zeilenformat, beschädigte Zeilen, Aufbewahrung, Anhängen und Aufräumen der Datei, Datenschutz, Auswertung je Tag und je Version, Filter, Text des Abschnitts und das Lesen von `stability.jsonl` aus dem Diagnosepaket (#4016).
