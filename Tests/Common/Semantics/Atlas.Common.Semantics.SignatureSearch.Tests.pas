unit Atlas.Common.Semantics.SignatureSearch.Tests;

// Tests für die Suche nach Signatur (#2610): Syntax fn(…): T, Abgleich (genau, Alias, Vorfahr, offene Arrays,
// Generics, Standardwerte, untypisierte Parameter) und Rangfolge.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.SignatureSearch;

type
  [TestFixture]
  TSignatureSearchTests = class
  private
    FIndex: ISymbolIndex;
    /// <summary>Qualifizierte Namen der Treffer zu APattern, kommagetrennt in Rangfolge.</summary>
    function Found(const APattern: string; AAnyOrder: Boolean = False): string;
    function Closeness(const APattern, AName: string): string;
    procedure ParseFails(const APattern: string; AColumn: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParsesParamsRestAndResult;
    [Test]
    procedure ParseErrorsNameTheColumn;
    [Test]
    procedure RecognizesPatternPrefix;
    [Test]
    procedure ExactBeforeAliasAndProjectBeforeLibrary;
    [Test]
    procedure AncestorFitsParameter;
    [Test]
    procedure DefaultsRankAfterExactCount;
    [Test]
    procedure RestTakesFurtherParameters;
    [Test]
    procedure UntypedOnlyMatchesAny;
    [Test]
    procedure OpenArrayAndTArrayAreSimilar;
    [Test]
    procedure TypeParametersMatchAnything;
    [Test]
    procedure AnyOrderSwapsParameters;
    [Test]
    procedure ProcedureWithoutResultAndEmptyList;
    [Test]
    procedure QualifiedAndBuiltinAliasNamesMatch;
    [Test]
    procedure ConstructorReturnsItsClass;
    [Test]
    procedure GenericArgumentsMustBeEqual;
    [Test]
    procedure AliasOnItselfEnds;
    /// <summary>Großer Index: 500 Units mit je 40 Routinen, Typen mit Vorfahren und Aliasen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure SearchesLargeIndexQuickly;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cUnitDateien =
    'unit Dateien;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TFileName = type string;'#10 +
    '  TPfad = TFileName;'#10 +
    '  TBasisStrom = class'#10 +
    '  end;'#10 +
    '  TDateiStrom = class(TBasisStrom)'#10 +
    '  end;'#10 +
    '  TSammler = class'#10 +
    '    constructor Create(AOwner: TBasisStrom);'#10 +
    '    function FindFiles(const ADir, AMask: string): TArray<string>;'#10 +
    '    procedure Leer;'#10 +
    '    class function Teile<T>(const AItem: T; ACount: Integer): Boolean;'#10 +
    '  end;'#10 +
    'function SplitPaths(const AText, ASep: string): TArray<string>;'#10 +
    'function Collect(ARoot: TPfad; const AMask: string): TArray<string>;'#10 +
    'function Laden(AStrom: TBasisStrom; AMitte: Boolean = False): Boolean;'#10 +
    'function Summe(const AWerte: array of Integer): Integer;'#10 +
    'function SummeListe(const AWerte: TArray<Integer>): Integer;'#10 +
    'procedure Schreibe(var ABuffer; ACount: LongInt);'#10 +
    'function Umgekehrt(ACount: Integer; const AText: string): string;'#10 +
    'function Zahlen(const AListe: TArray<Integer>): System.SysUtils.TBytes;'#10 +
    'implementation'#10 +
    // Rümpfe zählen nicht ein zweites Mal.
    'function SplitPaths(const AText, ASep: string): TArray<string>;'#10 +
    'begin'#10 +
    'end;'#10 +
    'function TSammler.FindFiles(const ADir, AMask: string): TArray<string>;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';

  cUnitBibliothek =
    'unit Bibliothek;'#10 +
    'interface'#10 +
    'function LibSplit(const A, B: string): TArray<string>;'#10 +
    'implementation'#10 +
    'end.';

procedure TSignatureSearchTests.Setup;
var
  mLibrary: TUnitIndex;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitDateien, 'C:\P\Dateien.pas', nil));
  mLibrary := TIndexExtractor.ExtractText(cUnitBibliothek, 'C:\Lib\Bibliothek.pas', nil);
  mLibrary.Library_ := True;
  FIndex.AddUnit(mLibrary);
