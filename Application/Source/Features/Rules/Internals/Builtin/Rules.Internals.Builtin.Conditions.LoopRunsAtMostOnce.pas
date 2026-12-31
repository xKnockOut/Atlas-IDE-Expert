/// <summary>Regel loop-runs-at-most-once: Jeder Weg durch den Schleifenrumpf verlässt die Schleife.</summary>
/// <remarks>
/// Regel loop-runs-at-most-once aus Rules.Internals.Builtin.Conditions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Conditions.LoopRunsAtMostOnce;

interface

uses
  Rules.Contract;

const
  cLoopRunsAtMostOnceRuleId = 'loop-runs-at-most-once';

type
  TLoopRunsAtMostOnceRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Conditions.Jumps,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Conditions.Shared;

{ TLoopRunsAtMostOnceRule }
function TLoopRunsAtMostOnceRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cLoopRunsAtMostOnceRuleId, TRuleSeverity.Warning,
    cTexts[TConditionsText.OnceTitle].Text);
end;

type
  /// <summary>Ein Lauf von loop-runs-at-most-once über eine Datei.</summary>
  TLoopOnceCheck = class
  private
    FContext: TRuleContext;
    FReport: IRuleReport;
    // Routinen (Kurzname klein), deren Rumpf auf jedem Weg auslöst bzw. das Programm beendet; True, wenn eine
    // davon eine freie Routine ist (nicht TKlasse.Name).
    FRaising: TDictionary<string, Boolean>;
    // Kurznamen (klein), unter denen die Datei auch eine Routine hat, die nicht immer auslöst.
    FBlocked: TDictionary<string, Boolean>;
    FAllowFirstElement: Boolean;
    // Nur Ausnahmen und Programmende zählen (Rumpf einer Routine: Exit verlässt nur sie).
    FRaisingOnly: Boolean;
    function Sequence(AParent: TSyntaxNode; AFrom, ATo: Integer; out AMixed: Boolean): string;
    function CallLeaves(ANode: TSyntaxNode): string;
    function IfLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
    function CaseBranchLeaves(ABranch: TSyntaxNode; out AMixed: Boolean): string;
    function CaseLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
    function ExceptLeaves(APart: TSyntaxNode; const AName: string; var AMixed: Boolean): string;
    function TryLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
    function Leaves(ANode: TSyntaxNode; out AMixed: Boolean): string;
    function HasConditional(ANode: TSyntaxNode): Boolean;
    function FirstJump(const AStatements: TArray<TSyntaxNode>; out AJumpAt: Integer; out AMixed: Boolean): string;
    function Applies(ALoop: TSyntaxNode): Boolean;
    function MisplacedJump(const AStatements: TArray<TSyntaxNode>; AJumpAt: Integer): Boolean;
    procedure CheckLoop(ALoop: TSyntaxNode);
    procedure CollectAlwaysRaising;
    /// <summary>Ein Durchgang bis zum Fixpunkt über ARoutines ohne die Namen aus FBlocked.</summary>
    procedure CollectRaisingPass(const ARoutines: TArray<TSyntaxNode>);
  public
    constructor Create(const AContext: TRuleContext; const AReport: IRuleReport);
    destructor Destroy; override;
    procedure Run;
  end;

