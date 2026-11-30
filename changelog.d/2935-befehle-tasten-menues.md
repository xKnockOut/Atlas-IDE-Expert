### Geändert

- Plugin: Die Tastenkürzel der Editorbefehle belegt Base über den Vertrag `IAtlasEditorKeyGroups` (`Atlas.IDE.Base.Foundation.EditorKeys`), die Editorbefehle im Hauptmenü „Atlas“ führt `IAtlasEditorMenu` (`Atlas.IDE.Base.Foundation.EditorMenu`) aus; beide sucht Base bei jedem Neubelegen bzw. Klick in der Registry. Das Kontextmenü zählt die Befunde der Datei direkt aus dem Befundspeicher (#2935).
