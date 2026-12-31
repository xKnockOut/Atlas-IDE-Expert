/// <summary>Tests der Regel merge-conflict-marker: Meldung je Block, Korrekturen, Folgefehler (#1892).</summary>
unit Rules.Internals.Builtin.MergeConflicts.Tests;

// Tests für die Prüfregel merge-conflict-marker (#1892): je Konfliktblock ein Befund mit drei Korrekturen, einzelne
// Marken ohne Korrektur.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Localization.Texts;

type
  [TestFixture]
  TMergeConflictRuleTests = class
  private
    FLanguage: TTextLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Je Block ein Fehler über den ganzen Block, der beide Fassungen nennt.</summary>
    [Test]
    procedure ReportsEachBlock;
    /// <summary>Meine, andere oder beide Fassungen: gleichwertig, nie ohne Rückfrage.</summary>
    [Test]
    procedure OffersMineTheirsAndBoth;
    /// <summary>Jede Korrektur löst genau ihren Block auf.</summary>
    [Test]
    procedure FixResolvesItsBlock;
    /// <summary>Eine Marke ohne vollständigen Block ist ein Fehler ohne Korrektur.</summary>
    [Test]
    procedure ReportsStrayMarkerWithoutFix;
    /// <summary>Ähnliche Zeilen (Trennlinien im Kommentar) sind keine Marken.</summary>
    [Test]
    procedure SilentWithoutMarkers;
    /// <summary>Formulare und Projektdateien haben keinen Syntaxbaum; die Regel liest nur den Text.</summary>
    [Test]
    procedure WorksWithoutTree;
    /// <summary>Die Regel ist angemeldet und steht im Katalog.</summary>
    [Test]
    procedure IsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.Text.ConflictMarkers,
  Atlas.Common.Documents.TextChanges,
  Atlas.Common.Findings.Contract,
  Atlas.Tests.RuleAssert,
  Rules.Internals.Builtin,
  Rules.Internals.Builtin.MergeConflicts,
  Rules.Internals.Conflicts,
  Rules.Contract,
  Rules.Internals.Engine,
  Atlas.Common.Severity.Contract;

const
  cTwo = 'unit A;'#10'interface'#10 +
    '<<<<<<< .mine'#10'const cA = 1;'#10'||||||| .r11'#10'const cA = 0;'#10'======='#10'const cA = 2;'#10 +
    '>>>>>>> .r12'#10 +
    'implementation'#10 +
    '<<<<<<< .mine'#10'======='#10'procedure P; begin end;'#10'>>>>>>> .r12'#10 +
    'end.'#10;

{ TMergeConflictRuleTests }

procedure TMergeConflictRuleTests.Setup;
begin
  FLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TMergeConflictRuleTests.TearDown;
begin
  TAtlasLocale.Use(FLanguage);
end;

procedure TMergeConflictRuleTests.ReportsEachBlock;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TMergeConflictMarkerRule.Create, cTwo);
  Assert.AreEqual(2, Integer(Length(mFindings)));
  Assert.AreEqual(cMergeConflictRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
  Assert.IsTrue(mFindings[0].Range = TTextRange.Create(2, 0, 8, Length('>>>>>>> .r12')));
  Assert.IsTrue(mFindings[1].Range = TTextRange.Create(10, 0, 13, Length('>>>>>>> .r12')));
  Assert.AreEqual('Ungelöster Merge-Konflikt: ".mine" gegen ".r12"', mFindings[0].Message);
end;

procedure TMergeConflictRuleTests.OffersMineTheirsAndBoth;
var
  mFinding: TRuleFinding;
  mFix: TRuleFix;
  mTitles: string;
begin
  mFinding := TRuleAssert.Findings(TMergeConflictMarkerRule.Create, cTwo)[0];
  mTitles := '';
  for mFix in mFinding.Fixes do
  begin
    Assert.IsTrue(mFix.Alternative, mFix.Title);
    Assert.IsFalse(mFix.Safe, mFix.Title);
    mTitles := mTitles + mFix.Title + '|';
  end;
  Assert.AreEqual('Meine Fassung nehmen (".mine")|Andere Fassung nehmen (".r12")|Beide Fassungen nehmen|', mTitles);
end;

procedure TMergeConflictRuleTests.FixResolvesItsBlock;
var
  mFindings: TArray<TRuleFinding>;
  mChoice: TConflictChoice;
  mIndex: Integer;
begin
  mFindings := TRuleAssert.Findings(TMergeConflictMarkerRule.Create, cTwo);
  for mIndex := 0 to High(mFindings) do
  begin
    for mChoice := Low(TConflictChoice) to High(TConflictChoice) do
    begin
      Assert.AreEqual(TConflictMarkers.Resolve(cTwo, mIndex, mChoice),
        TTextChanges.Apply(cTwo, mFindings[mIndex].Fixes[Ord(mChoice)].Edits));
    end;
  end;
end;

procedure TMergeConflictRuleTests.ReportsStrayMarkerWithoutFix;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TRuleAssert.Findings(TMergeConflictMarkerRule.Create,
    'unit A;'#10'interface'#10'implementation'#10'>>>>>>> .r12'#10'end.'#10);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.IsTrue(mFindings[0].Range = TTextRange.Create(3, 0, 3, Length('>>>>>>> .r12')));
  Assert.AreEqual('Einzelne Konfliktmarke ohne vollständigen Block; von Hand auflösen', mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(mFindings[0].Fixes)));
end;

procedure TMergeConflictRuleTests.SilentWithoutMarkers;
begin
  TRuleAssert.Silent(TMergeConflictMarkerRule.Create,
    'unit A;'#10'{'#10'======='#10'<<<<<<<<<<'#10'}'#10'interface'#10'implementation'#10'end.'#10);
end;

procedure TMergeConflictRuleTests.WorksWithoutTree;
var
  mContext: TRuleContext;
  mFindings: TArray<TRuleFinding>;
  mRule: IRule;
begin
  mContext := Default(TRuleContext);
  mContext.RelativePath := 'Main.dfm';
  mContext.Text := 'object Main: TMain'#13#10'<<<<<<< HEAD'#13#10'  Left = 1'#13#10'======='#13#10'  Left = 2'#13#10 +
    '>>>>>>> x'#13#10'end'#13#10;
  mRule := TMergeConflictMarkerRule.Create;
  mFindings := TRuleEngine.Run([mRule], TServerSettings.Default, mContext);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(1, mFindings[0].Range.StartPos.Line);
end;

procedure TMergeConflictRuleTests.IsRegistered;
var
  mRule: IRule;
begin
  for mRule in BuiltinRules do
  begin
    if mRule.Descriptor.Id = cMergeConflictRuleId then
    begin
      Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mRule.Descriptor.DefaultSeverity));
      Exit;
    end;
  end;
  Assert.Fail(cMergeConflictRuleId);
end;

end.
