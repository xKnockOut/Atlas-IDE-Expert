unit Atlas.Plugin.Projects.Contract.Summary.Tests;

// Datentypen der Projekt-Zusammenfassung im Vertrag: leere Abschnitte, Name des Projekts, Reihen des Verlaufs,
// Einrichtung, Testlauf, Release-Versionen und Build-Server, ohne Datei und ohne Windows.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasProjectContractSummaryTests = class
  public
    [Test]
    procedure CreateFillsEmptySections;
    [Test]
    procedure NameDropsFolderAndExtension;
    [Test]
    procedure WorkingCopyNeedsKnownGitOrSvn;
    [Test]
    procedure TrendPointSetsAndClearsSeries;
    [Test]
    procedure PathsCleanAllowsUncertainFindings;
    [Test]
    procedure FailedTestsWithoutDoublesAndTotal;
    [Test]
    procedure ReleaseRemembersNewestFirst;
    [Test]
    procedure CiMatchesJobAndKnowsBuild;
    /// <summary>#2637: je Konfiguration, Plattform und Art ein Vergleichsstand, der neueste vorn.</summary>
    [Test]
    procedure BuildRemembersReferencePerConfigurationPlatformAndKind;
    /// <summary>#2637: Zahl der Stände und der Schlüssel je Stand sind begrenzt.</summary>
    [Test]
    procedure BuildReferencesAreLimited;
    /// <summary>#2639: Übersteuerungen des Gates, die neueste vorn; die Liste ist begrenzt.</summary>
    [Test]
    procedure GateRemembersOverridesNewestFirstAndIsLimited;
    /// <summary>#2639: Grund und Befundarten eines Eintrags sind begrenzt; der Grund verliert Zeilenumbrüche.</summary>
    [Test]
    procedure GateOverrideIsBounded;
    /// <summary>#2639: Ohne Text (auch nur Leerraum oder Zeilenumbrüche) gibt es keinen Grund.</summary>
    [Test]
    procedure GateReasonNeedsText;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Projects.Contract.Summary;

{ TAtlasProjectContractSummaryTests }

procedure TAtlasProjectContractSummaryTests.CreateFillsEmptySections;
var
  mSummary: TAtlasProjectSummary;
begin
  mSummary := TAtlasProjectSummary.Create('C:\Projekte\Kasse.dproj');
  Assert.AreEqual('C:\Projekte\Kasse.dproj', mSummary.Project);
  Assert.AreEqual(-1, mSummary.Vcs.Changed);
  Assert.AreEqual(-1, mSummary.Vcs.Behind);
  Assert.IsFalse(mSummary.Build.Known);
  Assert.IsFalse(mSummary.Ci.HasBuild);
  Assert.AreEqual(0, Integer(Length(mSummary.Trends.Points)));
end;

procedure TAtlasProjectContractSummaryTests.NameDropsFolderAndExtension;
var
  mSummary: TAtlasProjectSummary;
begin
  mSummary := TAtlasProjectSummary.Create('D:/Quellen/Lager.Verwaltung.dproj');
  Assert.AreEqual('Lager.Verwaltung', mSummary.Name);
  mSummary.Project := 'Ohne';
  Assert.AreEqual('Ohne', mSummary.Name);
end;

procedure TAtlasProjectContractSummaryTests.WorkingCopyNeedsKnownGitOrSvn;
var
  mVcs: TAtlasProjectVcs;
begin
  mVcs := TAtlasProjectVcs.Empty;
  mVcs.Kind := 'git';
  Assert.IsFalse(mVcs.InWorkingCopy);
  mVcs.Known := True;
  Assert.IsTrue(mVcs.InWorkingCopy);
  mVcs.Kind := 'none';
  Assert.IsFalse(mVcs.InWorkingCopy);
end;

procedure TAtlasProjectContractSummaryTests.TrendPointSetsAndClearsSeries;
var
  mPoint: TAtlasTrendPoint;
begin
  mPoint := TAtlasTrendPoint.Create(EncodeDate(2026, 11, 19), 7);
  Assert.AreEqual(7, mPoint.Build);
  mPoint.SetValue(TAtlasTrendSeries.Duration, 125);
  Assert.IsTrue(mPoint.Has[TAtlasTrendSeries.Duration]);
  Assert.AreEqual(125, mPoint.Values[TAtlasTrendSeries.Duration]);
  mPoint.Clear(TAtlasTrendSeries.Duration);
  Assert.IsFalse(mPoint.Has[TAtlasTrendSeries.Duration]);
  Assert.AreEqual(0, mPoint.Values[TAtlasTrendSeries.Duration]);
end;

procedure TAtlasProjectContractSummaryTests.PathsCleanAllowsUncertainFindings;
var
  mSetup: TAtlasProjectSetup;
