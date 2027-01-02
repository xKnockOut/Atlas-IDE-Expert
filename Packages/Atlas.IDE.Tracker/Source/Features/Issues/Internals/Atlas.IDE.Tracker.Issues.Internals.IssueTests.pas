/// <summary>Tests zu den Punkten der Checkliste im Fenster „Atlas-Issue“: verbindet den Ablauf mit Fenster,
/// Checkliste und Speicher.</summary>
/// <remarks>
/// Tests zu den Punkten der Checkliste im Fenster „Atlas-Issue“ (#2644, issues.checklistTests): verbindet den Ablauf
/// (Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow) mit dem gezeigten Issue, dem Abhaken aus #1273
/// (TAtlasIdeIssueChecklists.CheckItems), dem Modul Tests (Hook Catalog) und den gemerkten Verknüpfungen (Hooks Links
/// und Save, Projekt-Zusammenfassung).
/// Marken entstehen, sobald ein Issue gezeigt wird (Shown), und neu nach jedem Testlauf (TestsFinished), nach dem
/// Schreiben der Beschreibung (OnWriteEnded der Checkliste) und wenn das Modul Tests kommt oder geht (Refresh). Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTests;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.ChecklistTestFlow,
  Atlas.IDE.Tracker.Issues.Internals.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks;

