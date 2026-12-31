unit Atlas.Common.Semantics.Internals.OutputCalls.Tests;

// Tests für die Ausgabestelle im Ereignisprotokoll (#4002): Aufruf, in dessen Argument eine Ausgabe steht
// (durch Format und PChar hindurch), Ausgabe-Routinen (OutputDebugString und eigene) und die umgebende Routine.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOutputCallsTests = class
  private
    /// <summary>Aufruf um das erste Stringliteral von AText.</summary>
    function CallAroundLiteral(const AText: string): string;
  public
    [Test]
    procedure LoggerAroundFormat;
    [Test]
    procedure OutputDebugStringAroundCast;
    [Test]
    procedure ConcatenationInsideCall;
    [Test]
    procedure LaterArgumentOfLogger;
    [Test]
    procedure AssignmentHasNoCall;
    [Test]
    procedure FormatArgumentListHasNoCall;
    [Test]
    procedure FormatStringOfStrFmt;
    [Test]
    procedure OtherArgumentOfFormatRoutineHasNoCall;
    [Test]
    procedure StatementEndClosesTheCall;
    [Test]
    procedure UnmatchedBracketsAreHarmless;
    [Test]
    procedure BuiltInOutputRoutines;
    [Test]
    procedure CustomMethodMatchesAnyQualifier;
    [Test]
    procedure CustomRoutineNeedsWholeName;
    [Test]
    procedure InnermostImplementationIsTheRoutine;
    /// <summary>Gleicher Anfang, überlappende Bereiche und beliebige Reihenfolge der Symbole.</summary>
    [Test]
    procedure RoutinesInAnyOrder;
    [Test]
    procedure NoRoutineOutsideImplementations;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Semantics.Internals.OutputCalls;

function TOutputCallsTests.CallAroundLiteral(const AText: string): string;
var
  mTokens: TArray<TPascalToken>;
  mCalls: TOutputCalls;
  mIndex: Integer;
begin
  Result := '?';
  mTokens := TPascalLexer.CodeTokens(AText);
  mCalls := TOutputCalls.Create(mTokens, nil);
  try
    for mIndex := 0 to High(mTokens) do
    begin
      if mTokens[mIndex].Kind = TPascalTokenKind.StringLiteral then
      begin
        Exit(mCalls.CallOf(mIndex));
      end;
    end;
  finally
    mCalls.Free;
  end;
end;

procedure TOutputCallsTests.LoggerAroundFormat;
begin
  Assert.AreEqual('FLog.Warn',
    CallAroundLiteral('FLog.Warn(Format(''Verbindung zu %s getrennt, neuer Versuch in %d s'', [FServer, 5]));'));
end;

procedure TOutputCallsTests.OutputDebugStringAroundCast;
begin
  Assert.AreEqual('OutputDebugString', CallAroundLiteral('OutputDebugString(PChar(''Server bereit''));'));
  Assert.AreEqual('Winapi.Windows.OutputDebugStringW',
    CallAroundLiteral('Winapi.Windows.OutputDebugStringW(PWideChar(string(''Server bereit'')));'));
end;

procedure TOutputCallsTests.ConcatenationInsideCall;
begin
  Assert.AreEqual('Log', CallAroundLiteral('Log(mName + '' beendet nach '' + IntToStr(N) + '' ms'');'));
end;

procedure TOutputCallsTests.LaterArgumentOfLogger;
begin
  Assert.AreEqual('Protokoll', CallAroundLiteral('Protokoll(lvWarn, ''Abfrage abgebrochen'');'));
end;

procedure TOutputCallsTests.AssignmentHasNoCall;
begin
  Assert.AreEqual('', CallAroundLiteral('S := ''Server bereit'';'));
end;

procedure TOutputCallsTests.FormatArgumentListHasNoCall;
begin
  Assert.AreEqual('', CallAroundLiteral('Log(Format(X, [''Kunde gespeichert'']));'));
end;

procedure TOutputCallsTests.FormatStringOfStrFmt;
begin
  // StrFmt hat den Formatstring als zweites Argument.
  Assert.AreEqual('Log', CallAroundLiteral('Log(StrFmt(P, ''Kunde %s gespeichert'', [X]));'));
end;

procedure TOutputCallsTests.OtherArgumentOfFormatRoutineHasNoCall;
begin
  // Ein Literal an anderer Stelle als der Formatstring ist kein Ausgabetext von Log.
  Assert.AreEqual('', CallAroundLiteral('Log(StrFmt(''Puffer'', F, [X]));'));
end;

procedure TOutputCallsTests.StatementEndClosesTheCall;
begin
  // Unfertiger Text: Die offene Klammer von Log gehört nicht mehr zum Text der nächsten Anweisung.
  Assert.AreEqual('', CallAroundLiteral('Log(mName; S := ''Server bereit'';'));
  // Ein Ende in einer inneren Klammer berührt den äußeren Aufruf nicht.
  Assert.AreEqual('Log', CallAroundLiteral('Log(Los(A; B), ''Server bereit'');'));
end;

procedure TOutputCallsTests.UnmatchedBracketsAreHarmless;
begin
  Assert.AreEqual('', CallAroundLiteral(')) ''Server bereit'''));
  Assert.AreEqual('Log', CallAroundLiteral(')]; Log(''Server bereit'));
  Assert.AreEqual('', CallAroundLiteral('(''Server bereit'')'));