begin
  mSetup := TAtlasProjectSetup.Empty;
  Assert.IsFalse(mSetup.PathsClean, 'ungeprüft');
  mSetup.Checked := True;
  mSetup.MissingUnitCount := 2;
  mSetup.UncertainUnitCount := 2;
  Assert.IsTrue(mSetup.PathsClean, 'nur unsichere Funde');
  mSetup.UndefinedDefineCount := 1;
  Assert.IsFalse(mSetup.PathsClean, 'Define ohne Quelle');
end;

procedure TAtlasProjectContractSummaryTests.FailedTestsWithoutDoublesAndTotal;
var
  mTests: TAtlasProjectTests;
  mFailure: TAtlasProjectTestFailure;
begin
  mTests := TAtlasProjectTests.Empty;
  mFailure := Default(TAtlasProjectTestFailure);
  mFailure.Test := 'Kasse.Tests.Summe';
  mTests.Failures := [mFailure, mFailure];
  mFailure.Test := '';
  mTests.Failures := mTests.Failures + [mFailure];
  Assert.AreEqual(1, Integer(Length(mTests.FailedTests)));
  Assert.AreEqual('Kasse.Tests.Summe', mTests.FailedTests[0]);
  mTests.Passed := 4;
  mTests.Failed := 2;
  mTests.Errors := 1;
  mTests.Skipped := 3;
  Assert.AreEqual(10, mTests.Total);
  mTests.Failures := nil;
end;

procedure TAtlasProjectContractSummaryTests.ReleaseRemembersNewestFirst;
var
  mRelease: TAtlasProjectRelease;
begin
  mRelease := TAtlasProjectRelease.Empty;
  mRelease.Remember('Release', 'Win32', '1.0.0.0', 1);
  mRelease.Remember('Release', 'Win64', '1.1.0.0', 2);
  mRelease.Remember('release', 'win32', '1.2.0.0', 3);
  Assert.IsTrue(mRelease.Known);
  Assert.AreEqual(2, Integer(Length(mRelease.Builds)));
  Assert.AreEqual('1.2.0.0', mRelease.Builds[0].Version);
  Assert.AreEqual('1.2.0.0', mRelease.VersionOf('Release', 'Win32'));
  Assert.AreEqual('', mRelease.VersionOf('Debug', 'Win32'));
  mRelease.Builds := nil;
end;

procedure TAtlasProjectContractSummaryTests.CiMatchesJobAndKnowsBuild;
var
  mCi: TAtlasProjectCi;
  mJob: TAtlasCiJob;
begin
  mCi := TAtlasProjectCi.Empty;
  mCi.Provider := 'jenkins';
  mCi.Server := 'https://ci.example';
  mCi.Job := 'team/kasse';
  mCi.Branch := 'main';
  mJob := TAtlasCiJob.Create('Jenkins', 'https://ci.example/', 'team/kasse', True, 'main');
  Assert.IsFalse(mCi.Matches(mJob), 'unbekannt');
  mCi.Known := True;
  Assert.IsTrue(mCi.Matches(mJob));
  Assert.IsFalse(mCi.HasBuild);
  mCi.Build.Number := 482;
  Assert.IsTrue(mCi.HasBuild);
end;

function Reference(const AConfiguration, APlatform, AKind: string; ADurationMs: Integer): TAtlasProjectBuildReference;
begin
  Result := Default(TAtlasProjectBuildReference);
  Result.Configuration := AConfiguration;
  Result.Platform := APlatform;
  Result.Kind := AKind;
  Result.DurationMs := ADurationMs;
end;

procedure TAtlasProjectContractSummaryTests.BuildRemembersReferencePerConfigurationPlatformAndKind;
var
  mBuild: TAtlasProjectBuild;
  mFound: TAtlasProjectBuildReference;
begin
  mBuild := TAtlasProjectBuild.Empty;
  Assert.IsFalse(mBuild.ReferenceOf('Release', 'Win32', 'build', mFound), 'ohne Stand');
  mBuild.Remember(Reference('Release', 'Win32', 'build', 41000));
  mBuild.Remember(Reference('Release', 'Win32', 'make', 3000));
  mBuild.Remember(Reference('Debug', 'Win32', 'build', 38000));
  Assert.AreEqual(3, Integer(Length(mBuild.References)));
  Assert.IsTrue(mBuild.ReferenceOf('release', 'WIN32', 'BUILD', mFound), 'Groß- und Kleinschreibung egal');
  Assert.AreEqual(41000, mFound.DurationMs);
  Assert.IsTrue(mBuild.ReferenceOf('Release', 'Win32', 'make', mFound));
  Assert.AreEqual(3000, mFound.DurationMs, 'eigene Art');
  Assert.IsFalse(mBuild.ReferenceOf('Release', 'Win64', 'build', mFound), 'andere Plattform');
  mBuild.Remember(Reference('Release', 'Win32', 'build', 44000));
  Assert.AreEqual(3, Integer(Length(mBuild.References)), 'ersetzt den alten Stand');
  Assert.AreEqual(44000, mBuild.References[0].DurationMs, 'neuester vorn');
  Assert.IsTrue(mBuild.ReferenceOf('Release', 'Win32', 'build', mFound));
  Assert.AreEqual(44000, mFound.DurationMs);
