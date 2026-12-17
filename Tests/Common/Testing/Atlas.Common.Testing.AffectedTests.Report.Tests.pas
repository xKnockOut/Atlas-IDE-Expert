unit Atlas.Common.Testing.AffectedTests.Report.Tests;

// Ausgabe der betroffenen Tests ohne Bestimmung: Format lesen, Bericht, JSON hin und zurück, --run-Argument;
// dazu Namen und Gründe der Typen; Testunits zu Units (#4053) mit dem Format fpclist.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAffectedReportTests = class
  public
    [Test]
    procedure ParsesFormats;
    [Test]
    procedure ReasonTextAndRunNames;
    [Test]
    procedure TextNamesTestsAndReasons;
    [Test]
    procedure JsonRoundTrip;
    [Test]
    procedure RunArgumentOnlyForSomeTests;
    [Test]
    procedure TextNamesTheUnitsAndTheDepth;
    [Test]
    procedure FpcListSeparatesOpenAndDelphiOnlyUnits;
    [Test]
    procedure FpcListWithoutListsNamesEveryUnitOnce;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Testing.AffectedTests.Types,
  Atlas.Common.Testing.AffectedTests.Report;

function Sample: TAffectedResult;
var
  mTest: TAffectedTest;
  mReason: TAffectedReason;
begin
  Result := Default(TAffectedResult);
  Result.Base := 'HEAD';
  Result.Depth := 2;
  mReason := Default(TAffectedReason);
  mReason.Change := 'TBasis.Rechne';
  mReason.Path := TArray<string>.Create('TBasis.Rechne', 'TBasisTests.Rechnet');
  mReason.Inferred := True;
  mTest := Default(TAffectedTest);
  mTest.Name := 'BasisTests.TBasisTests.Rechnet';
  mTest.UnitName := 'BasisTests';
  mTest.Fixture := 'TBasisTests';
  mTest.Method := 'Rechnet';
  mTest.RunNames := TArray<string>.Create('BasisTests.TBasisTests.Rechnet');
  mTest.Line := 7;
  mTest.Reasons := [mReason];
  Result.Tests := [mTest, mTest];
end;

/// <summary>Ganze Testunits wie bei get_affected_tests mit units (#4053).</summary>
function UnitsSample: TAffectedResult;
var
  mName: string;
  mTest: TAffectedTest;
begin
  Result := Default(TAffectedResult);
  Result.Units := TArray<string>.Create('Basis');
  for mName in TArray<string>.Create('Zeta.Tests', 'Offen.Tests', 'Alpha.Tests', 'Fenster.Tests', 'Alpha.Tests') do
  begin
    mTest := Default(TAffectedTest);
    mTest.Name := mName;
    mTest.UnitName := mName;
    mTest.RunNames := TArray<string>.Create(mName);
    Result.Tests := Result.Tests + [mTest];
  end;
end;

{ TAffectedReportTests }

procedure TAffectedReportTests.ParsesFormats;
var
  mFormat: TAffectedFormat;
begin
  Assert.IsTrue(TAffectedReport.TryParseFormat('', mFormat));
  Assert.AreEqual<TAffectedFormat>(TAffectedFormat.Text, mFormat);
  Assert.IsTrue(TAffectedReport.TryParseFormat('Json', mFormat));
  Assert.AreEqual<TAffectedFormat>(TAffectedFormat.Json, mFormat);
  Assert.IsTrue(TAffectedReport.TryParseFormat('FpcList', mFormat));
  Assert.AreEqual<TAffectedFormat>(TAffectedFormat.FpcList, mFormat);
  Assert.IsFalse(TAffectedReport.TryParseFormat('csv', mFormat));
end;

procedure TAffectedReportTests.ReasonTextAndRunNames;
var
  mResult: TAffectedResult;
begin
  mResult := Sample;
  Assert.AreEqual('TBasis.Rechne' + cAffectedArrow + 'TBasisTests.Rechnet',
    mResult.Tests[0].Reasons[0].Text.Substring(0, Length('TBasis.Rechne' + cAffectedArrow + 'TBasisTests.Rechnet')));
  Assert.IsTrue(mResult.Tests[0].Reasons[0].Text.Length > Length('TBasis.Rechne' + cAffectedArrow +
    'TBasisTests.Rechnet'), 'erschlossen wird vermerkt');
  Assert.AreEqual(1, Integer(Length(mResult.RunNames)), 'ohne Doppelte');
end;

procedure TAffectedReportTests.TextNamesTestsAndReasons;
var
  mText: string;
