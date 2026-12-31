/// <summary>Ablauf der Merge-Risiken in der IDE: Ziel bestimmen, prüfen, melden bzw. Leiste zeigen, zusammenführen.
/// </summary>
/// <remarks>
/// Ablauf der Merge-Risiken (#3637), nur im Hauptthread; Git und Server laufen über IAtlasVcsService.Run im
/// Hintergrund.
/// - Check („Merge-Risiken prüfen“): holt den Hauptbranch, prüft und meldet das Ergebnis; bei Risiken dazu die
///   Leiste.
/// - Merge („Hauptbranch zusammenführen“): wie Check, führt einen sauberen Branch aber gleich zusammen. Mit
///   vcs.mergeRisks aus ohne Prüfung.
/// - IssueEnded: prüft nach dem Beenden eines Issues von selbst, ohne Abruf vom Server, und schweigt, wenn es
///   nichts zu prüfen gibt.
/// Es läuft immer nur ein Auftrag; ein Befehl löst eine Prüfung ab, die von selbst begann. Stehen Branch oder
/// Hauptbranch beim Zusammenführen woanders als bei der Prüfung, beginnt Atlas neu, aber nur für denselben Branch:
/// Eine ältere Leiste führt nie in einen anderen zusammen. Stop beendet alles: Ergebnisse, die danach
/// kommen, verfallen (Regel 3), und der AtlasServer.exe einer laufenden oder abgelösten Prüfung endet.
/// Meldungen und Leiste zeigt IAtlasMergeRisksDisplay in der Sprache des Benutzers.
/// Protokoll anonym: Zustand und Anzahl, nie Branch oder Pfad.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Providers.Flow;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract.Flow;

type
  /// <summary>Merge-Risiken prüfen und den Hauptbranch zusammenführen.</summary>
  TAtlasMergeRisksFlow = class(TInterfacedObject, IAtlasMergeRisksFlow)
  public const
    /// <summary>Mindest-Zeitlimit für Aufrufe von Git beim Bestimmen des Ziels (mit Abruf vom Server).</summary>
    cTargetTimeoutMs = 60000;
    /// <summary>Mindest-Zeitlimit für Aufrufe von Git beim Zusammenführen.</summary>
    cMergeTimeoutMs = 600000;
  private type
    /// <summary>Ein Auftrag vom Auslöser bis zum Ergebnis.</summary>
    TJob = record
      /// <summary>Was ihn ausgelöst hat.</summary>
      Trigger: TAtlasMergeRiskTrigger;
      /// <summary>Projektdatei; ihr Ordner bestimmt die Arbeitskopie.</summary>
      Project: string;
      /// <summary>Projektgruppe des Projekts; '' ohne.</summary>
      Group: string;
      /// <summary>Gewünschter Branch; '' = der ausgecheckte.</summary>
      Branch: string;
      /// <summary>Ziel, sobald bestimmt.</summary>
      Target: TAtlasVcsMergeTarget;
      /// <summary>Ergebnis der Prüfung.</summary>
      Report: TAtlasMergeRiskReport;
    end;
    /// <summary>Nummer des laufenden Auftrags; Arbeiten im Hintergrund halten sie über den Ablauf hinaus fest.
    /// </summary>
    TRuns = class(TInterfacedObject)
    private
      FCurrent: Integer;
    public
      /// <summary>Wechselt mit jedem Auftrag und beim Beenden.</summary>
      property Current: Integer read FCurrent write FCurrent;
    end;
  private
    FServices: TAtlasMergeRisksServices;
    FBusy: Boolean;
    FRuns: TRuns;
    /// <summary>Hält FRuns am Leben.</summary>
    FRunsRef: IInterface;
    /// <summary>Was den laufenden Auftrag ausgelöst hat; gilt nur mit FBusy.</summary>
    FTrigger: TAtlasMergeRiskTrigger;
    /// <summary>Ist vcs.mergeRisks an?</summary>
    function CheckWanted: Boolean;
    /// <summary>Zeitlimit für Git: mindestens AMinimumMs (#765).</summary>
    function TimeoutOf(AMinimumMs: Cardinal): Cardinal;
    /// <summary>Neuer Auftrag; das Ziel gilt bis zum Ergebnis als nicht lesbar.</summary>
    function NewJob(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string): TJob;
    /// <summary>Anfrage an den Server zu AJob.</summary>
    function RequestOf(const AJob: TJob): TAtlasMergeRiskRequest;
    /// <summary>Gibt es im Editor ungespeicherte Dateien unter ARoot? Git würde sie auf der Platte ändern.</summary>
    function UnsavedIn(const ARoot: string): Boolean;
    /// <summary>Entfernt die Leiste, falls es eine gibt.</summary>
    procedure HideBar;
    /// <summary>AWork im Hintergrund, danach ADone, sofern der Auftrag noch der laufende ist.</summary>
    procedure Launch(const AWork, ADone: TProc);
    /// <summary>Läuft ein Auftrag, den ATrigger nicht ablösen darf?</summary>
    function Occupied(ATrigger: TAtlasMergeRiskTrigger): Boolean;
    /// <summary>Beginnt einen Auftrag: Ziel bestimmen.</summary>
    procedure Start(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string);
    /// <summary>Das Ziel steht fest: prüfen, mit vcs.mergeRisks aus gleich zusammenführen oder sagen, was fehlt.
    /// </summary>
    procedure Found(const AJob: TJob);
    /// <summary>Startet die Prüfung auf dem Server.</summary>
    procedure StartCheck(const AJob: TJob);
    /// <summary>Die Prüfung ist fertig: melden, Leiste oder zusammenführen.</summary>
    procedure Checked(const AJob: TJob);
    /// <summary>Startet das Zusammenführen.</summary>
    procedure StartMerge(const AJob: TJob);
    /// <summary>Zusammengeführt oder nicht: melden und bei bewegten Branches neu beginnen.</summary>
    procedure Finished(const AJob: TJob; AOutcome: TAtlasVcsMergeOutcome);
    /// <summary>Klick auf AButton der Leiste zu AJob.</summary>
    procedure Pressed(const AJob: TJob; AButton: TAtlasMergeRiskButton);
  public
    /// <summary>Ablauf mit den Diensten AServices.</summary>
    constructor Create(const AServices: TAtlasMergeRisksServices);
    /// <summary>Beendet den Ablauf wie Stop.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Check(const AProject, ABranch: string);
    /// <inheritdoc/>
    procedure Merge(const AProject: string);
    /// <inheritdoc/>
    procedure IssueEnded(const AProject: string);
    /// <inheritdoc/>
    procedure RefreshBar;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure Stop;
  end;

