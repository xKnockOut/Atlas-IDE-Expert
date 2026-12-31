unit Atlas.IDE.Rules.RuleEditor.Internals.Conflicts.Tests;

// Tests der Tabelle bekannter Widersprüche zwischen Regeloptionen und Einstellungen (#2612): method-order.placement
// ↔ editor.methodPlacement, Vorgabewerte, abgeschaltete Seiten, ignorierte Widersprüche.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRuleConflictsTests = class
  public
    [Test]
    procedure OptionAndSettingDifferIsConflict;
    [Test]
    procedure DefaultOfOptionCounts;
    [Test]
    procedure SameValueIsNoConflict;
    [Test]
    procedure SwitchedOffSideIsNoConflict;
    [Test]
    procedure DisabledRuleIsNoConflict;
    [Test]
    procedure IgnoredConflictIsSkipped;
    [Test]
    procedure OtherRuleOrMissingInputIsNoConflict;
    [Test]
    procedure TextsNameTheSettingAndTheConsequence;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Internals.Conflicts;

const
  cRule = 'method-order';
  cOption = 'placement';
  cKey = 'editor.methodPlacement';
  cGroupedJson = '"grouped"';

/// <summary>Zeile der Regel method-order mit der Option placement: Vorgabe "grouped", eingestellt AValueJson.</summary>
function MethodOrder(const AValueJson, ASeverity: string): TAtlasRuleRow;
var
  mOption: TAtlasRuleOption;
begin
  Result := Default(TAtlasRuleRow);
  Result.Id := cRule;
  Result.DefaultSeverity := 'hint';
  Result.Severity := ASeverity;
  mOption := Default(TAtlasRuleOption);
  mOption.Name := cOption;
  mOption.Kind := 'string';
  mOption.DefaultJson := cGroupedJson;
  mOption.ValueJson := AValueJson;
  Result.Options := TArray<TAtlasRuleOption>.Create(mOption);
end;

/// <summary>Leser: Die Einstellung editor.methodPlacement hat den Wert AValue.</summary>
function PlacementIs(const AValue: string): TAtlasRuleSettingReader;
begin
  Result := function(const AKey: string; out AText: string): Boolean
    begin
      AText := AValue;
      Result := SameText(AKey, cKey);
    end;
end;

/// <summary>Prüfung der Zeile ARow gegen die Einstellung APlacement; nichts ignoriert.</summary>
function Check(const ARow: TAtlasRuleRow; const APlacement: string): TAtlasRuleConflict;
begin
  Result := TAtlasRuleConflicts.Find(ARow, PlacementIs(APlacement), nil);
end;

{ TAtlasRuleConflictsTests }

procedure TAtlasRuleConflictsTests.OptionAndSettingDifferIsConflict;
var
  mConflict: TAtlasRuleConflict;
begin
  mConflict := Check(MethodOrder('"declaration"', ''), 'alphabetical');
  Assert.IsTrue(mConflict.Present, 'Widerspruch');
  Assert.AreEqual('method-order.placement', mConflict.Id);
  Assert.AreEqual(cRule, mConflict.RuleId);
  Assert.AreEqual(cOption, mConflict.Option);
  Assert.AreEqual('declaration', mConflict.RuleValue);
  Assert.AreEqual('alphabetical', mConflict.SuggestedText);
  Assert.AreEqual('"alphabetical"', mConflict.SuggestedJson, 'Wert als JSON für „setzen“');
end;

procedure TAtlasRuleConflictsTests.DefaultOfOptionCounts;
var
  mConflict: TAtlasRuleConflict;
begin
  // Ohne eingestellten Wert gilt die Vorgabe der Regel (grouped).
  mConflict := Check(MethodOrder('', ''), 'declaration');
  Assert.IsTrue(mConflict.Present, 'Vorgabe gegen Einstellung');
  Assert.AreEqual('grouped', mConflict.RuleValue);
  Assert.IsFalse(Check(MethodOrder('', ''), 'grouped').Present, 'Vorgabe gleich Einstellung');
end;

