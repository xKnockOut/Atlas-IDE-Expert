/// <summary>Etiketten der Haltepunkte als Vertrag für das Hosting; Zeilen ab 1, nur im Hauptthread (#863,
/// #3093).</summary>
/// <remarks>
/// Die Ablage führt Atlas.IDE.Debugger.Debug.Internals.BreakpointTags; das Hosting erreicht sie über
/// IAtlasBreakpointTagsLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic). Zeilen ab 1, nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.BreakpointTags;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointList;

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
    /// <summary>Haltepunkt gewandert: Etiketten ziehen mit und kommen zu denen dazu, die an AToLine schon stehen. True,
    /// wenn welche da waren.</summary>
    function Move(const AProject, AFileName: string; AFromLine, AToLine: Integer): Boolean;
    /// <summary>In den Ordner AFolder schreiben; False, wenn das nicht ging.</summary>
    function Save(const AFolder: string): Boolean;
  end;

  /// <summary>Logik der Etiketten für das Hosting.</summary>
  IAtlasBreakpointTagsLogic = interface
    ['{B49B5CB9-3A87-4F76-A7DA-9C14BAD2D835}']
    /// <summary>Etiketten aus dem Ordner laden (leer ohne Datei).</summary>
    function Load(AValue: string): IAtlasBreakpointTagStore;
    /// <summary>Filter, Gruppen und Zähler des Haltepunktfensters.</summary>
    function List: IAtlasBreakpointListLogic;
  end;

implementation

end.
