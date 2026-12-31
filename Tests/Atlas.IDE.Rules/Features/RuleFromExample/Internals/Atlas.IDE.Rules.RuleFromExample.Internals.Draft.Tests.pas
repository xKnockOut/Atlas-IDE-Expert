unit Atlas.IDE.Rules.RuleFromExample.Internals.Draft.Tests;

// Tests für den Entwurf von „Regel daraus …“ (#2609): Entwurf aus dem Vorschlag des Servers, Eintrag der Liste und
// Probe-Eintrag als JSON, Eintragen in die vorhandenen Regeln (Einträge, Schlüssel und Schweregrad bleiben, eine
// abgeschaltete Regel wird eingeschaltet).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleDraftsTests = class
  public
    [Test]
    procedure SymbolDraftTakesNameKindAndFirstArgument;
    [Test]
    procedure SymbolWithoutFirstArgumentIsNotRestricted;
    [Test]
    procedure UsesDraftTakesNamespaceAsLayer;
    [Test]
    procedure RuleFollowsKind;
    [Test]
    procedure SplitListTrimsAndSkipsEmptyParts;
    [Test]
    procedure SymbolNeedsName;
    [Test]
    procedure LayerNeedsOneNamespaceAndAUnit;
    [Test]
    procedure SymbolItemHasAllFields;
    [Test]
    procedure SymbolItemOmitsEmptyFields;
    [Test]
    procedure SymbolItemKeepsExclusionsInUnits;
    [Test]
    procedure LayerItemDeniesUnitsInNamespace;
    [Test]
    procedure ProbeEntryHoldsOnlyTheDraft;
    [Test]
    procedure MergeCreatesRuleInEmptyRules;
    [Test]
    procedure MergeAppendsAndKeepsExistingEntriesAndKeys;
    [Test]
    procedure MergeEnablesDisabledRule;
    [Test]
    procedure MergeEnablesRuleGivenAsText;
    [Test]
    procedure MergeKeepsSeverityOfEnabledRule;
    [Test]
    procedure MergeAppendsLayerToForbiddenUses;
    [Test]
    procedure MergeRefusesUnusableDraft;
    [Test]
    procedure MergeReplacesListThatIsNoArray;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Rules.RuleFromExample.Contract,
  Atlas.IDE.Rules.RuleFromExample.Internals.Draft,
  Atlas.IDE.Rules.RuleFromExample.TestSupport;

function QueueExample: TAtlasRuleExample;
begin
  Result := Default(TAtlasRuleExample);
  Result.Kind := TAtlasRuleExampleKind.Symbol;
  Result.Name := 'System.Classes.TThread.Queue';
  Result.Written := 'TThread.Queue';
  Result.SymbolKind := 'routine';
  Result.FirstArgument := 'nil';
  Result.Overloads := 1;
end;

/// <summary>Wert unter APath im JSON-Text AJson ("a.b" ist b in a) als JSON-Text; '' ohne.</summary>
function ValueAt(const AJson, APath: string): string;
var
  mRoot, mValue: TJSONValue;
  mPart: string;
begin
  Result := '';
  mRoot := TJSONObject.ParseJSONValue(AJson);
  try
    mValue := mRoot;
    for mPart in APath.Split(['.']) do
    begin
      if not (mValue is TJSONObject) then
      begin
        Exit;
      end;
      mValue := TJSONObject(mValue).GetValue(mPart);
    end;
    if mValue <> nil then
    begin
      Result := mValue.ToJSON([]);
    end;
  finally
    mRoot.Free;
  end;
end;

procedure TAtlasRuleDraftsTests.SymbolDraftTakesNameKindAndFirstArgument;
var
  mDraft: TAtlasRuleDraft;
