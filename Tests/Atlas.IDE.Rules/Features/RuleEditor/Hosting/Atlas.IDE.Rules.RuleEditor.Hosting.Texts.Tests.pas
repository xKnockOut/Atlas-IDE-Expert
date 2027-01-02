/// <summary>Texte des Regel-Editors: jede Id in beiden Sprachen, Platzhalter gefüllt.</summary>
unit Atlas.IDE.Rules.RuleEditor.Hosting.Texts.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Prüft die Texttabelle TAtlasRulesEditorStrings.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesEditorStringsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Merkt sich die Sprache.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Kein Text fehlt, und deutscher und englischer Text haben dieselben Platzhalter.</summary>
    [Test]
    procedure EveryTextExistsInBothLanguages;
    /// <summary>Der Konflikt nennt Regel und Wert in dieser Reihenfolge, die Überdeckung die andere Regel.</summary>
    [Test]
    procedure PlaceholdersTakeRuleAndValue;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Rules.RuleEditor.Hosting.Texts;

{ TAtlasRulesEditorStringsTests }

procedure TAtlasRulesEditorStringsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
end;

procedure TAtlasRulesEditorStringsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasRulesEditorStringsTests.EveryTextExistsInBothLanguages;
var
  mId: TAtlasRulesEditorTextId;
  mGerman: string;
begin
  for mId := Low(TAtlasRulesEditorTextId) to High(TAtlasRulesEditorTextId) do
  begin
    TAtlasStrings.Language := TAtlasLanguage.German;
    mGerman := TAtlasRulesEditorStrings.Text(mId);
    TAtlasStrings.Language := TAtlasLanguage.English;
    AssertTextPair(mGerman, TAtlasRulesEditorStrings.Text(mId), Ord(mId));
  end;
end;

procedure TAtlasRulesEditorStringsTests.PlaceholdersTakeRuleAndValue;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  Assert.AreEqual('Regeln der Gruppe „Style“ prüfen',
    TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesGroupMaster, ['Style']));
  Assert.AreEqual('Regel: unused-unit = error',
    TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesConflictRule, ['unused-unit', 'error']));
  TAtlasStrings.Language := TAtlasLanguage.English;
  Assert.AreEqual('Check the rules of group "Style"',
    TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesGroupMaster, ['Style']));
  Assert.AreEqual('Overridden by naming: while that rule is on, this one reports nothing.',
    TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesOverriddenBy, ['naming']));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesEditorStringsTests);

end.
