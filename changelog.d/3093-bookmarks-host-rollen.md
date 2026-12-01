### Geändert

- Modul Lesezeichen nach Host-Rollen und Features benannt (`Atlas.IDE.Bookmarks.Shell.*`, `.Adapters.Module`, `.Marks.*`, `.Todos.*`) und aus `layerPackages` gestrichen. Fenster, Dialoge, Rinne und Spalte der schnellen Lesezeichen erreichen die Logik nur über den Vertrag `Atlas.IDE.Bookmarks.Marks.Contract`; die Dienste von Base reicht die Shell hinein. Texte je Feature und Rolle (`Marks.Texts`, `Marks.Hosting.Texts`, `Todos.Hosting.Texts`, `Shell.Texts`). Methodenanker und TODO-Liste liegen in Platform (`Atlas.Plugin.Editor.MethodAnchor`, `Atlas.Plugin.Projects.Todos`) (#3093).