begin
  mText := TAffectedReport.ToText(Sample);
  Assert.IsTrue(mText.Contains('  BasisTests.TBasisTests.Rechnet'));
  Assert.IsTrue(mText.Contains('    ← TBasis.Rechne'));
  Assert.IsTrue(mText.Contains('run_tests tests: BasisTests.TBasisTests.Rechnet'));
end;

procedure TAffectedReportTests.JsonRoundTrip;
var
  mJson: TJSONObject;
  mBack: TAffectedResult;
begin
  mJson := TAffectedReport.ToJson(Sample);
  try
    mBack := TAffectedReport.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual('HEAD', mBack.Base);
  Assert.AreEqual(2, mBack.Depth);
  Assert.AreEqual(2, Integer(Length(mBack.Tests)));
  Assert.AreEqual('Rechnet', mBack.Tests[0].Method);
  Assert.AreEqual(7, mBack.Tests[0].Line);
  Assert.IsTrue(mBack.Tests[0].Reasons[0].Inferred);
  Assert.AreEqual(2, Integer(Length(mBack.Tests[0].Reasons[0].Path)));
  mJson := TAffectedReport.ToJson(UnitsSample);
  try
    mBack := TAffectedReport.FromJson(mJson);
  finally
    mJson.Free;
  end;
  Assert.AreEqual('Basis', string.Join(',', mBack.Units));
end;

procedure TAffectedReportTests.RunArgumentOnlyForSomeTests;
var
  mResult: TAffectedResult;
  mArgument: string;
begin
  mResult := Sample;
  Assert.IsTrue(TAffectedReport.DUnitXArgument(mResult, mArgument));
  Assert.AreEqual('--run:BasisTests.TBasisTests.Rechnet', mArgument);
  Assert.AreEqual(mArgument, TAffectedReport.Render(mResult, TAffectedFormat.DUnitX));
  mResult.All := True;
  Assert.IsTrue(TAffectedReport.DUnitXArgument(mResult, mArgument));
  Assert.AreEqual('', mArgument, 'alle Tests: ohne Argument');
end;

procedure TAffectedReportTests.TextNamesTheUnitsAndTheDepth;
var
  mResult: TAffectedResult;
begin
  mResult := UnitsSample;
  Assert.StartsWith('5 Testunits binden Basis ein (über alle Ebenen):', TAffectedReport.ToText(mResult));
  mResult.Depth := 1;
  mResult.Tests := nil;
  Assert.StartsWith('Keine Testunit bindet Basis ein (bis Tiefe 1).', TAffectedReport.ToText(mResult));
end;

procedure TAffectedReportTests.FpcListSeparatesOpenAndDelphiOnlyUnits;
var
  mLists: TAffectedFpcLists;
  mLines: TArray<string>;
begin
  mLists := TAffectedFpcLists.Parse('# Kopf' + sLineBreak + 'Zeta.Tests' + sLineBreak + sLineBreak + 'Alpha.Tests',
    '# Kopf' + sLineBreak + 'Offen.Tests'#9'Laufzeit'#9'dauert');
  mLines := TAffectedReport.FpcList(UnitsSample, mLists).Split([sLineBreak]);
  Assert.AreEqual(8, Integer(Length(mLines)), string.Join('|', mLines));
  Assert.StartsWith('# 5 Testunits binden Basis ein', mLines[0]);
  Assert.AreEqual('Alpha.Tests', mLines[1]);
  Assert.AreEqual('Zeta.Tests', mLines[2]);
  Assert.StartsWith('# Bindet ein, läuft unter FPC nicht', mLines[3]);
  Assert.AreEqual('# Offen.Tests'#9'Laufzeit', mLines[4]);
  Assert.StartsWith('# Nur unter Delphi', mLines[5]);
  Assert.AreEqual('# Fenster.Tests', mLines[6]);
  Assert.AreEqual('', mLines[7], 'Zeilenende am Schluss');
end;

procedure TAffectedReportTests.FpcListWithoutListsNamesEveryUnitOnce;
var
  mText: string;
begin
  mText := TAffectedReport.Render(UnitsSample, TAffectedFormat.FpcList);
  Assert.IsTrue(mText.Contains(sLineBreak + 'Alpha.Tests' + sLineBreak + 'Fenster.Tests' + sLineBreak +
    'Offen.Tests' + sLineBreak + 'Zeta.Tests' + sLineBreak), mText);
  Assert.IsFalse(mText.Contains('Nur unter Delphi'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAffectedReportTests);

end.
