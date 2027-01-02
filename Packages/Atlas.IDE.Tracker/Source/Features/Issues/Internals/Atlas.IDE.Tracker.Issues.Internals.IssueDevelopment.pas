/// <summary>Reiter „Entwicklung“ im Fenster „Atlas-Issue“: Steuerung zwischen Ansicht, Versionsverwaltung und
/// Tracker.</summary>
/// <remarks>
/// Reiter „Entwicklung“ im Fenster „Atlas-Issue“ (#1269): Steuerung zwischen
/// IAtlasIssueDevelopmentView und Versionsverwaltung bzw. Tracker.
/// - Gesucht wird erst, wenn der Reiter sichtbar ist (bzw. beim Wechsel des
///   Issues mit sichtbarem Reiter), im Hintergrund: Log, Branches und Abstand
///   aus der Arbeitskopie des aktuellen Projekts (TAtlasTrackerVcs.ForFolder),
///   dazu Pull Requests bzw. VCS-Änderungen vom Tracker. Ergebnis je Tracker
///   und Kennung im Speicher; „Aktualisieren“ fragt neu.
/// - Adressen von Pull Requests aus der Antwort des Trackers werden nur zum
///   Link, wenn sie zu einem bekannten Server führen (TAtlasTrackerPullLinks).
/// - Klick auf einen Commit: Diff der Dateien (vorher/nachher) im Diff-Fenster
///   von Atlas; Doppelklick: erste geänderte Unit an der ersten geänderten
///   Zeile öffnen. Klick auf eine Unit öffnet sie.
/// - „Wechseln“: nicht mit ungespeicherten Dateien im Editor (wie die Branch-Übersicht, #4304), mit lokalen
///   Änderungen erst fragen; danach neu suchen.
/// - issues.preview.development aus: Reiter fehlt, nichts wird abgefragt.
/// - Eine Suche zur Zeit: Ein neuer Wunsch zählt, ältere Ergebnisse verfallen
///   (Generation); die Abfrage beim Tracker bricht „Abbrechen“ ab.
/// - Protokoll anonym: nur Ergebnis, nie Kennung, Branch oder Pfad.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueDevelopment;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.Development,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tracker.Issues.Contract.Development,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  TAtlasIssueDevelopmentProviderHook = reference to function(const ATarget: TAtlasTrackerTarget):
    IAtlasTrackerProvider;
  TAtlasIssueDevelopmentHooks = record
    Provider: TAtlasIssueDevelopmentProviderHook;
    Transport: TAtlasTrackerTransportHook;
    /// <summary>Projektdatei des aktuellen Projekts ('' ohne).</summary>
    Project: TFunc<string>;
    /// <summary>Tracker-Projekte und Verbindungen; ihre Server dürfen Ziel eines Links sein.</summary>
    Targets: TFunc<TArray<TAtlasTrackerTarget>>;
    /// <summary>Seite im Browser öffnen (prüft die Adresse).</summary>
    Browse: TProc<string>;
    /// <summary>Frame des Fensters „Atlas-Issue“, falls angelegt.</summary>
    View: TFunc<IAtlasIssueView>;
  end;

  TAtlasIdeIssueDevelopment = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze je Aufruf von git bzw. svn.</summary>
    cVcsTimeoutMs = 10000;
    /// <summary>Zeitgrenze für den Tracker.</summary>
    cTrackerTimeoutMs = 10000;
  private
    FHooks: TAtlasIssueDevelopmentHooks;
    /// <summary>Fenster, Dateizugriff und Shell.</summary>
    FEnvironment: IAtlasTrackerEnvironment;
    FCache: TAtlasIssueDevelopmentCache;
    FStarted: Boolean;
    FTarget: TAtlasTrackerTarget;
    FKey: string;
    FHasCurrent: Boolean;
    FShown: Boolean;
    FForce: Boolean;
    FGeneration: Integer;
    FCancel: IAtlasCiCancel;
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Inhalt des Reiters; nil ohne.</summary>
    function View: IAtlasIssueDevelopmentView;
    /// <summary>Projektdatei des aktuellen Projekts; '' ohne.</summary>
    function ProjectFile: string;
    /// <summary>Entwicklung des gezeigten Issues im Hintergrund suchen, wenn der Reiter sichtbar ist; AForce: neu
    /// suchen.</summary>
    procedure Load(AForce: Boolean);
    /// <summary>Ergebnis der Suche AGeneration zeigen, wenn es noch zählt; ANoProject: ohne Projekt.</summary>
    procedure Loaded(AGeneration: Integer; ANoProject: Boolean; const ADevelopment: TAtlasIssueDevelopment);
    /// <summary>Ergebnis ADevelopment im Reiter zeigen.</summary>
    procedure Show(const ADevelopment: TAtlasIssueDevelopment);
    /// <summary>Hinweis AText im Reiter zeigen.</summary>
    procedure Notice(const AText: string);
    /// <summary>Diff des Commits AEntry im Hintergrund laden.</summary>
    procedure ShowDiff(const AEntry: TAtlasVcsLogEntry);
    /// <summary>Geladenen Diff zeigen bzw. den Fehler melden.</summary>
    procedure DiffLoaded(const AEntry: TAtlasVcsLogEntry; AOutcome: TAtlasVcsOutcome;
      const AFiles: TArray<TAtlasIssueFileDiff>);
    /// <summary>Erste geänderte Unit des Commits AEntry an der Stelle öffnen.</summary>
    procedure OpenCommit(const AEntry: TAtlasVcsLogEntry);
    /// <summary>Unit AUnit im Editor öffnen; gelöschte nicht.</summary>
    procedure OpenUnit(const AUnit: TAtlasIssueUnit);
    /// <summary>Auf den Branch ABranch wechseln; vorher lokale Änderungen zählen.</summary>
    procedure SwitchBranch(const ABranch: TAtlasIssueBranch);
    /// <summary>Bei lokalen Änderungen fragen, dann wechseln.</summary>
    procedure SwitchChecked(const ABranch: TAtlasIssueBranch; AChanges: Integer);
    /// <summary>Ergebnis des Wechsels melden und neu suchen.</summary>
    procedure Switched(const ABranch: TAtlasIssueBranch; AOutcome: TAtlasVcsOutcome);
  public
    /// <summary>Steuerung mit den Haken AHooks. AEnvironment: Fenster, Dateizugriff und Shell.</summary>
    constructor Create(const AHooks: TAtlasIssueDevelopmentHooks; const AEnvironment: IAtlasTrackerEnvironment);
    destructor Destroy; override;
    /// <summary>Steuerung starten.</summary>
    procedure Start;
    /// <summary>Abbrechen und kurz warten; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Frame des Fensters anbinden (Schalter, Ereignisse der Ansicht).</summary>
    procedure Wire(AView: IAtlasIssueView);
    /// <summary>Anderes Issue im Fenster: sofort suchen, wenn der Reiter sichtbar ist.</summary>
    procedure Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Reiter gewählt: suchen, wenn das Issue noch nicht gezeigt ist.</summary>
    procedure Shown;
    /// <summary>„Aktualisieren“: neu suchen, wenn der Reiter sichtbar ist, sonst beim nächsten Zeigen.</summary>
    procedure Refresh;
    /// <summary>„Abbrechen“ bzw. Fenster geschlossen.</summary>
    procedure Cancel;
    /// <summary>issues.preview.development an?</summary>
    class function Active: Boolean; static;
    /// <summary>Projekte der Projektgruppe mit ihren Dateien (Hauptthread, Dienst der Shell; leer ohne).</summary>
    function GroupProjects: TArray<TAtlasIssueProject>;
    /// <summary>Inhalt einer Datei im Commit bzw. davor als Text (Kodierung erkannt).</summary>
    class function ReadContent(const AHistory: IAtlasVcsHistory; const ARevision: string;
      const AFile: TAtlasVcsLogFile; ABefore: Boolean; out AText: string): TAtlasVcsOutcome; static;
    /// <summary>Diff aller Dateien eines Commits (höchstens cMaxDiffFiles, Text in der Arbeitskopie bzw. im
    /// Repository); im Hintergrund.</summary>
    class function CommitDiff(const AHistory: IAtlasVcsHistory; const AEntry: TAtlasVcsLogEntry;
      out AFiles: TArray<TAtlasIssueFileDiff>): TAtlasVcsOutcome; static;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Internals.DevelopmentPlan,
  Atlas.IDE.Tracker.Issues.Internals.PullLinks,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Internals.Settings,
  Atlas.IDE.Tracker.Issues.Internals.Vcs,
  Atlas.IDE.Tracker.Issues.Contract.Services,
  Atlas.IDE.Tracker.Issues.Internals.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Internals.CiCancels;

