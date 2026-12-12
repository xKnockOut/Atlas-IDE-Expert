unit Rules.Builtin.Style.RaiseInFinally;

// Regel raise-in-finally aus Rules.Builtin.Style (#3096); angemeldet wird sie dort.

interface

uses
  Rules.Contract,
  Rules.Builtin.Style.LineLength,
  Rules.Builtin.Style.Declarations,
  Rules.Builtin.Style.BeginEnd,
  Rules.Builtin.Style.MethodOrder;

type
  TRaiseInFinallyRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  Rules.Registry,
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Pascal.TokenCursor,
  Atlas.Text.Lines,
  Atlas.Common.Configuration.RuleOptions,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees,
  Rules.Builtin.Style.Shared;

{ TRaiseInFinallyRule }
function TRaiseInFinallyRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('raise-in-finally', TRuleSeverity.Warning,
    cTexts[TStyleText.RaiseFinallyTitle].Text);
end;

type
  /// <summary>Eintrag von VisitFinally: Knoten und ob er in einem finally-Block liegt.</summary>
  TFinallyEntry = record
    Node: TSyntaxNode;
    InFinally: Boolean;
  end;

function FinallyEntry(ANode: TSyntaxNode; AInFinally: Boolean): TFinallyEntry;
begin
  Result.Node := ANode;
  Result.InFinally := AInFinally;
end;

procedure ReportRaise(ANode: TSyntaxNode; const AReport: IRuleReport);
begin
  AReport.Add(TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
    ANode.StartPos.Character + Length('raise'))), cTexts[TStyleText.RaiseFinally].Text,
    TRuleConfidence.High);
end;

function HasExceptBlock(ATry: TSyntaxNode): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to ATry.ChildCount - 1 do
  begin
    if ATry[mIndex].Kind = TSyntaxKind.ExceptBlock then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Kinder eines try rückwärts auf den Stapel: finally-Block im finally, im try-Teil fängt ein eigenes except
/// die Ausnahme ab.</summary>
procedure PushTryChildren(APending: TStack<TFinallyEntry>; ATry: TSyntaxNode; AInFinally: Boolean);
var
  mIndex: Integer;
  mChild: TSyntaxNode;
  mHasExcept: Boolean;
begin
  mHasExcept := HasExceptBlock(ATry);
  for mIndex := ATry.ChildCount - 1 downto 0 do
  begin
    mChild := ATry[mIndex];
    if mChild.Kind = TSyntaxKind.FinallyBlock then
    begin
      APending.Push(FinallyEntry(mChild, True));
    end
    else if mChild.Kind = TSyntaxKind.ExceptBlock then
    begin
      APending.Push(FinallyEntry(mChild, AInFinally));
    end
    else
    begin
      APending.Push(FinallyEntry(mChild, AInFinally and not mHasExcept));
    end;
  end;
end;

procedure PushChildren(APending: TStack<TFinallyEntry>; ANode: TSyntaxNode; AInFinally: Boolean);
var
  mIndex: Integer;
begin
  for mIndex := ANode.ChildCount - 1 downto 0 do
  begin
    APending.Push(FinallyEntry(ANode[mIndex], AInFinally));
  end;
end;

procedure VisitFinally(ARoot: TSyntaxNode; const AReport: IRuleReport);
var
  mPending: TStack<TFinallyEntry>;
  mEntry: TFinallyEntry;
  mInFinally: Boolean;
begin
  // Iterativ (tiefe Bäume sprengen den Stapel nicht) mit eigenem Stapel; die Kinder rückwärts darauf, damit die
  // Reihenfolge der Treffer die der früheren Rekursion bleibt.
  mPending := TStack<TFinallyEntry>.Create;
  try
    mPending.Push(FinallyEntry(ARoot, False));
    while mPending.Count > 0 do
    begin
      mEntry := mPending.Pop;
      if mEntry.Node.Kind = TSyntaxKind.RaiseStatement then
      begin
        if mEntry.InFinally then
        begin
          ReportRaise(mEntry.Node, AReport);
        end;
        Continue;
      end;
      // Anonyme Methoden und eingebettete Routinen laufen später bzw. eigenständig.
      mInFinally := mEntry.InFinally and not (mEntry.Node.Kind in [TSyntaxKind.AnonymousMethod,
        TSyntaxKind.RoutineDecl]);
      if mEntry.Node.Kind = TSyntaxKind.TryStatement then
      begin
        PushTryChildren(mPending, mEntry.Node, mInFinally);
      end
      else
      begin
        PushChildren(mPending, mEntry.Node, mInFinally);
      end;
    end;
  finally
    mPending.Free;
  end;
end;

procedure TRaiseInFinallyRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  if (AContext.Tree <> nil) and (AContext.Tree.Root <> nil) then
  begin
    VisitFinally(AContext.Tree.Root, AReport);
  end;
end;

end.
