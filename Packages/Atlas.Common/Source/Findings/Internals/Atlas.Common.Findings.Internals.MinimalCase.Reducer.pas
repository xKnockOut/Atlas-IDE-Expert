/// <summary>Verkleinert eine Unit schrittweise (#2604), solange die Prüfung des Aufrufers besteht und keine neuen
/// Syntaxfehler entstehen.</summary>
/// <remarks>
/// Verkleinern (#2604, Stufe Reduce): Schritte aus Atlas.Common.Findings.Internals.MinimalCase.Candidates werden der Reihe
/// nach versucht, große zuerst; ein Schritt bleibt, wenn der Text weiter keine Syntaxfehler mehr hat als zuvor und die
/// Prüfung des Aufrufers noch besteht. Ein Durchgang rechnet mit den Offsets des Ausgangstextes dieses Durchgangs
/// (angenommene Bereiche werden gesammelt, nichts wird verschoben); danach beginnt ein neuer mit neuem Baum, bis
/// sich nichts mehr entfernen lässt oder die Grenzen erreicht sind.</remarks>
unit Atlas.Common.Findings.Internals.MinimalCase.Reducer;

interface

uses
  Atlas.Common.Findings.MinimalCase.Contract;

type
  TMinimalCaseReducer = class
  public
    /// <summary>Verkleinert AText, solange ACheck besteht. AChecks zählt die Prüfungen mit (auch die schon
    /// gezählten); AComplete ist False, wenn die Grenzen aus AOptions das Ende bestimmt haben. AText selbst muss
    /// ACheck bestehen, sonst bleibt er unverändert.</summary>
    class function Reduce(const AText: string; const ACheck: TMinimalCaseCheck; const AOptions: TMinimalCaseOptions;
      out AComplete: Boolean; var AChecks: Integer): string; static;
    /// <summary>Zahl der Syntaxfehler von AText.</summary>
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Findings.Internals.MinimalCase.Candidates;

const
  cMaxPasses = 12;

type
  /// <summary>Ein Durchgang über die Schritte eines Textstands.</summary>
  TReducePass = class
  private
    FText: string;
    FCheck: TMinimalCaseCheck;
    FAnchor: string;
    FKeepOffset: Integer;
    FBaseErrors: Integer;
    FMaxChecks: Integer;
    FMaxMilliseconds: Integer;
    FWatch: TStopwatch;
    FChecks: Integer;
    FRemoved: TArray<TMinimalCaseRange>;
    FBudgetSpent: Boolean;
    function Admissible(const ACandidate: TMinimalCaseCandidate): Boolean;
    function Spent: Boolean;
    function Accepts(const ACandidate: TMinimalCaseCandidate): Boolean;
    function AnchorOffset(ATree: TSyntaxTree): Integer;
  public
    constructor Create(const AText: string; const ACheck: TMinimalCaseCheck; const AOptions: TMinimalCaseOptions;
      ABaseErrors, AChecks: Integer; const AWatch: TStopwatch);
    /// <summary>Versucht alle Schritte; True, wenn mindestens einer blieb.</summary>
    function Run: Boolean;
    /// <summary>Text ohne die angenommenen Bereiche.</summary>
    function Reduced: string;
    property Checks: Integer read FChecks;
    property BudgetSpent: Boolean read FBudgetSpent;
  end;

{ TReducePass }

constructor TReducePass.Create(const AText: string; const ACheck: TMinimalCaseCheck;
  const AOptions: TMinimalCaseOptions; ABaseErrors, AChecks: Integer; const AWatch: TStopwatch);
begin
  inherited Create;
  FText := AText;
  FCheck := ACheck;
  FAnchor := LowerCase(AOptions.AnchorRoutine);
  FKeepOffset := -1;
  FBaseErrors := ABaseErrors;
  FMaxChecks := AOptions.MaxChecks;
  FMaxMilliseconds := AOptions.MaxMilliseconds;
  FChecks := AChecks;
  FWatch := AWatch;
end;