begin
  mDraft := TAtlasRuleDrafts.FromExample(QueueExample, 'Demo.UI.*');
  Assert.AreEqual('System.Classes.TThread.Queue', mDraft.Name);
  Assert.AreEqual('routine', mDraft.SymbolKind);
  Assert.IsTrue(mDraft.OnlyWithArgument, 'erstes Argument aus dem Beispiel');
  Assert.AreEqual('nil', mDraft.FirstArgument);
  Assert.AreEqual('warning', mDraft.Severity);
  Assert.AreEqual('', mDraft.Units, 'ein Symbol gilt zunächst überall');
end;

procedure TAtlasRuleDraftsTests.SymbolWithoutFirstArgumentIsNotRestricted;
var
  mExample: TAtlasRuleExample;
  mDraft: TAtlasRuleDraft;
begin
  mExample := QueueExample;
  mExample.FirstArgument := '';
  mDraft := TAtlasRuleDrafts.FromExample(mExample, 'Demo.UI.*');
  Assert.IsFalse(mDraft.OnlyWithArgument);
end;

procedure TAtlasRuleDraftsTests.UsesDraftTakesNamespaceAsLayer;
var
  mExample: TAtlasRuleExample;
  mDraft: TAtlasRuleDraft;
begin
  mExample := Default(TAtlasRuleExample);
  mExample.Kind := TAtlasRuleExampleKind.UsedUnit;
  mExample.Name := 'Vcl.Dialogs';
  mDraft := TAtlasRuleDrafts.FromExample(mExample, 'Demo.Core.*');
  Assert.AreEqual('Vcl.Dialogs', mDraft.Name);
  Assert.AreEqual('Demo.Core.*', mDraft.Units, 'Die Schicht gilt in der Unit des Editors');
  Assert.AreEqual('', mDraft.SymbolKind);
end;

procedure TAtlasRuleDraftsTests.RuleFollowsKind;
var
  mSymbol, mLayer: TAtlasRuleDraft;
begin
  mSymbol := SymbolDraft;
  mLayer := UsesDraft;
  Assert.AreEqual('forbidden-symbol', mSymbol.RuleId);
  Assert.AreEqual('forbidden-uses', mLayer.RuleId);
end;

procedure TAtlasRuleDraftsTests.SplitListTrimsAndSkipsEmptyParts;
var
  mParts: TArray<string>;
begin
  mParts := TAtlasRuleDraft.SplitList(' A.* ; !B ,, C ;');
  Assert.AreEqual(3, Integer(Length(mParts)));
  Assert.AreEqual('A.*', mParts[0]);
  Assert.AreEqual('!B', mParts[1]);
  Assert.AreEqual('C', mParts[2]);
  Assert.AreEqual(0, Integer(Length(TAtlasRuleDraft.SplitList('  '))));
end;

procedure TAtlasRuleDraftsTests.SymbolNeedsName;
var
  mDraft: TAtlasRuleDraft;
begin
  mDraft := SymbolDraft;
  Assert.IsTrue(mDraft.IsUsable);
  mDraft.Name := '  ';
  Assert.IsFalse(mDraft.IsUsable);
  mDraft.Kind := TAtlasRuleExampleKind.None;
  mDraft.Name := 'A';
  Assert.IsFalse(mDraft.IsUsable, 'ohne Art gibt es nichts einzutragen');
end;

procedure TAtlasRuleDraftsTests.LayerNeedsOneNamespaceAndAUnit;
var
  mDraft: TAtlasRuleDraft;
begin
  mDraft := UsesDraft;
  Assert.IsTrue(mDraft.IsUsable);
  mDraft.Units := '';
  Assert.IsFalse(mDraft.IsUsable, 'Namensraum fehlt');
  mDraft.Units := 'A.*; B.*';
  Assert.IsFalse(mDraft.IsUsable, 'eine Schicht gilt für einen Namensraum');
  mDraft.Units := '!A.*';
  Assert.IsFalse(mDraft.IsUsable, 'eine Schicht kennt kein Ausschließen');
  mDraft := UsesDraft;
  mDraft.Name := '';
  Assert.IsFalse(mDraft.IsUsable, 'verbotene Unit fehlt');
