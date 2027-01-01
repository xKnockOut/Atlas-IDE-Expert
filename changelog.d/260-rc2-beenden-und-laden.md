### Behoben
- Beim Beenden der IDE fragt Atlas Tastendienst und Meldungsfenster nicht mehr ab; die abgefangenen Zugriffsverletzungen in „Editorbefehle“ und „Search“ entfallen
- Wird das Modul Versionsverwaltung entladen, bevor ein anderes eine Arbeitskopie loslässt, gibt es keine Zugriffsverletzung mehr (im Protokoll „DebugBreakpointSets“)

### Geändert
- Scheitert die Anmeldung eines Atlas-Moduls beim Laden, stehen Modul und Fehler in `atlas.log`
