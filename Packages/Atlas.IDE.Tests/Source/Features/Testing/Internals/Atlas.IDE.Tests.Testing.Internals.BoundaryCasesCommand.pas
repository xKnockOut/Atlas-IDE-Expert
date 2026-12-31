/// <summary>Grenzfälle als Testfälle in der IDE: Befehl, Anfrage an den Server, Fenster und Übernahme.</summary>
/// <remarks>
/// Grenzfälle als Testfälle in der IDE (#2173, tests.boundaryCases):
/// - Befehl „Grenzfälle vorschlagen …“ (Kontextmenü des Editors außerhalb von Testunits, Befehlspalette): Atlas
///   fragt den Server nach den Grenzfällen der Routine am Cursor (atlas.server.boundaryCases [uri, zeile,
///   höchstens], nebenläufig) und zeigt sie im Fenster Atlas.IDE.Tests.Testing.Hosting.BoundaryCasesDialog.
/// - Übernehmen: atlas.server.boundaryTests schreibt die gewählten Fälle als [TestCase] an die Testmethode
///   Test&lt;Routine&gt;Cases der Testunit (vorhanden: neue Zeilen, sonst neue Methode); TAtlasIdeWorkspaceEdit legt
///   das Edit in den Puffer (ein Rückgängig-Schritt).
/// - Heutiges Ergebnis übernehmen: wie Übernehmen, offene Erwartungen bekommen einen Platzhalter und die Zeile
///   „// heutiges Verhalten, nicht geprüft“ darüber. Dann baut Atlas das Testprojekt, führt die Fälle aus und
///   trägt im nächsten gemeldeten Lauf (Haken Remember vor den übrigen Haken von OnReported) die erhaltenen Werte
///   über die TestCase-Tabelle (atlas.server.testCases, #1879) ein, wieder ein Rückgängig-Schritt.
/// - Testvorschlag zu einer überlebenden Mutante (#2406): OpenForMutant fragt atlas.server.mutantCases statt der
///   Grenzfälle, zeigt dasselbe Fenster (mit der Stelle als Titel und dem Hinweis) und übernimmt wie oben; sobald der
///   Test mit seiner Erwartung im Puffer steht, ruft es den Haken ARecheck mit der Datei der Testunit.
/// Antworten des Servers erreichen das Objekt nur, solange das Modul es hält (Scope von
/// RunServerCommandAsync).</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BoundaryCasesCommand;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Internals.BoundaryCases,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Contract.BoundaryCases,
  Atlas.IDE.Tests.Testing.Contract.CaseTable;

type
  TAtlasIdeBoundaryCases = class
  public const
    cTimeoutMs = 15000;
  private type
    /// <summary>Wartet auf den Lauf für „Heutiges Ergebnis übernehmen“.</summary>
    TToday = record
      Active: Boolean;
      TestFile: string;
      Method: string;
      Open: TArray<Boolean>;
    end;
  private
    FScope: IAtlasModuleScope;
    FTests: TAtlasIdeTests;
    FNext: TAtlasTestsReportedProc;
    FShowing: Boolean;
    FUri: string;
    FLine: Integer;
    FToday: TToday;
    /// <summary>Haken nach dem Anlegen eines Tests zur Mutante (#2406); nil sonst.</summary>
    FRecheck: TProc<string>;
    /// <summary>Serverbefehl ACommand mit AArgumentsJson nebenläufig ausführen; False ohne laufenden Server.</summary>
    function Ask(const ACommand, AArgumentsJson: string; const ADone: TProc<string>): Boolean;
    /// <summary>Ist „Heutiges Ergebnis übernehmen“ gesperrt (kein Testprojekt in der Gruppe)?</summary>
    class function TodayLocked: Boolean; static;
    /// <summary>Vorschlag ASuggestion im Fenster zeigen und die Wahl übernehmen; nur ein Fenster zugleich.</summary>
    procedure Show(const ASuggestion: TAtlasBoundarySuggestion);
    /// <summary>Gewählte Fälle ACases übernehmen; AToday: danach ausführen und das heutige Ergebnis
    /// eintragen.</summary>
    procedure Apply(const ACases: TArray<TAtlasBoundaryCase>; AToday: Boolean);
    /// <summary>Antwort AJson der Übernahme in die Testunit schreiben und bei AToday die Fälle ausführen.</summary>
    procedure Applied(const AJson: string; const ACases: TArray<TAtlasBoundaryCase>; AToday: Boolean);
    /// <summary>Edit AEditJson des Servers in die Dateien schreiben; False, wenn es nicht gelang.</summary>
    function WriteEdit(const AEditJson: string): Boolean;
    /// <summary>Lauf der neuen Fälle in der Testunit von AApplied für das heutige Ergebnis starten.</summary>
    procedure StartToday(const AApplied: TAtlasBoundaryApplied; const AOpen: TArray<Boolean>);
    /// <summary>Nach dem Lauf ARun die Tabelle der Testmethode holen, um die Ergebnisse einzutragen.</summary>
    procedure FillToday(const AToday: TToday; const ARun: TTestRunResult);
    /// <summary>Ergebnisse von ARun als erwartete Werte in die Tabelle ATable eintragen und übernehmen.</summary>
    procedure TodayTable(const AToday: TToday; const ARun: TTestRunResult; const ATable: TAtlasTestCaseTable);
    /// <summary>Testunit ATestUri nach der Übernahme neu prüfen lassen.</summary>
    procedure Recheck(const ATestUri: string);
  public
    /// <summary>AScope und ATests gehören dem Modul und leben länger; ANext ist der bisherige Haken OnReported.
    /// </summary>
    constructor Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; const ANext: TAtlasTestsReportedProc);
    /// <summary>Einstellungen tests.boundaryCases und tests.run.</summary>
    class function Wanted: Boolean; static;
    /// <summary>Grenzfälle der Routine am Cursor des oberen Editors.</summary>
    procedure OpenAtCursor;
    /// <summary>Grenzfälle der Routine an ALine (0-basiert) der Datei AFileName.</summary>
    procedure OpenAt(const AFileName: string; ALine: Integer);
    /// <summary>Testvorschlag zu einer überlebenden Mutante an ALine (0-basiert) der Datei AFileName (#2406);
    /// AArgumentsJson sind die Argumente von atlas.server.mutantCases. ARecheck bekommt die Datei der Testunit,
    /// sobald der Test dort steht.</summary>
    procedure OpenForMutant(const AFileName: string; ALine: Integer; const AArgumentsJson: string;
      const ARecheck: TProc<string>);
    /// <summary>Haken OnReported: heutiges Ergebnis eintragen, dann an ANext weiter.</summary>
    procedure Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
  end;

