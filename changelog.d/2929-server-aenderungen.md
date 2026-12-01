### Geändert

- Plugin: Der gemeinsame Teil der Code-Aktionen mit Änderungen vom Server (Befehl ausführen, Antwort lesen, Argumente ergänzen) liegt jetzt in `Atlas.Plugin.Lsp.ServerEdits`; `TAtlasIdeServerEdit` nutzt für Puffer, Vorschau und Übernehmen den Vertrag `IAtlasCodeEdits`. Vorschau und Übernehmen für Base stehen in `TAtlasIdeRename` (#2929).
