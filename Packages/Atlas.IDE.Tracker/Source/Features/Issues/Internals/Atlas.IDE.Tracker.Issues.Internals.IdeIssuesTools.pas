/// <summary>Werkzeuge von „Meine Issues“: Abfragen übernehmen, zusätzlich filtern, bearbeiten; Stern einer
/// Zeile.</summary>
/// <remarks>
/// Neben der Quelle der Kachel (Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues), damit
/// diese nicht mit jeder Fähigkeit wächst (#2438, #2439). Übernehmen schreibt
/// die Einstellung issues.queries wie die Tabelle „Abfragen“ der Seite
/// Issue-Tracker; der zusätzliche Filter bleibt nur im Speicher, auch der nach
/// einem Tag (#3803, TAtlasIdeTagFilter). Dazu die Auswahl für einen Befehl auf
/// mehrere Issues (#3804, TAtlasIdeIssuesBulk). Alles im Hauptthread, nach Stop
/// wirkungslos.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IdeIssuesTools;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.BulkPick,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.MyIssuesView,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.IdeIssuesBulk,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryAssist,
  Atlas.IDE.Tracker.Issues.Internals.IdeQueryInfo,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext;

type
  /// <summary>Was die Abfrage von „Meine Issues“ beiträgt; alle Felder sind gesetzt.</summary>
  TAtlasIssuesToolsHooks = record
    /// <summary>Fällige Listen abfragen.</summary>
    Fetch: TProc;
    /// <summary>Tracker sofort neu abfragen.</summary>
    Refresh: TProc;
    /// <summary>Hintergrundarbeit; endet mit dem Modul.</summary>
    Run: TAtlasQueryInfoRunHook;
    /// <summary>Stern eines Issues aus der Liste eines Projekts (#2435).</summary>
    Star: TFunc<string, TAtlasTrackerIssue, TAtlasTrackerStarState>;
  end;

  /// <summary>Umsetzung über Kontext und Einstellungen.</summary>
  TAtlasIdeIssuesTools = class(TInterfacedObject, IAtlasIssuesTools)
  private
    /// <summary>Kontext der Sitzung; gehört dem Aufrufer.</summary>
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Fällige Listen abfragen.</summary>
    FFetch: TProc;
    /// <summary>Stern eines Issues aus der Liste eines Projekts.</summary>
    FStar: TFunc<string, TAtlasTrackerIssue, TAtlasTrackerStarState>;
    /// <summary>Hilfe beim Tippen des Filters.</summary>
    FAssist: TAtlasIdeQueryAssist;
    /// <summary>Hält FAssist.</summary>
    FAssistRef: IAtlasQueryAssist;
    /// <summary>Auswahl für einen Befehl auf mehrere Issues.</summary>
    FBulk: TAtlasIdeIssuesBulk;
    /// <summary>Hält FBulk.</summary>
    FBulkRef: IAtlasIssuesBulk;
    /// <summary>Anbieter und Zugang für FAssist und FBulk.</summary>
    function AssistHooks: TAtlasQueryAssistHooks;
    /// <summary>Beiträge für FBulk.</summary>
    function BulkHooks(const AHooks: TAtlasIssuesToolsHooks): TAtlasIssuesBulkHooks;
    /// <summary>Wo die Abfrage AOld gewählt ist, gilt jetzt ANew (Kennungen).</summary>
    procedure Reselect(const AOld, ANew: string);
  public
    /// <summary>Werkzeuge über AContext; AHooks fragt nach einer Änderung die Listen.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; const AHooks: TAtlasIssuesToolsHooks);
    /// <summary>Laufende Frage der Hilfe und laufenden Befehl abbrechen; danach fragen und ändern sie nichts mehr.
    /// </summary>
    procedure Stop;
    /// <inheritdoc/>
    procedure TakeOver(const AKey: string);
    /// <inheritdoc/>
    procedure Narrow(const AText: string);
    /// <inheritdoc/>
    function NarrowExample: string;
    /// <inheritdoc/>
    function Assist: IAtlasQueryAssist;
    /// <inheritdoc/>
    function AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    procedure EditQueries;
    /// <inheritdoc/>
    function FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
    /// <inheritdoc/>
    function StarOf(const AView: TAtlasIssuesView; const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
    /// <inheritdoc/>
    function Bulk: IAtlasIssuesBulk;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IdeTagFilter,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.QueryNarrowing,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

/// <summary>Suchtext der Vorgabe („Mir zugewiesen“) beim Tracker ATarget.</summary>
function BuiltinText(AContext: TAtlasIdeIssuesContext; const ATarget: TAtlasTrackerTarget): string;
var
  mTarget: TAtlasTrackerTarget;
begin
  mTarget := ATarget;
  mTarget.Query := '';
  Result := TAtlasQueryNarrowing.SentText(AContext.ProviderOf(mTarget.Provider), mTarget);
end;

{ TAtlasIdeIssuesTools }

constructor TAtlasIdeIssuesTools.Create(AContext: TAtlasIdeIssuesContext; const AHooks: TAtlasIssuesToolsHooks);
begin
  inherited Create;
  FContext := AContext;
  FFetch := AHooks.Fetch;
  FStar := AHooks.Star;
  FAssist := TAtlasIdeQueryAssist.Create(AssistHooks);
  FAssistRef := FAssist;
  FBulk := TAtlasIdeIssuesBulk.Create(BulkHooks(AHooks), FContext.Environment);
  FBulkRef := FBulk;
end;

procedure TAtlasIdeIssuesTools.Stop;
begin
  FAssist.Stop;
  FBulk.Stop;
end;

function TAtlasIdeIssuesTools.BulkHooks(const AHooks: TAtlasIssuesToolsHooks): TAtlasIssuesBulkHooks;
begin
  Result.Tracker := AssistHooks;
  Result.Target :=
    function(AProject: string): TAtlasTrackerTarget
    begin
      Result := FContext.CachedTargetOf(AProject).Target;
    end;
  Result.Run := AHooks.Run;
  Result.Refresh := AHooks.Refresh;
end;

function TAtlasIdeIssuesTools.Bulk: IAtlasIssuesBulk;
begin
  Result := FBulkRef;
end;

function TAtlasIdeIssuesTools.AssistHooks: TAtlasQueryAssistHooks;
begin
  Result := Default(TAtlasQueryAssistHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := FContext.ProviderOf(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FContext.TransportOf(AProvider, ATarget);
    end;
end;

function TAtlasIdeIssuesTools.NarrowExample: string;
begin
  Result := TAtlasQueryNarrowing.Example(FContext.CachedTargetOf(FContext.Selection.CurrentProject).Target.Provider);
end;

function TAtlasIdeIssuesTools.Assist: IAtlasQueryAssist;
begin
  Result := TAtlasIdeQueryAssist.Offered(FAssistRef);
end;

function TAtlasIdeIssuesTools.AssistTarget(out ATarget: TAtlasTrackerTarget): Boolean;
begin
  ATarget := FContext.CachedTargetOf(FContext.Selection.CurrentProject).Target;
  ATarget.Query := '';
  Result := FContext.Started and ATarget.Configured;
end;

procedure TAtlasIdeIssuesTools.Reselect(const AOld, ANew: string);
var
  mProject: string;
  mState: TAtlasIssuesState;
begin
  FContext.ForgetTargets;
  for mProject in FContext.Selection.Projects do
  begin
    mState := FContext.StateOf(mProject);
    // Wo die eigene Abfrage nicht gilt, bleibt die gespeicherte gewählt.
    if SameText(mState.Selected, AOld) and
      (TAtlasTrackerQueries.IndexOfKey(FContext.CachedTargetOf(mProject).Queries, ANew) >= 0) then
    begin
      mState.Selected := ANew;
      FContext.SaveState(mProject, mState);
    end;
  end;
end;

procedure TAtlasIdeIssuesTools.TakeOver(const AKey: string);
const
  cNotices: array[Boolean] of TAtlasMyIssuesMessageId = (TAtlasMyIssuesMessageId.IssuesQueryKnown,
    TAtlasMyIssuesMessageId.IssuesQueryTaken);
var
  mProject: string;
  mCached: TAtlasIssuesCachedTarget;
  mIndex: Integer;
  mSettings: TAtlasTrackerIssuesValues;
  mOwn, mItems: TArray<TAtlasTrackerQuery>;
  mScope: TAtlasQueryScope;
  mAdded: TAtlasTrackerQuery;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  mProject := FContext.Selection.CurrentProject;
  mCached := FContext.CachedTargetOf(mProject);
  mIndex := TAtlasTrackerQueries.IndexOfKey(mCached.Queries, AKey);
  if (mIndex < 0) or not mCached.Queries[mIndex].IsSaved then
  begin
    Exit;
  end;
  // Gespeicherter Stand, nicht der geltende: Eine .atlas darf nicht in die Einstellungen des Benutzers geraten.
  mSettings := TAtlasTrackerIssuesSettings.Stored;
  mOwn := TAtlasTrackerQueries.Read(mSettings.IssuesQueries);
  mScope := TAtlasQueryScope.ForTarget(mCached.Target, mCached.Connection,
    TAtlasTrackerConnections.Read(mSettings.IssuesConnections));
  mItems := TAtlasTrackerQueries.KeepBuiltin(mOwn, mCached.Queries, mScope, BuiltinText(FContext, mCached.Target));
  mItems := TAtlasTrackerQueries.TakeOver(mItems, mCached.Queries[mIndex], mScope, mAdded);
  if Length(mItems) > Length(mOwn) then
  begin
    mSettings.IssuesQueries := TAtlasTrackerQueries.ToJson(mItems);
    TAtlasTrackerIssuesSettings.Update(mSettings);
  end;
  FContext.Notice := TAtlasIssuesNotice.Create(mProject, TAtlasMyIssuesMessages.Fmt(
    cNotices[Length(mItems) > Length(mOwn)], [mAdded.Name]), False);
  Reselect(AKey, mAdded.Key);
  FContext.ForgetTargets;
  FContext.Changed;
  FFetch();
end;

procedure TAtlasIdeIssuesTools.Narrow(const AText: string);
begin
  if FContext.Started and (Trim(AText) <> FContext.Selection.ExtraOf(FContext.Selection.CurrentProject)) then
  begin
    FContext.Selection.Narrow(AText);
    FFetch();
  end;
end;

function TAtlasIdeIssuesTools.FilterTag(const ATarget: TAtlasTrackerTarget; const ATag: TAtlasIssueTag): Boolean;
begin
  Result := TAtlasIdeTagFilter.ApplyTo(FContext, ATarget, ATag);
  if Result then
  begin
    FFetch();
  end;
end;

function TAtlasIdeIssuesTools.StarOf(const AView: TAtlasIssuesView;
  const AIssue: TAtlasTrackerIssue): TAtlasTrackerStarState;
var
  mProject: string;
begin
  // Nur fragen: Die Zeile unter dem Mauszeiger wird nicht zum Projekt der nächsten Aktion.
  mProject := '';
  if FContext.Selection.AllMode then
  begin
    mProject := TAtlasMyIssuesPlan.ProjectOfRow(AView, AIssue);
  end;
  if mProject = '' then
  begin
    mProject := FContext.Selection.CurrentProject;
  end;
  Result := FStar(mProject, AIssue);
end;

procedure TAtlasIdeIssuesTools.EditQueries;
var
  mEdit: TProc;
begin
  mEdit := FContext.Hooks.EditQueries;
  if FContext.Started and Assigned(mEdit) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Tracker,
      procedure
      begin
        mEdit();
        // Nach dem Dialog gelten die neuen Abfragen sofort.
        FContext.ForgetTargets;
        FContext.Changed;
        FFetch();
      end);
  end;
end;

end.
