unit Atlas.IDE.Debugger.Debug.Internals.EventLogFlow.Tests;

// Tests für die Entscheidungen des Ereignisprotokolls außerhalb von Einordnung und Ablage (#579, #1967): Zeilen des
// Fensters, Logpunkte, Symbol eines Eintrags, Zeit seit dem Start, Dateiname; ohne IDE.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasEventLogFlowTests = class
  public
    [Test]
    procedure WindowLinesSkippedWhileWatching;
    /// <summary>An der Längengrenze der IDE bleibt die Zahl der Zeilen gleich; neue zählen trotzdem (#4571).</summary>
    [Test]
    procedure NewLinesFoundAtIdeLimit;
    /// <summary>Angehängt, geleert, leer und nachträglich geänderte letzte Zeile (#4571).</summary>
    [Test]
    procedure NewLinesFoundWithoutLimit;
    [Test]
    procedure MergerFollowsPrefix;
    [Test]
    procedure LogpointSteps;
    [Test]
    procedure FindSymbolPrefersFullName;
    [Test]
    procedure ElapsedAndSaveName;
    /// <summary>Verdecktes Fenster: Die Änderung bleibt vorgemerkt, bis es zu sehen ist.</summary>
    [Test]
    procedure HiddenWindowIsFilledLater;
    /// <summary>Der Zeitgeber läuft nur, solange eine Sitzung, ein Leser oder ein verdecktes Fenster wartet.</summary>
    [Test]
    procedure TimerStopsWithoutWork;
  end;

implementation

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Debugger.Debug.Internals.EventLog,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint,
  Atlas.IDE.Debugger.Debug.Contract.EventLog,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint,
  Atlas.IDE.Debugger.Debug.Internals.EventLogFlow;

function Symbol(const AContainer, AName, AFileName: string; ALine: Integer): TAtlasSymbol;
begin
  Result := Default(TAtlasSymbol);
  Result.Container := AContainer;
  Result.Name := AName;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

/// <summary>Erste neue Zeile in ALines, wenn AKnown Zeilen gelesen waren, die letzten davon ATail.</summary>
function FirstNew(AKnown: Integer; const ATail, ALines: TArray<string>): Integer;
begin
  Result := TAtlasEventLogFlow.FirstNew(AKnown, ATail, Length(ALines),
    function(AIndex: Integer): string
    begin
      Result := ALines[AIndex];
    end);
end;

{ TAtlasEventLogFlowTests }

procedure TAtlasEventLogFlowTests.NewLinesFoundAtIdeLimit;
begin
  // Grenze 4: „a“ und „b“ fielen vorn weg, „e“ und „f“ kamen dazu.
  Assert.AreEqual(2, FirstNew(4, ['c', 'd'], ['c', 'd', 'e', 'f']));
  // Die IDE kürzt auf einmal um mehr als neu dazukommt.
  Assert.AreEqual(1, FirstNew(4, ['d'], ['d', 'e']));
  // Nichts Neues.
  Assert.AreEqual(4, FirstNew(4, ['c', 'd'], ['a', 'b', 'c', 'd']));
  // Mehr neue Zeilen als die Grenze: alle.
  Assert.AreEqual(0, FirstNew(4, ['c', 'd'], ['v', 'w', 'x', 'y']));
end;

procedure TAtlasEventLogFlowTests.NewLinesFoundWithoutLimit;
begin
  Assert.AreEqual(2, FirstNew(2, ['a', 'b'], ['a', 'b', 'c']));
  // Gleiche Zeilen: am bisherigen Ende weiter.
  Assert.AreEqual(2, FirstNew(2, ['a', 'a'], ['a', 'a', 'a']));
  Assert.AreEqual(0, FirstNew(0, nil, ['a', 'b']));
  // Geleert und neu begonnen bzw. leer.
  Assert.AreEqual(0, FirstNew(3, ['b', 'c'], ['x']));
  Assert.AreEqual(0, FirstNew(3, ['b', 'c'], nil));
  // Letzte Zeile nachträglich ergänzt: nichts doppelt.
  Assert.AreEqual(2, FirstNew(2, ['a', 'b'], ['a', 'b (2)', 'c']));
end;

procedure TAtlasEventLogFlowTests.WindowLinesSkippedWhileWatching;
begin
  Assert.IsTrue(TAtlasEventLogFlow.SkipFromWindow(True, TAtlasEventKind.Module));
  Assert.IsTrue(TAtlasEventLogFlow.SkipFromWindow(True, TAtlasEventKind.Thread));
  Assert.IsTrue(TAtlasEventLogFlow.SkipFromWindow(True, TAtlasEventKind.Process));
  Assert.IsFalse(TAtlasEventLogFlow.SkipFromWindow(True, TAtlasEventKind.Breakpoint));
  Assert.IsFalse(TAtlasEventLogFlow.SkipFromWindow(False, TAtlasEventKind.Module));
end;

procedure TAtlasEventLogFlowTests.MergerFollowsPrefix;
var
  mMerger: IAtlasLogpointMerger;
