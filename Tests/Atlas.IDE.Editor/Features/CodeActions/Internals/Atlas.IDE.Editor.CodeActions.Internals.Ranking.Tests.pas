/// <summary>Reihenfolge und Suche der Code-Aktionen.</summary>
unit Atlas.IDE.Editor.CodeActions.Internals.Ranking.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Bevorzugte zuerst, gesperrte zuletzt; Suche nach der Kennung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasCodeActionRankingTests = class
  public
    /// <summary>Innerhalb eines Rangs bleibt die Reihenfolge des Servers.</summary>
    [Test]
    procedure PreferredFirstDisabledLast;
    /// <summary>Die Kennung zählt ohne Groß- und Kleinschreibung, gesperrte Aktionen nicht.</summary>
    [Test]
    procedure FindsFreeActionByTag;
    /// <summary>Nur Kennungen mit dem Anfang uses. gehören zu uses-Einträgen.</summary>
    [Test]
    procedure KnowsUsesTags;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Internals.Ranking;

/// <summary>Aktion mit Titel, Kennung und Sperrgrund.</summary>
function Action(const ATitle, ATag, ADisabled: string; APreferred: Boolean = False): TLspCodeAction;
begin
  Result := Default(TLspCodeAction);
  Result.Title := ATitle;
  Result.Tag := ATag;
  Result.Disabled := ADisabled;
  Result.Preferred := APreferred;
end;

{ TAtlasCodeActionRankingTests }

procedure TAtlasCodeActionRankingTests.PreferredFirstDisabledLast;
var
  mOrdered: TArray<TLspCodeAction>;
begin
  mOrdered := TAtlasCodeActionRanking.Ordered(TArray<TLspCodeAction>.Create(Action('gesperrt', '', 'weil', True),
    Action('b', '', ''), Action('a', '', ''), Action('zuerst', '', '', True)));
  Assert.AreEqual('zuerst b a gesperrt', string.Join(' ', TArray<string>.Create(mOrdered[0].Title,
    mOrdered[1].Title, mOrdered[2].Title, mOrdered[3].Title)));
end;

procedure TAtlasCodeActionRankingTests.FindsFreeActionByTag;
var
  mFound: TLspCodeAction;
  mActions: TArray<TLspCodeAction>;
begin
  mActions := TArray<TLspCodeAction>.Create(Action('zu', 'uses.move', 'weil'), Action('frei', 'uses.move', ''));
  Assert.IsTrue(TAtlasCodeActionRanking.FindTagged(mActions, 'Uses.Move', mFound));
  Assert.AreEqual('frei', mFound.Title);
  Assert.IsFalse(TAtlasCodeActionRanking.FindTagged(mActions, 'fix.rule', mFound));
  Assert.AreEqual('', mFound.Title);
end;

procedure TAtlasCodeActionRankingTests.KnowsUsesTags;
begin
  Assert.IsTrue(TAtlasCodeActionRanking.IsUsesTag('uses.remove'));
  Assert.IsFalse(TAtlasCodeActionRanking.IsUsesTag('fix.uses'));
  Assert.IsFalse(TAtlasCodeActionRanking.IsUsesTag(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeActionRankingTests);

end.
