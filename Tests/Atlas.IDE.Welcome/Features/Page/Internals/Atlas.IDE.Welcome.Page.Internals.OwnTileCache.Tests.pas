/// <summary>Tests des Zwischenspeichers eigener Kacheln: Anfrage erkennen, Schreiben, Lesen, Aufräumen.</summary>
unit Atlas.IDE.Welcome.Page.Internals.OwnTileCache.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Welcome.Page.Internals.OwnTileCache;

type
  [TestFixture]
  [Category('Atlas.IDE.Welcome')]
  TAtlasOwnTileCacheTests = class
  private
    FFolder: string;
    /// <summary>Stand mit zwei von sieben Treffern zur Anfrage ARequest.</summary>
    function Stand(const ARequest: string): TAtlasOwnTileStand;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RequestKeyTellsQueriesApart;
    [Test]
    procedure ProjectOnlyCountsWithoutAConnection;
    [Test]
    procedure ReadsBackWhatItWrote;
    [Test]
    procedure OtherRequestIsNoStand;
    [Test]
    procedure BrokenAndForeignFilesAreNoStand;
    [Test]
    procedure CleanupRemovesDeletedTiles;
    [Test]
    procedure IdsNeverLeaveTheFolder;
  end;

implementation

uses
  System.DateUtils,
  System.IOUtils,
  System.SysUtils;

const
  cBugs = 'atlas.widget.bugs';
  cTeamBugs = 'atlas.widget.team.bugs';

/// <summary>Anfrage nach der Abfrage AName über AConnection für das Projekt AProject.</summary>
function Request(const AConnection, AName, AProject: string): TAtlasIssueQueryRequest;
begin
  Result := Default(TAtlasIssueQueryRequest);
  Result.Query.Connection := AConnection;
  Result.Query.Name := AName;
  Result.Project := AProject;
  Result.MaxItems := 5;
end;

{ TAtlasOwnTileCacheTests }

procedure TAtlasOwnTileCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-owntiles-' + TGUID.NewGuid.ToString);
end;

procedure TAtlasOwnTileCacheTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TAtlasOwnTileCacheTests.Stand(const ARequest: string): TAtlasOwnTileStand;
begin
  Result := Default(TAtlasOwnTileStand);
  Result.At := EncodeDateTime(2026, 12, 22, 9, 30, 15, 0);
  Result.Request := ARequest;
  Result.Target := 'f1';
  Result.Total := 7;
  Result.More := True;
  SetLength(Result.Items, 2);
  Result.Items[0].Key := 'ATL-412';
  Result.Items[0].Title := 'Absturz „beim“ Öffnen';
  Result.Items[0].State := 'Offen';
  Result.Items[1].Key := '#7';
end;

procedure TAtlasOwnTileCacheTests.RequestKeyTellsQueriesApart;
var
  mBase, mOther: TAtlasIssueQueryRequest;
begin
  mBase := Request('Firma', 'Bugs', '');
  mOther := mBase;
  Assert.AreEqual(TAtlasOwnTileCache.RequestKey(mBase), TAtlasOwnTileCache.RequestKey(mOther));
  mOther.Query.Name := 'Tests';
  Assert.AreNotEqual(TAtlasOwnTileCache.RequestKey(mBase), TAtlasOwnTileCache.RequestKey(mOther));
  mOther := mBase;
  mOther.Query.Kind := TAtlasIssueQueryKind.Saved;
  Assert.AreNotEqual(TAtlasOwnTileCache.RequestKey(mBase), TAtlasOwnTileCache.RequestKey(mOther));
  mOther := mBase;
  mOther.MaxItems := 6;
  Assert.AreNotEqual(TAtlasOwnTileCache.RequestKey(mBase), TAtlasOwnTileCache.RequestKey(mOther));
end;

procedure TAtlasOwnTileCacheTests.ProjectOnlyCountsWithoutAConnection;
begin
  Assert.AreEqual(TAtlasOwnTileCache.RequestKey(Request('Firma', 'Bugs', 'C:\A.dproj')),
    TAtlasOwnTileCache.RequestKey(Request('Firma', 'Bugs', 'C:\B.dproj')));
  Assert.AreNotEqual(TAtlasOwnTileCache.RequestKey(Request('', 'Bugs', 'C:\A.dproj')),
    TAtlasOwnTileCache.RequestKey(Request('', 'Bugs', 'C:\B.dproj')));
