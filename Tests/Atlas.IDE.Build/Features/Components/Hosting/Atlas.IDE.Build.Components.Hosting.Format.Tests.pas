unit Atlas.IDE.Build.Components.Hosting.Format.Tests;

// Texte des Fensters „Atlas Components“ (#3618) (Atlas.IDE.Build.Components.Hosting.Format und .Texts): Kopf der
// Gruppen, Zellen, Detailbereich und Statuszeile, auf Englisch und Deutsch.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsFormatTests = class
  private
    FSavedLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure GroupHeaderNamesGroupAndCount;
    [Test]
    procedure MissingDetailsShowAsMissing;
    [Test]
    procedure UsedByIsEmptyWithoutUsers;
    [Test]
    procedure EmptyNameShowsNoNameText;
    [Test]
    procedure DetailsHaveUpToThreeLines;
    [Test]
    procedure StatusShowsCountsTargetAndMap;
    [Test]
    procedure StatusShowsShownOnlyWhenFiltered;
    [Test]
    procedure StatusWithoutMapHasNoMapPart;
    [Test]
    procedure ShortNameKeepsFileOnly;
    [Test]
    procedure TextsExistInBothLanguages;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Format,
  Atlas.IDE.Build.Components.Hosting.Texts;

function Row(const AName, AVersion, ALicense: string): TAtlasComponentRow;
begin
  Result := Default(TAtlasComponentRow);
  Result.Name := AName;
  Result.Version := AVersion;
  Result.License := ALicense;
  Result.MissingVersion := AVersion = '';
  Result.MissingLicense := ALicense = '';
end;

function SampleSet: TAtlasComponentsSet;
begin
  Result := Default(TAtlasComponentsSet);
  Result.Root := 'Kasse';
  Result.Configuration := 'Release';
  Result.Platform := 'Win64';
  Result.MapState := TAtlasComponentMapState.Reconciled;
  Result.MapFile := 'C:\P\Kasse.map';
  Result.Rows := [Row('Spring4D', '2.0', 'Apache-2.0'), Row('Zeos', '', ''), Row('Vcl', '13.0', 'Embarcadero')];
end;

{ TAtlasComponentsFormatTests }

procedure TAtlasComponentsFormatTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasComponentsFormatTests.TearDown;
begin
  TAtlasStrings.Language := FSavedLanguage;
end;

procedure TAtlasComponentsFormatTests.GroupHeaderNamesGroupAndCount;
begin
  Assert.AreEqual('Libraries · 3', TAtlasComponentsFormat.GroupHeader(TAtlasComponentOrigin.ThirdParty, 3));
  Assert.AreEqual('Embarcadero', TAtlasComponentsFormat.OriginCaption(TAtlasComponentOrigin.Installation));
end;

procedure TAtlasComponentsFormatTests.MissingDetailsShowAsMissing;
var
  mRow: TAtlasComponentRow;
begin
  mRow := Row('Zeos', '', '');
  Assert.AreEqual('missing', TAtlasComponentsFormat.VersionCell(mRow));
  Assert.AreEqual('missing', TAtlasComponentsFormat.LicenseCell(mRow));
  mRow := Row('Zeos', '8.0', 'MPL-2.0');
  Assert.AreEqual('8.0', TAtlasComponentsFormat.VersionCell(mRow));
  Assert.AreEqual('MPL-2.0', TAtlasComponentsFormat.LicenseCell(mRow));
end;

procedure TAtlasComponentsFormatTests.EmptyNameShowsNoNameText;
var
  mRow: TAtlasComponentRow;
begin
  // Eine Komponente ohne Namen stand als leere Zeile unter dem Gruppenkopf.
  mRow := Row('', '37.0', 'Embarcadero EULA');
  Assert.AreEqual('(no name)', TAtlasComponentsFormat.NameCell(mRow));
  Assert.IsTrue(TAtlasComponentsFormat.Details(mRow).StartsWith('(no name) 37.0'), 'Detailbereich');
  mRow.Name := 'Delphi VCL';
  Assert.AreEqual('Delphi VCL', TAtlasComponentsFormat.NameCell(mRow));
  TAtlasStrings.Language := TAtlasLanguage.German;
  mRow.Name := ' ';
  Assert.AreEqual('(ohne Namen)', TAtlasComponentsFormat.NameCell(mRow));
