unit Atlas.IDE.Build.OpenBuild.Providers.Plan.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasOpenBuildTests = class
  public
    /// <summary>Fällig erst nach der Wartezeit seit dem letzten Öffnen und der letzten Eingabe.</summary>
    [Test]
    procedure WaitsForQuietIde;
    /// <summary>Nicht während eines Builds des Benutzers, im Debugger oder im eigenen Lauf; Vormerkung bleibt.
    /// </summary>
    [Test]
    procedure WaitsForBuildDebuggerAndOwnRun;
    /// <summary>Einmal je Öffnen: schon gebaute, doppelte und ausgeschlossene Projekte fallen weg; Schließen gibt
    /// frei.</summary>
    [Test]
    procedure SelectsEachProjectOncePerOpening;
    /// <summary>Noch nicht geladene Dateien werden bis MaxAttempts erneut vorgemerkt.</summary>
    [Test]
    procedure RetriesUnresolvedFiles;
    /// <summary>Ergebnis des Laufs: erfolgreich, fehlgeschlagen, nicht gebaut (Abbruch mit Grund).</summary>
    [Test]
    procedure CountsRunResult;
    /// <summary>Schlüssel und Projektdateien; Namen und Werte der Einstellungen testet
    /// Atlas.IDE.Build.Framework.OpenBuild.Options.Tests.</summary>
    [Test]
    procedure KeysAndProjectFiles;
    /// <summary>Zusammenfassung nur bei mehr als einem Projekt, nicht gebauten oder unbekannten Vorgaben; Schwere
    /// nach dem schlimmsten Ergebnis.</summary>
    [Test]
    procedure SummaryNeededAndSeverity;
    /// <summary>Zeilen der Zusammenfassung in fester Reihenfolge; „gebaut“ nur allein.</summary>
    [Test]
    procedure SummaryLines;
    /// <summary>Vorgabe weicht nur ab, wenn sie gesetzt ist und anders heißt; Projekte einer Gruppe zählen mit
    /// .dpr und .dproj.</summary>
    [Test]
    procedure TargetsDifferAndGroupsCover;
    /// <summary>Plan: Gruppen zuerst (alle oder das aktive), einzeln gemeldete Mitglieder nicht doppelt, nicht
    /// geladene Dateien erneut vorgemerkt, ausgeschlossene weggelassen.</summary>
    [Test]
    procedure PlanTakesGroupsFirstAndRetriesUnloaded;
    /// <summary>Ziel je Projekt: Schreibweise des Projekts, fehlende Vorgaben, Umschalten nur bei Abweichung.
    /// </summary>
    [Test]
    procedure TargetChoosesProjectSpelling;
    /// <summary>Der Dienst für die IDE-Seite (IAtlasOpenBuild, Atlas.IDE.Build.OpenBuild.Contract) liest
    /// Bereich und Ausschluss aus den Texten der Einstellungen und meldet den eigenen Lauf.</summary>
    [Test]
    procedure ServicePlansFromSettingTexts;
    /// <summary>Der Dienst gibt Wartezeit, Build des Benutzers, Abbruch, Ziel und Zusammenfassung unverändert
    /// weiter.</summary>
    [Test]
    procedure ServiceForwardsWaitingTargetAndSummary;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Build.Framework.OpenBuild.Options,
  Atlas.IDE.Build.OpenBuild.Contract,
  Atlas.IDE.Build.OpenBuild.Providers.Plan;

/// <summary>Geladene Gruppe C:\P\All.groupproj mit App (aktiv) und Lib; jede andere Gruppe ist nicht geladen.
/// </summary>
function LoadedGroup(const AGroupFile: string; out AMembers: TArray<string>; out AActive: string): Boolean;
begin
  AMembers := nil;
  AActive := '';
  Result := SameText(AGroupFile, 'C:\P\All.groupproj');
  if Result then
  begin
    AMembers := TArray<string>.Create('C:\P\App.dproj', 'C:\P\Lib.dproj');
    AActive := 'C:\P\App.dproj';
  end;
end;

