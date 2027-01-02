unit Lsp.Internals.Completion.TypeFit.Libraries.Tests;

// Tests der Vervollständigung nach dem erwarteten Typ mit Bibliotheks-Units wie im Handtest 2.3.4 (#3503):
// erwarteter Typ aus einer nicht eingebundenen Unit, abstrakte Klassen, VCL und FMX im selben Index, Ziel der
// Zuweisung bei breitem Typ, Methoden von TObject.

interface

uses
  DUnitX.TestFramework,
  Lsp.Adapters.Completion.TestSupport;

type
  [TestFixture]
  TLspCompletionTypeFitLibrariesTests = class(TLspCompletionTestCase)
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>#3503 Punkt 1: AMemo.Lines := ohne System.Classes in uses bietet TStringList mit uses-Eintrag.
    /// </summary>
    [Test]
    procedure DescendantFromUnusedLibraryUnit;
    /// <summary>#3503 Punkt 1: Steht der erwartete Typ auch in einer Ersatz-Unit gleichen Namens, bleibt er
    /// eindeutig.</summary>
    [Test]
    procedure SameUnitTwiceIsNotAmbiguous;
    /// <summary>#3503 Punkt 2: Abstrakte Klassen passen nur lose, ohne .Create und hinter den konkreten.</summary>
    [Test]
    procedure AbstractClassWithoutCreate;
    /// <summary>#3503 Punkt 3: Im VCL-Projekt keine FMX-Units und keine Units anderer Plattformen.</summary>
    [Test]
    procedure VclProjectHidesFmxUnits;
    /// <summary>#3503 Punkt 3: Im FMX-Projekt keine VCL-Units.</summary>
    [Test]
    procedure FmxProjectHidesVclUnits;
    /// <summary>Auch Helfer aus FMX-Units bietet ein VCL-Projekt nicht an (#4612).</summary>
    [Test]
    procedure VclProjectHidesFmxHelpers;
    /// <summary>#3503 Punkt 4: Bei Result := mit TObject steht Result nicht unter „Passt zu“.</summary>
    [Test]
    procedure ResultDoesNotFitItselfForObject;
    /// <summary>#3503 Punkt 5: Bei erwartetem TObject passen die Methoden von TObject nicht.</summary>
    [Test]
    procedure ObjectMethodsDoNotFitObject;
    /// <summary>#3504, #4103: Bei breitem erwartetem Typ (über 30.000 Nachfahren im Index) liest die Liste
    /// höchstens so viele Indexsymbole, wie sie Einträge hat, nicht jeden Nachfahren. Gezählt statt gestoppt:
    /// unabhängig von der Last des Rechners.</summary>
    [Test]
    procedure BroadExpectedTypeReadsFewIndexSymbols;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.NameIndex,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Completion.Contract;

