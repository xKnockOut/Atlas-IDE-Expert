unit Atlas.IDE.VersionControl.LocalHistory.Internals.News.Tests;

// Meldungen des lokalen Verlaufs (#4005): Zuhörer erfahren Neues im Hauptthread, ein Fehler steht je Art einmal im
// Protokoll.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Tests.LocalHistoryDouble,
  Atlas.IDE.VersionControl.LocalHistory.Internals.News;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasLocalHistoryNewsTests = class
  private
    FCalls: TLocalHistoryCalls;
    FDouble: TLocalHistoryDouble;
    FHistory: IAtlasLocalHistory;
    FNews: IAtlasLocalHistoryNews;
    /// <summary>Zahl der Meldungen an den ersten Zuhörer.</summary>
    FTold: Integer;
    /// <summary>Zeilen des Protokolls.</summary>
    FLog: string;
    /// <summary>Meldet FTold als Zuhörer an.</summary>
    function Listen: Integer;
    /// <summary>Sieht den Verlauf nach einem Speichern an.</summary>
    procedure SaveAndLook;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Gemeldet wird nur, was neu ist.</summary>
    [Test]
    procedure OnlyNewsAreTold;
    /// <summary>Auch ein Fehler und sein Ende sind neu.</summary>
    [Test]
    procedure ErrorAndItsEndAreNews;
    /// <summary>Jeder Fehlertext steht einmal im Protokoll, auch wenn dazwischen etwas gelang.</summary>
    [Test]
    procedure EveryErrorIsLoggedOnce;
    /// <summary>Endlos verschiedene Fehlertexte füllen das Protokoll nicht.</summary>
    [Test]
    procedure LoggedErrorsAreLimited;
    /// <summary>Ein abgemeldeter Zuhörer hört nichts mehr, auch wenn ihn ein anderer gerade abmeldet.</summary>
    [Test]
    procedure RemovedListenerIsNotTold;
    /// <summary>Ein Fehler eines Zuhörers trifft die anderen nicht.</summary>
    [Test]
    procedure FailingListenerDoesNotStopTheOthers;
    /// <summary>Nach dem Ende hört niemand mehr etwas.</summary>
    [Test]
    procedure SilenceEndsEverything;
    /// <summary>Ein Ergebnis kommt an, solange kein anderer Ordner dazwischenkam; ohne Empfänger passiert nichts.
    /// </summary>
    [Test]
    procedure ResultIsDeliveredOnlyInItsTurn;
    /// <summary>Neues aus dem Hintergrund kommt im Hauptthread an.</summary>
    [Test]
    procedure BackgroundNewsArriveInTheMainThread;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Tests.Wait,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

{ TAtlasLocalHistoryNewsTests }

procedure TAtlasLocalHistoryNewsTests.Setup;
begin
  FTold := 0;
  FLog := '';
  FCalls := TLocalHistoryCalls.Create;
  FDouble := TLocalHistoryDouble.Create('C:\Projekt', FCalls);
  FHistory := FDouble;
  FNews := TAtlasLocalHistoryNews.Create(
    procedure(AText: string)
    begin
      FLog := FLog + AText + '|';
    end);
end;

procedure TAtlasLocalHistoryNewsTests.TearDown;
begin
  // Was noch im Hauptthread wartet, liefe sonst in einem späteren Test.
  CheckSynchronize;
  FNews := nil;
  FHistory := nil;
  FDouble := nil;
  FreeAndNil(FCalls);
  FLog := '';
  TAtlasGuard.Fuse.ResetAll;
end;

function TAtlasLocalHistoryNewsTests.Listen: Integer;
begin
  Result := FNews.AddListener(
    procedure
    begin
      Inc(FTold);
    end);
end;

procedure TAtlasLocalHistoryNewsTests.SaveAndLook;
begin
  FHistory.RecordSaved(['C:\Projekt\A.pas']);
  FNews.Look(FHistory);
end;

