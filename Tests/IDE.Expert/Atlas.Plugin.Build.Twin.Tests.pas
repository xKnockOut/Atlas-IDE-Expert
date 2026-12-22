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
    procedure ProgressCarriesTheErrorOfTheBuild;
    /// <summary>Gemerkt wird die letzte Zeile, die kein Fortschritt ist.</summary>
    [Test]
    procedure ProgressKeepsOtherText;
    [Test]
    procedure ProgressNamesTheWay;
    [Test]
    procedure OnlyASavedGroupIsBuilt;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.Matrix,
  Atlas.Plugin.Build.Contract.Twin,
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
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  mTarget.Config := 'Debug';
  Assert.AreEqual('--build "C:\G\A B.groupproj" --format json --build-mode make --build-way auto ' +
    '--build-script C:\T\Build-Ide.ps1 --platform Win64 --config Debug',
    TAtlasBuildTwin.Arguments('C:\G\A B.groupproj', mTarget, 'auto', 'C:\T\Build-Ide.ps1'));
  Assert.AreEqual('--build A.dproj --format json --build-mode make --build-way compiler',
    TAtlasBuildTwin.Arguments('A.dproj', Default(TAtlasTwinTarget), 'compiler', ''), 'nur, was es gibt');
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
  mTarget: TAtlasTwinTarget;
  mRows: TArray<TAtlasMatrixRow>;
begin
  mTarget := Default(TAtlasTwinTarget);
  mTarget.Platform := 'Win64';
  mTarget.Config := 'Debug';
  mRows := TAtlasBuildTwin.ParseProgress(cProjects, mTarget).Rows;
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual('C:\G\A.dproj', mRows[0].Combo.Project);
  Assert.AreEqual('Win64', mRows[0].Combo.Platform);
  Assert.AreEqual('Debug', mRows[1].Combo.Config);
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressMarksTheProjectBeingBuilt;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress(cProjects + cBuildingA, Default(TAtlasTwinTarget)).Rows;
  Assert.AreEqual(Ord(TAtlasMatrixState.Building), Ord(mRows[0].State));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressTakesOverFinishedSteps;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress(cProjects + cBuildingA + cStepA, Default(TAtlasTwinTarget)).Rows;
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Failed), Ord(mRows[0].State));
  Assert.AreEqual(1, mRows[0].Errors);
  Assert.AreEqual(Int64(3000), mRows[0].DurationMs);
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[1].State));
end;

procedure TAtlasTwinTests.ProgressIgnoresOtherTextAndHalfLines;
var
  mRows: TArray<TAtlasMatrixRow>;
begin
  mRows := TAtlasBuildTwin.ParseProgress('WARNUNG: irgendwas' + #10 + cProjects + '{"building":"C:\\G\\A.dp',
    Default(TAtlasTwinTarget)).Rows;
  Assert.AreEqual(2, Integer(Length(mRows)));
  Assert.AreEqual(Ord(TAtlasMatrixState.Pending), Ord(mRows[0].State));
end;

procedure TAtlasTwinTests.WithoutProjectListNoProgress;
var
  mProgress: TAtlasTwinProgress;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasBuildTwin.ParseProgress('', Default(TAtlasTwinTarget)).Rows)));
  mProgress := TAtlasBuildTwin.ParseProgress('Fehler', Default(TAtlasTwinTarget));
  Assert.AreEqual(0, Integer(Length(mProgress.Rows)));
  Assert.AreEqual('', mProgress.Error);
  Assert.AreEqual(Ord(TAtlasTwinWay.Unknown), Ord(mProgress.Way));
end;

procedure TAtlasTwinTests.ProgressCarriesTheErrorOfTheBuild;
begin
  Assert.AreEqual('Die Bau-IDE hat sich beendet.', TAtlasBuildTwin.ParseProgress(cProjects +
    '{"error":"Die Bau-IDE hat sich beendet."}'#10, Default(TAtlasTwinTarget)).Error);
end;

procedure TAtlasTwinTests.ProgressKeepsOtherText;
var
  mProgress: TAtlasTwinProgress;
begin
  mProgress := TAtlasBuildTwin.ParseProgress('atlas.json: unbekannt'#13#10'Runtime error 217'#13#10 +
    '{"way":"ide"}'#10#10, Default(TAtlasTwinTarget));
  Assert.AreEqual('Runtime error 217', mProgress.Text);
  Assert.AreEqual('', mProgress.Error);
end;

procedure TAtlasTwinTests.ProgressNamesTheWay;
begin
  Assert.AreEqual(Ord(TAtlasTwinWay.Compiler), Ord(TAtlasBuildTwin.ParseProgress('{"way":"compiler"}'#10 + cProjects,
    Default(TAtlasTwinTarget)).Way), 'die Zeile danach lässt ihn stehen');
  Assert.AreEqual(Ord(TAtlasTwinWay.SecondIde), Ord(TAtlasBuildTwin.ParseProgress('{"way":"ide"}',
    Default(TAtlasTwinTarget)).Way));
  Assert.AreEqual(Ord(TAtlasTwinWay.Unknown), Ord(TAtlasBuildTwin.ParseProgress('{"way":"anders"}',
    Default(TAtlasTwinTarget)).Way));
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
