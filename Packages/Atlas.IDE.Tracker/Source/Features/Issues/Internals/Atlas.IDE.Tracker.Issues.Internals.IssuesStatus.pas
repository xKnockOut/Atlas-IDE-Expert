/// <summary>Anzeigen von „Meine Issues“ außerhalb der Kachel: Statusfeld, Checkliste, Anhängen,
/// Commit-Präfix.</summary>
/// <remarks>
/// Anzeigen von „Meine Issues“ außerhalb der Kachel (aus
/// Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues gelöst, #1455):
/// - Zustand und Zeit im Zusatzfeld (#2124) über SyncTime mit Zustand und
///   Melder aus der Liste.
/// - Statusfeld (#591): Zeile atlas.issue „Issue: ATL-123 Titel“ (Klick beendet
///   das Issue nach Rückfrage), darunter die Checkliste (#1273,
///   issues.checklistStatus) und „Anhängen …“ (#1276).
/// - Commit-Präfix (issues.commitPattern), solange ein Issue aktuell ist: im
///   Commit-Dialog der IDE (das Nachrichtenfeld wird einmal je Dialog vorne
///   ergänzt) und über den Git-Hook prepare-commit-msg
///   (Atlas.IDE.Tracker.Issues.Internals.CommitHook).
/// - Begonnenes Issue für KI-Assistenten (#2051) in &lt;gitdir&gt;/atlas-current-issue.json
///   (Atlas.IDE.Tracker.Issues.Internals.CurrentIssue).
/// - Titel der Kachel (TAtlasIdeIssuesTitle): „Meine Issues · Projekt“, mit
///   Punkt bei neuen Änderungen (#1271); Name und Punkt wie in der Ansicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesStatus;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesServices,
  Atlas.IDE.Tracker.Issues.Internals.IssueCommands,
  Atlas.IDE.Tracker.Issues.Internals.CurrentIssue;

