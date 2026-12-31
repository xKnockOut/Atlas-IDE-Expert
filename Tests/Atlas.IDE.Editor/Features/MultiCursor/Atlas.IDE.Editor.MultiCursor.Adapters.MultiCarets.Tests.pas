unit Atlas.IDE.Editor.MultiCursor.Adapters.MultiCarets.Tests;

// Tests für IAtlasMultiCarets des Moduls Editor (#2284): Bereiche werden Marken in derselben Reihenfolge, ohne
// eingeschaltete Mehrfachmarken oder ohne Bereiche wird nichts gesetzt.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasMultiCaretsAdapterTests = class
  public
    [Test]
    procedure SpansBecomeCaretsInOrder;
    [Test]
    procedure PlacesOnlyWhenAvailable;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Adapters.MultiCarets;

function Span(AAnchorLine, AAnchorCharacter, ALine, ACharacter: Integer): TAtlasCaretSpan;
begin
  Result.AnchorLine := AAnchorLine;
  Result.AnchorCharacter := AAnchorCharacter;
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

{ TAtlasMultiCaretsAdapterTests }

procedure TAtlasMultiCaretsAdapterTests.SpansBecomeCaretsInOrder;
var
  mCarets: TAtlasCarets;
begin
  mCarets := TAtlasMultiCaretsAdapter.CaretsOf([Span(3, 1, 3, 4), Span(0, 2, 0, 2)]);
  Assert.AreEqual(2, Integer(Length(mCarets)));
  Assert.AreEqual(3, mCarets[0].AnchorLine);
  Assert.AreEqual(1, mCarets[0].AnchorCharacter);
  Assert.AreEqual(4, mCarets[0].Character);
  Assert.IsTrue(mCarets[0].HasSelection);
  Assert.IsFalse(mCarets[1].HasSelection, 'Anker = Marke: ohne Markierung');
  Assert.AreEqual(-1, mCarets[1].Column);
end;

procedure TAtlasMultiCaretsAdapterTests.PlacesOnlyWhenAvailable;
var
  mAvailable: Boolean;
  mPlaced: Integer;
  mFile: string;
  mCarets: IAtlasMultiCarets;
begin
  mAvailable := False;
  mPlaced := 0;
  mCarets := TAtlasMultiCaretsAdapter.Create(
    function: Boolean
    begin
      Result := mAvailable;
    end,
    function(const AFileName: string; const ACarets: TAtlasCarets): Boolean
    begin
      mFile := AFileName;
      mPlaced := Length(ACarets);
      Result := True;
    end);
  Assert.IsFalse(mCarets.Place('a.pas', [Span(0, 0, 0, 1)]), 'Mehrfachmarken aus');
  Assert.AreEqual(0, mPlaced);
  mAvailable := True;
  Assert.IsTrue(mCarets.Available);
  Assert.IsFalse(mCarets.Place('a.pas', nil), 'ohne Bereiche');
  Assert.IsTrue(mCarets.Place('a.pas', [Span(0, 0, 0, 1), Span(1, 0, 1, 1)]));
  Assert.AreEqual(2, mPlaced);
  Assert.AreEqual('a.pas', mFile);
  mFile := '';
end;

end.
