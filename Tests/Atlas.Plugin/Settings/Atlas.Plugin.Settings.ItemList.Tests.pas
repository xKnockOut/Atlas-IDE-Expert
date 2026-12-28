unit Atlas.Plugin.Settings.ItemList.Tests;

// Liste bekannter Elemente einer Leiste (#3541): Lesen, Schreiben, Ein- und Ausblenden an der Vorgabe-Stelle;
// gemeinsame Grundlage der Atlas-Statusleiste und der Leiste der Atlas-Prüfung.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasItemListTests = class
  public
    [Test]
    procedure ParseKeepsKnownOnceInTextOrder;
    [Test]
    procedure EmptyStaysEmpty;
    [Test]
    procedure ToggleRemovesAndInsertsAtDefaultPlace;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.ItemList;

function Known: TArray<string>;
begin
  Result := TArray<string>.Create('alpha', 'beta', 'gamma', 'delta');
end;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join(' ', AItems);
end;

{ TAtlasItemListTests }

procedure TAtlasItemListTests.ParseKeepsKnownOnceInTextOrder;
begin
  Assert.AreEqual('gamma alpha', Joined(TAtlasItemList.Parse(Known, ' GAMMA , x,,alpha,Gamma ')));
  Assert.AreEqual('delta,beta', TAtlasItemList.Normalize(Known, 'Delta, beta, beta'));
  Assert.AreEqual('beta', TAtlasItemList.Canonical(Known, ' BETA '));
  Assert.AreEqual('', TAtlasItemList.Canonical(Known, 'omega'));
  Assert.IsTrue(TAtlasItemList.Contains(Known, 'Alpha'));
  Assert.IsFalse(TAtlasItemList.Contains(nil, 'alpha'));
  Assert.AreEqual('alpha,beta', TAtlasItemList.Format(TArray<string>.Create('alpha', 'beta')));
end;

procedure TAtlasItemListTests.EmptyStaysEmpty;
begin
  Assert.AreEqual('', TAtlasItemList.Normalize(Known, ''));
  Assert.AreEqual('', TAtlasItemList.Normalize(Known, ' , ,omega'));
  Assert.AreEqual(0, Integer(Length(TAtlasItemList.Parse(Known, ''))));
end;

procedure TAtlasItemListTests.ToggleRemovesAndInsertsAtDefaultPlace;
var
  mItems: TArray<string>;
begin
  mItems := TAtlasItemList.Toggle(Known, Known, 'beta');
  Assert.AreEqual('alpha gamma delta', Joined(mItems));
  mItems := TAtlasItemList.Toggle(Known, mItems, 'ALPHA');
  Assert.AreEqual('gamma delta', Joined(mItems));
  mItems := TAtlasItemList.Toggle(Known, mItems, 'beta');
  Assert.AreEqual('beta gamma delta', Joined(mItems), 'vor das erste, das in der Vorgabe nach ihm kommt');
  mItems := TAtlasItemList.Toggle(Known, mItems, 'omega');
  Assert.AreEqual('beta gamma delta', Joined(mItems), 'Unbekanntes ändert nichts');
  mItems := TAtlasItemList.Toggle(Known, nil, 'delta');
  Assert.AreEqual('delta', Joined(mItems));
end;

end.