function TReducePass.Spent: Boolean;
begin
  Result := (FChecks >= FMaxChecks) or (FWatch.ElapsedMilliseconds >= FMaxMilliseconds);
  if Result then
  begin
    FBudgetSpent := True;
  end;
end;

/// <summary>Kommt der Schritt in Frage: nicht über der geschützten Stelle, nicht in schon entfernten Bereichen?
/// </summary>
function TReducePass.Admissible(const ACandidate: TMinimalCaseCandidate): Boolean;
begin
  Result := (Length(ACandidate.Ranges) > 0) and not ACandidate.Overlaps(FRemoved) and
    ((FKeepOffset < 0) or not ACandidate.Contains(FKeepOffset));
end;

function TReducePass.Accepts(const ACandidate: TMinimalCaseCandidate): Boolean;
var
  mText: string;
begin
  mText := TMinimalCaseCandidates.Remove(FText, FRemoved + ACandidate.Ranges);
  Result := TSyntaxTreeCache.ErrorCount(mText) <= FBaseErrors;
  if Result then
  begin
    Inc(FChecks);
    Result := FCheck(mText);
  end;
end;

/// <summary>Offset der geschützten Routine; -1 ohne Anker oder wenn es sie nicht mehr gibt.</summary>
function TReducePass.AnchorOffset(ATree: TSyntaxTree): Integer;
var
  mFound: TSyntaxNode;
begin
  Result := -1;
  if FAnchor = '' then
  begin
    Exit;
  end;
  mFound := ATree.Root.Search(
    function(ANode: TSyntaxNode): TSyntaxSearchStep
    begin
      Result := TSyntaxSearchStep.Descend;
      if (ANode.Kind = TSyntaxKind.RoutineDecl) and (LowerCase(ANode.Name) = FAnchor) and
        (ANode.FindChild(TSyntaxKind.Block) <> nil) then
      begin
        Result := TSyntaxSearchStep.Found;
      end;
    end);
  if mFound <> nil then
  begin
    Result := mFound.StartOffset;
  end;
end;

function TReducePass.Run: Boolean;
var
  mTree: TSyntaxTree;
  mCandidates: TArray<TMinimalCaseCandidate>;
  mCandidate: TMinimalCaseCandidate;
begin
  Result := False;
  mTree := TSyntaxTreeCache.Parse(FText);
  try
    mCandidates := TMinimalCaseCandidates.Collect(mTree, FText);
    FKeepOffset := AnchorOffset(mTree);
  finally
    mTree.Free;
  end;
  for mCandidate in mCandidates do
  begin
    if Spent then
    begin
      Break;
    end;
    if Admissible(mCandidate) and Accepts(mCandidate) then
    begin
      FRemoved := FRemoved + mCandidate.Ranges;
      Result := True;
    end;
  end;
end;

function TReducePass.Reduced: string;
begin
  Result := TMinimalCaseCandidates.Remove(FText, FRemoved);
end;

{ TMinimalCaseReducer }

class function TMinimalCaseReducer.Reduce(const AText: string; const ACheck: TMinimalCaseCheck;
  const AOptions: TMinimalCaseOptions; out AComplete: Boolean; var AChecks: Integer): string;
var
  mPass: TReducePass;
  mWatch: TStopwatch;
  mBaseErrors, mCount: Integer;
  mChanged: Boolean;
begin
  Result := AText;
  AComplete := True;
  mWatch := TStopwatch.StartNew;
  mBaseErrors := TSyntaxTreeCache.ErrorCount(AText);
  Inc(AChecks);
  if not ACheck(AText) then
  begin
    Exit;
  end;
  for mCount := 1 to cMaxPasses do
  begin
    mPass := TReducePass.Create(Result, ACheck, AOptions, mBaseErrors, AChecks, mWatch);
    try
      mChanged := mPass.Run;
      AChecks := mPass.Checks;
      if mChanged then
      begin
        Result := mPass.Reduced;
      end;
      if mPass.BudgetSpent then
      begin
        AComplete := False;
        Exit;
      end;
    finally
      mPass.Free;
    end;
    if not mChanged then
    begin
      Exit;
    end;
  end;
  AComplete := False;
end;

end.
