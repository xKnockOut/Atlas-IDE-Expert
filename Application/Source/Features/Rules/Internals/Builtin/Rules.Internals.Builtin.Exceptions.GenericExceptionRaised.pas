/// <summary>Regel generic-exception-raised: raise Exception.Create statt einer eigenen Ausnahmeklasse.</summary>
/// <remarks>
/// Regel generic-exception-raised aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort. Eine
/// umgepackte Ausnahme im Handler nennt exception-rewrapped mit; steht deren Meldung im Ergebnis, entfällt hier die
/// eigene (IRuleYields, #3919).
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.GenericExceptionRaised;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.ThreadExecute;

type
  TGenericExceptionRaisedRule = class(TInterfacedObject, IRule, IRuleYields)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function YieldsTo: string;
  end;

implementation

uses
  Rules.Internals.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared;

{ TGenericExceptionRaisedRule }
function TGenericExceptionRaisedRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('generic-exception-raised', TRuleSeverity.Hint,
    cTexts[TExceptionsText.GenericTitle].Text);
end;

function TGenericExceptionRaisedRule.YieldsTo: string;
begin
  Result := cExceptionRewrappedRuleId;
end;

procedure TGenericExceptionRaisedRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mTokens: TTokens;
  mIndex, mName, mDot, mCtor: Integer;
  mCaught: TArray<THandler>;
  // Handler schon gelesen? Caught = nil heißt auch "keine on-Handler"; ohne eigenen Merker las die Regel dann
  // für jedes raise Exception.Create alle Token der Unit neu (quadratisch in großen Units).
  mCaughtRead: Boolean;

  // Die raise-Anweisung, die bei AOffset beginnt; nil, wenn keine.
  function RaiseAt(AOffset: Integer): TSyntaxNode;
  var
    mPending: TStack<TSyntaxNode>;
    mNode: TSyntaxNode;
    mChild: Integer;
  begin
    Result := nil;
    mPending := TStack<TSyntaxNode>.Create;
    try
      mPending.Push(AContext.Tree.Root);
      while (mPending.Count > 0) and (Result = nil) do
      begin
        mNode := mPending.Pop;
        if (mNode.Kind = TSyntaxKind.RaiseStatement) and (mNode.StartOffset = AOffset) then
        begin
          Result := mNode;
        end
        else if (mNode.StartOffset <= AOffset) and (mNode.EndOffset >= AOffset) then
        begin
          for mChild := mNode.ChildCount - 1 downto 0 do
          begin
            mPending.Push(mNode[mChild]);
          end;
        end;
      end;
    finally
      mPending.Free;
    end;
  end;

  // Fängt der except-Teil AExcept jede Exception: on Exception, on TObject oder gar kein on?
  function CatchesAll(AExcept: TSyntaxNode): Boolean;
  var
    mHandler: THandler;
    mAnyOn: Boolean;
  begin
    Result := False;
    mAnyOn := False;
    for mHandler in mCaught do
    begin
      if (mTokens[mHandler.OnToken].Offset >= AExcept.StartOffset) and
        (mTokens[mHandler.OnToken].Offset < AExcept.EndOffset) then
      begin
        mAnyOn := True;
        Result := Result or MatchText(mHandler.TypeName, ['Exception', 'TObject']);
      end;
    end;
    // except ohne on fängt alles.
    Result := Result or not mAnyOn;
  end;

  // raise direkt im try-Teil, dessen except alles fängt: Die Exception verlässt die Routine nie; oft nur, um einen
  // Stack für das Protokoll zu bekommen (#1109).
  function CaughtRightThere(AOffset: Integer): Boolean;
  var
    mRaise, mExcept: TSyntaxNode;
  begin
    mRaise := RaiseAt(AOffset);
    Result := (mRaise <> nil) and (mRaise.Parent <> nil) and (mRaise.Parent.Kind = TSyntaxKind.TryStatement);
    if Result then
    begin
      mExcept := mRaise.Parent.FindChild(TSyntaxKind.ExceptBlock);
      Result := (mExcept <> nil) and CatchesAll(mExcept);
    end;
  end;

begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mTokens := AContext.Tree.Tokens;
  mCaughtRead := False;
  for mIndex := 0 to High(mTokens) do
  begin
    if not mTokens[mIndex].IsKeyword('raise') then
    begin
      Continue;
    end;
    mName := NextCode(mTokens, mIndex + 1);
    // raise SysUtils.Exception.Create bzw. System.SysUtils.Exception.Create
    while (mName + 2 <= High(mTokens)) and MatchText(mTokens[mName].Text, ['System', 'SysUtils']) and
      mTokens[NextCode(mTokens, mName + 1)].IsSymbol('.') do
    begin
      mName := NextCode(mTokens, NextCode(mTokens, mName + 1) + 1);
    end;
    mDot := NextCode(mTokens, mName + 1);
    mCtor := NextCode(mTokens, mDot + 1);
    if (mCtor > High(mTokens)) or not SameText(mTokens[mName].Text, 'Exception') or not mTokens[mDot].IsSymbol('.') or
      not StartsText('Create', mTokens[mCtor].Text) then
    begin
      Continue;
    end;
    if not mCaughtRead then
    begin
      mCaught := Handlers(mTokens);
      mCaughtRead := True;
    end;
    if CaughtRightThere(mTokens[mIndex].Offset) then
    begin
      Continue;
    end;
    AReport.Add(RangeOf(mTokens, mIndex, mCtor), cTexts[TExceptionsText.Generic].Text,
      TRuleConfidence.High);
  end;
end;

end.
