/// <summary>Vertrag des Features Übersichtsleiste und Minimap: die Quelle eigener Lesezeichen eines Moduls.</summary>
/// <remarks>
/// Vertrag des Features Übersichtsleiste und Minimap (#519, #873): die Quelle eigener Lesezeichen eines Moduls
/// (#1455) als Methodenreferenz. Die Composition des Features fragt dafür die Modul-Registry von Base; das Hosting
/// kennt nur diese Referenz.</remarks>
unit Atlas.IDE.Editor.Overview.Contract;

interface

uses
  Atlas.Plugin.Editor.Contract;

type
  /// <summary>Eigene Lesezeichen eines laufenden Moduls für AFileName; False ohne, dann gelten die der IDE.
  /// </summary>
  TAtlasOverviewModuleBookmarks = reference to function(const AFileName: string;
    out AMarks: TAtlasOverviewMarks): Boolean;

implementation

end.
