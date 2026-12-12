unit Rules.Builtin.Concurrency.Threads.ThreadUseAfterFreeOnTerminate;

// Regel thread-use-after-free-on-terminate aus Rules.Builtin.Concurrency.Threads (#3096); angemeldet wird sie dort.

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Builtin.RtlTypePatterns;

type
  TThreadUseAfterFreeOnTerminateRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.RoutineBody,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Semantics.Ancestry,
  Rules.Derived,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Builtin.Concurrency.Syntax,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Concurrency.Threads.Shared;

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
