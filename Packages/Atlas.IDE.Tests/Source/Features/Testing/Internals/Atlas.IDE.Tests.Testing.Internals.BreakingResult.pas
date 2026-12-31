/// <summary>Antwort von find_breaking_commit und find_breaking_change lesen.</summary>
/// <remarks>
/// Antwort der Werkzeuge find_breaking_commit (#3932) und find_breaking_change (#4003) mit format: "json" lesen. Den
/// fertigen Satz (message) übernimmt die IDE unverändert: Fenster und MCP sagen dasselbe.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingResult;

interface

uses
  Atlas.IDE.Tests.Testing.Contract.BreakingSearch;

type
{$SCOPEDENUMS ON}
  /// <summary>Ausgang der Suche, soweit das Fenster ihn unterscheidet.</summary>
  TAtlasBreakingStatus = (
    /// <summary>Kein Verursacher; der Satz des Servers nennt den Grund.</summary>
    Other,
    /// <summary>Verursacher gefunden.</summary>
    Found,
    /// <summary>Vorzeitig zu Ende (Grenze der Läufe); Blocks nennt, worauf die Ursache eingegrenzt ist.</summary>
    Narrowed,
    /// <summary>Kein Commit bzw. keine Änderung kommt in Frage.</summary>
    NoCandidates,
    /// <summary>Der gute Stand taugt nicht (selbst rot oder nicht baubar): einen anderen wählen.</summary>
    GoodUnusable,
    /// <summary>Vom Benutzer abgebrochen.</summary>
    Cancelled);

  /// <summary>Ergebnis eines Laufs.</summary>
  TAtlasBreakingOutcome = (
    /// <summary>Test grün.</summary>
    Green,
    /// <summary>Test rot.</summary>
    Red,
    /// <summary>Nicht zu entscheiden (nicht baubar, Test fehlt).</summary>
    Unresolved);
{$SCOPEDENUMS OFF}

  /// <summary>Commit in der Antwort.</summary>
  TAtlasBreakingCommit = record
    /// <summary>Hash; beim guten Stand sein Name, z. B. v2.4.2.</summary>
    Id: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Title: string;
    /// <summary>Hash auf 7 Stellen gekürzt; andere Namen unverändert.</summary>
    function ShortId: string;
    /// <summary>Hash AId auf 7 Stellen gekürzt; andere Namen (Tag, Branch) unverändert.</summary>
    class function Shortened(const AId: string): string; static;
  end;

  /// <summary>Ein Bau mit Testlauf.</summary>
  TAtlasBreakingStep = record
    /// <summary>Gebauter Stand (nur Commit-Suche).</summary>
    Commit: TAtlasBreakingCommit;
    /// <summary>Zurückgenommene Blöcke (nur Änderungssuche).</summary>
    Reverted: Integer;
    /// <summary>Ergebnis.</summary>
    Outcome: TAtlasBreakingOutcome;
    /// <summary>Kurzer Grund; '' ohne.</summary>
    Detail: string;
  end;

  /// <summary>Verursachender Block in einer Datei.</summary>
  TAtlasBreakingBlock = record
    /// <summary>Pfad relativ zur Wurzel des Repositorys, mit /.</summary>
    FileName: string;
    /// <summary>Erste Zeile (ab 1) im jetzigen Stand; bei nur entfernten Zeilen die Stelle, vor der sie standen.
    /// </summary>
    Line: Integer;
    /// <summary>Zeilen im Ausgangsstand.</summary>
    OldLines: TArray<string>;
    /// <summary>Zeilen im jetzigen Stand.</summary>
    NewLines: TArray<string>;
    /// <summary>Als Ganzes geändert: neue oder gelöschte Datei (Zeilen nur auf einer Seite), sonst Daten, Kodierung
    /// oder Zeilenenden (ohne Zeilen).</summary>
    WholeFile: Boolean;
    /// <summary>Kodierung, BOM und Zeilenenden im Ausgangsstand, wenn sie die verursachende Änderung sind (WholeFile
    /// ist dann auch gesetzt); sonst ''.</summary>
    OldFormat: string;
    /// <summary>Kodierung, BOM und Zeilenenden im jetzigen Stand; sonst wie OldFormat.</summary>
    NewFormat: string;
    /// <summary>Sind Kodierung, BOM oder Zeilenenden die Änderung, nicht der Text?</summary>
    function IsFormat: Boolean;
  end;

  /// <summary>Gelesene Antwort.</summary>
  TAtlasBreakingResult = record
    /// <summary>Was gesucht wurde.</summary>
    Kind: TAtlasBreakingKind;
    /// <summary>Ausgang.</summary>
    Status: TAtlasBreakingStatus;
    /// <summary>Fertiger Satz des Servers.</summary>
    Message: string;
    /// <summary>Guter Stand der Commit-Suche.</summary>
    Good: string;
    /// <summary>Schlechter Stand der Commit-Suche.</summary>
    Bad: string;
    /// <summary>Abzweig, der als guter Stand diente, weil Good nicht auf der Linie von Bad liegt; sonst ''.</summary>
    Fork: string;
    /// <summary>Commits im Bereich bzw. geänderte Blöcke.</summary>
    Total: Integer;
    /// <summary>Verursachender Commit; nur bei Found.</summary>
    Culprit: TAtlasBreakingCommit;
    /// <summary>Vom Verursacher geänderte Routinen im Aufrufpfad des Tests, ohne Doppelte.</summary>
    Symbols: TArray<string>;
    /// <summary>Warum der Server die Routinen nicht ermitteln konnte; sonst ''.</summary>
    SymbolsError: string;
    /// <summary>Verursachende Blöcke (Änderungssuche); bei vorzeitigem Ende die, auf die sie eingegrenzt ist. Formulare
    /// und Projektdateien stehen je geänderter Stelle einmal da.</summary>
    Blocks: TArray<TAtlasBreakingBlock>;
    /// <summary>Zahl der Blöcke, wie der Server sie in Total zählt; kleiner als die Länge von Blocks, wenn einer
    /// mehrere Stellen hat.</summary>
    CauseBlocks: Integer;
    /// <summary>Läufe in ihrer Reihenfolge.</summary>
    Steps: TArray<TAtlasBreakingStep>;
    /// <summary>Dauer der Suche in Sekunden.</summary>
    Seconds: Integer;
    /// <summary>Antwort AJson des Werkzeugs zu AKind; False, wenn sie kein Ergebnis ist.</summary>
    class function TryRead(AKind: TAtlasBreakingKind; const AJson: string; out AResult: TAtlasBreakingResult):
      Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Text.Json;