implementation

uses
  System.UITypes,
  System.JSON,
  Atlas.Text.Lines,
  Atlas.Text.DUnitX,
  Atlas.Text.DUnitX.CommandLine,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Tests.Testing.Internals.Projects,
  Atlas.IDE.Tests.Testing.Contract.Dialogs,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggest,
  Atlas.IDE.Tests.Testing.Internals.MutantSuggestTexts,
  Atlas.IDE.Tests.Testing.Internals.CaseTable;

{ TAtlasIdeBoundaryCases }

constructor TAtlasIdeBoundaryCases.Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests;
  const ANext: TAtlasTestsReportedProc);
begin
  inherited Create;
  FScope := AScope;
  FTests := ATests;
  FNext := ANext;
end;

function TAtlasIdeBoundaryCases.Ask(const ACommand, AArgumentsJson: string; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasTestsHost.ActiveSession <> nil) and TAtlasTestsHost.RunServerCommandAsync(FScope,
    TAtlasFeature.Build, ACommand, AArgumentsJson, cTimeoutMs, ADone);
end;

class function TAtlasIdeBoundaryCases.TodayLocked: Boolean;
begin
  Result := TAtlasIdeTestProjects.TestProjects('') = nil;
end;

procedure TAtlasIdeBoundaryCases.Show(const ASuggestion: TAtlasBoundarySuggestion);
var
  mAnswer: TAtlasBoundaryAnswer;
  mCases: TArray<TAtlasBoundaryCase>;
begin
  if FShowing then
  begin
    Exit;
  end;
  FShowing := True;
  try
    mAnswer := TAtlasTestsHost.Dialogs.BoundaryCases(ASuggestion, TodayLocked, mCases);
  finally
    FShowing := False;
  end;
  if mAnswer <> TAtlasBoundaryAnswer.Cancel then
  begin
    Apply(mCases, mAnswer = TAtlasBoundaryAnswer.ApplyToday);
  end;
end;

procedure TAtlasIdeBoundaryCases.Apply(const ACases: TArray<TAtlasBoundaryCase>; AToday: Boolean);
var
  mSelf: TAtlasIdeBoundaryCases;
  mCases: TArray<TAtlasBoundaryCase>;
  mToday: Boolean;
  mOptions: TAtlasBoundaryApply;
