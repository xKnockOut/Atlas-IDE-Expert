/// <summary>Adapter zwischen Mcp und dem Host: find_breaking_change sucht mit Git, Index und der Probe des Hosts.
/// </summary>
/// <remarks>
/// Host-Adapter zwischen Mcp und dem Host: find_breaking_change (#4003) sucht über IMcpBreakingChanges, der Host führt
/// die Suche aus (TBreakingChanges). Bau, Testlauf und Abbruch kommen mit der Anfrage und werden hier übersetzt;
/// Vorauswahl und Kopplung lesen aus dem Index des Arbeitsbereichs. Erzeugt nur in Shell.* und in Tests; kennt nur die
/// Mcp-Contracts und den Host.</remarks>
unit Adapters.Mcp.BreakingChange;

interface

uses
  Atlas.Common.Semantics.Impact,
  Mcp.Contract.BreakingChange,
  Mcp.Contract.Workspace,
  Core.BreakingChange,
  Core.GitCall;

type
  /// <summary>IMcpBreakingChanges über TBreakingChanges.</summary>
  TMcpBreakingChangeAdapter = class(TInterfacedObject, IMcpBreakingChanges)
  private
    /// <summary>Zugänge für jede Anfrage; Probe und Abbruch bringt sie selbst mit.</summary>
    FHost: TBreakingChangeHost;
  public
    /// <summary>Adapter um die Zugänge AHost.</summary>
    constructor Create(const AHost: TBreakingChangeHost);
    /// <summary>Neuer Adapter als Interface (ohne Leck bei direkter Übergabe).</summary>
    class function New(const AHost: TBreakingChangeHost): IMcpBreakingChanges; static;
    /// <summary>Host mit AGit und einem neuen Ordner im temporären Verzeichnis je Lauf, ohne Vorauswahl; die Probe
    /// bringt erst die Anfrage mit.</summary>
    class function GitHost(const AGit: TGitCall): TBreakingChangeHost; static;
    /// <summary>Wie GitHost, dazu Vorauswahl und Kopplung über den vollständigen Index von AWorkspace mit den
    /// Optionen der Auswirkungsanalyse AImpactOptions; ohne Vorauswahl, wenn tests.affected aus ist.</summary>
    class function WorkspaceHost(const AGit: TGitCall; const AWorkspace: IMcpWorkspace;
      const AImpactOptions: TImpactOptionsProvider): TBreakingChangeHost; static;
    /// <inheritdoc/>
    function Run(const AQuery: TMcpBreakingChangeQuery; out AFailed: Boolean): string;
  end;

implementation

uses
  Adapters.Mcp.Workspace,
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Mcp.Contract.TestStates,
  Core.AffectedTests,
  Core.BreakingChange.Blocks,
  Core.BreakingChange.Reach,
  Core.BreakingChange.Search,
  Core.TemporaryWorktree,
  Adapters.Mcp.AffectedTests,
  Atlas.Common.Testing.Settings;

const
  /// <summary>Anfang des Ordnernamens einer Arbeitskopie im temporären Verzeichnis.</summary>
  cWorktreePrefix = 'atlas-breaking-change-';

constructor TMcpBreakingChangeAdapter.Create(const AHost: TBreakingChangeHost);
begin
  inherited Create;
  FHost := AHost;
end;

class function TMcpBreakingChangeAdapter.New(const AHost: TBreakingChangeHost): IMcpBreakingChanges;
begin
  Result := TMcpBreakingChangeAdapter.Create(AHost);
end;

class function TMcpBreakingChangeAdapter.GitHost(const AGit: TGitCall): TBreakingChangeHost;
begin
  Result := Default(TBreakingChangeHost);
  Result.Git := AGit;
  Result.Worktree :=
    function: string
    begin
      Result := TTemporaryWorktree.NewFolder(cWorktreePrefix);
    end;
end;

/// <summary>Namen, die die Unit AUnitName laut Index im interface-Teil deklariert, samt Methoden und Feldern; nil für
/// eine unbekannte Unit.</summary>
function ExportedNames(const AIndex: ISymbolIndex; const AUnitName: string): TArray<string>;
var
  mUnit: TUnitIndex;
  mSymbol: TIndexSymbol;
begin
  Result := nil;
  if not AIndex.FindUnit(AUnitName, mUnit) then
  begin
    Exit;
  end;
  for mSymbol in mUnit.Symbols do
  begin
    if mSymbol.InInterface then
    begin
      Result := Result + [mSymbol.Name];
    end;
  end;
end;