{ TAtlasIdeIssueDevelopment }

constructor TAtlasIdeIssueDevelopment.Create(const AHooks: TAtlasIssueDevelopmentHooks;
  const AEnvironment: IAtlasTrackerEnvironment);
begin
  inherited Create;
  FEnvironment := AEnvironment;
  FHooks := AHooks;
  FCache := TAtlasIssueDevelopmentCache.Create;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
end;

destructor TAtlasIdeIssueDevelopment.Destroy;
begin
  FWorkers.Free;
  FCache.Free;
  inherited;
end;

function NowUtc: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

function TAtlasIdeIssueDevelopment.View: IAtlasIssueDevelopmentView;
var
  mView: IAtlasIssueView;
begin
  Result := nil;
  if not Assigned(FHooks.View) then
  begin
    Exit;
  end;
  mView := FHooks.View();
  if mView <> nil then
  begin
    Result := mView.Parts.Development;
  end;
end;

function TAtlasIdeIssueDevelopment.ProjectFile: string;
begin
  Result := '';
  if Assigned(FHooks.Project) then
  begin
    Result := FHooks.Project();
  end;
end;

procedure TAtlasIdeIssueDevelopment.Notice(const AText: string);
var
  mView: IAtlasIssueView;
begin
  if not Assigned(FHooks.View) then
  begin
    Exit;
  end;
  mView := FHooks.View();
  if mView <> nil then
  begin
    mView.ShowError(AText, TAtlasIssueFix.None);
  end;
