### Behoben
- Stückliste (SPDX): Jede `LicenseRef-…`-Kennung, auch aus `sbom.components`, ist jetzt im Dokument definiert; der Lizenzausdruck verweist darauf. Indy nennt wieder beide Lizenzen zur Wahl (`LicenseRef-IndyBSD OR MPL-1.1`).
- Aufgaben-Zustimmung: Fehlt sie bei mehreren Projekten einer Gruppe, fragt Atlas nacheinander und baut die Projekte danach nacheinander neu. Vorher konnte eine Frage über der anderen erscheinen und der zweite Neubau am laufenden ersten scheitern.
- Ereignis-Karte: Die Auswahl bleibt nicht mehr auf einer Zeile stehen, an der nach einem Filterwechsel ein anderes Ereignis steht.

### Geändert
- `unused-public-member`: Bei mehreren Prüfthreads teilen sich alle die ausgewerteten Namen je Datei, statt sie je Thread neu zu ermitteln.

### Tests
- `LicenseRef` in SPDX, gesammelte Fragen und Neubauten, Auswahl und abgebrochenes Füllen der Ereignis-Karte, gemeinsame Werte im Gedächtnis der Prüfregeln.
