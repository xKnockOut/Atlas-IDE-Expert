### Behoben
- „Fehlalarm melden …“ mit „Namen ersetzen“ ließ Texte des Projekts stehen: Bei einem Interface mit GUID blieben alle Zeichenketten im Original, die Texte in `{$REGION …}` und `{$MESSAGE …}` immer. Bereiche entfallen jetzt mit den Kommentaren, Texte in Direktiven werden wie andere Zeichenketten ersetzt, GUIDs durch eine neutrale gültige (#2604).
- `--leak-gaps` meldete Create-Stellen ohne Befund, obwohl eine Regel sie meldet, wenn der Befund in der Baseline stand oder unter `--min-severity` lag. Beide zählen beim Rückspiel nicht mehr (#3840).
