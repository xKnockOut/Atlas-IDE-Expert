/// <summary>Regel unresolved-identifier: Bezeichner ist nicht deklariert.</summary>
/// <remarks>
/// Regel unresolved-identifier aus Rules.Internals.Builtin.Unresolved; angemeldet wird sie dort.
/// </remarks>
unit Rules.Internals.Builtin.Unresolved.UnresolvedIdentifier;

interface

uses
  Atlas.Common.Index.Contract,
  Rules.Contract;

type
  TUnresolvedIdentifierRule = class(TInterfacedObject, IRule, IRuleIndexDependency)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
    /// <inheritdoc/>
    function IndexDependency: TRuleIndexDependency;
  end;

implementation

uses
  Atlas.Common.Documents.Contract,
  Rules.Internals.Derived,
  System.SysUtils,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.UnresolvedNames,
  Atlas.Common.Semantics.FreeRoutineMembers,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Trees,
  Atlas.Common.Severity.Contract,
  Rules.Internals.Builtin.Unresolved.Shared;

{ TUnresolvedIdentifierRule }
function TUnresolvedIdentifierRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('unresolved-identifier', TRuleSeverity.Warning,
    cTexts[TUnresolvedText.Title].Text);
end;

/// <summary>Befund zu einem Mitglied ohne Objekt in einer freien Routine (#2309); Korrektur mit dem Parameter vom
/// Typ der Klasse.</summary>
procedure ReportMember(const AReport: IRuleReport; const AMember: TFreeRoutineMember; ACertain: Boolean);
var
  mMessage, mMeant: string;
  mFixes: TArray<TRuleFix>;
  mConfidence: TRuleConfidence;
begin
  mMessage := cTexts[TUnresolvedText.MemberWithoutObject].Fmt([AMember.Name, AMember.Name, AMember.Owner,
    AMember.Routine]);
  mFixes := nil;
  if AMember.Parameter <> '' then
  begin
    mMeant := AMember.Parameter + '.' + AMember.Name;
    mMessage := mMessage + cTexts[TUnresolvedText.MemberMeant].Fmt([mMeant]);
    mFixes := TArray<TRuleFix>.Create(TRuleFix.Create(cTexts[TUnresolvedText.PrefixObject].Fmt([mMeant]),
      [TTextEdit.Create(TTextRange.Create(AMember.Range.StartPos, AMember.Range.StartPos), AMember.Parameter + '.')]));
  end;
  mConfidence := TRuleConfidence.Medium;
  if ACertain then
  begin
    mConfidence := TRuleConfidence.High;
  end;
  AReport.Add(AMember.Range, mMessage, mConfidence, mFixes);
end;

function TUnresolvedIdentifierRule.IndexDependency: TRuleIndexDependency;
begin
  Result := TRuleIndexDependency.Partial;
end;

procedure TUnresolvedIdentifierRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mResolver: TNameResolver;
  mCache: IRuleDerivedCache;
  mName: TUnresolvedName;
  mUsed: TArray<string>;
  mMember: TFreeRoutineMember;
  mComplete: Boolean;
  mReported: TArray<TTextPosition>;

  function Reported(const APosition: TTextPosition): Boolean;
  var
    mPosition: TTextPosition;
  begin
    for mPosition in mReported do
    begin
      if (mPosition.Line = APosition.Line) and (mPosition.Character = APosition.Character) then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

begin
  if (AContext.Tree = nil) or (AContext.Index = nil) then
  begin
    Exit;
  end;
  // Resolver des Laufs (TRuleDerived.Resolver); gehört dem Cache.
  mCache := TRuleDerived.Open(AContext);
  mResolver := TRuleDerived.Resolver(mCache, AContext);
  mUsed := TPascalUses.UsedUnits(AContext.Tree.Tokens);
  mComplete := TUnresolvedNames.Available(AContext.Index) and TUnresolvedNames.UsesKnown(AContext.Index, mUsed,
    AContext.Namespaces, AContext.EnsureUnit);
  mReported := nil;
  for mMember in TFreeRoutineMembers.Find(mResolver, AContext.Tree, AContext.RelativePath, mComplete) do
  begin
    ReportMember(AReport, mMember, mComplete);
    mReported := mReported + [mMember.Range.StartPos];
  end;
  // Wie unresolved-type: Fehlt eine Unit aus uses im Index (Basis-Package beim Prüfen eines Moduls ohne seine
  // Quelle), kann jeder Name aus ihr stammen; sonst Hunderte Fehlalarme, unter denen echte Fehler untergehen (#2309).
  if not mComplete then
  begin
    Exit;
  end;
  for mName in TUnresolvedNames.Find(mResolver, AContext.Tree, AContext.RelativePath) do
  begin
    if Reported(mName.Range.StartPos) then
    begin
      Continue;
    end;
    // Typ aus einem Package der IDE, dessen Unit im uses steht (TFoo.Create).
    if (mName.Code = '') and IdeDeclares(AContext.IdeTypes, TArray<string>.Create(mName.Name), mUsed,
      AContext.Namespaces) then
    begin
      Continue;
    end;
    if mName.Code <> '' then
    begin
      AReport.Add(mName.Range, TUnresolvedNames.Describe(mName), TRuleConfidence.Medium);
    end
    else if mName.Suggestion <> '' then
    begin
      AReport.Add(mName.Range, cTexts[TUnresolvedText.UndeclaredMeant].Fmt(
        [mName.Name, mName.Suggestion]), TRuleConfidence.Medium);
    end
    else
    begin
      AReport.Add(mName.Range, cTexts[TUnresolvedText.Undeclared].Fmt([mName.Name]), TRuleConfidence.Medium);
    end;
  end;
end;

end.