end;

procedure TOutputCallsTests.BuiltInOutputRoutines;
begin
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('OutputDebugString', nil));
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('outputdebugstringa', nil));
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('Winapi.Windows.OutputDebugStringW', nil));
  Assert.IsFalse(TOutputCalls.IsOutputRoutine('ShowMessage', nil));
  Assert.IsFalse(TOutputCalls.IsOutputRoutine('', nil));
end;

procedure TOutputCallsTests.CustomMethodMatchesAnyQualifier;
var
  mRoutines: TArray<string>;
begin
  mRoutines := ['TLogger.Warn', ' Log '];
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('FLog.Warn', mRoutines));
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('Self.FLogger.Warn', mRoutines));
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('Warn', mRoutines));
  Assert.IsFalse(TOutputCalls.IsOutputRoutine('FLog.Info', mRoutines));
end;

procedure TOutputCallsTests.CustomRoutineNeedsWholeName;
var
  mRoutines: TArray<string>;
begin
  mRoutines := ['Log'];
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('log', mRoutines));
  Assert.IsTrue(TOutputCalls.IsOutputRoutine('Shell.Log', mRoutines));
  Assert.IsFalse(TOutputCalls.IsOutputRoutine('Catalog', mRoutines));
  Assert.IsFalse(TOutputCalls.IsOutputRoutine('LogFile', mRoutines));
end;

/// <summary>Routine an APosition laut ASymbols; '' ohne.</summary>
function RoutineOf(const ASymbols: TArray<TIndexSymbol>; const APosition: TTextPosition): string;
var
  mCalls: TOutputCalls;
begin
  mCalls := TOutputCalls.Create(nil, ASymbols);
  try
    Result := mCalls.RoutineAt(APosition);
  finally
    mCalls.Free;
  end;
end;

function Symbol(const AName, AContainer: string; AKind: TIndexSymbolKind; AFirst, ALast: Integer;
  AInterface: Boolean): TIndexSymbol;
begin
  Result := Default(TIndexSymbol);
  Result.Name := AName;
  Result.Container := AContainer;
  Result.Kind := AKind;
  Result.InInterface := AInterface;
  Result.Range := TTextRange.Create(AFirst, 0, ALast, 4);
end;

procedure TOutputCallsTests.InnermostImplementationIsTheRoutine;
var
  mSymbols: TArray<TIndexSymbol>;
begin
  mSymbols := [Symbol('TData', '', TIndexSymbolKind.ClassType, 3, 8, True),
    Symbol('Connect', 'TData', TIndexSymbolKind.Method, 70, 90, False),
    Symbol('Retry', '', TIndexSymbolKind.Routine, 71, 75, False),
    Symbol('Start', '', TIndexSymbolKind.Routine, 100, 110, False)];
  Assert.AreEqual('TData.Connect', RoutineOf(mSymbols, TTextPosition.Create(77, 6)));
  Assert.AreEqual('Retry', RoutineOf(mSymbols, TTextPosition.Create(74, 2)));
  Assert.AreEqual('Start', RoutineOf(mSymbols, TTextPosition.Create(105, 2)));
end;

procedure TOutputCallsTests.RoutinesInAnyOrder;
var
  mSymbols: TArray<TIndexSymbol>;
begin
  mSymbols := [Symbol('Letzte', '', TIndexSymbolKind.Routine, 60, 70, False),
    Symbol('Aussen', '', TIndexSymbolKind.Routine, 10, 50, False),
    Symbol('Innen', '', TIndexSymbolKind.Routine, 20, 25, False),
    Symbol('Danach', '', TIndexSymbolKind.Routine, 30, 35, False),
    Symbol('Zweite', '', TIndexSymbolKind.Routine, 10, 12, False)];
  Assert.AreEqual('Aussen', RoutineOf(mSymbols, TTextPosition.Create(11, 0)));
  Assert.AreEqual('Aussen', RoutineOf(mSymbols, TTextPosition.Create(27, 0)));
  Assert.AreEqual('Danach', RoutineOf(mSymbols, TTextPosition.Create(30, 0)));
  Assert.AreEqual('Aussen', RoutineOf(mSymbols, TTextPosition.Create(40, 0)));
  Assert.AreEqual('', RoutineOf(mSymbols, TTextPosition.Create(55, 0)));
  Assert.AreEqual('Letzte', RoutineOf(mSymbols, TTextPosition.Create(60, 0)));
  Assert.AreEqual('', RoutineOf(mSymbols, TTextPosition.Create(70, 4)));
end;

procedure TOutputCallsTests.NoRoutineOutsideImplementations;
var
  mSymbols: TArray<TIndexSymbol>;
begin
  mSymbols := [Symbol('Connect', 'TData', TIndexSymbolKind.Method, 5, 5, True),
    Symbol('cText', '', TIndexSymbolKind.Constant, 12, 12, False)];
  Assert.AreEqual('', RoutineOf(mSymbols, TTextPosition.Create(5, 6)));
  Assert.AreEqual('', RoutineOf(mSymbols, TTextPosition.Create(12, 6)));
  Assert.AreEqual('', RoutineOf(nil, TTextPosition.Create(12, 6)));
end;

initialization
  TDUnitX.RegisterTestFixture(TOutputCallsTests);

end.
