### Geändert

- Plugin: Die Komposition von Base heißt nach Rollen `Atlas.IDE.Base.Shell.Composition.*` (vorher `Atlas.IDE.CodeInsight.Composition.*`, Ordner `Source/Shell`), ihre Adapter `Atlas.IDE.Base.Shell.Adapters.*` (vorher `Atlas.IDE.CodeInsight.Adapters.*`, Ordner `Source/Shell`) (#3093).
- Plugin: Verträge der Foundation von Base nennen nur noch Contract-Typen (`Atlas.Plugin.Editor.Contract`, `Atlas.Plugin.Completion.Contract`, neu `Atlas.Plugin.Diagnostics.Contract`); neuer Vertrag `Atlas.IDE.Base.Foundation.ModuleContributions` für Beiträge der Module (#3093).
