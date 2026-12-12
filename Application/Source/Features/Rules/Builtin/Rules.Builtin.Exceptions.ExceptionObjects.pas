unit Rules.Builtin.Exceptions.ExceptionObjects;

// Regel exception-freed aus Rules.Builtin.Exceptions (#3096); angemeldet wird sie dort.
// Regel reraise-exception-object aus Rules.Builtin.Exceptions (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Concurrency.ThreadExecute;

type
  TExceptionFreedRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;
  TReraiseExceptionObjectRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Derived,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Semantics.Ancestry,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Exceptions.Shared;

/// <summary>Gibt Token AIndex den Namen AName frei: AName.Free, AName.Destroy, FreeAndNil(AName)?</summary>
function IsFreeOf(const ATokens: TTokens; AIndex: Integer; const AName: string): Boolean;
var
  mDot, mMethod, mOpen, mArg: Integer;
begin
  Result := False;
  if ATokens[AIndex].Kind <> TPascalTokenKind.Identifier then
  begin
    Exit;
  end;
  if SameText(ATokens[AIndex].Text, AName) then
  begin
    mDot := NextCode(ATokens, AIndex + 1);
    mMethod := NextCode(ATokens, mDot + 1);
    Result := (mMethod <= High(ATokens)) and ATokens[mDot].IsSymbol('.') and
      MatchText(ATokens[mMethod].Text, ['Free', 'Destroy', 'DisposeOf']) and
      ((AIndex = 0) or not ATokens[PreviousCode(ATokens, AIndex)].IsSymbol('.'));
  end
  else if SameText(ATokens[AIndex].Text, 'FreeAndNil') then
  begin
    mOpen := NextCode(ATokens, AIndex + 1);
    mArg := NextCode(ATokens, mOpen + 1);
    Result := (mArg < High(ATokens)) and ATokens[mOpen].IsSymbol('(') and SameText(ATokens[mArg].Text, AName) and
      ATokens[NextCode(ATokens, mArg + 1)].IsSymbol(')');
  end;
end;

{ TExceptionFreedRule }
function TExceptionFreedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('exception-freed', TRuleSeverity.Error,
    cTexts[TExceptionsText.FreedTitle].Text);
end;

/// <summary>Erstes und letztes Token der Routine, in der Token AIndex liegt; False ohne.</summary>
function RoutineSpan(ATree: TSyntaxTree; const ATokens: TTokens; AIndex: Integer;
  out AFirst, ALast: Integer): Boolean;
var
  mBest: TSyntaxNode;
  mIndex, mOffset: Integer;
begin
  mBest := nil;
  mOffset := ATokens[AIndex].Offset;
  // Iterativ (tiefe Bäume sprengen den Stapel nicht); die letzte passende Routine in Baumreihenfolge ist die innerste.
  if ATree.Root <> nil then
  begin
    ATree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      begin
        if (ANode.Kind = TSyntaxKind.RoutineDecl) and (ANode.StartOffset <= mOffset) and
          (ANode.EndOffset > mOffset) then
        begin
          mBest := ANode;
        end;
        Result := True;
      end);
  end;
  Result := mBest <> nil;
  if not Result then
  begin
    Exit;
  end;
  AFirst := AIndex;
  ALast := AIndex;
  // Nur die Token von Best, binär angesprungen statt die ganze Datei (#1342).
  mIndex := TSyntaxTree.FirstTokenOf(ATokens, mBest.StartOffset);
  while (mIndex <= High(ATokens)) and (ATokens[mIndex].Offset < mBest.EndOffset) do
  begin
    if mIndex < AFirst then
    begin
      AFirst := mIndex;
    end;
    if mIndex > ALast then
    begin
      ALast := mIndex;
    end;
    Inc(mIndex);
  end;
end;

