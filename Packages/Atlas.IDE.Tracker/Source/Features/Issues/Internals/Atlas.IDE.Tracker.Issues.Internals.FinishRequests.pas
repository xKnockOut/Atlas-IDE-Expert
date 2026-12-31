/// <summary>Anfragen der Prüfung beim Beenden an den Server und ihre Antworten: betroffene Tests und
/// Befunde.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053), ohne VCL und Open Tools API: Parameter der Anfragen
/// atlas/affectedTests und textDocument/diagnostic, ihre Antworten und das Zählen der letzten Testergebnisse.
/// Gestellt werden die Anfragen in Atlas.IDE.Tracker.Issues.Internals.FinishRun (betroffene Tests) und
/// Atlas.IDE.Tracker.Issues.Internals.FinishFiles (Befunde), die Antwort zu den Tests liest
/// Atlas.IDE.Tracker.Issues.Internals.FinishTests; atlas/changedLines baut und liest TAtlasChangedLines
/// (Atlas.Plugin.Problems.NewCode).</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

interface

uses
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Parameter und Antworten der Anfragen.</summary>
  TAtlasFinishRequests = class
  public const
    /// <summary>Betroffene Tests der Änderungen eines Branches (#1353).</summary>
    cAffectedTests = 'atlas/affectedTests';
    /// <summary>Befunde einer Datei.</summary>
    cDiagnostics = 'textDocument/diagnostic';
  public
    /// <summary>Parameter von cAffectedTests: Arbeitskopie der Datei AFileName gegen den Abzweig von ABase ('' =
    /// Hauptzweig), mit nicht Übertragenem.</summary>
    class function AffectedParams(const AFileName, ABase: string): string; static;
    /// <summary>Parameter von cDiagnostics für AFileName.</summary>
    class function DiagnosticParams(const AFileName: string): string; static;
    /// <summary>Antwort auf cAffectedTests; False, wenn sie fehlt oder kein Objekt ist.</summary>
    class function ReadAffected(const AJson: string; out ATests: TAtlasAffectedTests): Boolean; static;
    /// <summary>Volle Namen der betroffenen Tests in ihrer Reihenfolge.</summary>
    class function NamesOf(const ATests: TAtlasAffectedTests): TArray<string>; static;
    /// <summary>Testunits der betroffenen Tests, jede einmal, in ihrer Reihenfolge.</summary>
    class function UnitsOf(const ATests: TAtlasAffectedTests): TArray<string>; static;
    /// <summary>Letzte Ergebnisse AStates gezählt; AFresh sagt je Ergebnis, ob sein Lauf den Code von jetzt kannte,
    /// AUnits sind die Testunits dazu.</summary>
    class function Count(const AStates: TArray<TAtlasNamedTestState>; const AFresh: TArray<Boolean>;
      const AUnits: TArray<string>): TAtlasFinishTests; static;
    /// <summary>Befunde der Antwort AJson auf cDiagnostics für AFileName, die eine geänderte Zeile in ALines
    /// berühren. False, wenn die Antwort fehlt oder unvollständig ist (Zwischenstand, Datei nicht lesbar): AFound sind
    /// dann die bisherigen.</summary>
    class function ReadFindings(const AJson, AFileName: string; const ALines: IAtlasNewCodeLines;
      out AFound: TArray<TAtlasFinishFinding>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Plugin.Lsp.Session.Json,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Problems.UnitSummary;

/// <summary>Parameter mit textDocument.uri für AFileName; gehört dem Aufrufer.</summary>
function DocumentParams(const AFileName: string): TJSONObject;
var
  mDocument: TJSONObject;
begin
  mDocument := TJSONObject.Create;
  mDocument.AddPair('uri', TLspSessionJson.PathToUri(AFileName));
  Result := TJSONObject.Create;
  Result.AddPair('textDocument', mDocument);
end;

/// <summary>Testunit von ATest: nach der Datei, sonst der Name ohne Fixture und Methode.</summary>
function UnitOf(const ATest: TAtlasAffectedTest): string;
var
  mParts: TArray<string>;
begin
  if ATest.FileName <> '' then
  begin
    Result := ChangeFileExt(Copy(ATest.FileName, LastDelimiter('\/', ATest.FileName) + 1, MaxInt), '');
    Exit;
  end;
  mParts := ATest.Name.Split(['.']);
  Result := string.Join('.', Copy(mParts, 0, Length(mParts) - 2));
end;

{ TAtlasFinishRequests }

class function TAtlasFinishRequests.AffectedParams(const AFileName, ABase: string): string;
var
  mParams: TJSONObject;
begin
  mParams := DocumentParams(AFileName);
  mParams.AddPair('base', ABase);
  mParams.AddPair('includeUncommitted', TJSONBool.Create(True));
  Result := TJsonBuild.TextAndFree(mParams);
end;

class function TAtlasFinishRequests.DiagnosticParams(const AFileName: string): string;
begin
  Result := TJsonBuild.TextAndFree(DocumentParams(AFileName));
end;

class function TAtlasFinishRequests.ReadAffected(const AJson: string; out ATests: TAtlasAffectedTests): Boolean;
var
  mRoot: TJSONObject;
begin
  ATests := Default(TAtlasAffectedTests);
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  try
    ATests := TLspSessionJson.AffectedTestsFromJson(mRoot);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasFinishRequests.NamesOf(const ATests: TAtlasAffectedTests): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATests.Tests));
  for mIndex := 0 to High(ATests.Tests) do
  begin
    Result[mIndex] := ATests.Tests[mIndex].Name;
  end;
