unit Atlas.Plugin.UnitProfile.Layout.Tests;

// Reiter „Atlas“ (#2654), Rechnungen: Pascal-Dateien, Datei des Reiters (auch für die .dpr eines Projekts),
// Einstellung der Abschnitte, Reihenfolge der Abschnitte, Sortierung der Zeilen nach Schwere, Spalten nach Breite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasUnitProfileLayoutTests = class
  public
    [Test]
    [TestCase('pas', 'C:\Q\Kunden.pas,True')]
    [TestCase('dpr', 'Projekt.DPR,True')]
    [TestCase('dpk', 'Paket.dpk,True')]
    [TestCase('dfm', 'Kunden.dfm,False')]
    [TestCase('inc', 'Defines.inc,False')]
    procedure PascalFiles(const AFileName: string; AExpected: Boolean);
    [Test]
    procedure UnitKeepsItsOwnFile;
    [Test]
    procedure ProjectShowsItsSource;
    [Test]
    procedure WithoutPascalFileNothing;
    [Test]
    procedure NormalizeKeepsKnownInFixedOrder;
    [Test]
    procedure HeadIsAlwaysShown;
    [Test]
    procedure ArrangeByOrderThenIdAndDropsUnselected;
    [Test]
    procedure FindingsSortedBySeverityThenLine;
    [Test]
    procedure TwoColumnsFromThreshold;
  end;

implementation

uses
  Atlas.Plugin.UnitProfile.Contract,
  Atlas.Plugin.UnitProfile.Layout;

{ TAtlasUnitProfileLayoutTests }

procedure TAtlasUnitProfileLayoutTests.PascalFiles(const AFileName: string; AExpected: Boolean);
begin
  Assert.AreEqual(AExpected, TAtlasUnitProfileLayout.IsPascalFile(AFileName));
end;

procedure TAtlasUnitProfileLayoutTests.UnitKeepsItsOwnFile;
begin
  Assert.AreEqual('C:\Q\Kunden.pas', TAtlasUnitProfileLayout.ProfileFile('C:\Q\Kunden.pas',
    TArray<string>.Create('C:\Q\Kunden.dfm', 'C:\Q\Andere.pas')));
end;

procedure TAtlasUnitProfileLayoutTests.ProjectShowsItsSource;
begin
  // Die IDE nennt für den Editor der .dpr die Projektdatei (.dproj) des Moduls.
  Assert.AreEqual('C:\Q\Projekt.dpr', TAtlasUnitProfileLayout.ProfileFile('C:\Q\Projekt.dproj',
    TArray<string>.Create('C:\Q\Projekt.dproj', 'C:\Q\Projekt.dpr')));
  Assert.AreEqual('C:\Q\Paket.dpk', TAtlasUnitProfileLayout.ProfileFile('C:\Q\Paket.dproj',
    TArray<string>.Create('C:\Q\Paket.dpk')));
end;

procedure TAtlasUnitProfileLayoutTests.WithoutPascalFileNothing;
begin
  Assert.AreEqual('', TAtlasUnitProfileLayout.ProfileFile('C:\Q\Gruppe.groupproj',
    TArray<string>.Create('C:\Q\Gruppe.groupproj')));
  Assert.AreEqual('', TAtlasUnitProfileLayout.ProfileFile('', nil));
end;

procedure TAtlasUnitProfileLayoutTests.NormalizeKeepsKnownInFixedOrder;
begin
  Assert.AreEqual('findings,tests,docs', TAtlasUnitProfileLayout.Normalize(' Docs, unbekannt,tests ,findings,docs'));
  Assert.AreEqual('', TAtlasUnitProfileLayout.Normalize(''));
  Assert.AreEqual(TAtlasUnitProfileLayout.cAllSections,
    TAtlasUnitProfileLayout.Normalize(TAtlasUnitProfileLayout.cAllSections));
end;

procedure TAtlasUnitProfileLayoutTests.HeadIsAlwaysShown;
begin
  Assert.IsTrue(TAtlasUnitProfileLayout.Shows('head', ''));
  Assert.IsTrue(TAtlasUnitProfileLayout.Shows('metrics', 'findings, metrics'));
  Assert.IsFalse(TAtlasUnitProfileLayout.Shows('tests', 'findings,metrics'));
end;

procedure TAtlasUnitProfileLayoutTests.ArrangeByOrderThenIdAndDropsUnselected;
var
  mInfos: TAtlasUnitProfileSectionInfos;
  mOrder: TArray<Integer>;
begin
  mInfos := TAtlasUnitProfileSectionInfos.Create(
    TAtlasUnitProfileSectionInfo.Create('tests', 30),
    TAtlasUnitProfileSectionInfo.Create('metrics', 20),
    TAtlasUnitProfileSectionInfo.Create('head', 0),
    TAtlasUnitProfileSectionInfo.Create('findings', 20),
    TAtlasUnitProfileSectionInfo.Create('docs', 50));
  mOrder := TAtlasUnitProfileLayout.Arrange(mInfos, 'findings,metrics,docs');
  Assert.AreEqual(4, Integer(Length(mOrder)));
  Assert.AreEqual(2, mOrder[0]);
  Assert.AreEqual(3, mOrder[1]);
  Assert.AreEqual(1, mOrder[2]);
  Assert.AreEqual(4, mOrder[3]);
end;

procedure TAtlasUnitProfileLayoutTests.FindingsSortedBySeverityThenLine;
var
  mItems: TAtlasUnitProfileItems;
begin
  mItems := TAtlasUnitProfileItems.Create(
    TAtlasUnitProfileItem.Create('naming-prefix', 'L 88', TAtlasUnitProfileMark.Hint, '', 87, 0),
    TAtlasUnitProfileItem.Create('magic-number', 'L201', TAtlasUnitProfileMark.Warning, '', 200, 0),
    TAtlasUnitProfileItem.Create('metric-method-length', 'L120', TAtlasUnitProfileMark.Warning, '', 119, 0),
    TAtlasUnitProfileItem.Create('E2003', 'L 12', TAtlasUnitProfileMark.Error, '', 11, 0));
  mItems := TAtlasUnitProfileLayout.Sorted(mItems);
  Assert.AreEqual('E2003', mItems[0].Text);
  Assert.AreEqual('metric-method-length', mItems[1].Text);
  Assert.AreEqual('magic-number', mItems[2].Text);
  Assert.AreEqual('naming-prefix', mItems[3].Text);
end;

procedure TAtlasUnitProfileLayoutTests.TwoColumnsFromThreshold;
begin
  Assert.AreEqual(1, TAtlasUnitProfileLayout.Columns(TAtlasUnitProfileLayout.cTwoColumnWidth - 1));
  Assert.AreEqual(2, TAtlasUnitProfileLayout.Columns(TAtlasUnitProfileLayout.cTwoColumnWidth));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasUnitProfileLayoutTests);

end.
