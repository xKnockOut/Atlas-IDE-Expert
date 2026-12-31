unit Editing.Internals.PasteAsTypes.Tests;

interface

uses
  DUnitX.TestFramework,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.PasteAsTypes;

type
  /// <summary>Einfügen als Delphi-Typen (#2558): Erkennen, Typableitung, Namen, Verschachtelung, Tabellen.</summary>
  [TestFixture]
  TPasteAsTypesTests = class
  private
    FOptions: TPasteAsOptions;
    /// <summary>Code für AText; AKind die erwartete Art.</summary>
    function Code(const AText: string; AKind: TPasteAsKind): string;
    /// <summary>Parst ACode in einer Unit ohne Diagnosen?</summary>
    function Parses(const ACode: string): Boolean;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Das JSON aus dem Entwurf von #2558 ergibt genau die beiden Records.</summary>
    [Test]
    procedure MockupGivesTwoRecords;
    [Test]
    procedure SameObjectsBecomeOneType;
    [Test]
    procedure NumbersBoolsAndDates;
    [Test]
    procedure NullAndEmptyAndMixedGiveComments;
    [Test]
    procedure ArrayOfObjectsMergesFields;
    [Test]
    procedure ClassesWithFieldPrefix;
    [Test]
    procedure CsvGivesRecordAndConstant;
    [Test]
    procedure TsvAndMarkdownTables;
    [Test]
    procedure ConstantTakesNamingPrefix;
    [Test]
    procedure WithoutTypeWordInTypeSection;
    [Test]
    procedure UnknownAndTooLarge;
    [Test]
    procedure GeneratedCodeParses;
    [Test]
    procedure FieldNames;
    [Test]
    procedure SingularAndRootNames;
    [Test]
    procedure QuotedLiterals;
    [Test]
    procedure TypeSectionAtInsertLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache;

{ TPasteAsTypesTests }

procedure TPasteAsTypesTests.Setup;
begin
  FOptions := TPasteAsOptions.Default;
  FOptions.LineBreak := #10;
end;

procedure TPasteAsTypesTests.TearDown;
begin
  FOptions := Default(TPasteAsOptions);
end;

function TPasteAsTypesTests.Code(const AText: string; AKind: TPasteAsKind): string;
begin
  Assert.AreEqual(Ord(AKind), Ord(TPasteAsTypes.Convert(AText, FOptions, Result)));
end;

