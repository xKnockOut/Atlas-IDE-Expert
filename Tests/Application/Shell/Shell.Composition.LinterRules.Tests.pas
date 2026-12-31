unit Shell.Composition.LinterRules.Tests;

// Prüfregeln des Linter-Modus (TShellLinterRules): Beschreibungen samt syntax und gespeicherten Abfragen, alle
// Regeln, die Auswahl für --fix und die Regeln mit sicherer Korrektur.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TShellLinterRulesTests = class
  public
    /// <summary>syntax und Sprachstand vorn, gespeicherte Abfragen mit failIfAny nur mit Index.</summary>
    [Test]
    procedure InfosWithSyntaxAndSavedQueries;
    /// <summary>Alle Regeln finden empty-except, die Prüfung für --fix nur mit ihren Regeln.</summary>
    [Test]
    procedure CheckAllAndFixCheck;
    [Test]
    procedure SafeFixRulesFromCatalog;
    /// <summary>Befund-Cache (#3957): Die Prüfung der projektweiten Regeln liefert genau deren Befunde aus der
    /// Prüfung mit allen Regeln, keine unit-lokalen.</summary>
    [Test]
    procedure ProjectCheckGivesOnlyProjectFindings;
    [Test]
    procedure ReachFromScopes;
    /// <summary>Dasselbe für die Prüfung nur mit den Regeln, die fremde Rümpfe lesen (Teil 4).</summary>
    [Test]
    procedure BodyCheckGivesOnlyBodyFindings;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Checks.Contract,
  Core.Linter.Host,
  Shell.Composition.LinterRules,
  Atlas.Common.Query.SavedQueries.Settings;

const
  /// <summary>Unit mit Befunden unit-lokaler (empty-except) und projektweiter Regeln (self-assignment, unused-local).
  /// </summary>
  cMixed = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'var'#13#10'  A, B: Integer;' +
    #13#10'begin'#13#10'  A := 1;'#13#10'  A := A;'#13#10'  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10 +
    'end;'#13#10'end.'#13#10;
  cEmptyExcept = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10 +
    '  try'#13#10'    P;'#13#10'  except'#13#10'  end;'#13#10'end;'#13#10'end.'#13#10;

  /// <summary>Unit mit Befunden von field-not-freed (liest fremde Rümpfe) und self-assignment.</summary>
  cFieldLeak = 'unit U;'#13#10'interface'#13#10'type'#13#10'  TFoo = class'#13#10'  private'#13#10 +
    '    FItem: TObject;'#13#10'  public'#13#10'    constructor Create;'#13#10'  end;'#13#10'implementation'#13#10 +
    'constructor TFoo.Create;'#13#10'var'#13#10'  A: Integer;'#13#10'begin'#13#10'  A := 1;'#13#10'  A := A;'#13#10 +
    '  FItem := TObject.Create;'#13#10'end;'#13#10'end.'#13#10;

function HasRule(const AFindings: TArray<TRuleFinding>; const ARuleId: string): Boolean;
var
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in AFindings do
  begin
    if SameText(mFinding.RuleId, ARuleId) then
    begin
      Result := True;
    end;
  end;
end;

function FindingsOf(const ACheck: TCoreLinterCheckText; const AText: string): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
begin
  Result := ACheck(TServerSettings.Default, 'U.pas', AText, Default(TCheckProject), TPascalSource.Default,
    mScopes);
end;

{ TShellLinterRulesTests }

procedure TShellLinterRulesTests.InfosWithSyntaxAndSavedQueries;
var
  mRules: TCoreLinterRules;
  mSettings: TServerSettings;
  mSaved: TSavedQuery;
  mWithout, mWith: TArray<TFindingRuleInfo>;
  mSavedQuery: TSavedQuerySettings;