{ TLoopOnceCheck }
constructor TLoopOnceCheck.Create(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  inherited Create;
  FContext := AContext;
  FReport := AReport;
  FAllowFirstElement := TRuleOptions.Bool(AContext.Options, 'allowFirstElement', False);
  FRaising := TDictionary<string, Boolean>.Create;
  FBlocked := TDictionary<string, Boolean>.Create;
end;

destructor TLoopOnceCheck.Destroy;
begin
  FBlocked.Free;
  FRaising.Free;
  inherited Destroy;
end;

/// <summary>Kinder von AParent ab AFrom als Anweisungsfolge (ohne on-Behandler): Ein Sprung beendet sie, was
/// danach steht, ist unerreichbar.</summary>
function TLoopOnceCheck.Sequence(AParent: TSyntaxNode; AFrom, ATo: Integer; out AMixed: Boolean): string;
var
  mAt: Integer;
begin
  Result := '';
  AMixed := False;
  mAt := AFrom;
  while (mAt <= ATo) and (Result = '') do
  begin
    if AParent[mAt].Kind <> TSyntaxKind.ExceptionHandler then
    begin
      Result := Leaves(AParent[mAt], AMixed);
    end;
    Inc(mAt);
  end;
end;

/// <summary>Aufruf, der immer auslöst (Halt, eine immer auslösende Routine) bzw. Exit oder Break.</summary>
function TLoopOnceCheck.CallLeaves(ANode: TSyntaxNode): string;
var
  mName, mJump: string;
  mFree, mRaising: Boolean;
begin
  Result := '';
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mName := CalledName(ANode[0]);
  mJump := JumpName(ANode[0]);
  mFree := False;
  mRaising := (mName <> '') and FRaising.TryGetValue(LowerCase(mName), mFree) and (mFree or OwnReceiver(ANode[0]));
  if MatchText(mJump, cRaisingCalls) or mRaising or
    not FRaisingOnly and MatchText(mJump, ['Exit', 'Break']) then
  begin
    Result := mName;
  end;
end;

/// <summary>Nur mit else: Ohne else läuft ein Weg am Sprung vorbei.</summary>
function TLoopOnceCheck.IfLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
var
  mName: string;
  mMixed: Boolean;
begin
  Result := '';
  if ANode.ChildCount = 3 then
  begin
    mName := Leaves(ANode[1], AMixed);
    if mName <> '' then
    begin
      Result := BothLeave(mName, Leaves(ANode[2], mMixed), mMixed, AMixed);
    end;
  end;
end;

function TLoopOnceCheck.CaseBranchLeaves(ABranch: TSyntaxNode; out AMixed: Boolean): string;
begin
  AMixed := False;
  Result := '';
  if (ABranch.Kind = TSyntaxKind.CaseItem) and (ABranch.ChildCount > 0) then
  begin
    Result := Leaves(ABranch[ABranch.ChildCount - 1], AMixed);
  end
  else if ABranch.Kind = TSyntaxKind.CaseElse then
  begin
    Result := Sequence(ABranch, 0, ABranch.ChildCount - 1, AMixed);
  end;
end;

/// <summary>Jeder Zweig und ein else-Zweig.</summary>
function TLoopOnceCheck.CaseLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
var
  mIndex: Integer;
  mOther: string;
  mMixed: Boolean;
begin
  Result := '';
  if ANode.FindChild(TSyntaxKind.CaseElse) = nil then
  begin
    Exit;
  end;
  for mIndex := 1 to ANode.ChildCount - 1 do
  begin
    mOther := CaseBranchLeaves(ANode[mIndex], mMixed);
    if mOther = '' then
    begin
      Exit('');
    end;
    if Result = '' then
    begin
      Result := mOther;
      AMixed := mMixed;
    end
    else
    begin
      Result := BothLeave(Result, mOther, mMixed, AMixed);
    end;
  end;
end;

/// <summary>try … except: der try-Teil (Sprung AName) und jeder Behandler; Anweisungen ohne on bzw. der
/// else-Teil. Nur on-Behandler: andere Ausnahmen laufen nach außen.</summary>
function TLoopOnceCheck.ExceptLeaves(APart: TSyntaxNode; const AName: string; var AMixed: Boolean): string;
var
  mIndex: Integer;
  mHandlers, mMixed: Boolean;
  mHandler: TSyntaxNode;
begin
  Result := AName;
  mHandlers := False;
  for mIndex := 0 to APart.ChildCount - 1 do
  begin
    mHandler := APart[mIndex];
    if (mHandler.Kind = TSyntaxKind.ExceptionHandler) and (Result <> '') then
    begin
      mHandlers := True;
      Result := '';
      if mHandler.ChildCount > 0 then
      begin
        Result := BothLeave(AName, Leaves(mHandler[mHandler.ChildCount - 1], mMixed), mMixed, AMixed);
      end;
    end;
  end;
  if (Result <> '') and (not mHandlers or (APart[APart.ChildCount - 1].Kind <> TSyntaxKind.ExceptionHandler)) then
  begin
    Result := BothLeave(Result, Sequence(APart, 0, APart.ChildCount - 1, mMixed), mMixed, AMixed);
  end;
end;

/// <summary>try … finally: der try- oder der finally-Teil; try … except: der try-Teil und jeder Behandler.
/// </summary>
function TLoopOnceCheck.TryLeaves(ANode: TSyntaxNode; var AMixed: Boolean): string;
var
  mPart: TSyntaxNode;
  mName: string;
begin
  Result := '';
  if ANode.ChildCount = 0 then
  begin
    Exit;
  end;
  mPart := ANode[ANode.ChildCount - 1];
  mName := Sequence(ANode, 0, ANode.ChildCount - 2, AMixed);
  if mPart.Kind = TSyntaxKind.FinallyBlock then
  begin
    Result := mName;
    if Result = '' then
    begin
      Result := Sequence(mPart, 0, mPart.ChildCount - 1, AMixed);
    end;
  end
  else if (mName <> '') and (mPart.Kind = TSyntaxKind.ExceptBlock) then
  begin
    Result := ExceptLeaves(mPart, mName, AMixed);
  end;
end;

/// <summary>Name des Sprungs, mit dem die Anweisung ANode die Schleife immer verlässt (Exit, Break, raise,
/// Halt …), '' wenn sie es nicht immer tut. AMixed: verschiedene Sprünge auf verschiedenen Wegen.</summary>
function TLoopOnceCheck.Leaves(ANode: TSyntaxNode; out AMixed: Boolean): string;
begin
  Result := '';
  AMixed := False;
  case ANode.Kind of
    TSyntaxKind.RaiseStatement:
      Result := 'raise';
    TSyntaxKind.CallStatement:
      Result := CallLeaves(ANode);
    TSyntaxKind.Block:
      Result := Sequence(ANode, 0, ANode.ChildCount - 1, AMixed);
    TSyntaxKind.WithStatement:
      if ANode.ChildCount > 0 then
      begin
        Result := Leaves(ANode[ANode.ChildCount - 1], AMixed);
      end;
    TSyntaxKind.IfStatement:
      Result := IfLeaves(ANode, AMixed);
    TSyntaxKind.CaseStatement:
      Result := CaseLeaves(ANode, AMixed);
    TSyntaxKind.TryStatement:
      Result := TryLeaves(ANode, AMixed);
  else
    // Übrige Arten: nichts zu tun.
  end;
end;

/// <summary>Steht im Bereich von ANode eine bedingte Direktive? Der Baum enthält dann alle Zweige.</summary>
function TLoopOnceCheck.HasConditional(ANode: TSyntaxNode): Boolean;
var
  mToken: TPascalToken;
  mIndex: Integer;
begin
  Result := False;
  mIndex := FContext.Tree.FirstTokenFrom(ANode.StartOffset);
  while (mIndex <= High(FContext.Tree.Tokens)) and (FContext.Tree.Tokens[mIndex].Offset < ANode.EndOffset) and
    not Result do
  begin
    mToken := FContext.Tree.Tokens[mIndex];
    Result := (mToken.Offset >= ANode.StartOffset) and (mToken.Kind = TPascalTokenKind.Directive) and
      IsConditionalDirective(mToken.Text);
    Inc(mIndex);
  end;
end;

/// <summary>Erste Anweisung, die die Schleife immer verlässt: ihr Sprung, ihre Stelle in AJumpAt.</summary>
function TLoopOnceCheck.FirstJump(const AStatements: TArray<TSyntaxNode>; out AJumpAt: Integer;
  out AMixed: Boolean): string;
var
  mIndex: Integer;
begin
  Result := '';
  AJumpAt := -1;
  AMixed := False;
  mIndex := 0;
  while (mIndex <= High(AStatements)) and (Result = '') do
  begin
    Result := Leaves(AStatements[mIndex], AMixed);
    AJumpAt := mIndex;
    Inc(mIndex);
  end;
end;

/// <summary>Keine Weiterführung (Continue, goto), kein bedingter Teil und kein erlaubtes Holen des ersten
/// Elements.</summary>
function TLoopOnceCheck.Applies(ALoop: TSyntaxNode): Boolean;
var
  mBody: TSyntaxNode;
begin
  mBody := LoopBody(ALoop);
  if mBody = nil then
  begin
    mBody := ALoop;
  end;
  Result := not MayContinue(mBody) and not HasConditional(ALoop) and
    not (FAllowFirstElement and ReadsFirstElement(ALoop));
end;

/// <summary>Typisch: "if … then X; Exit;" – der Sprung gehört in den if-Zweig.</summary>
function TLoopOnceCheck.MisplacedJump(const AStatements: TArray<TSyntaxNode>; AJumpAt: Integer): Boolean;
var
  mOtherMixed: Boolean;
begin
  Result := (AJumpAt > 0) and (AStatements[AJumpAt].Kind = TSyntaxKind.CallStatement) and
    (AStatements[AJumpAt - 1].Kind = TSyntaxKind.IfStatement) and (AStatements[AJumpAt - 1].ChildCount = 2);
  Result := Result and (Leaves(AStatements[AJumpAt - 1][1], mOtherMixed) = '');
end;

procedure TLoopOnceCheck.CheckLoop(ALoop: TSyntaxNode);
var
  mStatements: TArray<TSyntaxNode>;
  mJumpAt: Integer;
  mJump, mMessage: string;
  mMixed: Boolean;
begin
  mStatements := LoopStatements(ALoop);
  mJump := FirstJump(mStatements, mJumpAt, mMixed);
  if (mJump = '') or not Applies(ALoop) then
  begin
    Exit;
  end;
  if mMixed then
  begin
    mJump := cTexts[TConditionsText.AJump].Text;
  end;
  mMessage := LoopOnceMessage(FContext.Text, ALoop, mJump);
  if not mMixed and MisplacedJump(mStatements, mJumpAt) then
  begin
    mMessage := mMessage + cTexts[TConditionsText.BelongsInIf].Fmt([mJump]);
  end;
  FReport.Add(KeywordRange(ALoop), mMessage, TRuleConfidence.High);
end;

/// <summary>Routinen der Datei (Kurzname klein), deren Rumpf auf jedem Weg eine Ausnahme auslöst bzw. das
/// Programm beendet; RaisingRoutines genügt nicht, dort reicht ein raise irgendwo.</summary>
procedure TLoopOnceCheck.CollectRaisingPass(const ARoutines: TArray<TSyntaxNode>);
var
  mRoutine, mBlock: TSyntaxNode;
  mChanged, mMixed, mFree: Boolean;
  mKey: string;
begin
  // Bis nichts mehr dazukommt: A ruft B, B löst immer aus.
  repeat
    mChanged := False;
    for mRoutine in ARoutines do
    begin
      mKey := LowerCase(ShortName(mRoutine.Name));
      mBlock := mRoutine.FindChild(TSyntaxKind.Block);
      // Exit irgendwo im Rumpf kehrt normal zurück, auch wenn er mit raise endet (repeat … Exit … until; raise).
      if (mBlock <> nil) and not FBlocked.ContainsKey(mKey) and (Leaves(mBlock, mMixed) <> '') and
        not HasExitCall(mBlock) then
      begin
        mFree := False;
        FRaising.TryGetValue(mKey, mFree);
        if not FRaising.ContainsKey(mKey) or (not mFree and not mRoutine.Name.Contains('.')) then
        begin
          FRaising.AddOrSetValue(mKey, mFree or not mRoutine.Name.Contains('.'));
          mChanged := True;
        end;
      end;
    end;
  until not mChanged;
end;

procedure TLoopOnceCheck.CollectAlwaysRaising;
var
  mRoutines: TArray<TSyntaxNode>;
  mRoutine, mBlock: TSyntaxNode;
  mMixed, mMore: Boolean;
  mKey: string;
begin
  mRoutines := RoutineDecls(FContext.Tree.Root);
  FRaisingOnly := True;
  // Ein Name zählt nur, wenn jede Routine dieses Namens immer auslöst: TPfad.Assign mit raise macht
  // FListe.Assign einer anderen Klasse nicht zum Sprung. Gesperrte Namen können weitere sperren, also neu.
  repeat
    FRaising.Clear;
    CollectRaisingPass(mRoutines);
    mMore := False;
    for mRoutine in mRoutines do
    begin
      mKey := LowerCase(ShortName(mRoutine.Name));
      mBlock := mRoutine.FindChild(TSyntaxKind.Block);
      if (mBlock <> nil) and FRaising.ContainsKey(mKey) and not FBlocked.ContainsKey(mKey) and
        (Leaves(mBlock, mMixed) = '') then
      begin
        FBlocked.Add(mKey, True);
        mMore := True;
      end;
    end;
  until not mMore;
  FRaisingOnly := False;
end;

procedure TLoopOnceCheck.Run;
var
  mIndex: Integer;
  mNode: TSyntaxNode;
  mPending: TStack<TSyntaxNode>;
begin
  CollectAlwaysRaising;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht).
  mPending := TStack<TSyntaxNode>.Create;
  try
    mPending.Push(FContext.Tree.Root);
    while mPending.Count > 0 do
    begin
      mNode := mPending.Pop;
      if IsLoop(mNode) then
      begin
        CheckLoop(mNode);
      end;
      for mIndex := mNode.ChildCount - 1 downto 0 do
      begin
        mPending.Push(mNode[mIndex]);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TLoopRunsAtMostOnceRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mCheck: TLoopOnceCheck;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mCheck := TLoopOnceCheck.Create(AContext, AReport);
  try
    mCheck.Run;
  finally
    mCheck.Free;
  end;
end;

end.