begin
  if AToday and FTests.Busy then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBusy));
    Exit;
  end;
  mSelf := Self;
  mCases := ACases;
  mToday := AToday;
  mOptions := Default(TAtlasBoundaryApply);
  mOptions.Placeholders := AToday;
  if AToday then
  begin
    mOptions.Comment := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryTodayComment);
  end;
  if not Ask(TAtlasBoundaryCases.cApplyCommand, TAtlasBoundaryCases.ApplyJson(FUri, FLine, ACases, mOptions),
    procedure(AAnswer: string)
    begin
      mSelf.Applied(AAnswer, mCases, mToday);
    end) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryNoServer));
  end;
end;

procedure TAtlasIdeBoundaryCases.Applied(const AJson: string; const ACases: TArray<TAtlasBoundaryCase>;
  AToday: Boolean);
var
  mApplied: TAtlasBoundaryApplied;
begin
  if not TAtlasBoundaryCases.ParseApplied(AJson, mApplied) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryNoServer));
    Exit;
  end;
  if mApplied.EditJson = '' then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryRefused, [mApplied.Reason]));
    Exit;
  end;
  if not WriteEdit(mApplied.EditJson) then
  begin
    Exit;
  end;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryWritten,
    [Length(ACases), ExtractFileName(TLspUris.ToPath(mApplied.Uri))]));
  if AToday then
  begin
    StartToday(mApplied, TAtlasBoundaryCases.OpenCases(ACases));
  end
  else
  begin
    Recheck(mApplied.Uri);
  end;
end;

procedure TAtlasIdeBoundaryCases.Recheck(const ATestUri: string);
var
  mRecheck: TProc<string>;
begin
  mRecheck := FRecheck;
  FRecheck := nil;
  if Assigned(mRecheck) then
  begin
    mRecheck(TLspUris.ToPath(ATestUri));
  end;
end;

function TAtlasIdeBoundaryCases.WriteEdit(const AEditJson: string): Boolean;
var
  mEdit: TLspWorkspaceEdit;
  mValue: TJSONValue;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mValue := TJSONObject.ParseJSONValue(AEditJson);
  try
    mEdit := TLspWorkspaceEditReader.FromJson(mValue);
  finally
    mValue.Free;
  end;
  mOutcome := TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryEditAction));
  Result := mOutcome.Error = '';
  if not Result then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryRefused, [mOutcome.Error]));
  end;
end;

procedure TAtlasIdeBoundaryCases.TodayTable(const AToday: TToday; const ARun: TTestRunResult;
  const ATable: TAtlasTestCaseTable);
var
  mSelf: TAtlasIdeBoundaryCases;
  mRows: TArray<TAtlasTestCaseRow>;
  mFilled, mCount: Integer;
  mUri: string;
begin
  mRows := TAtlasBoundaryCases.TodayRows(ATable, AToday.Open, ARun, mFilled);
  if mFilled = 0 then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryTodayMissing, [AToday.Method]));
    Exit;
  end;
  mSelf := Self;
  mCount := Length(AToday.Open);
  mUri := ATable.Uri;
  Ask(TAtlasTestCaseTables.cCommand, TAtlasTestCaseTables.ProposalJson(ATable.Uri, ATable.MethodLine, mRows),
    procedure(AAnswer: string)
    var
      mProposal: TAtlasTestCaseProposal;
    begin
      if not TAtlasTestCaseTables.ParseProposal(AAnswer, mProposal) or (mProposal.EditJson = '') then
      begin
        mSelf.FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryRefused, [mProposal.Reason]));
      end
      else if mSelf.WriteEdit(mProposal.EditJson) then
      begin
        mSelf.FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryTodayDone, [mFilled, mCount]));
        mSelf.Recheck(mUri);
      end;
    end);
end;

class function TAtlasIdeBoundaryCases.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasTestingSettings.Current.TestsBoundaryCases;
end;

procedure TAtlasIdeBoundaryCases.OpenAtCursor;
var
  mFileName: string;
  mLine: Integer;
begin
  if not TAtlasTestsHost.Ide.TopEditor(mFileName, mLine) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryNone));
    Exit;
  end;
  OpenAt(mFileName, mLine);
end;

/// <summary>Fixture und Test der Methode AMethod in der Testunit AFileName (Text im Editor).</summary>
function FindMethod(const AFileName, AMethod: string; out AUnit: TDUnitXUnit;
  out AFixtureIndex, ATestIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  AUnit := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(AFileName)));
  for mIndex := 0 to High(AUnit.Fixtures) do
  begin
    if AUnit.Find(AUnit.Fixtures[mIndex].Name, AMethod, AFixtureIndex, ATestIndex) then
    begin
      Exit(True);
    end;
  end;
  AFixtureIndex := -1;
  ATestIndex := -1;
  Result := False;
end;

