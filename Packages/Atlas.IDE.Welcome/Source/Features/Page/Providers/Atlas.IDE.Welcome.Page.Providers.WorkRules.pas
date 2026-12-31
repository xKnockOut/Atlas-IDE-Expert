/// <summary>Umsetzung der Verträge für „Weiterarbeiten“, Arbeitsstände je Issue und gemerkte Stellen.</summary>
/// <remarks>
/// Reicht die Aufrufe des Vertrags (Atlas.IDE.Welcome.Page.Contract.Work) an die Logik des Features weiter. Ohne
/// eigenen Zustand außer den Favoriten von TAtlasSavedList; die Aufrufe dürfen aus
/// jedem Thread kommen, soweit der Vertrag nichts anderes sagt.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.WorkRules;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Completion.Favorites,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Work;

type
  /// <summary>Umsetzung von IAtlasContinueStepRules.</summary>
  TAtlasContinueStepRules = class(TInterfacedObject, IAtlasContinueStepRules)
  public
    /// <inheritdoc/>
    function Build(const AOpen: TArray<TAtlasWorkTab>; const AActive: string; const AChanges: TArray<TAtlasWorkTab>;
      const AOld: TAtlasWorkState; ANowUtc: TDateTime): TAtlasWorkState;
    /// <inheritdoc/>
    function MethodAt(const AText: string; ALine: Integer): string;
    /// <inheritdoc/>
    function Plan(const AProject: string; const AState: TAtlasWorkState;
      const AExists: TAtlasContinueFileExists): TAtlasContinuePlan;
    /// <inheritdoc/>
    function ProbeHead(const AVcs: IAtlasVersionControl; var AState: TAtlasWorkState): Boolean;
    /// <inheritdoc/>
    function ProbeIncoming(const AVcs, AFetchVcs: IAtlasVersionControl; const AProbe: TAtlasContinueProbe;
      out AResult: TAtlasContinueIncoming): Boolean;
    /// <inheritdoc/>
    function ActiveInPlan(AActive, AOpenCount: Integer): Boolean;
    /// <inheritdoc/>
    function MissingNames(const AMissing: TArray<string>): string;
    /// <inheritdoc/>
    function OwnFirst(const AOwn, AFiles: TArray<string>): TArray<string>;
  end;

  /// <summary>Umsetzung von IAtlasIssueWorkRules.</summary>
  TAtlasIssueWorkRules = class(TInterfacedObject, IAtlasIssueWorkRules)
  public
    /// <inheritdoc/>
    function Read(const ASummary: TAtlasProjectSummary; out AEntries: TAtlasIssueWorkEntries): Boolean;
    /// <inheritdoc/>
    procedure Write(var ASummary: TAtlasProjectSummary; const AEntries: TAtlasIssueWorkEntries);
    /// <inheritdoc/>
    function Store(const AEntries: TAtlasIssueWorkEntries; const AEntry: TAtlasIssueWorkEntry;
      ACount: Integer): TAtlasIssueWorkEntries;
    /// <inheritdoc/>
    function Without(const AEntries: TAtlasIssueWorkEntries; const AKeys: TArray<string>): TAtlasIssueWorkEntries;
    /// <inheritdoc/>
    function Find(const AEntries: TAtlasIssueWorkEntries; const AKey: string;
      out AEntry: TAtlasIssueWorkEntry): Boolean;
    /// <inheritdoc/>
    function Keys(const AEntries: TAtlasIssueWorkEntries): TArray<string>;
    /// <inheritdoc/>
    function ResolvedKeys(const AKeys: TArray<string>; const AStates: TArray<TAtlasIssueStateKind>): TArray<string>;
    /// <inheritdoc/>
    function Rows(const AProjects: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
      const AStatus: TAtlasIssueStatusLookup; ACount: Integer): TAtlasIssueWorkRows;
    /// <inheritdoc/>
    function BranchStep(const AStored, ACurrent: string; AExists: Boolean): TAtlasIssueBranchStep;
    /// <inheritdoc/>
    function ChangesSince(const ATabs: TArray<TAtlasWorkTab>; ASince: TDateTime): TArray<TAtlasWorkTab>;
    /// <inheritdoc/>
    function MatchStates(const AKeys, AFoundKeys: TArray<string>;
      const AFoundStates: TArray<TAtlasIssueStateKind>): TArray<TAtlasIssueStateKind>;
    /// <inheritdoc/>
    function KeepNames(const AEntry, AOld: TAtlasIssueWorkEntry): TAtlasIssueWorkEntry;
  end;

  /// <summary>Umsetzung von IAtlasSavedRules.</summary>
  TAtlasSavedRules = class(TInterfacedObject, IAtlasSavedRules)
  public
    /// <inheritdoc/>
    function DeclarationLine(const AText, ATypeName, AMember: string): Integer;
    /// <inheritdoc/>
    function GroupProjects(const AGroupFile, AText: string): TArray<string>;
  end;

  /// <summary>Liefert die Favoriten.</summary>
  TAtlasFavoritesLoad = TFunc<TArray<TAtlasFavorite>>;

  /// <summary>Umsetzung von IAtlasSavedList.</summary>
  TAtlasSavedList = class(TInterfacedObject, IAtlasSavedList)
  private
    FFavorites: TAtlasFavoritesLoad;
  public
    /// <summary>AFavorites liefert die Favoriten bei jedem Aufruf von Collect.</summary>
    constructor Create(const AFavorites: TAtlasFavoritesLoad);
    /// <inheritdoc/>
    function Collect(const APlaces: TAtlasSavedPlaces): TAtlasSavedItems;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Internals.Continue,
  Atlas.IDE.Welcome.Page.Internals.ContinueIssues,
  Atlas.IDE.Welcome.Page.Internals.Saved;

