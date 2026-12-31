/// <summary>Zahlen einer eigenen Kachel der Art Numbers: Fehler, Warnungen, Tests und offene TODOs.</summary>
/// <remarks>
/// Zahlen des aktiven Projekts für eigene Kacheln (#3807), ohne VCL und Open Tools API.
/// - Fehler und Warnungen: gezählt im Projektordner aus den Befunden, die das Plugin vom Server und vom Compiler hat,
///   nach derselben Regel wie das Fenster „Atlas-Prüfung“ (TAtlasFindings.IsFinding, KindOf). Ohne geprüfte Datei
///   im Ordner sind sie unbekannt.
/// - Tests: letzter Lauf aus den Projekt-Zusammenfassungen (#592), zuerst der des aktiven Projekts, dann der seines
///   Testprojekts, dann der der Projektgruppe.
/// - TODOs: Übersicht (#68) des aktiven Projekts, sonst die der Projektgruppe.</remarks>
unit Atlas.IDE.Welcome.Page.Providers.OwnTileNumbers;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract.OwnTileQueries;

type
  /// <summary>Zählt die Zahlen einer Kachel zusammen.</summary>
  TAtlasOwnTileCounts = class(TInterfacedObject, IAtlasOwnTileCounts)
  private
    FStore: TAtlasProblemStore;
  public
    /// <summary>Zählt die Befunde aus AStore (gehört dem Aufrufer, darf nil sein).</summary>
    constructor Create(AStore: TAtlasProblemStore);
    /// <inheritdoc/>
    procedure CountFindings(const AFolder: string; var ANumbers: TAtlasOwnTileNumbers);
    /// <inheritdoc/>
    procedure TakeSummaries(const AActive, ATests, AGroup: TAtlasProjectSummary; var ANumbers: TAtlasOwnTileNumbers);
  end;

implementation

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Findings,
  Atlas.Plugin.Projects.Summary.Json;

/// <summary>Liegt eine Datei aus AFiles unter AFolder?</summary>
function AnyBelow(const AFiles: TArray<string>; const AFolder: string): Boolean;
var
  mFile: string;
begin
  Result := False;
  for mFile in AFiles do
  begin
    Result := Result or SummaryInFolder(mFile, AFolder);
  end;
end;

/// <summary>Befund AProblem in ANumbers mitzählen, wenn das Prüfungsfenster ihn zählt.</summary>
procedure CountProblem(const AProblem: TAtlasProblem; var ANumbers: TAtlasOwnTileNumbers);
begin
  if not TAtlasFindings.IsFinding(AProblem) then
  begin
    Exit;
  end;
  case TAtlasFindings.KindOf(AProblem.Severity) of
    TAtlasFindingKind.Error:
      Inc(ANumbers.Errors);
    TAtlasFindingKind.Warning:
      Inc(ANumbers.Warnings);
  end;
end;

/// <summary>Lauf ATests übernehmen, wenn es ihn gibt und ANumbers noch keinen hat.</summary>
procedure TakeTests(const ATests: TAtlasProjectTests; var ANumbers: TAtlasOwnTileNumbers);
begin
  if ATests.Known and (not ANumbers.TestsKnown) then
  begin
    ANumbers.TestsKnown := True;
    ANumbers.TestsPassed := ATests.Passed;
    ANumbers.TestsTotal := ATests.Total;
  end;
end;

/// <summary>Übersicht ATodos übernehmen, wenn es sie gibt und ANumbers noch keine hat.</summary>
procedure TakeTodos(const ATodos: TAtlasProjectTodos; var ANumbers: TAtlasOwnTileNumbers);
begin
  if ATodos.Known and (not ANumbers.TodosKnown) then
  begin
    ANumbers.TodosKnown := True;
    ANumbers.Todos := ATodos.Open;
  end;
end;

{ TAtlasOwnTileCounts }

constructor TAtlasOwnTileCounts.Create(AStore: TAtlasProblemStore);
begin
  inherited Create;
  FStore := AStore;
end;

procedure TAtlasOwnTileCounts.CountFindings(const AFolder: string; var ANumbers: TAtlasOwnTileNumbers);
var
  mFiles: TArray<string>;
  mFile: string;
  mProblem: TAtlasProblem;
begin
  ANumbers.FindingsKnown := False;
  ANumbers.Errors := 0;
  ANumbers.Warnings := 0;
  if FStore = nil then
  begin
    Exit;
  end;
  mFiles := FStore.Files;
  ANumbers.FindingsKnown := AnyBelow(mFiles, AFolder) or AnyBelow(FStore.AllFiles, AFolder);
  for mFile in mFiles do
  begin
    if SummaryInFolder(mFile, AFolder) then
    begin
      for mProblem in FStore.ForFile(mFile) do
      begin
        CountProblem(mProblem, ANumbers);
      end;
    end;
  end;
end;

procedure TAtlasOwnTileCounts.TakeSummaries(const AActive, ATests, AGroup: TAtlasProjectSummary;
  var ANumbers: TAtlasOwnTileNumbers);
begin
  ANumbers.TestsKnown := False;
  ANumbers.TodosKnown := False;
  TakeTests(AActive.Tests, ANumbers);
  TakeTests(ATests.Tests, ANumbers);
  TakeTests(AGroup.Tests, ANumbers);
  TakeTodos(AActive.Todos, ANumbers);
  TakeTodos(AGroup.Todos, ANumbers);
end;

end.
