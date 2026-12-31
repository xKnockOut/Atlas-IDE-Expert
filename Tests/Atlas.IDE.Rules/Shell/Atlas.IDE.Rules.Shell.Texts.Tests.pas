unit Atlas.IDE.Rules.Shell.Texts.Tests;

// Texte des Moduls Prüfregeln (#1455, #3093), je Feature eine Tabelle: jede Id in beiden Sprachen, gleiche
// Platzhalter, und jede Tabelle folgt der Sprache von Base.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasRulesTextsTests = class
  public
    [Test]
    procedure EveryTextExistsInBothLanguages;
    [Test]
    procedure FollowsLanguageOfBase;
    /// <summary>Name der Modulseite unter Optionen › Atlas › Module folgt der Sprache (#3569).</summary>
    [Test]
    procedure ModuleNameFollowsLanguage;
    /// <summary>Fmt der Fenster-Tabellen (Sammelkorrektur, Eigenschaftsregeln, Freigabe-Marke, Regel-Editor,
    /// Fehlalarm) setzt die Werte in den Text der Sprache von Base ein, auch %s und %d gemischt.</summary>
    [Test]
    procedure FormattedTextsFollowLanguage;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.Strings.Tests,
  Atlas.IDE.Rules.Shell.Texts,
  Atlas.IDE.Rules.Baseline.Internals.Texts,
  Atlas.IDE.Rules.Baseline.Internals.UpdateTexts,
  Atlas.IDE.Rules.BulkFix.Internals.Texts,
  Atlas.IDE.Rules.BulkFix.Hosting.Texts,
  Atlas.IDE.Rules.CustomRule.Internals.Texts,
  Atlas.IDE.Rules.DfmRules.Hosting.Texts,
  Atlas.IDE.Rules.FalseAlarm.Hosting.Texts,
  Atlas.IDE.Rules.Ownership.Hosting.Texts,
  Atlas.IDE.Rules.RulePreview.Internals.Texts,
  Atlas.IDE.Rules.RulePreview.Hosting.Texts,
  Atlas.IDE.Rules.RuleFromExample.Internals.Texts,
  Atlas.IDE.Rules.RuleFromExample.Hosting.Texts,
  Atlas.IDE.Rules.RuleEditor.Internals.Texts,
  Atlas.IDE.Rules.RuleEditor.Hosting.Texts;