end;

procedure TAtlasIdeIssueDevelopment.ShowDiff(const AEntry: TAtlasVcsLogEntry);
var
  mFolder: string;
  mEntry: TAtlasVcsLogEntry;
  mFiles: TArray<TAtlasIssueFileDiff>;
  mOutcome: TAtlasVcsOutcome;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') then
  begin
    Exit;
  end;
  mEntry := AEntry;
  mOutcome := TAtlasVcsOutcome.Failed;
  mKeep := Self;
  mOwner := Self;
  mAccess.Run(
    procedure
    var
      mHistory: IAtlasVcsHistory;
    begin
      if Supports(mAccess.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsHistory, mHistory) then
      begin
        mOutcome := CommitDiff(mHistory, mEntry, mFiles);
      end
      else
      begin
        mOutcome := TAtlasVcsOutcome.NoWorkingCopy;
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FStarted then
      begin
        mOwner.DiffLoaded(mEntry, mOutcome, mFiles);
      end;
    end);
end;

procedure TAtlasIdeIssueDevelopment.DiffLoaded(const AEntry: TAtlasVcsLogEntry; AOutcome: TAtlasVcsOutcome;
  const AFiles: TArray<TAtlasIssueFileDiff>);
var
  mLines: TArray<string>;
  mShort: string;
  mView: IAtlasIssueDevelopmentView;
begin
  mShort := TAtlasIssueDevelopmentPlan.ShortRevision(AEntry.Revision);
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevDiffFailed, [mShort, AtlasVcsOutcomeName(AOutcome)]));
    Exit;
  end;
  mLines := TAtlasIssueDevelopmentQuery.DiffLines(AFiles);
  if Length(mLines) = 0 then
  begin
    Notice(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevDiffEmpty));
    Exit;
  end;
  mView := View;
  if mView <> nil then
  begin
    mView.ShowDiff(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevDiffTitle, [mShort, AEntry.Summary]), mLines);
  end;
end;

