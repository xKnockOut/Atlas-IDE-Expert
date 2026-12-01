### Geändert

- Plugin: Jedes Modul liest die Plugin-Einstellungen über `TAtlasSettings` (`Atlas.Plugin.Settings.Access`), dessen Quelle Base ab der Unit-Initialisierung setzt; so lesen auch Features umgestellter Module die Einstellungen ohne `TAtlasIdeSettings`. `IAtlasPluginSettings` und `Atlas.IDE.Base.Foundation.PluginSettings` entfallen (#3093).
