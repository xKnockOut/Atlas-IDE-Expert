/// <summary>Regel thread-free-with-free-on-terminate: Free an einem Thread, der sich selbst freigibt.</summary>
/// <remarks>
/// Regel thread-free-with-free-on-terminate aus Rules.Internals.Builtin.Concurrency.Threads (#3096); angemeldet wird
/// sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.ThreadFreeWithFreeOnTerminate;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns;

type
  TThreadFreeWithFreeOnTerminateRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Severity.Contract;

{ TThreadFreeWithFreeOnTerminateRule }
function TThreadFreeWithFreeOnTerminateRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('thread-free-with-free-on-terminate', TRuleSeverity.Error,
    cTexts[TConcurrencyThreadsText.FreeTitle].Text);
end;

procedure TThreadFreeWithFreeOnTerminateRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);

  procedure CheckList(AList: TSyntaxNode);
  var
    mIndex: Integer;
    mStatement: TSyntaxNode;
    mName: string;
  begin
    mName := '';
    for mIndex := 0 to AList.ChildCount - 1 do
    begin
      mStatement := AList[mIndex];
      if FreeOnTerminateTarget(mStatement) <> '' then
      begin
        mName := FreeOnTerminateTarget(mStatement);
      end
      else if (mName <> '') and IsAssignmentTo(mStatement, mName) then
      begin
        mName := '';
      end
      else if (mName <> '') and SameText(FreedVariable(mStatement), mName) then
      begin
        AReport.Add(NodeRange(mStatement), cTexts[TConcurrencyThreadsText.DoubleFree].Fmt([mName]),
          TRuleConfidence.High,
          [TRuleFix.Create(cTexts[TConcurrencyThreadsText.RemoveFree].Text,
            [TTextEdit.Create(StatementRemoval(AContext.Text, mStatement), '')])]);
        mName := '';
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
