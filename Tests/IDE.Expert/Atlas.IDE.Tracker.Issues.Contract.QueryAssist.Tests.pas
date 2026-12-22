/// <summary>Tests des Vertrags der Hilfe beim Tippen von Abfragen (#2438): Vorschlag auf den Text anwenden.</summary>
unit Atlas.IDE.Tracker.Issues.Contract.QueryAssist.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Neuer Text und Einfügemarke nach dem Übernehmen eines Vorschlags.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQuerySuggestionTests = class
  public
    /// <summary>Der Vorschlag ersetzt nur seine Stelle; der Text davor und dahinter bleibt.</summary>
    [Test]
    procedure ReplacesItsPlace;
    /// <summary>Prefix und Suffix gehören zum Eingefügten.</summary>
    [Test]
    procedure PrefixAndSuffixAreInserted;
    /// <summary>Eine genannte Einfügemarke gilt im ergänzten Text.</summary>
    [Test]
    procedure NamedCaretIsUsed;
    /// <summary>Stellen und Einfügemarken außerhalb des Textes werden begrenzt.</summary>
    [Test]
    procedure PlacesOutsideAreClamped;
    /// <summary>Vorschläge ergänzen etwas im Wort und hinter dem Doppelpunkt, nicht hinter einem fertigen Wort.
    /// </summary>
    [Test]
    procedure CompletesOnlyStartedWords;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

/// <summary>AItem auf AText angewendet, als „Text^Einfügemarke“.</summary>
function Applied(const AItem: TAtlasQuerySuggestion; const AText: string): string;
var
  mCaret: Integer;
  mText: string;
begin
  mText := AItem.ApplyTo(AText, mCaret);
  Result := Format('%s^%d', [mText, mCaret]);
end;

/// <summary>Vorschlag AOption für ALength Zeichen ab AStart.</summary>
function Item(const AOption: string; AStart, ALength: Integer): TAtlasQuerySuggestion;
begin
  Result := TAtlasQuerySuggestion.Create(AOption, '', TAtlasQueryRange.Create(AStart, ALength));
end;

{ TAtlasQuerySuggestionTests }

procedure TAtlasQuerySuggestionTests.ReplacesItsPlace;
begin
  Assert.AreEqual('Status: Offen Typ: Bug^13', Applied(Item('Offen', 8, 2), 'Status: Of Typ: Bug'));
  Assert.AreEqual('Status: Offen^13', Applied(Item('Offen', 8, 0), 'Status: '));
end;

procedure TAtlasQuerySuggestionTests.PrefixAndSuffixAreInserted;
var
  mItem: TAtlasQuerySuggestion;
begin
  mItem := Item('in Arbeit', 8, 2);
  mItem.Prefix := '{';
  mItem.Suffix := '} ';
  Assert.AreEqual('Status: {in Arbeit} ^20', Applied(mItem, 'Status: in'));
end;

procedure TAtlasQuerySuggestionTests.NamedCaretIsUsed;
var
  mItem: TAtlasQuerySuggestion;
begin
  mItem := Item('(a or b)', 0, 1);
  mItem.Caret := 1;
  Assert.AreEqual('(a or b)^1', Applied(mItem, 'x'));
end;

procedure TAtlasQuerySuggestionTests.PlacesOutsideAreClamped;
var
  mItem: TAtlasQuerySuggestion;
begin
  Assert.AreEqual('abc!^4', Applied(Item('!', 9, 5), 'abc'), 'hinter dem Ende');
  Assert.AreEqual('ab!^3', Applied(Item('!', 2, 50), 'abc'), 'länger als der Text');
  Assert.AreEqual('!c^1', Applied(Item('!', -2, 4), 'abc'), 'vor dem Anfang');
  Assert.AreEqual('a!bc^2', Applied(Item('!', 1, -3), 'abc'), 'negative Länge');
  mItem := Item('!', 3, 0);
  mItem.Caret := 99;
  Assert.AreEqual('abc!^4', Applied(mItem, 'abc'), 'Einfügemarke hinter dem Ende');
end;

procedure TAtlasQuerySuggestionTests.CompletesOnlyStartedWords;
begin
  Assert.IsTrue(TAtlasQueryAnswer.None('is:op', 5).CompletesWord, 'im Wort');
  Assert.IsTrue(TAtlasQueryAnswer.None('State: ', 7).CompletesWord, 'hinter dem Doppelpunkt');
  Assert.IsFalse(TAtlasQueryAnswer.None('is:open ', 8).CompletesWord, 'hinter dem fertigen Wort');
  Assert.IsFalse(TAtlasQueryAnswer.None('', 0).CompletesWord, 'leer');
  Assert.IsFalse(TAtlasQueryAnswer.None('is', 3).CompletesWord, 'hinter dem Text');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQuerySuggestionTests);

end.