const
  /// <summary>Länge eines Hashs von Git (SHA-1) und seiner Kurzform.</summary>
  cHashLength = 40;
  cShortLength = 7;

{ TAtlasBreakingCommit }

function TAtlasBreakingCommit.ShortId: string;
begin
  Result := Shortened(Id);
end;

class function TAtlasBreakingCommit.Shortened(const AId: string): string;
begin
  Result := AId;
  if Length(AId) = cHashLength then
  begin
    Result := Copy(AId, 1, cShortLength);
  end;
end;

{ TAtlasBreakingBlock }

function TAtlasBreakingBlock.IsFormat: Boolean;
begin
  Result := NewFormat <> '';
end;

/// <summary>Ausgang zum Namen AName der Antwort.</summary>
function StatusOf(const AName: string): TAtlasBreakingStatus;
begin
  if AName = 'found' then
  begin
    Result := TAtlasBreakingStatus.Found;
  end
  else if MatchStr(AName, ['noCommits', 'noChanges']) then
  begin
    Result := TAtlasBreakingStatus.NoCandidates;
  end
  else if MatchStr(AName, ['notReproducible', 'goodUnbuildable', 'baseNotGreen']) then
  begin
    Result := TAtlasBreakingStatus.GoodUnusable;
  end
  else if AName = 'runLimit' then
  begin
    Result := TAtlasBreakingStatus.Narrowed;
  end
  else if AName = 'cancelled' then
  begin
    Result := TAtlasBreakingStatus.Cancelled;
  end
  else
  begin
    Result := TAtlasBreakingStatus.Other;
  end;
end;

/// <summary>Ergebnis eines Laufs zum Namen AName der Antwort.</summary>
function OutcomeOf(const AName: string): TAtlasBreakingOutcome;
begin
  Result := TAtlasBreakingOutcome.Unresolved;
  if MatchStr(AName, ['good', 'green']) then
  begin
    Result := TAtlasBreakingOutcome.Green;
  end
  else if MatchStr(AName, ['bad', 'red']) then
  begin
    Result := TAtlasBreakingOutcome.Red;
  end;
