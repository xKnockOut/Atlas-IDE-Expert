### Tests
- Testprojekte: `Tools/Update-TestProjects.ps1` schreibt die Unit-Listen von `Atlas.Tests` und `Atlas.Plugin.Tests` (`.dpr`, `.dproj`) aus dem Verzeichnisbaum. Pull Requests nach `Prepare/**` ändern sie nicht mehr, die CI trägt neue Testunits ein (#4385).
