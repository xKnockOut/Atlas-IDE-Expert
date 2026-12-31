/// <summary>TAtlasLocalHistoryPlanProvider: stellt die Rechnung hinter dem Fenster „Atlas-Lokaler Verlauf“ als
/// IAtlasLocalHistoryPlan bereit (#4005).</summary>
/// <remarks>Reines Weiterreichen an TAtlasLocalHistoryPlan und TAtlasLocalHistoryRestorePlan. Die Schnittstelle
/// dokumentiert die Einzelheiten.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Providers.Plan;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
  /// <summary>IAtlasLocalHistoryPlan über die beiden Rechnungen des Features.</summary>
  TAtlasLocalHistoryPlanProvider = class(TInterfacedObject, IAtlasLocalHistoryPlan)
  private
    /// <inheritdoc/>
    function Entries(const AIndex: TAtlasLocalHistoryIndex; const AQuery: TAtlasLocalHistoryQuery;
      const ARoot: string; const ACaption: TAtlasLocalHistoryCaption): TArray<TAtlasLocalHistoryEntry>;
    /// <inheritdoc/>
    function Totals(const AIndex: TAtlasLocalHistoryIndex; ABytes: Int64;
      const ANowUtc: TDateTime): TAtlasLocalHistoryTotals;
    /// <inheritdoc/>
    function Files(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string; AEntryId: Integer;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TArray<TAtlasLocalHistoryFileRow>;
    /// <inheritdoc/>
    function Measure(const AHistory: IAtlasLocalHistory; const ARow: TAtlasLocalHistoryFileRow;
      const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryFileRow;
    /// <inheritdoc/>
    function Restore(const AHistory: IAtlasLocalHistory;
      const ARequest: TAtlasLocalHistoryRestoreRequest): TAtlasLocalHistoryRestore;
    /// <inheritdoc/>
    function Policy(const ARestore: TAtlasLocalHistoryRestore; AWanted: TAtlasUnopenedPolicy;
      AJournal: Boolean): TAtlasUnopenedPolicy;
  end;

implementation

uses
  Atlas.IDE.VersionControl.LocalHistory.Internals.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Restore;

{ TAtlasLocalHistoryPlanProvider }

function TAtlasLocalHistoryPlanProvider.Entries(const AIndex: TAtlasLocalHistoryIndex;
  const AQuery: TAtlasLocalHistoryQuery; const ARoot: string;
  const ACaption: TAtlasLocalHistoryCaption): TArray<TAtlasLocalHistoryEntry>;
begin
  Result := TAtlasLocalHistoryPlan.Entries(AIndex, AQuery, ARoot, ACaption);
end;

function TAtlasLocalHistoryPlanProvider.Totals(const AIndex: TAtlasLocalHistoryIndex; ABytes: Int64;
  const ANowUtc: TDateTime): TAtlasLocalHistoryTotals;
begin
  Result := TAtlasLocalHistoryPlan.Totals(AIndex, ABytes, ANowUtc);
end;

function TAtlasLocalHistoryPlanProvider.Files(const AIndex: TAtlasLocalHistoryIndex; const ARoot: string;
  AEntryId: Integer; const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TArray<TAtlasLocalHistoryFileRow>;
begin
  Result := TAtlasLocalHistoryPlan.Files(AIndex, ARoot, AEntryId, ABuffers);
end;

function TAtlasLocalHistoryPlanProvider.Measure(const AHistory: IAtlasLocalHistory;
  const ARow: TAtlasLocalHistoryFileRow;
  const ABuffers: TArray<TAtlasLocalHistoryBuffer>): TAtlasLocalHistoryFileRow;
begin
  Result := TAtlasLocalHistoryPlan.Measure(AHistory, ARow, ABuffers);
end;

function TAtlasLocalHistoryPlanProvider.Restore(const AHistory: IAtlasLocalHistory;
  const ARequest: TAtlasLocalHistoryRestoreRequest): TAtlasLocalHistoryRestore;
begin
  Result := TAtlasLocalHistoryRestorePlan.Restore(AHistory, ARequest);
end;

function TAtlasLocalHistoryPlanProvider.Policy(const ARestore: TAtlasLocalHistoryRestore;
  AWanted: TAtlasUnopenedPolicy; AJournal: Boolean): TAtlasUnopenedPolicy;
begin
  Result := TAtlasLocalHistoryRestorePlan.Policy(ARestore, AWanted, AJournal);
end;

end.