procedure TExceptionFreedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mDone: TArray<Integer>;

  function Reported(AToken: Integer): Boolean;
  var
    mItem: Integer;
  begin
    for mItem in mDone do
    begin
      if mItem = AToken then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // Im Handler: on E: Exception do … E.Free; die RTL gibt E nach dem Handler selbst frei.
  procedure CheckHandlers;
  var
    mHandler: THandler;
    mIndex: Integer;
  begin
    for mHandler in Handlers(mTokens) do
    begin
      if mHandler.Name = '' then
      begin
        Continue;
      end;
      for mIndex := mHandler.First to mHandler.Last do
      begin
        if IsFreeOf(mTokens, mIndex, mHandler.Name) then
        begin
          mDone := mDone + [mIndex];
          AReport.Add(RangeOf(mTokens, mIndex, mIndex), cTexts[TExceptionsText.OwnedByHandler].Fmt([mHandler.Name]),
            TRuleConfidence.High);
        end;
      end;
    end;
  end;

  // Token des Namens X bei "raise X;" bzw. "raise X end" für das Token AIndex; -1 sonst.
  function RaisedName(AIndex: Integer): Integer;
  var
    mStop: Integer;
  begin
    Result := -1;
    if not mTokens[AIndex].IsKeyword('raise') then
    begin
      Exit;
    end;
    Result := NextCode(mTokens, AIndex + 1);
    mStop := NextCode(mTokens, Result + 1);
    if (mStop > High(mTokens)) or (mTokens[Result].Kind <> TPascalTokenKind.Identifier) or
      not (mTokens[mStop].IsSymbol(';') or mTokens[mStop].IsKeyword('end')) then
    begin
      Result := -1;
    end;
  end;

  // raise X; … X.Free in derselben Routine: Nach raise gehört das Objekt der RTL.
  procedure CheckRaised(AIndex, AName: Integer);
  var
    mInner, mFirst, mLast: Integer;
  begin
    if not RoutineSpan(AContext.Tree, mTokens, AIndex, mFirst, mLast) then
    begin
      Exit;
    end;
    for mInner := mFirst to mLast do
    begin
      if IsFreeOf(mTokens, mInner, mTokens[AName].Text) and not Reported(mInner) then
      begin
        mDone := mDone + [mInner];
        AReport.Add(RangeOf(mTokens, mInner, mInner), cTexts[TExceptionsText.OwnedByRtl].Fmt([mTokens[AName].Text]),
          TRuleConfidence.High);
        Break;
      end;
    end;
  end;

var
  mIndex, mName: Integer;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mDone := nil;
  CheckHandlers;
  for mIndex := 0 to High(mTokens) do
  begin
    mName := RaisedName(mIndex);
    if mName >= 0 then
    begin
      CheckRaised(mIndex, mName);
    end;
  end;
end;

{ TReraiseExceptionObjectRule }
function TReraiseExceptionObjectRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('reraise-exception-object', TRuleSeverity.Warning,
    cTexts[TExceptionsText.ReraiseTitle].Text);
end;

procedure TReraiseExceptionObjectRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mDone: TArray<Integer>;

  // Übernimmt der Handler das Objekt selbst (AcquireExceptionObject) oder weist er der Variablen neu zu?
  function OwnsObject(const AHandler: THandler): Boolean;
  var
    mPosition: Integer;
  begin
    for mPosition := AHandler.First to AHandler.Last do
    begin
      if SameText(mTokens[mPosition].Text, 'AcquireExceptionObject') or
        (SameText(mTokens[mPosition].Text, AHandler.Name) and
        mTokens[NextCode(mTokens, mPosition + 1)].IsSymbol(':=')) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // Liegt das raise in einer anonymen Methode innerhalb des Handlers?
  function InAnonymousMethod(const AHandler: THandler; ARaise: Integer): Boolean;
  var
    mPosition: Integer;
  begin
    for mPosition := AHandler.First to ARaise do
    begin
      if mTokens[mPosition].IsKeyword('procedure') or mTokens[mPosition].IsKeyword('function') then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  function Reported(AToken: Integer): Boolean;
  var
    mItem: Integer;
  begin
    for mItem in mDone do
    begin
      if mItem = AToken then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // Meldet "raise E" beim Token AIndex im Handler AHandler.
  procedure CheckRaise(const AHandler: THandler; AIndex: Integer);
  var
    mName, mStop: Integer;
    mFixes: TArray<TRuleFix>;
  begin
    mName := NextCode(mTokens, AIndex + 1);
    mStop := NextCode(mTokens, mName + 1);
    if (mStop > High(mTokens)) or not SameText(mTokens[mName].Text, AHandler.Name) or
      InAnonymousMethod(AHandler, AIndex) then
    begin
      Exit;
    end;
    // raise E; raise E end; raise E else; raise E at Adresse (ohne Korrektur).
    mFixes := nil;
    if mTokens[mStop].IsSymbol(';') or mTokens[mStop].IsKeyword('end') or mTokens[mStop].IsKeyword('else') then
    begin
      mFixes := [TRuleFix.Create(cTexts[TExceptionsText.ReplaceRaise].Fmt([AHandler.Name]),
        [TTextEdit.Create(RangeOf(mTokens, AIndex, mName), 'raise')])];
    end
    else if not SameText(mTokens[mStop].Text, 'at') then
    begin
      Exit;
    end;
    mDone := mDone + [AIndex];
    AReport.Add(RangeOf(mTokens, AIndex, mName), cTexts[TExceptionsText.Reraise].Fmt([AHandler.Name]),
      TRuleConfidence.High, mFixes);
  end;

var
  mHandler: THandler;
  mIndex: Integer;
begin
  if (AContext.Tree = nil) or not ContainsText(AContext.Text, 'raise') then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mDone := nil;
  for mHandler in Handlers(mTokens) do
  begin
    if (mHandler.Name = '') or OwnsObject(mHandler) then
    begin
      Continue;
    end;
    for mIndex := mHandler.First to mHandler.Last do
    begin
      if mTokens[mIndex].IsKeyword('raise') and not Reported(mIndex) then
      begin
        CheckRaise(mHandler, mIndex);
      end;
    end;
  end;
end;

end.
