/// <summary>TestCase-Tabelle in der IDE: öffnen, Zeilen prüfen lassen, Fälle ausführen und übernehmen.</summary>
/// <remarks>
/// TestCase-Tabelle in der IDE (#1879, tests.testCaseTable):
/// - Öffnen: Befehl „TestCase-Tabelle bearbeiten …“ (Cursor an Attributen oder Deklaration einer Testmethode mit
///   [TestCase]) bzw. Klick auf „Tabelle“ an der Marke der Testlinse. Atlas fragt den Server
///   (atlas.server.testCases [uri, zeile], nebenläufig, startet ihn bei Bedarf) und zeigt die Antwort im Fenster der
///   Tabelle (TAtlasTestsHost.Dialogs.CaseTable).
/// - Prüfen beim Tippen und Übernehmen: dieselbe Anfrage mit den Zeilen des Fensters; der Server antwortet mit
///   Fehlern je Zelle und einem WorkspaceEdit, das TAtlasIdeWorkspaceEdit in den Puffer schreibt (ein
///   Rückgängig-Schritt). Danach schließt das Fenster.
/// - Letzter Lauf und Ausführen: Fälle über Atlas.Text.DUnitX im Puffer (gleiche Reihenfolge wie die Zeilen des
///   Servers), Stand über TAtlasIdeTests.Report.TallyOf, Lauf über TAtlasIdeTestDebugger (Run bzw. nach dem Schließen
///   Debug), wie die Marke „Fall ausführen“ der Testlinse.
/// Antworten des Servers erreichen das Fenster nur, solange es offen ist; das Modul hält es in FDialog.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.CaseTableCommand;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Internals.Runner,
  Atlas.IDE.Tests.Testing.Internals.Debugger,
  Atlas.IDE.Tests.Testing.Contract.CaseTable;

type
  TAtlasIdeTestCaseTable = class
  public const
    cTimeoutMs = 15000;
  private
    FScope: IAtlasModuleScope;
    FTests: TAtlasIdeTests;
    FDebugger: TAtlasIdeTestDebugger;
    FDialog: IAtlasTestCaseTableView;
    FFileName: string;
    FLine: Integer;
    FUri: string;
    /// <summary>Fälle im Puffer beim Öffnen, für Letzter Lauf und Ausführen.</summary>
    FFound: TDUnitXUnit;
    FFixtureIndex: Integer;
    FTestIndex: Integer;
    /// <summary>Serverbefehl atlas.server.testCases mit AArgumentsJson nebenläufig ausführen; False ohne laufenden
    /// Server.</summary>
    function Ask(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;
    /// <summary>Tabelle ATable im Fenster zeigen; nur ein Fenster zugleich.</summary>
    procedure Show(const ATable: TAtlasTestCaseTable);
    /// <summary>Zeilen ARows beim Server prüfen lassen und die Fehler je Zelle an das Fenster geben.</summary>
    procedure Check(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer);
    /// <summary>Zeilen ARows über den Server in die Testunit übernehmen.</summary>
    procedure Apply(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer);
    /// <summary>Antwort AJson der Übernahme anwenden und dem Fenster melden; veraltete Antworten verfallen.</summary>
    procedure Applied(const AJson: string; AGeneration: Integer);
    /// <summary>Ergebnis des letzten Laufs für den Fall AFrom; '' ohne.</summary>
    function LastRun(AFrom: Integer): string;
    /// <summary>Fall AFrom ausführen, mit ADebug im Debugger; hat sich die Testunit geändert, nur eine
    /// Meldung.</summary>
    procedure RunCase(AFrom: Integer; ADebug: Boolean);
    /// <summary>Haken für das Fenster: prüfen, übernehmen, letzter Lauf und ausführen.</summary>
    function Hooks: TAtlasTestCaseTableHooks;
  public
    /// <summary>AScope, ATests und ADebugger gehören dem Modul und leben länger.</summary>
    constructor Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests; ADebugger: TAtlasIdeTestDebugger);
    /// <summary>Einstellungen tests.testCaseTable und tests.run.</summary>
    class function Wanted: Boolean; static;
    /// <summary>Tabelle der Testmethode an ALine (0-basiert) der Datei AFileName.</summary>
    procedure OpenAt(const AFileName: string; ALine: Integer);
    /// <summary>Tabelle der Testmethode am Cursor des oberen Editors.</summary>
    procedure OpenAtCursor;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Lines,
  Atlas.Text.TestResults,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Tests.Testing.Internals.Run,
  Atlas.IDE.Tests.Testing.Internals.Debug,
  Atlas.IDE.Tests.Testing.Internals.Host,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts,
  Atlas.IDE.Tests.Testing.Internals.CaseTable;

