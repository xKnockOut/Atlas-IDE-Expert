unit Atlas.IDE.Tracker.Issues.Hosting.Host.Tests;

// IAtlasTrackerHost in der IDE (#3536): Die Klasse bindet kein ToolsAPI mehr ein; ob der Debugger läuft, reicht die
// Shell herein. Geprüft werden der Takt (bis zur Freigabe), die Abfrage des Debuggers, das Menü ohne Einträge und der
// Commit-Dialog: Ohne einen solchen Dialog vorn ändert EditCommitMessage nichts.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract.Host,
  Atlas.IDE.Tracker.Issues.Hosting.Host;

type
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  THostTests = class
  private
    FHost: IAtlasTrackerHost;
    FHostObject: TAtlasTrackerHost;
    FTicks: Integer;
    procedure Make(const ADebuggerRunning: TFunc<Boolean>);
    procedure Pump(AMs: Integer);
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure DebuggerRunningFollowsTheQueryOfTheShell;
    [Test]
    procedure DebuggerRunningAsksEveryTime;
    [Test]
    procedure DebuggerRunningIsFalseWithoutQuery;
    [Test]
    procedure AppActiveIsTheStateOfTheApplication;
    [Test]
    procedure TickerCallsBackUntilReleased;
    [Test]
    procedure PopupMenuWithoutEntriesShowsNothing;
    [Test]
    procedure EditCommitMessageWithoutCommitDialogChangesNothing;
    [Test]
    procedure EditCommitMessageWithoutEditFunctionChangesNothing;
  end;

implementation

uses
  System.Classes,
  System.Types,
  Vcl.Forms,
  Atlas.Tests.Wait;

{ THostTests }

procedure THostTests.Make(const ADebuggerRunning: TFunc<Boolean>);
begin
  FHostObject := TAtlasTrackerHost.Create(ADebuggerRunning);
  FHost := FHostObject;
end;

procedure THostTests.Pump(AMs: Integer);
begin
  // Die Bedingung wird nie wahr: TTestWait fragt sie bis zum Ablauf ab, jede Abfrage lässt den Timer des Prüflings
  // laufen.
  TTestWait.Reached(
    function: Boolean
    begin
      Application.ProcessMessages;
      Result := False;
    end, AMs);
end;

procedure THostTests.TearDown;
begin
  FHost := nil;
  FHostObject := nil;
  FTicks := 0;
end;

procedure THostTests.DebuggerRunningFollowsTheQueryOfTheShell;
begin
  Make(
    function: Boolean
    begin
      Result := True;
    end);
  Assert.IsTrue(FHost.DebuggerRunning);
  FHost := nil;
  Make(
    function: Boolean
    begin
      Result := False;
    end);
  Assert.IsFalse(FHost.DebuggerRunning);
end;

procedure THostTests.DebuggerRunningAsksEveryTime;
var
  mRunning: Boolean;
begin
  mRunning := False;
  Make(
    function: Boolean
    begin
      Result := mRunning;
    end);
  Assert.IsFalse(FHost.DebuggerRunning);
  mRunning := True;
  Assert.IsTrue(FHost.DebuggerRunning);
  mRunning := False;
  Assert.IsFalse(FHost.DebuggerRunning);
end;

procedure THostTests.DebuggerRunningIsFalseWithoutQuery;
begin
  Make(nil);
  Assert.IsFalse(FHost.DebuggerRunning);
end;

procedure THostTests.AppActiveIsTheStateOfTheApplication;
begin
  Make(nil);
  Assert.AreEqual(Application.Active, FHost.AppActive);
end;

procedure THostTests.TickerCallsBackUntilReleased;
const
  cIntervalMs = 10;
  cWaitMs = 3000;
  cQuietMs = 150;
var
  mTicker: IInterface;
  mAfterRelease: Integer;
begin
  Make(nil);
  FTicks := 0;
  mTicker := FHost.StartTicker(cIntervalMs,
    procedure
    begin
      Inc(FTicks);
    end);
  Assert.IsNotNull(mTicker, 'Takt');
  Assert.IsTrue(TTestWait.Reached(
    function: Boolean
    begin
      Application.ProcessMessages;
      Result := FTicks >= 2;
    end, cWaitMs), 'zwei Takte');
  mTicker := nil;
  mAfterRelease := FTicks;
  Pump(cQuietMs);
  Assert.AreEqual(mAfterRelease, FTicks, 'nach der Freigabe kein Takt mehr');
end;

procedure THostTests.PopupMenuWithoutEntriesShowsNothing;
var
  mNone: TAtlasTrackerMenuEntries;
begin
  Make(nil);
  mNone := nil;
  Assert.IsNull(FHostObject.Menu, 'vor dem ersten Aufruf kein Menü');
  FHost.PopupMenu(mNone, Point(0, 0));
  Assert.IsNotNull(FHostObject.Menu);
  Assert.AreEqual(0, Integer(FHostObject.Menu.Items.Count));
end;

procedure THostTests.EditCommitMessageWithoutCommitDialogChangesNothing;
var
  mCalled: Boolean;
begin
  Make(nil);
  mCalled := False;
  Assert.IsFalse(FHost.EditCommitMessage(
    function(AText: string): string
    begin
      mCalled := True;
      Result := AText + ' (#1)';
    end));
  Assert.IsFalse(mCalled, 'ohne Commit-Dialog wird der Text nicht angefragt');
end;

procedure THostTests.EditCommitMessageWithoutEditFunctionChangesNothing;
begin
  Make(nil);
  Assert.IsFalse(FHost.EditCommitMessage(nil));
end;

end.
