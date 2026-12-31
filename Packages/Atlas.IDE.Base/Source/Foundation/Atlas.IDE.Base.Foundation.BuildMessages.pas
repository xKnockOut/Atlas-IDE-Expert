/// <summary>Vertrag zwischen Modulen: Compilermeldungen des letzten Builds je Projekt.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#530, #1455, Modulregel 6): Base merkt sich nach jedem Build des Benutzers mit lesbaren
/// Meldungen, was der Compiler gemeldet hat, auch ohne das Modul Build-Pipeline, und stellt es über die Registry
/// bereit. Der Befehl „Aktuelle Compilermeldungen in die Basislinie“ (Modul Prüfregeln) fragt es dort. Nur ein
/// Interface, kein Code; alle Aufrufe im Hauptthread der IDE.</remarks>
unit Atlas.IDE.Base.Foundation.BuildMessages;

interface

uses
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Stellt Base bereit: Compilermeldungen des letzten Builds je Projekt.</summary>
  IAtlasLastBuildMessages = interface
    ['{7C1E5A94-3D82-4B6F-A0C7-52E8D9F41B36}']
    /// <summary>Warnungen und Hinweise des letzten Builds von AProject, die in die Basislinie können; leer ohne
    /// Build in dieser Sitzung.</summary>
    function Baselinable(const AProject: string): TArray<TAtlasCompilerMessage>;
  end;

implementation

end.