{ TAtlasIdeTestCaseTable }

constructor TAtlasIdeTestCaseTable.Create(const AScope: IAtlasModuleScope; ATests: TAtlasIdeTests;
  ADebugger: TAtlasIdeTestDebugger);
begin
  inherited Create;
  FScope := AScope;
  FTests := ATests;
  FDebugger := ADebugger;
end;

function TAtlasIdeTestCaseTable.Ask(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;
begin
  Result := (TAtlasTestsHost.ActiveSession <> nil) and TAtlasTestsHost.RunServerCommandAsync(FScope,
    TAtlasFeature.Build, TAtlasTestCaseTables.cCommand, AArgumentsJson, cTimeoutMs, ADone);
end;

procedure TAtlasIdeTestCaseTable.Show(const ATable: TAtlasTestCaseTable);
var
  mDebugRow: Integer;
begin
  if FDialog <> nil then
  begin
    Exit;
  end;
  FFound := TDUnitXSource.Scan(TTextLines.SplitLines(TAtlasTestsHost.CurrentText(FFileName)));
  if not FFound.Find(ATable.Fixture, ATable.Method, FFixtureIndex, FTestIndex) then
  begin
    FTestIndex := -1;
  end;
  FDialog := TAtlasTestsHost.Dialogs.CaseTable(ATable, Hooks);
  if FDialog = nil then
  begin
    Exit;
  end;
  try
    FDialog.ShowModal(mDebugRow);
  finally
    FDialog := nil;
  end;
  if mDebugRow >= 0 then
  begin
    RunCase(mDebugRow, True);
  end;
end;

procedure TAtlasIdeTestCaseTable.Check(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer);
var
  mSelf: TAtlasIdeTestCaseTable;
  mGeneration: Integer;
begin
  mSelf := Self;
  mGeneration := AGeneration;
  Ask(TAtlasTestCaseTables.ProposalJson(FUri, FLine, ARows),
    procedure(AAnswer: string)
    var
      mProposal: TAtlasTestCaseProposal;
    begin
      if (mSelf.FDialog <> nil) and TAtlasTestCaseTables.ParseProposal(AAnswer, mProposal) then
      begin
        mSelf.FDialog.ShowProblems(mGeneration, mProposal);
      end;
    end);
end;

procedure TAtlasIdeTestCaseTable.Apply(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer);
var
  mSelf: TAtlasIdeTestCaseTable;
  mGeneration: Integer;
begin
  mSelf := Self;
  mGeneration := AGeneration;
  if not Ask(TAtlasTestCaseTables.ProposalJson(FUri, FLine, ARows),
    procedure(AAnswer: string)
    begin
      mSelf.Applied(AAnswer, mGeneration);
    end) and (FDialog <> nil) then
  begin
    FDialog.ShowRefused(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableNoServer));
  end;
end;

procedure TAtlasIdeTestCaseTable.Applied(const AJson: string; AGeneration: Integer);
var
  mProposal: TAtlasTestCaseProposal;
  mEdit: TLspWorkspaceEdit;
  mValue: TJSONValue;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  if FDialog = nil then
  begin
    Exit;
  end;
  if not TAtlasTestCaseTables.ParseProposal(AJson, mProposal) then
  begin
    FDialog.ShowRefused(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableNoServer));
    Exit;
  end;
  FDialog.ShowProblems(AGeneration, mProposal);
  if mProposal.EditJson = '' then
  begin
    FDialog.ShowRefused(mProposal.Reason);
    Exit;
  end;
  mValue := TJSONObject.ParseJSONValue(mProposal.EditJson);
  try
    mEdit := TLspWorkspaceEditReader.FromJson(mValue);
  finally
    mValue.Free;
  end;
  mOutcome := TAtlasTestsHost.ApplyEdit(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
    TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableEditAction));
  if mOutcome.Error <> '' then
  begin
    FDialog.ShowRefused(mOutcome.Error);
    Exit;
  end;
  FTests.Say(TAtlasTestsStrings.Fmt(TAtlasTestsTextId.TestsCaseTableWritten, [Length(mProposal.Problems)]));
  FDialog.Applied;
