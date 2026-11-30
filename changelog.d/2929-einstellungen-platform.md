### Geändert

- Plugin: Die Werte der Plugin-Einstellungen (`TAtlasPluginSettings` samt Bereichen) und die Build-Einstellungen, auf denen sie aufbauen, liegen jetzt in `Atlas.Plugin.Settings.Values` bzw. `Atlas.Plugin.Build` (#2929). Gelesen und geschrieben wird über `TAtlasSettingsIo` (Methodenreferenzen); `Atlas.Core.Settings.Plugin` lädt und speichert weiter über `IAtlasSettingsStore`.
