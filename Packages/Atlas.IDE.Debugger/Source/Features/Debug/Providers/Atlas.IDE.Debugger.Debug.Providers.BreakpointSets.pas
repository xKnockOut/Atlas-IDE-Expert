/// <summary>Logik der Haltepunktsätze für das Hosting, umgesetzt mit den Internals des Features (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.BreakpointSets;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets,
  System.Classes;

type
  /// <summary>Setzt IAtlasBreakpointSetsLogic um.</summary>
  TAtlasBreakpointSetsLogic = class(TInterfacedObject, IAtlasBreakpointSetsLogic)
  public
    /// <inheritdoc/>
    function Folder(AValue: string): string;
    /// <inheritdoc/>
    function FileFor(const AProjectFolder, AName: string): string;
    /// <inheritdoc/>
    function ValidName(AValue: string): Boolean;
    /// <inheritdoc/>
    function ToJson(const ASet: TAtlasBreakpointSet; const AProjectFolder: string): string;
    /// <inheritdoc/>
    function Parse(const AJson, AProjectFolder, ADefaultName: string; out ASet: TAtlasBreakpointSet): Boolean;
    /// <inheritdoc/>
    function Capture(const AFileName, AText: string; ALine: Integer;
      const AProps: TAtlasBreakpointProps): TAtlasBreakpointSetEntry;
    /// <inheritdoc/>
    function ForBranch(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
    /// <inheritdoc/>
    function Resolve(const AEntries: TAtlasBreakpointSetEntries;
      const AText: TAtlasBreakpointTextFunc): TAtlasResolvedBreakpoints;
    /// <inheritdoc/>
    function Plan(const ACurrent: TAtlasBreakpointPlaces; const ATarget, AOthers: TAtlasResolvedBreakpoints;
      AExclusive: Boolean): TAtlasBreakpointSetActions;
    /// <inheritdoc/>
    function IndexOfName(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
    /// <inheritdoc/>
    function KeepBranch(const ASets: TAtlasBreakpointSetList; const AName, ABranch, ACurrentBranch: string): string;
    /// <inheritdoc/>
    function OthersOf(const ASets: TAtlasBreakpointSetList; AIndex: Integer;
      AExclusive: Boolean): TAtlasBreakpointSetEntries;
    /// <inheritdoc/>
    procedure FillPlaces(APlaces: TStrings; const ASets: TAtlasBreakpointSetList;
      const AText: TAtlasBreakpointTextFunc);
    /// <inheritdoc/>
    function NamesAt(APlaces: TStrings; const AFileName: string; ALine: Integer): TArray<string>;
    /// <inheritdoc/>
    function PlacesStale(AHave: Boolean; ANowMs, AReadAtMs: UInt64; AMaxAgeMs: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSetFlow;

{ TAtlasBreakpointSetsLogic }

function TAtlasBreakpointSetsLogic.Folder(AValue: string): string;
begin
  Result := TAtlasBreakpointSets.Folder(AValue);
end;

function TAtlasBreakpointSetsLogic.FileFor(const AProjectFolder, AName: string): string;
begin
  Result := TAtlasBreakpointSets.FileFor(AProjectFolder, AName);
end;

function TAtlasBreakpointSetsLogic.ValidName(AValue: string): Boolean;
begin
  Result := TAtlasBreakpointSets.ValidName(AValue);
end;

function TAtlasBreakpointSetsLogic.ToJson(const ASet: TAtlasBreakpointSet; const AProjectFolder: string): string;
begin
  Result := TAtlasBreakpointSets.ToJson(ASet, AProjectFolder);
end;

function TAtlasBreakpointSetsLogic.Parse(const AJson, AProjectFolder, ADefaultName: string;
  out ASet: TAtlasBreakpointSet): Boolean;
begin
  Result := TAtlasBreakpointSets.Parse(AJson, AProjectFolder, ADefaultName, ASet);
end;

function TAtlasBreakpointSetsLogic.Capture(const AFileName, AText: string; ALine: Integer;
  const AProps: TAtlasBreakpointProps): TAtlasBreakpointSetEntry;
begin
  Result := TAtlasBreakpointSets.Capture(AFileName, AText, ALine, AProps);
end;

function TAtlasBreakpointSetsLogic.ForBranch(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
begin
  Result := TAtlasBreakpointSets.ForBranch(ASets, AName);
end;

function TAtlasBreakpointSetsLogic.Resolve(const AEntries: TAtlasBreakpointSetEntries;
  const AText: TAtlasBreakpointTextFunc): TAtlasResolvedBreakpoints;
begin
  Result := TAtlasBreakpointSets.Resolve(AEntries, AText);
end;

function TAtlasBreakpointSetsLogic.Plan(const ACurrent: TAtlasBreakpointPlaces;
  const ATarget, AOthers: TAtlasResolvedBreakpoints; AExclusive: Boolean): TAtlasBreakpointSetActions;
begin
  Result := TAtlasBreakpointSets.Plan(ACurrent, ATarget, AOthers, AExclusive);
end;

function TAtlasBreakpointSetsLogic.IndexOfName(const ASets: TAtlasBreakpointSetList; const AName: string): Integer;
begin
  Result := TAtlasBreakpointSetFlow.IndexOfName(ASets, AName);
end;

function TAtlasBreakpointSetsLogic.KeepBranch(const ASets: TAtlasBreakpointSetList;
  const AName, ABranch, ACurrentBranch: string): string;
begin
  Result := TAtlasBreakpointSetFlow.KeepBranch(ASets, AName, ABranch, ACurrentBranch);
end;

function TAtlasBreakpointSetsLogic.OthersOf(const ASets: TAtlasBreakpointSetList; AIndex: Integer;
  AExclusive: Boolean): TAtlasBreakpointSetEntries;
begin
  Result := TAtlasBreakpointSetFlow.OthersOf(ASets, AIndex, AExclusive);
end;

procedure TAtlasBreakpointSetsLogic.FillPlaces(APlaces: TStrings; const ASets: TAtlasBreakpointSetList;
  const AText: TAtlasBreakpointTextFunc);
begin
  TAtlasBreakpointSetFlow.FillPlaces(APlaces, ASets, AText);
end;

function TAtlasBreakpointSetsLogic.NamesAt(APlaces: TStrings; const AFileName: string; ALine: Integer): TArray<string>;
begin
  Result := TAtlasBreakpointSetFlow.NamesAt(APlaces, AFileName, ALine);
end;

function TAtlasBreakpointSetsLogic.PlacesStale(AHave: Boolean; ANowMs, AReadAtMs: UInt64; AMaxAgeMs: Integer): Boolean;
begin
  Result := TAtlasBreakpointSetFlow.PlacesStale(AHave, ANowMs, AReadAtMs, AMaxAgeMs);
end;

end.
