unit Atlas.Common.Diagnostics.CheckCache.Tests;

// Zähler des Befund-Caches (#3957): Summen, Anzeige als Markdown (Gründe nur, wenn sie vorkamen) und JSON; ohne
// gezählte Dateien keine Zeile.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Diagnostics.CheckCache;

type
  [TestFixture]
  TCheckCacheCountsTests = class
  private
    /// <summary>10 übernommen, 3 nur Rümpfe-Regeln, 2 projektweite Regeln, 1 geändert, 4 verwendete Unit.</summary>
    function Sample: TCheckCacheCounts;
  public
    [Test]
    procedure NoFilesNoText;
    [Test]
    procedure TotalsCountEveryFileOnce;
    [Test]
    procedure MarkdownNamesOnlyReasonsThatOccur;
    [Test]
    procedure JsonHasEveryReason;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json;

function TCheckCacheCountsTests.Sample: TCheckCacheCounts;
begin
  Result := Default(TCheckCacheCounts);
  Result.Files[TCheckCacheResult.Reused] := 10;
  Result.Files[TCheckCacheResult.BodyRules] := 3;
  Result.Files[TCheckCacheResult.ProjectRules] := 2;
  Result.Files[TCheckCacheResult.FileChanged] := 1;
  Result.Files[TCheckCacheResult.UsedUnitChanged] := 4;
end;

procedure TCheckCacheCountsTests.NoFilesNoText;
var
  mCounts: TCheckCacheCounts;
begin
  mCounts := Default(TCheckCacheCounts);
  Assert.AreEqual(0, mCounts.Total);
  Assert.AreEqual('', mCounts.ToMarkdown);
end;

procedure TCheckCacheCountsTests.TotalsCountEveryFileOnce;
begin
  Assert.AreEqual(20, Sample.Total);
  Assert.AreEqual(5, Sample.Checked);
end;

procedure TCheckCacheCountsTests.MarkdownNamesOnlyReasonsThatOccur;
var
  mText: string;
begin
  mText := Sample.ToMarkdown;
  Assert.Contains(mText, '- Befund-Cache: 10 von 20 Dateien ohne Prüfung übernommen'#10);
  Assert.Contains(mText, '5 Dateien, davon 3 nur mit Regeln, die fremde Rümpfe lesen'#10);
  Assert.Contains(mText, '- Ganz geprüft: 5 Dateien (geändert 1, verwendete Unit geändert 4)'#10);
  Assert.DoesNotContain(mText, 'Stichprobe');
end;

procedure TCheckCacheCountsTests.JsonHasEveryReason;
var
  mJson: TJSONObject;
  mChecked: TJSONObject;
begin
  mJson := Sample.ToJson;
  try
    Assert.AreEqual(10, TJsonRead.IntOr(mJson, 'reused', -1));
    Assert.AreEqual(3, TJsonRead.IntOr(mJson, 'bodyRules', -1));
    Assert.AreEqual(2, TJsonRead.IntOr(mJson, 'projectRules', -1));
    mChecked := TJsonRead.Obj(mJson, 'checked');
    Assert.AreEqual(5, TJsonRead.IntOr(mChecked, 'total', -1));
    Assert.AreEqual(1, TJsonRead.IntOr(mChecked, 'changed', -1));
    Assert.AreEqual(4, TJsonRead.IntOr(mChecked, 'usedUnitChanged', -1));
    Assert.AreEqual(0, TJsonRead.IntOr(mChecked, 'new', -1), 'auch Gründe ohne Datei');
  finally
    mJson.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCheckCacheCountsTests);

end.
