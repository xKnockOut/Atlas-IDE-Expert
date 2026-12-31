unit Atlas.IDE.Search.Find.Providers.RegexSnippets.Tests;

// Tests für die Regex-Bausteine der Suchleiste (#2293): jeder eingebaute Such-Baustein ist gültig und trifft sein
// Beispiel, die Delphi-Bausteine mit Treffer und Gegenbeispiel, Reihenfolge der Gruppen, eigene Bausteine (gültig,
// ungültig, fehlende Angaben, Obergrenze) und das Einfügen an der Markierung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasRegexSnippetsTests = class
  public
    [Test]
    procedure EverySearchSnippetIsValidAndFindsItsExample;
    [Test]
    procedure GroupsInOrder;
    [Test]
    procedure StringLiteralWithDoubledQuotes;
    [Test]
    procedure IdentifierWithAmpersand;
    [Test]
    procedure TypeCastNotCall;
    [Test]
    procedure DirectiveNotComment;
    [Test]
    procedure MethodHeadOnlyInImplementation;
    [Test]
    procedure HexNumberAndComments;
    [Test]
    procedure ReplaceSnippets;
    [Test]
    procedure OwnSnippetsAreRead;
    [Test]
    procedure InvalidOwnSnippetsAreReported;
    [Test]
    procedure OwnSnippetsAreLimited;
    [Test]
    procedure InsertReplacesSelection;
    [Test]
    procedure GroupWrapsSelection;
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Atlas.IDE.Search.Find.Internals.Matching,
  Atlas.IDE.Search.Find.Providers.RegexSnippets,
  Atlas.IDE.Search.Find.Contract;

/// <summary>Treffer des Bausteins AId in AText, durch „|“ getrennt (ohne Rücksicht auf die Schreibweise wie die
/// Suchleiste).</summary>
function Hits(AId: TAtlasRegexSnippetId; const AText: string): string;
var
  mMatch: TMatch;
  mOptions: TRegExOptions;
begin
  Result := '';
  mOptions := TAtlasSearchRegex.Options(TAtlasSearchOptions.Create(False, False, False, True));
  for mMatch in TRegEx.Matches(AText, TAtlasRegexSnippets.Builtin(AId).Pattern, mOptions) do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    Result := Result + mMatch.Value;
  end;
end;

{ TAtlasRegexSnippetsTests }

procedure TAtlasRegexSnippetsTests.EverySearchSnippetIsValidAndFindsItsExample;
var
  mSnippets: IAtlasRegexSnippets;
  mSnippet: TAtlasRegexSnippet;
  mError: string;
begin
  mSnippets := TAtlasRegexSnippets.Create;
  Assert.AreEqual(15, Integer(Length(mSnippets.Search)));
  for mSnippet in mSnippets.Search do
  begin
    Assert.IsTrue(TAtlasSearchRegex.Check(mSnippet.Pattern, mError), mSnippet.Pattern + ': ' + mError);
    Assert.AreNotEqual('', mSnippet.Example, mSnippet.Pattern);
    // Auch leere Treffer zählen (Wortgrenze, Zeilenanfang). Delphis TRegEx lässt leere Treffer aus
    // (preNotEmpty), daher die Grenze zusammen mit dem Zeichen davor oder danach prüfen.
    Assert.IsTrue(TRegEx.IsMatch(mSnippet.Example, mSnippet.Pattern) or
      TRegEx.IsMatch(mSnippet.Example, '(?:' + mSnippet.Pattern + ')[\s\S]') or
      TRegEx.IsMatch(mSnippet.Example, '[\s\S](?:' + mSnippet.Pattern + ')'),
      mSnippet.Pattern + ' trifft ' + mSnippet.Example);
  end;
end;

procedure TAtlasRegexSnippetsTests.GroupsInOrder;
var
  mSearch: TArray<TAtlasRegexSnippet>;
  mIndex: Integer;