procedure TAtlasIdeIssueDevelopment.OpenCommit(const AEntry: TAtlasVcsLogEntry);
var
  mFolder: string;
  mEntry: TAtlasVcsLogEntry;
  mFile: TAtlasVcsLogFile;
  mLine: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') then
  begin
    Exit;
  end;
  if not TAtlasIssueDevelopmentQuery.OpenTarget(AEntry, mFile) then
  begin
    Notice(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevDiffEmpty));
    Exit;
  end;
  if not FileExists(mFile.Path) then
  begin
    Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevUnitMissing, [ExtractFileName(mFile.Path)]));
    Exit;
  end;
  mEntry := AEntry;
  mLine := 1;
  mKeep := Self;
  mOwner := Self;
  // Die Zeile kommt aus dem Commit; heute kann sie verschoben sein, die Stelle stimmt dann ungefähr.
  if not mAccess.Run(
    procedure
    var
      mHistory: IAtlasVcsHistory;
      mBefore, mAfter: string;
    begin
      if Supports(mAccess.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsHistory, mHistory) and
        (ReadContent(mHistory, mEntry.Revision, mFile, True, mBefore) = TAtlasVcsOutcome.Ok) and
        (ReadContent(mHistory, mEntry.Revision, mFile, False, mAfter) = TAtlasVcsOutcome.Ok) then
      begin
        mLine := TAtlasIssueDevelopmentQuery.FirstChangedLine(mBefore, mAfter);
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FStarted then
      begin
        TAtlasIdeNavigation.GoToLocation(mFile.Path, mLine - 1, 0);
      end;
    end) then
  begin
    TAtlasIdeNavigation.GoToLocation(mFile.Path, 0, 0);
  end;
end;

procedure TAtlasIdeIssueDevelopment.OpenUnit(const AUnit: TAtlasIssueUnit);
begin
  if AUnit.Deleted or (AUnit.Path = '') then
  begin
    Exit;
  end;
  if not FileExists(AUnit.Path) then
  begin
    Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevUnitMissing, [ExtractFileName(AUnit.Path)]));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(AUnit.Path, 0, 0);
end;

procedure TAtlasIdeIssueDevelopment.SwitchBranch(const ABranch: TAtlasIssueBranch);
var
  mFolder: string;
  mBranch: TAtlasIssueBranch;
  mRoot: string;
  mChanges: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') or ABranch.Current then
  begin
    Exit;
  end;
  mBranch := ABranch;
  mRoot := '';
  mChanges := 0;
  mKeep := Self;
  mOwner := Self;
  // Erst zählen, was lokal geändert ist; gefragt wird im Hauptthread.
  mAccess.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mList: TArray<TAtlasVcsChange>;
    begin
      mVcs := mAccess.ForFolder(mFolder, cVcsTimeoutMs);
      mRoot := mVcs.WorkingCopy.Root;
      if mVcs.Changes(mList) = TAtlasVcsOutcome.Ok then
      begin
        mChanges := Length(mList);
      end;
    end,
    procedure
    begin
      if (mKeep = nil) or not mOwner.FStarted then
      begin
        Exit;
      end;
      if mAccess.HasUnsaved(mRoot) then
      begin
        mOwner.Notice(TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevSwitchUnsaved));
      end
      else
      begin
        mOwner.SwitchChecked(mBranch, mChanges);
      end;
    end);
end;

/// <summary>Ereignisse der Ansicht; jedes erreicht das Objekt nur, solange AKeep es hält.</summary>
function DevelopmentEvents(AOwner: TAtlasIdeIssueDevelopment; const AKeep: IInterface): TAtlasIssueDevelopmentEvents;
begin
  Result := Default(TAtlasIssueDevelopmentEvents);
  Result.ShowDiff :=
    procedure(AEntry: TAtlasVcsLogEntry)
    begin
      if AKeep <> nil then
      begin
        AOwner.ShowDiff(AEntry);
      end;
    end;
  Result.OpenCommit :=
    procedure(AEntry: TAtlasVcsLogEntry)
    begin
      if AKeep <> nil then
      begin
        AOwner.OpenCommit(AEntry);
      end;
    end;
  Result.OpenUnit :=
    procedure(AUnit: TAtlasIssueUnit)
    begin
      if AKeep <> nil then
      begin
        AOwner.OpenUnit(AUnit);
      end;
    end;
  Result.SwitchBranch :=
    procedure(ABranch: TAtlasIssueBranch)
    begin
      if AKeep <> nil then
      begin
        AOwner.SwitchBranch(ABranch);
      end;
    end;
  Result.OpenPull :=
    procedure(APull: TAtlasTrackerPull)
    begin
      if (AKeep <> nil) and Assigned(AOwner.FHooks.Browse) then
      begin
        AOwner.FHooks.Browse(APull.Page);
      end;
    end;
