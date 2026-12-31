/// <summary>Tests zu Atlas.Text.Lists: getrennte Einträge lesen und verbinden.</summary>
unit Atlas.Text.Lists.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Listen eines Eingabefelds.</summary>
  [TestFixture]
  TTextListsTests = class
  public
    /// <summary>Leere und doppelte Einträge entfallen, die Reihenfolge bleibt.</summary>
    [Test]
    procedure ParseAndJoin;
  end;

implementation

uses
  Atlas.Text.Lists;

{ TTextListsTests }

procedure TTextListsTests.ParseAndJoin;
var
  mItems: TArray<string>;
begin
  mItems := TTextLists.Parse(' Zur Prüfung, Erledigt;erledigt'#13#10'Fertig,, ');
  Assert.AreEqual(3, Integer(Length(mItems)), 'leere und doppelte entfallen');
  Assert.AreEqual('Zur Prüfung', mItems[0]);
  Assert.AreEqual('Erledigt', mItems[1]);
  Assert.AreEqual('Fertig', mItems[2]);
  Assert.AreEqual('Zur Prüfung, Erledigt, Fertig', TTextLists.Join(mItems));
  Assert.AreEqual(0, Integer(Length(TTextLists.Parse(' , ; '))));
end;

initialization
  TDUnitX.RegisterTestFixture(TTextListsTests);

end.
