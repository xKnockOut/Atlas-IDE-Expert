unit Atlas.IDE.Debugger.Debug.Internals.EventSiteWait.Tests;

// Sprung zur Ausgabestelle, der auf den Server wartet (#4002, #4310): rechtzeitig, zu spät, Text noch nicht gefragt,
// Index unvollständig, kein Server.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Contract.EventSites;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasEventSiteWaitTests = class
  private
    FSites: IAtlasEventSites;
    FWait: IAtlasEventSiteWait;
    /// <summary>Beantwortet die nächste Anfrage mit AJson um ANow; liefert, was der Sprung tut, und die Stellen.
    /// </summary>
    function Reply(const AJson: string; ANow: UInt64; out AFound: TArray<TAtlasEventSite>): TAtlasEventSiteOutcome;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Antwort rechtzeitig: springen, aber nur einmal.</summary>
    [Test]
    procedure AnswerInTimeJumpsOnce;
    /// <summary>Endgültig keine Stelle: auch das ist eine Antwort auf den Doppelklick.</summary>
    [Test]
    procedure NoSiteIsAnAnswer;
    /// <summary>Antwort nach der Zeitgrenze: Der Cursor bleibt, wo er ist.</summary>
    [Test]
    procedure LateAnswerDoesNotJump;
    /// <summary>Beim Doppelklick lief schon eine Anfrage ohne den Text: auf die nächste warten.</summary>
    [Test]
    procedure TextNotYetAskedKeepsWaiting;
    /// <summary>Der Server liest das Projekt noch ein: melden und nicht weiter warten.</summary>
    [Test]
    procedure IncompleteIndexIsReported;
    /// <summary>Keine Antwort vom Server: melden.</summary>
    [Test]
    procedure MissingServerIsReported;
    /// <summary>Ohne wartenden Sprung und nach Stop geschieht nichts.</summary>
    [Test]
    procedure NobodyWaiting;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Internals.EventSites,
  Atlas.IDE.Debugger.Debug.Internals.EventSiteWait;

const
  cNow = UInt64(100000);
  cFound = '{"units":3,"lines":[{"text":"Start","matches":[{"pattern":"Start","file":"C:/P/A.pas","line":1}]}]}';
  cNotFound = '{"units":3,"lines":[{"text":"Start","matches":[]}]}';
  cIndexing = '{"units":3,"indexing":true,"lines":[{"text":"Start","matches":[]}]}';
  cOther = '{"units":3,"lines":[{"text":"Ende","matches":[]}]}';

/// <summary>Ausgabe AText des Programms.</summary>
function Entry(const AText: string): TAtlasEventEntry;
begin
  Result := TAtlasEventEntry.Create(0, TAtlasEventKind.Output, '', AText);
end;

{ TAtlasEventSiteWaitTests }

procedure TAtlasEventSiteWaitTests.Setup;
begin
  FSites := TAtlasEventSites.Create;
  FWait := TAtlasEventSiteWait.Create;
end;

procedure TAtlasEventSiteWaitTests.TearDown;
begin
  FWait := nil;
  FSites := nil;
end;

function TAtlasEventSiteWaitTests.Reply(const AJson: string; ANow: UInt64; out AFound: TArray<TAtlasEventSite>):
  TAtlasEventSiteOutcome;
var
  mRequest: TAtlasEventSiteRequest;
  mAnswer: TAtlasEventSiteAnswer;
begin
  Assert.IsTrue(FSites.NextRequest(mRequest), 'eine Anfrage steht an');
  mAnswer := FSites.Accept(mRequest.Id, AJson);
  Result := FWait.Answered(FSites, mAnswer.Complete, AJson <> '', ANow, AFound);
end;

procedure TAtlasEventSiteWaitTests.AnswerInTimeJumpsOnce;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  Assert.IsTrue(Reply(cFound, cNow + cAtlasEventSiteJumpWithinMs, mFound) = TAtlasEventSiteOutcome.Choose);
  Assert.AreEqual('A:2', mFound[0].Place);
  FSites.Want(Entry('Ende'), True);
  Assert.IsTrue(Reply(cOther, cNow, mFound) = TAtlasEventSiteOutcome.Nothing, 'schon gesprungen');
end;

procedure TAtlasEventSiteWaitTests.NoSiteIsAnAnswer;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  Assert.IsTrue(Reply(cNotFound, cNow, mFound) = TAtlasEventSiteOutcome.Choose);
  Assert.AreEqual(0, Integer(Length(mFound)));
end;

procedure TAtlasEventSiteWaitTests.LateAnswerDoesNotJump;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  Assert.IsTrue(Reply(cFound, cNow + cAtlasEventSiteJumpWithinMs + 1, mFound) = TAtlasEventSiteOutcome.Nothing);
end;

procedure TAtlasEventSiteWaitTests.TextNotYetAskedKeepsWaiting;
var
  mFound: TArray<TAtlasEventSite>;
  mRequest: TAtlasEventSiteRequest;
  mAnswer: TAtlasEventSiteAnswer;
begin
  FSites.Want(Entry('Ende'), False);
  Assert.IsTrue(FSites.NextRequest(mRequest));
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  mAnswer := FSites.Accept(mRequest.Id, cOther);
  Assert.IsTrue(FWait.Answered(FSites, mAnswer.Complete, True, cNow, mFound) = TAtlasEventSiteOutcome.Nothing);
  Assert.IsTrue(Reply(cFound, cNow + 1, mFound) = TAtlasEventSiteOutcome.Choose, 'mit der nächsten Antwort');
end;

procedure TAtlasEventSiteWaitTests.IncompleteIndexIsReported;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  Assert.IsTrue(Reply(cIndexing, cNow, mFound) = TAtlasEventSiteOutcome.Indexing);
  Assert.IsTrue(Reply(cFound, cNow, mFound) = TAtlasEventSiteOutcome.Nothing, 'kein später Sprung');
end;

procedure TAtlasEventSiteWaitTests.MissingServerIsReported;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  FWait.Start(Entry('Start'), cNow);
  Assert.IsTrue(Reply('', cNow, mFound) = TAtlasEventSiteOutcome.NoServer);
end;

procedure TAtlasEventSiteWaitTests.NobodyWaiting;
var
  mFound: TArray<TAtlasEventSite>;
begin
  FSites.Want(Entry('Start'), True);
  Assert.IsTrue(Reply('', cNow, mFound) = TAtlasEventSiteOutcome.Nothing, 'nicht begonnen');
  FWait.Start(Entry('Start'), cNow);
  FWait.Stop;
  Assert.IsTrue(Reply(cFound, cNow, mFound) = TAtlasEventSiteOutcome.Nothing, 'abgebrochen');
end;

end.
