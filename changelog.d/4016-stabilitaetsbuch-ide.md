### Neu
- Stabilitätsbuch in der IDE (#4016): Atlas hält Abstürze der IDE (aus der Sitzungsmarke, mit der zuletzt fehlerhaften Funktion), Hänger über der Schwelle, Abschaltungen durch die Sicherung, Abstürze des Servers und interne Compilerfehler (Codes und belegter Adressraum) mit Zeit, Atlas- und Delphi-Version in `%LOCALAPPDATA%\Atlas\stability.jsonl` fest. Geschrieben wird im Hintergrund, nie im Hauptthread; Projekt-, Unit- und Dateinamen kommen nicht hinein, gesendet wird nichts. Ein abgerissenes Zeichen in der Datei kostet nur seine Zeile, nicht das ganze Buch.
- Einstellungen `diagnostics.stabilityLog` (Vorgabe an) und `diagnostics.stabilityDays` (Vorgabe 90 Tage, 1 bis 365; Älteres entfernt Atlas beim Start der IDE) auf der Seite „Allgemein“ (#4016).
- Diagnosepaket: Der Teil „Logs“ enthält die letzten 30 Tage des Stabilitätsbuchs als `plugin/stability.jsonl` (#4016).

### Tests
- Tests für den Schreiber des Stabilitätsbuchs (alle fünf Quellen, Reihenfolge, mehrere Threads, abgeschaltet, Aufräumen, Schreibfehler, nach dem Beenden), IDE und letzte Funktion in der Sitzungsmarke, Klasse der Ausnahme beim Auslösen der Sicherung, die beiden Einstellungen, ungültiges UTF-8 im Buch und das Stabilitätsbuch im Diagnosepaket (#4016).
