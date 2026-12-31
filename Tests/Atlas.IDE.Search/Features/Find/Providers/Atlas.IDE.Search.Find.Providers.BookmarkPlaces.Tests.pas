unit Atlas.IDE.Search.Find.Providers.BookmarkPlaces.Tests;

// Tests der Stellen für eine Lesezeichengruppe aus den Treffern einer Suche über Dateien (#2557).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasSearchBookmarkPlacesTests = class
  public
    /// <summary>Eine Stelle je Zeile, in der Reihenfolge der Dateien und Treffer.</summary>
    [Test]
    procedure OnePlacePerLine;
    [Test]
    procedure NoResultsNoPlaces;
    /// <summary>Bei regulärem Ausdruck kein Suchtext (kein automatisches Abhaken).</summary>
    [Test]
    procedure RegexHasNoSearchText;
    /// <summary>Bei einer Wertsuche ebenso: In der Zeile kann eine andere Schreibweise stehen.</summary>
    [Test]
    procedure ValueHasNoSearchText;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Contract.BookmarkPlaces,
  Atlas.IDE.Search.Find.Providers.BookmarkPlaces;

function Hits(const AFileName: string; const ALines: array of Integer): TAtlasFileHits;
var
  mIndex: Integer;
begin
  Result := Default(TAtlasFileHits);
  Result.FileName := AFileName;
  SetLength(Result.Hits, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    Result.Hits[mIndex] := TAtlasSearchHit.Create(ALines[mIndex], mIndex, 3);
  end;
end;

function Places: IAtlasSearchBookmarkPlaces;
begin
  Result := TAtlasSearchBookmarkPlaces.Create;
end;

{ TAtlasSearchBookmarkPlacesTests }

procedure TAtlasSearchBookmarkPlacesTests.OnePlacePerLine;
var
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
begin
  mPlaces := Places.Places([Hits('C:\P\A.pas', [3, 3, 9]), Hits('C:\P\B.pas', [0])]);
  Assert.AreEqual(3, Integer(Length(mPlaces)));
  Assert.AreEqual('C:\P\A.pas', mPlaces[0].FileName);
  Assert.AreEqual(3, mPlaces[0].Line);
  Assert.AreEqual(9, mPlaces[1].Line);
  Assert.AreEqual('C:\P\B.pas', mPlaces[2].FileName);
  Assert.AreEqual(0, mPlaces[2].Line);
end;

procedure TAtlasSearchBookmarkPlacesTests.NoResultsNoPlaces;
begin
  Assert.AreEqual(0, Integer(Length(Places.Places(nil))));
  Assert.AreEqual(0, Integer(Length(Places.Places([Hits('C:\P\A.pas', [])]))));
end;

procedure TAtlasSearchBookmarkPlacesTests.ValueHasNoSearchText;
var
  mQuery: TAtlasSearchQuery;
begin
  mQuery := Default(TAtlasSearchQuery);
  mQuery.Text := '15790320';
  mQuery.Options.Value := True;
  Assert.AreEqual('', Places.SearchText(mQuery));
end;

procedure TAtlasSearchBookmarkPlacesTests.RegexHasNoSearchText;
var
  mQuery: TAtlasSearchQuery;
begin
  mQuery := Default(TAtlasSearchQuery);
  mQuery.Text := 'FreeAndNil';
  Assert.AreEqual('FreeAndNil', Places.SearchText(mQuery));
  mQuery.Options.Regex := True;
  Assert.AreEqual('', Places.SearchText(mQuery));
end;

end.
