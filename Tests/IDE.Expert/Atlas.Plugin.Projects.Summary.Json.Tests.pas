unit Atlas.Plugin.Projects.Summary.Json.Tests;

// Abschnitt der Projekt-Zusammenfassung ersetzen (ReplaceSection): übrige
// Felder bleiben in ihrer Reihenfolge, nil entfernt den Abschnitt, ungültiger
// Text gilt als leeres Objekt. Dazu Pfade unterhalb eines Projektordners und
// welche Trendreihen Nachkommastellen haben.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasSummaryJsonTests = class
  public
    [Test]
    procedure ReplacesTheSectionAndKeepsTheRest;
    [Test]
    procedure AddsAMissingSection;
    [Test]
    procedure NilRemovesTheSection;
    [Test]
    procedure InvalidTextCountsAsEmpty;
    [Test]
    procedure KeyIsTheHashOfTheNormalizedPath;
    [Test]
    procedure InFolderIgnoresCaseAndSeparators;
    [Test]
    procedure DurationAndMethodLengthHaveDecimals;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.Projects.Summary.Json;

{ TAtlasSummaryJsonTests }

function Section(const AName: string; AValue: Integer): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair(AName, TJSONNumber.Create(AValue));
end;

procedure TAtlasSummaryJsonTests.ReplacesTheSectionAndKeepsTheRest;
begin
  Assert.AreEqual('{"format":1,"other":{"a":1},"z":"x","continue":{"n":2}}',
    ReplaceSection('{"format":1,"continue":{"n":1},"other":{"a":1},"z":"x"}', 'continue', Section('n', 2)));
end;

procedure TAtlasSummaryJsonTests.AddsAMissingSection;
begin
  Assert.AreEqual('{"format":1,"issues":{"n":3}}', ReplaceSection('{"format":1}', 'issues', Section('n', 3)));
end;

procedure TAtlasSummaryJsonTests.NilRemovesTheSection;
begin
  Assert.AreEqual('{"format":1,"continue":{"n":1}}',
    ReplaceSection('{"format":1,"issueWork":[1],"continue":{"n":1}}', 'issueWork', nil));
end;

procedure TAtlasSummaryJsonTests.InvalidTextCountsAsEmpty;
begin
  Assert.AreEqual('{"unsaved":{"n":4}}', ReplaceSection('kein JSON', 'unsaved', Section('n', 4)));
  Assert.AreEqual('{"unsaved":{"n":5}}', ReplaceSection('', 'unsaved', Section('n', 5)));
  Assert.AreEqual('{}', ReplaceSection('[1,2]', 'unsaved', nil));
end;

procedure TAtlasSummaryJsonTests.InFolderIgnoresCaseAndSeparators;
begin
  Assert.IsTrue(SummaryInFolder('C:\Repo\App\Main.pas', 'c:/repo/app'));
  Assert.IsTrue(SummaryInFolder('c:/repo/app/sub/x.pas', 'C:\Repo\App\'));
  Assert.IsFalse(SummaryInFolder('C:\Repo\Apps\Main.pas', 'C:\Repo\App'), 'Nachbarordner');
  Assert.IsFalse(SummaryInFolder('C:\Repo\Main.pas', 'C:\Repo\App'));
  Assert.IsFalse(SummaryInFolder('', 'C:\Repo'));
  Assert.IsFalse(SummaryInFolder('C:\Repo\Main.pas', ''));
end;

procedure TAtlasSummaryJsonTests.DurationAndMethodLengthHaveDecimals;
begin
  Assert.IsTrue(cSummaryTrendDecimals[TAtlasTrendSeries.Duration]);
  Assert.IsTrue(cSummaryTrendDecimals[TAtlasTrendSeries.MethodLength]);
  Assert.IsFalse(cSummaryTrendDecimals[TAtlasTrendSeries.Warnings]);
  Assert.IsFalse(cSummaryTrendDecimals[TAtlasTrendSeries.RuleHits]);
  Assert.IsFalse(cSummaryTrendDecimals[TAtlasTrendSeries.Todos]);
end;

procedure TAtlasSummaryJsonTests.KeyIsTheHashOfTheNormalizedPath;
begin
  Assert.AreEqual('cea7b8ab83412c7a', SummaryKeyOf('C:\Projekte\Demo.dproj'));
  Assert.AreEqual('cea7b8ab83412c7a', SummaryKeyOf(' c:/projekte/demo.dproj '));
  // Nur ASCII-Buchstaben werden groß; Umlaute zählen wie geschrieben.
  Assert.AreEqual('dfab3d8087a2e100', SummaryKeyOf('C:\Projekte\Über.dproj'));
end;
initialization
  TDUnitX.RegisterTestFixture(TAtlasSummaryJsonTests);

end.
