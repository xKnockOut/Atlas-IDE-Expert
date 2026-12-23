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
/// Eine ältere Leiste führt nie in einen anderen zusammen. Setzen von Services beendet alles: Ergebnisse, die danach
/// kommen, verfallen (Regel 3), und der AtlasServer.exe einer laufenden oder abgelösten Prüfung endet.
/// Protokoll anonym: Zustand und Anzahl, nie Branch oder Pfad.</remarks>
unit Atlas.IDE.VersionControl.MergeRisks.Hosting.Flow;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract;

type
  /// <summary>Ein Auftrag vom Auslöser bis zum Ergebnis.</summary>
  TAtlasMergeRisksJob = record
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

  /// <summary>Merge-Risiken prüfen und den Hauptbranch zusammenführen.</summary>
  TAtlasIdeMergeRisks = class
  public const
    /// <summary>Mindest-Zeitlimit für Aufrufe von Git beim Bestimmen des Ziels (mit Abruf vom Server).</summary>
    cTargetTimeoutMs = 60000;
    /// <summary>Mindest-Zeitlimit für Aufrufe von Git beim Zusammenführen.</summary>
    cMergeTimeoutMs = 600000;
  private
    class var FServices: TAtlasMergeRisksServices;
    class var FBusy: Boolean;
    class var FRun: Integer;
    /// <summary>Was den laufenden Auftrag ausgelöst hat; gilt nur mit FBusy.</summary>
    class var FTrigger: TAtlasMergeRiskTrigger;
    /// <summary>Setzt die Dienste; laufende Aufträge enden ohne Ergebnis, die Leiste verschwindet.</summary>
    class procedure SetServices(const AValue: TAtlasMergeRisksServices); static;
    /// <summary>Meldung in die Meldungsansicht.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Entfernt die Leiste, falls es eine gibt.</summary>
    class procedure HideBar; static;
    /// <summary>AWork im Hintergrund, danach ADone, sofern die Dienste noch dieselben sind.</summary>
    class procedure Launch(const AWork, ADone: TProc); static;
    /// <summary>Läuft ein Auftrag, den ATrigger nicht ablösen darf?</summary>
    class function Occupied(ATrigger: TAtlasMergeRiskTrigger): Boolean; static;
    /// <summary>Beginnt einen Auftrag: Ziel bestimmen.</summary>
    class procedure Start(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string); static;
    /// <summary>Das Ziel steht fest: prüfen, mit vcs.mergeRisks aus gleich zusammenführen oder sagen, was fehlt.
    /// </summary>
    class procedure Found(const AJob: TAtlasMergeRisksJob); static;
    /// <summary>Startet die Prüfung auf dem Server.</summary>
    class procedure StartCheck(const AJob: TAtlasMergeRisksJob); static;
    /// <summary>Die Prüfung ist fertig: melden, Leiste oder zusammenführen.</summary>
    class procedure Checked(const AJob: TAtlasMergeRisksJob); static;
    /// <summary>Startet das Zusammenführen.</summary>
    class procedure StartMerge(const AJob: TAtlasMergeRisksJob); static;
    /// <summary>Zusammengeführt oder nicht: melden und bei bewegten Branches neu beginnen.</summary>
    class procedure Finished(const AJob: TAtlasMergeRisksJob; AOutcome: TAtlasVcsMergeOutcome); static;
    /// <summary>Klick auf AButton der Leiste zu AJob.</summary>
    class procedure Pressed(const AJob: TAtlasMergeRisksJob; AButton: TAtlasMergeRiskButton); static;
  public
    /// <summary>Prüft den ausgecheckten Branch von AProject bzw. ABranch gegen den Hauptbranch und meldet das
    /// Ergebnis.</summary>
    class procedure Check(const AProject, ABranch: string); static;
    /// <summary>Prüft den ausgecheckten Branch von AProject und führt den Hauptbranch zusammen, wenn alles
    /// passt.</summary>
    class procedure Merge(const AProject: string); static;
    /// <summary>Ein Issue in AProject wurde beendet: von selbst prüfen (nur mit vcs.mergeRisks).</summary>
    class procedure IssueEnded(const AProject: string); static;
    /// <summary>Der Editor zeigt eine andere Ansicht oder das Thema hat gewechselt: Leiste neu einordnen.</summary>
    class procedure RefreshBar; static;
    /// <summary>Die Einstellungen haben sich geändert: Mit vcs.mergeRisks aus verschwindet die Leiste.</summary>
    class procedure ApplySettings; static;
    /// <summary>Dienste aus der Shell; leer (Default), solange das Feature nicht läuft.</summary>
    class property Services: TAtlasMergeRisksServices read FServices write SetServices;
  end;

implementation

uses
  System.TypInfo,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Localization.Language,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Texts,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Captions;

/// <summary>Ist vcs.mergeRisks an?</summary>
function CheckWanted: Boolean;
begin
  Result := Assigned(TAtlasIdeMergeRisks.Services.Enabled) and TAtlasIdeMergeRisks.Services.Enabled();
end;