/// <summary>Geladen sind nur Projekte unter C:\P\; .dpr kennt die IDE als .dproj.</summary>
function LoadedProject(const AFileName: string; out AProject: string): Boolean;
begin
  Result := SameText(ExtractFilePath(AFileName), 'C:\P\');
  AProject := '';
  if Result then
  begin
    AProject := ChangeFileExt(AFileName, '.dproj');
  end;
end;

{ TAtlasOpenBuildTests }

procedure TAtlasOpenBuildTests.WaitsForQuietIde;
var
  mBuild: TAtlasOpenBuild;
begin
  mBuild := TAtlasOpenBuild.Create;
  try
    Assert.IsFalse(mBuild.Due(10000, 3000, 10000, False), 'nichts vorgemerkt');
    mBuild.Opened('C:\P\Gruppe.groupproj', 1000);
    mBuild.Opened('C:\P\Unit1.pas', 1000);
    Assert.IsFalse(mBuild.Due(3999, 3000, 10000, False), 'zu früh nach dem Öffnen');
    Assert.IsTrue(mBuild.Due(4000, 3000, 10000, False));
    Assert.IsFalse(mBuild.Due(4000, 3000, 2999, False), 'der Benutzer tippt noch');
    // Ein weiteres Projekt verschiebt den Lauf.
    mBuild.Opened('C:\P\App.dproj', 3500);
    Assert.IsFalse(mBuild.Due(4000, 3000, 10000, False));
    Assert.IsTrue(mBuild.Due(6500, 3000, 10000, False));
    Assert.AreEqual(2, Integer(Length(mBuild.Take)), 'Units zählen nicht');
    Assert.IsFalse(mBuild.Due(10000, 3000, 10000, False), 'Take leert die Vormerkung');
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasOpenBuildTests.WaitsForBuildDebuggerAndOwnRun;
var
  mBuild: TAtlasOpenBuild;
begin
  mBuild := TAtlasOpenBuild.Create;
  try
    mBuild.Opened('C:\P\App.dproj', 0);
    Assert.IsFalse(mBuild.Due(5000, 3000, 5000, True), 'Debugger läuft');
    mBuild.BuildStarted;
    Assert.IsFalse(mBuild.Due(5000, 3000, 5000, False), 'Build des Benutzers läuft');
    mBuild.BuildFinished;
    Assert.IsTrue(mBuild.Due(5000, 3000, 5000, False));
    mBuild.RunStarted(['C:\P\Lib.dproj'], 5000);
    Assert.IsFalse(mBuild.Due(5000, 3000, 5000, False), 'eigener Lauf');
    mBuild.RunFinished;
    Assert.IsTrue(mBuild.Due(5000, 3000, 5000, False), 'Vormerkung bleibt');
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasOpenBuildTests.SelectsEachProjectOncePerOpening;
var
  mBuild: TAtlasOpenBuild;
  mSelected: TArray<string>;
begin
  mBuild := TAtlasOpenBuild.Create;
  try
    mSelected := mBuild.Select(['C:\P\Lib.dproj', 'C:\P\App.dproj', 'C:\P\App.dpr', 'C:\P\Atlas.IDE.Expert.dproj'],
      ['atlas.ide.expert']);
    Assert.AreEqual(2, Integer(Length(mSelected)), 'App einmal, Package ausgeschlossen');
    Assert.AreEqual('C:\P\Lib.dproj', mSelected[0], 'Reihenfolge der Gruppe');
    Assert.AreEqual('C:\P\App.dproj', mSelected[1]);
    // Ein weiteres Projekt in der Gruppe: nur dieses.
    mSelected := mBuild.Select(['C:\P\Lib.dproj', 'C:\P\App.dproj', 'c:\p\NEU.dproj'], nil);
    Assert.AreEqual(1, Integer(Length(mSelected)));
    Assert.AreEqual('c:\p\NEU.dproj', mSelected[0]);
    // Ausgeschlossen bleibt bis zum Schließen ausgelassen, auch ohne Ausschluss.
    Assert.AreEqual(0, Integer(Length(mBuild.Select(['C:\P\Atlas.IDE.Expert.dproj'], nil))));
    // Geschlossen und wieder geöffnet: wieder bauen.
    mBuild.Closed('C:\P\App.dproj');
    mSelected := mBuild.Select(['C:\P\Lib.dproj', 'C:\P\App.dproj'], nil);
    Assert.AreEqual(1, Integer(Length(mSelected)));
    Assert.AreEqual('C:\P\App.dproj', mSelected[0]);
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasOpenBuildTests.RetriesUnresolvedFiles;
var
  mBuild: TAtlasOpenBuild;
  mAttempt: Integer;
  mTaken: TArray<string>;
begin
  mBuild := TAtlasOpenBuild.Create;
  try
    mBuild.Opened('C:\P\Gruppe.groupproj', 0);
    mBuild.Take;
    Assert.IsTrue(mBuild.Retry('C:\P\Gruppe.groupproj', 4000));
    Assert.IsFalse(mBuild.Due(6000, 3000, 10000, False), 'Wartezeit ab dem erneuten Vormerken');
    Assert.IsTrue(mBuild.Due(7000, 3000, 10000, False));
    mTaken := mBuild.Take;
    Assert.AreEqual(1, Integer(Length(mTaken)));
    Assert.AreEqual('C:\P\Gruppe.groupproj', mTaken[0]);
    for mAttempt := 2 to TAtlasOpenBuild.cMaxAttempts - 1 do
    begin
      Assert.IsTrue(mBuild.Retry('C:\P\Gruppe.groupproj', 0), Format('Versuch %d', [mAttempt]));
      mBuild.Take;
    end;
    Assert.IsFalse(mBuild.Retry('C:\P\Gruppe.groupproj', 0), 'nach MaxAttempts aufgeben');
    Assert.AreEqual(0, Integer(Length(mBuild.Take)));
    // Erneutes Öffnen setzt die Versuche zurück.
    mBuild.Opened('C:\P\Gruppe.groupproj', 0);
    mBuild.Take;
    Assert.IsTrue(mBuild.Retry('C:\P\Gruppe.groupproj', 0));
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasOpenBuildTests.CountsRunResult;
var
  mBuild: TAtlasOpenBuild;
  mOutcome: TAtlasOpenBuildResult;
begin
  mBuild := TAtlasOpenBuild.Create;
  try
    mBuild.RunStarted(['C:\P\Lib.dproj', 'C:\P\App.dproj', 'C:\P\Tests.dproj'], 0);
    Assert.IsTrue(mBuild.Running);
    Assert.IsTrue(mBuild.InRun('c:\p\app.dpr'), '.dpr und .dproj sind dasselbe Projekt');
    Assert.IsFalse(mBuild.InRun('C:\P\Fremd.dproj'));
    mBuild.ProjectFinished('C:\P\Lib.dproj', True);
    mBuild.ProjectFinished('C:\P\Fremd.dproj', False);
    Assert.IsFalse(mBuild.RunComplete);
    mBuild.ProjectFinished('C:\P\App.dproj', False);
    mBuild.ProjectCancelled('C:\P\Tests.dproj', 'Release-Wächter');
    Assert.IsFalse(mBuild.RunComplete, 'abgebrochen hat kein Ergebnis');
    Assert.IsFalse(mBuild.RunOverdue(TAtlasOpenBuild.cMaxRunMs));
    Assert.IsTrue(mBuild.RunOverdue(TAtlasOpenBuild.cMaxRunMs + 1));
    mOutcome := mBuild.RunFinished;
    Assert.IsFalse(mBuild.Running);
    Assert.AreEqual(3, mOutcome.Total);
    Assert.AreEqual(1, mOutcome.Succeeded);
    Assert.AreEqual(1, mOutcome.Failed);
    Assert.AreEqual(1, mOutcome.NotBuilt);
    Assert.AreEqual('App', mOutcome.FailedNames[0]);
    Assert.AreEqual('Tests', mOutcome.NotBuiltNames[0]);
    Assert.AreEqual('Release-Wächter', mOutcome.CancelReason);
    Assert.IsFalse(mOutcome.AllSucceeded);
    mBuild.RunStarted(['C:\P\Lib.dproj'], 0);
    mBuild.ProjectFinished('C:\P\Lib.dproj', True);
    Assert.IsTrue(mBuild.RunComplete);
    mOutcome := mBuild.RunFinished;
    Assert.IsTrue(mOutcome.AllSucceeded);
    Assert.AreEqual('', mOutcome.CancelReason);
  finally
    mBuild.Free;
  end;
end;

procedure TAtlasOpenBuildTests.KeysAndProjectFiles;
begin
  Assert.AreEqual('C:\P\APP', TAtlasOpenBuild.KeyOf(' C:\P\App.dproj '));
  Assert.AreEqual(TAtlasOpenBuild.KeyOf('C:\P\App.dpr'), TAtlasOpenBuild.KeyOf('c:\p\APP.DPROJ'));
  Assert.IsTrue(TAtlasOpenBuild.IsGroupFile('C:\P\Atlas.GROUPPROJ'));
  Assert.IsFalse(TAtlasOpenBuild.IsGroupFile('C:\P\App.dproj'));
  Assert.IsTrue(TAtlasOpenBuild.IsProjectFile('C:\P\Pkg.dpk'));
  Assert.IsFalse(TAtlasOpenBuild.IsProjectFile('C:\P\Unit1.pas'));
end;

function Outcome(ATotal, ASucceeded, AFailed, ANotBuilt: Integer; const AReason: string): TAtlasOpenBuildResult;
begin
  Result := Default(TAtlasOpenBuildResult);
  Result.Total := ATotal;
  Result.Succeeded := ASucceeded;
  Result.Failed := AFailed;
  Result.NotBuilt := ANotBuilt;
  Result.CancelReason := AReason;
end;

procedure TAtlasOpenBuildTests.SummaryNeededAndSeverity;
begin
  Assert.IsFalse(TAtlasOpenBuildSummary.Needed(Outcome(1, 1, 0, 0, ''), 0), 'ein Projekt meldet „Build fertig“');
  Assert.IsFalse(TAtlasOpenBuildSummary.Needed(Outcome(1, 0, 1, 0, ''), 0), 'auch fehlgeschlagen');
  Assert.IsTrue(TAtlasOpenBuildSummary.Needed(Outcome(2, 2, 0, 0, ''), 0));
  Assert.IsTrue(TAtlasOpenBuildSummary.Needed(Outcome(1, 0, 0, 1, 'Wächter'), 0));
  Assert.IsTrue(TAtlasOpenBuildSummary.Needed(Outcome(1, 1, 0, 0, ''), 1), 'unbekannte Vorgabe');
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Info),
    Ord(TAtlasOpenBuildSummary.Severity(Outcome(2, 2, 0, 0, ''), False)));
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Warning),
    Ord(TAtlasOpenBuildSummary.Severity(Outcome(2, 2, 0, 0, ''), True)));
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Warning),
    Ord(TAtlasOpenBuildSummary.Severity(Outcome(2, 1, 0, 1, ''), False)));
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Error),
    Ord(TAtlasOpenBuildSummary.Severity(Outcome(3, 1, 1, 1, ''), True)), 'Fehler wiegt am schwersten');
