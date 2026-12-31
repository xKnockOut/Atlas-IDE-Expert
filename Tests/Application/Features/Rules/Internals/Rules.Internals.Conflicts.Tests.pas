unit Rules.Internals.Conflicts.Tests;

// Tests für Befunde in Units mit ungelösten Merge-Konflikten (#1892): Folgefehler im Block entfallen, Korrekturen
// anderer Regeln fassen den Block nicht an.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleConflictsTests = class
  public
    /// <summary>Im Block bleiben nur die Befunde der genannten Regeln.</summary>
    [Test]
    procedure DropsFindingsInsideBlock;
    /// <summary>Korrekturen, die den Block berühren, entfallen; der Befund bleibt.</summary>
    [Test]
    procedure DropsFixesTouchingBlock;
    /// <summary>Ohne Konflikt bleiben Befunde und Korrekturen, wie sie sind.</summary>
    [Test]
    procedure KeepsEverythingWithoutConflict;
    /// <summary>Prüfung einer Unit mit Konflikt: genau ein Befund statt der Folgefehler an den Marken.</summary>
    [Test]
    procedure CheckedUnitHasOneFindingPerBlock;
    /// <summary>Der Rest der Unit wird weiter geprüft.</summary>
    [Test]
    procedure RestOfUnitIsChecked;
    /// <summary>Sprachmittel der eigenen Fassung im Block melden nichts.</summary>
    [Test]
    procedure LanguageFeaturesInsideBlockAreQuiet;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin,
  Rules.Internals.Checker,
  Rules.Internals.Conflicts,
  Rules.Contract;

/// <summary>Unit mit der Methode P, deren Rumpf aus einem Konflikt zwischen AMine und "X := 2;" und danach ARest
/// besteht.</summary>
function UnitWith(const AMine, ARest: string): string;
begin
  Result := 'unit A;'#10#10'interface'#10#10'procedure P;'#10#10'implementation'#10#10'procedure P;'#10'begin'#10 +
    '<<<<<<< HEAD'#10 + AMine + #10'======='#10'  WriteLn(2);'#10'>>>>>>> x'#10 + ARest + 'end;'#10#10'end.'#10;
end;

/// <summary>Kennungen von AFindings, mit Komma getrennt.</summary>
function Ids(const AFindings: TArray<TRuleFinding>): string;
var
  mFinding: TRuleFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    Result := Result + mFinding.RuleId + ',';
  end;
end;

/// <summary>Befund ARuleId in Zeile ALine mit einer Korrektur in Zeile AFixLine.</summary>
function Finding(const ARuleId: string; ALine, AFixLine: Integer): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Range := TTextRange.Create(ALine, 0, ALine, 3);
  Result.Fixes := [TRuleFix.Create('Fix', [TTextEdit.Create(TTextRange.Create(AFixLine, 0, AFixLine, 1), '')])];
end;

/// <summary>Alle eingebauten Regeln auf AText mit den Einstellungen AConfig.</summary>
function Checked(const AText, AConfig: string): TArray<TRuleFinding>;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := TFileChecker.CheckText(BuiltinRules, TConfigurationParser.Parse(AConfig, mIssues), 'A.pas', AText);
end;

{ TRuleConflictsTests }

procedure TRuleConflictsTests.DropsFindingsInsideBlock;
begin
  Assert.AreEqual('empty-except,merge-conflict-marker,rule-failed,', Ids(TRuleConflicts.Filter(
    [Finding('empty-except', 1, 1), Finding('empty-except', 6, 6), Finding(cMergeConflictRuleId, 5, 5),
    Finding('rule-failed', 5, 5)], [TTextRange.Create(5, 0, 9, 9)], [cMergeConflictRuleId, 'rule-failed'])));
end;

procedure TRuleConflictsTests.DropsFixesTouchingBlock;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleConflicts.Filter([Finding('empty-except', 1, 6), Finding('empty-except', 1, 2),
    Finding(cMergeConflictRuleId, 5, 5)], [TTextRange.Create(5, 0, 9, 9)], [cMergeConflictRuleId]);
  Assert.AreEqual(3, Integer(Length(mFindings)));
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
  Assert.AreEqual(1, Integer(Length(mFindings[1].Fixes)));
  Assert.AreEqual(1, Integer(Length(mFindings[2].Fixes)));
end;

procedure TRuleConflictsTests.KeepsEverythingWithoutConflict;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleConflicts.Filter([Finding('empty-except', 1, 6), Finding('empty-except', 5, 5)], nil, nil);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(1, Integer(Length(mFindings[0].Fixes)));
end;

procedure TRuleConflictsTests.CheckedUnitHasOneFindingPerBlock;
begin
  // Die eigene Fassung hat selbst einen Syntaxfehler und einen leeren except-Block.
  Assert.AreEqual('merge-conflict-marker,', Ids(Checked(UnitWith('  try WriteLn(1); except end; X := ;', ''),
    '{ "profile": "strict" }')));
end;

procedure TRuleConflictsTests.RestOfUnitIsChecked;
begin
  Assert.AreEqual('merge-conflict-marker,empty-except,', Ids(Checked(UnitWith('  WriteLn(1);',
    '  try'#10'    WriteLn(3);'#10'  except'#10'  end;'#10), '')));
end;

procedure TRuleConflictsTests.LanguageFeaturesInsideBlockAreQuiet;
const
  cNewer = '  if GObject is not TComponent then WriteLn(1);';
  cConfig = '{ "minDelphiVersion": "12" }';
begin
  Assert.IsTrue(Pos(cLanguageFeatureRuleId, Ids(Checked(UnitWith('', cNewer + #10),
    cConfig))) > 0);
  Assert.AreEqual(0, Pos(cLanguageFeatureRuleId, Ids(Checked(UnitWith(cNewer, ''), cConfig))));
end;

end.