type
  /// <summary>Was die Tests zur Checkliste von außen brauchen; nil = nicht vorhanden.</summary>
  TAtlasIssueTestHooks = record
    /// <summary>Tests der Projektgruppe; nil ohne Modul Tests bzw. ohne Projekt.</summary>
    Catalog: TFunc<IAtlasTestCatalog>;
    /// <summary>Gemerkte Verknüpfungen eines Issues.</summary>
    Links: TFunc<TAtlasTrackerTarget, string, TArray<TAtlasChecklistTestLink>>;
    /// <summary>Verknüpfungen eines Issues merken.</summary>
    Save: TProc<TAtlasTrackerTarget, string, TArray<TAtlasChecklistTestLink>>;
  end;

  /// <summary>Tests zur Checkliste des gezeigten Issues.</summary>
  TAtlasIdeIssueTests = class
  private
    FContext: TAtlasIdeIssueContext;
    FChecklists: TAtlasIdeIssueChecklists;
    FFlow: TAtlasChecklistTestFlow;
    /// <summary>Issue, dessen Einzelheiten das Fenster zeigt, gültig mit FHasEntry. Beim Wechsel zeigt das Fenster
    /// noch kurz das vorige, während der Kontext schon das neue nennt.</summary>
    FEntry: TAtlasIssueHistoryEntry;
    FHasEntry: Boolean;
    /// <summary>Verbindungen des Ablaufs; AHooks von außen.</summary>
    function FlowHooks(const AHooks: TAtlasIssueTestHooks): TAtlasChecklistTestHooks;
    /// <summary>Gezeigtes Issue mit der Beschreibung im Fenster; False, solange keines (fertig) gezeigt wird.
    /// </summary>
    function ShownIssue(out AIssue: TAtlasChecklistTestIssue): Boolean;
    /// <summary>Ein Schreiben der Checkliste ist zu Ende; ARetry wie bei OnWriteEnded.</summary>
    procedure WriteEnded(ARetry: Boolean);
    /// <summary>Einstellungen issues.checklistTests; ohne Checklisten im Fenster gibt es auch keine Tests dazu.
    /// </summary>
    class function Options: TAtlasChecklistTestOptions; static;
  public
    /// <summary>Tests über den Kontext AContext; abgehakt wird über AChecklists.</summary>
    constructor Create(AContext: TAtlasIdeIssueContext; AChecklists: TAtlasIdeIssueChecklists;
      const AHooks: TAtlasIssueTestHooks);
    destructor Destroy; override;
    /// <summary>Wünsche aus dem Fenster anbinden, solange AKeep lebt.</summary>
    procedure AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
    /// <summary>Das Fenster zeigt jetzt die Einzelheiten des aktuellen Issues: Marken dazu.</summary>
    procedure Shown;
    /// <summary>Marken neu zeigen (Einstellung geändert, Modul Tests kam oder ging).</summary>
    procedure Refresh;
    /// <summary>Ein Testlauf ist zu Ende.</summary>
    procedure TestsFinished;
    /// <summary>Hinweiszeilen beim Beenden von AKey aus dem zuletzt geladenen Stand; leer ohne Stand oder ohne
    /// Verknüpfung.</summary>
    function EndNotes(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<string>;
    /// <summary>Nichts mehr anzeigen und nichts mehr fragen.</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

{ TAtlasIdeIssueTests }

constructor TAtlasIdeIssueTests.Create(AContext: TAtlasIdeIssueContext; AChecklists: TAtlasIdeIssueChecklists;
  const AHooks: TAtlasIssueTestHooks);
begin
  inherited Create;
  FContext := AContext;
  FChecklists := AChecklists;
  FFlow := TAtlasChecklistTestFlow.Create(FlowHooks(AHooks));
  FChecklists.OnWriteEnded := WriteEnded;
end;

destructor TAtlasIdeIssueTests.Destroy;
begin
  FChecklists.OnWriteEnded := nil;
  FFlow.Free;
  inherited;
end;

class function TAtlasIdeIssueTests.Options: TAtlasChecklistTestOptions;
var
  mSettings: TAtlasTrackerIssuesValues;
begin
  mSettings := TAtlasTrackerIssuesSettings.Current;
  Result.Enabled := mSettings.IssuesChecklistTests and mSettings.IssuesPreviewChecklists;
  Result.AutoCheck := mSettings.IssuesChecklistTestsAutoCheck;
end;

function TAtlasIdeIssueTests.ShownIssue(out AIssue: TAtlasChecklistTestIssue): Boolean;
var
  mView: IAtlasIssueView;
begin
  AIssue := Default(TAtlasChecklistTestIssue);
  mView := FContext.View;
  Result := FHasEntry and FContext.Started and FContext.HasCurrent and FContext.Current.SameAs(FEntry) and
    (mView <> nil) and mView.State.HasDetails;
  if Result then
  begin
    AIssue.Target := FEntry.Target;
    AIssue.Key := mView.State.Details.Key;
    AIssue.Description := mView.State.Details.Description;
  end;
end;

function TAtlasIdeIssueTests.FlowHooks(const AHooks: TAtlasIssueTestHooks): TAtlasChecklistTestHooks;
begin
  // Eigene Routine: Die anonymen Methoden halten nur Self; Stop bzw. der Destruktor löst sie.
  Result := Default(TAtlasChecklistTestHooks);
  Result.Catalog := AHooks.Catalog;
  Result.Links := AHooks.Links;
  Result.Save := AHooks.Save;
  Result.Options :=
    function: TAtlasChecklistTestOptions
    begin
      Result := TAtlasIdeIssueTests.Options;
      // Im geschlossenen Fenster bliebe das Abhaken unbemerkt.
      Result.AutoCheck := Result.AutoCheck and FContext.Environment.Views.Issue.IsOpen;
    end;
  Result.Issue :=
    function(out AIssue: TAtlasChecklistTestIssue): Boolean
    begin
      Result := ShownIssue(AIssue);
    end;
  Result.Show :=
    procedure(AShown: TAtlasChecklistTestsShown)
    begin
      if FContext.View <> nil then
      begin
        FContext.View.Parts.Checklist.ShowTests(AShown);
      end;
    end;
  Result.Check :=
    function(AItems: TArray<TAtlasChecklistItem>): Boolean
    begin
      Result := FChecklists.CheckItems(AItems);
    end;
  Result.Notice :=
    procedure(AText: string)
    begin
      if FContext.View <> nil then
      begin
        FContext.View.ShowError(AText, TAtlasIssueFix.None);
      end;
    end;
end;

procedure TAtlasIdeIssueTests.AddEvents(const AKeep: IInterface; var AEvents: TAtlasIssueViewEvents);
var
  mKeep: IInterface;
begin
  mKeep := AKeep;
  AEvents.TaskTest :=
    procedure(ARequest: TAtlasChecklistTestRequest)
    begin
      if mKeep <> nil then
      begin
        TAtlasGuard.Run(TAtlasFeature.Tracker,
          procedure
          begin
            FFlow.Handle(ARequest);
          end);
      end;
    end;
end;

procedure TAtlasIdeIssueTests.Shown;
begin
  FHasEntry := FContext.HasCurrent;
  if FHasEntry then
  begin
    FEntry := FContext.Current;
  end;
  FFlow.Shown;
end;

procedure TAtlasIdeIssueTests.WriteEnded(ARetry: Boolean);
begin
  FFlow.WriteEnded(ARetry);
end;

procedure TAtlasIdeIssueTests.Refresh;
begin
  FFlow.Refresh;
end;

procedure TAtlasIdeIssueTests.TestsFinished;
begin
  FFlow.TestsFinished;
end;

function TAtlasIdeIssueTests.EndNotes(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<string>;
var
  mDetails: TAtlasTrackerDetails;
  mIssue: TAtlasChecklistTestIssue;
begin
  Result := nil;
  if FContext.Cache.Get(ATarget, AKey, TAtlasIdeIssueContext.NowUtc, mDetails) then
  begin
    mIssue := Default(TAtlasChecklistTestIssue);
    mIssue.Target := ATarget;
    mIssue.Key := mDetails.Key;
    mIssue.Description := mDetails.Description;
    Result := FFlow.EndNotes(mIssue);
  end;
end;

procedure TAtlasIdeIssueTests.Stop;
begin
  FFlow.Stop;
end;

end.