end;

procedure TSignatureSearchTests.TearDown;
begin
  FIndex := nil;
end;

function TSignatureSearchTests.Found(const APattern: string; AAnyOrder: Boolean): string;
var
  mPattern: TSignaturePattern;
  mError: TSignatureError;
  mHit: TSignatureHit;
begin
  Assert.IsTrue(TSignaturePattern.TryParse(APattern, mPattern, mError), mError.Message);
  mPattern.AnyOrder := AAnyOrder;
  Result := '';
  for mHit in TSignatureSearch.Search(FIndex, mPattern) do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    Result := Result + mHit.Location.Symbol.QualifiedName;
  end;
end;

function TSignatureSearchTests.Closeness(const APattern, AName: string): string;
var
  mPattern: TSignaturePattern;
  mError: TSignatureError;
  mHit: TSignatureHit;
begin
  Assert.IsTrue(TSignaturePattern.TryParse(APattern, mPattern, mError), mError.Message);
  for mHit in TSignatureSearch.Search(FIndex, mPattern) do
  begin
    if mHit.Location.Symbol.QualifiedName = AName then
    begin
      Exit(TSignatureSearch.ClosenessName(mHit.Closeness));
    end;
  end;
  Result := 'kein Treffer';
end;

procedure TSignatureSearchTests.ParseFails(const APattern: string; AColumn: Integer);
var
  mPattern: TSignaturePattern;
  mError: TSignatureError;
begin
  Assert.IsFalse(TSignaturePattern.TryParse(APattern, mPattern, mError), APattern);
  Assert.AreEqual(AColumn, mError.Column, APattern + ': ' + mError.Message);
  Assert.AreNotEqual('', mError.Message, APattern);
end;

procedure TSignatureSearchTests.ParsesParamsRestAndResult;
var
  mPattern: TSignaturePattern;
  mError: TSignatureError;
begin
  Assert.IsTrue(TSignaturePattern.TryParse(' fn( TStream , *, TDictionary<string, TList<Integer>>, ... ) : Boolean ',
    mPattern, mError), mError.Message);
  Assert.AreEqual(3, Integer(Length(mPattern.Params)));
  Assert.AreEqual('TStream', mPattern.Params[0].TypeName);
  Assert.IsTrue(mPattern.Params[1].Any);
  Assert.AreEqual('TDictionary<string, TList<Integer>>', mPattern.Params[2].TypeName);
  Assert.IsTrue(mPattern.HasRest);
  Assert.IsTrue(mPattern.HasResult);
  Assert.AreEqual('Boolean', mPattern.ResultType);
  Assert.IsTrue(TSignaturePattern.TryParse('FN(array of const)', mPattern, mError), mError.Message);
  Assert.AreEqual('array of const', mPattern.Params[0].TypeName);
  Assert.IsFalse(mPattern.HasResult);
end;

procedure TSignatureSearchTests.ParseErrorsNameTheColumn;
begin
  ParseFails('fn(string', 10);
  ParseFails('fn(string,)', 11);
  ParseFails('fn(string): ', 13);
  ParseFails('fn(..., string)', 4);
  ParseFails('fn(TList<string)', 16);
  ParseFails('fx(string)', 1);
  ParseFails('fn(string) x', 12);
end;

procedure TSignatureSearchTests.RecognizesPatternPrefix;
begin
  Assert.IsTrue(TSignaturePattern.IsPattern('fn('));
  Assert.IsTrue(TSignaturePattern.IsPattern('  Fn (string'));
  Assert.IsFalse(TSignaturePattern.IsPattern('fnord'));
  Assert.IsFalse(TSignaturePattern.IsPattern('#fn('));