begin
  Assert.IsTrue(TAtlasEventLogFlow.NeedsMerger(nil, '[LOG]'));
  mMerger := TAtlasLogpointMerger.Create('[LOG]');
  try
    Assert.IsFalse(TAtlasEventLogFlow.NeedsMerger(mMerger, '[LOG]'));
    Assert.IsTrue(TAtlasEventLogFlow.NeedsMerger(mMerger, '[TRACE]'));
  finally
    mMerger := nil;
  end;
end;

procedure TAtlasEventLogFlowTests.LogpointSteps;
var
  mMerger: IAtlasLogpointMerger;
  mOutput: string;
begin
  mMerger := TAtlasLogpointMerger.Create('[LOG]');
  try
    // Keine Haltepunktzeile und nichts wartet: bleibt.
    Assert.AreEqual<TAtlasLogpointStep>(TAtlasLogpointStep.Keep,
      TAtlasEventLogFlow.LogpointStep(mMerger, TAtlasEventKind.Output, '[LOG] fertig', mOutput));
    Assert.AreEqual<TAtlasLogpointStep>(TAtlasLogpointStep.Keep,
      TAtlasEventLogFlow.LogpointStep(mMerger, TAtlasEventKind.Breakpoint, 'anderer Haltepunkt', mOutput));
    Assert.AreEqual<TAtlasLogpointStep>(TAtlasLogpointStep.Drop,
      TAtlasEventLogFlow.LogpointStep(mMerger, TAtlasEventKind.Breakpoint, '[LOG] x={0} · Unit1.pas:12', mOutput));
    // Die Zeile mit dem Wert ist keine Haltepunktzeile, gehört aber zur wartenden Meldung.
    Assert.AreEqual<TAtlasLogpointStep>(TAtlasLogpointStep.Merged,
      TAtlasEventLogFlow.LogpointStep(mMerger, TAtlasEventKind.Output, 'x: 42', mOutput));
    Assert.AreEqual('[LOG] x=42 · Unit1.pas:12', mOutput);
  finally
    mMerger := nil;
  end;
end;

procedure TAtlasEventLogFlowTests.FindSymbolPrefersFullName;
var
  mFound: TAtlasSymbol;
begin
  Assert.AreEqual('Button1Click', TAtlasEventLogFlow.SymbolName('Main.TForm1.Button1Click'));
  Assert.IsTrue(TAtlasEventLogFlow.FindSymbol([Symbol('TForm2', 'Button1Click', 'B.pas', 1),
    Symbol('TForm1', 'Button1Click', '', 2), Symbol('TForm1', 'button1click', 'A.pas', 3)],
    'Main.TForm1.Button1Click', mFound));
  Assert.AreEqual(3, mFound.Line);
  // Kein ganzer Name passt: der erste mit Datei.
  Assert.IsTrue(TAtlasEventLogFlow.FindSymbol([Symbol('TForm2', 'Button1Click', 'B.pas', 1),
    Symbol('TForm3', 'Button1Click', 'C.pas', 4)], 'Main.TForm1.Button1Click', mFound));
  Assert.AreEqual(1, mFound.Line);
  Assert.IsFalse(TAtlasEventLogFlow.FindSymbol([Symbol('TForm1', 'Button2Click', 'A.pas', 1)],
    'TForm1.Button1Click', mFound));
  Assert.AreEqual('', mFound.Name);
end;

procedure TAtlasEventLogFlowTests.ElapsedAndSaveName;
begin
  Assert.AreEqual<Int64>(0, TAtlasEventLogFlow.Elapsed(0, 5000));
  Assert.AreEqual<Int64>(1500, TAtlasEventLogFlow.Elapsed(3500, 5000));
  Assert.AreEqual('Kunden-events.txt', TAtlasEventLogFlow.SaveName('Kunden.dproj'));
  Assert.AreEqual('-events.txt', TAtlasEventLogFlow.SaveName(''));
end;

procedure TAtlasEventLogFlowTests.HiddenWindowIsFilledLater;
begin
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Fill,
    TAtlasEventLogFlow.RefreshStep(True, True, True, False), 'zu sehen');
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Wait,
    TAtlasEventLogFlow.RefreshStep(True, True, False, False), 'verdeckt, auch nach der Sitzung');
end;

procedure TAtlasEventLogFlowTests.TimerStopsWithoutWork;
begin
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Wait,
    TAtlasEventLogFlow.RefreshStep(False, True, True, True), 'Sitzung läuft');
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Wait,
    TAtlasEventLogFlow.RefreshStep(True, False, False, True), 'Sitzung läuft, ohne Fenster');
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Stop,
    TAtlasEventLogFlow.RefreshStep(False, True, False, False), 'nichts geändert');
  Assert.AreEqual<TAtlasEventLogRefresh>(TAtlasEventLogRefresh.Stop,
    TAtlasEventLogFlow.RefreshStep(True, False, False, False), 'ohne Fenster füllt erst das Zeigen');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasEventLogFlowTests);

end.
