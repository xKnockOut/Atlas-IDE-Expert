### Neu
- Korpuslauf: `AtlasServer --run-corpus <korpus.json> [--compare <vorlauf.run.json>]` prüft fremde Delphi-Projekte (Ordner oder Repository von github.com, Projektdatei oder `"generate"`) parallel mit Obergrenze für Anzahl und Speicher und nennt je Regel Trefferzahl, Veränderung gegenüber dem Vorlauf, neue und weggefallene Regeln, Stichprobe, Fehlalarm-Spitzen und Zeit je Projekt; Ablage nur mit Zählungen und Fundstellen, Bewertungen in `bewertungen.csv` (#3857).
### Geändert
- `Tools/Get-RuleQuality.ps1` akzeptiert die Bewertung `offen` (Stichprobe des Korpuslaufs) und zeigt sie in der Spalte Offen (#3857).
### Tests
- DUnitX-Tests für Korpusliste, Obergrenze, Ablage und Vergleich, Bewertungen, Bericht und `--run-corpus` (#3857).