end;

procedure TAtlasProjectContractSummaryTests.BuildReferencesAreLimited;
var
  mBuild: TAtlasProjectBuild;
  mReference: TAtlasProjectBuildReference;
  mIndex: Integer;
begin
  mBuild := TAtlasProjectBuild.Empty;
  for mIndex := 1 to TAtlasProjectBuild.cMaxReferences + 3 do
  begin
    mBuild.Remember(Reference('Release', 'P' + IntToStr(mIndex), 'build', mIndex));
  end;
  Assert.AreEqual(TAtlasProjectBuild.cMaxReferences, Integer(Length(mBuild.References)));
  Assert.AreEqual('P' + IntToStr(TAtlasProjectBuild.cMaxReferences + 3), mBuild.References[0].Platform);
  mReference := Reference('Release', 'Win32', 'build', 1);
  for mIndex := 1 to TAtlasProjectBuild.cMaxMessages + 5 do
  begin
    mReference.Messages := mReference.Messages + ['W1000|a.pas|Text ' + IntToStr(mIndex)];
  end;
  mBuild.Remember(mReference);
  Assert.AreEqual(TAtlasProjectBuild.cMaxMessages, Integer(Length(mBuild.References[0].Messages)));
  Assert.AreEqual('W1000|a.pas|Text 1', mBuild.References[0].Messages[0], 'die ersten bleiben');
end;

function Override_(const AReason: string; ADay: Integer): TAtlasProjectGateOverride;
begin
  Result := Default(TAtlasProjectGateOverride);
  Result.At := EncodeDate(2026, 12, ADay);
  Result.Branch := 'main';
  Result.Commit := 'a1b2c3d';
  Result.Reason := AReason;
end;

procedure TAtlasProjectContractSummaryTests.GateRemembersOverridesNewestFirstAndIsLimited;
var
  mGate: TAtlasProjectGate;
  mDay: Integer;
begin
  mGate := TAtlasProjectGate.Empty;
  Assert.IsFalse(mGate.Known);
  for mDay := 1 to TAtlasProjectGate.cMaxOverrides + 2 do
  begin
    mGate.Remember(Override_('Grund ' + IntToStr(mDay), mDay));
  end;
  Assert.IsTrue(mGate.Known);
  Assert.AreEqual(TAtlasProjectGate.cMaxOverrides, Integer(Length(mGate.Overrides)), 'höchstens cMaxOverrides');
  Assert.AreEqual('Grund 12', mGate.Overrides[0].Reason, 'neueste vorn');
  Assert.AreEqual('Grund 3', mGate.Overrides[High(mGate.Overrides)].Reason, 'älteste fallen weg');
end;

procedure TAtlasProjectContractSummaryTests.GateReasonNeedsText;
begin
  Assert.IsFalse(TAtlasProjectGate.ReasonValid(''));
  Assert.IsFalse(TAtlasProjectGate.ReasonValid('   '));
  Assert.IsFalse(TAtlasProjectGate.ReasonValid(#13#10 + ' ' + #9));
  Assert.IsTrue(TAtlasProjectGate.ReasonValid('Probe für den Absturz'));
end;

procedure TAtlasProjectContractSummaryTests.GateOverrideIsBounded;
var
  mGate: TAtlasProjectGate;
  mEntry: TAtlasProjectGateOverride;
  mKind: TAtlasProjectGateKind;
  mIndex: Integer;
begin
  mEntry := Override_('Probe für' + #13#10 + 'den Absturz' + StringOfChar('x', 400), 1);
  for mIndex := 1 to TAtlasProjectGate.cMaxKinds + 3 do
  begin
    mKind.Rule := 'rule-' + IntToStr(mIndex);
    mKind.Count := mIndex;
    mEntry.Kinds := mEntry.Kinds + [mKind];
  end;
  mGate := TAtlasProjectGate.Empty;
  mGate.Remember(mEntry);
  Assert.IsTrue(Length(mGate.Overrides[0].Reason) <= TAtlasProjectGate.cMaxReasonLength, 'Grund gekürzt');
  Assert.IsTrue(mGate.Overrides[0].Reason.StartsWith('Probe für den Absturz'), 'Zeilenumbruch wird Leerzeichen');
  Assert.AreEqual(TAtlasProjectGate.cMaxKinds, Integer(Length(mGate.Overrides[0].Kinds)), 'Befundarten begrenzt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectContractSummaryTests);

end.
