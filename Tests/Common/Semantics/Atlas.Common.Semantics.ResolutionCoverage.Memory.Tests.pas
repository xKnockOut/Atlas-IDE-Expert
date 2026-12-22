unit Atlas.Common.Semantics.ResolutionCoverage.Memory.Tests;

// Tests des Gedächtnisses der Auflösungszählung (#3958): Eine zweite Zählung übernimmt Units mit gleichem Schlüssel,
// zählt nur geänderte neu, und die Datei neben dem Index-Cache überlebt den Neustart.

interface

uses
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.ResolutionCoverage,
  Atlas.Common.Semantics.ResolutionCoverage.Memory;

type
  [TestFixture]
  TResolutionStoreTests = class
  private
    FIndex: ISymbolIndex;
    FTexts: TDictionary<string, string>;
    FStore: TResolutionStore;
    FFolder: string;
    /// <summary>Unit AName mit dem Rumpf ABody in Index und Texte.</summary>
    procedure AddUnit(const AName, ABody: string);
    /// <summary>Zählung aller Units mit dem Gedächtnis FStore; Schlüssel ist der Text der Unit.</summary>
    function Counted: TResolutionCoverage;
    /// <summary>Datei des Gedächtnisses im Testordner.</summary>
    function StoreFile: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SecondCountTakesUnchangedUnits;
    /// <summary>Nur die geänderte Unit wird neu gezählt; Summe und Reihenfolge wie ohne Gedächtnis.</summary>
    [Test]
    procedure ChangedUnitIsCountedAgain;
    [Test]
    procedure SavedCountsSurviveRestart;
    [Test]
    procedure DamagedFileGivesEmptyStore;
    [Test]
    procedure OtherFormatGivesEmptyStore;
    /// <summary>Units, die es nicht mehr gibt, stehen nach Retain nicht mehr im Gedächtnis.</summary>
    [Test]
    procedure RetainDropsRemovedUnits;
    [Test]
    procedure FileLiesBesideTheIndexCache;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cFolder = 'C:\R\';
  cSure = '  Lauf(V);';
  cUnknown = '  V.Machwas;';

procedure TResolutionStoreTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FTexts := TDictionary<string, string>.Create;
  FStore := TResolutionStore.Create;
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-resolution-' + TGUID.NewGuid.ToString);
  AddUnit('Klar', cSure);
  AddUnit('Unklar', cUnknown);
end;

procedure TResolutionStoreTests.TearDown;
begin
  FreeAndNil(FStore);
  FreeAndNil(FTexts);
  FIndex := nil;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TResolutionStoreTests.AddUnit(const AName, ABody: string);
var
  mText: string;
begin
  mText := 'unit ' + AName + ';'#10'interface'#10'implementation'#10'procedure Lauf(V: Variant);'#10'begin'#10 +
    ABody + #10'end;'#10'end.';
  FTexts.AddOrSetValue(cFolder + AName + '.pas', mText);
  FIndex.AddUnit(TIndexExtractor.ExtractText(mText, cFolder + AName + '.pas', nil));
end;

function TResolutionStoreTests.StoreFile: string;
begin
  Result := TResolutionStore.FileBeside(TPath.Combine(FFolder, 'index-1.atlasidx'));
end;

function TResolutionStoreTests.Counted: TResolutionCoverage;
var
  mOptions: TResolutionCoverageOptions;
  mTexts: TDictionary<string, string>;
begin
  mTexts := FTexts;
  mOptions := TResolutionCoverageOptions.Default;
  mOptions.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := mTexts.TryGetValue(AFileName, AText);
    end;
  mOptions.Memory := FStore.MemoryFor(
    function(const AUnit: TUnitIndex; const AText: string): string
    begin
      Result := AText;
    end);
  Result := TResolutionCoverageAnalysis.Analyze(FIndex, mOptions);
end;

procedure TResolutionStoreTests.SecondCountTakesUnchangedUnits;
var
  mFirst, mSecond: TResolutionCoverage;
