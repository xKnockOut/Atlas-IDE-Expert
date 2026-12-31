unit Lsp.Internals.Completion.FormatSpecifiers.Tests;

// Tests der Platzhalter in Format-Strings (#2579): Typfamilien,
// offenes Literal beim Tippen, eigene Formatroutinen und Strings außerhalb von Formatroutinen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Pascal.FormatRoutines;

type
  [TestFixture]
  TCompletionFormatSpecifiersTests = class
  private
    FIndex: ISymbolIndex;
    FResolver: TNameResolver;
    /// <summary>Einträge am Cursor "|" im Rumpf ABody von Melden; False wie Items.</summary>
    function ItemsAt(const ABody: string; const ARoutines: TArray<TFormatRoutine>;
      out AItems: TCompletionItems): Boolean; overload;
    function ItemsAt(const ABody: string; out AItems: TCompletionItems): Boolean; overload;
    /// <summary>Namen der Einträge, mit Leerzeichen getrennt; '' ohne Angebot.</summary>
    function NamesAt(const ABody: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Zählung wie FormatBuf: Reihenfolge, "%0:s", "*".</summary>
    [Test]
    procedure CountsArguments;
    /// <summary>Typfamilien: Ganzzahl, Gleitkomma, Text, Zeiger, Boolean; unbekannt alle.</summary>
    [Test]
    procedure CandidatesPerFamily;
    /// <summary>Beispiel aus dem Issue: drittes "%" mit Double-Argument nur Gleitkomma.</summary>
    [Test]
    procedure IssueExample;
    /// <summary>Int64: %d und %x, kein %s; string: %s.</summary>
    [Test]
    procedure IntegerAndStringArguments;
    /// <summary>Ohne Argument alle, häufige im Dokument mit ProjectUses; Eintrag ersetzt "%" und Getipptes.</summary>
    [Test]
    procedure WithoutArgumentAllAndEdit;
    /// <summary>Offenes Literal beim Tippen (noch kein schließendes Hochkomma).</summary>
    [Test]
    procedure OpenLiteral;
    /// <summary>Andere Strings, eigene Formatroutine.</summary>
    [Test]
    procedure OnlyFormatRoutines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.FormatStrings,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Completion.Request,
  Lsp.Internals.Completion.FormatSpecifiers;

const
  cSysUtilsFile = 'C:\P\System.SysUtils.pas';
  cHauptFile = 'C:\P\Haupt.pas';
  cUnitSysUtils =
    'unit System.SysUtils;'#10 +
    'interface'#10 +
    'function Format(const Format: string; const Args: array of const): string;'#10 +
    'implementation'#10 +
    'function Format(const Format: string; const Args: array of const): string;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.';
  cUnitHaupt =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses System.SysUtils;'#10 +
    'procedure Protokoll(const AText: string; const AWerte: array of const);'#10 +
    'implementation'#10 +
    'procedure Protokoll(const AText: string; const AWerte: array of const);'#10 +
    'begin'#10 +
    'end;'#10 +
    'procedure Melden(const AName: string; ACount: Int64; ASeconds: Double; AFlag: Boolean; P: Pointer);'#10 +
    'var'#10 +
    '  S: string;'#10 +
    'begin'#10 +
    '@'#10 +
    'end;'#10 +
    'end.';

function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := cUnitSysUtils;
  Result := SameText(AFileName, cSysUtilsFile);
end;

function Names(const AItems: TCompletionItems): string;
var
  mItem: TCompletionItem;
begin
  Result := '';
  for mItem in AItems.Items do
  begin
    Result := Result + ' ' + mItem.Name;
  end;
  Result := Trim(Result);
end;

{ TCompletionFormatSpecifiersTests }

function TCompletionFormatSpecifiersTests.ItemsAt(const ABody: string; const ARoutines: TArray<TFormatRoutine>;
  out AItems: TCompletionItems): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
  mLine, mCharacter, mCursor, mIndex: Integer;
  mRequest: TCompletionRequest;
begin
  mText := StringReplace(cUnitHaupt, '@', ABody, []);
  mCursor := Pos('|', mText);
  Assert.IsTrue(mCursor > 0, 'Cursor fehlt');
  Delete(mText, mCursor, 1);
  mLine := 0;
  mCharacter := 0;
  for mIndex := 1 to mCursor - 1 do
  begin
    if mText[mIndex] = #10 then
    begin
      Inc(mLine);
      mCharacter := 0;
    end
    else
    begin
      Inc(mCharacter);
    end;
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    FIndex.AddUnit(TIndexExtractor.Extract(mTree, cHauptFile));
    mRequest := TCompletionRequest.Create(mText, cHauptFile, TTextPosition.Create(mLine, mCharacter));
    try
      mRequest.Tree := mTree;
      mRequest.Resolver := FResolver;
      mRequest.Index := FIndex;
      mRequest.ReadText := ReadText;
      Result := TCompletionFormatSpecifiers.Items(mRequest, ARoutines, AItems);
    finally
      mRequest.Free;
    end;
  finally
    mTree.Free;
  end;
end;

function TCompletionFormatSpecifiersTests.ItemsAt(const ABody: string; out AItems: TCompletionItems): Boolean;
begin
  Result := ItemsAt(ABody, nil, AItems);
end;

function TCompletionFormatSpecifiersTests.NamesAt(const ABody: string): string;
var
  mItems: TCompletionItems;
begin
  Result := '';
  if ItemsAt(ABody, mItems) then
  begin
    Result := Names(mItems);
  end;
end;

procedure TCompletionFormatSpecifiersTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cUnitSysUtils, cSysUtilsFile, nil));
  FResolver := TNameResolver.Create(FIndex);
end;