begin
  mSearch := (TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Search;
  Assert.IsTrue(mSearch[0].Group = TAtlasRegexSnippetGroup.General);
  Assert.IsTrue(mSearch[High(mSearch)].Group = TAtlasRegexSnippetGroup.Delphi);
  for mIndex := 1 to High(mSearch) do
  begin
    Assert.IsTrue(Ord(mSearch[mIndex - 1].Group) <= Ord(mSearch[mIndex].Group), 'Allgemein vor Delphi');
  end;
end;

procedure TAtlasRegexSnippetsTests.StringLiteralWithDoubledQuotes;
begin
  Assert.AreEqual('''it''''s''', Hits(TAtlasRegexSnippetId.StringLiteral, 'S := ''it''''s'';'));
  Assert.AreEqual('''a''|''b''', Hits(TAtlasRegexSnippetId.StringLiteral, 'F(''a'', ''b'')'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.StringLiteral, 'X := 1;'));
end;

procedure TAtlasRegexSnippetsTests.IdentifierWithAmpersand;
begin
  Assert.AreEqual('&Type|Foo', Hits(TAtlasRegexSnippetId.Identifier, '&Type Foo'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.Identifier, '123 +'));
end;

procedure TAtlasRegexSnippetsTests.TypeCastNotCall;
begin
  Assert.AreEqual('TButton(', Hits(TAtlasRegexSnippetId.TypeCast, 'TButton(Sender).Click'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.TypeCast, 'Button(Sender)'));
end;

procedure TAtlasRegexSnippetsTests.DirectiveNotComment;
begin
  Assert.AreEqual('{$IFDEF DEBUG}|{$IF Defined(X)}', Hits(TAtlasRegexSnippetId.Directive,
    '{$IFDEF DEBUG} {$IF Defined(X)} {$ENDIF}'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.Directive, '{ IFDEF im Kommentar }'));
  Assert.AreEqual('{ note }', Hits(TAtlasRegexSnippetId.BraceComment, '{ note } {$IFDEF X}'));
end;

procedure TAtlasRegexSnippetsTests.MethodHeadOnlyInImplementation;
begin
  Assert.AreEqual('procedure TFoo.Bar', Hits(TAtlasRegexSnippetId.MethodHead, 'procedure TFoo.Bar;'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.MethodHead, '    procedure Bar;'));
end;

procedure TAtlasRegexSnippetsTests.HexNumberAndComments;
begin
  Assert.AreEqual('$FF00', Hits(TAtlasRegexSnippetId.HexNumber, 'X := $FF00 + 12;'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.HexNumber, 'X := 12;'));
  Assert.AreEqual('// TODO', Hits(TAtlasRegexSnippetId.LineComment, 'X; // TODO'));
  Assert.AreEqual('(* old *)', Hits(TAtlasRegexSnippetId.ParenComment, 'X (* old *) Y'));
  Assert.AreEqual('', Hits(TAtlasRegexSnippetId.ParenComment, 'F(X * Y)'));
end;

procedure TAtlasRegexSnippetsTests.ReplaceSnippets;
var
  mReplace: TArray<TAtlasRegexSnippet>;
  mSnippet: TAtlasRegexSnippet;
  mPatterns: string;
begin
  mReplace := (TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Replace;
  mPatterns := '';
  for mSnippet in mReplace do
  begin
    Assert.IsTrue(mSnippet.Group = TAtlasRegexSnippetGroup.Replace);
    mPatterns := mPatterns + mSnippet.Pattern + ' ';
  end;
  Assert.AreEqual('$0 $1 ${name} $$ ', mPatterns);
end;

procedure TAtlasRegexSnippetsTests.OwnSnippetsAreRead;
var
  mOwn: TArray<TAtlasRegexSnippet>;
  mErrors: TArray<TAtlasRegexSnippetError>;
begin
  mOwn := (TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Own(
    '[{"name":"Debug-Ausgaben","pattern":"\\b(OutputDebugString|ShowMessage)\\("}]', mErrors);
  Assert.AreEqual(1, Integer(Length(mOwn)));
  Assert.AreEqual(0, Integer(Length(mErrors)));
  Assert.AreEqual('Debug-Ausgaben', mOwn[0].Name);
  Assert.AreEqual('\b(OutputDebugString|ShowMessage)\(', mOwn[0].Pattern);
  Assert.IsTrue(mOwn[0].Group = TAtlasRegexSnippetGroup.Own);
  Assert.AreEqual(0, Integer(Length((TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Own('[]', mErrors))));
  Assert.AreEqual(0, Integer(Length(mErrors)));
end;

procedure TAtlasRegexSnippetsTests.InvalidOwnSnippetsAreReported;
var
  mOwn: TArray<TAtlasRegexSnippet>;
  mErrors: TArray<TAtlasRegexSnippetError>;
begin
  mOwn := (TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Own(
    '[{"name":"Kaputt","pattern":"(abc"},{"pattern":"x"},{"name":"Gut","pattern":"a+"}]', mErrors);
  Assert.AreEqual(1, Integer(Length(mOwn)));
  Assert.AreEqual('Gut', mOwn[0].Name);
  Assert.AreEqual(2, Integer(Length(mErrors)));
  Assert.AreEqual('Kaputt', mErrors[0].Name);
  Assert.AreNotEqual('', mErrors[0].Detail, 'Fehlertext der Regex-Engine');
  Assert.AreEqual('#2', mErrors[1].Name, 'ohne Namen die Nummer');
  // Kein JSON-Array: als Ganzes gemeldet.
  mOwn := (TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Own('{"name":"x"}', mErrors);
  Assert.AreEqual(0, Integer(Length(mOwn)));
  Assert.AreEqual(1, Integer(Length(mErrors)));
end;

procedure TAtlasRegexSnippetsTests.OwnSnippetsAreLimited;
var
  mJson: string;
  mIndex: Integer;
  mErrors: TArray<TAtlasRegexSnippetError>;
begin
  mJson := '';
  for mIndex := 1 to TAtlasRegexSnippets.cMaxOwn + 5 do
  begin
    if mJson <> '' then
    begin
      mJson := mJson + ',';
    end;
    mJson := mJson + '{"name":"n' + IntToStr(mIndex) + '","pattern":"a"}';
  end;
  Assert.AreEqual(TAtlasRegexSnippets.cMaxOwn,
    Integer(Length((TAtlasRegexSnippets.Create as IAtlasRegexSnippets).Own('[' + mJson + ']', mErrors))));
end;

procedure TAtlasRegexSnippetsTests.InsertReplacesSelection;
var
  mInsert: TAtlasRegexSnippetInsert;
  mSnippets: IAtlasRegexSnippets;
begin
  mSnippets := TAtlasRegexSnippets.Create;
  mInsert := mSnippets.Insert('Foo', 0, 0, TAtlasRegexSnippets.Builtin(TAtlasRegexSnippetId.WordBoundary));
  Assert.AreEqual('\bFoo', mInsert.Text);
  Assert.AreEqual(2, mInsert.Caret);
  mInsert := mSnippets.Insert('a Foo b', 2, 3, TAtlasRegexSnippets.Builtin(TAtlasRegexSnippetId.Digits));
  Assert.AreEqual('a \d+ b', mInsert.Text);
  Assert.AreEqual(5, mInsert.Caret);
  // Markierung außerhalb des Texts: ans Ende.
  mInsert := mSnippets.Insert('ab', 9, 4, TAtlasRegexSnippets.Builtin(TAtlasRegexSnippetId.LineEnd));
  Assert.AreEqual('ab$', mInsert.Text);
end;

procedure TAtlasRegexSnippetsTests.GroupWrapsSelection;
var
  mInsert: TAtlasRegexSnippetInsert;
  mSnippets: IAtlasRegexSnippets;
begin
  mSnippets := TAtlasRegexSnippets.Create;
  mInsert := mSnippets.Insert('x Foo y', 2, 3, TAtlasRegexSnippets.Builtin(TAtlasRegexSnippetId.Group));
  Assert.AreEqual('x (Foo) y', mInsert.Text);
  Assert.AreEqual(6, mInsert.Caret, 'vor der schließenden Klammer');
  mInsert := mSnippets.Insert('', 0, 0, TAtlasRegexSnippets.Builtin(TAtlasRegexSnippetId.Group));
  Assert.AreEqual('()', mInsert.Text);
  Assert.AreEqual(1, mInsert.Caret);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRegexSnippetsTests);

end.