begin
  mFirst := Counted;
  Assert.AreEqual(2, mFirst.Counted);
  mSecond := Counted;
  Assert.AreEqual(0, mSecond.Counted, 'nichts geändert, nichts neu gezählt');
  Assert.AreEqual(mFirst.Total.Usages, mSecond.Total.Usages);
  Assert.AreEqual(mFirst.Total.Unresolved, mSecond.Total.Unresolved);
  Assert.AreEqual(2, Integer(Length(mSecond.Units)));
  Assert.AreEqual('Unklar', mSecond.Units[0].UnitName);
  Assert.AreEqual(mFirst.Units[0].Reasons[TResolutionReason.UnknownType],
    mSecond.Units[0].Reasons[TResolutionReason.UnknownType]);
end;

procedure TResolutionStoreTests.ChangedUnitIsCountedAgain;
var
  mFirst, mSecond: TResolutionCoverage;
begin
  mFirst := Counted;
  AddUnit('Klar', cSure + #10 + cSure);
  mSecond := Counted;
  Assert.AreEqual(1, mSecond.Counted);
  Assert.AreEqual(mFirst.Total.Usages + 2, mSecond.Total.Usages, 'Lauf und V kommen dazu');
  Assert.AreEqual(mFirst.Total.Unresolved, mSecond.Total.Unresolved);
end;

procedure TResolutionStoreTests.SavedCountsSurviveRestart;
var
  mFirst, mSecond: TResolutionCoverage;
begin
  mFirst := Counted;
  Assert.IsTrue(FStore.Save(StoreFile));
  FreeAndNil(FStore);
  FStore := TResolutionStore.Create;
  Assert.IsTrue(FStore.Load(StoreFile));
  Assert.AreEqual(2, FStore.Count);
  mSecond := Counted;
  Assert.AreEqual(0, mSecond.Counted);
  Assert.AreEqual(mFirst.Total.Usages, mSecond.Total.Usages);
  Assert.AreEqual(mFirst.Total.Sure, mSecond.Total.Sure);
  Assert.AreEqual(mFirst.Units[0].FileName, mSecond.Units[0].FileName);
  Assert.AreEqual(mFirst.Total.Reasons[TResolutionReason.UnknownType],
    mSecond.Total.Reasons[TResolutionReason.UnknownType]);
end;

procedure TResolutionStoreTests.DamagedFileGivesEmptyStore;
begin
  ForceDirectories(FFolder);
  TFile.WriteAllText(StoreFile, '{"format": 1, "units": [', TEncoding.UTF8);
  Assert.IsFalse(FStore.Load(StoreFile));
  Assert.AreEqual(0, FStore.Count);
  Assert.IsFalse(FStore.Load(StoreFile + '.fehlt'));
end;

procedure TResolutionStoreTests.OtherFormatGivesEmptyStore;
begin
  ForceDirectories(FFolder);
  TFile.WriteAllText(StoreFile, '{"format": 0, "units": [{"unit": "A", "file": "A.pas", "key": "k", "counts": []}]}',
    TEncoding.UTF8);
  Assert.IsFalse(FStore.Load(StoreFile));
  Assert.AreEqual(0, FStore.Count);
end;

procedure TResolutionStoreTests.RetainDropsRemovedUnits;
var
  mFirst: TResolutionCoverage;
begin
  mFirst := Counted;
  FStore.Retain(Copy(mFirst.Units, 0, 1));
  Assert.AreEqual(1, FStore.Count);
  Assert.AreEqual(1, Counted.Counted, 'die entfernte Unit zählt neu');
end;

procedure TResolutionStoreTests.FileLiesBesideTheIndexCache;
begin
  Assert.AreEqual(TPath.Combine(FFolder, 'resolution-1.atlasidx'), StoreFile);
end;

initialization
  TDUnitX.RegisterTestFixture(TResolutionStoreTests);

end.
