unit Atlas.IDE.Rules.RuleEditor.Hosting.Conflict.Tests;

// Hinweis „Widerspruch mit einer Einstellung“ im Regel-Editor (#2612): erscheint unter der Beschreibung der
// markierten Regel, „setzen“ gleicht die Option an (gleich der Vorgabe: Option entfällt), „Ignorieren“ blendet ihn aus
// und meldet den Widerspruch dem Besitzer; ohne Finder gibt es nie einen Hinweis.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Hosting.Editor;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesConflictBarTests = class
  private
    FLanguage: TAtlasLanguage;
    FEditor: TAtlasRulesEditor;
    FPlacement: string;
    FIgnored: string;
    function SettingConflict(const ARuleId: string): TAtlasRuleConflict;
    procedure SetValueClicked(Sender: TObject; const AConflict: TAtlasRuleConflict);
    procedure IgnoreClicked(Sender: TObject; const AConflict: TAtlasRuleConflict);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure NoFinderNoBar;
    [Test]
    procedure BarShowsConflictOfSelectedRuleOnly;
    [Test]
    procedure BarStandsBetweenDescriptionAndSeverity;
    [Test]
    procedure SetValueWritesOptionAndHidesBar;
    [Test]
    procedure SetValueOfDefaultRemovesOption;
    [Test]
    procedure IgnoreHidesBarAndReports;
    [Test]
    procedure SetRuleOptionNeedsTheRule;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Vcl.Forms,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.RuleEditor.Internals.Conflicts,
  Atlas.IDE.Rules.RuleEditor.Hosting.Conflict;

const
  cCatalogText =
    '{"rules": [' +
    '{"id": "method-order", "name": "Reihenfolge der Rümpfe", "category": "style", "severity": "hint",' +
    ' "group": "style", "description": "Rümpfe stehen in der gewählten Ordnung",' +
    ' "options": [{"name": "placement", "type": "string", "default": "grouped"}]},' +
    '{"id": "magic-number", "name": "Magische Zahl", "category": "code-smell", "severity": "hint",' +
    ' "group": "style", "description": "Zahl ohne Namen", "options": []}]}';
  cDeclared = '{"method-order":{"placement":"declaration"}}';

/// <summary>Editor mit dem Katalog und den Regeln ARules auf dem Formular AHost.</summary>
function NewEditor(AHost: TForm; ACatalog: TJSONValue; const ARules: string): TAtlasRulesEditor;
begin
  Result := TAtlasRulesEditor.Create(AHost);
  Result.Table := TAtlasRuleTableProvider.Create;
  Result.Parent := AHost;
  Result.Width := 700;
  Result.FixedGroup := 'style';
  Result.SetRules(ACatalog, ARules, '');
  Result.HandleNeeded;
end;

{ TAtlasRulesConflictBarTests }

procedure TAtlasRulesConflictBarTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FPlacement := 'alphabetical';
  FIgnored := '';
  FEditor := nil;
end;

procedure TAtlasRulesConflictBarTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
  FEditor := nil;
  FPlacement := '';
  FIgnored := '';
end;

function TAtlasRulesConflictBarTests.SettingConflict(const ARuleId: string): TAtlasRuleConflict;
var
  mRow: TAtlasRuleRow;
begin
  Result := Default(TAtlasRuleConflict);
  for mRow in FEditor.Rows do
  begin
    if SameText(mRow.Id, ARuleId) then
    begin
      Result := TAtlasRuleConflicts.Find(mRow,
        function(const AKey: string; out AText: string): Boolean
        begin
          AText := FPlacement;
          Result := True;
        end, nil);
    end;
  end;
end;