end;

procedure TSignatureSearchTests.ExactBeforeAliasAndProjectBeforeLibrary;
begin
  Assert.AreEqual('SplitPaths,TSammler.FindFiles,LibSplit,Collect',
    Found('fn(string, string): TArray<string>'));
  Assert.AreEqual('exact', Closeness('fn(string, string): TArray<string>', 'SplitPaths'));
  Assert.AreEqual('alias', Closeness('fn(string, string): TArray<string>', 'Collect'));
end;

procedure TSignatureSearchTests.AncestorFitsParameter;
begin
  // Ein TDateiStrom passt in einen Parameter vom Typ TBasisStrom, umgekehrt nicht.
  Assert.AreEqual('ancestor', Closeness('fn(TDateiStrom, Boolean): Boolean', 'Laden'));
  Assert.AreEqual('kein Treffer', Closeness('fn(TObject, Boolean): Boolean', 'Laden'));
end;

procedure TSignatureSearchTests.DefaultsRankAfterExactCount;
begin
  Assert.AreEqual('Laden', Found('fn(TBasisStrom): Boolean'));
  Assert.AreEqual('Laden', Found('fn(TBasisStrom, Boolean): Boolean'));
  Assert.AreEqual('', Found('fn(TBasisStrom, Boolean, Boolean): Boolean'));
end;

procedure TSignatureSearchTests.RestTakesFurtherParameters;
begin
  // Teile<T> passt über den Typparameter und steht deshalb hinter dem genauen Treffer.
  Assert.AreEqual('Laden,TSammler.Teile', Found('fn(TBasisStrom, ...): Boolean'));
  Assert.AreEqual('Collect,SplitPaths,TSammler.FindFiles,LibSplit', Found('fn(*, ...): TArray<string>'));
end;

procedure TSignatureSearchTests.UntypedOnlyMatchesAny;
begin
  Assert.AreEqual('Schreibe,TSammler.Teile', Found('fn(*, LongInt)'));
  // Der untypisierte Parameter von Schreibe passt nicht auf Pointer, der Typparameter von Teile schon.
  Assert.AreEqual('TSammler.Teile', Found('fn(Pointer, LongInt)'));
end;

procedure TSignatureSearchTests.OpenArrayAndTArrayAreSimilar;
begin
  Assert.AreEqual('Summe,SummeListe', Found('fn(array of Integer): Integer'));
  Assert.AreEqual('SummeListe,Summe', Found('fn(TArray<Integer>): Integer'));
  Assert.AreEqual('alias', Closeness('fn(TArray<Integer>): Integer', 'Summe'));
end;

procedure TSignatureSearchTests.TypeParametersMatchAnything;
begin
  Assert.AreEqual('TSammler.Teile', Found('fn(TDateiStrom, Integer): Boolean'));
  Assert.AreEqual('alias', Closeness('fn(TDateiStrom, Integer): Boolean', 'TSammler.Teile'));
end;

procedure TSignatureSearchTests.AnyOrderSwapsParameters;
begin
  Assert.AreEqual('', Found('fn(string, Integer): string'));
  Assert.AreEqual('Umgekehrt', Found('fn(string, Integer): string', True));
end;

procedure TSignatureSearchTests.ProcedureWithoutResultAndEmptyList;
begin
  Assert.AreEqual('TSammler.Leer', Found('fn()'));
  // Ohne ": Typ" zählen Funktionen mit.
  Assert.AreEqual('Umgekehrt', Found('fn(Integer, string)'));
end;

procedure TSignatureSearchTests.QualifiedAndBuiltinAliasNamesMatch;
begin
  // LongInt ist Integer; System.SysUtils.TBytes ist TBytes.
  Assert.AreEqual('Schreibe,TSammler.Teile', Found('fn(*, Integer)'));
  Assert.AreEqual('Zahlen', Found('fn(TArray<Integer>): TBytes'));
  Assert.AreEqual('Zahlen', Found('fn(System.TArray<System.Integer>): SysUtils.TBytes'));
