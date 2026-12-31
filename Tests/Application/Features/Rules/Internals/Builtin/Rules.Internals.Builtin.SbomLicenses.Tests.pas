unit Rules.Internals.Builtin.SbomLicenses.Tests;

// Tests der Regeln license-not-allowed und license-review (#3615): Meldung an der ersten uses-Stelle je Datei und
// Bibliothek (bei mehreren Units die früheste), in der .dpr an ihren eigenen Einträgen, nur für Bibliotheken der
// passenden Stufe; Schweigen in Testprojekten, in Dateien der Bibliothek selbst, ohne Dienst, live und ohne fertigen
// Index.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomLicensesRuleTests = class
  public
    [Test]
    procedure DeniedLibraryIsReportedAtItsFirstUsesEntry;
    [Test]
    procedure EachLibraryGetsItsOwnFinding;
    [Test]
    procedure EntryWithoutNamespaceIsMatched;
    [Test]
    procedure ReviewRuleReportsOnlyReviewLibraries;
    [Test]
    procedure DenyRuleIgnoresReviewLibraries;
    [Test]
    procedure ProgramReportsItsOwnEntries;
    [Test]
    procedure ProgramIsSilentForLibrariesReachedOverUnits;
    [Test]
    procedure TestProjectIsSilent;
    [Test]
    procedure FileWithoutProjectIsSilent;
    [Test]
    procedure FileOfTheLibraryItselfIsSilent;
    [Test]
    procedure UnitOutsideTheLibraryIsSilent;
    [Test]
    procedure SilentWithoutServiceLiveOrIndex;
    [Test]
    procedure RulesAreRegistered;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Licenses.Contract,
  Atlas.Common.Findings.Contract,
  Rules.Contract,
  Rules.Internals.Builtin.ProjectUnits.Tests,
  Rules.Internals.Builtin.ProjectFiles.Tests,
  Rules.Internals.Builtin.SbomLicenses,
  Atlas.Tests.FixedLibraries,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Severity.Contract;

const
  /// <summary>Eine Unit mit Einträgen aus C:\Lib (Zeilen ab 0: 3 und 6).</summary>
  cUnit =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  System.SysUtils, Lib.Werkzeug, Lib.Basis;'#10 +
    'implementation'#10 +
    'uses'#10 +
    '  Lib2.Zeug;'#10 +
    'end.';
  cNamespaceUnit =
    'unit Haupt;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  Werkzeug;'#10 +
    'implementation'#10 +
    'end.';
  /// <summary>Eine .dpr, die Lib.Basis selbst nennt.</summary>
  cDirectProgram =
    'program Kasse;'#10 +
    'uses'#10 +
    '  Vcl.Forms,'#10 +
    '  Lib.Basis,'#10 +
    '  Haupt in ''Haupt.pas'' {frmHaupt};'#10 +
    '{$R *.res}'#10 +
    'begin'#10 +
    'end.';
  cEdges: array[0..2] of string = ('Haupt -> Lib.Werkzeug', 'Haupt -> Lib.Basis', 'Haupt -> Lib2.Zeug');

/// <summary>Bibliothek ALevel nach ihrer Lizenz ALicense, entschieden durch AId und APattern.</summary>
function LibraryOf(const AName, AFolder, ALicense: string; ALevel: TLicenseLevel; const AId, APattern: string):
  TCheckLibrary;
begin
  Result := Default(TCheckLibrary);
  Result.Name := AName;
  Result.Folder := AFolder;
  Result.UnitCount := 2;
  Result.Version := '1.0';
  Result.License := ALicense;
  Result.Verdict.Level := ALevel;
  Result.Verdict.Id := AId;
  Result.Verdict.Pattern := APattern;
end;

function QuickChart: TCheckLibrary;
begin
  Result := LibraryOf('QuickChart', 'C:\Lib', 'GPL-3.0-only', TLicenseLevel.Denied, 'GPL-3.0-only', 'GPL-*');