end;

class function TAtlasFinishRequests.UnitsOf(const ATests: TAtlasAffectedTests): TArray<string>;
var
  mTest: TAtlasAffectedTest;
  mSeen: TDictionary<string, Boolean>;
  mUnits: TList<string>;
  mUnit: string;
begin
  mUnits := TList<string>.Create;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mTest in ATests.Tests do
    begin
      mUnit := UnitOf(mTest);
      if mSeen.TryAdd(AnsiLowerCase(mUnit), True) then
      begin
        mUnits.Add(mUnit);
      end;
    end;
    Result := mUnits.ToArray;
  finally
    mSeen.Free;
    mUnits.Free;
  end;
end;

class function TAtlasFinishRequests.Count(const AStates: TArray<TAtlasNamedTestState>;
  const AFresh: TArray<Boolean>; const AUnits: TArray<string>): TAtlasFinishTests;
var
  mIndex: Integer;
begin
  Result := TAtlasFinishTests.Create(0, 0, 0, AUnits);
  for mIndex := 0 to High(AStates) do
  begin
    case AStates[mIndex] of
      TAtlasNamedTestState.Passed:
        if AFresh[mIndex] then
        begin
          Inc(Result.Passed);
        end
        else
        begin
          Inc(Result.Outdated);
        end;
      TAtlasNamedTestState.Failed:
        Inc(Result.Failed);
      TAtlasNamedTestState.NotRun:
        Inc(Result.NotRun);
    end;
  end;
end;

class function TAtlasFinishRequests.ReadFindings(const AJson, AFileName: string; const ALines: IAtlasNewCodeLines;
  out AFound: TArray<TAtlasFinishFinding>): Boolean;
var
  mRoot: TJSONObject;
  mReport: TLspDiagnosticReport;
  mProblem: TAtlasProblem;
  mFound: TList<TAtlasFinishFinding>;
begin
  AFound := nil;
  mRoot := TJsonRead.ParseObject(AJson);
  Result := mRoot <> nil;
  if not Result then
  begin
    Exit;
  end;
  mFound := TList<TAtlasFinishFinding>.Create;
  try
    mReport := TLspSessionJson.DiagnosticReport(mRoot, AFileName);
    // Einen Zwischenstand und eine nicht lesbare Datei verrät nur die Ergebnis-Id.
    Result := TAtlasUnitSummaryPlan.Complete(mReport.ResultId);
    for mProblem in mReport.Problems do
    begin
      if TAtlasFindings.IsFinding(mProblem) and ALines.Touches(AFileName, mProblem.StartLine, mProblem.EndLine) then
      begin
        mFound.Add(TAtlasFinishFinding.Create(mProblem.Code, mProblem.Message, AFileName, mProblem.StartLine + 1));
      end;
    end;
    AFound := mFound.ToArray;
  finally
    mFound.Free;
    mRoot.Free;
  end;
end;

end.