const
  cSystem =
    'unit System;'#13#10'interface'#13#10'type'#13#10 +
    '  TObject = class;'#13#10'  TClass = class of TObject;'#13#10 +
    '  TObject = class'#13#10'  public'#13#10'    function ClassType: TClass;'#13#10 +
    '    class function InitInstance(Instance: Pointer): TObject;'#13#10 +
    '    class function NewInstance: TObject; virtual;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
  cClasses =
    'unit System.Classes;'#13#10'interface'#13#10'type'#13#10 +
    '  TPersistent = class(TObject)'#13#10'  end;'#13#10 +
    '  TStrings = class(TPersistent)'#13#10'  protected'#13#10 +
    '    function GetCount: Integer; virtual; abstract;'#13#10'  end;'#13#10 +
    '  TStringList = class(TStrings)'#13#10'  protected'#13#10 +
    '    function GetCount: Integer; override;'#13#10'  end;'#13#10 +
    'implementation'#13#10 +
    'function TStringList.GetCount: Integer; begin Result := 0; end;'#13#10'end.';
  cStdCtrls =
    'unit Vcl.StdCtrls;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TCustomComboBoxStrings = class(TStrings)'#13#10'  protected'#13#10 +
    '    function GetCount: Integer; override;'#13#10'  public'#13#10 +
    '    function Add(const S: string): Integer; virtual; abstract;'#13#10'  end;'#13#10 +
    '  TMemo = class(TObject)'#13#10'  private'#13#10'    FLines: TStrings;'#13#10'  public'#13#10 +
    '    property Lines: TStrings read FLines write FLines;'#13#10'  end;'#13#10 +
    '  TGroupBox = class(TObject)'#13#10'  end;'#13#10 +
    'implementation'#13#10 +
    'function TCustomComboBoxStrings.GetCount: Integer; begin Result := 0; end;'#13#10'end.';
  cFmxStdCtrls =
    'unit FMX.StdCtrls;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TGroupBox = class(TObject)'#13#10'  end;'#13#10 +
    '  TFmxStrings = class(TStringList)'#13#10'  end;'#13#10 +
    '  TMemo = class(TObject)'#13#10'  private'#13#10'    FLines: TStrings;'#13#10'  public'#13#10 +
    '    property Lines: TStrings read FLines write FLines;'#13#10'  end;'#13#10 +
    'implementation'#13#10'end.';
  cGridIos =
    'unit FMX.Grid.iOS;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TIosStrings = class(TStringList)'#13#10'  end;'#13#10'implementation'#13#10'end.';
  cVclGrids =
    'unit Vcl.Grids;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TGridStrings = class(TStringList)'#13#10'  end;'#13#10'implementation'#13#10'end.';
  cPlattform =
    'unit Plattform;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10 +
    '  TBasisListe = class abstract(TStrings);'#13#10'implementation'#13#10'end.';
  cFaelle =
    'unit Faelle;'#13#10'interface'#13#10'uses'#13#10'  Vcl.StdCtrls;'#13#10'type'#13#10 +
    '  TFaelle = class'#13#10'  public'#13#10 +
    '    class procedure FallA(AMemo: TMemo);'#13#10 +
    '    class function FallB(AMemo: TMemo): TObject;'#13#10'  end;'#13#10 +
    'implementation'#13#10'uses'#13#10'  Plattform;'#13#10 +
    'class procedure TFaelle.FallA(AMemo: TMemo);'#13#10'begin'#13#10'  AMemo.Lines := '#13#10'end;'#13#10 +
    'class function TFaelle.FallB(AMemo: TMemo): TObject;'#13#10'begin'#13#10'  Result := nil;'#13#10 +
    '  Result := '#13#10'end;'#13#10'end.';
  cFmxFaelle =
    'unit FmxFaelle;'#13#10'interface'#13#10'uses'#13#10'  FMX.StdCtrls;'#13#10 +
    'procedure FallA(AMemo: TMemo);'#13#10 +
    'implementation'#13#10 +
    'procedure FallA(AMemo: TMemo);'#13#10'begin'#13#10'  AMemo.Lines := '#13#10'end;'#13#10'end.';

