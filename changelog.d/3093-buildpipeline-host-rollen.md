### Geändert

- Modul Build-Pipeline nach Host-Rollen und Features benannt (`Atlas.IDE.BuildPipeline.Shell.*`, `.Adapters.Module`, Feature `.Pipeline.*` mit Contract, Root und Hosting) und aus `layerPackages` gestrichen; Dienste von Base reicht die Shell hinein. Texte aufgeteilt in `Pipeline.Hosting.Texts` (Ansicht) und `Shell.Texts` (Optionsseite, Befehlsnamen). Versionsnummer eines Projekts und Compilermeldungen liegen jetzt in Platform (`Atlas.Plugin.Projects.Version`, `Atlas.Plugin.Build.Messages`) (#3093).
