/// <summary>Handle-Unterschied je Fenster und Modul (#4010) mit gefälschter Messung und Uhr: Wartezeit, Zeile im
/// Protokoll, Zuwachs je Öffnen und Schließen, nur im Diagnosemodus.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.HandleTrace.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.GuiHandles,
  Atlas.IDE.Base.Core.Diagnostics.HandleTrace;

type
  [TestFixture]
  TAtlasHandleTraceTests = class
  private
    FTrace: TAtlasHandleTrace;
    FNow: TAtlasGuiHandles;
    FClock: Int64;
    FEnabled: Boolean;
    FLog: TArray<string>;
    /// <summary>Messung, Uhr, Schalter und Protokoll aus den Feldern.</summary>
    function Host: TAtlasHandleTraceHost;
    /// <summary>Das Dockfenster „Atlas-Struktur“ wird geöffnet.</summary>
    procedure Open;
    /// <summary>„Atlas-Struktur“ ist zu; das Öffnen und Schließen hat AGdi und AUser Handles übrig gelassen.
    /// </summary>
    procedure Close(AGdi, AUser: Integer);
    /// <summary>Die Wartezeit ist um, der Takt misst.</summary>
    procedure Settle;
    /// <summary>Öffnen, Schließen und Messen in einem.</summary>
    procedure Cycle(AGdi, AUser: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ClosedWindowLogsTheDifference;
    /// <summary>Die IDE gibt Handles verzögert frei: vor Ablauf der Wartezeit keine Zeile.</summary>
    [Test]
    procedure NothingIsMeasuredBeforeItSettled;
    [Test]
    procedure EachClosingIsLoggedOnce;
    [Test]
    procedure FewerHandlesShowAMinus;
    [Test]
    procedure WithoutDiagnosticModeNothingIsLogged;
    /// <summary>Modus erst nach dem Öffnen eingeschaltet: ohne Ausgangswert keine Zeile.</summary>
    [Test]
    procedure WindowOpenedBeforeTheModeIsSkipped;
    /// <summary>Schneller wieder geöffnet, als gemessen wird: ein Unterschied über beide Durchgänge.</summary>
    [Test]
    procedure QuickReopeningCountsBothCycles;
    [Test]
    procedure SameDialogTwiceCountsTheOuterOne;
    [Test]
    procedure ModuleIsMeasuredSinceLoadingEvenWithoutMode;
    [Test]
    procedure ModulesLoadedBeforeGetTheStartValue;
    /// <summary>Ein anderes Atlas-Fenster ist inzwischen offen: Zeile mit Hinweis, kein Leckverdacht.</summary>
    [Test]
    procedure OtherWindowsAreNamedAndNotCounted;
    /// <summary>Der erste Durchgang füllt Bild-Caches und zählt nicht; danach steht der Mittelwert da.</summary>
    [Test]
    procedure GrowthIsTheAverageAfterTheFirstCycle;
    [Test]
    procedure CycleWithoutGrowthClearsTheSuspicion;
    [Test]
    procedure GrowthListsTheWorstFirst;
    [Test]
    procedure SwitchingTheModeOffForgetsWindows;
  end;

implementation

uses
  System.SysUtils;

const
  cWindow = 'Atlas-Struktur';
  cDialog = 'TAtlasReportDialog';
  cModule = 'Atlas.IDE.Tracker';
  cStartGdi = 1000;
  cStartUser = 500;

{ TAtlasHandleTraceTests }

procedure TAtlasHandleTraceTests.Setup;
begin
  FNow := Default(TAtlasGuiHandles);
  FNow.Gdi := cStartGdi;
  FNow.User := cStartUser;
  FClock := 0;
  FEnabled := True;
  FLog := nil;
  FTrace := TAtlasHandleTrace.Create(Host);
end;

procedure TAtlasHandleTraceTests.TearDown;
begin
  FreeAndNil(FTrace);
  FLog := nil;
end;

function TAtlasHandleTraceTests.Host: TAtlasHandleTraceHost;
begin
  Result.Measure :=
    function: TAtlasGuiHandles
    begin
      Result := FNow;
    end;
  Result.NowMs :=
    function: Int64
    begin
      Result := FClock;
    end;
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.Log :=
    procedure(AText: string)
    begin
      FLog := FLog + [AText];
    end;
end;

procedure TAtlasHandleTraceTests.Open;
begin
  FTrace.Note(TAtlasHandleOwner.Window, cWindow, True);
end;

procedure TAtlasHandleTraceTests.Close(AGdi, AUser: Integer);
begin
  Inc(FNow.Gdi, AGdi);
  Inc(FNow.User, AUser);
  FTrace.Note(TAtlasHandleOwner.Window, cWindow, False);
end;

procedure TAtlasHandleTraceTests.Settle;
begin
  Inc(FClock, TAtlasHandleTrace.cSettleMs);
  FTrace.Tick;
end;

procedure TAtlasHandleTraceTests.Cycle(AGdi, AUser: Integer);
begin
  Open;
  Close(AGdi, AUser);
  Settle;
end;

procedure TAtlasHandleTraceTests.ClosedWindowLogsTheDifference;
begin
  Cycle(46, 3);
  Assert.AreEqual('Fenster Atlas-Struktur geschlossen: GDI +46, USER +3 gegenüber dem Öffnen',
    string.Join('|', FLog));
end;

procedure TAtlasHandleTraceTests.NothingIsMeasuredBeforeItSettled;
begin
  Open;
  Close(46, 3);
  Inc(FClock, TAtlasHandleTrace.cSettleMs - 1);
  FTrace.Tick;
  Assert.AreEqual(0, Integer(Length(FLog)));
  // Bis hierher gibt die IDE 40 davon wieder frei.
  Dec(FNow.Gdi, 40);
  Inc(FClock);
  FTrace.Tick;
  Assert.Contains(string.Join('|', FLog), 'GDI +6, USER +3');
end;

procedure TAtlasHandleTraceTests.EachClosingIsLoggedOnce;
begin
  Cycle(1, 0);
  Settle;
  Settle;
  Assert.AreEqual(1, Integer(Length(FLog)));
end;

procedure TAtlasHandleTraceTests.FewerHandlesShowAMinus;
begin
  Cycle(-12, 0);
  Assert.Contains(string.Join('|', FLog), 'GDI -12, USER 0');
end;

procedure TAtlasHandleTraceTests.WithoutDiagnosticModeNothingIsLogged;
begin
  FEnabled := False;
  Cycle(46, 3);
  Assert.AreEqual(0, Integer(Length(FLog)));
end;

procedure TAtlasHandleTraceTests.WindowOpenedBeforeTheModeIsSkipped;
begin
  FEnabled := False;
  Open;
  FEnabled := True;
  Close(46, 3);
  Settle;
  Assert.AreEqual(0, Integer(Length(FLog)));
end;

procedure TAtlasHandleTraceTests.QuickReopeningCountsBothCycles;
begin
  Open;
  Close(20, 1);
  Open;
  Close(20, 1);
  Settle;
  Assert.AreEqual('Fenster Atlas-Struktur geschlossen (2-mal): GDI +40, USER +2 gegenüber dem Öffnen',
    string.Join('|', FLog));
end;

procedure TAtlasHandleTraceTests.SameDialogTwiceCountsTheOuterOne;
begin
  FTrace.Note(TAtlasHandleOwner.Window, cDialog, True);
  Inc(FNow.Gdi, 5);
  FTrace.Note(TAtlasHandleOwner.Window, cDialog, True);
  FTrace.Note(TAtlasHandleOwner.Window, cDialog, False);
  Settle;
  Assert.AreEqual(0, Integer(Length(FLog)), 'das äußere Fenster ist noch offen');
  FTrace.Note(TAtlasHandleOwner.Window, cDialog, False);
  Settle;
  Assert.AreEqual('Fenster TAtlasReportDialog geschlossen: GDI +5, USER 0 gegenüber dem Öffnen',
    string.Join('|', FLog));
end;

procedure TAtlasHandleTraceTests.ModuleIsMeasuredSinceLoadingEvenWithoutMode;
begin
  FEnabled := False;
  FTrace.Note(TAtlasHandleOwner.Module, cModule, True);
  FTrace.Tick;
  FEnabled := True;
  Inc(FNow.Gdi, 12);
  FTrace.Note(TAtlasHandleOwner.Module, cModule, False);
  Settle;
  Assert.AreEqual('Modul Atlas.IDE.Tracker entladen: GDI +12, USER 0 gegenüber dem Laden', string.Join('|', FLog));
end;

procedure TAtlasHandleTraceTests.ModulesLoadedBeforeGetTheStartValue;
begin
  FTrace.Loaded([cModule]);
  Inc(FNow.User, 7);
  // Die Meldung des schon bekannten Moduls ändert den Ausgangswert nicht.
  FTrace.Loaded([cModule]);
  FTrace.Note(TAtlasHandleOwner.Module, cModule, False);
  Settle;
  Assert.Contains(string.Join('|', FLog), 'GDI 0, USER +7');
end;

procedure TAtlasHandleTraceTests.OtherWindowsAreNamedAndNotCounted;
begin
  Cycle(10, 0);
  Cycle(10, 0);
  FLog := nil;
  Open;
  FTrace.Note(TAtlasHandleOwner.Window, cDialog, True);
  Close(300, 20);
  Settle;
  Assert.AreEqual('Fenster Atlas-Struktur geschlossen: GDI +300, USER +20 gegenüber dem Öffnen ' +
    '(inzwischen andere Atlas-Fenster geöffnet oder geschlossen)', string.Join('|', FLog));
  Assert.AreEqual(0, Integer(Length(FTrace.Growth)), 'erst zwei gewertete Durchgänge sind ein Verdacht');
end;

procedure TAtlasHandleTraceTests.GrowthIsTheAverageAfterTheFirstCycle;
begin
  Cycle(400, 30);
  Assert.AreEqual(0, Integer(Length(FTrace.Growth)));
  Cycle(46, 3);
  Assert.AreEqual(0, Integer(Length(FTrace.Growth)));
  Cycle(48, 1);
  Assert.AreEqual(1, Integer(Length(FTrace.Growth)));
  Assert.AreEqual(cWindow, FTrace.Growth[0].Name);
  Assert.AreEqual(47, FTrace.Growth[0].Gdi);
  Assert.AreEqual(2, FTrace.Growth[0].User);
end;

procedure TAtlasHandleTraceTests.CycleWithoutGrowthClearsTheSuspicion;
begin
  Cycle(400, 30);
  Cycle(46, 3);
  Cycle(48, 1);
  Cycle(0, 0);
  Assert.AreEqual(0, Integer(Length(FTrace.Growth)));
end;

procedure TAtlasHandleTraceTests.GrowthListsTheWorstFirst;
var
  mIndex: Integer;
begin
  for mIndex := 1 to 3 do
  begin
    Cycle(5, 0);
    FTrace.Note(TAtlasHandleOwner.Window, cDialog, True);
    Inc(FNow.Gdi, 30);
    FTrace.Note(TAtlasHandleOwner.Window, cDialog, False);
    Settle;
  end;
  Assert.AreEqual(2, Integer(Length(FTrace.Growth)));
  Assert.AreEqual(cDialog, FTrace.Growth[0].Name);
  Assert.AreEqual(cWindow, FTrace.Growth[1].Name);
end;

procedure TAtlasHandleTraceTests.SwitchingTheModeOffForgetsWindows;
begin
  Cycle(400, 30);
  Cycle(46, 3);
  Cycle(48, 1);
  Open;
  FEnabled := False;
  FTrace.Tick;
  Assert.AreEqual(0, Integer(Length(FTrace.Growth)));
  FEnabled := True;
  FLog := nil;
  Close(46, 3);
  Settle;
  Assert.AreEqual(0, Integer(Length(FLog)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHandleTraceTests);

end.
