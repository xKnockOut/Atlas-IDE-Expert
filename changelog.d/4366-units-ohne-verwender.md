### Tests
- Units ohne Verwender (#4366): `Check-PackageDependencies.ps1` meldet Units unter `Packages/` und `Application/`, die keine andere Produktiv-Unit einbindet; bekannte Fälle stehen mit Grund in `Tools/UnusedUnits.known.txt`. Vier solche Units sind entfernt oder nach `Tests/Support` verschoben.