procedure TAtlasRuleConflictsTests.SameValueIsNoConflict;
begin
  Assert.IsFalse(Check(MethodOrder('"alphabetical"', ''), 'alphabetical').Present, 'gleich');
  Assert.IsFalse(Check(MethodOrder('"Alphabetical"', ''), 'alphabetical').Present, 'ohne Groß-/Kleinschreibung');
end;

procedure TAtlasRuleConflictsTests.SwitchedOffSideIsNoConflict;
begin
  // off bei der Regel: Sie meldet nichts zur Ordnung; off bei der Einstellung: Atlas ordnet nicht selbst.
  Assert.IsFalse(Check(MethodOrder('"off"', ''), 'alphabetical').Present, 'Option off');
  Assert.IsFalse(Check(MethodOrder('"declaration"', ''), 'off').Present, 'Einstellung off');
  Assert.IsFalse(Check(MethodOrder('"declaration"', ''), '').Present, 'Einstellung leer');
end;

procedure TAtlasRuleConflictsTests.DisabledRuleIsNoConflict;
begin
  Assert.IsFalse(Check(MethodOrder('"declaration"', 'off'), 'alphabetical').Present, 'Regel aus');
  Assert.IsTrue(Check(MethodOrder('"declaration"', 'warning'), 'alphabetical').Present, 'Regel an');
end;

procedure TAtlasRuleConflictsTests.IgnoredConflictIsSkipped;
var
  mRow: TAtlasRuleRow;
  mAsked: string;
  mConflict: TAtlasRuleConflict;
begin
  mRow := MethodOrder('"declaration"', '');
  mAsked := '';
  mConflict := TAtlasRuleConflicts.Find(mRow, PlacementIs('alphabetical'),
    function(const AId: string): Boolean
    begin
      mAsked := AId;
      Result := True;
    end);
  Assert.IsFalse(mConflict.Present, 'ignoriert');
  Assert.AreEqual('method-order.placement', mAsked, 'gefragt wird nach dem Schlüssel des Eintrags');
  mConflict := TAtlasRuleConflicts.Find(mRow, PlacementIs('alphabetical'),
    function(const AId: string): Boolean
    begin
      Result := SameText(AId, 'anderer.eintrag');
    end);
  Assert.IsTrue(mConflict.Present, 'ein anderer ignorierter Eintrag zählt nicht');
end;

procedure TAtlasRuleConflictsTests.OtherRuleOrMissingInputIsNoConflict;
var
  mRow: TAtlasRuleRow;
begin
  mRow := MethodOrder('"declaration"', '');
  mRow.Id := 'magic-number';
  Assert.IsFalse(Check(mRow, 'alphabetical').Present, 'andere Regel');
  mRow := MethodOrder('"declaration"', '');
  mRow.Options[0].Name := 'anderes';
  Assert.IsFalse(Check(mRow, 'alphabetical').Present, 'Option fehlt');
  mRow.Options := nil;
  Assert.IsFalse(Check(mRow, 'alphabetical').Present, 'keine Optionen');
  Assert.IsFalse(TAtlasRuleConflicts.Find(MethodOrder('"declaration"', ''), nil, nil).Present, 'ohne Leser');
  Assert.IsFalse(TAtlasRuleConflicts.Find(MethodOrder('"declaration"', ''),
    function(const AKey: string; out AText: string): Boolean
    begin
      AText := '';
      Result := False;
    end, nil).Present, 'Einstellung unbekannt');
end;

procedure TAtlasRuleConflictsTests.TextsNameTheSettingAndTheConsequence;
var
  mConflict: TAtlasRuleConflict;
begin
  mConflict := Check(MethodOrder('"declaration"', ''), 'alphabetical');
  Assert.IsTrue(mConflict.SettingCaption <> '', 'Einstellung benannt');
  Assert.IsTrue(mConflict.SettingValue <> '', 'Wert der Einstellung');
  Assert.IsTrue(mConflict.Consequence <> '', 'Folge');
  mConflict := Check(MethodOrder('"declaration"', ''), 'unbekannt');
  Assert.AreEqual('unbekannt', mConflict.SettingValue, 'unbekannter Wert unverändert');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRuleConflictsTests);

end.
