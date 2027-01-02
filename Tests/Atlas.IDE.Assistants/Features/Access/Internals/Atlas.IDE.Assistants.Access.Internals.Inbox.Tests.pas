unit Atlas.IDE.Assistants.Access.Internals.Inbox.Tests;

// Gemeinsamer Teil der Eingänge für Aufträge des MCP-Servers (TAtlasFileInbox):
// wartende Aufträge, Übernahme und Antwort.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasFileInboxTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ListsOnlyWaitingRequests;
    [Test]
    procedure ClaimsARequestOnlyOnce;
    [Test]
    procedure AnswerReplacesTheResultAndRemovesTheTakenRequest;
    [Test]
    procedure ListsRequestsInOrderOfArrival;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.Assistants.Access.Internals.Inbox,
  Atlas.Tests.TempFolder,
  System.DateUtils;

{ TAtlasFileInboxTests }

procedure TAtlasFileInboxTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-FileInbox-' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
end;

procedure TAtlasFileInboxTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure Put(const AFolder, AName, AText: string);
begin
  TFile.WriteAllText(TPath.Combine(AFolder, AName), AText, TEncoding.UTF8);
end;

procedure TAtlasFileInboxTests.ListsOnlyWaitingRequests;
var
  mPending: TArray<string>;
begin
  // a vor b anlegen: Pending ordnet nach der Zeit der Datei, nur bei gleicher Zeit nach dem Namen.
  Put(FFolder, 'a.json', '{}');
  Put(FFolder, 'b.json', '{}');
  Put(FFolder, 'c.json.tmp', '{}');
  Put(FFolder, 'd.taken', '{}');
  Put(FFolder, 'e.result.json', '{}');
  mPending := TAtlasFileInbox.Pending(FFolder);
  Assert.AreEqual(2, Integer(Length(mPending)));
  Assert.AreEqual('a.json', ExtractFileName(mPending[0]));
  Assert.AreEqual('b.json', ExtractFileName(mPending[1]));
  Assert.AreEqual(0, Integer(Length(TAtlasFileInbox.Pending(TPath.Combine(FFolder, 'fehlt')))));
end;

procedure TAtlasFileInboxTests.ClaimsARequestOnlyOnce;
var
  mId, mText: string;
begin
  Put(FFolder, 'r1.json', '{"x":1}');
  Assert.IsTrue(TAtlasFileInbox.Claim(TPath.Combine(FFolder, 'r1.json'), mId, mText));
  Assert.AreEqual('r1', mId);
  Assert.AreEqual('{"x":1}', mText);
  Assert.IsTrue(FileExists(TPath.Combine(FFolder, 'r1.taken')));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, 'r1.json')));
  // Schon übernommen oder vom MCP-Server zurückgezogen: kein Zuschlag, aber die Kennung.
  Assert.IsFalse(TAtlasFileInbox.Claim(TPath.Combine(FFolder, 'r1.json'), mId, mText));
  Assert.AreEqual('r1', mId);
  Assert.AreEqual('', mText);
end;

procedure TAtlasFileInboxTests.AnswerReplacesTheResultAndRemovesTheTakenRequest;
var
  mId, mText: string;
begin
  Put(FFolder, 'r2.json', '{}');
  Put(FFolder, 'r2.result.json', 'alt');
  Assert.IsTrue(TAtlasFileInbox.Claim(TPath.Combine(FFolder, 'r2.json'), mId, mText));
  TAtlasFileInbox.Answer(FFolder, mId, '{"ok":true}');
  Assert.AreEqual('{"ok":true}', TFile.ReadAllText(TPath.Combine(FFolder, 'r2.result.json'), TEncoding.UTF8));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, 'r2.taken')));
  Assert.IsFalse(FileExists(TPath.Combine(FFolder, 'r2.result.json.tmp')));
  Assert.AreEqual(0, Integer(Length(TAtlasFileInbox.Pending(FFolder))), 'Antwort ist kein Auftrag');
end;

procedure TAtlasFileInboxTests.ListsRequestsInOrderOfArrival;
var
  mPending: TArray<string>;
  mStart: TDateTime;
begin
  // Die Namen sind zufällige Kennungen; es zählt die Änderungszeit, bei Gleichstand der Name.
  mStart := EncodeDateTime(2027, 1, 2, 10, 0, 0, 0);
  Put(FFolder, 'a.json', '{}');
  Put(FFolder, 'c.json', '{}');
  Put(FFolder, 'b.json', '{}');
  TFile.SetLastWriteTime(TPath.Combine(FFolder, 'a.json'), IncSecond(mStart, 10));
  TFile.SetLastWriteTime(TPath.Combine(FFolder, 'b.json'), mStart);
  TFile.SetLastWriteTime(TPath.Combine(FFolder, 'c.json'), mStart);
  mPending := TAtlasFileInbox.Pending(FFolder);
  Assert.AreEqual(3, Integer(Length(mPending)));
  Assert.AreEqual('b.json', ExtractFileName(mPending[0]));
  Assert.AreEqual('c.json', ExtractFileName(mPending[1]));
  Assert.AreEqual('a.json', ExtractFileName(mPending[2]));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFileInboxTests);

end.
