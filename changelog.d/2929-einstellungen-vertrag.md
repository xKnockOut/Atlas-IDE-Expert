### Geändert

- Plugin: Die Editor-Funktionen lesen die Plugin-Einstellungen über den Vertrag `IAtlasPluginSettings` (`Atlas.IDE.Base.Foundation.PluginSettings`) statt über `TAtlasIdeSettings`; `TAtlasEditorSettings` (`Atlas.IDE.EditorSettings.Reader`) behält eine Kopie der wirksamen Werte bis zur nächsten Änderung (#2929).
