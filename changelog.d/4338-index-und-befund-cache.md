### Behoben
- Vervollständigung und „Unit einbinden“ bieten keine Units mehr an, die nur als Quelltext im Browsing-Pfad liegen (etwa `ToolsAPI`) und die der Compiler deshalb nicht findet
- Namen aus der Bibliothek: Nach dem Aktualisieren einer Komponente erscheinen neue Typen ohne Neustart; ein Fehler beim Aufbau leert die Liste nicht mehr für die ganze Sitzung, und Projekte mit verschiedenen Plattformen verdrängen ihren Stand nicht mehr gegenseitig
- Prüfläufe übernehmen keine veralteten Befunde zu Stückliste und Lizenzen mehr, wenn sich die Map-Datei neben der exe oder die Lizenz einer Bibliothek ändert, die nur ein weiteres Programm im geprüften Ordner verwendet

### Geändert
- Der Server startet schneller, wenn weitere Atlas-Prozesse laufen: Das Aufräumen des Index-Caches fragt jede gesperrte Datei nur noch einmal
