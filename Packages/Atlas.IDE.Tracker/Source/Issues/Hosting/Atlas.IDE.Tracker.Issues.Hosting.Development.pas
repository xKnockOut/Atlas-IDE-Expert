unit Atlas.IDE.Tracker.Issues.Hosting.Development;

// Reiter „Entwicklung“ im Fenster „Atlas-Issue“ (#1269): Steuerung zwischen
// TAtlasIssueDevelopmentView und Versionsverwaltung bzw. Tracker.
// - Gesucht wird erst, wenn der Reiter sichtbar ist (bzw. beim Wechsel des
//   Issues mit sichtbarem Reiter), im Hintergrund: Log, Branches und Abstand
//   aus der Arbeitskopie des aktuellen Projekts (TAtlasIdeVcs.ForFolder),
//   dazu Pull Requests bzw. VCS-Änderungen vom Tracker. Ergebnis je Tracker
//   und Kennung im Speicher; „Aktualisieren“ fragt neu.
// - Klick auf einen Commit: Diff der Dateien (vorher/nachher) im Diff-Fenster
//   von Atlas; Doppelklick: erste geänderte Unit an der ersten geänderten
//   Zeile öffnen. Klick auf eine Unit öffnet sie.
// - „Wechseln“: mit lokalen Änderungen erst fragen; danach neu suchen.
// - issues.preview.development aus: Reiter fehlt, nichts wird abgefragt.
// - Eine Suche zur Zeit: Ein neuer Wunsch zählt, ältere Ergebnisse verfallen
//   (Generation); die Abfrage beim Tracker bricht „Abbrechen“ ab.
// - Protokoll anonym: nur Ergebnis, nie Kennung, Branch oder Pfad.

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Development,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Tracker.Issues.Hosting.DevelopmentView,
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame,
  Atlas.Plugin.Diagnostics.WorkerSlot;

