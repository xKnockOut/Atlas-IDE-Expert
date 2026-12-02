### Geändert

- Modul Analyse nach Host-Rollen und Features benannt (`Atlas.IDE.Analysis.Shell.*`, `.Adapters.Module`, je Feature `Contract`, `Hosting`, `Providers` und Logik) und aus `layerPackages` gestrichen; Hosting erreicht die Logik nur über Contract-Interfaces, Dienste von Base reicht die Shell hinein. Die Metrik-Werte liegen in `Atlas.Plugin.Metrics.Values`, das Modell des Symbolpfads in `Atlas.Plugin.SymbolPath.Model`, die Formularmaße in `Atlas.Plugin.Style.FormLayout` (#3093).
