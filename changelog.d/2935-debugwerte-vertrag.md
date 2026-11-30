### Geändert

- Werte im angehaltenen Debugger für Hover und Tooltip kommen über den Vertrag `IAtlasDebugValueSource` (`Atlas.IDE.Base.Foundation.DebugValues`) vom Modul Debugger; die Auswertung über den Debugger der IDE liegt jetzt dort (`Atlas.IDE.Debug.IdeValues`). Ohne Modul Debugger zeigt der Hover keinen Debugwert (#2935).