implementation

uses
  System.TypInfo,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Language,
  Atlas.VersionControl.Repository.BranchPlan;

{ TAtlasMergeRisksFlow }

constructor TAtlasMergeRisksFlow.Create(const AServices: TAtlasMergeRisksServices);
begin
  inherited Create;
  FRuns := TRuns.Create;
  FRunsRef := FRuns;
  FServices := AServices;
end;

destructor TAtlasMergeRisksFlow.Destroy;
begin
  Stop;
  inherited Destroy;
end;

procedure TAtlasMergeRisksFlow.Stop;
begin
  HideBar;
  FRuns.Current := FRuns.Current + 1;
  FBusy := False;
  FServices := Default(TAtlasMergeRisksServices);
end;

function TAtlasMergeRisksFlow.CheckWanted: Boolean;
begin
  Result := Assigned(FServices.Enabled) and FServices.Enabled();
end;

function TAtlasMergeRisksFlow.TimeoutOf(AMinimumMs: Cardinal): Cardinal;
begin
  Result := AMinimumMs;
  if Assigned(FServices.AtLeast) then
  begin
    Result := FServices.AtLeast(AMinimumMs);
  end;
end;

function TAtlasMergeRisksFlow.NewJob(ATrigger: TAtlasMergeRiskTrigger; const AProject,
  ABranch: string): TJob;
begin
  Result := Default(TJob);
  Result.Trigger := ATrigger;
  Result.Project := AProject;
  Result.Branch := ABranch;
  if Assigned(FServices.GroupOf) then
  begin
    Result.Group := FServices.GroupOf(AProject);
  end;
  Result.Target := TAtlasVcsMergeTarget.Empty;
  Result.Target.State := TAtlasVcsMergeState.Failed;
end;

function TAtlasMergeRisksFlow.RequestOf(const AJob: TJob): TAtlasMergeRiskRequest;
begin
  Result := Default(TAtlasMergeRiskRequest);
  if Assigned(FServices.ServerFile) then
  begin
    Result.Server := FServices.ServerFile();
  end;
  Result.Project := AJob.Project;
  Result.Group := AJob.Group;
  Result.Language := TAtlasTextLanguage.Code;
  Result.Target := AJob.Target;
end;

function TAtlasMergeRisksFlow.UnsavedIn(const ARoot: string): Boolean;
begin
  Result := Assigned(FServices.UnsavedFiles) and
    TAtlasVcsBranchPlan.AnyInFolder(FServices.UnsavedFiles(), ARoot);