end;

procedure TAtlasRuleDraftsTests.SymbolItemHasAllFields;
var
  mJson: string;
begin
  mJson := TAtlasRuleDrafts.ItemJson(SymbolDraft);
  Assert.AreEqual('"System.Classes.TThread.Queue"', ValueAt(mJson, 'name'));
  Assert.AreEqual('"routine"', ValueAt(mJson, 'kind'));
  Assert.AreEqual('["nil"]', ValueAt(mJson, 'firstArgument'));
  Assert.AreEqual('["Demo.UI.*","!Demo.Core.MainThread"]', ValueAt(mJson, 'units'));
  Assert.AreEqual('"Hauptthread-Dienst verwenden"', ValueAt(mJson, 'message'));
  Assert.AreEqual('"TDemoMainThread.Queue"', ValueAt(mJson, 'replacement'));
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'));
end;

procedure TAtlasRuleDraftsTests.SymbolItemOmitsEmptyFields;
var
  mDraft: TAtlasRuleDraft;
  mJson: string;
begin
  mDraft := Default(TAtlasRuleDraft);
  mDraft.Kind := TAtlasRuleExampleKind.Symbol;
  mDraft.Name := 'System.SysUtils.Sleep';
  mDraft.Severity := 'warning';
  mJson := TAtlasRuleDrafts.ItemJson(mDraft);
  Assert.AreEqual('"System.SysUtils.Sleep"', ValueAt(mJson, 'name'));
  Assert.AreEqual('', ValueAt(mJson, 'kind'), 'jede Art: kein kind');
  Assert.AreEqual('', ValueAt(mJson, 'firstArgument'));
  Assert.AreEqual('', ValueAt(mJson, 'units'), 'überall: kein units');
  Assert.AreEqual('', ValueAt(mJson, 'message'));
  Assert.AreEqual('', ValueAt(mJson, 'replacement'));
end;

procedure TAtlasRuleDraftsTests.SymbolItemKeepsExclusionsInUnits;
var
  mDraft: TAtlasRuleDraft;
begin
  mDraft := SymbolDraft;
  mDraft.OnlyWithArgument := False;
  Assert.AreEqual('', ValueAt(TAtlasRuleDrafts.ItemJson(mDraft), 'firstArgument'),
    'Ohne Haken gilt das erste Argument nicht, auch wenn das Feld gefüllt ist');
  Assert.AreEqual('["Demo.UI.*","!Demo.Core.MainThread"]', ValueAt(TAtlasRuleDrafts.ItemJson(mDraft), 'units'));
end;

procedure TAtlasRuleDraftsTests.LayerItemDeniesUnitsInNamespace;
var
  mJson: string;
begin
  mJson := TAtlasRuleDrafts.ItemJson(UsesDraft);
  Assert.AreEqual('"Demo.Core.*"', ValueAt(mJson, 'from'));
  Assert.AreEqual('["Vcl.Dialogs"]', ValueAt(mJson, 'deny'));
  Assert.AreEqual('[]', ValueAt(mJson, 'allow'));
end;

procedure TAtlasRuleDraftsTests.ProbeEntryHoldsOnlyTheDraft;
var
  mJson: string;
begin
  mJson := TAtlasRuleDrafts.ProbeEntry(SymbolDraft);
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'), 'Die Probe schaltet die Regel mit dem Schweregrad ein');
  Assert.IsTrue(mJson.Contains('"symbols":[{'), 'ein Eintrag in symbols');
  Assert.IsFalse(mJson.Contains('"layers"'));
  mJson := TAtlasRuleDrafts.ProbeEntry(UsesDraft);
  Assert.IsTrue(mJson.Contains('"layers":[{'), 'eine Schicht in layers');
end;