{ TAtlasContinueStepRules }

function TAtlasContinueStepRules.Build(const AOpen: TArray<TAtlasWorkTab>; const AActive: string;
  const AChanges: TArray<TAtlasWorkTab>; const AOld: TAtlasWorkState; ANowUtc: TDateTime): TAtlasWorkState;
begin
  Result := TAtlasWelcomeContinue.Build(AOpen, AActive, AChanges, AOld, ANowUtc);
end;

function TAtlasContinueStepRules.MethodAt(const AText: string; ALine: Integer): string;
begin
  Result := TAtlasWelcomeContinue.MethodAt(AText, ALine);
end;

function TAtlasContinueStepRules.Plan(const AProject: string; const AState: TAtlasWorkState;
  const AExists: TAtlasContinueFileExists): TAtlasContinuePlan;
begin
  Result := TAtlasWelcomeContinue.Plan(AProject, AState, AExists);
end;

function TAtlasContinueStepRules.ProbeHead(const AVcs: IAtlasVersionControl; var AState: TAtlasWorkState): Boolean;
begin
  Result := TAtlasWelcomeContinue.ProbeHead(AVcs, AState);
end;

function TAtlasContinueStepRules.ProbeIncoming(const AVcs, AFetchVcs: IAtlasVersionControl;
  const AProbe: TAtlasContinueProbe; out AResult: TAtlasContinueIncoming): Boolean;
begin
  Result := TAtlasWelcomeContinue.ProbeIncoming(AVcs, AFetchVcs, AProbe, AResult);
end;

function TAtlasContinueStepRules.ActiveInPlan(AActive, AOpenCount: Integer): Boolean;
begin
  Result := TAtlasContinueSession.ActiveInPlan(AActive, AOpenCount);
end;

function TAtlasContinueStepRules.MissingNames(const AMissing: TArray<string>): string;
begin
  Result := TAtlasContinueSession.MissingNames(AMissing);
end;

function TAtlasContinueStepRules.OwnFirst(const AOwn, AFiles: TArray<string>): TArray<string>;
begin
  Result := TAtlasContinueSession.OwnFirst(AOwn, AFiles);
end;

{ TAtlasIssueWorkRules }

function TAtlasIssueWorkRules.Read(const ASummary: TAtlasProjectSummary; out AEntries: TAtlasIssueWorkEntries): Boolean;
begin
  Result := TAtlasWelcomeContinueIssues.Read(ASummary, AEntries);
