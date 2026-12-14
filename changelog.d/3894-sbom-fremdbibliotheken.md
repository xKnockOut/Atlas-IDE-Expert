### Geändert
- Stückliste: Mitgelieferte Fremdbibliotheken der Installation (DUnitX, auch nur als DCU, Indy, Skia4Delphi, Box2D, DUnit) werden eigene Komponenten mit eigenem Lieferanten und eigener SPDX-Lizenz statt „Embarcadero“; `sbom.components` überschreibt die Angaben mit dem Namen der Komponente als `match`. GetIt-Pakete unter `CatalogRepository` gelten als Bibliothek, die Wurzel bestimmen ihre Kennzeichen, sonst der Paketordner (#3894).

### Tests
- Stückliste: DUnitX nur als DCU, Indy, Skia4Delphi, GetIt-Paket, Überschreiben über `sbom.components`, RTL und VCL bleiben Embarcadero (#3894).
