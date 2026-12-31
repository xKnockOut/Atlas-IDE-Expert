unit Atlas.IDE.Welcome.Shell.OwnTiles.Sources.Tests;

// Tests zu den Quellen der eigenen Kacheln (#3807), die nicht bei jeder Frage neu gelesen werden: Kacheln der .atlas
// des aktiven Projekts, seine Zahlen und die Liste der persönlichen Kacheln.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileSourcesTests = class
  public
    /// <summary>Die .atlas wird nur bei anderem Projekt oder neuem Stand gelesen.</summary>
    [Test]
    procedure TeamTextIsReadOncePerState;
    [Test]
    procedure TeamChangeIsNoticed;
    /// <summary>Gezählt wird nur bei anderem Projekt, neuen Befunden und nach Forget.</summary>
    [Test]
    procedure NumbersAreCountedOncePerState;
    /// <summary>Gelöschte persönliche Kacheln werden einmal genannt; beim ersten Lesen gibt es nichts zu
    /// vergleichen, aber etwas aufzuräumen.</summary>
    [Test]
    procedure DeletedPersonalTilesAreNamedOnce;
    /// <summary>Kaputter Einstellungstext heißt nicht „alles gelöscht“.</summary>
    [Test]
    procedure UnreadableItemsDeleteNothing;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Shell.OwnTiles.Sources;

{ TAtlasOwnTileSourcesTests }

procedure TAtlasOwnTileSourcesTests.TeamTextIsReadOncePerState;
var
  mTeam: TAtlasOwnTileTeamText;
  mVersion, mReads: Integer;
begin
  mVersion := 1;
  mReads := 0;
  mTeam := TAtlasOwnTileTeamText.Create(
    function: Integer
    begin
      Result := mVersion;
    end,
    function(AProject: string): string
    begin
      Inc(mReads);
      Result := AProject + '#' + mVersion.ToString;
    end);
  try
    Assert.AreEqual('', mTeam.TextOf(''), 'ohne Projekt');
    Assert.AreEqual(0, mReads, 'ohne Projekt wird nichts gelesen');
    Assert.AreEqual('A#1', mTeam.TextOf('A'));
    Assert.AreEqual('A#1', mTeam.TextOf('A'));
    Assert.AreEqual(1, mReads, 'einmal je Stand');
    Assert.AreEqual('B#1', mTeam.TextOf('B'), 'anderes Projekt');
    mVersion := 2;
    Assert.AreEqual('B#2', mTeam.TextOf('B'), 'neuer Stand');
    Assert.AreEqual(3, mReads);
  finally
    mTeam.Free;
  end;
end;

procedure TAtlasOwnTileSourcesTests.TeamChangeIsNoticed;
var
  mTeam: TAtlasOwnTileTeamText;
  mVersion: Integer;
begin
  mVersion := 5;
  mTeam := TAtlasOwnTileTeamText.Create(
    function: Integer
    begin
      Result := mVersion;
    end,
    function(AProject: string): string
    begin
      Result := AProject;
    end);
  try
    mTeam.TextOf('A');
    Assert.IsFalse(mTeam.Changed, 'gerade gelesen');
    mVersion := 6;
    Assert.IsTrue(mTeam.Changed, 'neuer Stand');
    Assert.IsTrue(mTeam.Changed, 'bleibt gemeldet, bis jemand liest');
    mTeam.TextOf('A');
    Assert.IsFalse(mTeam.Changed);
    mVersion := 7;
    mTeam.TextOf('');
    Assert.IsFalse(mTeam.Changed, 'auch ohne Projekt gelesen');
  finally
    mTeam.Free;
  end;
end;

procedure TAtlasOwnTileSourcesTests.NumbersAreCountedOncePerState;
var
  mNumbers: TAtlasOwnTileNumberCount;
  mVersion, mCounts: Integer;
begin
  mVersion := 1;
  mCounts := 0;
  mNumbers := TAtlasOwnTileNumberCount.Create(
    function: Integer
    begin
      Result := mVersion;
    end,
    function(AProject: string): TAtlasOwnTileNumbers
    begin
      Inc(mCounts);
      Result := Default(TAtlasOwnTileNumbers);
      Result.Errors := mCounts;
    end);
  try
    Assert.AreEqual(0, mNumbers.OfProject('').Errors);
    Assert.AreEqual(0, mCounts, 'ohne Projekt wird nicht gezählt');
    Assert.AreEqual(1, mNumbers.OfProject('A').Errors);
    Assert.AreEqual(1, mNumbers.OfProject('A').Errors, 'gleicher Stand');
    Assert.AreEqual(2, mNumbers.OfProject('B').Errors, 'anderes Projekt');
    mVersion := 2;
    Assert.AreEqual(3, mNumbers.OfProject('B').Errors, 'neue Befunde');
    mNumbers.Forget;
    Assert.AreEqual(4, mNumbers.OfProject('B').Errors, 'nach Forget');
  finally
    mNumbers.Free;
  end;
end;

procedure TAtlasOwnTileSourcesTests.DeletedPersonalTilesAreNamedOnce;
const
  cTwo = '[{"id":"w1","type":"note","title":"A"},{"id":"w2","type":"note","title":"B"}]';
  cOne = '[{"id":"w2","type":"note","title":"B"}]';
var
  mPersonals: TAtlasOwnTilePersonals;
  mGone: TArray<string>;
begin
  mPersonals := TAtlasOwnTilePersonals.Create;
  try
    Assert.IsTrue(mPersonals.Take(cTwo, mGone), 'erstes Lesen');
    Assert.AreEqual(0, Integer(Length(mGone)));
    Assert.AreEqual('atlas.widget.w1,atlas.widget.w2', string.Join(',', mPersonals.Ids));
    Assert.IsFalse(mPersonals.Take(cTwo, mGone), 'unverändert');
    Assert.IsTrue(mPersonals.Take(cOne, mGone));
    Assert.AreEqual('atlas.widget.w1', string.Join(',', mGone));
    Assert.IsFalse(mPersonals.Take(cOne, mGone), 'nur einmal');
    Assert.IsTrue(mPersonals.Take('', mGone), 'alle gelöscht');
    Assert.AreEqual('atlas.widget.w2', string.Join(',', mGone));
  finally
    mPersonals.Free;
  end;
end;

procedure TAtlasOwnTileSourcesTests.UnreadableItemsDeleteNothing;
var
  mPersonals: TAtlasOwnTilePersonals;
  mGone: TArray<string>;
begin
  mPersonals := TAtlasOwnTilePersonals.Create;
  try
    mPersonals.Take('[{"id":"w1","type":"note","title":"A"}]', mGone);
    Assert.IsFalse(mPersonals.Take('[{"id":', mGone));
    Assert.AreEqual(0, Integer(Length(mGone)));
    Assert.AreEqual('atlas.widget.w1', string.Join(',', mPersonals.Ids));
    Assert.IsFalse(mPersonals.Take('{"id":"w1"}', mGone), 'keine Liste');
  finally
    mPersonals.Free;
  end;
end;

end.