end;

procedure TAtlasOpenBuildTests.SummaryLines;
var
  mLines: TArray<TAtlasOpenBuildLine>;
begin
  mLines := TAtlasOpenBuildSummary.Lines(Outcome(2, 2, 0, 0, ''));
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual(Ord(TAtlasOpenBuildLine.Succeeded), Ord(mLines[0]));
  mLines := TAtlasOpenBuildSummary.Lines(Outcome(3, 1, 1, 1, 'Release-Wächter'));
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.AreEqual(Ord(TAtlasOpenBuildLine.Failed), Ord(mLines[0]));
  Assert.AreEqual(Ord(TAtlasOpenBuildLine.NotBuilt), Ord(mLines[1]));
  Assert.AreEqual(Ord(TAtlasOpenBuildLine.Reason), Ord(mLines[2]));
  mLines := TAtlasOpenBuildSummary.Lines(Outcome(2, 1, 1, 0, ''));
  Assert.AreEqual(1, Integer(Length(mLines)));
  Assert.AreEqual(Ord(TAtlasOpenBuildLine.Failed), Ord(mLines[0]));
  mLines := nil;
end;

procedure TAtlasOpenBuildTests.TargetsDifferAndGroupsCover;
var
  mCovered: TArray<string>;
begin
  Assert.IsFalse(TAtlasOpenBuildSummary.Differs('', 'Debug'), 'ohne Vorgabe');
  Assert.IsFalse(TAtlasOpenBuildSummary.Differs('release', 'Release'), 'Groß/klein egal');
  Assert.IsTrue(TAtlasOpenBuildSummary.Differs('Release', 'Debug'));
  mCovered := TArray<string>.Create('C:\P\App.dproj', 'C:\P\Lib.dproj');
  Assert.IsTrue(TAtlasOpenBuildSummary.IsCovered(mCovered, 'c:\p\app.dpr'));
  Assert.IsFalse(TAtlasOpenBuildSummary.IsCovered(mCovered, 'C:\P\Tests.dproj'));
  Assert.IsFalse(TAtlasOpenBuildSummary.IsCovered(nil, 'C:\P\App.dproj'));
  mCovered := nil;
