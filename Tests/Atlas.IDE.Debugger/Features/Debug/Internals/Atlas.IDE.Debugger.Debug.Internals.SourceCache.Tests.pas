unit Atlas.IDE.Debugger.Debug.Internals.SourceCache.Tests;

// Tests für die gemerkte Suche nach Quelltexten eines Aufrufstapels (#4573): gefundene und nicht gefundene Dateien,
// Groß-/Kleinschreibung, Leeren.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasDebugSourceCacheTests = class
  public
    [Test]
    procedure RemembersFoundPath;
    [Test]
    procedure RemembersNotFound;
    [Test]
    procedure ClearForgetsAll;
    [Test]
    procedure NewSessionForgetsAll;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.CallStack,
  Atlas.IDE.Debugger.Debug.Internals.SourceCache;

{ TAtlasDebugSourceCacheTests }

procedure TAtlasDebugSourceCacheTests.RemembersFoundPath;
var
  mCache: IAtlasDebugSourceCache;
  mPath: string;
begin
  mCache := TAtlasDebugSourceCache.Create;
  Assert.IsFalse(mCache.TryGet('Kunden.pas', mPath), 'noch nicht gesucht');
  Assert.AreEqual('', mPath);
  mCache.Put('Kunden.pas', 'C:\Projekt\Kunden.pas');
  Assert.IsTrue(mCache.TryGet('KUNDEN.PAS', mPath), 'Groß-/Kleinschreibung egal');
  Assert.AreEqual('C:\Projekt\Kunden.pas', mPath);
end;

procedure TAtlasDebugSourceCacheTests.RemembersNotFound;
var
  mCache: IAtlasDebugSourceCache;
  mPath: string;
begin
  mCache := TAtlasDebugSourceCache.Create;
  mCache.Put('Fremd.pas', '');
  Assert.IsTrue(mCache.TryGet('Fremd.pas', mPath), 'nicht noch einmal suchen');
  Assert.AreEqual('', mPath);
end;

procedure TAtlasDebugSourceCacheTests.ClearForgetsAll;
var
  mCache: IAtlasDebugSourceCache;
  mPath: string;
begin
  mCache := TAtlasDebugSourceCache.Create;
  mCache.Put('Kunden.pas', 'C:\Projekt\Kunden.pas');
  mCache.Put('Fremd.pas', '');
  mCache.Clear;
  Assert.IsFalse(mCache.TryGet('Kunden.pas', mPath));
  Assert.IsFalse(mCache.TryGet('Fremd.pas', mPath));
end;

procedure TAtlasDebugSourceCacheTests.NewSessionForgetsAll;
var
  mCache: IAtlasDebugSourceCache;
  mPath: string;
begin
  mCache := TAtlasDebugSourceCache.Create;
  Assert.IsTrue(mCache.EnterSession(0), 'erster Zugriff');
  mCache.Put('Kunden.pas', 'C:\GruppeA\Kunden.pas');
  Assert.IsFalse(mCache.EnterSession(0), 'dieselbe Sitzung');
  Assert.IsTrue(mCache.TryGet('Kunden.pas', mPath));
  Assert.IsTrue(mCache.EnterSession(1), 'neue Sitzung');
  Assert.IsFalse(mCache.TryGet('Kunden.pas', mPath), 'Ort der alten Projektgruppe');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDebugSourceCacheTests);

end.