end;

procedure TAtlasComponentsFormatTests.UsedByIsEmptyWithoutUsers;
var
  mRow: TAtlasComponentRow;
begin
  mRow := Row('Zeos', '8.0', 'MPL-2.0');
  Assert.AreEqual('', TAtlasComponentsFormat.UsedByCell(mRow));
  mRow.UsedBy := 7;
  Assert.AreEqual('7', TAtlasComponentsFormat.UsedByCell(mRow));
end;

procedure TAtlasComponentsFormatTests.DetailsHaveUpToThreeLines;
var
  mRow: TAtlasComponentRow;
  mText: string;
begin
  mRow := Row('Zeos', '', 'MPL-2.0');
  mText := TAtlasComponentsFormat.Details(mRow);
  Assert.AreEqual('Zeos no version · MPL-2.0', mText);
  Assert.AreEqual(1, Integer(Length(mText.Split([sLineBreak]))), 'ohne Lieferant, Nutzer und Ordner nur eine Zeile');
  mRow.Supplier := 'Zeos Team';
  mRow.UsedBy := 4;
  mRow.Folder := 'C:\Lib\Zeos';
  mText := TAtlasComponentsFormat.Details(mRow);
  Assert.AreEqual(3, Integer(Length(mText.Split([sLineBreak]))));
  Assert.IsTrue(mText.Contains('Supplier Zeos Team'), mText);
  Assert.IsTrue(mText.Contains('used by 4 units'), mText);
  Assert.IsTrue(mText.Contains('Folder: C:\Lib\Zeos'), mText);
end;

procedure TAtlasComponentsFormatTests.StatusShowsCountsTargetAndMap;
var
  mText: string;
begin
  mText := TAtlasComponentsFormat.Status(SampleSet, 3);
  Assert.IsTrue(mText.StartsWith('3 components · 1 details missing'), mText);
  Assert.IsTrue(mText.Contains('Kasse (Release, Win64)'), mText);
  Assert.IsTrue(mText.Contains('checked with Kasse.map'), mText);
  Assert.IsFalse(mText.Contains('shown'), mText);
end;

procedure TAtlasComponentsFormatTests.StatusShowsShownOnlyWhenFiltered;
var
  mText: string;
begin
  mText := TAtlasComponentsFormat.Status(SampleSet, 1);
  Assert.IsTrue(mText.Contains('1 of 3 shown'), mText);
end;

procedure TAtlasComponentsFormatTests.StatusWithoutMapHasNoMapPart;
var
  mSet: TAtlasComponentsSet;
  mText: string;
begin
  mSet := SampleSet;
  mSet.MapState := TAtlasComponentMapState.NotUsed;
  mText := TAtlasComponentsFormat.Status(mSet, 3);
  Assert.IsFalse(mText.Contains('checked with'), mText);
  mSet.MapState := TAtlasComponentMapState.NotFound;
  Assert.IsTrue(TAtlasComponentsFormat.Status(mSet, 3).Contains('map file not found'));
  mSet.MapState := TAtlasComponentMapState.Stale;
  Assert.IsTrue(TAtlasComponentsFormat.Status(mSet, 3).Contains('is older than the source'));
end;

procedure TAtlasComponentsFormatTests.TextsExistInBothLanguages;
var
  mId: TAtlasComponentsTextId;
  mLanguage: TAtlasLanguage;
begin
  for mLanguage := Low(TAtlasLanguage) to High(TAtlasLanguage) do
  begin
    TAtlasStrings.Language := mLanguage;
    for mId := Low(TAtlasComponentsTextId) to High(TAtlasComponentsTextId) do
    begin
      Assert.AreNotEqual('', TAtlasComponentsStrings.Text(mId), Format('Text %d', [Ord(mId)]));
    end;
  end;
end;

procedure TAtlasComponentsFormatTests.ShortNameKeepsFileOnly;
begin
  Assert.AreEqual('Kasse.map', TAtlasComponentsFormat.ShortName('C:\P\Win64\Kasse.map'));
  Assert.AreEqual('Kasse.map', TAtlasComponentsFormat.ShortName('C:/P/Win64/Kasse.map'));
  Assert.AreEqual('', TAtlasComponentsFormat.ShortName(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsFormatTests);

end.
