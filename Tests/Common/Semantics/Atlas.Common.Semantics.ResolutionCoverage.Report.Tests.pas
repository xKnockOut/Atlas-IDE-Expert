unit Atlas.Common.Semantics.ResolutionCoverage.Report.Tests;

// Tests des Berichts zur Auflösungsgüte (#3958, TResolutionCoverageReport): Markdown und JSON.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.ResolutionCoverage;

type
  [TestFixture]
  TResolutionCoverageReportTests = class
  private
    FOldLanguage: TTextLanguage;
    function Sample: TResolutionCoverage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure MarkdownHasTotalReasonsAndUnits;
    [Test]
    procedure MarkdownLimitsUnits;
    [Test]
    procedure MarkdownPointsToGapsForMissingUnits;
    [Test]
    procedure MarkdownWithoutUsagesSaysSo;
    [Test]
    procedure MarkdownIsGermanInGermanProcess;
    [Test]
    procedure JsonHasAllNumbers;
    /// <summary>Zähler mit dem Wert 0 stehen im JSON: Wer ein Feld direkt liest, findet es immer.</summary>
    [Test]
    procedure JsonHasZeroCounters;
    [Test]
    procedure ShareIsRoundedDown;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Semantics.ResolutionCoverage.Report;

function UnitOf(const AName: string; AUsages, AUncertain, AUnresolved: Integer): TUnitResolution;
begin
  Result := Default(TUnitResolution);
  Result.UnitName := AName;
  Result.FileName := 'C:\P\' + AName + '.pas';
  Result.Usages := AUsages;
  Result.Uncertain := AUncertain;
  Result.Unresolved := AUnresolved;
  Result.Sure := AUsages - AUncertain - AUnresolved;
end;

function TResolutionCoverageReportTests.Sample: TResolutionCoverage;
var
  mWorst, mMiddle, mGood: TUnitResolution;
begin
  mWorst := UnitOf('UKasseDruck', 100, 0, 30);
  mWorst.Reasons[TResolutionReason.WithStatement] := 21;
  mWorst.Reasons[TResolutionReason.MissingUnit] := 9;
  mMiddle := UnitOf('UParser', 200, 10, 0);
  mMiddle.Reasons[TResolutionReason.Ambiguous] := 10;
  mGood := UnitOf('UMain', 700, 0, 0);
  Result := Default(TResolutionCoverage);
  Result.Generation := 7;
  Result.Units := [mWorst, mMiddle, mGood];
  Result.Total := Default(TUnitResolution);
  Result.Total.AddCounts(mWorst);
  Result.Total.AddCounts(mMiddle);
  Result.Total.AddCounts(mGood);
end;

procedure TResolutionCoverageReportTests.Setup;
begin
  FOldLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
end;

procedure TResolutionCoverageReportTests.TearDown;
begin
  TAtlasLocale.Use(FOldLanguage);
end;

procedure TResolutionCoverageReportTests.MarkdownHasTotalReasonsAndUnits;
var
  mText: string;
begin
  mText := TResolutionCoverageReport.Markdown(Sample, 0);
  Assert.Contains(mText, '# Resolution: 96.0 % of 1000 usages resolved uniquely (3 units)');
  Assert.Contains(mText, 'Uncertain: 10, unresolved: 30');
  Assert.Contains(mText, '| `with` statement | 21 |');
  Assert.Contains(mText, '| ambiguous overload | 10 |');
  Assert.Contains(mText, '| `UKasseDruck` | 100 | 70.0 % | 0 | 30 | `with` statement (21), missing unit (9) |');
  Assert.IsTrue(Pos('`UKasseDruck`', mText) < Pos('`UParser`', mText), 'schlechteste zuerst');
  Assert.Contains(mText, 'rename_symbol');
end;

procedure TResolutionCoverageReportTests.MarkdownLimitsUnits;
var
  mText: string;
begin
  mText := TResolutionCoverageReport.Markdown(Sample, 1);
  Assert.Contains(mText, '`UKasseDruck`');
  Assert.IsFalse(mText.Contains('`UParser`'), 'Limit 1');
  Assert.Contains(mText, '… 2 more');
end;

procedure TResolutionCoverageReportTests.MarkdownPointsToGapsForMissingUnits;
var
  mResult: TResolutionCoverage;
begin
  mResult := Sample;
  Assert.Contains(TResolutionCoverageReport.Markdown(mResult, 0), 'section "gaps"');
  mResult.Total.Reasons[TResolutionReason.MissingUnit] := 0;
  Assert.IsFalse(TResolutionCoverageReport.Markdown(mResult, 0).Contains('section "gaps"'));
end;