end;

procedure TAtlasOpenBuildTests.PlanTakesGroupsFirstAndRetriesUnloaded;
var
  mCore: TAtlasOpenBuild;
  mPlan: TArray<string>;
begin
  mCore := TAtlasOpenBuild.Create;
  try
    mCore.Opened('C:\P\App.dpr', 0);
    mCore.Opened('C:\P\All.groupproj', 0);
    mCore.Opened('C:\P\Tool.dproj', 0);
    mCore.Opened('D:\Fern\Fern.dproj', 0);
    mCore.Opened('D:\Fern\Andere.groupproj', 0);
    mPlan := mCore.Plan(TAtlasOpenBuildScope.All, TArray<string>.Create('Tool'), LoadedGroup, LoadedProject, 10);
    Assert.AreEqual(2, Integer(Length(mPlan)), 'Gruppe ganz, App nicht doppelt, Tool ausgeschlossen');
    Assert.AreEqual('C:\P\App.dproj', mPlan[0]);
    Assert.AreEqual('C:\P\Lib.dproj', mPlan[1]);
    mPlan := mCore.Take;
    Assert.AreEqual(2, Integer(Length(mPlan)), 'nicht geladene Gruppe und nicht geladenes Projekt kommen wieder');
    mCore.Closed('C:\P\All.groupproj');
    mCore.Closed('C:\P\App.dproj');
    mCore.Closed('C:\P\Lib.dproj');
    mCore.Opened('C:\P\All.groupproj', 20);
    mPlan := mCore.Plan(TAtlasOpenBuildScope.Active, nil, LoadedGroup, LoadedProject, 20);
    Assert.AreEqual(1, Integer(Length(mPlan)), 'nur das aktive Projekt');
    Assert.AreEqual('C:\P\App.dproj', mPlan[0]);
  finally
    mCore.Free;
  end;
  mPlan := nil;