/// <summary>Texttabellen von Shell, Baseline, Sammelkorrektur und Vorschau.</summary>
function FirstTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 4);
  Result[0] := TextTable('Shell', Ord(High(TAtlasRulesShellTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId(AIndex));
    end);
  Result[1] := TextTable('Baseline', Ord(High(TAtlasRulesBaselineTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesBaselineStrings.Text(TAtlasRulesBaselineTextId(AIndex));
    end);
  Result[2] := TextTable('BulkFix', Ord(High(TAtlasRulesBulkFixTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesBulkFixStrings.Text(TAtlasRulesBulkFixTextId(AIndex));
    end);
  Result[3] := TextTable('FixPreview', Ord(High(TAtlasRulesFixPreviewTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesFixPreviewStrings.Text(TAtlasRulesFixPreviewTextId(AIndex));
    end);
end;

/// <summary>Texttabellen von eigener Regel, Eigenschaftsregeln, Freigabe-Marke, Regel-Editor und Regel-Vorschau.
/// </summary>
function MoreTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 6);
  Result[0] := TextTable('CustomRule', Ord(High(TAtlasRulesCustomTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesCustomStrings.Text(TAtlasRulesCustomTextId(AIndex));
    end);
  Result[1] := TextTable('DfmRules', Ord(High(TAtlasRulesDfmTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesDfmStrings.Text(TAtlasRulesDfmTextId(AIndex));
    end);
  Result[2] := TextTable('Ownership', Ord(High(TAtlasRulesOwnershipTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesOwnershipStrings.Text(TAtlasRulesOwnershipTextId(AIndex));
    end);
  Result[3] := TextTable('RuleEditor', Ord(High(TAtlasRulesEditorTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId(AIndex));
    end);
  Result[4] := TextTable('RulePreview', Ord(High(TAtlasRulesPreviewTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesPreviewStrings.Text(TAtlasRulesPreviewTextId(AIndex));
    end);
  Result[5] := TextTable('RulePreviewDialog', Ord(High(TAtlasRulesPreviewDialogTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRulesPreviewDialogStrings.Text(TAtlasRulesPreviewDialogTextId(AIndex));
    end);
end;

/// <summary>Texttabellen von „Regel daraus …“ (#2609).</summary>
function FromExampleTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 2);
  Result[0] := TextTable('RuleFromExample', Ord(High(TAtlasRuleFromExampleTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleFromExampleStrings.Text(TAtlasRuleFromExampleTextId(AIndex));
    end);
  Result[1] := TextTable('RuleFromExampleDialog', Ord(High(TAtlasRuleFromExampleDialogTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleFromExampleDialogStrings.Text(TAtlasRuleFromExampleDialogTextId(AIndex));
    end);
end;

/// <summary>Texttabellen der Widersprüche von Regeloptionen mit Einstellungen (#2612) und der Regel-Aktionen am
/// Befund.</summary>
function ConflictTables: TArray<TAtlasTextTable>;
begin
  SetLength(Result, 2);
  Result[1] := TextTable('RuleActions', Ord(High(TAtlasRuleActionTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleActionStrings.Text(TAtlasRuleActionTextId(AIndex));
    end);
  Result[0] := TextTable('RuleConflict', Ord(High(TAtlasRuleConflictTextId)) + 1,
    function(AIndex: Integer): string
    begin
      Result := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId(AIndex));
    end);
end;

/// <summary>Die Texttabellen aller Features des Moduls.</summary>
function Tables: TArray<TAtlasTextTable>;
begin
  Result := FirstTables + MoreTables + FromExampleTables + ConflictTables;
end;

{ TAtlasRulesTextsTests }

procedure TAtlasRulesTextsTests.EveryTextExistsInBothLanguages;
begin
  AssertTablesInBothLanguages(Tables);
end;

procedure TAtlasRulesTextsTests.FollowsLanguageOfBase;
begin
  AssertTablesFollowLanguage(Tables);
end;

procedure TAtlasRulesTextsTests.ModuleNameFollowsLanguage;
begin
  AssertModuleName('Prüfregeln', 'Check rules',
    function: string
    begin
      Result := TAtlasRulesShellStrings.Text(TAtlasRulesShellTextId.ModuleName);
    end);
end;

procedure TAtlasRulesTextsTests.FormattedTextsFollowLanguage;
begin
  AssertInBothLanguages('3 Korrekturen in 2 Dateien gewählt', '3 fixes in 2 files selected',
    function: string
    begin
      Result := TAtlasRulesFixPreviewStrings.Fmt(TAtlasRulesFixPreviewTextId.FixPreviewSelection, [3, 2]);
    end);
  AssertInBothLanguages('Eigenschaftsregeln: 4 Änderungen in 1 Dateien übernommen.',
    'Property rules: 4 changes in 1 files applied.',
    function: string
    begin
      Result := TAtlasRulesDfmStrings.Fmt(TAtlasRulesDfmTextId.DfmRulesDone, [4, 1]);
    end);
  AssertInBothLanguages('frei in Clear, Z. 42', 'freed in Clear, line 42',
    function: string
    begin
      Result := TAtlasRulesOwnershipStrings.Fmt(TAtlasRulesOwnershipTextId.OwnershipFreedIn, ['Clear', 42]);
    end);
  AssertInBothLanguages('Regel W1001 in Haupt abgeschaltet.', 'Rule W1001 disabled in Haupt.',
    function: string
    begin
      Result := TAtlasRuleActionStrings.Fmt(TAtlasRuleActionTextId.RuleDisabled, ['W1001', 'Haupt']);
    end);
  AssertInBothLanguages('Fehlalarm melden: W1001', 'Report false alarm: W1001',
    function: string
    begin
      Result := TAtlasRulesFalseAlarmDialogStrings.Fmt(TAtlasRulesFalseAlarmDialogTextId.Title, ['W1001']);
    end);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasRulesTextsTests);

end.