procedure TAtlasIdeBoundaryCases.StartToday(const AApplied: TAtlasBoundaryApplied; const AOpen: TArray<Boolean>);
var
  mUnit: TDUnitXUnit;
  mFixture, mTest: Integer;
begin
  FToday := Default(TToday);
  FToday.TestFile := TLspUris.ToPath(AApplied.Uri);
  FToday.Method := AApplied.Method;
  FToday.Open := AOpen;
  if not FindMethod(FToday.TestFile, FToday.Method, mUnit, mFixture, mTest) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryTodayMissing, [FToday.Method]));
    Exit;
  end;
  FToday.Active := True;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryTodayRunning,
    [ExtractFileName(FToday.TestFile)]));
  FTests.RunTests(FToday.TestFile, TDUnitXCommandLine.RunNames(mUnit, mFixture, mTest, -1), True);
end;

procedure TAtlasIdeBoundaryCases.FillToday(const AToday: TToday; const ARun: TTestRunResult);
var
  mSelf: TAtlasIdeBoundaryCases;
  mToday: TToday;
  mRun: TTestRunResult;
  mUnit: TDUnitXUnit;
  mFixture, mTest: Integer;
begin
  if not FindMethod(AToday.TestFile, AToday.Method, mUnit, mFixture, mTest) then
  begin
    FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsBoundaryTodayMissing, [AToday.Method]));
    Exit;
  end;
  mSelf := Self;
  mToday := AToday;
  mRun := ARun;
  Ask(TAtlasTestCaseTables.cCommand, TAtlasTestCaseTables.RequestJson(TLspUris.FromPath(AToday.TestFile),
    mUnit.Fixtures[mFixture].Tests[mTest].Line),
    procedure(AAnswer: string)
    var
      mTable: TAtlasTestCaseTable;
    begin
      if TAtlasTestCaseTables.Parse(AAnswer, mTable) then
      begin
        mSelf.TodayTable(mToday, mRun, mTable);
      end;
    end);
end;

procedure TAtlasIdeBoundaryCases.OpenAt(const AFileName: string; ALine: Integer);
var
  mSelf: TAtlasIdeBoundaryCases;
begin
  if not Wanted or FShowing then
  begin
    Exit;
  end;
  FRecheck := nil;
  FUri := TLspUris.FromPath(AFileName);
  FLine := ALine;
  mSelf := Self;
  if not Ask(TAtlasBoundaryCases.cCommand,
    TAtlasBoundaryCases.RequestJson(FUri, ALine, TAtlasTestingSettings.Current.TestsBoundaryMax),
    procedure(AAnswer: string)
    var
      mSuggestion: TAtlasBoundarySuggestion;
    begin
      if not TAtlasBoundaryCases.Parse(AAnswer, mSuggestion) or (mSuggestion.Cases = nil) then
      begin
        mSelf.FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryNone));
        Exit;
      end;
      mSelf.Show(mSuggestion);
    end) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsBoundaryNoServer));
  end;
end;

procedure TAtlasIdeBoundaryCases.OpenForMutant(const AFileName: string; ALine: Integer;
  const AArgumentsJson: string; const ARecheck: TProc<string>);
var
  mSelf: TAtlasIdeBoundaryCases;
begin
  if FShowing then
  begin
    Exit;
  end;
  FRecheck := ARecheck;
  FUri := TLspUris.FromPath(AFileName);
  FLine := ALine;
  mSelf := Self;
  if not Ask(TAtlasMutantSuggest.cCommand, AArgumentsJson,
    procedure(AAnswer: string)
    var
      mSuggestion: TAtlasBoundarySuggestion;
    begin
      if not TAtlasMutantSuggest.Parse(AAnswer, mSuggestion) then
      begin
        mSelf.FRecheck := nil;
        mSelf.FTests.Say(TAtlasMutantSuggestStrings.Fmt(TAtlasMutantSuggestTextId.Gone, [ALine + 1]));
        Exit;
      end;
      mSelf.Show(mSuggestion);
    end) then
  begin
    FRecheck := nil;
    FTests.Say(TAtlasMutantSuggestStrings.Text(TAtlasMutantSuggestTextId.NoServer));
  end;
end;

procedure TAtlasIdeBoundaryCases.Remember(const ATarget: TAtlasTestTarget; const ARun: TTestRunResult);
var
  mToday: TToday;
begin
  if FToday.Active then
  begin
    // Der nächste gemeldete Lauf ist der eigene (der Läufer startet keinen zweiten, solange einer läuft).
    mToday := FToday;
    FToday := Default(TToday);
    FillToday(mToday, ARun);
  end;
  if Assigned(FNext) then
  begin
    FNext(ATarget, ARun);
  end;
end;

end.
