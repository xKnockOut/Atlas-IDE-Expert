unit Lsp.Adapters.IdeIndex.Tests;

// Tests für den Index aus gemeinsamem Symbolindex und Ersatz-Units der IDE: Lesen findet beide, Ändern und
// Speicherzahlen gehen nur an den gemeinsamen, die Generation zählt jede Änderung.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract;

type
  [TestFixture]
  TIdeIndexTests = class
  private
    FShared: ISymbolIndex;
    FIde: ISymbolIndex;
    FIndex: ISymbolIndex;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Units, Symbole und Nachfahren: zuerst der gemeinsame Index, dann die Ersatz-Units.</summary>
    [Test]
    procedure ReadingJoinsBoth;
    /// <summary>Kennen beide die Unit, gilt der gemeinsame Index.</summary>
    [Test]
    procedure SharedUnitWins;
    [Test]
    procedure WithoutIdeUnitsSharedSnapshotIsPassedOn;
    /// <summary>AddUnit, AddUnitUnless, Aliase und RemoveFile ändern nur den gemeinsamen Index.</summary>
    [Test]
    procedure ChangesGoToSharedIndex;
    [Test]
    procedure BudgetAndMemoryAreShared;
    [Test]
    procedure GenerationCountsBoth;
    [Test]
    procedure UsagesComeFromSharedIndex;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Index.SymbolIndex,
  Lsp.Adapters.IdeIndex;

const
  cHauptFile = 'C:\P\Haupt.pas';
  cIdeFile = 'atlas-ide:Vendor.Grid.pas';

  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TBasis = class'#10 +
    '  end;'#10 +
    '  TKunde = class(TBasis)'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure Nutze(K: TKunde);'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitIde =
    'unit Vendor.Grid;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TGrid = class(TBasis)'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';

/// <summary>Namen der Dateien von AFound, mit Leerzeichen getrennt.</summary>
function FilesOf(const AFound: TArray<TSymbolLocation>): string;
var
  mLocation: TSymbolLocation;
begin
  Result := '';
  for mLocation in AFound do
  begin
    Result := Trim(Result + ' ' + mLocation.FileName);
  end;
end;

/// <summary>Unit ohne Deklarationen mit dem Namen AName.</summary>
function EmptyUnit(const AName, AFileName: string): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText('unit ' + AName + ';'#10'interface'#10'implementation'#10'end.', AFileName,
    nil);
end;

{ TIdeIndexTests }

procedure TIdeIndexTests.Setup;
begin
  FShared := TSymbolIndex.Create;
  FShared.AddUnit(TIndexExtractor.ExtractText(cUnitHaupt, cHauptFile, nil, nil, True));
  FIde := TSymbolIndex.Create;
  FIde.AddUnit(TIndexExtractor.ExtractText(cUnitIde, cIdeFile, nil, nil, True));
  FIndex := TIdeIndex.Create(FShared, FIde);
end;

procedure TIdeIndexTests.TearDown;
begin
  FIndex := nil;
  FIde := nil;
  FShared := nil;
end;

procedure TIdeIndexTests.ReadingJoinsBoth;
var
  mUnits: TArray<TUnitIndex>;
  mUnit: TUnitIndex;
  mIsClass: TSymbolMatch;
begin
  mUnits := FIndex.Units;
  Assert.AreEqual(2, Integer(Length(mUnits)));
  Assert.AreEqual(cHauptFile, mUnits[0].FileName);
  Assert.AreEqual(cIdeFile, mUnits[1].FileName);
  Assert.AreEqual(2, FIndex.UnitCount);
  Assert.AreEqual(FShared.SymbolCount + FIde.SymbolCount, FIndex.SymbolCount);
  Assert.IsTrue(FIndex.FindFile(cIdeFile, mUnit));
  Assert.AreEqual('Vendor.Grid', mUnit.UnitName);
  Assert.AreEqual(cIdeFile, FilesOf(FIndex.FindSymbols('TGrid')));
  Assert.AreEqual(cHauptFile + ' ' + cIdeFile, FilesOf(FIndex.Descendants('TBasis')));
  mIsClass :=
    function(const ASymbol: TIndexSymbol): Boolean
    begin
      Result := ASymbol.Kind = TIndexSymbolKind.ClassType;
    end;
  Assert.IsTrue(FIndex.HasSymbol('TKunde', mIsClass));
  Assert.IsTrue(FIndex.HasSymbol('TGrid', mIsClass));
  Assert.IsFalse(FIndex.HasSymbol('TFehlt', mIsClass));
