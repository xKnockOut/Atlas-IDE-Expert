### Geändert

- Plugin: Die Werte der Atlas-Änderungssätze (`TAtlasFileChange`, `TAtlasChangeSet`, `TAtlasUndoReport` samt Aufzählungen) liegen jetzt in `Atlas.Plugin.Undo.Contract`; `Atlas.Core.Undo.Contract` behält Ziel und Speicher. Der Plan der Workspace-Edits heißt `Atlas.Plugin.Editor.WorkspacePlan` (#2929).