type
  TAtlasIdeIssuesStatus = class
  public const
    /// <summary>Takt für Commit-Dialog und Statuszeile.</summary>
    cWatchMs = 700;
    /// <summary>Alle so viele Takte die Statuszeile neu (Projekt- oder Branch-Wechsel).</summary>
    cStatusTicks = 7;
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FCommands: TAtlasIdeIssueCommands;
    FLine: TAtlasStatusLine;
    FLineRef: IAtlasStatusItem;
    FChecklistLine: TAtlasStatusLine;
    FChecklistLineRef: IAtlasStatusItem;
    FAttachLine: TAtlasStatusLine;
    FAttachLineRef: IAtlasStatusItem;
    FWatch: IInterface;
    // Takt aktiv: aus, solange kein Issue aktuell ist (Update schaltet ihn wieder an).
    FWatching: Boolean;
    FTicks: Integer;
    FPrefix: string;
    // Git-Ordner, in die diese Sitzung ein Präfix für den Hook geschrieben hat (Abschalten löscht es dort).
    FPrefixDirs: TList<string>;
    FCurrentIssue: TAtlasIdeCurrentIssue;
    /// <summary>Kein aktives Issue: Felder entfernen, Zeit und Präfix leeren; außer beim Entladen auch die Präfixe im
    /// Git-Ordner.</summary>
    procedure Inactive;
    /// <summary>Feld für das Issue im Statusfeld anlegen.</summary>
    procedure EnsureLine;
    /// <summary>Feld mit dem Fortschritt der Checkliste von AKey nachziehen.</summary>
    procedure UpdateChecklist(const AProject, AKey: string);
    /// <summary>Feld der Checkliste entfernen.</summary>
    procedure RemoveChecklist;
    /// <summary>Klick auf das Feld der Checkliste: Checkliste zeigen.</summary>
    procedure ChecklistClicked;
    /// <summary>Feld „Anhängen“ für AKey nachziehen.</summary>
    procedure UpdateAttach(const AKey: string);
    /// <summary>Feld „Anhängen“ entfernen.</summary>
    procedure RemoveAttach;
    /// <summary>Takt: den Commit-Dialog füllen (nur mit issues.commitPattern), seltener auch das Statusfeld
    /// nachziehen.</summary>
    procedure WatchTick;
    /// <summary>Präfix für den Commit-Dialog: zum aktiven Projekt der IDE wie der Vorschlag der Versionsverwaltung
    /// (#2587), damit beide dasselbe Issue nennen; hat es keines, das der Kachel.</summary>
    function DialogPrefix: string;
    /// <summary>Commit-Präfix in den Commit-Dialog einsetzen.</summary>
    procedure FillCommitDialog;
    /// <summary>Commit-Präfix im Git-Ordner von AProject nachführen.</summary>
    procedure SyncPrefix(const AProject: string);
    /// <summary>Commit-Präfixe in allen bekannten Git-Ordnern löschen.</summary>
    procedure ClearPrefixes;
  public
    /// <summary>Anzeigen über Kontext und Dienste der Sitzung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
      ACommands: TAtlasIdeIssueCommands);
    destructor Destroy; override;
    /// <summary>Takt für Commit-Dialog und Statuszeile anlegen.</summary>
    procedure Start;
    /// <summary>Takt und Statuszeilen weg; das Präfix für den Hook bleibt (gilt außerhalb der IDE weiter).</summary>
    procedure Stop;
    /// <summary>Statuszeilen, Präfix und Uhr der Zeiterfassung auf das aktuelle Issue stellen.</summary>
    procedure Update;
    /// <summary>Alle Statuszeilen entfernen.</summary>
    procedure Remove;
  end;

  /// <summary>Titel der Kachel und Schalter welcomePage.issues, wie zuletzt an die Seite gemeldet.</summary>
  TAtlasIdeIssuesTitle = class
  private
    FContext: TAtlasIdeIssuesContext;
    FServices: TAtlasIdeIssuesServices;
    FText: string;
    FActive: Boolean;
  public
    /// <summary>Titel über Kontext und Dienste der Sitzung.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
    /// <summary>„Meine Issues · Projekt“, mit Punkt bei neuen Änderungen (#1271). Das Projekt heißt wie die Wahl
    /// der Klappliste, und bei „Alle …“ zählt jedes: derselbe Text wie aus der Ansicht.</summary>
    function Text: string;
    /// <summary>Titel oder Schalter geändert: der Willkommensseite melden.</summary>
    procedure Update;
    /// <summary>Update über die Nachrichtenschleife (nicht mitten im Zeichnen); hält den Besitzer bis dahin.
    /// </summary>
    procedure Queue;
    /// <summary>Neu beim Start: der erste Update meldet sich.</summary>
    procedure Reset;
    /// <summary>Zuletzt gemeldeter Titel.</summary>
    property Last: string read FText;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Session,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.ToolsApi.Files.Service,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.CommitHook,
  Atlas.IDE.Tracker.Issues.Internals.CommitIssue,
  Atlas.IDE.Tracker.Issues.Internals.IssueWorkLink,
  Atlas.IDE.Tracker.Issues.Internals.MyIssues,
  Atlas.IDE.Tracker.Issues.Internals.MyIssuesPlan,
  Atlas.IDE.Tracker.Issues.Internals.Naming,
  Atlas.IDE.Tracker.Issues.Internals.IssuePreview,
  Atlas.IDE.Tracker.Issues.Internals.IdeAttach,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Texts;

const
  cLogPrefixAdded = 'Meine Issues: Präfix im Commit-Dialog der IDE ergänzt';
  cLogPrefixNotWritten = 'Meine Issues: Präfix-Datei für den Git-Hook nicht geschrieben';
  cLogPrefixNotCleared = 'Meine Issues: Präfix-Datei für den Git-Hook nicht gelöscht';

/// <summary>Statuszeile AId mit Klick AAction neu anlegen und anmelden.</summary>
function NewLine(const AId: string; AOrder: Integer; const AAction: TProc; out ARef: IAtlasStatusItem):
  TAtlasStatusLine;
begin
  Result := TAtlasStatusLine.Create(TAtlasStatusRegistry.Default, AId, AOrder, AAction);
  ARef := Result;
  TAtlasStatusRegistry.Default.Add(ARef);
end;

/// <summary>Statuszeile AId abmelden; ALine und ARef sind danach nil.</summary>
procedure DropLine(const AId: string; var ALine: TAtlasStatusLine; var ARef: IAtlasStatusItem);
begin
  if ALine = nil then
  begin
    Exit;
  end;
  ALine.Detach;
  TAtlasStatusRegistry.Default.Remove(AId);
  ALine := nil;
  ARef := nil;
end;

{ TAtlasIdeIssuesStatus }