end;

procedure TAtlasOpenBuildTests.TargetChoosesProjectSpelling;
var
  mTarget: TAtlasOpenBuildTarget;
begin
  mTarget := TAtlasOpenBuildTargets.Choose('release', 'win64', TArray<string>.Create('Debug', 'Release'),
    TArray<string>.Create('Win32', 'Win64'));
  Assert.AreEqual('Release', mTarget.Configuration);
  Assert.AreEqual('Win64', mTarget.Platform);
  Assert.IsFalse(mTarget.MissingConfiguration);
  Assert.IsFalse(mTarget.MissingPlatform);
  Assert.IsTrue(TAtlasOpenBuildTargets.Switches(mTarget, 'Debug', 'Win64'));
  Assert.IsFalse(TAtlasOpenBuildTargets.Switches(mTarget, 'Release', 'Win64'), 'schon so eingestellt');
  mTarget := TAtlasOpenBuildTargets.Choose('Profil', 'Linux64', TArray<string>.Create('Debug'),
    TArray<string>.Create('Win32'));
  Assert.AreEqual('', mTarget.Configuration);
  Assert.IsTrue(mTarget.MissingConfiguration, 'Konfiguration fehlt');
  Assert.IsTrue(mTarget.MissingPlatform, 'Plattform nicht aktiviert');
  Assert.IsFalse(TAtlasOpenBuildTargets.Switches(mTarget, 'Debug', 'Win32'),
    'dann bleibt die Einstellung des Projekts');
  mTarget := TAtlasOpenBuildTargets.Choose('', '', nil, nil);
  Assert.IsFalse(mTarget.MissingConfiguration, 'ohne Vorgabe fehlt nichts');
  Assert.IsFalse(TAtlasOpenBuildTargets.Switches(mTarget, 'Debug', 'Win32'));
  mTarget := Default(TAtlasOpenBuildTarget);
