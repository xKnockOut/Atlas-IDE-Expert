/// <summary>Gruppen des Erzeugen-Menüs und die Art einer neuen Datei.</summary>
/// <remarks>
/// Gruppen des Erzeugen-Menüs (#719); ihre Namen und Listen, wie sie in den Einstellungen stehen, liest
/// Atlas.Plugin.Generate.Lists. Dazu die Art einer neuen Datei (TAtlasNewFileKind), die die Willkommensseite in
/// ihrer Quelle für „Neu mit Atlas“ trägt.
/// </remarks>
unit Atlas.Plugin.Generate.Contract;

interface

type
  {$SCOPEDENUMS ON}
  /// <summary>Recent ist keine eigene Herkunft, nur die Gruppe „Zuletzt gewählt“ oben.</summary>
  TAtlasGenerateGroup = (Recent, Generate, Surround, Templates);
  /// <summary>Knöpfe „Neu mit Atlas“ (Willkommensseite, TAtlasFileTemplates) in ihrer Reihenfolge.</summary>
  TAtlasNewFileKind = (UnitFile, FormFile, TestFile);
  {$SCOPEDENUMS OFF}

implementation

end.