procedure TAtlasRulesConflictBarTests.SetValueClicked(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  FEditor.SetRuleOption(AConflict.RuleId, AConflict.Option, AConflict.SuggestedJson);
end;

procedure TAtlasRulesConflictBarTests.IgnoreClicked(Sender: TObject; const AConflict: TAtlasRuleConflict);
begin
  FIgnored := AConflict.Id;
end;

procedure TAtlasRulesConflictBarTests.NoFinderNoBar;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    Assert.IsFalse(FEditor.ConflictBar.Visible, 'ohne Auswahl');
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    Assert.IsFalse(FEditor.ConflictBar.Visible, 'ohne Finder kein Hinweis');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.BarShowsConflictOfSelectedRuleOnly;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    FEditor.ConflictBar.Finder := SettingConflict;
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    Assert.IsTrue(FEditor.ConflictBar.Visible, 'Widerspruch der Regel');
    Assert.AreEqual('Widerspruch mit einer Einstellung', FEditor.ConflictBar.TitleLabel.Caption);
    Assert.AreEqual('Regel: placement = declaration', FEditor.ConflictBar.RuleLine.Caption);
    Assert.AreEqual('Editor › Methodenrümpfe ordnen: alphabetisch', FEditor.ConflictBar.SettingLine.Caption);
    Assert.IsTrue(FEditor.ConflictBar.ConsequenceLabel.Caption <> '', 'Folge');
    Assert.AreEqual('placement = alphabetical setzen', FEditor.ConflictBar.SetButton.Caption);
    Assert.AreEqual('Ignorieren', FEditor.ConflictBar.IgnoreButton.Caption);
    Assert.IsTrue(FEditor.SelectRule('magic-number'));
    Assert.IsFalse(FEditor.ConflictBar.Visible, 'andere Regel ohne Widerspruch');
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    Assert.IsTrue(FEditor.ConflictBar.Visible, 'wieder da');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.BarStandsBetweenDescriptionAndSeverity;
var
  mHost: TForm;
  mCatalog: TJSONValue;
  mBar: TAtlasRulesConflictBar;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    FEditor.ConflictBar.Finder := SettingConflict;
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    mBar := FEditor.ConflictBar;
    Assert.IsTrue(FEditor.DescriptionLabel.Top + FEditor.DescriptionLabel.Height <= mBar.Top, 'unter der Beschreibung');
    Assert.IsTrue(mBar.Top + mBar.Height <= FEditor.SeverityChoice.Parent.Top, 'über dem Schweregrad');
    Assert.IsTrue(mBar.Height > FEditor.ConflictBar.SetButton.Height, 'Zeilen und Knöpfe haben Platz');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.SetValueWritesOptionAndHidesBar;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    FEditor.ConflictBar.Finder := SettingConflict;
    FEditor.ConflictBar.OnSetValue := SetValueClicked;
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    FEditor.ConflictBar.SetButton.Click;
    Assert.AreEqual('{"method-order":{"placement":"alphabetical"}}', FEditor.RulesJson, 'Option angeglichen');
    Assert.IsFalse(FEditor.ConflictBar.Visible, 'kein Widerspruch mehr');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.SetValueOfDefaultRemovesOption;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    // Steht die Einstellung auf der Vorgabe der Regel, entfällt die Option statt den Wert zu wiederholen.
    FPlacement := 'grouped';
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    FEditor.ConflictBar.Finder := SettingConflict;
    FEditor.ConflictBar.OnSetValue := SetValueClicked;
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    Assert.IsTrue(FEditor.ConflictBar.Visible);
    FEditor.ConflictBar.SetButton.Click;
    Assert.AreEqual('', FEditor.RulesJson, 'Option entfernt');
    Assert.IsFalse(FEditor.ConflictBar.Visible);
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.IgnoreHidesBarAndReports;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, cDeclared);
    FEditor.ConflictBar.Finder := SettingConflict;
    FEditor.ConflictBar.OnIgnore := IgnoreClicked;
    Assert.IsTrue(FEditor.SelectRule('method-order'));
    FEditor.ConflictBar.IgnoreButton.Click;
    Assert.AreEqual('method-order.placement', FIgnored, 'Schlüssel des Widerspruchs');
    Assert.IsFalse(FEditor.ConflictBar.Visible, 'ausgeblendet');
    Assert.AreEqual(cDeclared, FEditor.RulesJson, 'die Regeln bleiben, wie sie sind');
    Assert.IsTrue(FEditor.SeverityChoice.Parent.Top > FEditor.DescriptionLabel.Top, 'Reihenfolge ohne Hinweis');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

procedure TAtlasRulesConflictBarTests.SetRuleOptionNeedsTheRule;
var
  mHost: TForm;
  mCatalog: TJSONValue;
begin
  mCatalog := TJSONObject.ParseJSONValue(cCatalogText);
  mHost := TForm.CreateNew(nil);
  try
    FEditor := NewEditor(mHost, mCatalog, '');
    Assert.IsFalse(FEditor.SetRuleOption('gibt-es-nicht', 'placement', '"declaration"'), 'unbekannte Regel');
    Assert.AreEqual('', FEditor.RulesJson);
    Assert.IsTrue(FEditor.SetRuleOption('method-order', 'placement', '"declaration"'), 'ohne Markierung');
    Assert.AreEqual(cDeclared, FEditor.RulesJson);
    Assert.IsTrue(FEditor.SetRuleOption('method-order', 'placement', '"grouped"'), 'Vorgabe');
    Assert.AreEqual('', FEditor.RulesJson, 'Vorgabe entfernt die Option');
  finally
    mHost.Free;
    mCatalog.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesConflictBarTests);

end.
