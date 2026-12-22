unit Atlas.Plugin.Build.Twin.Tests;

// Tests der Rechnung des Bau-Zwillings (#2303): Ziele, Kommandozeile, Auswertung des JSON des Skripts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasTwinTests = class
  public
    [Test]
    procedure TargetsAreReadWithOrWithoutConfig;
    [Test]
    procedure TargetsDropEmptyAndDuplicates;
    [Test]
    procedure ArgumentsNameProjectTargetAndMode;
    [Test]
    procedure ResultBecomesOneRowPerStep;
    [Test]
    procedure RefusedStepIsNotBuiltWithReason;
    [Test]
    procedure StepNamesProjectAndBuiltFile;
    [Test]
    procedure SkippedStepNamesTheMissingProject;
    [Test]
    procedure NoStepsGivesTheTextAsError;
    [Test]
    procedure ProgressStartsWithAllProjectsWaiting;
    [Test]
    procedure ProgressMarksTheProjectBeingBuilt;
    [Test]
    procedure ProgressTakesOverFinishedSteps;
    [Test]
    procedure ProgressIgnoresOtherTextAndHalfLines;
    [Test]
    procedure WithoutProjectListNoProgress;
    [Test]
    procedure ProgressCarriesTheErrorOfTheScript;
    [Test]
    procedure OnlyASavedGroupIsBuilt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Twin;

const
  cResult =
    '{"ok":false,"summary":{"fatals":0,"errors":1,"warnings":1,"hints":0},"steps":[' +
    '{"project":"C:\\G\\Atlas.Common.dproj","ok":true,"seconds":38,"messages":' +
    '[{"severity":"warning","file":"A.pas","line":3,"code":"W1000","text":"alt"}]},' +
    '{"project":"C:\\G\\Atlas.Search.dproj","ok":false,"seconds":12,"messages":' +
    '[{"severity":"error","file":"B.pas","line":212,"code":"E2003","text":"Undeklariert"}]}]}';
  cRefused = '{"ok":false,"steps":[{"project":"C:\\G\\X.dproj","ok":false,"seconds":0,"reason":"nicht offen"}]}';
  cBuiltTests = '{"ok":true,"steps":[{"project":"C:\\G\\Atlas.Tests.dproj","ok":true,"seconds":4,' +
    '"output":"C:\\G\\Out\\Atlas.Tests.exe","messages":[]}]}';
  cSkipped = '{"ok":false,"steps":[{"project":"C:\\G\\X.dproj","ok":false,"seconds":0,' +
    '"skipped":"C:\\G\\Atlas.Common.dproj"}]}';
  // Fortschritt, wie ihn das Skript während des Laufs auf stderr schreibt: je Zeile ein JSON-Objekt.
  cProjects = '{"projects":["C:\\G\\A.dproj","C:\\G\\B.dproj"]}' + #13#10;
  cBuildingA = '{"building":"C:\\G\\A.dproj"}' + #13#10;
  cStepA = '{"step":{"project":"C:\\G\\A.dproj","ok":false,"seconds":3,"messages":' +
    '[{"severity":"error","file":"B.pas","line":2,"code":"E2003","text":"Undeklariert"}]}}' + #13#10;

procedure TAtlasTwinTests.TargetsAreReadWithOrWithoutConfig;
var
  mTargets: TArray<TAtlasTwinTarget>;
begin
  mTargets := TAtlasBuildTwin.ParseTargets('Win64/Debug, Win32');
  Assert.AreEqual(2, Integer(Length(mTargets)));
  Assert.AreEqual('Win64', mTargets[0].Platform);
  Assert.AreEqual('Debug', mTargets[0].Config);
  Assert.AreEqual('Win32', mTargets[1].Platform);
  Assert.AreEqual('', mTargets[1].Config);
  Assert.AreEqual('Win64/Debug', TAtlasBuildTwin.TargetName(mTargets[0]));
  Assert.AreEqual('Win32', TAtlasBuildTwin.TargetName(mTargets[1]));
end;

procedure TAtlasTwinTests.TargetsDropEmptyAndDuplicates;
begin
  Assert.AreEqual(1, Integer(Length(TAtlasBuildTwin.ParseTargets(' ; win64/debug ;; Win64/Debug,/Debug'))));
  Assert.AreEqual(0, Integer(Length(TAtlasBuildTwin.ParseTargets(''))));
end;

procedure TAtlasTwinTests.ArgumentsNameProjectTargetAndMode;
var
  mTarget: TAtlasTwinTarget;
  mArgs: string;
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  mTarget.Config := 'Debug';
  mArgs := TAtlasBuildTwin.Arguments('C:\T\Build-Ide.ps1', 'C:\G\A B.groupproj', mTarget, 'make');
  Assert.IsTrue(mArgs.Contains('-File C:\T\Build-Ide.ps1'), mArgs);
  Assert.IsTrue(mArgs.Contains('-Project "C:\G\A B.groupproj"'), mArgs);
  Assert.IsTrue(mArgs.Contains('-Platform Win64 -Configuration Debug -Mode make'), mArgs);
  Assert.IsTrue(mArgs.EndsWith('-ContinueOnError -Json'), mArgs);
  mTarget.Config := '';
  Assert.IsFalse(TAtlasBuildTwin.Arguments('s.ps1', 'p', mTarget, 'make').Contains('-Configuration'));
end;