type
  TAtlasIssueDevelopmentProviderHook = reference to function(const ATarget: TAtlasTrackerTarget):
    IAtlasTrackerProvider;
  /// <summary>Transport mit dem Token aus dem Anmeldespeicher, ohne Dialog; nil ohne Token.</summary>
  TAtlasIssueDevelopmentTransportHook = reference to function(const AProvider: IAtlasTrackerProvider;
    const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;

  TAtlasIssueDevelopmentHooks = record
    Provider: TAtlasIssueDevelopmentProviderHook;
    Transport: TAtlasIssueDevelopmentTransportHook;
    /// <summary>Projektdatei des aktuellen Projekts ('' ohne).</summary>
    Project: TFunc<string>;
    /// <summary>Seite im Browser öffnen (prüft die Adresse).</summary>
    Browse: TProc<string>;
    /// <summary>Frame des Fensters „Atlas-Issue“, falls angelegt.</summary>
    Frame: TFunc<TAtlasIssueFrame>;
  end;

  TAtlasIdeIssueDevelopment = class(TInterfacedObject)
  public const
    /// <summary>Zeitgrenze je Aufruf von git bzw. svn.</summary>
    cVcsTimeoutMs = 10000;
    /// <summary>Zeitgrenze für den Tracker.</summary>
    cTrackerTimeoutMs = 10000;
  private
    FHooks: TAtlasIssueDevelopmentHooks;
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
    function View: TAtlasIssueDevelopmentView;
    function ProjectFile: string;
    procedure Load(AForce: Boolean);
    procedure Loaded(AGeneration: Integer; ANoProject: Boolean; const ADevelopment: TAtlasIssueDevelopment);
    procedure Show(const ADevelopment: TAtlasIssueDevelopment);
    procedure Notice(const AText: string);
    procedure ShowDiff(const AEntry: TAtlasVcsLogEntry);
    procedure DiffLoaded(const AEntry: TAtlasVcsLogEntry; AOutcome: TAtlasVcsOutcome;
      const AFiles: TArray<TAtlasIssueFileDiff>);
    procedure OpenCommit(const AEntry: TAtlasVcsLogEntry);
    procedure OpenUnit(const AUnit: TAtlasIssueUnit);
    procedure SwitchBranch(const ABranch: TAtlasIssueBranch);
    procedure SwitchChecked(const ABranch: TAtlasIssueBranch; AChanges: Integer);
    procedure Switched(const ABranch: TAtlasIssueBranch; AOutcome: TAtlasVcsOutcome);
  public
    constructor Create(const AHooks: TAtlasIssueDevelopmentHooks);
    destructor Destroy; override;
    procedure Start;
    /// <summary>Abbrechen und kurz warten; danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Frame des Fensters anbinden (Schalter, Ereignisse der Ansicht).</summary>
    procedure Wire(AFrame: TAtlasIssueFrame);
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
    /// <summary>Projekte der Projektgruppe mit ihren Dateien (Hauptthread).</summary>
    class function GroupProjects: TArray<TAtlasIssueProject>; static;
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
  Atlas.IDE.Tracker.Issues.Hosting.IssueFrame.Types,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.DevelopmentPlan,
  Atlas.IDE.Tracker.Issues.Preview,
  ToolsAPI,
  System.DateUtils,
  System.UITypes,
  Vcl.Dialogs,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tracker.Issues.Hosting.Issue.Strings,
  Atlas.IDE.Tracker.Issues.Hosting.Development.Strings,
  Atlas.Vcl.Forms.DiffView,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Tracker.Issues.WorkingCopies,
  Atlas.IDE.Tracker.Issues.IssueMessages;

{ TAtlasIdeIssueDevelopment }

constructor TAtlasIdeIssueDevelopment.Create(const AHooks: TAtlasIssueDevelopmentHooks);
begin
  inherited Create;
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

function TAtlasIdeIssueDevelopment.View: TAtlasIssueDevelopmentView;
var
  mFrame: TAtlasIssueFrame;
begin
  Result := nil;
  if not Assigned(FHooks.Frame) then
  begin
    Exit;
  end;
  mFrame := FHooks.Frame();
  if mFrame <> nil then
  begin
    Result := mFrame.Parts.Development;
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
  mFrame: TAtlasIssueFrame;
begin
  if not Assigned(FHooks.Frame) then
  begin
    Exit;
  end;
  mFrame := FHooks.Frame();
  if mFrame <> nil then
  begin
    mFrame.ShowError(AText, TAtlasIssueFix.None);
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
begin
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') then
  begin
    Exit;
  end;
  mEntry := AEntry;
  mOutcome := TAtlasVcsOutcome.Failed;
  mKeep := Self;
  mOwner := Self;
  TAtlasIdeVcs.Run(
    procedure
    var
      mHistory: IAtlasVcsHistory;
    begin
      if Supports(TAtlasIdeVcs.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsHistory, mHistory) then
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
begin
  mShort := TAtlasIssueDevelopmentPlan.ShortRevision(AEntry.Revision);
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    Notice(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevDiffFailed, [mShort, AtlasVcsOutcomeName(AOutcome)]));
    Exit;
  end;
  mLines := TAtlasIssueDevelopmentQuery.DiffLines(AFiles);
  if Length(mLines) = 0 then
  begin
    Notice(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevDiffEmpty));
    Exit;
  end;
  TAtlasUndoDiffView.Execute(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevDiffTitle,
    [mShort, AEntry.Summary]), mLines);
end;

procedure TAtlasIdeIssueDevelopment.OpenCommit(const AEntry: TAtlasVcsLogEntry);
var
  mFolder: string;
  mEntry: TAtlasVcsLogEntry;
  mFile: TAtlasVcsLogFile;
  mLine: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