end;

procedure TAtlasIdeIssueDevelopment.SwitchChecked(const ABranch: TAtlasIssueBranch; AChanges: Integer);
var
  mFolder: string;
  mBranch: TAtlasIssueBranch;
  mOutcome: TAtlasVcsOutcome;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mAccess: TAtlasTrackerVcs;
begin
  mAccess := TAtlasTrackerVcs.Create(FEnvironment.Views);
  if TAtlasIssueDevelopmentPlan.AsksSwitch(AChanges) and
    not FEnvironment.Views.Prompts.Confirm(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevSwitchAsk,
    [AChanges, ABranch.Name])) then
  begin
    Exit;
  end;
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if mFolder = '' then
  begin
    Exit;
  end;
  mBranch := ABranch;
  mOutcome := TAtlasVcsOutcome.Failed;
  mKeep := Self;
  mOwner := Self;
  mAccess.Run(
    procedure
    var
      mBranching: IAtlasVcsBranching;
    begin
      if Supports(mAccess.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsBranching, mBranching) then
      begin
        mOutcome := mBranching.SwitchBranch(mBranch.Name);
      end
      else
      begin
        mOutcome := TAtlasVcsOutcome.NoWorkingCopy;
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FStarted then
      begin
        mOwner.Switched(mBranch, mOutcome);
      end;
    end);
end;

procedure TAtlasIdeIssueDevelopment.Switched(const ABranch: TAtlasIssueBranch; AOutcome: TAtlasVcsOutcome);
begin
  TAtlasGuard.Log('Issue-Entwicklung: Wechseln ' + AtlasVcsOutcomeName(AOutcome));
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevSwitchFailed,
      [ABranch.Name, AtlasVcsOutcomeName(AOutcome)]));
    Exit;
  end;
  Notice(TAtlasIssueMessages.Fmt(TAtlasIssueMessageId.IssueDevSwitched, [ABranch.Name]));
  // Aktueller Branch und Abstand haben sich geändert.
  FShown := False;
  Load(True);
end;

procedure TAtlasIdeIssueDevelopment.Start;
begin
  FStarted := True;
end;

procedure TAtlasIdeIssueDevelopment.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  Inc(FGeneration);
  Cancel;
  FWorkers.Release(True);
  FHooks := Default(TAtlasIssueDevelopmentHooks);
end;

procedure TAtlasIdeIssueDevelopment.Wire(AView: IAtlasIssueView);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mEvents: TAtlasIssueViewEvents;
begin
  mKeep := Self;
  mOwner := Self;
  AView.SetFlag(TAtlasIssueFlag.Development, Active);
  mEvents := AView.Events;
  mEvents.DevelopmentShown :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Shown;
      end;
    end;
  AView.Events := mEvents;
  AView.Parts.Development.Events := DevelopmentEvents(Self, mKeep);
  FShown := False;
end;

/// <summary>Zeile zum Tracker, wenn er nicht geantwortet hat; '' sonst.</summary>
function TrackerNote(const ADevelopment: TAtlasIssueDevelopment): string;
begin
  case TAtlasIssueDevelopmentPlan.NoteOf(ADevelopment) of
    TAtlasIssueDevNote.None:
      Result := '';
    TAtlasIssueDevNote.Token:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorToken);
    TAtlasIssueDevNote.Timeout:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorTimeout);
    TAtlasIssueDevNote.Config:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueFetchConfig);
    TAtlasIssueDevNote.Invalid:
      Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorInvalid);
  else
    Result := TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssuePreviewErrorNetwork);
  end;
end;

procedure TAtlasIdeIssueDevelopment.Loaded(AGeneration: Integer; ANoProject: Boolean;
  const ADevelopment: TAtlasIssueDevelopment);
var
  mDevelopment: TAtlasIssueDevelopment;
  mView: IAtlasIssueDevelopmentView;