end;

procedure TAtlasMergeRisksFlow.HideBar;
begin
  if FServices.Display <> nil then
  begin
    FServices.Display.HideBar;
  end;
end;

procedure TAtlasMergeRisksFlow.Launch(const AWork, ADone: TProc);
var
  mRun: Integer;
  mRuns: TRuns;
  mRunsRef: IInterface;
  mDone: TProc;
begin
  mRuns := FRuns;
  mRunsRef := FRunsRef;
  mRun := mRuns.Current;
  mDone := ADone;
  FBusy := True;
  if not FServices.Vcs.Run(AWork,
    procedure
    begin
      // mRunsRef hält die Nummer, auch wenn der Ablauf inzwischen freigegeben ist.
      if (mRunsRef <> nil) and (mRun = mRuns.Current) then
      begin
        FBusy := False;
        mDone();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

procedure TAtlasMergeRisksFlow.Check(const AProject, ABranch: string);
begin
  Start(TAtlasMergeRiskTrigger.Check, AProject, ABranch);
end;

procedure TAtlasMergeRisksFlow.Merge(const AProject: string);
begin
  Start(TAtlasMergeRiskTrigger.Merge, AProject, '');
end;

procedure TAtlasMergeRisksFlow.IssueEnded(const AProject: string);
begin
  if not FBusy and CheckWanted then
  begin
    Start(TAtlasMergeRiskTrigger.IssueEnded, AProject, '');
  end;
end;

procedure TAtlasMergeRisksFlow.RefreshBar;
begin
  if FServices.Display <> nil then
  begin
    FServices.Display.RefreshBar;
  end;
end;

procedure TAtlasMergeRisksFlow.ApplySettings;
begin
  if not CheckWanted then
  begin
    HideBar;
  end;
end;

function TAtlasMergeRisksFlow.Occupied(ATrigger: TAtlasMergeRiskTrigger): Boolean;
begin
  Result := FBusy and ((FTrigger <> TAtlasMergeRiskTrigger.IssueEnded) or
    (ATrigger = TAtlasMergeRiskTrigger.IssueEnded));
end;

procedure TAtlasMergeRisksFlow.Start(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string);
var
  mJob: TJob;
  mServices: TAtlasMergeRisksServices;
  mMainBranch: string;
  mTimeoutMs: Cardinal;
begin
  if (FServices.Vcs = nil) or (FServices.Plan = nil) or (AProject = '') then
  begin
    Exit;
  end;
  if Occupied(ATrigger) then
  begin
    FServices.Display.TellBusy;
    Exit;
  end;
  HideBar;
  // Das Ergebnis eines abgelösten Auftrags verfällt.
  FRuns.Current := FRuns.Current + 1;
  FTrigger := ATrigger;
  mJob := NewJob(ATrigger, AProject, ABranch);
  mServices := FServices;
  mMainBranch := FServices.Vcs.MainBranchOf(AProject, mJob.Group);
  mTimeoutMs := TimeoutOf(cTargetTimeoutMs);
  Launch(
    procedure
    begin
      mJob.Target := mServices.Plan.TargetOf(mServices.Vcs.ForFolder(ExtractFileDir(mJob.Project), mTimeoutMs),
        mJob.Branch, mMainBranch, mJob.Trigger <> TAtlasMergeRiskTrigger.IssueEnded);
    end,
    procedure
    begin
      Found(mJob);
    end);
end;

procedure TAtlasMergeRisksFlow.Found(const AJob: TJob);
begin
  if (AJob.Trigger = TAtlasMergeRiskTrigger.Merge) and (AJob.Target.Branch <> '') and not AJob.Target.CheckedOut then
  begin
    // Vor dem Zustand: Gibt es den Branch gar nicht mehr, ist sein Commit nicht lesbar.
    FServices.Display.TellOtherBranch(AJob.Target);
  end
  else if AJob.Target.State <> TAtlasVcsMergeState.Ready then
  begin
    if AJob.Trigger <> TAtlasMergeRiskTrigger.IssueEnded then
    begin
      TAtlasGuard.Log('Merge risks: no target, ' + AtlasVcsOutcomeName(AJob.Target.Reason));
      FServices.Display.TellNoTarget(AJob.Target);
    end;
  end
  else if (AJob.Trigger = TAtlasMergeRiskTrigger.Merge) and not CheckWanted then
  begin
    StartMerge(AJob);
  end
  else
  begin
    StartCheck(AJob);
  end;
end;

procedure TAtlasMergeRisksFlow.StartCheck(const AJob: TJob);
var
  mJob: TJob;
  mServices: TAtlasMergeRisksServices;
  mRequest: TAtlasMergeRiskRequest;
  mRun: Integer;
  mRuns: TRuns;
  mRunsRef: IInterface;
begin
  if AJob.Trigger <> TAtlasMergeRiskTrigger.IssueEnded then
  begin
    FServices.Display.TellRunning(AJob.Target);
  end;
  mJob := AJob;
  mJob.Report := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, '');
  mServices := FServices;
  mRequest := RequestOf(AJob);
  mRuns := FRuns;
  mRunsRef := FRunsRef;
  mRun := mRuns.Current;
  Launch(
    procedure
    begin
      // Abgelöst oder beendet: AtlasServer.exe rechnet nicht weiter für ein Ergebnis, das verfällt.
      mJob.Report := mServices.Plan.Check(mServices.NewRunner(
        function: Boolean
        begin
          Result := (mRunsRef <> nil) and (mRun <> mRuns.Current);
        end), mRequest);
    end,
    procedure
    begin
      Checked(mJob);
    end);
