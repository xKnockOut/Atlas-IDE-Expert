/// <summary>Regel catch-all-without-raise: Handler für alle Ausnahmen ohne erneutes raise.</summary>
/// <remarks>
/// Regel catch-all-without-raise aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.CatchAllWithoutRaise;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.ThreadExecute;

type
  TCatchAllWithoutRaiseRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Configuration.RuleOptions,
  Rules.Internals.Builtin.Unused.Shared,
  Rules.Internals.Derived,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared;

{ TCatchAllWithoutRaiseRule }
/// <summary>Knoten des Ausnahme-Handlers, der bei AOffset beginnt; nil ohne.</summary>
function HandlerNode(ATree: TSyntaxTree; AOffset: Integer): TSyntaxNode;
begin
  Result := nil;
  if ATree.Root <> nil then
  begin
    Result := ATree.Root.Search(
      function(ANode: TSyntaxNode): TSyntaxSearchStep
      begin
        if (ANode.StartOffset > AOffset) or (ANode.EndOffset <= AOffset) then
        begin
          Result := TSyntaxSearchStep.Skip;
        end
        else if (ANode.Kind = TSyntaxKind.ExceptionHandler) and (ANode.StartOffset = AOffset) then
        begin
          Result := TSyntaxSearchStep.Found;
        end
        else
        begin
          Result := TSyntaxSearchStep.Descend;
        end;
      end);
  end;
end;

function TCatchAllWithoutRaiseRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('catch-all-without-raise', TRuleSeverity.Warning,
    cTexts[TExceptionsText.CatchAllTitle].Text);
end;