begin
  FWorkers.Release(False);
  if not FStarted or (AGeneration <> FGeneration) then
  begin
    Exit;
  end;
  FCancel := nil;
  TAtlasGuard.Log(Format('Issue-Entwicklung: Versionsverwaltung %s, Tracker %s',
    [AtlasVcsOutcomeName(ADevelopment.VcsOutcome), TAtlasCiBuild.ErrorKey(ADevelopment.TrackerError)]));
  mDevelopment := ADevelopment;
  mDevelopment.Fetched := NowUtc;
  // Ohne Projekt: nur der Tracker; die Zeile sagt, warum Branches und Commits fehlen.
  if ANoProject then
  begin
    mView := View;
    if mView <> nil then
    begin
      FShown := True;
      mView.ShowDevelopment(mDevelopment, TrackerNote(mDevelopment),
        TAtlasIssueMessages.Text(TAtlasIssueMessageId.IssueDevNoProject));
    end;
    Exit;
  end;
  FCache.Put(FTarget, mDevelopment);
  Show(mDevelopment);
end;

type
  /// <summary>Eine Suche, wie sie in den Hintergrund geht.</summary>
  TLoadJob = record
    /// <summary>Versionsverwaltung für den Hintergrund.</summary>
    Vcs: TAtlasTrackerVcs;
    Generation: Integer;
    Project: string;
    /// <summary>Haupt-Arbeitskopie (#1926), im Hauptthread bestimmt.</summary>
    Folder: string;
    Request: TAtlasIssueDevelopmentRequest;
    Target: TAtlasTrackerTarget;
    /// <summary>Server, zu denen ein Pull Request führen darf; im Hauptthread bestimmt.</summary>
    Servers: TArray<string>;
    Provider: IAtlasTrackerProvider;
    Transport: IAtlasCiTransport;
  end;

/// <summary>Branches und Commits aus der Versionsverwaltung des Projektordners (ohne Projekt keine).</summary>
procedure CollectVcs(const AJob: TLoadJob; var AResult: TAtlasIssueDevelopment);
begin
  try
    if AJob.Project <> '' then
    begin
      TAtlasIssueDevelopmentQuery.Collect(AJob.Vcs.ForFolder(AJob.Folder,
        TAtlasIdeIssueDevelopment.cVcsTimeoutMs), AJob.Request, AResult);
    end;
  except
    on E: Exception do
    begin
      AResult.VcsOutcome := TAtlasVcsOutcome.Failed;
      TAtlasGuard.Log('Issue-Entwicklung: Versionsverwaltung mit ' + E.ClassName + ' abgebrochen');
    end;
  end;
end;

/// <summary>Entwicklung beim Tracker (Pull Requests, VCS-Änderungen).</summary>
procedure CollectTracker(const AJob: TLoadJob; var AResult: TAtlasIssueDevelopment);
var
  mLoaded: Boolean;
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
begin
  AResult.TrackerError := TAtlasIssueDevelopmentPlan.Unreachable(AJob.Provider <> nil, AJob.Transport <> nil);
  if AResult.TrackerError <> TAtlasCiFetchError.None then
  begin
    Exit;
  end;
  try
    mLoaded := AJob.Provider.Development(AJob.Target, AJob.Transport, AJob.Request.Key,
      TAtlasIdeIssueDevelopment.cTrackerTimeoutMs, mDevelopment, mError);
    TAtlasIssueDevelopmentPlan.TakeTracker(mLoaded, mError, mDevelopment, AJob.Servers, AResult);
  except
    on E: Exception do
    begin
      AResult.TrackerError := TAtlasCiFetchError.Network;
      TAtlasGuard.Log('Issue-Entwicklung: Tracker mit ' + E.ClassName + ' abgebrochen');
    end;
  end;
end;

/// <summary>Arbeit des Hintergrundthreads; das Ergebnis geht über den Hauptthread an AOwner, solange AKeep ihn
/// hält. Eigene Routine: Die anonyme Methode hält nur ihre Parameter.</summary>
function LoadWorker(AOwner: TAtlasIdeIssueDevelopment; const AKeep: IInterface; const AJob: TLoadJob): TProc;
var
  mJob: TLoadJob;
  mKeep: IInterface;