/// <summary>Bibliotheks-Unit aus AText unter C:\Lib.</summary>
function LibraryUnit(const AText, AName: string): TUnitIndex;
begin
  Result := TIndexExtractor.ExtractText(AText, 'C:\Lib\' + AName + '.pas', nil);
  Result.Library_ := True;
end;

/// <summary>Legt die Bibliothek und die Projekt-Unit Plattform an.</summary>
procedure AddLibrary(const AIndex: ISymbolIndex);
begin
  AIndex.AddUnit(LibraryUnit(cSystem, 'System'));
  AIndex.AddUnit(LibraryUnit(cClasses, 'System.Classes'));
  AIndex.AddUnit(LibraryUnit(cStdCtrls, 'Vcl.StdCtrls'));
  AIndex.AddUnit(LibraryUnit(cFmxStdCtrls, 'FMX.StdCtrls'));
  AIndex.AddUnit(LibraryUnit(cGridIos, 'FMX.Grid.iOS'));
  AIndex.AddUnit(LibraryUnit(cVclGrids, 'Vcl.Grids'));
  AIndex.AddUnit(TIndexExtractor.ExtractText(cPlattform, 'C:\P\Plattform.pas', nil));
end;

function HasItem(const AItems: TCompletionItems; const AName, ADetailPart: string): Boolean;
var
  mItem: TCompletionItem;
begin
  for mItem in AItems.Items do
  begin
    if SameText(mItem.Name, AName) and ((ADetailPart = '') or (Pos(ADetailPart, mItem.Detail) > 0)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function ItemOf(const AItems: TCompletionItems; const AName: string): TCompletionItem;
begin
  if not FindItem(AItems, AName, Result) then
  begin
    Assert.Fail('Eintrag fehlt: ' + AName + ' in ' + ItemNames(AItems));
  end;
end;

{ TLspCompletionTypeFitLibrariesTests }

procedure TLspCompletionTypeFitLibrariesTests.Setup;
begin
  Prepare;
  AddLibrary(FIndex);
end;

procedure TLspCompletionTypeFitLibrariesTests.TearDown;
begin
  Release;
end;

procedure TLspCompletionTypeFitLibrariesTests.DescendantFromUnusedLibraryUnit;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := ItemsAt(cFaelle, '  AMemo.Lines := ', TCompletionMatching.Fuzzy);
  mItem := ItemOf(mItems, 'TStringList');
  Assert.IsTrue(mItem.Fits, 'TStringList passt');
  Assert.AreEqual('TStringList.Create', mItem.InsertText);
  Assert.IsTrue(Length(mItem.AdditionalEdits) > 0, 'uses-Eintrag fehlt');
end;

procedure TLspCompletionTypeFitLibrariesTests.SameUnitTwiceIsNotAmbiguous;
var
  mItems: TCompletionItems;
begin
  // Zweite Fassung von System.Classes unter anderem Pfad (Ersatz-Unit der IDE neben dem Quelltext).
  FIndex.AddUnit(TIndexExtractor.ExtractText(cClasses, 'C:\Ide\System.Classes.pas', nil));
  mItems := ItemsAt(cFaelle, '  AMemo.Lines := ', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemOf(mItems, 'TStringList').Fits, 'TStringList passt');
end;

procedure TLspCompletionTypeFitLibrariesTests.AbstractClassWithoutCreate;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := ItemsAt(cFaelle, '  AMemo.Lines := ', TCompletionMatching.Fuzzy);
  mItem := ItemOf(mItems, 'TBasisListe');
  Assert.IsTrue(mItem.AbstractType, 'TBasisListe abstrakt');
  Assert.AreEqual('', mItem.InsertText, 'TBasisListe ohne .Create');
  mItem := ItemOf(mItems, 'TCustomComboBoxStrings');
  Assert.IsTrue(mItem.AbstractType, 'TCustomComboBoxStrings abstrakt');
  Assert.AreEqual('', mItem.InsertText, 'TCustomComboBoxStrings ohne .Create');
  Assert.IsTrue(ItemPos(mItems, 'TStringList') < ItemPos(mItems, 'TBasisListe'), 'konkret vorn');
  Assert.IsTrue(ItemPos(mItems, 'TStringList') < ItemPos(mItems, 'TCustomComboBoxStrings'), 'konkret vorn');
end;

procedure TLspCompletionTypeFitLibrariesTests.VclProjectHidesFmxUnits;
var
  mItems: TCompletionItems;
begin
  mItems := ItemsAt(cFaelle, '  AMemo.Lines := ', TCompletionMatching.Fuzzy);
  Assert.IsTrue(HasItem(mItems, 'TGridStrings', ''), 'VCL-Nachfahr: ' + ItemNames(mItems));
  Assert.IsFalse(HasItem(mItems, 'TFmxStrings', ''), 'FMX-Nachfahr');
  Assert.IsFalse(HasItem(mItems, 'TIosStrings', ''), 'iOS-Nachfahr');
  mItems := ItemsAt(StringReplace(cFaelle, 'Lines := ', 'Lines := TGr', []), 'Lines := TGr',
    TCompletionMatching.Fuzzy);
  Assert.IsFalse(HasItem(mItems, 'TGroupBox', 'FMX'), 'FMX.StdCtrls.TGroupBox: ' + ItemNames(mItems));
end;

procedure TLspCompletionTypeFitLibrariesTests.FmxProjectHidesVclUnits;
var
  mItems: TCompletionItems;
begin
  mItems := ItemsAt(cFmxFaelle, '  AMemo.Lines := ', TCompletionMatching.Fuzzy);
  Assert.IsTrue(HasItem(mItems, 'TIosStrings', ''), 'FMX-Plattform-Nachfahr: ' + ItemNames(mItems));
  Assert.IsFalse(HasItem(mItems, 'TGridStrings', ''), 'VCL-Nachfahr');
end;

procedure TLspCompletionTypeFitLibrariesTests.ResultDoesNotFitItselfForObject;
var
  mItems: TCompletionItems;
begin
  mItems := ItemsAt(cFaelle, 'nil;'#13#10'  Result := ', TCompletionMatching.Fuzzy);
  Assert.IsFalse(ItemOf(mItems, 'Result').Fits, 'Result := Result');
end;

procedure TLspCompletionTypeFitLibrariesTests.ObjectMethodsDoNotFitObject;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  mItems := ItemsAt(cFaelle, 'nil;'#13#10'  Result := ', TCompletionMatching.Fuzzy);
  for mItem in mItems.Items do
  begin
    if SameText(mItem.Name, 'ClassType') or SameText(mItem.Name, 'NewInstance') or
      SameText(mItem.Name, 'InitInstance') then
    begin
      Assert.IsFalse(mItem.Fits, mItem.Name + ' passt nicht');
    end;
  end;
  Assert.IsTrue(ItemOf(mItems, 'AMemo').Fits, 'AMemo passt');
end;

type
  /// <summary>Index, der zählt, wie viele Symbole FindSymbols und Descendants herausgeben (#4103); sonst wie der
  /// innere Index.</summary>
  TCountingIndex = class(TInterfacedObject, ISymbolIndex)
  private
    FInner: ISymbolIndex;
    FRead: Integer;
    function Counted(const ASymbols: TArray<TSymbolLocation>): TArray<TSymbolLocation>;
  public
    constructor Create(const AInner: ISymbolIndex);
    destructor Destroy; override;
    procedure AddUnit(const AUnit: TUnitIndex);
    function AddUnitUnless(const AUnit: TUnitIndex; const AKeep: TUnitKeep): Boolean;
    procedure RemoveFile(const AFileName: string);
    function FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
    procedure AddUnitAliases(const AAliases: TArray<TPair<string, string>>);
    function FindFile(const AFileName: string; out AUnit: TUnitIndex): Boolean;
    function FindSymbols(const AName: string): TArray<TSymbolLocation>;
    function HasSymbol(const AName: string; const AMatch: TSymbolMatch): Boolean;
    function Descendants(const ATypeName: string): TArray<TSymbolLocation>;
    function Units: TArray<TUnitIndex>;
    function UnavailableUnits: TArray<TUnitIndex>;
    function UnitCount: Integer;
    function SymbolCount: Integer;
    function MemoryBytes: Int64;
    function MemoryParts: TIndexMemoryParts;
    function CompactCount: Integer;
    function OffloadedCount: Integer;
    procedure SetBudget(ABytes: Int64);
    function Budget: Int64;
    function Generation: Int64;
    function UsageCount(const AName: string): Integer;
    function UsageFiles(const AName: string): TArray<string>;
    function UsagesCounted(const AFileName: string): Boolean;
    /// <summary>Zahl der bisher herausgegebenen Symbole.</summary>
    property Read: Integer read FRead;
  end;

{ TCountingIndex }

constructor TCountingIndex.Create(const AInner: ISymbolIndex);
begin
  inherited Create;
  FInner := AInner;
end;

destructor TCountingIndex.Destroy;
begin
  // Die Vervollständigung merkt sich den Namensindex der Importe zu diesem Objekt.
  TImportNames.Forget(Self);
  inherited;
end;

function TCountingIndex.Counted(const ASymbols: TArray<TSymbolLocation>): TArray<TSymbolLocation>;
begin
  Inc(FRead, Length(ASymbols));
  Result := ASymbols;
end;

procedure TCountingIndex.AddUnit(const AUnit: TUnitIndex);
begin
  FInner.AddUnit(AUnit);
end;

function TCountingIndex.AddUnitUnless(const AUnit: TUnitIndex; const AKeep: TUnitKeep): Boolean;
begin
  Result := FInner.AddUnitUnless(AUnit, AKeep);
end;

procedure TCountingIndex.RemoveFile(const AFileName: string);
begin
  FInner.RemoveFile(AFileName);
end;

function TCountingIndex.FindUnit(const AUnitName: string; out AUnit: TUnitIndex): Boolean;
begin
  Result := FInner.FindUnit(AUnitName, AUnit);
end;

procedure TCountingIndex.AddUnitAliases(const AAliases: TArray<TPair<string, string>>);
begin
  FInner.AddUnitAliases(AAliases);
end;

function TCountingIndex.FindFile(const AFileName: string; out AUnit: TUnitIndex): Boolean;
begin
  Result := FInner.FindFile(AFileName, AUnit);
end;

function TCountingIndex.FindSymbols(const AName: string): TArray<TSymbolLocation>;
begin
  Result := Counted(FInner.FindSymbols(AName));
end;

function TCountingIndex.HasSymbol(const AName: string; const AMatch: TSymbolMatch): Boolean;
begin
  Result := FInner.HasSymbol(AName, AMatch);
end;

function TCountingIndex.Descendants(const ATypeName: string): TArray<TSymbolLocation>;
begin
  Result := Counted(FInner.Descendants(ATypeName));
end;

function TCountingIndex.Units: TArray<TUnitIndex>;
begin
  Result := FInner.Units;
end;

function TCountingIndex.UnavailableUnits: TArray<TUnitIndex>;
begin
  Result := FInner.UnavailableUnits;
end;

function TCountingIndex.UnitCount: Integer;
begin
  Result := FInner.UnitCount;
end;

function TCountingIndex.SymbolCount: Integer;
begin
  Result := FInner.SymbolCount;
end;

function TCountingIndex.MemoryBytes: Int64;
begin
  Result := FInner.MemoryBytes;
end;

function TCountingIndex.MemoryParts: TIndexMemoryParts;
begin
  Result := FInner.MemoryParts;
end;

function TCountingIndex.CompactCount: Integer;
begin
  Result := FInner.CompactCount;
end;

function TCountingIndex.OffloadedCount: Integer;
begin
  Result := FInner.OffloadedCount;
end;

procedure TCountingIndex.SetBudget(ABytes: Int64);
begin
  FInner.SetBudget(ABytes);
end;

function TCountingIndex.Budget: Int64;
begin
  Result := FInner.Budget;
end;

function TCountingIndex.Generation: Int64;
begin
  Result := FInner.Generation;
end;

function TCountingIndex.UsageCount(const AName: string): Integer;
begin
  Result := FInner.UsageCount(AName);
end;

function TCountingIndex.UsageFiles(const AName: string): TArray<string>;
begin
  Result := FInner.UsageFiles(AName);
end;

function TCountingIndex.UsagesCounted(const AFileName: string): Boolean;
begin
  Result := FInner.UsagesCounted(AFileName);
end;

/// <summary>Viele Bibliotheks-Units mit Nachfahren von TPersistent und fünf eingebundene mit je 300 Klassen.
/// </summary>
procedure AddManyUnits(const AIndex: ISymbolIndex);
var
  mUnit, mClass: Integer;
  mText: string;
begin
  for mUnit := 1 to 5 do
  begin
    mText := Format('unit Vis%d;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10, [mUnit]);
    for mClass := 1 to 300 do
    begin
      mText := mText + Format('  TV%d_%d = class(TPersistent)'#13#10'    procedure M%d;'#13#10'  end;'#13#10,
        [mUnit, mClass, mClass]);
    end;
    AIndex.AddUnit(LibraryUnit(mText + 'implementation'#13#10'end.', Format('Vis%d', [mUnit])));
  end;
  for mUnit := 1 to 1500 do
  begin
    mText := Format('unit Lib%d;'#13#10'interface'#13#10'uses System.Classes;'#13#10'type'#13#10, [mUnit]);
    for mClass := 1 to 20 do
    begin
      mText := mText + Format('  TL%d_%d = class(TPersistent)'#13#10'  end;'#13#10, [mUnit, mClass]);
    end;
    AIndex.AddUnit(LibraryUnit(mText + 'implementation'#13#10'end.', Format('Lib%d', [mUnit])));
  end;
end;

procedure TLspCompletionTypeFitLibrariesTests.BroadExpectedTypeReadsFewIndexSymbols;
const
  cText = 'unit Haupt;'#13#10'interface'#13#10'uses Vis1, Vis2, Vis3, Vis4, Vis5;'#13#10'implementation'#13#10 +
    'procedure Teste;'#13#10'var'#13#10'  L: TPersistent;'#13#10'begin'#13#10'  L := '#13#10'end;'#13#10'end.';
var
  mCounting: TCountingIndex;
  mItems: TCompletionItems;
begin
  AddManyUnits(FIndex);
  mCounting := TCountingIndex.Create(FIndex);
  FIndex := mCounting;
  FreeAndNil(FResolver);
  FResolver := TNameResolver.Create(FIndex);
  mItems := ItemsAt(cText, '  L := ', TCompletionMatching.Fuzzy);
  Assert.IsTrue(ItemOf(mItems, 'TV5_1').Fits, 'TV5_1 passt');
  Assert.IsTrue(ItemOf(mItems, 'TV3_150').Fits, 'TV3_150 passt');
  // Je Eintrag darf die Liste nachschlagen; mit allen Nachfahren von TPersistent wären es über 30.000.
  Assert.IsTrue(mCounting.Read <= Length(mItems.Items), Format('%d Symbole gelesen, %d Einträge',
    [mCounting.Read, Length(mItems.Items)]));
end;

procedure TLspCompletionTypeFitLibrariesTests.VclProjectHidesFmxHelpers;

  procedure AddHelper(const AUnitName, AMethod: string);
  begin
    FIndex.AddUnit(LibraryUnit('unit ' + AUnitName + ';'#13#10'interface'#13#10'uses System.Classes;'#13#10 +
      'type'#13#10'  T' + AMethod + ' = class helper for TStrings'#13#10'  public'#13#10'    procedure ' + AMethod +
      ';'#13#10'  end;'#13#10'implementation'#13#10'end.', AUnitName));
  end;

var
  mItems: TCompletionItems;
begin
  AddHelper('Vcl.Hilfe', 'VclLaden');
  AddHelper('FMX.Hilfe', 'FmxLaden');
  mItems := ItemsAt(StringReplace(cFaelle, 'AMemo.Lines := ', 'AMemo.Lines.', []), '  AMemo.Lines.',
    TCompletionMatching.Fuzzy);
  Assert.IsTrue(HasItem(mItems, 'VclLaden', ''), 'Helfer der VCL: ' + ItemNames(mItems));
  Assert.IsFalse(HasItem(mItems, 'FmxLaden', ''), 'Helfer aus FMX');
end;

initialization
  TDUnitX.RegisterTestFixture(TLspCompletionTypeFitLibrariesTests);

end.
