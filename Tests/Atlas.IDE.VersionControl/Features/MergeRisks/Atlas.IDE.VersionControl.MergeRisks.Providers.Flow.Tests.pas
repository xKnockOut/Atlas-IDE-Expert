unit Atlas.IDE.VersionControl.MergeRisks.Providers.Flow.Tests;

// Ablauf der Merge-Risiken (#3637) mit Attrappen für Versionsverwaltung, Prüflauf und Leiste: Meldungen je Auslöser,
// Leiste und ihre Knöpfe, Zusammenführen, ein Auftrag zur Zeit und kein Ergebnis nach dem Stoppen.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Projects.Contract.VersionControl,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.MergeRisks.Contract,
  Atlas.IDE.VersionControl.MergeRisks.Contract.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.BarView;

type
  /// <summary>Versionsverwaltung: Arbeit läuft sofort, das Ergebnis erst mit Deliver.</summary>
  TMergeRisksFakeVcs = class;
  /// <summary>Prüflauf und Zusammenführen mit festen Ergebnissen.</summary>
  TMergeRisksFakePlan = class;
  /// <summary>Leiste, die nur merkt, was sie zeigt.</summary>
  TMergeRisksFakeBar = class;

  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasMergeRisksFlowTests = class
  private
    FSaved: TAtlasLanguage;
    FVcs: TMergeRisksFakeVcs;
    FVcsRef: IAtlasVcsService;
    FPlan: TMergeRisksFakePlan;
    FPlanRef: IAtlasMergeRisksPlan;
    FBar: TMergeRisksFakeBar;
    FBarRef: IAtlasMergeRisksBar;
    FFlow: IAtlasMergeRisksFlow;
    FEnabled: Boolean;
    FUnsaved: TArray<string>;
    FMerged: string;
    /// <summary>Abbruch, den der letzte Prüflauf bekommen hat.</summary>
    FCancelled: TFunc<Boolean>;
    /// <summary>Ablauf mit den Attrappen beginnen.</summary>
    procedure Install;
    /// <summary>Alle Ergebnisse zustellen, bis keins mehr aussteht.</summary>
    procedure DeliverAll;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CheckReportsCleanBranch;
    [Test]
    procedure CheckOfOtherBranchPassesItOn;
    [Test]
    procedure RisksOpenBar;
    [Test]
    procedure CleanBranchIsMergedAtOnce;
    [Test]
    procedure WithoutCheckMergesAtOnce;
    [Test]
    procedure BarMergesAnyway;
    [Test]
    procedure UnsavedFilesStopMerge;
    [Test]
    procedure MovedBranchIsCheckedAgain;
    [Test]
    procedure OldBarNeverMergesIntoOtherBranch;
    [Test]
    procedure OtherBranchStopsMergeWithoutCheck;
    [Test]
    procedure DeletedBranchOfOldBarIsNamed;
    [Test]
    procedure IncompleteCheckAsksBeforeMerge;
    [Test]
    procedure BarIsRefreshedOnlyWhileRunning;
    [Test]
    procedure EndedIssueIsCheckedQuietly;
    [Test]
    procedure EndedIssueIsIgnoredWhenOff;
    [Test]
    procedure MissingTargetIsReported;
    [Test]
    procedure OnlyOneJobAtATime;
    [Test]
    procedure CommandReplacesQuietCheck;
    [Test]
    procedure ReplacedAndStoppedChecksAreCancelled;
    [Test]
    procedure RunningMergeIsNeverReplaced;
    [Test]
    procedure NothingArrivesAfterStop;
    /// <summary>Ohne Stop freigegeben: Das ausstehende Ergebnis erreicht nichts mehr.</summary>
    [Test]
    procedure NothingArrivesAfterFree;
    /// <summary>vcs.mergeRisks aus: Die Leiste verschwindet sofort; mit an bleibt sie stehen.</summary>
    [Test]
    procedure SwitchedOffHidesTheBar;
  end;

  TMergeRisksFakeVcs = class(TInterfacedObject, IAtlasVcsService)
  public
    FReports: TArray<string>;
    FPending: TArray<TProc>;
    FFolder: string;
    /// <summary>Stellt das älteste Ergebnis zu; False ohne.</summary>
    function Deliver: Boolean;
    /// <summary>Letzte Meldung; '' ohne.</summary>
    function LastReport: string;
    procedure Report(const AText: string);
    function Provider: TAtlasVcsProvider;
    function TimeoutMs: Cardinal;
    procedure Reload;
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    function Projects: TArray<TAtlasVcsProjectMapping>;
    function Run(const AWork, ADone: TProc): Boolean;
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

  TMergeRisksFakePlan = class(TInterfacedObject, IAtlasMergeRisksPlan)
  public
    /// <summary>Aufrufe in ihrer Reihenfolge.</summary>
    FCalls: string;
    /// <summary>Branch ist der ausgecheckte.</summary>
    FTarget: TAtlasVcsMergeTarget;
    FReport: TAtlasMergeRiskReport;
    FOutcomes: TArray<TAtlasVcsMergeOutcome>;
    FRequest: TAtlasMergeRiskRequest;
    function TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string; AFetch: Boolean):
      TAtlasVcsMergeTarget;
    function Check(const ARunner: IAtlasVcsRunner; const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
    function Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
      const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
    function Merge(const AVcs: IAtlasVersionControl; const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
  end;

  TMergeRisksFakeBar = class(TInterfacedObject, IAtlasMergeRisksBar)
  public
    FView: TAtlasMergeRiskBarView;
    FOnButton: TProc<TAtlasMergeRiskButton>;
    /// <summary>Aufrufe von Refresh.</summary>
    FRefreshed: Integer;
    /// <summary>Wie ein Klick auf AButton.</summary>
    procedure Press(AButton: TAtlasMergeRiskButton);
    procedure Show(const AView: TAtlasMergeRiskBarView; const AOnButton: TProc<TAtlasMergeRiskButton>);
    procedure Hide;
    procedure Refresh;
  end;

implementation

uses
  Atlas.IDE.VersionControl.MergeRisks.Internals.Plan,
  Atlas.IDE.VersionControl.MergeRisks.Providers.Flow,
  Atlas.IDE.VersionControl.MergeRisks.Hosting.Display;

const
  cProject = 'Repo' + PathDelim + 'Kasse.dproj';

{ TMergeRisksFakeVcs }

function TMergeRisksFakeVcs.Deliver: Boolean;
var
  mDone: TProc;
begin
  Result := FPending <> nil;
  if Result then
  begin
    mDone := FPending[0];
    FPending := Copy(FPending, 1, MaxInt);
    mDone();
  end;
end;

function TMergeRisksFakeVcs.LastReport: string;
begin
  Result := '';
  if FReports <> nil then
  begin
    Result := FReports[High(FReports)];
  end;
end;

procedure TMergeRisksFakeVcs.Report(const AText: string);
begin
  FReports := FReports + TArray<string>.Create(AText);
end;

function TMergeRisksFakeVcs.Run(const AWork, ADone: TProc): Boolean;
begin
  AWork();
  SetLength(FPending, Length(FPending) + 1);
  FPending[High(FPending)] := ADone;
  Result := True;
end;

function TMergeRisksFakeVcs.ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
begin
  FFolder := AFolder;
  Result := nil;
end;

function TMergeRisksFakeVcs.MainBranchOf(const AProjectFile, AGroupFile: string): string;
begin
  Result := 'main';
end;

function TMergeRisksFakeVcs.Provider: TAtlasVcsProvider;
begin
  Result := Default(TAtlasVcsProvider);
end;

function TMergeRisksFakeVcs.TimeoutMs: Cardinal;
begin
  Result := 0;
end;

procedure TMergeRisksFakeVcs.Reload;
begin
  Assert.Fail('nicht erwartet');
end;

function TMergeRisksFakeVcs.Projects: TArray<TAtlasVcsProjectMapping>;
begin
  Result := nil;
end;

function TMergeRisksFakeVcs.Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
begin
  Result := Default(TAtlasVcsToolLocation);
end;

function TMergeRisksFakeVcs.CheckTool(AKind: TAtlasVcsKind; const APath: string;
  const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
begin
  Result := False;
end;

function TMergeRisksFakeVcs.QueryProject(const AProjectFile, AGroupFile: string;
  const ADone: TProc<TAtlasVcsProjectState>): Boolean;
begin
  Result := False;
end;

function TMergeRisksFakeVcs.CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
begin
  Result := False;
end;

function TMergeRisksFakeVcs.ServerState(const AFolder: string): TAtlasVcsServerCheck;
begin
  Result := Default(TAtlasVcsServerCheck);
end;

function TMergeRisksFakeVcs.OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
begin
  Result := False;
end;

{ TMergeRisksFakePlan }

function TMergeRisksFakePlan.TargetOf(const AVcs: IAtlasVersionControl; const ABranch, AMainBranch: string;
  AFetch: Boolean): TAtlasVcsMergeTarget;
const
  cFetch: array[Boolean] of string = ('Ziel;', 'Ziel mit Abruf;');
begin
  FCalls := FCalls + cFetch[AFetch];
  Result := FTarget;
  if ABranch <> '' then
  begin
    Result.CheckedOut := ABranch = FTarget.Branch;
    Result.Branch := ABranch;
  end;
  Result.MainBranch := AMainBranch;
end;

function TMergeRisksFakePlan.Check(const ARunner: IAtlasVcsRunner;
  const ARequest: TAtlasMergeRiskRequest): TAtlasMergeRiskReport;
begin
  FCalls := FCalls + 'Prüfen;';
  FRequest := ARequest;
  Result := FReport;
end;

function TMergeRisksFakePlan.Next(ATrigger: TAtlasMergeRiskTrigger; const ATarget: TAtlasVcsMergeTarget;
  const AReport: TAtlasMergeRiskReport): TAtlasMergeRiskNext;
begin
  Result := TAtlasMergeRisksPlan.Next(ATrigger, ATarget, AReport);
end;

function TMergeRisksFakePlan.Merge(const AVcs: IAtlasVersionControl;
  const ATarget: TAtlasVcsMergeTarget): TAtlasVcsMergeOutcome;
begin
  FCalls := FCalls + 'Zusammenführen;';
  Result := FOutcomes[0];
  FOutcomes := Copy(FOutcomes, 1, MaxInt);
end;

{ TMergeRisksFakeBar }

procedure TMergeRisksFakeBar.Press(AButton: TAtlasMergeRiskButton);
var
  mOnButton: TProc<TAtlasMergeRiskButton>;
begin
  Assert.IsTrue(Assigned(FOnButton), 'Leiste steht nicht');
  mOnButton := FOnButton;
  mOnButton(AButton);
end;

procedure TMergeRisksFakeBar.Show(const AView: TAtlasMergeRiskBarView;
  const AOnButton: TProc<TAtlasMergeRiskButton>);
begin
  FView := AView;
  FOnButton := AOnButton;
end;

procedure TMergeRisksFakeBar.Hide;
begin
  FView := Default(TAtlasMergeRiskBarView);
  FOnButton := nil;
end;

procedure TMergeRisksFakeBar.Refresh;
begin
  Inc(FRefreshed);
end;

{ TAtlasMergeRisksFlowTests }

procedure TAtlasMergeRisksFlowTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FEnabled := True;
  FUnsaved := TArray<string>.Create('Anderswo' + PathDelim + 'Unit1.pas');
  FMerged := '';
  FVcs := TMergeRisksFakeVcs.Create;
  FVcsRef := FVcs;
  FPlan := TMergeRisksFakePlan.Create;
  FPlanRef := FPlan;
  FPlan.FTarget := TAtlasVcsMergeTarget.Empty;
  FPlan.FTarget.State := TAtlasVcsMergeState.Ready;
  FPlan.FTarget.Root := 'Repo';
  FPlan.FTarget.Branch := 'feature/x';
  FPlan.FTarget.CheckedOut := True;
  FPlan.FTarget.Remote := 'origin';
  FPlan.FReport.CheckedUnits := 9;
  FPlan.FOutcomes := TArray<TAtlasVcsMergeOutcome>.Create(TAtlasVcsMergeOutcome.Merged);
  FBar := TMergeRisksFakeBar.Create;
  FBarRef := FBar;
  Install;
end;

procedure TAtlasMergeRisksFlowTests.TearDown;
begin
  FFlow := nil;
  // Ein nicht zugestelltes Ergebnis hält die Dienste und damit FVcs selbst fest.
  FVcs.FPending := nil;
  FVcsRef := nil;
  FPlanRef := nil;
  FBarRef := nil;
  FUnsaved := nil;
  FMerged := '';
  FCancelled := nil;
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasMergeRisksFlowTests.Install;
var
  mServices: TAtlasMergeRisksServices;
begin
  mServices := Default(TAtlasMergeRisksServices);
  mServices.AtLeast :=
    function(AMinimumMs: Cardinal): Cardinal
    begin
      Result := AMinimumMs;
    end;
  mServices.Plan := FPlanRef;
  mServices.Vcs := FVcsRef;
  mServices.Display := TAtlasMergeRisksDisplay.Create(
    procedure(AText: string)
    begin
      FVcs.Report(AText);
    end, FBarRef, nil);
  mServices.NewRunner :=
    function(ACancelled: TFunc<Boolean>): IAtlasVcsRunner
    begin
      FCancelled := ACancelled;
      Result := nil;
    end;
  mServices.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  mServices.UnsavedFiles :=
    function: TArray<string>
    begin
      Result := FUnsaved;
    end;
  mServices.ServerFile :=
    function: string
    begin
      Result := 'AtlasServer.exe';
    end;
  mServices.Merged :=
    procedure(AProject: string)
    begin
      FMerged := FMerged + AProject;
    end;
  FFlow := TAtlasMergeRisksFlow.Create(mServices);
end;

procedure TAtlasMergeRisksFlowTests.DeliverAll;
begin
  while FVcs.Deliver do
  begin
    // Jedes Ergebnis kann den nächsten Schritt starten.
  end;
end;

procedure TAtlasMergeRisksFlowTests.CheckReportsCleanBranch;
begin
  FFlow.Check(cProject, '');
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;', FPlan.FCalls);
  Assert.AreEqual('Merge-Risiken mit main werden geprüft …|feature/x passt zu main (9 Units geprüft).',
    string.Join('|', FVcs.FReports));
  Assert.AreEqual('Repo', FVcs.FFolder);
  Assert.AreEqual('AtlasServer.exe', FPlan.FRequest.Server);
  Assert.AreEqual(cProject, FPlan.FRequest.Project);
  Assert.IsFalse(Assigned(FBar.FOnButton), 'keine Leiste ohne Risiken');
end;

procedure TAtlasMergeRisksFlowTests.CheckOfOtherBranchPassesItOn;
begin
  FFlow.Check(cProject, 'feature/y');
  DeliverAll;
  Assert.AreEqual('feature/y', FPlan.FRequest.Target.Branch);
  Assert.IsFalse(FPlan.FRequest.Target.CheckedOut);
end;

procedure TAtlasMergeRisksFlowTests.RisksOpenBar;
begin
  SetLength(FPlan.FReport.Findings, 2);
  FFlow.Check(cProject, '');
  DeliverAll;
  Assert.AreEqual('Nach dem Zusammenführen mit main passen 2 Stellen nicht mehr.', FBar.FView.Text);
  Assert.AreEqual(FBar.FView.Text, FVcs.LastReport, 'auch ohne offenen Editor zu lesen');
  FBar.Press(TAtlasMergeRiskButton.Show);
  Assert.IsTrue(Assigned(FBar.FOnButton), 'Anzeigen lässt die Leiste stehen');
  FBar.Press(TAtlasMergeRiskButton.Close);
  Assert.IsFalse(Assigned(FBar.FOnButton), 'geschlossen');
  Assert.AreEqual('Ziel mit Abruf;Prüfen;', FPlan.FCalls, 'nichts zusammengeführt');
end;

procedure TAtlasMergeRisksFlowTests.CleanBranchIsMergedAtOnce;
begin
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;Zusammenführen;', FPlan.FCalls);
  Assert.AreEqual('origin/main in feature/x zusammengeführt.', FVcs.LastReport);
  Assert.AreEqual(cProject, FMerged, 'Zusammenfassung des Projekts neu lesen');
end;

procedure TAtlasMergeRisksFlowTests.WithoutCheckMergesAtOnce;
begin
  FEnabled := False;
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Zusammenführen;', FPlan.FCalls);
end;

procedure TAtlasMergeRisksFlowTests.BarMergesAnyway;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;', FPlan.FCalls, 'mit Risiken nie ungefragt');
  FBar.Press(TAtlasMergeRiskButton.Merge);
  Assert.IsFalse(Assigned(FBar.FOnButton), 'Leiste weg, solange Git läuft');
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;Zusammenführen;', FPlan.FCalls);
  Assert.AreEqual('origin/main in feature/x zusammengeführt.', FVcs.LastReport);
end;

procedure TAtlasMergeRisksFlowTests.UnsavedFilesStopMerge;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Merge(cProject);
  DeliverAll;
  FUnsaved := TArray<string>.Create('Repo' + PathDelim + 'Bon.pas');
  FBar.Press(TAtlasMergeRiskButton.Merge);
  Assert.Contains(FVcs.LastReport, 'ungespeicherte Dateien');
  Assert.IsTrue(Assigned(FBar.FOnButton), 'nach dem Speichern noch einmal drücken');
  FUnsaved := nil;
  FBar.Press(TAtlasMergeRiskButton.Merge);
  DeliverAll;
  Assert.EndsWith('Zusammenführen;', FPlan.FCalls);
end;

procedure TAtlasMergeRisksFlowTests.MovedBranchIsCheckedAgain;
begin
  FPlan.FOutcomes := TArray<TAtlasVcsMergeOutcome>.Create(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMergeOutcome.Merged);
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;Zusammenführen;Ziel mit Abruf;Prüfen;Zusammenführen;', FPlan.FCalls);
  Assert.AreEqual(cProject, FMerged);
end;

procedure TAtlasMergeRisksFlowTests.OldBarNeverMergesIntoOtherBranch;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Merge(cProject);
  DeliverAll;
  // Die Leiste zu feature/x steht noch, ausgecheckt ist inzwischen feature/y und dort passt alles.
  FPlan.FReport.Findings := nil;
  FPlan.FTarget.Branch := 'feature/y';
  FPlan.FOutcomes := TArray<TAtlasVcsMergeOutcome>.Create(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMergeOutcome.Merged);
  FPlan.FCalls := '';
  FBar.Press(TAtlasMergeRiskButton.Merge);
  DeliverAll;
  Assert.AreEqual('Zusammenführen;Ziel mit Abruf;', FPlan.FCalls);
  Assert.AreEqual('Nicht zusammengeführt: feature/x ist nicht mehr ausgecheckt.', FVcs.LastReport);
  Assert.AreEqual('', FMerged);
end;

procedure TAtlasMergeRisksFlowTests.OtherBranchStopsMergeWithoutCheck;
begin
  FEnabled := False;
  FPlan.FOutcomes := TArray<TAtlasVcsMergeOutcome>.Create(TAtlasVcsMergeOutcome.Moved, TAtlasVcsMergeOutcome.Merged);
  FFlow.Merge(cProject);
  Assert.IsTrue(FVcs.Deliver, 'Ziel');
  FPlan.FTarget.Branch := 'feature/y';
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Zusammenführen;Ziel mit Abruf;', FPlan.FCalls);
  Assert.AreEqual('', FMerged);
end;

procedure TAtlasMergeRisksFlowTests.DeletedBranchOfOldBarIsNamed;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Merge(cProject);
  DeliverAll;
  // feature/x gibt es nicht mehr: Sein Commit ist nicht zu finden, das Ziel gilt als nicht lesbar.
  FPlan.FTarget.Branch := 'feature/y';
  FPlan.FTarget.State := TAtlasVcsMergeState.Failed;
  FPlan.FOutcomes := TArray<TAtlasVcsMergeOutcome>.Create(TAtlasVcsMergeOutcome.Moved);
  FBar.Press(TAtlasMergeRiskButton.Merge);
  DeliverAll;
  Assert.AreEqual('Nicht zusammengeführt: feature/x ist nicht mehr ausgecheckt.', FVcs.LastReport);
end;

procedure TAtlasMergeRisksFlowTests.IncompleteCheckAsksBeforeMerge;
begin
  FPlan.FReport.State := TAtlasMergeRiskState.Partial;
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;', FPlan.FCalls, 'nie ungefragt, solange Units ungeprüft sind');
  Assert.IsTrue(FBar.FView.CanMerge);
end;

procedure TAtlasMergeRisksFlowTests.BarIsRefreshedOnlyWhileRunning;
begin
  FFlow.RefreshBar;
  Assert.AreEqual(1, FBar.FRefreshed);
  FFlow.Stop;
  FFlow.RefreshBar;
  Assert.AreEqual(1, FBar.FRefreshed, 'ohne Dienste nichts');
end;

procedure TAtlasMergeRisksFlowTests.EndedIssueIsCheckedQuietly;
begin
  FFlow.IssueEnded(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel;Prüfen;', FPlan.FCalls, 'ohne Abruf vom Server');
  Assert.AreEqual('feature/x passt zu main (9 Units geprüft).', string.Join('|', FVcs.FReports));
  FVcs.FReports := nil;
  FPlan.FReport := TAtlasMergeRiskReport.Failure(TAtlasMergeRiskState.OldGit, '');
  FFlow.IssueEnded(cProject);
  DeliverAll;
  FPlan.FTarget.State := TAtlasVcsMergeState.OnMainBranch;
  FFlow.IssueEnded(cProject);
  DeliverAll;
  Assert.AreEqual(0, Integer(Length(FVcs.FReports)), 'nichts zu prüfen: keine Meldung');
end;

procedure TAtlasMergeRisksFlowTests.EndedIssueIsIgnoredWhenOff;
begin
  FEnabled := False;
  FFlow.IssueEnded(cProject);
  DeliverAll;
  Assert.AreEqual('', FPlan.FCalls);
end;

procedure TAtlasMergeRisksFlowTests.MissingTargetIsReported;
begin
  FPlan.FTarget.State := TAtlasVcsMergeState.Detached;
  FFlow.Merge(cProject);
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;', FPlan.FCalls);
  Assert.AreEqual('Merge-Risiken: Es ist kein Branch ausgecheckt.', FVcs.LastReport);
end;

procedure TAtlasMergeRisksFlowTests.OnlyOneJobAtATime;
begin
  FFlow.Check(cProject, '');
  FFlow.Merge(cProject);
  Assert.Contains(FVcs.LastReport, 'läuft schon');
  FFlow.IssueEnded(cProject);
  Assert.AreEqual(1, Integer(Length(FVcs.FReports)), 'von selbst gestartet: still');
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;', FPlan.FCalls);
  FFlow.Check(cProject, '');
  DeliverAll;
  Assert.AreEqual('Ziel mit Abruf;Prüfen;Ziel mit Abruf;Prüfen;', FPlan.FCalls, 'danach wieder frei');
end;

procedure TAtlasMergeRisksFlowTests.CommandReplacesQuietCheck;
begin
  FFlow.IssueEnded(cProject);
  Assert.IsTrue(FVcs.Deliver, 'Ziel');
  FFlow.Merge(cProject);
  Assert.AreEqual(0, Integer(Length(FVcs.FReports)), 'nicht „läuft schon“: Die Prüfung von selbst sieht niemand');
  DeliverAll;
  Assert.AreEqual('Ziel;Prüfen;Ziel mit Abruf;Prüfen;Zusammenführen;', FPlan.FCalls);
  Assert.AreEqual('Merge-Risiken mit main werden geprüft …|origin/main wird in feature/x zusammengeführt …|' +
    'origin/main in feature/x zusammengeführt.', string.Join('|', FVcs.FReports), 'altes Ergebnis verfällt');
end;

procedure TAtlasMergeRisksFlowTests.ReplacedAndStoppedChecksAreCancelled;
var
  mReplaced: TFunc<Boolean>;
begin
  FFlow.IssueEnded(cProject);
  Assert.IsTrue(FVcs.Deliver, 'Ziel');
  mReplaced := FCancelled;
  Assert.IsFalse(mReplaced(), 'die Prüfung läuft');
  FFlow.Check(cProject, '');
  Assert.IsTrue(mReplaced(), 'abgelöst: AtlasServer.exe endet, statt neben der neuen Prüfung weiterzulaufen');
  Assert.IsTrue(FVcs.Deliver, 'altes Ergebnis, verfallen');
  Assert.IsTrue(FVcs.Deliver, 'neues Ziel');
  Assert.IsFalse(FCancelled(), 'die neue Prüfung läuft');
  FFlow.Stop;
  Assert.IsTrue(FCancelled(), 'das Modul steht');
  FFlow := nil;
  Assert.IsTrue(FCancelled(), 'auch nach der Freigabe: Der Hintergrund fragt noch');
end;

procedure TAtlasMergeRisksFlowTests.RunningMergeIsNeverReplaced;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.IssueEnded(cProject);
  DeliverAll;
  FBar.Press(TAtlasMergeRiskButton.Merge);
  FFlow.Check(cProject, '');
  Assert.Contains(FVcs.LastReport, 'läuft schon');
  DeliverAll;
  Assert.AreEqual(cProject, FMerged, 'das Zusammenführen meldet sein Ergebnis');
end;

procedure TAtlasMergeRisksFlowTests.NothingArrivesAfterStop;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Check(cProject, '');
  Assert.IsTrue(FVcs.Deliver);
  FFlow.Stop;
  FVcs.FReports := nil;
  DeliverAll;
  Assert.IsFalse(Assigned(FBar.FOnButton));
  Assert.AreEqual(0, Integer(Length(FVcs.FReports)));
  FFlow.Check(cProject, '');
  Assert.AreEqual(0, Integer(Length(FVcs.FPending)), 'ohne Dienste startet nichts');
end;

procedure TAtlasMergeRisksFlowTests.NothingArrivesAfterFree;
begin
  SetLength(FPlan.FReport.Findings, 1);
  FFlow.Check(cProject, '');
  Assert.IsTrue(FVcs.Deliver);
  FVcs.FReports := nil;
  FFlow := nil;
  DeliverAll;
  Assert.IsFalse(Assigned(FBar.FOnButton));
  Assert.AreEqual(0, Integer(Length(FVcs.FReports)));
end;

procedure TAtlasMergeRisksFlowTests.SwitchedOffHidesTheBar;
begin
  FPlan.FReport.Conflicts := TArray<string>.Create('Unit1.pas');
  FFlow.Check(cProject, '');
  DeliverAll;
  Assert.IsTrue(Assigned(FBar.FOnButton), 'Leiste mit Risiken');
  FFlow.ApplySettings;
  Assert.IsTrue(Assigned(FBar.FOnButton), 'Einstellung an');
  FEnabled := False;
  FFlow.ApplySettings;
  Assert.IsFalse(Assigned(FBar.FOnButton), 'Einstellung aus');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMergeRisksFlowTests);

end.
