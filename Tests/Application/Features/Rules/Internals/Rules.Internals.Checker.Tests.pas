unit Rules.Internals.Checker.Tests;

// Tests für die Prüfung eines Textes durch den Kommandozeilen-Linter: Syntax, Sprachstand, Ausschlüsse,
// Abschnitte und Package der Datei.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFileCheckerTests = class
  public
    [Test]
    procedure CheckerReportsSyntaxErrors;
    [Test]
    procedure CheckerSilentOnValidCode;
    [Test]
    procedure CheckerSkipsExcludedFile;
    [Test]
    procedure CheckerSyntaxRuleCanBeTurnedOff;
    [Test]
    procedure CheckerReportsLanguageFeaturesBelowMinDelphiVersion;
    [Test]
    procedure CheckerLeavesIfExpressionsToTheirRule;
    [Test]
    procedure CheckerReturnsScopes;
    [Test]
    procedure CheckerPassesPackageToRules;
    /// <summary>#1892: Formulare, Includes und Projektdateien sind keine Units; dort meldet die Prüfung nur
    /// Merge-Konflikte.</summary>
    [Test]
    procedure CheckerFindsOnlyConflictsInCompanionFiles;
    /// <summary>Den Text der Formulardatei liefert das Projekt, etwa aus dem Editor; ohne seinen Leser gilt die Platte
    /// (#2585).</summary>
    [Test]
    procedure FormTextComesFromTheProject;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Tests.TempFolder,
  Rules.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Rules.Internals.Builtin,
  Rules.Internals.Checker,
  Rules.Internals.Conflicts,
  Atlas.Common.Findings.Contract.Scopes,
  Rules.Internals.Builtin.Concurrency.MainThread,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract;

type
  /// <summary>Testregel, die den Text und den Namen der Formulardatei meldet.</summary>
  TFormTextRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

function TFormTextRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('form-text', TRuleSeverity.Warning, 'Testregel');
end;

procedure TFormTextRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  AReport.Add(Default(TTextRange), ExtractFileName(AContext.FormFile) + ': ' + AContext.FormText);
end;

function Settings(const AJson: string): TServerSettings;
var
  mIssues: TArray<TConfigurationIssue>;
begin
  Result := TConfigurationParser.Parse(AJson, mIssues);
end;

{ TFileCheckerTests }

procedure TFileCheckerTests.CheckerReportsSyntaxErrors;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := TFileChecker.CheckText(nil, TServerSettings.Default, 'U.pas',
    'unit U; interface implementation procedure P; begin if then end; end.');
  Assert.IsTrue(Length(mFindings) > 0);
  Assert.AreEqual(cSyntaxRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
end;

procedure TFileCheckerTests.CheckerSilentOnValidCode;
begin
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, TServerSettings.Default, 'U.pas',
    'unit U; interface implementation end.'))));
end;

procedure TFileCheckerTests.CheckerSkipsExcludedFile;
begin
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, Settings('{ "exclude": ["Gen/**"] }'),
    'Gen\U.pas', 'unit U; begin if then'))));
end;

procedure TFileCheckerTests.CheckerSyntaxRuleCanBeTurnedOff;
begin
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, Settings('{ "rules": { "syntax": "off" } }'),
    'U.pas', 'unit U; begin if then'))));
end;

procedure TFileCheckerTests.CheckerReportsLanguageFeaturesBelowMinDelphiVersion;
const
  cSource = 'unit U; interface implementation function F(A: TObject): Boolean; ' +
    'begin Result := A is not TList; end; end.';
var
  mFindings: TArray<TRuleFinding>;
begin
  // #1126: Ohne Sprachstand meldet Atlas nichts; mit minDelphiVersion 12 ist "is not" (Delphi 13) ein Befund.
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, Settings('{}'), 'U.pas', cSource))));
  mFindings := TFileChecker.CheckText(nil, Settings('{ "minDelphiVersion": "12" }'), 'U.pas', cSource);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.AreEqual(cLanguageFeatureRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Warning), Ord(mFindings[0].Severity));
  Assert.AreEqual('Operator "is not" erst ab Delphi 13 Florence verfügbar (eingestellt: Delphi 12 Athens)',
    mFindings[0].Message);
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, Settings('{ "minDelphiVersion": "13" }'), 'U.pas',
    cSource))));
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil,
    Settings('{ "minDelphiVersion": "12", "rules": { "language-feature": "off" } }'), 'U.pas', cSource))));
end;

procedure TFileCheckerTests.CheckerLeavesIfExpressionsToTheirRule;
const
  cSource = 'unit U; interface implementation function F(A: Boolean): Integer; ' +
    'begin Result := if A then 1 else 2; end; end.';