end;

/// <summary>Commit aus dem Objekt AItem (nil: leer).</summary>
function CommitOf(AItem: TJSONObject): TAtlasBreakingCommit;
begin
  Result.Id := TJsonRead.Text(AItem, 'commit');
  Result.Title := TJsonRead.Text(AItem, 'title');
end;

/// <summary>Läufe aus der Liste AName von ARoot.</summary>
function StepsOf(ARoot: TJSONObject; const AName: string): TArray<TAtlasBreakingStep>;
var
  mItem: TJSONObject;
  mStep: TAtlasBreakingStep;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, AName) do
  begin
    mStep.Commit := CommitOf(mItem);
    mStep.Reverted := TJsonRead.Int(mItem, 'reverted');
    mStep.Outcome := OutcomeOf(TJsonRead.Text(mItem, 'outcome'));
    mStep.Detail := TJsonRead.Text(mItem, 'detail');
    Result := Result + [mStep];
  end;
end;

/// <summary>Verursachende Blöcke aus ARoot.</summary>
function BlocksOf(ARoot: TJSONObject): TArray<TAtlasBreakingBlock>;
var
  mItem: TJSONObject;
  mBlock: TAtlasBreakingBlock;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'cause') do
  begin
    mBlock.FileName := TJsonRead.Text(mItem, 'file');
    mBlock.Line := TJsonRead.Int(mItem, 'line');
    mBlock.OldLines := TJsonRead.Strings(mItem, 'old');
    mBlock.NewLines := TJsonRead.Strings(mItem, 'new');
    mBlock.WholeFile := TJsonRead.Flag(mItem, 'wholeFile');
    mBlock.OldFormat := TJsonRead.Text(mItem, 'oldFormat');
    mBlock.NewFormat := TJsonRead.Text(mItem, 'newFormat');
    Result := Result + [mBlock];
  end;
end;

/// <summary>Namen der geänderten Routinen aus ARoot, jede einmal.</summary>
function SymbolsOf(ARoot: TJSONObject): TArray<string>;
var
  mItem: TJSONObject;
  mName: string;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(ARoot, 'symbols') do
  begin
    mName := TJsonRead.Text(mItem, 'name');
    if (mName <> '') and not MatchText(mName, Result) then
    begin
      Result := Result + [mName];
    end;
  end;
end;

{ TAtlasBreakingResult }

class function TAtlasBreakingResult.TryRead(AKind: TAtlasBreakingKind; const AJson: string;
  out AResult: TAtlasBreakingResult): Boolean;
const
  cTotals: array[TAtlasBreakingKind] of string = ('commits', 'blocks');
  cSteps: array[TAtlasBreakingKind] of string = ('steps', 'runs');
var
  mRoot: TJSONObject;
begin
  AResult := Default(TAtlasBreakingResult);
  AResult.Kind := AKind;
  mRoot := TJsonRead.ParseObject(AJson);
  try
    AResult.Message := TJsonRead.Text(mRoot, 'message');
    Result := AResult.Message <> '';
    if not Result then
    begin
      Exit;
    end;
    AResult.Status := StatusOf(TJsonRead.Text(mRoot, 'status'));
    AResult.Good := TJsonRead.Text(mRoot, 'good');
    AResult.Bad := TJsonRead.Text(mRoot, 'bad');
    AResult.Fork := TJsonRead.Text(mRoot, 'fork');
    AResult.Total := TJsonRead.Int(mRoot, cTotals[AKind]);
    AResult.Culprit := CommitOf(TJsonRead.Obj(mRoot, 'culprit'));
    AResult.Symbols := SymbolsOf(mRoot);
    AResult.SymbolsError := TJsonRead.Text(mRoot, 'symbolsError');
    AResult.Blocks := BlocksOf(mRoot);
    // Ohne die Zahl (älterer Server) ist jede Stelle ein Block.
    AResult.CauseBlocks := TJsonRead.IntOr(mRoot, 'causeBlocks', Length(AResult.Blocks));
    AResult.Steps := StepsOf(mRoot, cSteps[AKind]);
    AResult.Seconds := TJsonRead.Int(mRoot, 'seconds');
  finally
    mRoot.Free;
  end;
end;

end.