end;

procedure TSignatureSearchTests.ConstructorReturnsItsClass;
begin
  Assert.AreEqual('TSammler.Create', Found('fn(TDateiStrom): TSammler'));
  Assert.AreEqual('', Found('fn(TDateiStrom): TDateiStrom'));
end;

procedure TSignatureSearchTests.GenericArgumentsMustBeEqual;
begin
  Assert.AreEqual('', Found('fn(string, string): TArray<Integer>'));
  Assert.AreEqual('', Found('fn(TArray<string>): Integer'));
end;

/// <summary>Unit U&lt;ANumber&gt; mit einer Klasse (Vorfahr aus der vorigen Unit, Ketten von je 20 Klassen),
/// einem Alias und 40 Routinen.</summary>
function GeneratedUnit(ANumber: Integer): string;
var
  mRoutine: Integer;
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mBuilder.Append(Format('unit U%d;'#10'interface'#10'type'#10, [ANumber]));
    if ANumber mod 20 = 1 then
    begin
      mBuilder.Append('  TKlasse1 = class'#10'  end;'#10);
    end
    else
    begin
      mBuilder.Append(Format('  TKlasse%d = class(TKlasse%d)'#10'  end;'#10, [ANumber, ANumber - 1]));
    end;
    mBuilder.Append(Format('  TText%d = string;'#10, [ANumber]));
    for mRoutine := 1 to 40 do
    begin
      mBuilder.Append(Format('function R%d_%d(const A: TText%d; B: Integer; C: TKlasse%d; D: Double = 0): Boolean;'#10,
        [ANumber, mRoutine, ANumber, ANumber]));
    end;
    mBuilder.Append('implementation'#10'end.');
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

procedure TSignatureSearchTests.SearchesLargeIndexQuickly;
const
  cUnits = 500;
var
  mIndex: ISymbolIndex;
  mNumber: Integer;
  mPattern: TSignaturePattern;
  mError: TSignatureError;
  mWatch: TStopwatch;
  mHits: TArray<TSignatureHit>;
begin
  mIndex := TSymbolIndex.Create;
  for mNumber := 1 to cUnits do
  begin
    mIndex.AddUnit(TIndexExtractor.ExtractText(GeneratedUnit(mNumber), Format('C:\P\U%d.pas', [mNumber]), nil));
  end;
  mWatch := TStopwatch.StartNew;
  Assert.IsTrue(TSignaturePattern.TryParse('fn(string, Integer, TKlasse500, ...): Boolean', mPattern, mError));
  mHits := TSignatureSearch.Search(mIndex, mPattern);
  // Die Routinen der letzten 20 Units nehmen einen TKlasse500 (Nachfahr ihrer Klassen), string über TText<n>.
  Assert.AreEqual(20 * 40, Integer(Length(mHits)));
  Assert.AreEqual('R500_1', mHits[0].Location.Symbol.Name);
  Assert.IsTrue(TSignaturePattern.TryParse('fn(Integer, string)', mPattern, mError));
  mPattern.AnyOrder := True;
  mHits := TSignatureSearch.Search(mIndex, mPattern);
  Assert.AreEqual(0, Integer(Length(mHits)));
  mWatch.Stop;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < 3000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

procedure TSignatureSearchTests.AliasOnItselfEnds;
begin
  // #4542: Ohne den Unit-Namen verweist der Alias auf sich selbst.
  FIndex.AddUnit(TIndexExtractor.ExtractText('unit Neu;'#10'interface'#10'type'#10 +
    '  TKunden = TArray<UAlt.TKunden>;'#10 +
    'function Lade(const AKunden: TKunden): Integer;'#10'implementation'#10'end.', 'C:\P\Neu.pas', nil));
  Assert.AreEqual('Lade', Found('fn(TKunden): Integer'));
  Assert.AreEqual('', Found('fn(TArray<TKunden>): Integer'));
end;

initialization
  TDUnitX.RegisterTestFixture(TSignatureSearchTests);

end.