constructor TAtlasIdeIssuesStatus.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices;
  ACommands: TAtlasIdeIssueCommands);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
  FCommands := ACommands;
  FPrefixDirs := TList<string>.Create;
  FCurrentIssue := TAtlasIdeCurrentIssue.Create(AContext, AServices);
end;

destructor TAtlasIdeIssuesStatus.Destroy;
begin
  Stop;
  FPrefixDirs.Free;
  FCurrentIssue.Free;
  inherited;
end;

procedure TAtlasIdeIssuesStatus.Inactive;
begin
  Remove;
  FServices.Tracking.SyncTime('', TAtlasTrackerIssue.Empty);
  FPrefix := '';
  // Beim Entladen (Stop) bleibt das Präfix, damit der Hook außerhalb der IDE weiter gilt.
  if FContext.Started then
  begin
    ClearPrefixes;
    FCurrentIssue.Clear;
  end;
  FWatching := False;
end;

procedure TAtlasIdeIssuesStatus.EnsureLine;
var
  mKeep: IAtlasIdeIssuesActions;
  mAction: TProc;
begin
  if FLine <> nil then
  begin
    Exit;
  end;
  mKeep := FContext.Actions;
  // Typisierte Variable: Der Konstruktor ist überladen.
  mAction := procedure
    begin
      if mKeep <> nil then
      begin
        mKeep.EndActive;
      end;
    end;
  FLine := NewLine(TAtlasMyIssues.cStatusId, TAtlasMyIssues.cStatusOrder, mAction, FLineRef);
end;

procedure TAtlasIdeIssuesStatus.UpdateChecklist(const AProject, AKey: string);
var
  mTarget: TAtlasTrackerTarget;
  mProgress: TAtlasChecklistProgress;
  mText: string;
  mAction: TProc;
begin
  if (FServices.Preview = nil) or not TAtlasTrackerIssuesSettings.Current.IssuesChecklistStatus or
    (Trim(AKey) = '') then
  begin
    RemoveChecklist;
    Exit;
  end;
  // Stand aus dem Zwischenspeicher der Vorschau; fehlt er oder ist er alt, frischt ihn Prefetch im Hintergrund auf.
  mTarget := FContext.TargetOf(AProject);
  FServices.Preview.Parts.Checklists.Prefetch(mTarget, AKey);
  // Ohne Checkliste kein Feld.
  if not FServices.Preview.Parts.Checklists.Progress(mTarget, AKey, mProgress) or not mProgress.Any then
  begin
    RemoveChecklist;
    Exit;
  end;
  if FChecklistLine = nil then
  begin
    // Typisierte Variable: Der Konstruktor ist überladen.
    mAction := ChecklistClicked;
    FChecklistLine := NewLine(TAtlasMyIssues.cChecklistStatusId, TAtlasMyIssues.cChecklistStatusOrder, mAction,
      FChecklistLineRef);
  end;
  mText := TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueChecklistStatusLine, [AKey, mProgress.Text]);
  FChecklistLine.Update(mText, TAtlasStatusState.Neutral, mText, mText,
    TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueChecklistProgress, [mProgress.Done, mProgress.Total]) +
    sLineBreak +
    TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueChecklistStatusHint));
end;

procedure TAtlasIdeIssuesStatus.RemoveChecklist;
begin
  DropLine(TAtlasMyIssues.cChecklistStatusId, FChecklistLine, FChecklistLineRef);
end;

procedure TAtlasIdeIssuesStatus.ChecklistClicked;
begin
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    var
      mData: TAtlasIssuesView;
      mIssue: TAtlasTrackerIssue;
    begin
      if not FContext.Started or (FContext.Actions = nil) then
      begin
        Exit;
      end;
      mData := FContext.Actions.ViewOf(FContext.Selection.CurrentProject);
      if not mData.Active.Active or (Trim(mData.Active.Key) = '') then
      begin
        Exit;
      end;
      // In der Vorschau an der Liste; ist sie aus, im Browser.
      if (FServices.Preview <> nil) and TAtlasIdeIssuePreview.Active then
      begin
        FServices.Preview.ShowChecklist(FContext.TargetOf(FContext.Selection.CurrentProject), mData.Active.Key);
      end
      else
      begin
        mIssue := Default(TAtlasTrackerIssue);
        mIssue.Key := mData.Active.Key;
        FCommands.Browse(mIssue);
      end;
    end);
end;

procedure TAtlasIdeIssuesStatus.UpdateAttach(const AKey: string);
var
  mAction: TProc;
