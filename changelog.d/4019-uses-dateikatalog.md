### Neu
- uses-Vervollständigung mit Units aus den Pfaden: Im `uses`-Abschnitt erscheinen auch Units, die noch nicht im Index stehen, nach ihren Dateinamen im Projektordner, in den Suchpfaden und in den Bibliotheks- und Browsing-Pfaden der Installation (Bibliothekspfad auch `.dcu`, dann ohne Pfad im Detail); gleiche Gruppen und Reihenfolge wie die Index-Einträge, keine Doppelten. Die Ordner liest die Unit-Suche je Projekt einmal und hält den Katalog im Speicher (#4019)

### Tests
- DUnitX-Tests für den Katalog der Unit-Dateien (Ordnerarten, Reihenfolge, `.dcu` durch `.pas` ersetzt, einmal gelesen), die Zusammenführung mit dem Index in der uses-Vervollständigung, den Rückruf `UnitFilesFor` und ein Benchmark mit 20 000 Unit-Dateien (#4019)
