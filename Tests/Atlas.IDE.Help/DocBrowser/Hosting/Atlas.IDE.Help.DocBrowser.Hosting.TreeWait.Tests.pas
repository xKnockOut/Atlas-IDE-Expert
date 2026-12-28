unit Atlas.IDE.Help.DocBrowser.Hosting.TreeWait.Tests;

// Frist des Fensters „Atlas-Doku“ für den Baum (#114) mit gestellter Uhr: Der Server antwortet dauerhaft
// "pending" bzw. ohne das aktive Projekt; nach der Frist meldet das Fenster das unbekannte Projekt.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Help.DocBrowser.Hosting.TreeWait;

type
  [TestFixture]
  [Category('Atlas.IDE.Help')]
  TAtlasDocTreeWaitTests = class
  private
    FNow: UInt64;
    function NewWait: TAtlasDocTreeWait;
  public
    [Test]
    procedure PendingForeverEndsInUnknownAfterDeadline;
    [Test]
    procedure ForeignTreeEndsInUnknownAfterDeadline;
    [Test]
    procedure FittingTreeIsShownAndStopsTheClock;
    [Test]
    procedure ProjectChangeRestartsTheDeadline;
    /// <summary>Ohne eigene Uhr misst die Frist an TThread.GetTickCount64: Die erste wartende Antwort wartet.
    /// </summary>
    [Test]
    procedure WithoutClockUsesTickCount;
  end;

implementation

uses
  System.SysUtils;

function TAtlasDocTreeWaitTests.NewWait: TAtlasDocTreeWait;
var
  mSelf: TAtlasDocTreeWaitTests;
begin
  mSelf := Self;
  FNow := 1000;
  Result := TAtlasDocTreeWait.Create(
    function: UInt64
    begin
      Result := mSelf.FNow;
    end);
end;

procedure TAtlasDocTreeWaitTests.PendingForeverEndsInUnknownAfterDeadline;
var
  mWait: TAtlasDocTreeWait;
begin
  mWait := NewWait;
  try
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(True, False)));
    FNow := FNow + TAtlasDocTreeWait.cDeadlineMs - 1;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(True, False)), 'vor der Frist');
    FNow := FNow + 1;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Unknown), Ord(mWait.Step(True, False)), 'nach der Frist');
    FNow := FNow + TAtlasDocTreeWait.cSlowPollMs;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Unknown), Ord(mWait.Step(True, False)), 'bleibt gemeldet');
  finally
    mWait.Free;
  end;
end;

procedure TAtlasDocTreeWaitTests.ForeignTreeEndsInUnknownAfterDeadline;
var
  mWait: TAtlasDocTreeWait;
begin
  mWait := NewWait;
  try
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(False, False)));
    FNow := FNow + TAtlasDocTreeWait.cDeadlineMs;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Unknown), Ord(mWait.Step(False, False)));
  finally
    mWait.Free;
  end;
end;

procedure TAtlasDocTreeWaitTests.FittingTreeIsShownAndStopsTheClock;
var
  mWait: TAtlasDocTreeWait;
begin
  mWait := NewWait;
  try
    mWait.Step(True, False);
    FNow := FNow + TAtlasDocTreeWait.cDeadlineMs;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Show), Ord(mWait.Step(False, True)), 'auch nach der Frist');
    // Neue Wartezeit (Speichern lädt den Baum neu): Die Frist beginnt von vorn.
    FNow := FNow + 5;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(True, True)));
  finally
    mWait.Free;
  end;
end;

procedure TAtlasDocTreeWaitTests.ProjectChangeRestartsTheDeadline;
var
  mWait: TAtlasDocTreeWait;
begin
  mWait := NewWait;
  try
    mWait.Step(True, False);
    FNow := FNow + TAtlasDocTreeWait.cDeadlineMs;
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Unknown), Ord(mWait.Step(True, False)));
    Assert.IsTrue(mWait.Unknown, 'Meldung steht');
    mWait.Restart;
    Assert.IsFalse(mWait.Unknown, 'nach dem Projektwechsel ohne Meldung');

    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(True, False)), 'neues Projekt');
  finally
    mWait.Free;
  end;
end;

procedure TAtlasDocTreeWaitTests.WithoutClockUsesTickCount;
var
  mWait: TAtlasDocTreeWait;
begin
  mWait := TAtlasDocTreeWait.Create(nil);
  try
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(True, False)));
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Wait), Ord(mWait.Step(False, False)), 'Frist läuft noch');
    Assert.IsFalse(mWait.Unknown);
    Assert.AreEqual(Ord(TAtlasDocTreeWaitStep.Show), Ord(mWait.Step(False, True)));
  finally
    mWait.Free;
  end;
end;

end.