begin
  if not TAtlasIdeIssueAttach.Active or (FServices.Attach = nil) then
  begin
    RemoveAttach;
    Exit;
  end;
  if FAttachLine = nil then
  begin
    // Typisierte Variable: Der Konstruktor ist überladen.
    mAction := FCommands.AttachPrompt;
    FAttachLine := NewLine(TAtlasMyIssues.cAttachStatusId, TAtlasMyIssues.cAttachStatusOrder, mAction,
      FAttachLineRef);
  end;
  FAttachLine.Update(TAtlasAttachMessages.Fmt(TAtlasAttachMessageId.AttachStatusLine, [AKey]),
    TAtlasStatusState.Neutral, AKey, AKey, TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewAttachHint));
end;

procedure TAtlasIdeIssuesStatus.RemoveAttach;
begin
  DropLine(TAtlasMyIssues.cAttachStatusId, FAttachLine, FAttachLineRef);
end;

procedure TAtlasIdeIssuesStatus.WatchTick;
begin
  if not FWatching then
  begin
    Exit;
  end;
  Inc(FTicks);
  // Ohne Muster gibt es kein Präfix: Nur der seltene Statustakt läuft. FPrefix entscheidet das nicht, denn es gehört
  // zum Projekt der Kachel; das aktive Projekt der IDE kann ein eigenes Issue haben (#4595).
  if (FServices.Options.CommitPattern = '') and (FTicks mod cStatusTicks <> 0) then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.Tracker,
    procedure
    begin
      if FTicks mod cStatusTicks = 0 then
      begin
        Update;
      end;
      FillCommitDialog;
    end);
end;

function TAtlasIdeIssuesStatus.DialogPrefix: string;
var
  mProject: string;
  mIssue: TAtlasIssueWorkIssue;
begin
  Result := FPrefix;
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  if (mProject <> '') and TAtlasTrackerIssueWorkLink.Create(FContext.Environment.Views).ActiveOf(FContext, mProject,
    mIssue) then
  begin
    Result := TAtlasTrackerCommitIssue.Make(mIssue, FServices.Options.CommitPattern).Prefix;
  end;
end;

procedure TAtlasIdeIssuesStatus.FillCommitDialog;
var
  mEdit: TFunc<string, string>;
begin
  if FServices.Options.CommitPattern = '' then
  begin
    Exit;
  end;
  // Das Projekt erst fragen, wenn wirklich ein Commit-Dialog offen ist.
  mEdit := function(AText: string): string
    begin
      Result := TAtlasTrackerNaming.Prefixed(AText, DialogPrefix);
    end;
  if FContext.Environment.Views.Host.EditCommitMessage(mEdit) then
  begin
    TAtlasGuard.Log(cLogPrefixAdded);
  end;
end;

procedure TAtlasIdeIssuesStatus.SyncPrefix(const AProject: string);
var
  mState: TAtlasIssuesState;
  mActive: TAtlasActiveIssue;
  mTarget: TAtlasTrackerTarget;
  mPrefix: string;
begin
  mState := FContext.StateOf(AProject);
  if (AProject = '') or (mState.GitDir = '') or (mState.Hook <> TAtlasMyIssues.cHookYes) or
    not DirectoryExists(mState.GitDir) then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(AProject);
  mActive := TAtlasMyIssues.Effective(mState, mTarget.Provider, mTarget.Project, FContext.BranchOf(AProject));
  mPrefix := TAtlasMyIssues.CommitPrefix(mActive, FServices.Options.CommitPattern);
  if (mPrefix <> '') and not FPrefixDirs.Contains(mState.GitDir) then
  begin
    FPrefixDirs.Add(mState.GitDir);
  end;
  if (TAtlasCommitHook.ReadPrefix(FContext.Environment.Files, mState.GitDir) <> mPrefix) and
    not TAtlasCommitHook.WritePrefix(FContext.Environment.Files, mState.GitDir, mPrefix) then
  begin
    TAtlasGuard.Log(cLogPrefixNotWritten);
  end;
end;

procedure TAtlasIdeIssuesStatus.ClearPrefixes;
var
  mDir: string;
begin
  // Bereich abgeschaltet: Ohne aktuelles Issue soll der Hook auch außerhalb der IDE nichts mehr voranstellen.
  for mDir in FPrefixDirs do
  begin
    if not TAtlasCommitHook.WritePrefix(FContext.Environment.Files, mDir, '') then
    begin
      TAtlasGuard.Log(cLogPrefixNotCleared);
    end;
  end;
  FPrefixDirs.Clear;
