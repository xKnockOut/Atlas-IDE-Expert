### Geändert

- Die Zuordnungstabelle `Tools/UnitAssignment*.tsv` und die Übergangsoptionen `layerPrefixes`/`layerPackages` der Regeln `architecture-role-import` und `architecture-contract-content` sind entfallen: Jede Unit eines Plugin-Packages heißt nach ihrem Package (`<Package>.*`), und `Tools/Check-PackageDependencies.ps1` leitet Package und Modulgrenzen aus dem Ordner ab. Die Testkategorie je Modul liest `Tools/Check-TestCoverage.ps1` aus dem Unit-Namen (#3093).
