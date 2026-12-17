unit Atlas.Common.DocCoverage.Report.Tests;

// Tests des Berichts zur Doku-Abdeckung (#2428): Markdown mit Gesamtzahl, Ordnern bzw. Units und Lücken, JSON
// mit Signatur, Datei, Zeile und Verwendungen je Lücke.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDocCoverageReportTests = class
  public
    /// <summary>Gesamt, Ordnertabelle, Lücken und „weitere“.</summary>
    [Test]
    procedure MarkdownShowsTotalsFoldersAndGaps;
    /// <summary>Ein Ordner: Tabelle je Unit; ohne Lücken ein Satz.</summary>
    [Test]
    procedure MarkdownWithOneFolderShowsUnits;
    /// <summary>Alle Felder im JSON, Zeilen ab 1.</summary>
    [Test]
    procedure JsonHasGapDetails;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.DocCoverage.Analysis,
  Atlas.Common.DocCoverage.Report;

function Count(const AName: string; ATotal, ADocumented: Integer): TDocCoverageCount;
begin
  Result.Name := AName;
  Result.Total := ATotal;
  Result.Documented := ADocumented;
end;

function Gap(const AName, AFile: string; ALine, AReferences: Integer): TDocGap;
begin
  Result.Name := AName;
  Result.Kind := 'method';
  Result.Signature := 'procedure ' + AName;
  Result.FileName := AFile;
  Result.Line := ALine;
  Result.References := AReferences;
end;

function Sample: TDocCoverageResult;
begin
  Result := Default(TDocCoverageResult);
  Result.Total := 4;
  Result.Documented := 3;
  Result.Folders := [Count('Index', 3, 3), Count('Rules', 1, 0)];
  Result.Units := [Count('Atlas.Index', 3, 3), Count('Atlas.Rules', 1, 0)];
  Result.Gaps := [Gap('TRule.Report', 'Rules/Atlas.Rules.pas', 214, 97)];
  Result.GapCount := 3;
end;

procedure TDocCoverageReportTests.MarkdownShowsTotalsFoldersAndGaps;
var
  mText: string;
begin
  mText := TDocCoverageReport.Markdown(Sample, 'Atlas.Common', TDocCoverageVisibility.Public);
  Assert.Contains(mText, '# Doku-Abdeckung Atlas.Common (public, published): 75 % (3 von 4)');
  Assert.Contains(mText, '| Index | 100 % | 3 | 3 |');
  Assert.Contains(mText, '| Rules | 0 % | 0 | 1 |');
  Assert.Contains(mText, '| 97 | `TRule.Report` | method | Rules/Atlas.Rules.pas:214 |');
  Assert.Contains(mText, '… 2 weitere');
  Assert.IsFalse(mText.Contains('Atlas.Index |'), 'mehrere Ordner: keine Unit-Tabelle');
  // Alle Sichtbarkeiten (#4023).
  mText := TDocCoverageReport.Markdown(Sample, 'Atlas.Common', TDocCoverageVisibility.All);
  Assert.Contains(mText, '# Doku-Abdeckung Atlas.Common (all): 75 % (3 von 4)');
  Assert.Contains(TDocCoverageReport.Json(Sample, TDocCoverageVisibility.All), '"visibility":"all"');
end;

procedure TDocCoverageReportTests.MarkdownWithOneFolderShowsUnits;
var
  mResult: TDocCoverageResult;
  mText: string;
begin
  mResult := Sample;
  mResult.Folders := [Count('.', 4, 3)];
  mResult.Gaps := nil;
  mResult.GapCount := 0;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := TDocCoverageReport.Markdown(mResult, '', TDocCoverageVisibility.Protected);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
  end;
  Assert.Contains(mText, '# Documentation coverage (protected, public, published): 75 % (3 of 4)');
  Assert.Contains(mText, '| Atlas.Rules | 0 % | 0 | 1 |');
  Assert.Contains(mText, 'No gaps.');
end;

procedure TDocCoverageReportTests.JsonHasGapDetails;
var
  mJson: TJSONObject;
  mGap: TJSONObject;
begin
  mJson := TJSONObject.ParseJSONValue(TDocCoverageReport.Json(Sample, TDocCoverageVisibility.Public)) as
    TJSONObject;
  try
    Assert.AreEqual(1, mJson.GetValue<Integer>('format'));
    Assert.AreEqual('public', mJson.GetValue<string>('visibility'));
    Assert.AreEqual(4, mJson.GetValue<Integer>('total'));
    Assert.AreEqual(3, mJson.GetValue<Integer>('documented'));
    Assert.AreEqual(75.0, mJson.GetValue<Double>('percent'), 0.001);
    Assert.AreEqual(3, mJson.GetValue<Integer>('gapCount'));
    Assert.AreEqual(2, mJson.GetValue<TJSONArray>('folders').Count);
    Assert.AreEqual('Rules', mJson.GetValue<TJSONArray>('folders').Items[1].GetValue<string>('name'));
    Assert.AreEqual(2, mJson.GetValue<TJSONArray>('units').Count);
    mGap := mJson.GetValue<TJSONArray>('gaps').Items[0] as TJSONObject;
    Assert.AreEqual('TRule.Report', mGap.GetValue<string>('name'));
    Assert.AreEqual('method', mGap.GetValue<string>('kind'));
    Assert.AreEqual('procedure TRule.Report', mGap.GetValue<string>('signature'));
    Assert.AreEqual('Rules/Atlas.Rules.pas', mGap.GetValue<string>('file'));
    Assert.AreEqual(214, mGap.GetValue<Integer>('line'));
    Assert.AreEqual(97, mGap.GetValue<Integer>('references'));
  finally
    mJson.Free;
  end;
end;

end.