begin
  mJob := AJob;
  mKeep := AKeep;
  Result :=
    procedure
    var
      mResult: TAtlasIssueDevelopment;
    begin
      mResult := TAtlasIssueDevelopment.Empty;
      mResult.Key := mJob.Request.Key;
      // Erst der Tracker: Seine verknüpften Branches (#2138) zählen in der Versionsverwaltung mit.
      CollectTracker(mJob, mResult);
      mJob.Request.Linked := mResult.Tracker.LinkedBranches;
      CollectVcs(mJob, mResult);
      mJob.Transport := nil;
      mJob.Provider := nil;
      if TAtlasShutdown.Signalled then
      begin
        Exit;
      end;
      TAtlasMainThread.Queue(TAtlasFeature.Tracker,
        procedure
        begin
          if mKeep <> nil then
          begin
            AOwner.Loaded(mJob.Generation, mJob.Project = '', mResult);
          end;
        end);
    end;
end;

/// <summary>Server, zu denen ein Pull Request aus der Antwort des Trackers führen darf; im Hauptthread, denn der Haken
/// liest Einstellungen und Auswahl.</summary>
function LinkServers(const AHooks: TAtlasIssueDevelopmentHooks; const ATarget: TAtlasTrackerTarget): TArray<string>;
var
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  mTargets := nil;
  if Assigned(AHooks.Targets) then
  begin
    mTargets := AHooks.Targets();
  end;
  Result := TAtlasTrackerPullLinks.Servers(ATarget, mTargets);
end;

procedure TAtlasIdeIssueDevelopment.Load(AForce: Boolean);
var
  mView: IAtlasIssueDevelopmentView;
  mCached: TAtlasIssueDevelopment;
  mJob: TLoadJob;
begin
  if not FStarted or not FHasCurrent or not Active then
  begin
    Exit;
  end;
  mView := View;
  if mView = nil then
  begin
    Exit;
  end;
  if not AForce and FCache.Get(FTarget, FKey, mCached) then
  begin
    Show(mCached);
    Exit;
  end;
  // Eine Suche zur Zeit: die laufende verfällt (Generation), der Tracker bricht ab.
  Cancel;
  FWorkers.Release(False);
  Inc(FGeneration);
  FShown := True;
  mJob := Default(TLoadJob);
  mJob.Vcs := TAtlasTrackerVcs.Create(FEnvironment.Views);
  mJob.Generation := FGeneration;
  mJob.Project := ProjectFile;
  mJob.Folder := TAtlasIdeTrackerWorkingCopies.FolderOf(mJob.Project);
  mJob.Target := FTarget;
  mJob.Servers := LinkServers(FHooks, FTarget);
  mJob.Request := TAtlasIssueDevelopmentRequest.Create(FTarget.Provider, FTarget.Project, FKey,
    TAtlasIssueDevelopmentPlan.Bases(TAtlasSettings.Current.IssuesBranchBase), GroupProjects);
  mJob.Request.SvnBase := TAtlasIssueDevelopmentPlan.SvnBase(TAtlasSettings.Current.IssuesBranchBase);
  mJob.Request.Svn := mJob.Vcs.Dialogs.SvnOptions(mJob.Project);
  FForce := False;
  mView.ShowLoading;
  // Der Transport entsteht hier, damit „Abbrechen“ ihn erreicht; er liest das Token ohne Dialog.
  if Assigned(FHooks.Provider) then
  begin
    mJob.Provider := FHooks.Provider(FTarget);
  end;
  if (mJob.Provider <> nil) and Assigned(FHooks.Transport) then
  begin
    mJob.Transport := FHooks.Transport(mJob.Provider, FTarget);
  end;
  if not Supports(mJob.Transport, IAtlasCiCancel, FCancel) then
  begin
    FCancel := nil;
  end;
  // Ohne Ergebnis aus dem Thread weiter: Der Vorgänger kann noch laufen und verfällt (Generation).
  FWorkers.Start(TThread.CreateAnonymousThread(LoadWorker(Self, Self, mJob)));
end;

