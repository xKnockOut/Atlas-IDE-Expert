/// <summary>Etiketten der Haltepunkte als Vertrag für das Hosting; Zeilen ab 1, nur im Hauptthread.</summary>
/// <remarks>
/// Etiketten der Haltepunkte (#863) als Vertrag für das Hosting (#3093). Die Ablage führt
/// Atlas.IDE.Debugger.Debug.BreakpointTags; das Hosting erreicht sie über TAtlasBreakpointTagsLogic
/// (Atlas.IDE.Debugger.Debug.Hosting.Logic). Zeilen ab 1, nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointTags;

interface

uses
  System.SysUtils;

type
  /// <summary>Geladene Etiketten mit Speicherort.</summary>
  IAtlasBreakpointTagStore = interface
    ['{4C1E8B2A-7D93-4F06-A5E1-2B9C3D7F6A18}']
    /// <summary>Etiketten eines Haltepunkts.</summary>
    function TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
    /// <summary>Alle Etiketten eines Projekts, ohne Doppel, alphabetisch.</summary>
    function AllTags(const AProject: string): TArray<string>;
    /// <summary>Ersetzt die Etiketten; True bei einer Änderung.</summary>
    function SetTags(const AProject, AFileName: string; ALine: Integer; const ATags: TArray<string>): Boolean;
    /// <summary>True, wenn das Etikett neu dazukam.</summary>
    function AddTag(const AProject, AFileName: string; ALine: Integer; const ATag: string): Boolean;
    /// <summary>True, wenn das Etikett am Haltepunkt stand.</summary>
    function RemoveTag(const AProject, AFileName: string; ALine: Integer; const ATag: string): Boolean;
    /// <summary>Haltepunkt gelöscht: Etiketten vergessen. True, wenn welche da waren.</summary>
    function Forget(const AProject, AFileName: string; ALine: Integer): Boolean;
    /// <summary>In den Ordner AFolder schreiben; False, wenn das nicht ging.</summary>
    function Save(const AFolder: string): Boolean;
  end;

  /// <summary>Logik der Etiketten für das Hosting.</summary>
  TAtlasBreakpointTagsLogic = record
    /// <summary>Etiketten aus dem Ordner laden (leer ohne Datei).</summary>
    Load: TFunc<string, IAtlasBreakpointTagStore>;
  end;

implementation

end.