/// <summary>Pfade aus AFiles, die ATests laut Aufrufgraph im Index von AWorkspace erreichen können.</summary>
function ReachableFiles(const AWorkspace: IMcpWorkspace; const AImpactOptions: TImpactOptionsProvider;
  const ARoot: string; const AFiles: TArray<TBreakingChangeFile>; const ABlocks: TArray<TBreakingChangeBlock>;
  const ATests: TArray<string>; const ACancelled: TFunc<Boolean>): TArray<string>;
var
  mSources: TBreakingChangeReachSources;
  mResolver: TNameResolver;
begin
  Result := nil;
  if not TTestsSettings.From(AWorkspace.Settings).Affected then
  begin
    Exit;
  end;
  mResolver := TNameResolver.Create(AWorkspace.Index, AWorkspace.UnitLoader());
  try
    mResolver.Namespaces := AWorkspace.Namespaces;
    mSources.Current := TCoreAffectedSources.New(mResolver, AWorkspace.Index,
      TCoreAffectedTests.FileReader(AWorkspace.Encodings),
      TMcpWorkspaceAdapter.SourceOf(AWorkspace));
    mSources.Cancelled := ACancelled;
    mSources.Request := TMcpAffectedTestsAdapter.RequestOf(AWorkspace, AImpactOptions, mSources.Current.ReadText);
    Result := TBreakingChangeReach.Find(mSources, ARoot, AFiles, ABlocks, ATests);
  finally
    mResolver.Free;
  end;
end;

class function TMcpBreakingChangeAdapter.WorkspaceHost(const AGit: TGitCall; const AWorkspace: IMcpWorkspace;
  const AImpactOptions: TImpactOptionsProvider): TBreakingChangeHost;
begin
  Result := GitHost(AGit);
  Result.WaitIndex :=
    function(ATimeoutMs: Cardinal): Boolean
    begin
      Result := AWorkspace.WaitForIndex(ATimeoutMs);
    end;
  Result.Exported :=
    function(const AUnitName: string): TArray<string>
    begin
      Result := ExportedNames(AWorkspace.Index, AUnitName);
    end;
  Result.Reachable :=
    function(const ARoot: string; const AFiles: TArray<TBreakingChangeFile>;
      const ABlocks: TArray<TBreakingChangeBlock>; const ATests: TArray<string>;
      const ACancelled: TFunc<Boolean>): TArray<string>
    begin
      Result := ReachableFiles(AWorkspace, AImpactOptions, ARoot, AFiles, ABlocks, ATests, ACancelled);
    end;
end;

/// <summary>Probe der Anfrage als Probe des Hosts; nil bleibt nil.</summary>
function ProbeOf(const AProbe: TMcpTestStateProbe): TBreakingChangeTestRun;
const
  /// <summary>Ergebnis der Probe als Ergebnis des Hosts.</summary>
  cOutcomes: array[TMcpTestOutcome] of TBreakingChangeOutcome = (TBreakingChangeOutcome.Green,
    TBreakingChangeOutcome.Red, TBreakingChangeOutcome.Unresolved);
var
  mProbe: TMcpTestStateProbe;
begin
  Result := nil;
  if not Assigned(AProbe) then
  begin
    Exit;
  end;
  mProbe := AProbe;
  Result :=
    function(const AState: TBreakingChangeState; out ADetail: string): TBreakingChangeOutcome
    var
      mState: TMcpTestState;
    begin
      mState.Folder := AState.Folder;
      mState.Origin := AState.Root;
      mState.Tests := AState.Tests;
      Result := cOutcomes[mProbe(mState, ADetail)];
    end;
end;

function TMcpBreakingChangeAdapter.Run(const AQuery: TMcpBreakingChangeQuery; out AFailed: Boolean): string;
var
  mRequest: TBreakingChangeRequest;
  mHost: TBreakingChangeHost;
  mReport: TBreakingChangeReport;
begin
  mRequest := Default(TBreakingChangeRequest);
  mRequest.Folder := AQuery.Root;
  mRequest.Tests := AQuery.Tests;
  mRequest.Base := AQuery.Base;
  mRequest.MaxRuns := AQuery.MaxRuns;
  mRequest.DryRun := AQuery.DryRun;
  mRequest.StepSeconds := AQuery.StepSeconds;
  mHost := FHost;
  mHost.Probe := ProbeOf(AQuery.Probe);
  mHost.Cancelled := AQuery.Cancelled;
  mHost.Progress := AQuery.Progress;
  mReport := TBreakingChanges.Run(mRequest, mHost);
  AFailed := mReport.Status = TBreakingChangeStatus.Failed;
  if AQuery.Json and not AFailed then
  begin
    Result := TBreakingChanges.Json(mReport);
  end
  else
  begin
    Result := TBreakingChanges.Text(mReport);
  end;
end;

end.