procedure TAtlasIdeIssueDevelopment.Show(const ADevelopment: TAtlasIssueDevelopment);
var
  mView: IAtlasIssueDevelopmentView;
begin
  mView := View;
  if mView = nil then
  begin
    Exit;
  end;
  FShown := True;
  mView.ShowDevelopment(ADevelopment, TrackerNote(ADevelopment), '');
end;

procedure TAtlasIdeIssueDevelopment.Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mView: IAtlasIssueView;
begin
  if TAtlasIssueDevelopmentPlan.SameIssue(FHasCurrent, FTarget, FKey, ATarget, AKey) then
  begin
    Exit;
  end;
  FTarget := ATarget;
  FKey := AKey;
  FHasCurrent := True;
  FShown := False;
  Inc(FGeneration);
  FForce := False;
  if not Assigned(FHooks.View) then
  begin
    Exit;
  end;
  mView := FHooks.View();
  if mView = nil then
  begin
    Exit;
  end;
  // Schalter erst beim nächsten Issue: Der Reiter verschwindet nicht unter der Maus.
  mView.SetFlag(TAtlasIssueFlag.Development, Active);
  if mView.ActiveTab = TAtlasIssueTab.Development then
  begin
    Load(False);
  end;
end;

procedure TAtlasIdeIssueDevelopment.Shown;
begin
  if FHasCurrent and not FShown then
  begin
    Load(FForce);
  end;
end;

procedure TAtlasIdeIssueDevelopment.Refresh;
var
  mView: IAtlasIssueView;
begin
  if not FHasCurrent then
  begin
    Exit;
  end;
  FShown := False;
  FForce := True;
  if not Assigned(FHooks.View) then
  begin
    Exit;
  end;
  mView := FHooks.View();
  if (mView <> nil) and (mView.ActiveTab = TAtlasIssueTab.Development) then
  begin
    Load(True);
  end;
end;

procedure TAtlasIdeIssueDevelopment.Cancel;
begin
  TAtlasCiCancels.Cancel(FCancel);
end;

class function TAtlasIdeIssueDevelopment.Active: Boolean;
begin
  Result := TAtlasTrackerIssuesSettings.Current.IssuesPreviewDevelopment;
end;

function TAtlasIdeIssueDevelopment.GroupProjects: TArray<TAtlasIssueProject>;
var
  mServices: TAtlasTrackerServices;
begin
  Result := nil;
  mServices := FEnvironment.Views.Services;
  if Assigned(mServices.GroupProjects) then
  begin
    Result := mServices.GroupProjects();
  end;
end;

class function TAtlasIdeIssueDevelopment.ReadContent(const AHistory: IAtlasVcsHistory; const ARevision: string;
  const AFile: TAtlasVcsLogFile; ABefore: Boolean; out AText: string): TAtlasVcsOutcome;
var
  mBytes: TBytes;
begin
  AText := '';
  Result := AHistory.ContentOf(ARevision, AFile, ABefore, mBytes);
  if (Result = TAtlasVcsOutcome.Ok) and (Length(mBytes) > 0) then
  begin
    AText := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>Inhalt einer Datei von ARevision aus AHistory; eigene Routine, damit die Methodenreferenz nur diese
/// Werte hält.</summary>
function ContentOf(const AHistory: IAtlasVcsHistory; const ARevision: string): TAtlasIssueDevContent;
var
  mHistory: IAtlasVcsHistory;
  mRevision: string;
begin
  mHistory := AHistory;
  mRevision := ARevision;
  Result :=
    function(const AFile: TAtlasVcsLogFile; ABefore: Boolean; out AText: string): TAtlasVcsOutcome
    begin
      Result := TAtlasIdeIssueDevelopment.ReadContent(mHistory, mRevision, AFile, ABefore, AText);
    end;
end;

class function TAtlasIdeIssueDevelopment.CommitDiff(const AHistory: IAtlasVcsHistory;
  const AEntry: TAtlasVcsLogEntry; out AFiles: TArray<TAtlasIssueFileDiff>): TAtlasVcsOutcome;
begin
  Result := TAtlasIssueDevelopmentPlan.CommitDiff(AEntry, ContentOf(AHistory, AEntry.Revision), AFiles);
end;

end.