begin
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') then
  begin
    Exit;
  end;
  if not TAtlasIssueDevelopmentQuery.OpenTarget(AEntry, mFile) then
  begin
    Notice(TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevDiffEmpty));
    Exit;
  end;
  if not FileExists(mFile.Path) then
  begin
    Notice(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevUnitMissing, [ExtractFileName(mFile.Path)]));
    Exit;
  end;
  mEntry := AEntry;
  mLine := 1;
  mKeep := Self;
  mOwner := Self;
  // Die Zeile kommt aus dem Commit; heute kann sie verschoben sein, die Stelle stimmt dann ungefähr.
  if not TAtlasIdeVcs.Run(
    procedure
    var
      mHistory: IAtlasVcsHistory;
      mBefore, mAfter: string;
    begin
      if Supports(TAtlasIdeVcs.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsHistory, mHistory) and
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
    Notice(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevUnitMissing, [ExtractFileName(AUnit.Path)]));
    Exit;
  end;
  TAtlasIdeNavigation.GoToLocation(AUnit.Path, 0, 0);
end;

procedure TAtlasIdeIssueDevelopment.SwitchBranch(const ABranch: TAtlasIssueBranch);
var
  mFolder: string;
  mBranch: TAtlasIssueBranch;
  mChanges: Integer;
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
begin
  mFolder := TAtlasIdeTrackerWorkingCopies.FolderOf(ProjectFile);
  if not FStarted or (mFolder = '') or ABranch.Current then
  begin
    Exit;
  end;
  mBranch := ABranch;
  mChanges := 0;
  mKeep := Self;
  mOwner := Self;
  // Erst zählen, was lokal geändert ist; gefragt wird im Hauptthread.
  TAtlasIdeVcs.Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mList: TArray<TAtlasVcsChange>;
    begin
      mVcs := TAtlasIdeVcs.ForFolder(mFolder, cVcsTimeoutMs);
      if (mVcs <> nil) and (mVcs.Changes(mList) = TAtlasVcsOutcome.Ok) then
      begin
        mChanges := Length(mList);
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and mOwner.FStarted then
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
begin
  if TAtlasIssueDevelopmentPlan.AsksSwitch(AChanges) and
    (MessageDlg(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevSwitchAsk,
    [AChanges, ABranch.Name]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then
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
  TAtlasIdeVcs.Run(
    procedure
    var
      mBranching: IAtlasVcsBranching;
    begin
      if Supports(TAtlasIdeVcs.ForFolder(mFolder, cVcsTimeoutMs), IAtlasVcsBranching, mBranching) then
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
    Notice(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevSwitchFailed,
      [ABranch.Name, AtlasVcsOutcomeName(AOutcome)]));
    Exit;
  end;
  Notice(TAtlasIssueDevStrings.Fmt(TAtlasIssueDevTextId.IssueDevSwitched, [ABranch.Name]));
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

procedure TAtlasIdeIssueDevelopment.Wire(AFrame: TAtlasIssueFrame);
var
  mKeep: IInterface;
  mOwner: TAtlasIdeIssueDevelopment;
  mEvents: TAtlasIssueFrameEvents;
begin
  mKeep := Self;
  mOwner := Self;
  AFrame.SetFlag(TAtlasIssueFlag.Development, Active);
  mEvents := AFrame.Events;
  mEvents.DevelopmentShown :=
    procedure
    begin
      if mKeep <> nil then
      begin
        mOwner.Shown;
      end;
    end;
  AFrame.Events := mEvents;
  AFrame.Parts.Development.Events := DevelopmentEvents(Self, mKeep);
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
      Result := TAtlasIssueStrings.Text(TAtlasIssueTextId.IssuePreviewErrorConfig);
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
  mView: TAtlasIssueDevelopmentView;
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
        TAtlasIssueDevStrings.Text(TAtlasIssueDevTextId.IssueDevNoProject));
    end;
    Exit;
  end;
  FCache.Put(FTarget, mDevelopment);
  Show(mDevelopment);
end;

type
  /// <summary>Eine Suche, wie sie in den Hintergrund geht.</summary>
  TLoadJob = record
    Generation: Integer;
    Project: string;
    /// <summary>Haupt-Arbeitskopie (#1926), im Hauptthread bestimmt.</summary>
    Folder: string;
    Request: TAtlasIssueDevelopmentRequest;
    Target: TAtlasTrackerTarget;
    Provider: IAtlasTrackerProvider;
    Transport: IAtlasCiTransport;
  end;

/// <summary>Branches und Commits aus der Versionsverwaltung des Projektordners (ohne Projekt keine).</summary>
procedure CollectVcs(const AJob: TLoadJob; var AResult: TAtlasIssueDevelopment);
begin
  try
    if AJob.Project <> '' then
    begin
      TAtlasIssueDevelopmentQuery.Collect(TAtlasIdeVcs.ForFolder(AJob.Folder,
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
  mDevelopment: TAtlasTrackerDevelopment;
  mError: TAtlasCiFetchError;
begin
  AResult.TrackerError := TAtlasIssueDevelopmentPlan.Unreachable(AJob.Provider <> nil, AJob.Transport <> nil);
  if AResult.TrackerError <> TAtlasCiFetchError.None then
  begin
    Exit;
  end;
  try
    AResult.TrackerLoaded := AJob.Provider.Development(AJob.Target, AJob.Transport, AJob.Request.Key,
      TAtlasIdeIssueDevelopment.cTrackerTimeoutMs, mDevelopment, mError);
    if AResult.TrackerLoaded then
    begin
      AResult.Tracker := mDevelopment;
    end
    else
    begin
      AResult.TrackerError := mError;
    end;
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

procedure TAtlasIdeIssueDevelopment.Load(AForce: Boolean);
var
  mView: TAtlasIssueDevelopmentView;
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
  mJob.Generation := FGeneration;
  mJob.Project := ProjectFile;
  mJob.Folder := TAtlasIdeTrackerWorkingCopies.FolderOf(mJob.Project);
  mJob.Target := FTarget;
  mJob.Request := TAtlasIssueDevelopmentRequest.Create(FTarget.Provider, FTarget.Project, FKey,
    TAtlasIssueDevelopmentPlan.Bases(TAtlasSettings.Current.IssuesBranchBase), GroupProjects);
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
  mView: TAtlasIssueDevelopmentView;
begin
  mView := View;
  if mView = nil then
  begin
    Exit;
  end;
  FShown := True;
  mView.ShowDevelopment(ADevelopment, TrackerNote(ADevelopment));
end;

procedure TAtlasIdeIssueDevelopment.Select(const ATarget: TAtlasTrackerTarget; const AKey: string);
var
  mFrame: TAtlasIssueFrame;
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
  if not Assigned(FHooks.Frame) then
  begin
    Exit;
  end;
  mFrame := FHooks.Frame();
  if mFrame = nil then
  begin
    Exit;
  end;
  // Schalter erst beim nächsten Issue: Der Reiter verschwindet nicht unter der Maus.
  mFrame.SetFlag(TAtlasIssueFlag.Development, Active);
  if mFrame.DevelopmentActive then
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
  mFrame: TAtlasIssueFrame;
begin
  if not FHasCurrent then
  begin
    Exit;
  end;
  FShown := False;
  FForce := True;
  if not Assigned(FHooks.Frame) then
  begin
    Exit;
  end;
  mFrame := FHooks.Frame();
  if (mFrame <> nil) and mFrame.DevelopmentActive then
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
  Result := TAtlasSettings.Current.IssuesPreviewDevelopment;
end;

class function TAtlasIdeIssueDevelopment.GroupProjects: TArray<TAtlasIssueProject>;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mProject: IOTAProject;
  mIndex, mModule: Integer;
  mFiles: TArray<string>;
  mName: string;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if mGroup = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    mProject := mGroup.Projects[mIndex];
    if mProject = nil then
    begin
      Continue;
    end;
    // Module samt Projektquelltext (.dpr bzw. .dpk); Formulare kommen über die .pas dazu.
    mFiles := nil;
    for mModule := 0 to mProject.GetModuleCount - 1 do
    begin
      mName := mProject.GetModule(mModule).FileName;
      if mName <> '' then
      begin
        mFiles := mFiles + [mName];
      end;
    end;
    Result := Result + [TAtlasIssueProject.Create(mProject.FileName, mFiles)];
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