end;

procedure TIdeIndexTests.SharedUnitWins;
const
  cFile = 'C:\Vendor\Vendor.Grid.pas';
var
  mUnit: TUnitIndex;
begin
  FShared.AddUnit(EmptyUnit('Vendor.Grid', cFile));
  Assert.IsTrue(FIndex.FindUnit('Vendor.Grid', mUnit));
  Assert.AreEqual(cFile, mUnit.FileName);
end;

procedure TIdeIndexTests.WithoutIdeUnitsSharedSnapshotIsPassedOn;
begin
  FIde.RemoveFile(cIdeFile);
  // Derselbe Schnappschuss, keine Kopie: Units läuft bei jeder Vervollständigung.
  Assert.AreEqual<Pointer>(Pointer(FShared.Units), Pointer(FIndex.Units));
end;

procedure TIdeIndexTests.ChangesGoToSharedIndex;
var
  mUnit: TUnitIndex;
begin
  FIndex.AddUnit(EmptyUnit('Neu', 'C:\P\Neu.pas'));
  Assert.IsTrue(FShared.FindUnit('Neu', mUnit));
  Assert.IsFalse(FIndex.AddUnitUnless(EmptyUnit('Neu2', 'C:\P\Neu.pas'),
    function(const AExisting: TUnitIndex): Boolean
    begin
      Result := AExisting.UnitName = 'Neu';
    end));
  Assert.IsFalse(FShared.FindUnit('Neu2', mUnit), 'der vorhandene Stand bleibt');
  FIndex.AddUnitAliases([TPair<string, string>.Create('AltName', 'Neu')]);
  Assert.IsTrue(FShared.FindUnit('AltName', mUnit));
  FIndex.RemoveFile('C:\P\Neu.pas');
  Assert.IsFalse(FShared.FindUnit('Neu', mUnit));
  // Eine Ersatz-Unit lässt sich so nicht entfernen.
  FIndex.RemoveFile(cIdeFile);
  Assert.IsTrue(FIndex.FindUnit('Vendor.Grid', mUnit));
  Assert.AreEqual(1, FIde.UnitCount);
end;

procedure TIdeIndexTests.BudgetAndMemoryAreShared;
begin
  Assert.AreEqual(FShared.MemoryBytes, FIndex.MemoryBytes);
  Assert.AreEqual(FShared.MemoryParts.ProjectBytes, FIndex.MemoryParts.ProjectBytes);
  Assert.IsTrue(FIndex.MemoryBytes > 0);
  Assert.AreEqual(0, FIndex.CompactCount);
  Assert.AreEqual(0, FIndex.OffloadedCount);
  FIndex.SetBudget(1);
  Assert.AreEqual(Int64(1), FShared.Budget);
  Assert.AreEqual(Int64(1), FIndex.Budget);
  Assert.AreEqual(Int64(0), FIde.Budget);
  // Über dem Budget hält der gemeinsame Index seine Unit kompakt; die Ersatz-Unit zählt nicht mit.
  Assert.AreEqual(1, FIndex.CompactCount);
  Assert.AreEqual(FShared.OffloadedCount, FIndex.OffloadedCount);
  Assert.AreEqual(0, Integer(Length(FIndex.UnavailableUnits)));
end;

procedure TIdeIndexTests.GenerationCountsBoth;
var
  mBefore: Int64;
begin
  mBefore := FIndex.Generation;
  FShared.AddUnit(EmptyUnit('Neu', 'C:\P\Neu.pas'));
  Assert.IsTrue(FIndex.Generation > mBefore);
  mBefore := FIndex.Generation;
  FIde.AddUnit(EmptyUnit('Vendor.Neu', 'atlas-ide:Vendor.Neu.pas'));
  Assert.IsTrue(FIndex.Generation > mBefore);
end;

procedure TIdeIndexTests.UsagesComeFromSharedIndex;
begin
  // TBasis steht in beiden Units, gezählt sind nur die Verwendungen im Projekt.
  Assert.IsTrue(FIndex.UsageCount('TBasis') > 0);
  Assert.AreEqual(FShared.UsageCount('TBasis'), FIndex.UsageCount('TBasis'));
  Assert.AreEqual(UpperCase(cHauptFile), string.Join('|', FIndex.UsageFiles('TBasis')), 'Schlüssel des Index');
  Assert.IsTrue(FIndex.UsagesCounted(cHauptFile));
  Assert.IsFalse(FIndex.UsagesCounted(cIdeFile));
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeIndexTests);

end.