procedure TAtlasRuleDraftsTests.MergeCreatesRuleInEmptyRules;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('', SymbolDraft, mPath, mJson));
  Assert.AreEqual('rules.forbidden-symbol', mPath);
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'));
  Assert.IsTrue(mJson.Contains('"System.Classes.TThread.Queue"'));
end;

procedure TAtlasRuleDraftsTests.MergeAppendsAndKeepsExistingEntriesAndKeys;
const
  cRules = '{"forbidden-symbol":{"severity":"hint","symbols":[{"name":"A.B"}],"ignoreTests":true},"unit-length":"warning"}';
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge(cRules, SymbolDraft, mPath, mJson));
  Assert.AreEqual('rules.forbidden-symbol', mPath);
  Assert.AreEqual('"hint"', ValueAt(mJson, 'severity'), 'Der Schweregrad der Regel bleibt');
  Assert.AreEqual('true', ValueAt(mJson, 'ignoreTests'), 'andere Optionen bleiben');
  Assert.IsTrue(mJson.Contains('{"name":"A.B"}'), 'der vorhandene Eintrag bleibt');
  Assert.IsTrue(mJson.Contains('"System.Classes.TThread.Queue"'), 'der neue steht dahinter');
  Assert.IsTrue(mJson.IndexOf('A.B') < mJson.IndexOf('TThread.Queue'));
  Assert.IsFalse(mJson.Contains('unit-length'), 'Der Wert gehört nur zu forbidden-symbol');
end;

procedure TAtlasRuleDraftsTests.MergeEnablesDisabledRule;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-symbol":{"severity":"off","symbols":[]}}', SymbolDraft, mPath,
    mJson));
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'), 'Eine abgeschaltete Regel wird eingeschaltet');
end;

procedure TAtlasRuleDraftsTests.MergeEnablesRuleGivenAsText;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-symbol":"off"}', SymbolDraft, mPath, mJson));
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'));
  Assert.IsTrue(mJson.Contains('"symbols":[{'));
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-symbol":"hint"}', SymbolDraft, mPath, mJson));
  Assert.AreEqual('"hint"', ValueAt(mJson, 'severity'), 'Ein Schweregrad als Text bleibt');
end;

procedure TAtlasRuleDraftsTests.MergeKeepsSeverityOfEnabledRule;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-symbol":{"severity":"warning"}}', SymbolDraft, mPath, mJson));
  Assert.AreEqual('"warning"', ValueAt(mJson, 'severity'));
end;

procedure TAtlasRuleDraftsTests.MergeAppendsLayerToForbiddenUses;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-uses":{"severity":"error","layers":[{"from":"A.*","deny":["B"]}]}}',
    UsesDraft, mPath, mJson));
  Assert.AreEqual('rules.forbidden-uses', mPath);
  Assert.IsTrue(mJson.Contains('"from":"A.*"'));
  Assert.IsTrue(mJson.Contains('"from":"Demo.Core.*"'));
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'));
end;

procedure TAtlasRuleDraftsTests.MergeRefusesUnusableDraft;
var
  mDraft: TAtlasRuleDraft;
  mPath, mJson: string;
begin
  mDraft := SymbolDraft;
  mDraft.Name := '';
  Assert.IsFalse(TAtlasRuleDrafts.Merge('', mDraft, mPath, mJson));
  Assert.AreEqual('', mPath);
  Assert.AreEqual('', mJson);
end;

procedure TAtlasRuleDraftsTests.MergeReplacesListThatIsNoArray;
var
  mPath, mJson: string;
begin
  Assert.IsTrue(TAtlasRuleDrafts.Merge('{"forbidden-symbol":{"symbols":"kaputt"}}', SymbolDraft, mPath, mJson));
  Assert.IsTrue(mJson.Contains('"symbols":[{'), 'Eine Liste, die keine ist, ersetzt der Entwurf');
  Assert.AreEqual('"error"', ValueAt(mJson, 'severity'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleDraftsTests);

end.
