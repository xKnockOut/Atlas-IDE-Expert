unit Rules.Internals.Builtin.InactiveBranches.Tests;

// Regel inactive-branch-syntax (#564): Syntaxfehler in Zweigen, die für die aktive Konfiguration nicht gelten.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TInactiveBranchesTests = class
  public
    /// <summary>Abnahme: Ein fehlendes ';' in {$IFDEF RELEASE} wird im Debug-Lauf als Warnung „nur aktiv in:
    /// Release“ gemeldet, an der Stelle des Fehlers.</summary>
    [Test]
    procedure MissingSemicolonInReleaseBranchWarnsInDebug;
    /// <summary>Symbole ohne Konfigurationsnamen heißen „nur aktiv mit Symbol X“, der Gegenzweig „ohne Symbol X“.
    /// </summary>
    [Test]
    procedure UnknownSymbolsAreNamed;
    /// <summary>Abnahme: {$IFDEF NEVER} und Zweige für FPC erzeugen keine Meldung.</summary>
    [Test]
    procedure NeverAndFpcBranchesAreSilent;
    /// <summary>Die Option ignoreSymbols ersetzt die Vorgabe.</summary>
    [Test]
    procedure IgnoreSymbolsOptionReplacesDefault;
    /// <summary>Abnahme: Über Zweige verteiltes begin/end erzeugt keinen Fehlalarm.</summary>
    [Test]
    procedure SplitBeginEndIsSilent;
    /// <summary>Fehler im aktiven Code und gültige inaktive Zweige bleiben still.</summary>
    [Test]
    procedure ActiveCodeAndValidBranchesAreSilent;
    /// <summary>Die Prüfung einer Datei nimmt die Symbole des Projekts: Unter Win64 ist {$IFDEF WIN32} der
    /// abgeschaltete Zweig.</summary>
    [Test]
    procedure CheckerPassesTheProjectSymbols;
    [Test]
    procedure RuleIsRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Rules.Contract,
  Rules.Internals.Checker,
  Rules.Internals.Builtin.InactiveBranches,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  cHead = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'procedure P;'#13#10'var'#13#10'  A: Integer;'#13#10;
  cTail = 'end;'#13#10'end.'#13#10;

/// <summary>Unit mit Procedure P und ABody als Rumpf.</summary>
function UnitWith(const ABody: string): string;
begin
  Result := cHead + 'begin'#13#10 + ABody + cTail;
end;

/// <summary>Treffer der Regel auf ABody unter den Symbolen eines Debug-Laufs (Win32); AConfig wie in atlas.json.
/// </summary>
function Run(const ABody, AConfig: string): TArray<TRuleFinding>;
var
  mContext: TRuleContext;
begin
  mContext := TRuleAssert.EmptyContext;
  mContext.Text := UnitWith(ABody);
  mContext.Source := TPascalSource.Create('', TPascalPreprocessor.PredefinedSymbols('Win32', 37.0) +
    TArray<string>.Create('DEBUG'), nil);
  Result := TRuleAssert.ContextFindings(TInactiveBranchSyntaxRule.Create, mContext, AConfig);
end;

{ TInactiveBranchesTests }

procedure TInactiveBranchesTests.MissingSemicolonInReleaseBranchWarnsInDebug;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run('  A := 1;'#13#10'{$IFDEF RELEASE}'#13#10'  A := 2'#13#10'  A := 3;'#13#10'{$ENDIF}'#13#10, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.IsTrue(Pos('nur aktiv in: Release', mFindings[0].Message) > 0, mFindings[0].Message);
  Assert.IsTrue((mFindings[0].Range.StartPos.Line >= 9) and (mFindings[0].Range.StartPos.Line <= 11),
    TRuleAssert.LineMessages(mFindings));
  mFindings := nil;
end;

procedure TInactiveBranchesTests.UnknownSymbolsAreNamed;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Run('{$IFDEF LEGACY}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(Pos('nur aktiv mit Symbol LEGACY', mFindings[0].Message) > 0, mFindings[0].Message);
  mFindings := Run('{$IFDEF DEBUG}'#13#10'  A := 1;'#13#10'{$ELSE}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, '');
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.LineMessages(mFindings));
  Assert.IsTrue(Pos('nur aktiv ohne Symbol DEBUG', mFindings[0].Message) > 0, mFindings[0].Message);
  mFindings := nil;
end;

procedure TInactiveBranchesTests.NeverAndFpcBranchesAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF NEVER}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, ''))));
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF FPC}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, ''))));
end;

procedure TInactiveBranchesTests.IgnoreSymbolsOptionReplacesDefault;
const
  cConfig = '{"rules":{"inactive-branch-syntax":{"ignoreSymbols":["LEGACY"]}}}';
begin
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF LEGACY}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, cConfig))));
  // Die Vorgabe NEVER gilt nicht mehr.
  Assert.AreEqual(1, Integer(Length(Run('{$IFDEF NEVER}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10, cConfig))));
end;

procedure TInactiveBranchesTests.SplitBeginEndIsSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF RELEASE}'#13#10'  if A = 1 then'#13#10'  begin'#13#10'{$ENDIF}'#13#10 +
    '  A := 3;'#13#10'{$IFDEF RELEASE}'#13#10'  end;'#13#10'{$ENDIF}'#13#10, ''))));
end;

procedure TInactiveBranchesTests.ActiveCodeAndValidBranchesAreSilent;
begin
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF DEBUG}'#13#10'  A := := 2'#13#10'{$ELSE}'#13#10'  A := 1;'#13#10 +
    '{$ENDIF}'#13#10, ''))));
  Assert.AreEqual(0, Integer(Length(Run('{$IFDEF RELEASE}'#13#10'  A := 1;'#13#10'{$ENDIF}'#13#10, ''))));
end;

procedure TInactiveBranchesTests.CheckerPassesTheProjectSymbols;
var
  mFinding: TRuleFinding;
  mRule: IRule;
  mCount: Integer;
begin
  mCount := 0;
  mRule := TInactiveBranchSyntaxRule.Create;
  for mFinding in TFileChecker.CheckText(TArray<IRule>.Create(mRule), TServerSettings.Default, 'U.pas',
    UnitWith('{$IFDEF WIN32}'#13#10'  A := := 2'#13#10'{$ENDIF}'#13#10),
    TPascalSource.Create('', TPascalPreprocessor.PredefinedSymbols('Win64', 37.0), nil)) do
  begin
    if mFinding.RuleId = cInactiveBranchSyntaxRuleId then
    begin
      Assert.IsTrue(Pos('Win32', mFinding.Message) > 0, mFinding.Message);
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(1, mCount);
end;

procedure TInactiveBranchesTests.RuleIsRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cInactiveBranchSyntaxRuleId));
end;

end.
