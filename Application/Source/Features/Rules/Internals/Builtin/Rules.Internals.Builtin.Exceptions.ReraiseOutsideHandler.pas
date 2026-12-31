/// <summary>Regel reraise-outside-handler: bloßes raise außerhalb eines except-Handlers.</summary>
/// <remarks>
/// Regel reraise-outside-handler aus Rules.Internals.Builtin.Exceptions (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Exceptions.ReraiseOutsideHandler;

interface

uses
  Rules.Contract,
  Rules.Internals.Builtin.Concurrency.ThreadExecute;

type
  TReraiseOutsideHandlerRule = class(TInterfacedObject, IRule)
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
  Atlas.Common.Documents.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Exceptions.Shared;

{ TReraiseOutsideHandlerRule }
function TReraiseOutsideHandlerRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('reraise-outside-handler', TRuleSeverity.Error,
    cTexts[TExceptionsText.BareRaiseTitle].Text);
end;

procedure TReraiseOutsideHandlerRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);

  // Hat der Parser im Bereich von AScope einen Fehler gemeldet (nil: irgendwo)?
  function Broken(AScope: TSyntaxNode): Boolean;
  var
    mDiagnostic: TSyntaxDiagnostic;
  begin
    for mDiagnostic in AContext.Tree.Diagnostics do
    begin
      if (AScope = nil) or ((mDiagnostic.StartPos.Line >= AScope.StartPos.Line) and
        (mDiagnostic.StartPos.Line <= AScope.EndPos.Line)) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

  // Passt Bereich AScope und Zustand an den Knoten ANode an und meldet ein raise ohne Argument außerhalb von
  // except.
  procedure Enter(ANode: TSyntaxNode; var AScope: TSyntaxNode; var AInExcept, AUnknown: Boolean);
  begin
    case ANode.Kind of
      TSyntaxKind.RoutineDecl, TSyntaxKind.InitializationSection, TSyntaxKind.FinalizationSection,
      TSyntaxKind.ProgramFile, TSyntaxKind.LibraryFile:
        begin
          AScope := ANode;
          AInExcept := False;
          AUnknown := False;
        end;
      TSyntaxKind.AnonymousMethod:
        begin
          AScope := ANode;
          AUnknown := AUnknown or AInExcept;
          AInExcept := False;
        end;
      TSyntaxKind.ExceptBlock:
        AInExcept := True;
      TSyntaxKind.RaiseStatement:
        if (ANode.ChildCount = 0) and not AInExcept and not AUnknown and not Broken(AScope) then
        begin
          AReport.Add(TTextRange.Create(ANode.StartPos, TTextPosition.Create(ANode.StartPos.Line,
            ANode.StartPos.Character + Length('raise'))),
            cTexts[TExceptionsText.BareRaise].Text, TRuleConfidence.High);
        end;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;

  // InExcept: ein except der Routine umschließt die Stelle; Unknown: anonyme Methode in einem except.
  procedure Visit(ARoot: TSyntaxNode);
  const
    cInExceptFlag = 1;
    cUnknownFlag = 2;
  var
    mIndex, mFlags: Integer;
    mNode, mScope: TSyntaxNode;
    mInExcept, mUnknown: Boolean;
    mPending, mPendingScope: TStack<TSyntaxNode>;
    mPendingFlags: TStack<Integer>;
  begin
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    mPending := TStack<TSyntaxNode>.Create;
    mPendingScope := TStack<TSyntaxNode>.Create;
    mPendingFlags := TStack<Integer>.Create;
    try
      mPending.Push(ARoot);
      mPendingScope.Push(nil);
      mPendingFlags.Push(0);
      while mPending.Count > 0 do
      begin
        mNode := mPending.Pop;
        mScope := mPendingScope.Pop;
        mFlags := mPendingFlags.Pop;
        mInExcept := (mFlags and cInExceptFlag) <> 0;
        mUnknown := (mFlags and cUnknownFlag) <> 0;
        Enter(mNode, mScope, mInExcept, mUnknown);
        mFlags := 0;
        if mInExcept then
        begin
          mFlags := mFlags or cInExceptFlag;
        end;
        if mUnknown then
        begin
          mFlags := mFlags or cUnknownFlag;
        end;
        for mIndex := mNode.ChildCount - 1 downto 0 do
        begin
          mPending.Push(mNode[mIndex]);
          mPendingScope.Push(mScope);
          mPendingFlags.Push(mFlags);
        end;
      end;
    finally
      mPendingFlags.Free;
      mPendingScope.Free;
      mPending.Free;
    end;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'raise') then
  begin
    Exit;
  end;
  Visit(AContext.Tree.Root);
end;

end.
