### Geändert

- Plugin: Das Modul Atlas.IDE.Debugger ist nach Host-Rollen aufgebaut: Einstiegspunkte und Komposition unter `Source/Shell`, die Modulklasse in `Atlas.IDE.Debugger.Adapters.Module`, das Feature unter `Atlas.IDE.Debugger.Debug.*`. Fenster und IDE-Teile erreichen die Logik nur über Verträge, die die Composition beim Anmelden füllt, und Dienste von Base nur über die Shell; reine Logik aus Base (Methodenanker, Ausgabezeilen, Startprofile, Projektübersicht) liegt in `Atlas.Plugin` (#3093).