end;

function ZeosLib: TCheckLibrary;
begin
  Result := LibraryOf('ZeosLib', 'C:\Lib2', 'LGPL-2.1-only', TLicenseLevel.Review, 'LGPL-2.1-only', 'LGPL-*');
end;

function Spring: TCheckLibrary;
begin
  Result := LibraryOf('Spring', 'C:\Lib', 'Apache-2.0', TLicenseLevel.Allowed, 'Apache-2.0', '');
end;

function Edges: TArray<string>;
var
  mEdge: string;
begin
  Result := nil;
  for mEdge in cEdges do
  begin
    Result := Result + [mEdge];
  end;
end;

/// <summary>Läuft ARule über ASource (Datei AFileName in C:\P) mit den Bibliotheken ALibraries (nil = ohne Dienst).
/// </summary>
function RunFile(const ARule: IRule; const ASource, AFileName: string; const ALibraries: ICheckLibraries;
  const AEdges: TArray<string>; ATestProject, AComplete, ALive: Boolean;
  const AAdjust: TAdjustContext): TArray<TRuleFinding>;
var
  mFiles: TGraphFiles;
begin
  mFiles := TGraphFiles.Create(AEdges, AComplete);
  mFiles.Projects := TArray<string>.Create('C:\P\' + AFileName);
  mFiles.TestProject := ATestProject;
  Result := RunRulesWith(TArray<IRule>.Create(ARule), ASource, AFileName, KasseProject(cHaupt), mFiles, ALive,
    procedure(var AContext: TRuleContext)
    begin
      AContext.Libraries := ALibraries;
      if Assigned(AAdjust) then
      begin
        AAdjust(AContext);
      end;
    end);
end;

function Deny(const ASource: string; const ALibraries: TArray<TCheckLibrary>): TArray<TRuleFinding>;
begin
  Result := RunFile(TLicenseNotAllowedRule.Create, ASource, 'Haupt.pas', TFixedLibraries.Create(ALibraries), Edges,
    False, True, False, nil);
end;

function Review(const ASource: string; const ALibraries: TArray<TCheckLibrary>): TArray<TRuleFinding>;
begin
  Result := RunFile(TLicenseReviewRule.Create, ASource, 'Haupt.pas', TFixedLibraries.Create(ALibraries), Edges,
    False, True, False, nil);
end;

procedure TSbomLicensesRuleTests.DeniedLibraryIsReportedAtItsFirstUsesEntry;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Deny(cUnit, [QuickChart]);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.PositionMessages(mFindings));
  Assert.AreEqual('3:19 Unit Lib.Werkzeug gehört zu "QuickChart" (GPL-3.0-only). GPL-* ist in diesem Projekt nicht ' +
    'erlaubt (sbom.licenses.deny).|', TRuleAssert.PositionMessages(mFindings), 'Lib.Basis derselben Bibliothek folgt');
  Assert.AreEqual(cLicenseNotAllowedRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Error), Ord(mFindings[0].Severity));
end;

procedure TSbomLicensesRuleTests.EachLibraryGetsItsOwnFinding;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Deny(cUnit, [QuickChart, LibraryOf('Zwei', 'C:\Lib2', 'AGPL-3.0-only',
    TLicenseLevel.Denied, 'AGPL-3.0-only', 'AGPL-*')]));
  Assert.IsTrue(mText.StartsWith('3:19 Unit Lib.Werkzeug gehört zu "QuickChart"'), mText);
  Assert.IsTrue(mText.Contains('6:2 Unit Lib2.Zeug gehört zu "Zwei" (AGPL-3.0-only). AGPL-* ist'), mText);
end;

procedure TSbomLicensesRuleTests.EntryWithoutNamespaceIsMatched;
var
  mText: string;
begin
  mText := TRuleAssert.PositionMessages(Deny(cNamespaceUnit, [QuickChart]));
  Assert.IsTrue(mText.StartsWith('3:2 Unit Werkzeug gehört zu "QuickChart"'), mText);
