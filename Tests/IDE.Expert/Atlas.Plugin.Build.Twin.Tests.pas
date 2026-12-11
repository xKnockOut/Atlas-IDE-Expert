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
    procedure NoStepsGivesTheTextAsError;
  end;

implementation

uses
  System.SysUtils,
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
  Assert.AreEqual('Atlas.Common', mRows[0].Combo.Config);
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

procedure TAtlasTwinTests.NoStepsGivesTheTextAsError;
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  Assert.IsFalse(TAtlasBuildTwin.ParseResult('Fehler: Project fehlt', Default(TAtlasTwinTarget), mRows, mError));
  Assert.AreEqual('Fehler: Project fehlt', mError);
  Assert.IsFalse(TAtlasBuildTwin.ParseResult('', Default(TAtlasTwinTarget), mRows, mError));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTests);

end.