begin
  // #684 mit #1126: Bedingungsausdrücke meldet conditional-expression-version als Fehler mit Korrektur, nicht
  // zusätzlich language-feature.
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(nil, Settings('{ "minDelphiVersion": "12" }'), 'U.pas',
    cSource))));
end;

procedure TFileCheckerTests.CheckerReturnsScopes;
var
  mScopes: TFindingScopes;
begin
  TFileChecker.CheckText(nil, Settings('{}'), 'U.pas',
    'unit U; interface implementation procedure TFoo.Bar; begin end; end.', mScopes);
  Assert.AreEqual(1, mScopes.RoutineCount);
  Assert.AreEqual('TFoo.Bar', mScopes.At(0));
end;

procedure TFileCheckerTests.CheckerPassesPackageToRules;
const
  cSource = 'unit Laden;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10 +
    '  TThread.Queue(nil, Start);'#10'end;'#10'end.';
var
  mPackages: TArray<TPackageSource>;
  mProject: TCheckProject;
  mFindings: TArray<TRuleFinding>;
begin
  mPackages := [TPackageReader.Read('package Werkzeuge;'#10'requires rtl;'#10'contains'#10 +
    '  Laden in ''Laden.pas'';'#10'end.')];
  mProject := Default(TCheckProject);
  mProject.Application := TApplicationKind.Package;
  mProject.Name := TProjectFacts.PackageNameOf(mPackages, 'laden');
  // queue-nil-in-package (#943) meldet nur mit Package.
  mFindings := TFileChecker.CheckText([TQueueNilInPackageRule.Create], Settings('{}'), 'Laden.pas', cSource, mProject);
  Assert.AreEqual(1, Integer(Length(mFindings)));
  Assert.Contains(mFindings[0].Message, 'Werkzeuge.bpl');
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText([TQueueNilInPackageRule.Create], Settings('{}'),
    'Laden.pas', cSource))));
end;

procedure TFileCheckerTests.CheckerFindsOnlyConflictsInCompanionFiles;
const
  cForm = 'object Main: TMain'#13#10'end'#13#10;
var
  mName: string;
  mFindings: TArray<TRuleFinding>;
begin
  for mName in TArray<string>.Create('Main.dfm', 'Src/Main.fmx', 'Shared.inc', 'App.dproj', 'All.groupproj') do
  begin
    Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(BuiltinRules, TServerSettings.Default, mName, cForm))),
      mName);
    mFindings := TFileChecker.CheckText(BuiltinRules, TServerSettings.Default, mName,
      cForm + '<<<<<<< HEAD'#13#10'======='#13#10'>>>>>>> x'#13#10);
    Assert.AreEqual(1, Integer(Length(mFindings)), mName);
    Assert.AreEqual(cMergeConflictRuleId, mFindings[0].RuleId, mName);
  end;
  Assert.AreEqual(0, Integer(Length(TFileChecker.CheckText(BuiltinRules,
    Settings('{ "rules": { "merge-conflict-marker": "off" } }'), 'Main.dfm', '<<<<<<< HEAD'#13#10))));
end;

procedure TFileCheckerTests.FormTextComesFromTheProject;
const
  cSource = 'unit Main; interface implementation end.';
var
  mFolder: string;
  mRules: TArray<IRule>;
  mProject: TCheckProject;
  mFindings: TArray<TRuleFinding>;
begin
  mRules := TArray<IRule>.Create(TFormTextRule.Create);
  mFolder := TPath.Combine(TPath.GetTempPath, 'atlas-checker-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(mFolder);
  try
    TFile.WriteAllText(TPath.Combine(mFolder, 'Main.dfm'), 'Platte');
    mProject := Default(TCheckProject);
    mProject.FileName := TPath.Combine(mFolder, 'Main.pas');
    mFindings := TFileChecker.CheckText(mRules, TServerSettings.Default, 'Main.pas', cSource, mProject);
    Assert.AreEqual('Main.dfm: Platte', mFindings[0].Message);
    mProject.ReadForm :=
      function(const AFileName: string; out AText: string): Boolean
      begin
        AText := 'Editor';
        Result := True;
      end;
    mFindings := TFileChecker.CheckText(mRules, TServerSettings.Default, 'Main.pas', cSource, mProject);
    Assert.AreEqual('Main.dfm: Editor', mFindings[0].Message);
  finally
    mProject := Default(TCheckProject);
    TTestTempFolder.Remove(mFolder);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFileCheckerTests);

end.