end;

procedure TAtlasOwnTileCacheTests.ReadsBackWhatItWrote;
var
  mStand: TAtlasOwnTileStand;
begin
  TAtlasOwnTileCache.Save(FFolder, cBugs, Stand('k'));
  Assert.IsTrue(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand));
  Assert.AreEqual(EncodeDateTime(2026, 12, 22, 9, 30, 15, 0), mStand.At, OneSecond);
  Assert.AreEqual('f1', mStand.Target);
  Assert.AreEqual(7, mStand.Total);
  Assert.IsTrue(mStand.More);
  Assert.AreEqual(2, Integer(Length(mStand.Items)));
  Assert.AreEqual('ATL-412', mStand.Items[0].Key);
  Assert.AreEqual('Absturz „beim“ Öffnen', mStand.Items[0].Title);
  Assert.AreEqual('Offen', mStand.Items[0].State);
  Assert.AreEqual('#7', mStand.Items[1].Key);
end;

procedure TAtlasOwnTileCacheTests.OtherRequestIsNoStand;
var
  mStand: TAtlasOwnTileStand;
begin
  TAtlasOwnTileCache.Save(FFolder, cBugs, Stand('k'));
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'andere', mStand));
  Assert.AreEqual(0, Integer(Length(mStand.Items)));
end;

procedure TAtlasOwnTileCacheTests.BrokenAndForeignFilesAreNoStand;
var
  mStand: TAtlasOwnTileStand;
  mFile: string;
begin
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand), 'keine Datei');
  TAtlasOwnTileCache.Save(FFolder, cBugs, Stand('k'));
  mFile := TPath.Combine(FFolder, cBugs + '.json');
  Assert.IsTrue(TFile.Exists(mFile));
  TFile.WriteAllText(mFile, TFile.ReadAllText(mFile).Replace('"version":1', '"version":99'));
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand), 'andere Version');
  TFile.WriteAllText(mFile, '{"version":1,');
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand), 'halbe Datei');
end;

procedure TAtlasOwnTileCacheTests.CleanupRemovesDeletedTiles;
var
  mStand: TAtlasOwnTileStand;
  mForeign: string;
begin
  TAtlasOwnTileCache.Save(FFolder, cBugs, Stand('k'));
  TAtlasOwnTileCache.Save(FFolder, 'atlas.widget.weg', Stand('k'));
  TAtlasOwnTileCache.Save(FFolder, cTeamBugs, Stand('k'));
  mForeign := TPath.Combine(FFolder, 'anderes.json');
  TFile.WriteAllText(mForeign, '{}');
  TAtlasOwnTileCache.Cleanup(FFolder, [cBugs], Now);
  Assert.IsTrue(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand));
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, 'atlas.widget.weg', 'k', mStand), 'gelöschte Kachel');
  Assert.IsTrue(TAtlasOwnTileCache.TryLoad(FFolder, cTeamBugs, 'k', mStand), 'anderes Projekt offen');
  Assert.IsTrue(TFile.Exists(mForeign), 'fremde Datei');
  TAtlasOwnTileCache.Cleanup(FFolder, [cBugs], IncDay(Now, TAtlasOwnTileCache.cTeamDays + 1));
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, cTeamBugs, 'k', mStand), 'lange nicht benutzt');
  Assert.IsTrue(TAtlasOwnTileCache.TryLoad(FFolder, cBugs, 'k', mStand));
end;

procedure TAtlasOwnTileCacheTests.IdsNeverLeaveTheFolder;
var
  mStand: TAtlasOwnTileStand;
begin
  TAtlasOwnTileCache.Save(FFolder, 'atlas.widget...' + PathDelim + 'x', Stand('k'));
  Assert.IsFalse(TAtlasOwnTileCache.TryLoad(FFolder, 'atlas.widget...' + PathDelim + 'x', 'k', mStand));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnTileCacheTests);

end.
