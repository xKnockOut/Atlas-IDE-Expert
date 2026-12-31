/// <summary>Tests von Atlas.IDE.Tests.Testing.Internals.BreakingResult: Antworten von find_breaking_commit und
/// find_breaking_change (#3932, #4003).</summary>
unit Atlas.IDE.Tests.Testing.Internals.BreakingResult.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasBreakingResult.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tests')]
  TAtlasBreakingResultTests = class
  public
    /// <summary>Commit-Suche: Satz, Verursacher, Routinen ohne Doppelte, Schritte und Zahlen.</summary>
    [Test]
    procedure ReadsCommitSearch;
    /// <summary>Änderungssuche: Blöcke mit alten und neuen Zeilen, Läufe und Zahlen.</summary>
    [Test]
    procedure ReadsChangeSearch;
    /// <summary>Ausgang je status der Antwort.</summary>
    [Test]
    [TestCase('Gefunden', 'found,1')]
    [TestCase('KeineCommits', 'noCommits,3')]
    [TestCase('KeineAenderungen', 'noChanges,3')]
    [TestCase('GuterStandRot', 'notReproducible,4')]
    [TestCase('GuterStandBautNicht', 'goodUnbuildable,4')]
    [TestCase('AusgangsstandRot', 'baseNotGreen,4')]
    [TestCase('GrenzeDerLaeufe', 'runLimit,2')]
    [TestCase('Abgebrochen', 'cancelled,5')]
    [TestCase('Flackernd', 'flaky,0')]
    [TestCase('Unbekannt', 'neu,0')]
    procedure MapsStatus(const AName: string; AExpected: Integer);
    /// <summary>Text statt JSON und ein Objekt ohne Satz sind kein Ergebnis.</summary>
    [Test]
    [TestCase('Text', 'Verursacher: abc')]
    [TestCase('Leer', ' ')]
    [TestCase('OhneSatz', '{"status":"found"}')]
    procedure RefusesOtherAnswers(const AText: string);
    /// <summary>Nur volle Hashs werden gekürzt.</summary>
    [Test]
    [TestCase('Hash', 'c57e8c4d0123456789abcdef0123456789abcdef,c57e8c4')]
    [TestCase('Tag', 'v2.4.2,v2.4.2')]
    procedure ShortensHashOnly(const AId, AExpected: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

procedure TAtlasBreakingResultTests.ReadsCommitSearch;
const
  cJson = '{"status":"found","good":"v1","bad":"HEAD","fork":"","commits":23,"culprit":{"commit":"abc","title":' +
    '"Rundung (#7)","pr":7},"symbols":[{"name":"TA.X","file":"A.pas","line":3},{"name":"TA.X"},{"name":"TB.Y"}],' +
    '"steps":[{"commit":"v1","outcome":"good"},{"commit":"abc","title":"Rundung (#7)","outcome":"bad","detail":' +
    '"erwartet 2","seconds":60},{"commit":"d","outcome":"skipped"}],"seconds":420,"message":"Verursacher: abc"}';
var
  mResult: TAtlasBreakingResult;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Commit, cJson, mResult));
  Assert.AreEqual(Ord(TAtlasBreakingStatus.Found), Ord(mResult.Status));
  Assert.AreEqual('Verursacher: abc', mResult.Message);
  Assert.AreEqual('v1 HEAD', mResult.Good + ' ' + mResult.Bad);
  Assert.AreEqual(23, mResult.Total);
  Assert.AreEqual('abc Rundung (#7)', mResult.Culprit.Id + ' ' + mResult.Culprit.Title);
  Assert.AreEqual('TA.X TB.Y', string.Join(' ', mResult.Symbols));
  Assert.AreEqual(3, Integer(Length(mResult.Steps)));
  Assert.AreEqual(Ord(TAtlasBreakingOutcome.Green), Ord(mResult.Steps[0].Outcome));
  Assert.AreEqual(Ord(TAtlasBreakingOutcome.Red), Ord(mResult.Steps[1].Outcome));
  Assert.AreEqual('erwartet 2', mResult.Steps[1].Detail);
  Assert.AreEqual(Ord(TAtlasBreakingOutcome.Unresolved), Ord(mResult.Steps[2].Outcome));
  Assert.AreEqual(420, mResult.Seconds);
end;

procedure TAtlasBreakingResultTests.ReadsChangeSearch;
const
  cJson = '{"status":"found","blocks":10,"cause":[{"file":"Src/A.pas","line":6,"old":["b := 2;"],"new":["b := 20;",' +
    '"c;"]},{"file":"Neu.res","line":1,"old":[],"new":[],"wholeFile":true}],"runs":[{"reverted":4,"outcome":"green"},' +
    '{"reverted":2,"outcome":"unresolved","detail":"E2003"}],"seconds":95,"message":"Ursache"}';
var
  mResult: TAtlasBreakingResult;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Change, cJson, mResult));
  Assert.AreEqual(10, mResult.Total);
  Assert.AreEqual(2, Integer(Length(mResult.Blocks)));
  Assert.AreEqual('Src/A.pas', mResult.Blocks[0].FileName);
  Assert.AreEqual(6, mResult.Blocks[0].Line);
  Assert.AreEqual('b := 2;', string.Join('|', mResult.Blocks[0].OldLines));
  Assert.AreEqual('b := 20;|c;', string.Join('|', mResult.Blocks[0].NewLines));
  Assert.IsFalse(mResult.Blocks[0].WholeFile);
  Assert.IsTrue(mResult.Blocks[1].WholeFile);
  Assert.IsFalse(mResult.Blocks[1].IsFormat);
  Assert.AreEqual(2, Integer(Length(mResult.Steps)));
  Assert.AreEqual(4, mResult.Steps[0].Reverted);
  Assert.AreEqual(Ord(TAtlasBreakingOutcome.Green), Ord(mResult.Steps[0].Outcome));
  Assert.AreEqual(Ord(TAtlasBreakingOutcome.Unresolved), Ord(mResult.Steps[1].Outcome));
end;

procedure TAtlasBreakingResultTests.MapsStatus(const AName: string; AExpected: Integer);
var
  mResult: TAtlasBreakingResult;
begin
  Assert.IsTrue(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Commit, '{"status":"' + AName + '","message":"m"}',
    mResult));
  Assert.AreEqual(AExpected, Integer(Ord(mResult.Status)));
end;

procedure TAtlasBreakingResultTests.RefusesOtherAnswers(const AText: string);
var
  mResult: TAtlasBreakingResult;
begin
  Assert.IsFalse(TAtlasBreakingResult.TryRead(TAtlasBreakingKind.Commit, AText, mResult));
end;

procedure TAtlasBreakingResultTests.ShortensHashOnly(const AId, AExpected: string);
var
  mCommit: TAtlasBreakingCommit;
begin
  mCommit := Default(TAtlasBreakingCommit);
  mCommit.Id := AId;
  Assert.AreEqual(AExpected, mCommit.ShortId);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBreakingResultTests);

end.