end;

procedure TSbomLicensesRuleTests.ReviewRuleReportsOnlyReviewLibraries;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := Review(cUnit, [QuickChart, ZeosLib, Spring]);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.PositionMessages(mFindings));
  Assert.AreEqual('6:2 Unit Lib2.Zeug gehört zu "ZeosLib" (LGPL-2.1-only) und wird fest ins Programm gelinkt. ' +
    'Lizenzbedingungen prüfen (sbom.licenses.review).|', TRuleAssert.PositionMessages(mFindings));
  Assert.AreEqual(cLicenseReviewRuleId, mFindings[0].RuleId);
  Assert.AreEqual(Ord(TRuleSeverity.Hint), Ord(mFindings[0].Severity));
end;

procedure TSbomLicensesRuleTests.DenyRuleIgnoresReviewLibraries;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(Deny(cUnit, [ZeosLib, Spring])));
end;

procedure TSbomLicensesRuleTests.ProgramReportsItsOwnEntries;
var
  mFindings: TArray<TRuleFinding>;
begin
  mFindings := RunFile(TLicenseNotAllowedRule.Create, cDirectProgram, 'Kasse.dpr',
    TFixedLibraries.Create([QuickChart]), Edges, False, True, False, nil);
  Assert.AreEqual(1, Integer(Length(mFindings)), TRuleAssert.PositionMessages(mFindings));
  Assert.IsTrue(TRuleAssert.PositionMessages(mFindings).StartsWith('3:2 Unit Lib.Basis gehört zu "QuickChart"'),
    TRuleAssert.PositionMessages(mFindings));
end;

procedure TSbomLicensesRuleTests.ProgramIsSilentForLibrariesReachedOverUnits;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cProgram, 'Kasse.dpr',
    TFixedLibraries.Create([QuickChart]), Edges, False, True, False, nil)),
    'Haupt nennt die Bibliothek, nicht die .dpr: Die Meldung steht in Haupt.pas');
end;

procedure TSbomLicensesRuleTests.TestProjectIsSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), Edges, True, True, False, nil)));
end;

procedure TSbomLicensesRuleTests.FileWithoutProjectIsSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), Edges, False, True, False,
    procedure(var AContext: TRuleContext)
    begin
      AContext.ProjectFiles := nil;
    end)));
end;

procedure TSbomLicensesRuleTests.FileOfTheLibraryItselfIsSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create,
    'unit Lib.Basis;'#10'interface'#10'uses'#10'  Lib.Werkzeug;'#10'implementation'#10'end.', 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), TArray<string>.Create('Lib.Basis -> Lib.Werkzeug'), False, True, False,
    procedure(var AContext: TRuleContext)
    begin
      AContext.FileName := 'C:\Lib\Lib.Basis.pas';
    end)));
end;

procedure TSbomLicensesRuleTests.UnitOutsideTheLibraryIsSilent;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), TArray<string>.Create('Haupt -> Kunden'), False, True, False, nil)));
end;

procedure TSbomLicensesRuleTests.SilentWithoutServiceLiveOrIndex;
begin
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas', nil,
    Edges, False, True, False, nil)), 'ohne Dienst');
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), Edges, False, True, True, nil)), 'live');
  Assert.AreEqual('', TRuleAssert.PositionMessages(RunFile(TLicenseNotAllowedRule.Create, cUnit, 'Haupt.pas',
    TFixedLibraries.Create([QuickChart]), Edges, False, False, False, nil)), 'Index noch nicht fertig');
end;

procedure TSbomLicensesRuleTests.RulesAreRegistered;
begin
  Assert.IsTrue(TRuleAssert.IsBuiltin(cLicenseNotAllowedRuleId));
  Assert.IsTrue(TRuleAssert.IsBuiltin(cLicenseReviewRuleId));
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomLicensesRuleTests);

end.
