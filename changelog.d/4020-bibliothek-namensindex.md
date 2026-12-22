### Neu
- Leichter Namensindex der Bibliothek: Die Vervollständigung bietet Routinen, Konstanten, Variablen, Typen und Enum-Werte aus Bibliotheks-Units an, die das Projekt noch nicht einbindet, mit automatischem `uses`-Eintrag (z. B. `ShellExecute` aus `Winapi.ShellAPI`), gereiht hinter Index und IDE-Typen. Gelesen wird nur der interface-Teil aller Units der Bibliotheks- und Browsing-Pfade, im Hintergrund nach den Stufen des Index; gespeichert je Delphi-Version im gemeinsamen Cache, ein zweiter Start liest nur ihn. Prüfregeln, Referenzen und Umbenennen sehen die Namen nicht. Neue Einstellung `index.libraryNames` (Vorgabe an; entfällt mit `index.libraryPaths`) (#4020)

### Tests
- DUnitX-Tests für das Lesen der interface-Namen, die Cache-Datei, den Abgleich mit den Dateien, den Aufbau im Hintergrund, die Vervollständigung mit `uses`-Eintrag, den Rückruf `LibraryNamesFor` und die Einstellung; Benchmark mit 4.000 Units und 204.000 Namen (#4020)
