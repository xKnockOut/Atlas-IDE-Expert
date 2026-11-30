### Geändert

- Code-Vorlagen sind ein eigenes Feature von Base (`Atlas.IDE.Snippets.Collection`); Erzeugen-Menü und „Neu mit Atlas“ lesen sie dort. Einsetzen und Platzhalter-Modus laufen über den Vertrag `IAtlasSnippetEditing` (`Atlas.IDE.Base.Foundation.Snippets`), die Records der Vorlagen liegen in `Atlas.Plugin.Completion.Snippets` (#2935).
