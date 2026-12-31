/// <summary>Zielzeile von „Debuggen bis zum Fehlschlag“ ohne VCL: Plan für ein rotes Ergebnis und die Zeile des
/// Halts.</summary>
/// <remarks>
/// Zielzeile von „Debuggen bis zum Fehlschlag“ (#2403), ohne VCL und Open Tools API, auch unter FPC prüfbar:
/// - Plan: Was Atlas für ein rotes Ergebnis startet. Die Auswahl (Testing.Internals.Debug) enthält nur den
///   betroffenen Test bzw. Fall (--run mit seinem Namen), den einmaligen Haltepunkt (BreakLine, BreakFile) und
///   BreakForced: Der Benutzer hat „bis zum Fehlschlag“ gewählt, debug.testBreakAtStart gilt dafür nicht.
/// - Zielzeile: bei einem Fehlschlag die Assert-Zeile (Atlas.IDE.Tests.Testing.Internals.AssertLine, #1771), bei einer
///   Ausnahme die oberste Stapelzeile in einer Unit des Testprojekts, auch außerhalb der Testunit (BreakFile).
///   Läuft die Zeile mehrmals (Schleife), hält der Haltepunkt beim ersten Mal.
/// - Rückfall an die erste Anweisung der Methode: Ist das Ergebnis veraltet (der Test wurde seit dem Lauf geändert,
///   #1770), stimmt die Zeile nicht mehr (Stale); nennen weder Stacktrace noch Assert-Aufrufe eine Zeile (NoLine).
///   Why sagt dem Aufrufer, was er dem Benutzer dazu mitteilt.
/// - ForResults, ForMarks und ForNode bilden den Plan zu den Ergebnissen einer Marke der Code Lens bzw. eines Knotens
///   im Fenster „Atlas-Tests“: Es gilt das erste rote Ergebnis.
/// Zeilen sind 0-basiert; -1 = keine Zeile.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.FailureBreak;

interface

uses
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Lens;

