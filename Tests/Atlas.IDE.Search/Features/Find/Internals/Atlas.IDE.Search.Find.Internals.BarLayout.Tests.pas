unit Atlas.IDE.Search.Find.Internals.BarLayout.Tests;

// Tests für den Umbruch der Suchleiste in Gruppen (#3552).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchBarLayoutTests = class
  public
    /// <summary>Breit genug: alle Gruppen in einer Zeile, Trennstrich vor jeder außer der ersten.</summary>
    [Test]
    procedure AllInOneLine;
    /// <summary>Zu schmal: die Gruppe, die nicht passt, beginnt eine neue Zeile ohne Trennstrich.</summary>
    [Test]
    procedure WrapsWholeGroups;
    /// <summary>Unsichtbare Gruppen (Breite 0) bekommen keinen Platz und keinen Trennstrich.</summary>
    [Test]
    procedure SkipsHiddenGroups;
    /// <summary>Eine Gruppe breiter als die Leiste steht allein in ihrer Zeile.</summary>
    [Test]
    procedure WideGroupStandsAlone;
    /// <summary>Genau passend bricht nicht um; der Trennstrich zählt mit.</summary>
    [Test]
    procedure ExactFitCountsSeparator;
  end;

implementation

uses
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Internals.BarLayout;

{ TAtlasSearchBarLayoutTests }

procedure TAtlasSearchBarLayoutTests.AllInOneLine;
var
  mPlaces: TArray<TAtlasSearchBarPlace>;
begin
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(300, 150, 120, 200), 1000, 10);
  Assert.AreEqual(0, mPlaces[3].Line);
  Assert.IsFalse(mPlaces[0].Separator, 'erste Gruppe ohne Trennstrich');
  Assert.IsTrue(mPlaces[1].Separator);
  Assert.AreEqual(0, mPlaces[0].Left);
  Assert.AreEqual(300, mPlaces[1].Left);
  Assert.AreEqual(460, mPlaces[2].Left, 'Gruppe plus Trennstrich davor');
  Assert.AreEqual(590, mPlaces[3].Left);
  mPlaces := nil;
end;

procedure TAtlasSearchBarLayoutTests.WrapsWholeGroups;
var
  mPlaces: TArray<TAtlasSearchBarPlace>;
begin
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(300, 150, 120, 200), 500, 10);
  Assert.AreEqual(0, mPlaces[1].Line);
  Assert.AreEqual(1, mPlaces[2].Line, 'Bereich passt nicht mehr: neue Zeile');
  Assert.AreEqual(0, mPlaces[2].Left);
  Assert.IsFalse(mPlaces[2].Separator, 'am Zeilenanfang kein Trennstrich');
  Assert.AreEqual(1, mPlaces[3].Line);
  Assert.IsTrue(mPlaces[3].Separator);
  Assert.AreEqual(120, mPlaces[3].Left, 'Trennstrich liegt in der Gruppe');
  mPlaces := nil;
end;

procedure TAtlasSearchBarLayoutTests.SkipsHiddenGroups;
var
  mPlaces: TArray<TAtlasSearchBarPlace>;
begin
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(0, 150, 0, 200), 1000, 10);
  Assert.AreEqual(-1, mPlaces[0].Line);
  Assert.AreEqual(-1, mPlaces[2].Line);
  Assert.IsFalse(mPlaces[1].Separator, 'erste sichtbare Gruppe ohne Trennstrich');
  Assert.AreEqual(0, mPlaces[1].Left);
  Assert.AreEqual(150, mPlaces[3].Left);
  Assert.AreEqual(0, mPlaces[3].Line);
  mPlaces := TAtlasSearchBarLayout.Place(nil, 1000, 10);
  Assert.AreEqual(0, Integer(Length(mPlaces)), 'ohne Gruppen keine Plätze');
  mPlaces := nil;
end;

procedure TAtlasSearchBarLayoutTests.WideGroupStandsAlone;
var
  mPlaces: TArray<TAtlasSearchBarPlace>;
begin
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(300, 150), 200, 10);
  Assert.AreEqual(0, mPlaces[0].Line, 'zu breit, steht trotzdem');
  Assert.AreEqual(1, mPlaces[1].Line);
  mPlaces := nil;
end;

procedure TAtlasSearchBarLayoutTests.ExactFitCountsSeparator;
var
  mPlaces: TArray<TAtlasSearchBarPlace>;
begin
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(300, 150), 460, 10);
  Assert.AreEqual(0, mPlaces[1].Line, 'genau passend');
  mPlaces := TAtlasSearchBarLayout.Place(TArray<Integer>.Create(300, 150), 459, 10);
  Assert.AreEqual(1, mPlaces[1].Line, 'ein Pixel zu wenig');
  mPlaces := nil;
end;

end.
