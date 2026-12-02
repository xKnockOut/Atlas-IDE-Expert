### Geändert

- Base: Probleme und Atlas-Statusleiste nach Rollen benannt (#3093). Die Logik ohne Base-Bezug liegt in Platform (`Atlas.Plugin.Problems.*`, `Atlas.Plugin.StatusBar.*`, Steuerelemente `Atlas.Vcl.Problems.KindIcon`/`ScopeBox`), Controller, Fenster „Atlas-Prüfung“ und Statusleiste als Mechanik in der Host-Rolle `Atlas.IDE.Base.Core.Problems.*`/`Core.StatusBar.*`, die Adapter für Server und Editor in `Atlas.IDE.Base.Adapters.ProblemsServer`/`ProblemsEditors`. Einstellungen über `TAtlasSettings`, F1 im Fenster meldet die Shell an.
