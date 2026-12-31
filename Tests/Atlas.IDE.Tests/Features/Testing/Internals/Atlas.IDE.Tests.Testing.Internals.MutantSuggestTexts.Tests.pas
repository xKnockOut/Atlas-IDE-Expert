unit Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts.Tests;

// Texte von „Test für überlebende Mutante vorschlagen“ (#2406): jede Id in beiden Sprachen mit gleichen Platzhaltern,
// Titel und Meldungen mit ihren Zahlen und Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasMutantSuggestStringsTests = class
  private
    FSaved: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure TitleNamesTheMutant;
    [Test]
    procedure MessagesCarryLineAndFile;
    [Test]
    procedure EnglishTexts;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts;

{ TAtlasMutantSuggestStringsTests }

procedure TAtlasMutantSuggestStringsTests.Setup;
begin
  FSaved := Ord(TAtlasStrings.Language);
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasMutantSuggestStringsTests.TearDown;
begin
  TAtlasStrings.Language := TAtlasLanguage(FSaved);
end;

procedure TAtlasMutantSuggestStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasMutantSuggestTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasMutantSuggestTextId) to High(TAtlasMutantSuggestTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasMutantSuggestStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasMutantSuggestStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasMutantSuggestStringsTests.TitleNamesTheMutant;
begin
  Assert.AreEqual('Test für überlebende Mutante: Zeile 6: >= durch >',
    TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.DialogTitle, ['Zeile 6: >= durch >']));
end;

procedure TAtlasMutantSuggestStringsTests.MessagesCarryLineAndFile;
begin
  Assert.IsTrue(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.NoMutant, [7]).Contains('Zeile 7'));
  Assert.IsTrue(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.Gone, [7]).Contains('Zeile 7'));
  Assert.IsTrue(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.NotSaved, ['Rabatt.Tests.pas'])
    .Contains('Rabatt.Tests.pas'));
  Assert.AreEqual('Mutation: Test eingefügt und Rabatt.Tests.pas gespeichert; Atlas prüft die Routine ab Zeile 12 ' +
    'jetzt erneut.', TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.Rechecking, ['Rabatt.Tests.pas', 12]));
end;

procedure TAtlasMutantSuggestStringsTests.EnglishTexts;
begin
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Mutation: The Atlas server does not answer; no test suggestion.',
    TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.NoServer));
  Assert.AreEqual('Test for the surviving mutant: line 6',
    TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.DialogTitle, ['line 6']));
end;

end.