/// <summary>Zeitlimit für Git: mindestens AMinimumMs (#765).</summary>
function TimeoutOf(AMinimumMs: Cardinal): Cardinal;
begin
  Result := AMinimumMs;
  if Assigned(TAtlasIdeMergeRisks.Services.AtLeast) then
  begin
    Result := TAtlasIdeMergeRisks.Services.AtLeast(AMinimumMs);
  end;
end;

/// <summary>Neuer Auftrag; das Ziel gilt bis zum Ergebnis als nicht lesbar.</summary>
function NewJob(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string): TAtlasMergeRisksJob;
begin
  Result := Default(TAtlasMergeRisksJob);
  Result.Trigger := ATrigger;
  Result.Project := AProject;
  Result.Branch := ABranch;
  if Assigned(TAtlasIdeMergeRisks.Services.GroupOf) then
  begin
    Result.Group := TAtlasIdeMergeRisks.Services.GroupOf(AProject);
  end;
  Result.Target := TAtlasVcsMergeTarget.Empty;
  Result.Target.State := TAtlasVcsMergeState.Failed;
end;

/// <summary>Anfrage an den Server zu AJob.</summary>
function RequestOf(const AJob: TAtlasMergeRisksJob): TAtlasMergeRiskRequest;
begin
  Result := Default(TAtlasMergeRiskRequest);
  if Assigned(TAtlasIdeMergeRisks.Services.ServerFile) then
  begin
    Result.Server := TAtlasIdeMergeRisks.Services.ServerFile();
  end;
  Result.Project := AJob.Project;
  Result.Group := AJob.Group;
  Result.Language := TAtlasTextLanguage.Code;
  Result.Target := AJob.Target;
end;

/// <summary>Gibt es im Editor ungespeicherte Dateien unter ARoot? Git würde sie auf der Platte ändern.</summary>
function UnsavedIn(const ARoot: string): Boolean;
begin
  Result := Assigned(TAtlasIdeMergeRisks.Services.UnsavedFiles) and
    TAtlasVcsBranchPlan.AnyInFolder(TAtlasIdeMergeRisks.Services.UnsavedFiles(), ARoot);
end;

{ TAtlasIdeMergeRisks }

class procedure TAtlasIdeMergeRisks.SetServices(const AValue: TAtlasMergeRisksServices);
begin
  HideBar;
  Inc(FRun);
  FBusy := False;
  FServices := AValue;
end;

class procedure TAtlasIdeMergeRisks.Say(const AText: string);
begin
  FServices.Vcs.Report(AText);
end;

class procedure TAtlasIdeMergeRisks.HideBar;
begin
  if FServices.Bar <> nil then
  begin
    FServices.Bar.Hide;
  end;
end;

class procedure TAtlasIdeMergeRisks.Launch(const AWork, ADone: TProc);
var
  mRun: Integer;
  mDone: TProc;
begin
  mRun := FRun;
  mDone := ADone;
  FBusy := True;
  if not FServices.Vcs.Run(AWork,
    procedure
    begin
      if mRun = FRun then
      begin
        FBusy := False;
        mDone();
      end;
    end) then
  begin
    FBusy := False;
  end;
end;

class procedure TAtlasIdeMergeRisks.Check(const AProject, ABranch: string);
begin
  Start(TAtlasMergeRiskTrigger.Check, AProject, ABranch);
end;

class procedure TAtlasIdeMergeRisks.Merge(const AProject: string);
begin
  Start(TAtlasMergeRiskTrigger.Merge, AProject, '');
end;

class procedure TAtlasIdeMergeRisks.IssueEnded(const AProject: string);
begin
  if not FBusy and CheckWanted then
  begin
    Start(TAtlasMergeRiskTrigger.IssueEnded, AProject, '');
  end;
end;

class procedure TAtlasIdeMergeRisks.RefreshBar;
begin
  if FServices.Bar <> nil then
  begin
    FServices.Bar.Refresh;
  end;
end;

class procedure TAtlasIdeMergeRisks.ApplySettings;
begin
  if not CheckWanted then
  begin
    HideBar;
  end;
end;

class function TAtlasIdeMergeRisks.Occupied(ATrigger: TAtlasMergeRiskTrigger): Boolean;
begin
  Result := FBusy and ((FTrigger <> TAtlasMergeRiskTrigger.IssueEnded) or
    (ATrigger = TAtlasMergeRiskTrigger.IssueEnded));
end;

class procedure TAtlasIdeMergeRisks.Start(ATrigger: TAtlasMergeRiskTrigger; const AProject, ABranch: string);
var
  mJob: TAtlasMergeRisksJob;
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
    Say(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.Busy));
    Exit;
  end;
  HideBar;
  // Das Ergebnis eines abgelösten Auftrags verfällt.
  Inc(FRun);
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

