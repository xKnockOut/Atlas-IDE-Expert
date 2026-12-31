/// <summary>Logik der Haltepunktsätze für das Hosting: setzt die Logik aus der Root und nimmt sie beim Abmelden
/// zurück.</summary>
/// <remarks>
/// Logik der Haltepunktsätze für das Hosting (#3093): füllt TAtlasBreakpointSetsLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.BreakpointSets mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.BreakpointSets, Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow) und legt sie in
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointSets;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

/// <summary>Logik aus Root.</summary>
function BreakpointSetsLogic: TAtlasBreakpointSetsLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseBreakpointSetsLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseBreakpointSetsLogic;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow;

/// <summary>Teile aus TAtlasBreakpointSets: Ablage, Anker und Laden.</summary>
procedure AddSets(var ALogic: TAtlasBreakpointSetsLogic);
begin
  ALogic.Folder :=
    function(AValue: string): string
    begin
      Result := TAtlasBreakpointSets.Folder(AValue);
    end;
  ALogic.FileFor :=
    function(const AProjectFolder, AName: string): string
    begin
      Result := TAtlasBreakpointSets.FileFor(AProjectFolder, AName);
    end;
  ALogic.ValidName :=
    function(AValue: string): Boolean
    begin
      Result := TAtlasBreakpointSets.ValidName(AValue);
    end;
  ALogic.ToJson :=
    function(const ASet: TAtlasBreakpointSet; const AProjectFolder: string): string
    begin
      Result := TAtlasBreakpointSets.ToJson(ASet, AProjectFolder);
    end;
  ALogic.Parse :=
    function(const AJson, AProjectFolder, ADefaultName: string; out ASet: TAtlasBreakpointSet): Boolean
    begin
      Result := TAtlasBreakpointSets.Parse(AJson, AProjectFolder, ADefaultName, ASet);
    end;
  ALogic.Capture :=
    function(const AFileName, AText: string; ALine: Integer;
      const AProps: TAtlasBreakpointProps): TAtlasBreakpointSetEntry
    begin
      Result := TAtlasBreakpointSets.Capture(AFileName, AText, ALine, AProps);
    end;
  ALogic.ForBranch :=
    function(const ASets: TAtlasBreakpointSetList; const AName: string): Integer
    begin
      Result := TAtlasBreakpointSets.ForBranch(ASets, AName);
    end;
  ALogic.Resolve :=
    function(const AEntries: TAtlasBreakpointSetEntries;
      const AText: TAtlasBreakpointTextFunc): TAtlasResolvedBreakpoints
    begin
      Result := TAtlasBreakpointSets.Resolve(AEntries, AText);
    end;
  ALogic.Plan :=
    function(const ACurrent: TAtlasBreakpointPlaces; const ATarget, AOthers: TAtlasResolvedBreakpoints;
      AExclusive: Boolean): TAtlasBreakpointSetActions
    begin
      Result := TAtlasBreakpointSets.Plan(ACurrent, ATarget, AOthers, AExclusive);
    end;
end;

/// <summary>Teile aus TAtlasBreakpointSetFlow: Namen, Zweige und Orte.</summary>
procedure AddFlow(var ALogic: TAtlasBreakpointSetsLogic);
begin
  ALogic.IndexOfName :=
    function(const ASets: TAtlasBreakpointSetList; const AName: string): Integer
    begin
      Result := TAtlasBreakpointSetFlow.IndexOfName(ASets, AName);
    end;
  ALogic.KeepBranch :=
    function(const ASets: TAtlasBreakpointSetList; const AName, ABranch, ACurrentBranch: string): string
    begin
      Result := TAtlasBreakpointSetFlow.KeepBranch(ASets, AName, ABranch, ACurrentBranch);
    end;
  ALogic.OthersOf :=
    function(const ASets: TAtlasBreakpointSetList; AIndex: Integer; AExclusive: Boolean): TAtlasBreakpointSetEntries
    begin
      Result := TAtlasBreakpointSetFlow.OthersOf(ASets, AIndex, AExclusive);
    end;
  ALogic.FillPlaces :=
    procedure(APlaces: TStrings; const ASets: TAtlasBreakpointSetList; const AText: TAtlasBreakpointTextFunc)
    begin
      TAtlasBreakpointSetFlow.FillPlaces(APlaces, ASets, AText);
    end;
  ALogic.NamesAt :=
    function(APlaces: TStrings; const AFileName: string; ALine: Integer): TArray<string>
    begin
      Result := TAtlasBreakpointSetFlow.NamesAt(APlaces, AFileName, ALine);
    end;
  ALogic.PlacesStale :=
    function(AHave: Boolean; ANowMs, AReadAtMs: UInt64; AMaxAgeMs: Integer): Boolean
    begin
      Result := TAtlasBreakpointSetFlow.PlacesStale(AHave, ANowMs, AReadAtMs, AMaxAgeMs);
    end;
end;

function BreakpointSetsLogic: TAtlasBreakpointSetsLogic;
begin
  Result := Default(TAtlasBreakpointSetsLogic);
  AddSets(Result);
  AddFlow(Result);
end;

procedure UseBreakpointSetsLogic;
begin
  TAtlasDebugBreakpointSetsSlot.Use(BreakpointSetsLogic);
end;

procedure ReleaseBreakpointSetsLogic;
begin
  TAtlasDebugBreakpointSetsSlot.Release;
end;

end.