function TPasteAsTypesTests.Parses(const ACode: string): Boolean;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse('unit U;'#10#10'interface'#10#10 + ACode + #10'implementation'#10#10'end.'#10);
  try
    Result := Length(mTree.Diagnostics) = 0;
  finally
    mTree.Free;
  end;
end;

procedure TPasteAsTypesTests.MockupGivesTwoRecords;
const
  cJson = '{'#10'  "number": 2547,'#10'  "title": "Designer: Knöpfe merken",'#10 +
    '  "labels": [{"name": "designer"}],'#10'  "draft": false'#10'}';
begin
  FOptions.RootName := 'TPullRequest';
  Assert.AreEqual(
    'type'#10 +
    '  TPullLabel = record'#10 +
    '    Name: string;'#10 +
    '  end;'#10 +
    #10 +
    '  TPullRequest = record'#10 +
    '    Number: Integer;'#10 +
    '    Title: string;'#10 +
    '    Labels: TArray<TPullLabel>;'#10 +
    '    Draft: Boolean;'#10 +
    '  end;'#10,
    Code(cJson, TPasteAsKind.Json));
end;

procedure TPasteAsTypesTests.SameObjectsBecomeOneType;
var
  mCode: string;
begin
  mCode := Code('{"author": {"login": "a", "id": 1}, "reviewer": {"login": "b", "id": 2}, ' +
    '"items": [{"login": "c", "id": 3}, {"login": "d", "id": 4}]}', TPasteAsKind.Json);
  Assert.AreEqual(2, Integer(Length(mCode.Split(['= record']))) - 1, mCode);
  Assert.IsTrue(mCode.Contains('    Author: TRootAuthor;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Reviewer: TRootAuthor;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Items: TArray<TRootAuthor>;'#10), mCode);
end;

procedure TPasteAsTypesTests.NumbersBoolsAndDates;
var
  mCode: string;
begin
  mCode := Code('{"small": 2147483647, "big": 2147483648, "negative": -9999999999, "ratio": 0.5, ' +
    '"negative_ratio": -0.25, "flag": true, "created_at": "2026-12-03T10:00:00Z", "day": "2026-12-03", ' +
    '"text": "2026"}', TPasteAsKind.Json);
  Assert.IsTrue(mCode.Contains('    Small: Integer;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Big: Int64;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Negative: Int64;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Ratio: Double;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    NegativeRatio: Double;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Flag: Boolean;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    CreatedAt: string; // ISO 8601 date'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Day: string; // ISO 8601 date'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Text: string;'#10), mCode);
end;

procedure TPasteAsTypesTests.NullAndEmptyAndMixedGiveComments;
var
  mCode: string;
begin
  mCode := Code('{"merged_at": null, "assignees": [], "values": [1, "a"]}', TPasteAsKind.Json);
  Assert.IsTrue(mCode.Contains('    // MergedAt: unknown type, only null in the sample'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Assignees: TArray<string>; // empty array in the sample'#10), mCode);
  Assert.IsTrue(mCode.Contains('    Values: TArray<string>; // mixed values in the sample'#10), mCode);
  // Erst null, dann ein Wert: Typ aus dem Wert.
  mCode := Code('[{"late": null}, {"late": 5}]', TPasteAsKind.Json);
  Assert.IsTrue(mCode.Contains('    Late: Integer;'#10), mCode);
end;

procedure TPasteAsTypesTests.ArrayOfObjectsMergesFields;
begin
  Assert.AreEqual(
    'type'#10 +
    '  TRoot = record'#10 +
    '    A: Double;'#10 +
    '    B: string;'#10 +
    '    &Type: Boolean;'#10 +
    '  end;'#10,
    Code('[{"a": 1}, {"a": 2.5, "b": "x"}, {"a": 9999999999, "type": true}]', TPasteAsKind.Json));
end;

procedure TPasteAsTypesTests.ClassesWithFieldPrefix;
begin
  FOptions.ObjectKind := TPasteAsObjectKind.ClassType;
  FOptions.Prefixes.FieldPrefix := 'F';
  Assert.AreEqual(
    'type'#10 +
    '  TRootInner = class'#10 +
    '  private'#10 +
    '    FV: Integer;'#10 +
    '  public'#10 +
    '    property V: Integer read FV write FV;'#10 +
    '  end;'#10 +
    #10 +
    '  TRoot = class'#10 +
    '  private'#10 +
    '    FName: string;'#10 +
    '    FInner: TRootInner;'#10 +
    '  public'#10 +
    '    property Name: string read FName write FName;'#10 +
    '    property Inner: TRootInner read FInner write FInner;'#10 +
    '  end;'#10,
    Code('{"name": "x", "inner": {"v": 1}}', TPasteAsKind.Json));
end;

procedure TPasteAsTypesTests.CsvGivesRecordAndConstant;
begin
  FOptions.RootName := 'TCountry';
  Assert.AreEqual(
    'type'#10 +
    '  TCountry = record'#10 +
    '    Code: string;'#10 +
    '    Name: string;'#10 +
    '    Population: Double;'#10 +
    '  end;'#10 +
    #10 +
    'const'#10 +
    '  Country: array[0..1] of TCountry = ('#10 +
    '    (Code: ''DE''; Name: ''Deutschland''; Population: 83.2),'#10 +
    '    (Code: ''FR''; Name: ''France, Rép.''; Population: 68));'#10,
    Code('Code,Name,Population'#13#10'DE,Deutschland,83.2'#13#10'FR,"France, Rép.",68'#13#10, TPasteAsKind.Table));
end;

procedure TPasteAsTypesTests.TsvAndMarkdownTables;
var
  mCode: string;
begin
  FOptions.RootName := 'TCountry';
  mCode := Code('Code'#9'Name'#10'IT'#9'L''Italia'#10, TPasteAsKind.Table);
  Assert.IsTrue(mCode.Contains('    (Code: ''IT''; Name: ''L''''Italia''));'#10), mCode);
  mCode := Code('| Code | Name |'#10'|---|:---:|'#10'| ES | España |'#10'| PT | Portugal |'#10, TPasteAsKind.Table);
  Assert.IsTrue(mCode.Contains('  Country: array[0..1] of TCountry = ('#10), mCode);
  Assert.IsTrue(mCode.Contains('    (Code: ''ES''; Name: ''España''),'#10), mCode);
  mCode := Code('a;b'#10'1;2'#10, TPasteAsKind.Table);
  Assert.IsTrue(mCode.Contains('    A: Integer;'#10), mCode);
  Assert.IsTrue(mCode.Contains('    (A: 1; B: 2));'#10), mCode);
end;

procedure TPasteAsTypesTests.ConstantTakesNamingPrefix;
var
  mCode: string;
begin
  FOptions.RootName := 'TCountry';
  FOptions.Prefixes.ConstantPrefix := 'c';
  mCode := Code('a,b'#10'1,2'#10, TPasteAsKind.Table);
  Assert.IsTrue(mCode.Contains('  cCountry: array[0..0] of TCountry = ('#10), mCode);
end;

procedure TPasteAsTypesTests.WithoutTypeWordInTypeSection;
begin
  FOptions.InTypeSection := True;
  Assert.AreEqual('  TRoot = record'#10'    A: Integer;'#10'  end;'#10, Code('{"a": 1}', TPasteAsKind.Json));
end;

procedure TPasteAsTypesTests.UnknownAndTooLarge;
begin
  Assert.AreEqual('', Code('hello world', TPasteAsKind.None));
  Assert.AreEqual('', Code('', TPasteAsKind.None));
  // Nur ein Kopf ohne Zeile, eine Spalte, ungleich lange Zeilen.
  Assert.AreEqual('', Code('a,b'#10, TPasteAsKind.None));
  Assert.AreEqual('', Code('a'#10'1'#10, TPasteAsKind.None));
  Assert.AreEqual('', Code('a,b'#10'1,2,3'#10, TPasteAsKind.None));
  // JSON ohne Objekt bzw. unvollständig.
  Assert.AreEqual('', Code('[1, 2]', TPasteAsKind.None));
  Assert.AreEqual('', Code('{"a": ', TPasteAsKind.None));
  Assert.AreEqual('', Code(StringOfChar(' ', TPasteAsTypes.cMaxLength + 1), TPasteAsKind.TooLarge));
end;

procedure TPasteAsTypesTests.GeneratedCodeParses;
begin
  Assert.IsTrue(Parses(Code('{"id": 1, "type": "x", "begin": [{"end": 1.5}], "user": {"login": "x"}}',
    TPasteAsKind.Json)));
  FOptions.ObjectKind := TPasteAsObjectKind.ClassType;
  Assert.IsTrue(Parses(Code('{"id": 1, "user": {"login": "x"}}', TPasteAsKind.Json)));
  Assert.IsTrue(Parses(Code('Code,Name'#10'DE,"O''Brien, ""Ltd"""'#10'FR,'#10, TPasteAsKind.Table)));
end;

procedure TPasteAsTypesTests.FieldNames;
begin
  Assert.AreEqual('CreatedAt', TPasteAsCode.FieldName('created_at'));
  Assert.AreEqual('HtmlUrl', TPasteAsCode.FieldName('html-url'));
  Assert.AreEqual('FirstName', TPasteAsCode.FieldName('First Name'));
  Assert.AreEqual('ItemId', TPasteAsCode.FieldName('itemId'));
  Assert.AreEqual('&Type', TPasteAsCode.FieldName('type'));
  Assert.AreEqual('&Begin', TPasteAsCode.FieldName('begin'));
  Assert.AreEqual('Type', TPasteAsCode.PascalName('type'));
  Assert.AreEqual('Field2fa', TPasteAsCode.FieldName('2fa'));
  Assert.AreEqual('Field', TPasteAsCode.FieldName('$$'));
end;

procedure TPasteAsTypesTests.SingularAndRootNames;
begin
  Assert.AreEqual('Label', TPasteAsCode.Singular('Labels'));
  Assert.AreEqual('Entry', TPasteAsCode.Singular('Entries'));
  Assert.AreEqual('Status', TPasteAsCode.Singular('Status'));
  Assert.AreEqual('Pull', TPasteAsCode.Stem('TPullRequest'));
  Assert.AreEqual('Root', TPasteAsCode.Stem('TRoot'));
  Assert.AreEqual('TRoot', TPasteAsCode.RootTypeName(''));
  Assert.AreEqual('TRoot', TPasteAsCode.RootTypeName('1 x'));
  Assert.AreEqual('TOrder', TPasteAsCode.RootTypeName('Order'));
  Assert.AreEqual('TOrder', TPasteAsCode.RootTypeName(' TOrder '));
end;

procedure TPasteAsTypesTests.QuotedLiterals;
begin
  Assert.AreEqual('''L''''Italia''', TPasteAsCode.Quoted('L''Italia'));
  Assert.AreEqual('''''', TPasteAsCode.Quoted(''));
  Assert.AreEqual('''a''#9''b''', TPasteAsCode.Quoted('a'#9'b'));
  Assert.AreEqual('#10', TPasteAsCode.Quoted(#10));
  Assert.AreEqual('''' + StringOfChar('x', TPasteAsCode.cLiteralChunk) + ''' + ''y''',
    TPasteAsCode.Quoted(StringOfChar('x', TPasteAsCode.cLiteralChunk) + 'y'));
end;

procedure TPasteAsTypesTests.TypeSectionAtInsertLine;
const
  cUnit = 'unit U;'#10'interface'#10'type'#10'  TA = record'#10'  end;'#10#10'implementation'#10#10'end.'#10;
begin
  Assert.IsTrue(TPasteAsTypes.InTypeSection(cUnit, 5));
  Assert.IsFalse(TPasteAsTypes.InTypeSection(cUnit, 1));
  Assert.IsFalse(TPasteAsTypes.InTypeSection(cUnit, 8));
  Assert.IsFalse(TPasteAsTypes.InTypeSection(cUnit, 0));
end;

end.