end;

procedure TAtlasIssueWorkRules.Write(var ASummary: TAtlasProjectSummary; const AEntries: TAtlasIssueWorkEntries);
begin
  TAtlasWelcomeContinueIssues.Write(ASummary, AEntries);
end;

function TAtlasIssueWorkRules.Store(const AEntries: TAtlasIssueWorkEntries; const AEntry: TAtlasIssueWorkEntry;
  ACount: Integer): TAtlasIssueWorkEntries;
begin
  Result := TAtlasWelcomeContinueIssues.Store(AEntries, AEntry, ACount);
end;

function TAtlasIssueWorkRules.Without(const AEntries: TAtlasIssueWorkEntries;
  const AKeys: TArray<string>): TAtlasIssueWorkEntries;
begin
  Result := TAtlasWelcomeContinueIssues.Without(AEntries, AKeys);
end;

function TAtlasIssueWorkRules.Find(const AEntries: TAtlasIssueWorkEntries; const AKey: string;
  out AEntry: TAtlasIssueWorkEntry): Boolean;
begin
  Result := TAtlasWelcomeContinueIssues.Find(AEntries, AKey, AEntry);
end;

function TAtlasIssueWorkRules.Keys(const AEntries: TAtlasIssueWorkEntries): TArray<string>;
begin
  Result := TAtlasWelcomeContinueIssues.Keys(AEntries);
end;

function TAtlasIssueWorkRules.ResolvedKeys(const AKeys: TArray<string>;
  const AStates: TArray<TAtlasIssueStateKind>): TArray<string>;
begin
  Result := TAtlasWelcomeContinueIssues.ResolvedKeys(AKeys, AStates);
end;

function TAtlasIssueWorkRules.Rows(const AProjects: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
  const AStatus: TAtlasIssueStatusLookup; ACount: Integer): TAtlasIssueWorkRows;
begin
  Result := TAtlasWelcomeContinueIssues.Rows(AProjects, ALoad, AStatus, ACount);
end;

function TAtlasIssueWorkRules.BranchStep(const AStored, ACurrent: string; AExists: Boolean): TAtlasIssueBranchStep;
begin
  Result := TAtlasWelcomeContinueIssues.BranchStep(AStored, ACurrent, AExists);
end;

function TAtlasIssueWorkRules.ChangesSince(const ATabs: TArray<TAtlasWorkTab>;
  ASince: TDateTime): TArray<TAtlasWorkTab>;
begin
  Result := TAtlasWelcomeContinueIssues.ChangesSince(ATabs, ASince);
end;

function TAtlasIssueWorkRules.MatchStates(const AKeys, AFoundKeys: TArray<string>;
  const AFoundStates: TArray<TAtlasIssueStateKind>): TArray<TAtlasIssueStateKind>;
begin
  Result := TAtlasWelcomeContinueIssues.MatchStates(AKeys, AFoundKeys, AFoundStates);
end;

function TAtlasIssueWorkRules.KeepNames(const AEntry, AOld: TAtlasIssueWorkEntry): TAtlasIssueWorkEntry;
begin
  Result := TAtlasWelcomeContinueIssues.KeepNames(AEntry, AOld);
end;

{ TAtlasSavedRules }

function TAtlasSavedRules.DeclarationLine(const AText, ATypeName, AMember: string): Integer;
begin
  Result := TAtlasWelcomeSaved.DeclarationLine(AText, ATypeName, AMember);
end;

function TAtlasSavedRules.GroupProjects(const AGroupFile, AText: string): TArray<string>;
begin
  Result := TAtlasWelcomeSaved.GroupProjects(AGroupFile, AText);
end;

{ TAtlasSavedList }

constructor TAtlasSavedList.Create(const AFavorites: TAtlasFavoritesLoad);
begin
  inherited Create;
  FFavorites := AFavorites;
end;

function TAtlasSavedList.Collect(const APlaces: TAtlasSavedPlaces): TAtlasSavedItems;
begin
  Result := TAtlasWelcomeSaved.Collect(APlaces, FFavorites());
end;

end.