end;

procedure TAtlasOpenBuildTests.ServicePlansFromSettingTexts;
var
  mCore: IAtlasOpenBuild;
  mPlan: TArray<string>;
  mOutcome: TAtlasOpenBuildResult;
begin
  mCore := TAtlasOpenBuildService.Create;
  Assert.IsTrue(mCore.IsGroupFile('C:\P\All.groupproj'));
  Assert.IsTrue(mCore.IsProjectFile('C:\P\App.dpr'));
  mCore.Opened('C:\P\All.groupproj', 0);
  mPlan := mCore.Plan('active', '', LoadedGroup, LoadedProject, 10);
  Assert.AreEqual(1, Integer(Length(mPlan)), 'nur das aktive Projekt');
  Assert.AreEqual('C:\P\App.dproj', mPlan[0]);
  mCore.Opened('C:\P\Other.dproj', 20);
  mPlan := mCore.Plan('all', 'Other', LoadedGroup, LoadedProject, 30);
  Assert.AreEqual(0, Integer(Length(mPlan)), 'ausgeschlossen');
  Assert.IsFalse(mCore.Running);
  mCore.RunStarted(TArray<string>.Create('C:\P\Lib.dproj'), 40);
  Assert.IsTrue(mCore.Running);
  mCore.ProjectFinished('C:\P\Lib.dproj', True);
  Assert.IsTrue(mCore.RunComplete);
  mOutcome := mCore.RunFinished;
  Assert.IsTrue(mOutcome.AllSucceeded);
  Assert.IsFalse(mCore.SummaryNeeded(mOutcome, 0));
  Assert.IsTrue(mCore.Differs('Release', 'Debug'));
  mPlan := nil;
  mOutcome := Default(TAtlasOpenBuildResult);
end;

procedure TAtlasOpenBuildTests.ServiceForwardsWaitingTargetAndSummary;
var
  mCore: IAtlasOpenBuild;
  mTarget: TAtlasOpenBuildTarget;
  mOutcome: TAtlasOpenBuildResult;
  mLines: TArray<TAtlasOpenBuildLine>;
begin
  mCore := TAtlasOpenBuildService.Create;
  mCore.Opened('C:\P\App.dproj', 1000);
  Assert.IsFalse(mCore.Due(3999, 3000, 10000, False), 'zu früh');
  Assert.IsTrue(mCore.Due(4000, 3000, 10000, False));
  mCore.BuildStarted;
  Assert.IsFalse(mCore.Due(4000, 3000, 10000, False), 'Build des Benutzers läuft');
  mCore.BuildFinished;
  Assert.IsTrue(mCore.Due(4000, 3000, 10000, False));
  mCore.Closed('C:\P\App.dproj');
  mCore.RunStarted(TArray<string>.Create('C:\P\Lib.dproj', 'C:\P\Tests.dproj'), 0);
  mCore.ProjectFinished('C:\P\Lib.dproj', False);
  mCore.ProjectCancelled('C:\P\Tests.dproj', 'Wächter');
  Assert.IsFalse(mCore.RunOverdue(0));
  Assert.IsTrue(mCore.RunOverdue(TAtlasOpenBuild.cMaxRunMs + 1));
  mOutcome := mCore.RunFinished;
  Assert.IsTrue(mCore.SummaryNeeded(mOutcome, 0));
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Error), Ord(mCore.SummarySeverity(mOutcome, False)));
  mLines := mCore.SummaryLines(mOutcome);
  Assert.AreEqual(3, Integer(Length(mLines)), 'fehlgeschlagen, nicht gebaut, Grund');
  mTarget := mCore.ChooseTarget('release', 'win64', TArray<string>.Create('Debug', 'Release'),
    TArray<string>.Create('Win32', 'Win64'));
  Assert.AreEqual('Release', mTarget.Configuration);
  Assert.IsTrue(mCore.Switches(mTarget, 'Debug', 'Win64'));
  Assert.IsFalse(mCore.Switches(mTarget, 'Release', 'Win64'));
  mLines := nil;
  mOutcome := Default(TAtlasOpenBuildResult);
  mTarget := Default(TAtlasOpenBuildTarget);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOpenBuildTests);

end.