type
{$SCOPEDENUMS ON}
  /// <summary>Woran der Haltepunkt hängt: AtFailure die gemeldete Zeile, Stale das Ergebnis ist veraltet, NoLine der
  /// Bericht nennt keine Zeile; in den beiden letzten Fällen steht er an der ersten Anweisung.</summary>
  TAtlasFailureBreakWhy = (AtFailure, Stale, NoLine);
{$SCOPEDENUMS OFF}

  TAtlasFailureBreak = record
    Why: TAtlasFailureBreakWhy;
    /// <summary>Zeile des Fehlschlags (0-basiert); -1 ohne (Stale, NoLine).</summary>
    Line: Integer;
    /// <summary>Nur der betroffene Test bzw. Fall, mit Haltepunkt (BreakForced); Method '' = kein Plan.</summary>
    Selection: TAtlasTestSelection;
  end;

  /// <summary>Units des Testprojekts für den Stapel einer Ausnahme; wird nur bei einer Ausnahme gerufen.</summary>
  TAtlasTestOwnUnits = reference to function: TArray<TAtlasTestUnitRef>;

  TAtlasTestFailureBreak = class
  public
    /// <summary>Plan für das Ergebnis ACase im Test der Testunit AUnit (Found, Lines und FileName); AOwn nennt die
    /// Units des Testprojekts (nil = keine), AStale: das Ergebnis ist veraltet. False, wenn ACase nicht rot ist oder
    /// der Test bzw. Fall nicht mehr in AUnit steht.</summary>
    class function Plan(const ACase: TTestCaseResult; const AUnit: TAtlasTestUnitInput;
      const AOwn: TAtlasTestOwnUnits; AStale: Boolean; out APlan: TAtlasFailureBreak): Boolean; static;
    /// <summary>Plan für das erste rote Ergebnis in AResults; veraltet, wenn AUnit.StaleKeys den Test nennen.
    /// False ohne rotes Ergebnis.</summary>
    class function ForResults(const AResults: TArray<TTestCaseResult>; const AUnit: TAtlasTestUnitInput;
      const AOwn: TAtlasTestOwnUnits; out APlan: TAtlasFailureBreak): Boolean; static;
    /// <summary>Plan je Marke AMarks der Testunit AUnit aus den Ergebnissen ACases (in der Reihenfolge der Marken);
    /// ohne rotes Ergebnis bleibt Selection.Method leer.</summary>
    class function ForMarks(const ACases: TArray<TTestCaseResult>; const AMarks: TArray<TAtlasTestLensMark>;
      const AUnit: TAtlasTestUnitInput; const AOwn: TAtlasTestOwnUnits): TArray<TAtlasFailureBreak>; static;
    /// <summary>Plan für den Knoten ANode (Test bzw. Fall) des Baums: sein erstes rotes Ergebnis in ACases. False
    /// für Testunit und Fixture und ohne rotes Ergebnis.</summary>
    class function ForNode(const AUnits: TArray<TAtlasTestUnitInput>; const ANode: TAtlasTestNode;
      const ACases: TArray<TTestCaseResult>; const AOwn: TAtlasTestOwnUnits;
      out APlan: TAtlasFailureBreak): Boolean; static;
    /// <summary>Beschriftung der Marke bzw. des Menüeintrags: mit der Zeile (1-basiert wie im Editor), solange sie
    /// gilt; veraltet oder ohne Zeile ohne Zahl.</summary>
    class function Caption(const APlan: TAtlasFailureBreak): string; static;
    /// <summary>Hinweis für den Benutzer, warum Atlas an der ersten Anweisung hält (Stale, NoLine; AName ist der Test);
    /// '' bei AtFailure.</summary>
    class function Notice(const APlan: TAtlasFailureBreak; const AName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.DUnitX,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Text.PathKeys,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.AssertLine,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

/// <summary>Kein Plan.</summary>
function NoPlan: TAtlasFailureBreak;
begin
  Result := Default(TAtlasFailureBreak);
  Result.Line := -1;
end;

/// <summary>Auswahl nur des Tests bzw. Falls von ACase in AUnit; False, wenn er dort nicht (mehr) steht.</summary>
function SelectCase(const ACase: TTestCaseResult; const AUnit: TDUnitXUnit;
  out ASelection: TAtlasTestSelection): Boolean;
begin
  Result := TAtlasTestDebug.SelectByName(AUnit, TDUnitXCommandLine.CaseName(ACase.UnitName, ACase.Fixture,
    ACase.Method, ACase.CaseName), ASelection) and (ASelection.Method <> '') and (Length(ASelection.Names) > 0);
end;

/// <summary>Zeile des Fehlschlags ACase und ihre Datei AFile: bei einer Ausnahme die oberste Stapelzeile in den
/// Units AOwn, sonst bzw. ohne Fund die Zeile in der Testunit AUnit (Atlas.IDE.Tests.Testing.Internals.AssertLine); -1
/// ohne.
/// </summary>
function FailureLine(const ACase: TTestCaseResult; const AUnit: TAtlasTestUnitInput; const AOwn: TAtlasTestOwnUnits;
  out AFile: string): Integer;
var
  mEntry: TAtlasTestStackLine;
begin
  AFile := AUnit.FileName;
  if (ACase.Outcome = TTestOutcome.Error) and Assigned(AOwn) then
  begin
    for mEntry in TAtlasTestExplorer.StackLines(ACase.StackTrace, AOwn()) do
    begin
      if (mEntry.FileName <> '') and (mEntry.Line >= 0) then
      begin
        AFile := mEntry.FileName;
        Exit(mEntry.Line);
      end;
    end;
  end;
  Result := TAtlasAssertLine.Find(ACase, AUnit.Found, AUnit.Lines, AUnit.FileName);
end;

{ TAtlasTestFailureBreak }

class function TAtlasTestFailureBreak.Plan(const ACase: TTestCaseResult; const AUnit: TAtlasTestUnitInput;
  const AOwn: TAtlasTestOwnUnits; AStale: Boolean; out APlan: TAtlasFailureBreak): Boolean;
var
  mFile: string;
begin
  APlan := NoPlan;
  Result := ACase.IsFailure and SelectCase(ACase, AUnit.Found, APlan.Selection);
  if not Result then
  begin
    APlan := NoPlan;
    Exit;
  end;
  APlan.Selection.BreakForced := True;
  APlan.Why := TAtlasFailureBreakWhy.Stale;
  if AStale then
  begin
    Exit;
  end;
  APlan.Line := FailureLine(ACase, AUnit, AOwn, mFile);
  if APlan.Line < 0 then
  begin
    APlan.Why := TAtlasFailureBreakWhy.NoLine;
    Exit;
  end;
  APlan.Why := TAtlasFailureBreakWhy.AtFailure;
  APlan.Selection.BreakLine := APlan.Line;
  // Dieselbe Datei wie die Testunit (der Pfad im Bericht kann anders geschrieben sein): kein BreakFile.
  if not TPathKeys.Same(mFile, AUnit.FileName) then
  begin
    APlan.Selection.BreakFile := mFile;
  end;
end;

class function TAtlasTestFailureBreak.ForResults(const AResults: TArray<TTestCaseResult>;
  const AUnit: TAtlasTestUnitInput; const AOwn: TAtlasTestOwnUnits; out APlan: TAtlasFailureBreak): Boolean;
var
  mCase: TTestCaseResult;
  mStale: TAtlasTestStaleFunc;
begin
  APlan := NoPlan;
  for mCase in AResults do
  begin
    if mCase.IsFailure then
    begin
      mStale := TAtlasTestRun.StaleOf(AUnit.StaleKeys, mCase.UnitName, mCase.Fixture);
      Exit(Plan(mCase, AUnit, AOwn, Assigned(mStale) and mStale(mCase.Method), APlan));
    end;
  end;
  Result := False;
end;

class function TAtlasTestFailureBreak.ForMarks(const ACases: TArray<TTestCaseResult>;
  const AMarks: TArray<TAtlasTestLensMark>; const AUnit: TAtlasTestUnitInput;
  const AOwn: TAtlasTestOwnUnits): TArray<TAtlasFailureBreak>;
var
  mIndex: Integer;
  mSelection: TAtlasTestSelection;
begin
  SetLength(Result, Length(AMarks));
  for mIndex := 0 to High(AMarks) do
  begin
    Result[mIndex] := NoPlan;
    mSelection := AMarks[mIndex].Selection;
    if mSelection.Method <> '' then
    begin
      ForResults(TAtlasTestRun.ResultsOf(ACases, mSelection.UnitName, mSelection.Fixture, mSelection.Method,
        mSelection.CaseName), AUnit, AOwn, Result[mIndex]);
    end;
  end;
end;

class function TAtlasTestFailureBreak.ForNode(const AUnits: TArray<TAtlasTestUnitInput>;
  const ANode: TAtlasTestNode; const ACases: TArray<TTestCaseResult>; const AOwn: TAtlasTestOwnUnits;
  out APlan: TAtlasFailureBreak): Boolean;
begin
  APlan := NoPlan;
  Result := (ANode.Kind in [TAtlasTestNodeKind.Test, TAtlasTestNodeKind.TestCase]) and (ANode.UnitIndex >= 0) and
    (ANode.UnitIndex <= High(AUnits)) and ForResults(TAtlasTestExplorer.ResultsOf(ANode, AUnits, ACases),
    AUnits[ANode.UnitIndex], AOwn, APlan);
end;

class function TAtlasTestFailureBreak.Caption(const APlan: TAtlasFailureBreak): string;
begin
  if APlan.Why = TAtlasFailureBreakWhy.AtFailure then
  begin
    Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailureDebug, [APlan.Line + 1]);
  end
  else
  begin
    Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.FailureDebugNoLine);
  end;
end;

class function TAtlasTestFailureBreak.Notice(const APlan: TAtlasFailureBreak; const AName: string): string;
begin
  Result := '';
  case APlan.Why of
    TAtlasFailureBreakWhy.AtFailure:
      Result := '';
    TAtlasFailureBreakWhy.Stale:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailureStale, [AName]);
    TAtlasFailureBreakWhy.NoLine:
      Result := TAtlasTestsStrings.Fmt(TAtlasTestsTextId.FailureNoLine, [AName]);
  end;
end;

end.