procedure TAtlasTwinTests.ResultBecomesOneRowPerStep;
var
  mTarget: TAtlasTwinTarget;
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  Assert.IsTrue(TAtlasBuildTwin.ParseResult(cResult, mTarget, mRows, mError), mError);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('C:\G\Atlas.Common.dproj', mRows[0].Combo.Project);
  Assert.AreEqual('Win64', mRows[0].Combo.Platform);
  Assert.AreEqual(Ord(TAtlasMatrixState.Succeeded), Ord(mRows[0].State));
  Assert.AreEqual(Int64(38000), mRows[0].DurationMs);
  Assert.AreEqual(1, mRows[0].Warnings);
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(mRows[1].State));
  Assert.AreEqual(1, mRows[1].Errors);
  Assert.AreEqual(212, mRows[1].Messages[0].Line);
  Assert.AreEqual(Ord(TAtlasCompilerSeverity.Error), Ord(mRows[1].Messages[0].Severity));
end;

procedure TAtlasTwinTests.RefusedStepIsNotBuiltWithReason;
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  Assert.IsTrue(TAtlasBuildTwin.ParseResult(cRefused, Default(TAtlasTwinTarget), mRows, mError), mError);
  Assert.AreEqual(Ord(TAtlasMatrixState.NotBuilt), Ord(mRows[0].State));
  Assert.AreEqual('nicht offen', mRows[0].Reason);
end;

procedure TAtlasTwinTests.StepNamesProjectAndBuiltFile;
var
  mTarget: TAtlasTwinTarget;
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  mTarget.Config := 'Debug';
  Assert.IsTrue(TAtlasBuildTwin.ParseResult(cBuiltTests, mTarget, mRows, mError), mError);
  Assert.AreEqual('C:\G\Atlas.Tests.dproj', mRows[0].Combo.Project);
  Assert.AreEqual('Debug', mRows[0].Combo.Config);
  Assert.AreEqual('C:\G\Out\Atlas.Tests.exe', mRows[0].Output);
end;

procedure TAtlasTwinTests.SkippedStepNamesTheMissingProject;
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  Assert.IsTrue(TAtlasBuildTwin.ParseResult(cSkipped, Default(TAtlasTwinTarget), mRows, mError), mError);
  Assert.AreEqual(Ord(TAtlasMatrixState.Skipped), Ord(mRows[0].State));
  Assert.AreEqual('Atlas.Common', mRows[0].Reason);
end;

procedure TAtlasTwinTests.NoStepsGivesTheTextAsError;
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  Assert.IsFalse(TAtlasBuildTwin.ParseResult('Fehler: Project fehlt', Default(TAtlasTwinTarget), mRows, mError));
  Assert.AreEqual('Fehler: Project fehlt', mError);
  Assert.IsFalse(TAtlasBuildTwin.ParseResult('', Default(TAtlasTwinTarget), mRows, mError));
end;

procedure TAtlasTwinTests.ProgressStartsWithAllProjectsWaiting;
var
  mError: string;
  mTarget: TAtlasTwinTarget;
  mRows: TArray<TAtlasMatrixRow>;
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  mTarget.Config := 'Debug';
  mRows := TAtlasBuildTwin.ParseProgress(cProjects, mTarget, mError);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('C:\G\A.dproj', mRows[0].Combo.Project);
  Assert.AreEqual('Win64', mRows[0].Combo.Platform);
  Assert.AreEqual('Debug', mRows[1].Combo.Config);
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressMarksTheProjectBeingBuilt;
var
  mError: string;
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress(cProjects + cBuildingA, Default(TAtlasTwinTarget), mError);
  Assert.AreEqual(Ord(TAtlasMatrixState.Building), Ord(mRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressTakesOverFinishedSteps;
var
  mError: string;
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress(cProjects + cBuildingA + cStepA, Default(TAtlasTwinTarget), mError);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(mRows[0].State));
  Assert.AreEqual(1, mRows[0].Errors);
  Assert.AreEqual(Int64(3000), mRows[0].DurationMs);
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressIgnoresOtherTextAndHalfLines;
var
  mError: string;
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress('WARNUNG: irgendwas' + #10 + cProjects + '{"building":"C:\\G\\A.dp',
    Default(TAtlasTwinTarget), mError);
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[0].State));
end;

procedure TAtlasTwinTests.WithoutProjectListNoProgress;
var
  mError: string;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasBuildTwin.ParseProgress('', Default(TAtlasTwinTarget), mError))));
  Assert.AreEqual(0, Integer(Length(TAtlasBuildTwin.ParseProgress('Fehler', Default(TAtlasTwinTarget), mError))));
  Assert.AreEqual('', mError);
end;

procedure TAtlasTwinTests.ProgressCarriesTheErrorOfTheScript;
var
  mError: string;
begin
  TAtlasBuildTwin.ParseProgress(cProjects + '{"error":"Die Bau-IDE hat sich beendet."}'#10, Default(TAtlasTwinTarget),
    mError);
  Assert.AreEqual('Die Bau-IDE hat sich beendet.', mError);
end;

procedure TAtlasTwinTests.OnlyASavedGroupIsBuilt;
var
  mGroup: string;
begin
  mGroup := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString + '.groupproj');
  Assert.AreEqual('A.dproj', TAtlasBuildTwin.ProjectToBuild('', 'A.dproj'));
  Assert.AreEqual('A.dproj', TAtlasBuildTwin.ProjectToBuild('ProjectGroup1', 'A.dproj'),
    'die Vorgabegruppe der IDE hat keine Datei');
  Assert.AreEqual('A.dproj', TAtlasBuildTwin.ProjectToBuild(mGroup, 'A.dproj'), 'noch nie gespeichert');
  TFile.WriteAllText(mGroup, '');
  try
    Assert.AreEqual(mGroup, TAtlasBuildTwin.ProjectToBuild(mGroup, 'A.dproj'));
  finally
    TFile.Delete(mGroup);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTests);

end.
