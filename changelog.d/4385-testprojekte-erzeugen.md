### Tests
- Testprojekte: `Tools/Update-TestProjects.ps1` schreibt die Unit-Listen von `Atlas.Tests` und `Atlas.Plugin.Tests` (`.dpr`, `.dproj`) aus dem Verzeichnisbaum. Pull Requests nach `Prepare/**` ändern sie nicht mehr, die CI trägt neue Testunits ein (#4385).
- Testordner: Die 2.026 Units aus `Tests/IDE.Expert` liegen jetzt unter `Tests/<Package>/<Ordner der geprüften Unit>`; 22 Units mit Namen aus der Zeit vor den Modulen heißen nach ihrem Package (#4385).
