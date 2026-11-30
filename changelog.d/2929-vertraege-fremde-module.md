### Geändert

- Plugin: Analyse, Suche, Regeln und Tests rufen Editorbefehle über die Verträge `IAtlasEditorCommands` und `IAtlasProblemFixes`, der Hover holt Erklärung, Aktionen und Zeilen der Debugwerte über `IAtlasDebugValueDetails` des Debuggers; Abschnitte der Unit, Quelldateien und Randspalten liegen als reine Rechnung in `Atlas.Plugin.Editor` (#2929). Kein anderes Modul bindet mehr eine Unit der Editor-Funktionen ein.