procedure TAtlasLocalHistoryNewsTests.OnlyNewsAreTold;
begin
  Listen;
  SaveAndLook;
  Assert.AreEqual(1, FTold);
  FNews.Look(FHistory);
  Assert.AreEqual(1, FTold, 'nichts Neues');
  SaveAndLook;
  Assert.AreEqual(2, FTold);
end;

procedure TAtlasLocalHistoryNewsTests.ErrorAndItsEndAreNews;
begin
  SaveAndLook;
  Listen;
  FDouble.Error := 'voll';
  FNews.Look(FHistory);
  Assert.AreEqual(1, FTold);
  FNews.Look(FHistory);
  Assert.AreEqual(1, FTold, 'derselbe Fehler');
  FDouble.Error := '';
  FNews.Look(FHistory);
  Assert.AreEqual(2, FTold, 'wieder gut');
end;

procedure TAtlasLocalHistoryNewsTests.EveryErrorIsLoggedOnce;
begin
  FDouble.Error := 'voll';
  SaveAndLook;
  FDouble.Error := '';
  SaveAndLook;
  FDouble.Error := 'voll';
  SaveAndLook;
  FDouble.Error := 'schreibgeschützt';
  SaveAndLook;
  Assert.AreEqual('Lokaler Verlauf: voll|Lokaler Verlauf: schreibgeschützt|', FLog);
end;

procedure TAtlasLocalHistoryNewsTests.LoggedErrorsAreLimited;
var
  mIndex: Integer;
begin
  for mIndex := 1 to TAtlasLocalHistoryNews.cMaxLogged + 5 do
  begin
    FDouble.Error := 'Fehler ' + mIndex.ToString;
    SaveAndLook;
  end;
  Assert.AreEqual<Integer>(TAtlasLocalHistoryNews.cMaxLogged, Length(FLog.Split(['|'])) - 1);
end;

procedure TAtlasLocalHistoryNewsTests.RemovedListenerIsNotTold;
var
  mSecond: Integer;
begin
  FNews.AddListener(
    procedure
    begin
      FNews.RemoveListener(mSecond);
    end);
  mSecond := Listen;
  FNews.Tell;
  Assert.AreEqual(0, FTold);
  FNews.RemoveListener(mSecond);
  FNews.RemoveListener(4711);
end;

procedure TAtlasLocalHistoryNewsTests.FailingListenerDoesNotStopTheOthers;
begin
  FNews.AddListener(
    procedure
    begin
      raise EInvalidOpException.Create('Test');
    end);
  Listen;
  FNews.Tell;
  Assert.AreEqual(1, FTold);
end;

procedure TAtlasLocalHistoryNewsTests.SilenceEndsEverything;
begin
  Listen;
  FNews.Silence;
  FNews.Tell;
  SaveAndLook;
  Assert.AreEqual(0, FTold);
end;

procedure TAtlasLocalHistoryNewsTests.ResultIsDeliveredOnlyInItsTurn;
var
  mDone: TProc;
  mTurn: Integer;
begin
  mDone :=
    procedure
    begin
      Inc(FTold);
    end;
  mTurn := FNews.Turn;
  FNews.Deliver(mTurn, mDone);
  Assert.AreEqual(1, FTold);
  FNews.Deliver(mTurn, nil);
  FNews.Renew;
  FNews.Deliver(mTurn, mDone);
  Assert.AreEqual(1, FTold, 'anderer Ordner');
  mTurn := FNews.Turn;
  FNews.Silence;
  FNews.Deliver(mTurn, mDone);
  Assert.AreEqual(1, FTold, 'Ende');
end;

procedure TAtlasLocalHistoryNewsTests.BackgroundNewsArriveInTheMainThread;
var
  mMain: Boolean;
  mThread: TThread;
begin
  mMain := False;
  FNews.AddListener(
    procedure
    begin
      mMain := TAtlasMainThread.IsMain;
      Inc(FTold);
    end);
  mThread := TThread.CreateAnonymousThread(SaveAndLook);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    Assert.IsTrue(TTestWait.Synchronized(
      function: Boolean
      begin
        Result := FTold = 1;
      end));
    Assert.IsTrue(mMain);
  finally
    mThread.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasLocalHistoryNewsTests);

end.