procedure TResolutionCoverageReportTests.MarkdownWithoutUsagesSaysSo;
var
  mResult: TResolutionCoverage;
  mText: string;
begin
  mResult := Default(TResolutionCoverage);
  mResult.Unreadable := 2;
  mText := TResolutionCoverageReport.Markdown(mResult, 0);
  Assert.Contains(mText, '# Resolution: no usages counted');
  Assert.Contains(mText, '2 units could not be read');
  Assert.IsFalse(mText.Contains('|'), 'keine Tabelle');
end;

procedure TResolutionCoverageReportTests.MarkdownIsGermanInGermanProcess;
var
  mText: string;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  mText := TResolutionCoverageReport.Markdown(Sample, 0);
  Assert.Contains(mText, '# Auflösung: 96,0 % von 1000 Verwendungen eindeutig (3 Units)');
  Assert.Contains(mText, 'with-Anweisung');
end;

procedure TResolutionCoverageReportTests.JsonHasAllNumbers;
var
  mRoot, mTotal, mFirst: TJSONObject;
begin
  mRoot := TJsonRead.ParseObject(TResolutionCoverageReport.Json(Sample, 0));
  try
    Assert.AreEqual(1, TJsonRead.Int(mRoot, 'format'));
    Assert.AreEqual('resolution', TJsonRead.Text(mRoot, 'section'));
    Assert.AreEqual(3, TJsonRead.Int(mRoot, 'unitCount'));
    mTotal := TJsonRead.Obj(mRoot, 'total');
    Assert.AreEqual(1000, TJsonRead.Int(mTotal, 'usages'));
    Assert.AreEqual(960, TJsonRead.Int(mTotal, 'sure'));
    Assert.AreEqual(960, TJsonRead.Int(mTotal, 'sharePermille'));
    Assert.AreEqual(21, TJsonRead.Int(TJsonRead.Obj(mTotal, 'reasons'), 'with'));
    Assert.AreEqual(0, TJsonRead.Int(TJsonRead.Obj(mTotal, 'reasons'), 'generic'));
    mFirst := TJsonRead.Objects(mRoot, 'units')[0];
    Assert.AreEqual('UKasseDruck', TJsonRead.Text(mFirst, 'unit'));
    Assert.AreEqual('C:\P\UKasseDruck.pas', TJsonRead.Text(mFirst, 'file'));
    Assert.AreEqual(30, TJsonRead.Int(mFirst, 'unresolved'));
    Assert.AreEqual('with', TJsonRead.Strings(mFirst, 'topReasons')[0]);
  finally
    mRoot.Free;
  end;
end;

procedure TResolutionCoverageReportTests.JsonHasZeroCounters;
var
  mResult: TResolutionCoverage;
  mRoot, mCounts, mReasons: TJSONObject;
  mReason: string;
begin
  mResult := Default(TResolutionCoverage);
  mResult.Units := [UnitOf('A', 0, 0, 0)];
  mRoot := TJsonRead.ParseObject(TResolutionCoverageReport.Json(mResult, 0));
  try
    Assert.IsTrue(mRoot.GetValue('generation') <> nil, 'generation');
    Assert.IsTrue(mRoot.GetValue('unreadable') <> nil, 'unreadable');
    for mCounts in TArray<TJSONObject>.Create(TJsonRead.Obj(mRoot, 'total'), TJsonRead.Objects(mRoot, 'units')[0]) do
    begin
      Assert.IsTrue(mCounts.GetValue('usages') <> nil, 'usages');
      Assert.IsTrue(mCounts.GetValue('sure') <> nil, 'sure');
      Assert.IsTrue(mCounts.GetValue('uncertain') <> nil, 'uncertain');
      Assert.IsTrue(mCounts.GetValue('unresolved') <> nil, 'unresolved');
      Assert.IsTrue(mCounts.GetValue('sharePermille') <> nil, 'sharePermille');
      mReasons := TJsonRead.Obj(mCounts, 'reasons');
      for mReason in TArray<string>.Create('with', 'generic', 'missingUnit', 'unknownType') do
      begin
        Assert.IsTrue(mReasons.GetValue(mReason) <> nil, 'reasons.' + mReason);
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

procedure TResolutionCoverageReportTests.ShareIsRoundedDown;
begin
  Assert.AreEqual('99.9 %', TResolutionCoverageReport.PercentText(UnitOf('A', 10000, 1, 0)));
  Assert.AreEqual('100.0 %', TResolutionCoverageReport.PercentText(UnitOf('A', 0, 0, 0)));
end;

initialization
  TDUnitX.RegisterTestFixture(TResolutionCoverageReportTests);

end.