end;

procedure TAtlasIdeIssuesStatus.Start;
begin
  if FWatch <> nil then
  begin
    Exit;
  end;
  FWatching := True;
  FWatch := FContext.Environment.Views.Host.StartTicker(cWatchMs, WatchTick);
end;

procedure TAtlasIdeIssuesStatus.Stop;
begin
  FWatching := False;
  FWatch := nil;
  Remove;
end;

procedure TAtlasIdeIssuesStatus.Update;
var
  mProject, mText: string;
  mData: TAtlasIssuesView;
begin
  if not FContext.Started or not TAtlasIdeIssuesTargets.Active or (FContext.Actions = nil) then
  begin
    Inactive;
    Exit;
  end;
  FWatching := FWatch <> nil;
  mProject := FContext.Selection.CurrentProject;
  mData := FContext.Actions.ViewOf(mProject);
  FPrefix := TAtlasMyIssues.CommitPrefix(mData.Active, FServices.Options.CommitPattern);
  try
    SyncPrefix(mProject);
    FCurrentIssue.Sync(mProject, mData.Active);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Tracker, E);
    end;
  end;
  if not mData.Active.Active then
  begin
    Remove;
    FServices.Tracking.SyncTime('', TAtlasTrackerIssue.Empty);
    Exit;
  end;
  FServices.Tracking.SyncTime(mProject, TAtlasMyIssuesPlan.ItemOf(mData.Items, mData.Active.Key));
  EnsureLine;
  mText := TAtlasMyIssuesMessages.Fmt(TAtlasMyIssuesMessageId.WelcomeIssuesStatusLine,
    [Trim(mData.Active.Key + ' ' + mData.Active.Title)]);
  FLine.Update(mText, TAtlasStatusState.Neutral, mData.Active.Key, TAtlasMyIssuesMessages.TileText(mData),
    TAtlasMyIssuesMessages.Text(TAtlasMyIssuesMessageId.WelcomeIssuesStatusHint));
  UpdateChecklist(mProject, mData.Active.Key);
  UpdateAttach(mData.Active.Key);
end;

procedure TAtlasIdeIssuesStatus.Remove;
begin
  RemoveChecklist;
  RemoveAttach;
  DropLine(TAtlasMyIssues.cStatusId, FLine, FLineRef);
end;

{ TAtlasIdeIssuesTitle }

constructor TAtlasIdeIssuesTitle.Create(AContext: TAtlasIdeIssuesContext; AServices: TAtlasIdeIssuesServices);
begin
  inherited Create;
  FContext := AContext;
  FServices := AServices;
end;

function TAtlasIdeIssuesTitle.Text: string;
var
  mSelection: TAtlasIdeIssuesSelection;
begin
  Result := TAtlasMyIssuesMessages.TitleText('', False);
  if FContext.Started and TAtlasIdeIssuesTargets.Active then
  begin
    mSelection := FContext.Selection;
    Result := TAtlasMyIssuesPlan.Title(mSelection.Choices, mSelection.ChosenKey,
      mSelection.ProjectName(mSelection.CurrentProject), mSelection.Projects,
      function(const AProject: string): TArray<string>
      begin
        Result := FServices.UnseenOf(FContext.TargetOf(AProject));
      end);
  end;
end;

procedure TAtlasIdeIssuesTitle.Update;
var
  mTitle: string;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  mTitle := Text;
  // Nur nach einem Sprachwechsel, mit anderem Projekt im Titel bzw. umgeschaltetem welcomePage.issues.
  if (mTitle <> FText) or (FActive <> TAtlasIdeIssuesTargets.Active) then
  begin
    FText := mTitle;
    FActive := TAtlasIdeIssuesTargets.Active;
    if FContext.Welcome <> nil then
    begin
      FContext.Welcome.TileInfoChanged(TAtlasTrackerTileIds.cIssues);
    end;
  end;
end;

procedure TAtlasIdeIssuesTitle.Queue;
var
  mKeep: IAtlasIdeIssuesActions;
begin
  mKeep := FContext.Actions;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Tracker,
    procedure
    begin
      if mKeep <> nil then
      begin
        mKeep.UpdateTileInfo;
      end;
    end);
end;

procedure TAtlasIdeIssuesTitle.Reset;
begin
  FText := '';
end;

end.