end;

function TAtlasIdeTestCaseTable.LastRun(AFrom: Integer): string;
var
  mTally: TAtlasTestTally;
begin
  Result := '';
  if (FTestIndex < 0) or (AFrom < 0) or (AFrom > High(FFound.Fixtures[FFixtureIndex].Tests[FTestIndex].Cases)) then
  begin
    Exit;
  end;
  mTally := FTests.Report.TallyOf(FFound.UnitName, FFound.Fixtures[FFixtureIndex].Name,
    TAtlasTestRun.Expected(FFound, FFixtureIndex, FTestIndex, AFrom), nil);
  case mTally.Status of
    TAtlasTestStatus.Passed:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTablePassed);
    TAtlasTestStatus.Failed:
      Result := TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableFailed);
    TAtlasTestStatus.Unknown, TAtlasTestStatus.Partial:
      Result := '';
  end;
  if (Result <> '') and (mTally.DurationMs > 0) then
  begin
    Result := Result + ' · ' + TTestResults.DurationText(mTally.DurationMs, FormatSettings.DecimalSeparator);
  end;
end;

procedure TAtlasIdeTestCaseTable.RunCase(AFrom: Integer; ADebug: Boolean);
var
  mSelection: TAtlasTestSelection;
begin
  if (FTestIndex < 0) or (AFrom < 0) or (AFrom > High(FFound.Fixtures[FFixtureIndex].Tests[FTestIndex].Cases)) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableChanged));
    Exit;
  end;
  mSelection := TAtlasTestDebug.Selection(FFound, FFixtureIndex, FTestIndex, AFrom);
  if ADebug then
  begin
    FDebugger.Debug(FFileName, mSelection);
  end
  else
  begin
    FDebugger.Run(FFileName, mSelection);
  end;
end;

function TAtlasIdeTestCaseTable.Hooks: TAtlasTestCaseTableHooks;
var
  mSelf: TAtlasIdeTestCaseTable;
begin
  mSelf := Self;
  Result := Default(TAtlasTestCaseTableHooks);
  Result.Check :=
    procedure(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer)
    begin
      mSelf.Check(ARows, AGeneration);
    end;
  Result.Apply :=
    procedure(const ARows: TArray<TAtlasTestCaseRow>; AGeneration: Integer)
    begin
      mSelf.Apply(ARows, AGeneration);
    end;
  Result.Run :=
    procedure(AFrom: Integer)
    begin
      mSelf.RunCase(AFrom, False);
    end;
  Result.LastRun :=
    function(AFrom: Integer): string
    begin
      Result := mSelf.LastRun(AFrom);
    end;
  Result.Version :=
    function: Integer
    begin
      Result := mSelf.FTests.Version;
    end;
end;

class function TAtlasIdeTestCaseTable.Wanted: Boolean;
begin
  Result := TAtlasSettings.Current.TestRun and TAtlasTestingSettings.Current.TestsCaseTable;
end;

procedure TAtlasIdeTestCaseTable.OpenAt(const AFileName: string; ALine: Integer);
var
  mSelf: TAtlasIdeTestCaseTable;
begin
  if not Wanted or (FDialog <> nil) then
  begin
    Exit;
  end;
  FFileName := AFileName;
  FLine := ALine;
  FUri := TLspUris.FromPath(AFileName);
  mSelf := Self;
  if not Ask(TAtlasTestCaseTables.RequestJson(FUri, ALine),
    procedure(AAnswer: string)
    var
      mTable: TAtlasTestCaseTable;
    begin
      if not TAtlasTestCaseTables.Parse(AAnswer, mTable) then
      begin
        mSelf.FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableNone));
        Exit;
      end;
      mSelf.Show(mTable);
    end) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableNoServer));
  end;
end;

procedure TAtlasIdeTestCaseTable.OpenAtCursor;
var
  mFileName: string;
  mLine: Integer;
begin
  if not TAtlasTestsHost.Ide.TopEditor(mFileName, mLine) then
  begin
    FTests.Say(TAtlasTestsStrings.Text(TAtlasTestsTextId.TestsCaseTableNone));
    Exit;
  end;
  OpenAt(mFileName, mLine);
end;

end.