procedure TCompletionFormatSpecifiersTests.TearDown;
begin
  FResolver.Free;
  FIndex := nil;
end;

procedure TCompletionFormatSpecifiersTests.CountsArguments;
begin
  Assert.AreEqual(0, TCompletionFormatSpecifiers.NextArgument('', ''));
  Assert.AreEqual(2, TCompletionFormatSpecifiers.NextArgument('Lauf %s: %d Tests in ', ''));
  Assert.AreEqual(1, TCompletionFormatSpecifiers.NextArgument('%1:s %0:s ', ''));
  Assert.AreEqual(0, TCompletionFormatSpecifiers.NextArgument('%s ', '0:'));
  // "*" verbraucht ein Argument für die Breite.
  Assert.AreEqual(2, TCompletionFormatSpecifiers.NextArgument('%*d ', ''));
  Assert.AreEqual(1, TCompletionFormatSpecifiers.NextArgument('', '*'));
  Assert.AreEqual(1, TCompletionFormatSpecifiers.NextArgument('100%% %s ', ''));
end;

procedure TCompletionFormatSpecifiersTests.CandidatesPerFamily;
begin
  Assert.AreEqual('%d %x %5d %.3d', string.Join(' ', TCompletionFormatSpecifiers.Candidates(
    TFormatArgumentClass.Integer_)));
  Assert.AreEqual('%.2f %n %f %e %m', string.Join(' ', TCompletionFormatSpecifiers.Candidates(
    TFormatArgumentClass.Float)));
  Assert.AreEqual('%s %-20s', string.Join(' ', TCompletionFormatSpecifiers.Candidates(TFormatArgumentClass.Text)));
  Assert.AreEqual('%s %-20s', string.Join(' ', TCompletionFormatSpecifiers.Candidates(
    TFormatArgumentClass.Character)));
  Assert.AreEqual('%p', string.Join(' ', TCompletionFormatSpecifiers.Candidates(TFormatArgumentClass.Pointer_)));
  Assert.AreEqual(0, Integer(Length(TCompletionFormatSpecifiers.Candidates(TFormatArgumentClass.Bool))));
  Assert.AreEqual(12, Integer(Length(TCompletionFormatSpecifiers.Candidates(TFormatArgumentClass.Unknown))));
end;

procedure TCompletionFormatSpecifiersTests.IssueExample;
var
  mItems: TCompletionItems;
begin
  Assert.IsTrue(ItemsAt('  S := Format(''Lauf %s: %d Tests in %|'', [AName, ACount, ASeconds]);', mItems));
  Assert.AreEqual('%.2f %n %f %e %m', Names(mItems));
  Assert.AreEqual('Double', mItems.Items[0].Detail);
  Assert.AreEqual(TCompletionFormatSpecifiers.cAction, mItems.Items[0].Action);
end;

procedure TCompletionFormatSpecifiersTests.IntegerAndStringArguments;
begin
  Assert.AreEqual('%d %x %5d %.3d', NamesAt('  S := Format(''%s hat %|'', [AName, ACount]);'));
  Assert.AreEqual('%s %-20s', NamesAt('  S := Format(''%|'', [AName, ACount]);'));
  Assert.AreEqual('%s %-20s', NamesAt('  S := Format(''%d %1:|'', [ACount, AName]);'));
  Assert.AreEqual('%p', NamesAt('  S := Format(''%|'', [P]);'));
  // Literale als Argument.
  Assert.AreEqual('%s %-20s', NamesAt('  S := Format(''%|'', [''Text'']);'));
  // Boolean passt zu keinem Platzhalter: Angebot ohne Einträge.
  Assert.AreEqual('', NamesAt('  S := Format(''%|'', [AFlag]);'));
end;

procedure TCompletionFormatSpecifiersTests.WithoutArgumentAllAndEdit;
var
  mItems: TCompletionItems;
  mItem: TCompletionItem;
begin
  Assert.IsTrue(ItemsAt('  S := Format(''%d %d %.|'', []);', mItems));
  Assert.AreEqual(12, Integer(Length(mItems.Items)));
  for mItem in mItems.Items do
  begin
    Assert.AreEqual('', mItem.Detail);
    if mItem.Name = '%d' then
    begin
      Assert.AreEqual(2, mItem.ProjectUses);
      // Ersetzt "%." bis zum Cursor.
      Assert.IsTrue(mItem.HasTextEdit);
      Assert.AreEqual(21, mItem.TextEdit.Range.StartPos.Character);
      Assert.AreEqual(23, mItem.TextEdit.Range.EndPos.Character);
      Assert.AreEqual('%d', mItem.TextEdit.NewText);
    end;
  end;
end;

procedure TCompletionFormatSpecifiersTests.OpenLiteral;
begin
  Assert.AreEqual(12, Integer(Length(string(NamesAt('  S := Format(''Lauf %|')).Split([' ']))));
end;

procedure TCompletionFormatSpecifiersTests.OnlyFormatRoutines;
var
  mItems: TCompletionItems;
begin
  Assert.IsFalse(ItemsAt('  S := ''Lauf %|'';', mItems));
  Assert.IsFalse(ItemsAt('  Protokoll(''Lauf %|'', [ACount]);', mItems));
  // Eigene Formatroutine (formatFunctions).
  Assert.IsTrue(ItemsAt('  Protokoll(''Lauf %|'', [ACount]);', TArray<TFormatRoutine>.Create(
    TFormatRoutines.Custom('Protokoll', -1)), mItems));
  Assert.AreEqual('%d %x %5d %.3d', Names(mItems));
  // Im Argument statt im Formatstring.
  Assert.IsFalse(ItemsAt('  S := Format(''%s'', [''a%|'']);', mItems));
end;

end.
