unit Rules.Builtin.Testing.AssertPass;

// Regel aus Rules.Builtin.Testing (#3321); angemeldet wird sie dort:
//   dunitx-assert-pass  Assert.Pass in einer Unit, die DUnitX.TestFramework einbindet (Testmethoden und ihre
//                       Hilfsroutinen): Assert.Pass beendet den Test über eine Ausnahme, deren Objekt und Meldung der
//                       Leckmonitor von DUnitX (DUnitX.MemoryLeakMonitor.FastMM4/5) als Leck des Tests zählt. Eine
//                       echte Prüfung schreiben oder den Test abtrennen ([Ignore('...')] oder eigene Kategorie);
//                       „übersprungen, weil ein Werkzeug fehlt“ geht mit Exit. Keine Korrektur: Was an die Stelle
//                       gehört, entscheidet der Mensch. Still in Units ohne DUnitX.TestFramework (dort ist
//                       Assert.Pass etwas anderes) und in Kommentaren und Zeichenketten.

interface

uses
  Rules.Contract;

const
  cDUnitXAssertPassRuleId = 'dunitx-assert-pass';

type
  TDUnitXAssertPassRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.SyntaxNodes,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Findings.Contract,
  Rules.Trees;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Befundmeldungen in beiden Sprachen (#1458).</summary>
  TAssertPassText = (Title, Leak);

const
  cTexts: array[TAssertPassText] of TAtlasText = (
    (De: 'Assert.Pass verfälscht die Leckmessung'; En: 'Assert.Pass distorts the leak measurement'),
    (De: 'Assert.Pass beendet den Test über eine Ausnahme, die der Leckmonitor als Leck zählt. Eine echte Prüfung ' +
      'schreiben oder den Test abtrennen ([Ignore(...)] oder eigene Kategorie); Exit beendet ihn ohne Ausnahme.';
     En: 'Assert.Pass ends the test with an exception that the leak monitor counts as a leak. Write a real check or ' +
      'separate the test ([Ignore(...)] or its own category); Exit ends it without an exception.'));

{$SCOPEDENUMS OFF}

const
  cFramework = 'DUnitX.TestFramework';

/// <summary>Bindet die Unit DUnitX.TestFramework ein?</summary>
function UsesFramework(const AContext: TRuleContext): Boolean;
var
  mReference: TUsesReference;
begin
  Result := False;
  for mReference in TPascalUses.References(AContext.Tree.Tokens) do
  begin
    if SameText(mReference.Name, cFramework) then
    begin
      Exit(True);
    end;
  end;
end;

{ TDUnitXAssertPassRule }

function TDUnitXAssertPassRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(cDUnitXAssertPassRuleId, TRuleSeverity.Hint, cTexts[TAssertPassText.Title].Text);
end;

procedure TDUnitXAssertPassRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mAccess, mTarget: TSyntaxNode;
begin
  if (AContext.Tree = nil) or (AContext.Tree.Root = nil) or not ContainsText(AContext.Text, 'Assert.Pass') or
    not UsesFramework(AContext) then
  begin
    Exit;
  end;
  for mAccess in TSyntaxNodes.OfKind(AContext.Tree.Root, TSyntaxKind.MemberAccess) do
  begin
    mTarget := nil;
    if (mAccess.ChildCount > 0) and SameText(mAccess.Name, 'Pass') then
    begin
      mTarget := mAccess[0];
    end;
    if (mTarget <> nil) and (mTarget.Kind = TSyntaxKind.Identifier) and SameText(mTarget.Name, 'Assert') then
    begin
      AReport.Add(TTextRange.Create(mAccess.StartPos, mAccess.EndPos), cTexts[TAssertPassText.Leak].Text,
        TRuleConfidence.High);
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Rules.Builtin.Testing.AssertPass', cTexts);

end.
