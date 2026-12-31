/// <summary>Regel thread-use-after-free-on-terminate: Zugriff auf einen Thread, der sich schon freigegeben haben
/// kann.</summary>
/// <remarks>
/// Regel thread-use-after-free-on-terminate aus Rules.Internals.Builtin.Concurrency.Threads (#3096); angemeldet wird
/// sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.ThreadUseAfterFreeOnTerminate;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns;

type
  TThreadUseAfterFreeOnTerminateRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Atlas.Common.Pascal.SyntaxNodes,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared;

{ TThreadUseAfterFreeOnTerminateRule }
function TThreadUseAfterFreeOnTerminateRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('thread-use-after-free-on-terminate', TRuleSeverity.Warning,
    cTexts[TConcurrencyThreadsText.UsedAfterStartTitle].Text);
end;

procedure TThreadUseAfterFreeOnTerminateRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);

  procedure CheckList(AList: TSyntaxNode);
  var
    mIndex: Integer;
    mStatement: TSyntaxNode;
    mCall: TMethodCall;
    mName: string;
    mStarted: Boolean;
  begin
    mName := '';
    mStarted := False;
    for mIndex := 0 to AList.ChildCount - 1 do
    begin
      mStatement := AList[mIndex];
      if mStarted then
      begin
        if not TSyntaxNodes.Mentions(mStatement, mName) then
        begin
          Continue;
        end;
        // Neue Zuweisung beendet die Beobachtung; Free meldet thread-free-with-free-on-terminate.
        if not IsAssignmentTo(mStatement, mName) and not SameText(FreedVariable(mStatement), mName) then
        begin
          AReport.Add(NodeRange(mStatement), cTexts[TConcurrencyThreadsText.UsedAfterStart].Fmt([mName]),
            TRuleConfidence.High);
        end;
        mName := '';
        mStarted := False;
        Continue;
      end;
      if FreeOnTerminateTarget(mStatement) <> '' then
      begin
        mName := FreeOnTerminateTarget(mStatement);
      end
      else if (mName <> '') and TryMethodCall(mStatement, mCall) and
        (SameText(mCall.Method, 'Start') or SameText(mCall.Method, 'Resume')) and
        SameText(VariableName(mCall.Receiver), mName) then
      begin
        mStarted := True;
      end;
    end;
  end;

var
  mList: TSyntaxNode;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  for mList in StatementLists(AContext.Tree.Root) do
  begin
    CheckList(mList);
  end;
end;

end.
