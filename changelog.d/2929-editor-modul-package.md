### Geändert

- Plugin: Die Editor-Funktionen (Vervollständigung, Parameter-Hints, Hover, Editorleiste, Gliederungsfenster, Bearbeitungshilfen, Zeichnungen, Tasten und Menüs) liegen jetzt im eigenen Modul-Package `Atlas.IDE.Editor`. Es meldet sich als Modul `atlas.editor` bei Base an, stellt seine Beiträge über seinen Scope bereit und erreicht Base nur über dessen Verträge und `TAtlasIdeHost` (neu: `OpenSignature`). Base startet die Editor-Funktionen nicht mehr selbst (#2929).