/// <summary>Erstes und letztes Token zwischen AStart und AEnd (Offsets, AEnd ausgeschlossen); False ohne Token.
/// </summary>
function TokenSpan(const ATokens: TTokens; AStart, AEnd: Integer; out AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  AFirst := -1;
  ALast := -1;
  for mIndex := 0 to High(ATokens) do
  begin
    if (ATokens[mIndex].Offset >= AStart) and (ATokens[mIndex].Offset < AEnd) and not IsTrivia(ATokens[mIndex]) then
    begin
      if AFirst < 0 then
      begin
        AFirst := mIndex;
      end;
      ALast := mIndex;
    end;
  end;
  Result := AFirst >= 0;
end;

/// <summary>Steht zwischen AFirst und ALast ein raise oder AcquireExceptionObject (die Ausnahme lebt weiter und
/// wird anderswo ausgelöst oder gemeldet)?</summary>
function RaisesIn(const ATokens: TTokens; AFirst, ALast: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  for mIndex := AFirst to ALast do
  begin
    if ATokens[mIndex].IsKeyword('raise') or ((ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      SameText(ATokens[mIndex].Text, 'AcquireExceptionObject')) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Ruft der Bereich AFirst..ALast ohne Objekt eine der Routinen ANames auf, die immer mit raise
/// enden?</summary>
function CallsRaising(const ATokens: TTokens; AFirst, ALast: Integer; const ANames: TArray<string>): Boolean;
var
  mIndex, mPrevious: Integer;
begin
  Result := False;
  for mIndex := AFirst to ALast do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and MatchText(ATokens[mIndex].Text, ANames) then
    begin
      mPrevious := PreviousCode(ATokens, mIndex);
      Result := Result or (mPrevious < 0) or not (ATokens[mPrevious].IsSymbol('.') or
        ATokens[mPrevious].IsKeyword('inherited'));
    end;
  end;
end;

/// <summary>Passt der Name mit Qualifizierern AName oder ein hinterer Teil davon (Atlas.Core.TAtlasGuard.Log →
/// TAtlasGuard.Log, Log) auf eines der Muster?</summary>
function MatchesReporter(const AName: string; const AReporters: TArray<string>): Boolean;
var
  mName, mPattern: string;
  mDot: Integer;
begin
  Result := False;
  mName := AName;
  repeat
    for mPattern in AReporters do
    begin
      if MatchesWildcard(mName, mPattern) then
      begin
        Exit(True);
      end;
    end;
    mDot := Pos('.', mName);
    mName := Copy(mName, mDot + 1, MaxInt);
  until mDot = 0;
end;

/// <summary>Ruft der Bereich AFirst..ALast eine Routine aus AReporters auf? Verglichen wird der Name mit
/// Qualifizierern (TAtlasGuard.Report, FLogger.Error) gegen die Muster (* und ?, ohne Groß-/Kleinschreibung).
/// </summary>
function ReportsIn(const ATokens: TTokens; AFirst, ALast: Integer; const AReporters: TArray<string>): Boolean;
var
  mIndex, mNext: Integer;
  mName: string;
begin
  Result := False;
  if AReporters = nil then
  begin
    Exit;
  end;
  mIndex := AFirst;
  while mIndex <= ALast do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and
      ((mIndex = 0) or not ATokens[PreviousCode(ATokens, mIndex)].IsSymbol('.')) then
    begin
      mName := ATokens[mIndex].Text;
      mNext := NextCode(ATokens, mIndex + 1);
      while (mNext < ALast) and ATokens[mNext].IsSymbol('.') and
        (ATokens[NextCode(ATokens, mNext + 1)].Kind = TPascalTokenKind.Identifier) do
      begin
        mIndex := NextCode(ATokens, mNext + 1);
        mName := mName + '.' + ATokens[mIndex].Text;
        mNext := NextCode(ATokens, mIndex + 1);
      end;
      if MatchesReporter(mName, AReporters) then
      begin
        Exit(True);
      end;
    end;
    Inc(mIndex);
  end;
end;

/// <summary>Liest der Handler seine Ausnahme (E.Message, E an eine Routine)? Dann geht der Fehler weiter, als
/// Rückgabe, Meldung oder Text für den Aufrufer.</summary>
function UsesException(const ATokens: TTokens; const AHandler: THandler): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if AHandler.Name = '' then
  begin
    Exit;
  end;
  for mIndex := AHandler.First to AHandler.Last do
  begin
    if (ATokens[mIndex].Kind = TPascalTokenKind.Identifier) and SameText(ATokens[mIndex].Text, AHandler.Name) and
      ((mIndex = 0) or not ATokens[PreviousCode(ATokens, mIndex)].IsSymbol('.')) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>except-Teile ohne on-Handler, die nicht leer sind (leere meldet empty-except).</summary>
function BareExceptBlocks(ATree: TSyntaxTree): TArray<TSyntaxNode>;
var
  mNode: TSyntaxNode;
begin
  Result := nil;
  for mNode in TSyntaxNode.PreOrder(ATree.Root) do
  begin
    if (mNode.Kind = TSyntaxKind.ExceptBlock) and (mNode.ChildCount > 0) and
      (mNode.FindChild(TSyntaxKind.ExceptionHandler) = nil) then
    begin
      Result := Result + [mNode];
    end;
  end;
end;

procedure TCatchAllWithoutRaiseRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mHandler: THandler;
  mBlock: TSyntaxNode;
  mFirst, mLast: Integer;
  mReporters, mRaising: TArray<string>;
  mAllowUse: Boolean;

  // Der äußere Handler von TThread.Execute fängt zu Recht ohne erneutes Auslösen (thread-execute-without-except).
  function ExecuteGuard(AHandler: TSyntaxNode): Boolean;
  begin
    Result := ContainsText(AContext.Text, 'Execute') and IsThreadExecuteGuard(AContext, AHandler);
  end;

  // Löst der Teil von AFirst bis ALast erneut aus, selbst oder über eine Hilfsroutine, oder meldet er über einen Aufruf
  // aus reporters?
  function Handled(AFirst, ALast: Integer): Boolean;
  begin
    Result := RaisesIn(mTokens, AFirst, ALast) or CallsRaising(mTokens, AFirst, ALast, mRaising) or
      ReportsIn(mTokens, AFirst, ALast, mReporters);
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mRaising := TRuleDerived.RaisingRoutines(TRuleDerived.Open(AContext), AContext);
  mReporters := TRuleOptions.Strings(AContext.Options, 'reporters', nil);
  mAllowUse := TRuleOptions.Bool(AContext.Options, 'allowExceptionUse', False);
  for mHandler in Handlers(mTokens) do
  begin
    if MatchText(mHandler.TypeName, ['Exception', 'TObject']) and not Handled(mHandler.First, mHandler.Last) and
      not (mAllowUse and UsesException(mTokens, mHandler)) and
      not ExecuteGuard(HandlerNode(AContext.Tree, mTokens[mHandler.OnToken].Offset)) then
    begin
      AReport.Add(RangeOf(mTokens, mHandler.OnToken, mHandler.DoToken), cTexts[TExceptionsText.CatchAll].Text,
        TRuleConfidence.Medium);
    end;
  end;
  // except ohne on fängt alles wie on Exception do.
  for mBlock in BareExceptBlocks(AContext.Tree) do
  begin
    if TokenSpan(mTokens, mBlock.StartOffset, mBlock.EndOffset, mFirst, mLast) and not Handled(mFirst, mLast) and
      not ExecuteGuard(mBlock[0]) then
    begin
      AReport.Add(RangeOf(mTokens, mFirst, mFirst), cTexts[TExceptionsText.CatchAll].Text, TRuleConfidence.Medium);
    end;
  end;
end;

end.