class procedure TAtlasIdeMergeRisks.Found(const AJob: TAtlasMergeRisksJob);
begin
  if (AJob.Trigger = TAtlasMergeRiskTrigger.Merge) and (AJob.Target.Branch <> '') and not AJob.Target.CheckedOut then
  begin
    // Vor dem Zustand: Gibt es den Branch gar nicht mehr, ist sein Commit nicht lesbar.
    Say(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.OtherBranch, [AJob.Target.Branch]));
  end
  else if AJob.Target.State <> TAtlasVcsMergeState.Ready then
  begin
    if AJob.Trigger <> TAtlasMergeRiskTrigger.IssueEnded then
    begin
      TAtlasGuard.Log('Merge risks: no target, ' + AtlasVcsOutcomeName(AJob.Target.Reason));
      Say(TAtlasMergeRisksCaptions.NoTarget(AJob.Target));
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

class procedure TAtlasIdeMergeRisks.StartCheck(const AJob: TAtlasMergeRisksJob);
var
  mJob: TAtlasMergeRisksJob;
  mServices: TAtlasMergeRisksServices;
  mRequest: TAtlasMergeRiskRequest;
  mRun: Integer;
begin
  if AJob.Trigger <> TAtlasMergeRiskTrigger.IssueEnded then
  begin
    Say(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.Running, [AJob.Target.MainBranch]));
  end;
  mJob := AJob;
  mJob.Report := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.Failed, '');
  mServices := FServices;
  mRequest := RequestOf(AJob);
  mRun := FRun;
  Launch(
    procedure
    begin
      // Abgelöst oder beendet: AtlasServer.exe rechnet nicht weiter für ein Ergebnis, das verfällt.
      mJob.Report := mServices.Plan.Check(mServices.NewRunner(
        function: Boolean
        begin
          Result := mRun <> FRun;
        end), mRequest);
    end,
    procedure
    begin
      Checked(mJob);
    end);
end;

class procedure TAtlasIdeMergeRisks.Checked(const AJob: TAtlasMergeRisksJob);
var
  mJob: TAtlasMergeRisksJob;
  mView: TAtlasMergeRiskBarView;
begin
  TAtlasGuard.Log(Format('Merge risks: %s, conflicts %d, findings %d, units %d',
    [GetEnumName(TypeInfo(TAtlasMergeRiskState), Ord(AJob.Report.State)), Length(AJob.Report.Conflicts),
    Length(AJob.Report.Findings), AJob.Report.CheckedUnits]));
  case FServices.Plan.Next(AJob.Trigger, AJob.Target, AJob.Report) of
    TAtlasMergeRiskNext.Report:
      Say(TAtlasMergeRisksCaptions.Report(AJob.Target, AJob.Report));
    TAtlasMergeRiskNext.Merge:
      StartMerge(AJob);
    TAtlasMergeRiskNext.Bar:
      begin
        mJob := AJob;
        mView := TAtlasMergeRisksCaptions.Bar(AJob.Target, AJob.Report);
        // Die Leiste braucht einen offenen Code-Editor, die Meldungsansicht nicht.
        Say(mView.Text);
        FServices.Bar.Show(mView,
          procedure(AButton: TAtlasMergeRiskButton)
          begin
            Pressed(mJob, AButton);
          end);
      end;
  end;
end;

class procedure TAtlasIdeMergeRisks.Pressed(const AJob: TAtlasMergeRisksJob; AButton: TAtlasMergeRiskButton);
begin
  case AButton of
    TAtlasMergeRiskButton.Show:
      if FServices.Results <> nil then
      begin
        FServices.Results.ShowItems(TAtlasMergeRisksCaptions.Results(AJob.Target, AJob.Report));
      end;
    TAtlasMergeRiskButton.Merge:
      StartMerge(AJob);
    TAtlasMergeRiskButton.Close:
      HideBar;
  end;
end;

class procedure TAtlasIdeMergeRisks.StartMerge(const AJob: TAtlasMergeRisksJob);
var
  mJob: TAtlasMergeRisksJob;
  mServices: TAtlasMergeRisksServices;
  mTimeoutMs: Cardinal;
  mOutcome: TAtlasVcsMergeOutcome;
begin
  if UnsavedIn(AJob.Target.Root) then
  begin
    // Die Leiste bleibt stehen: nach dem Speichern noch einmal drücken.
    Say(TAtlasMergeRisksTexts.Text(TAtlasMergeRisksTextId.Unsaved));
    Exit;
  end;
  // AJob kann der Leiste gehören, die Hide freigibt.
  mJob := AJob;
  // Auch aus der Leiste einer Prüfung von selbst: Ein laufendes Zusammenführen löst nichts ab.
  FTrigger := TAtlasMergeRiskTrigger.Merge;
  HideBar;
  Say(TAtlasMergeRisksTexts.Fmt(TAtlasMergeRisksTextId.Merging, [mJob.Target.Name, mJob.Target.Branch]));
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

class procedure TAtlasIdeMergeRisks.Finished(const AJob: TAtlasMergeRisksJob; AOutcome: TAtlasVcsMergeOutcome);
begin
  TAtlasGuard.Log('Merge main branch: ' + GetEnumName(TypeInfo(TAtlasVcsMergeOutcome), Ord(AOutcome)));
  Say(TAtlasMergeRisksCaptions.Outcome(AJob.Target, AOutcome));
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
