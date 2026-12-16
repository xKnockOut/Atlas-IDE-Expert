### Behoben
- Linux: Die Versionsverwaltung (git, svn) liefert nach Abbruch oder Zeitablauf den richtigen Exit-Code (128 + Signalnummer) statt 0; die Auswertung teilen sich jetzt der Läufer für git und svn und der Compiler-Läufer (#4033)

### Tests
- FPC-Tests für den Exit-Code des Läufers für git und svn nach normalem Ende, Zeitablauf und Abbruch sowie für die gemeinsame Auswertung `TLinuxExitCodes` (#4033)