end;

procedure TAtlasMergeRisksFlow.Checked(const AJob: TJob);
var
  mJob: TJob;
begin
  TAtlasGuard.Log(Format('Merge risks: %s, conflicts %d, findings %d, units %d',
    [GetEnumName(TypeInfo(TAtlasMergeRiskState), Ord(AJob.Report.State)), Length(AJob.Report.Conflicts),
    Length(AJob.Report.Findings), AJob.Report.CheckedUnits]));
  case FServices.Plan.Next(AJob.Trigger, AJob.Target, AJob.Report) of
    TAtlasMergeRiskNext.Report:
      FServices.Display.TellReport(AJob.Target, AJob.Report);
    TAtlasMergeRiskNext.Merge:
      StartMerge(AJob);
    TAtlasMergeRiskNext.Bar:
      begin
        mJob := AJob;
        FServices.Display.ShowBar(AJob.Target, AJob.Report,
          procedure(AButton: TAtlasMergeRiskButton)
          begin
            Pressed(mJob, AButton);
          end);
      end;
  end;
end;

procedure TAtlasMergeRisksFlow.Pressed(const AJob: TJob; AButton: TAtlasMergeRiskButton);
begin
  case AButton of
    TAtlasMergeRiskButton.Show:
      FServices.Display.ShowResults(AJob.Target, AJob.Report);
    TAtlasMergeRiskButton.Merge:
      StartMerge(AJob);
    TAtlasMergeRiskButton.Close:
      HideBar;
  end;
end;

procedure TAtlasMergeRisksFlow.StartMerge(const AJob: TJob);
var
  mJob: TJob;
  mServices: TAtlasMergeRisksServices;
  mTimeoutMs: Cardinal;
  mOutcome: TAtlasVcsMergeOutcome;
begin
  if UnsavedIn(AJob.Target.Root) then
  begin
    // Die Leiste bleibt stehen: nach dem Speichern noch einmal drücken.
    FServices.Display.TellUnsaved;
    Exit;
  end;
  // AJob kann der Leiste gehören, die Hide freigibt.
  mJob := AJob;
  // Auch aus der Leiste einer Prüfung von selbst: Ein laufendes Zusammenführen löst nichts ab.
  FTrigger := TAtlasMergeRiskTrigger.Merge;
  HideBar;
  FServices.Display.TellMerging(mJob.Target);
  mServices := FServices;
  mTimeoutMs := TimeoutOf(cMergeTimeoutMs);
  mOutcome := TAtlasVcsMergeOutcome.Failed;
  Launch(
    procedure
    begin
      mOutcome := mServices.Plan.Merge(mServices.Vcs.ForFolder(mJob.Target.Root, mTimeoutMs), mJob.Target);
    end,
    procedure
    begin
      Finished(mJob, mOutcome);
    end);
end;

procedure TAtlasMergeRisksFlow.Finished(const AJob: TJob; AOutcome: TAtlasVcsMergeOutcome);
begin
  TAtlasGuard.Log('Merge main branch: ' + GetEnumName(TypeInfo(TAtlasVcsMergeOutcome), Ord(AOutcome)));
  FServices.Display.TellOutcome(AJob.Target, AOutcome);
  if (AOutcome = TAtlasVcsMergeOutcome.Merged) and Assigned(FServices.Merged) then
  begin
    FServices.Merged(AJob.Project);
  end;
  if AOutcome = TAtlasVcsMergeOutcome.Moved then
  begin
    Start(TAtlasMergeRiskTrigger.Merge, AJob.Project, AJob.Target.Branch);
  end;
end;

end.