begin
  mRules := TShellLinterRules.Create;
  mSaved := Default(TSavedQuery);
  mSaved.Name := 'leer';
  mSaved.Query := 'classes where methods = 0';
  mSaved.FailIfAny := True;
  mSettings := TServerSettings.Default;
  mSavedQuery := TSavedQuerySettings.From(mSettings);
  mSavedQuery.Items := TArray<TSavedQuery>.Create(mSaved);
  mSavedQuery.StoreIn(mSettings);
  mWithout := mRules.Infos(mSettings, False);
  Assert.IsTrue(Length(mWithout) > 2);
  Assert.AreEqual('syntax', mWithout[0].Id);
  mWith := mRules.Infos(mSettings, True);
  Assert.AreEqual(Integer(Length(mWithout)) + 1, Integer(Length(mWith)));
  Assert.AreEqual('query:leer', mWith[High(mWith)].Id);
end;

procedure TShellLinterRulesTests.CheckAllAndFixCheck;
var
  mRules: TCoreLinterRules;
begin
  mRules := TShellLinterRules.Create;
  Assert.IsTrue(HasRule(FindingsOf(mRules.CheckAll, cEmptyExcept), 'empty-except'));
  Assert.IsFalse(HasRule(FindingsOf(mRules.FixCheck(TArray<string>.Create('redundant-cast')), cEmptyExcept),
    'empty-except'));
  Assert.IsTrue(HasRule(FindingsOf(mRules.FixCheck(TArray<string>.Create('all')), cEmptyExcept), 'empty-except'));
end;

procedure TShellLinterRulesTests.SafeFixRulesFromCatalog;
var
  mRules: TCoreLinterRules;
  mSafe: TArray<string>;
begin
  mRules := TShellLinterRules.Create;
  mSafe := mRules.SafeFixRules();
  Assert.IsTrue(IndexText('redundant-cast', mSafe) >= 0);
  Assert.IsFalse(IndexText('empty-except', mSafe) >= 0);
end;

procedure TShellLinterRulesTests.ProjectCheckGivesOnlyProjectFindings;
var
  mRules: TCoreLinterRules;
  mAll, mProject: TArray<TRuleFinding>;
  mFinding: TRuleFinding;
  mExpected: Integer;
begin
  mRules := TShellLinterRules.Create;
  mAll := FindingsOf(mRules.CheckAll, cMixed);
  mProject := FindingsOf(mRules.CheckProject, cMixed);
  Assert.IsTrue(HasRule(mAll, 'empty-except'));
  Assert.IsFalse(HasRule(mProject, 'empty-except'), 'unit-lokal');
  mExpected := 0;
  for mFinding in mAll do
  begin
    if mRules.ReachOf(mFinding.RuleId) <> TRuleReach.Hull then
    begin
      Inc(mExpected);
      Assert.IsTrue(HasRule(mProject, mFinding.RuleId), mFinding.RuleId);
    end;
  end;
  Assert.IsTrue(mExpected > 0, 'Das Beispiel hat projektweite Befunde');
  Assert.AreEqual(mExpected, Integer(Length(mProject)));
end;

procedure TShellLinterRulesTests.ReachFromScopes;
var
  mRules: TCoreLinterRules;
begin
  mRules := TShellLinterRules.Create;
  Assert.IsTrue(mRules.ReachOf('unused-public-member') = TRuleReach.Bodies);
  Assert.IsTrue(mRules.ReachOf('deprecated-symbol') = TRuleReach.Declarations);
  Assert.IsTrue(mRules.ReachOf('empty-except') = TRuleReach.Hull);
end;

procedure TShellLinterRulesTests.BodyCheckGivesOnlyBodyFindings;
var
  mRules: TCoreLinterRules;
  mAll, mBodies: TArray<TRuleFinding>;
begin
  mRules := TShellLinterRules.Create;
  mAll := FindingsOf(mRules.CheckAll, cFieldLeak);
  mBodies := FindingsOf(mRules.CheckBodies, cFieldLeak);
  Assert.IsTrue(HasRule(mAll, 'field-not-freed') and HasRule(mAll, 'self-assignment'));
  Assert.IsTrue(HasRule(mBodies, 'field-not-freed'), 'liest Verwendungen in fremden Rümpfen');
  Assert.IsFalse(HasRule(mBodies, 'self-assignment'), 'liest nur Deklarationen');
end;

initialization
  TDUnitX.RegisterTestFixture(TShellLinterRulesTests);

end.
