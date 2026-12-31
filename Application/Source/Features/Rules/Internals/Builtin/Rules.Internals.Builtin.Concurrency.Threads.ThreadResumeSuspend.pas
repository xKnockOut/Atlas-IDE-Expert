/// <summary>Regel thread-resume-suspend: veraltete Aufrufe Resume und Suspend.</summary>
/// <remarks>
/// Regel thread-resume-suspend aus Rules.Internals.Builtin.Concurrency.Threads (#3096); angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Concurrency.Threads.ThreadResumeSuspend;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Builtin.RtlTypePatterns;

type
  TThreadResumeSuspendRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.JSON,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.DeclaredTypes,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Derived,
  Atlas.Common.Pascal.SyntaxTree,
  Rules.Internals.Builtin.Concurrency.Syntax,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Builtin.Concurrency.Threads.Shared,
  Atlas.Common.Severity.Contract;

{ TThreadResumeSuspendRule }
function TThreadResumeSuspendRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('thread-resume-suspend', TRuleSeverity.Warning,
    cTexts[TConcurrencyThreadsText.ResumeTitle].Text);
end;

/// <summary>Ist AReceiver ein Bezeichner, dessen deklarierter Typ sicher kein Thread ist: Typ in der Datei
/// deklariert, Vorfahrenkette (Datei oder Index) vollständig bis TObject und ohne TThread (eigene Klassen mit
/// Pause/Resume wie TAtlasTimeClock)?</summary>
function KnownNonThread(ATypes: TDeclaredTypes; AAncestry: TAncestry; AReceiver: TSyntaxNode): Boolean;
var
  mType: string;
  mComplete, mObjectMissing: Boolean;
begin
  Result := False;
  if AReceiver.Kind <> TSyntaxKind.Identifier then
  begin
    Exit;
  end;
  mType := ATypes.DeclaredType(AReceiver.Name, AReceiver.StartPos);
  if (mType = '') or SameText(mType, 'TThread') or AAncestry.DescendsFrom(mType, 'TThread') then
  begin
    Exit;
  end;
  AAncestry.Ancestors(mType, mComplete, mObjectMissing);
  Result := mComplete;
end;

procedure TThreadResumeSuspendRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mReport: IRuleReport;
  mTypes: TDeclaredTypes;
  mAncestry: TAncestry;
begin
  if AContext.Tree = nil then
  begin
    Exit;
  end;
  mReport := AReport;
  mTypes := nil;
  mAncestry := nil;
  try
    // Iterativ (tiefe Bäume sprengen den Stapel nicht).
    AContext.Tree.Root.Walk(
      function(ANode: TSyntaxNode): Boolean
      var
        Call: TMethodCall;
        Range: TTextRange;
      begin
        Result := True;
        // Nur X.Resume/X.Suspend ohne Argumente: Resume(…) gehört zu anderen Klassen.
        if not TryMethodCall(ANode, Call) or (Call.Call <> nil) or (Call.Receiver = nil) or
          not MatchText(Call.Method, ['Resume', 'Suspend']) then
        begin
          Exit;
        end;
        // Typen erst beim ersten Kandidaten bestimmen: Resume und Suspend sind selten.
        if mTypes = nil then
        begin
          mTypes := TDeclaredTypes.Create(AContext.Tree, AContext.Text);
          mAncestry := TAncestry.Create(AContext.Index, TRuleDerived.UnitIndex(TRuleDerived.Open(AContext),
            AContext));
        end;
        if KnownNonThread(mTypes, mAncestry, Call.Receiver) then
        begin
          Exit;
        end;
        Range := NameRange(Call.Member);
        if SameText(Call.Method, 'Resume') then
        begin
          mReport.Add(Range, cTexts[TConcurrencyThreadsText.ResumeDeprecated].Text,
            TRuleConfidence.High, [TRuleFix.Create(cTexts[TConcurrencyThreadsText.ReplaceWithStart].Text,
              [TTextEdit.Create(Range, 'Start')], True)]);
        end
        else
        begin
          mReport.Add(Range, cTexts[TConcurrencyThreadsText.SuspendDeprecated].Text, TRuleConfidence.High);
        end;
      end);
  finally
    mAncestry.Free;
    mTypes.Free;
  end;
end;

end.
