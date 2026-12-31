/// <summary>Regel trivial-accessor: Getter oder Setter, der nur ein Feld liest oder setzt.</summary>
/// <remarks>
/// Triviale Zugriffsmethode (#717):
///   trivial-accessor  Getter, der nur ein Feld liefert, bzw. Setter, der nur
///                     ein Feld setzt (mit refactoring.inlineAccessorEquality-
///                     Check auch mit Gleichheitsprüfung). Die Property könnte
///                     direkt auf das Feld zeigen. Hinweis, nur mit
///                     refactoring.inlineAccessorDiagnostic (Vorgabe aus) und
///                     refactoring.inlineAccessor. Keine Korrektur in der
///                     Regel: Ob die Methode anderswo aufgerufen wird, klärt
///                     erst die Code-Aktion „Zugriffsmethode durch Feld
///                     ersetzen“ an derselben Stelle über die Referenzsuche.
///
/// Erkennung liefert TInlineAccessor (Atlas.Common.Semantics.InlineAccessor).
/// </remarks>
unit Rules.Internals.Builtin.TrivialAccessor;

interface

uses
  System.SysUtils,
  Rules.Contract,
  Rules.Internals.Registry;

type
  TTrivialAccessorRule = class(TInterfacedObject, IRule)
  public
    /// <inheritdoc/>
    function Descriptor: TRuleDescriptor;
    /// <inheritdoc/>
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

/// <summary>Trägt die Regel TTrivialAccessorRule in ARegistry ein.</summary>
procedure RegisterTrivialAccessorRules(const ARegistry: TRuleRegistry);

implementation

uses
  Atlas.Common.Severity.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Semantics.InlineAccessor,
  Atlas.Common.Localization.Texts,
  Rules.Internals.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TTrivialAccessorText = (Title, Setter, Getter);

const
  cTexts: array[TTrivialAccessorText] of TAtlasText = (
    (De: 'Zugriffsmethode liest bzw. setzt nur ein Feld'; En: 'Access method only reads or sets a field'),
    (De: '%s setzt nur %s: Die Property kann direkt auf das Feld zeigen (Glühbirne „Zugriffsmethode durch Feld ' +
      'ersetzen“).';
     En: '%s only sets %s: the property can point directly to the field (light bulb “Replace accessor with field”).'),
    (De: '%s liefert nur %s: Die Property kann direkt auf das Feld zeigen (Glühbirne „Zugriffsmethode durch Feld ' +
      'ersetzen“).';
     En: '%s only returns %s: the property can point directly to the field (light bulb “Replace accessor with ' +
      'field”).'));

{$SCOPEDENUMS OFF}

{ TTrivialAccessorRule }

function TTrivialAccessorRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('trivial-accessor', TRuleSeverity.Hint,
    cTexts[TTrivialAccessorText.Title].Text);
end;

procedure TTrivialAccessorRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mOptions: TInlineAccessorOptions;
  mInterfaces: TInterfaceDeclares;
  mDecl: TSyntaxNode;
  mLayout: TClassLayout;
  mAccessor: TTrivialAccessor;
  mVerb: TTrivialAccessorText;
begin
  if (AContext.Tree = nil) or not AContext.InlineAccessorDiagnostic then
  begin
    Exit;
  end;
  mOptions := TInlineAccessorOptions.Default;
  mOptions.EqualityCheck := not AContext.NoAccessorEqualityCheck;
  mInterfaces := TInlineAccessor.IndexInterfaces(AContext.Index);
  for mDecl in TClassLayout.AllDecls(AContext.Tree) do
  begin
    mLayout := TClassLayout.Read(AContext.Tree, AContext.Text, mDecl);
    try
      for mAccessor in TInlineAccessor.InClass(mLayout, mOptions, mInterfaces) do
      begin
        mVerb := TTrivialAccessorText.Setter;
        if mAccessor.IsGetter then
        begin
          mVerb := TTrivialAccessorText.Getter;
        end;
        // Mittel: Aufrufe in anderen Units sieht die Regel nicht.
        AReport.Add(mAccessor.NameRange, cTexts[mVerb].Fmt([mAccessor.Name, mAccessor.Field]), TRuleConfidence.Medium);
      end;
    finally
      mLayout.Free;
    end;
  end;
end;

procedure RegisterTrivialAccessorRules(const ARegistry: TRuleRegistry);
begin
  ARegistry.Register(TTrivialAccessorRule.Create);
end;

initialization
  TAtlasTextTables.Add('Rules.Internals.Builtin.TrivialAccessor', cTexts);

end.
