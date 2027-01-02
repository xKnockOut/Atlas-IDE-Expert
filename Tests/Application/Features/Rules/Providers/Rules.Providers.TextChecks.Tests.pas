unit Rules.Providers.TextChecks.Tests;

// Tests des Anbieters der Textprüfung für andere Features: meldet die Treffer der gebundenen Regeln, wendet die
// Einstellungen auf den relativen Pfad an und fragt Projekt und Symbole zur geprüften Datei ab.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleTextChecksProviderTests = class
  public
    [Test]
    procedure FindsRuleFindings;
    [Test]
    procedure ExcludesRelativePath;
    [Test]
    procedure AsksProjectAndSourceForFile;
    [Test]
    procedure OffersFixInRange;
    /// <summary>CheckOver prüft gegen den übergebenen Index statt gegen den des Projekts (#3637).</summary>
    [Test]
    procedure ChecksOverGivenIndex;
    /// <summary>CheckOver prüft nur die genannten Regeln; ohne Auswahl alle (#3637).</summary>
    [Test]
    procedure ChecksOnlyGivenRules;
    /// <summary>Ohne Auswahl bleiben die Regeln weg, die in den Rümpfen anderer Units lesen: Deren Texte passen nicht zum
    /// übergebenen Index. Ausdrücklich genannt laufen sie.</summary>
    [Test]
    procedure SkipsRulesAboutOtherBodiesOverGivenIndex;
    /// <summary>Eine Unit, die nur der übergebene Index kennt, fehlt auf der Platte, aber nicht in uses.</summary>
    [Test]
    procedure KnowsUnitsOfGivenIndex;
    /// <summary>Dasselbe mit dem Namen ohne den Namespace des Projekts: uses Neu für Firma.Neu (#4354).</summary>
    [Test]
    procedure KnowsUnitsOfGivenIndexByShortName;
    /// <summary>CheckStored fragt den Befund-Cache des Hosts (#3957) und rechnet mit allen Regeln oder nur mit denen, die
    /// er verlangt; ohne ihn wie Check.</summary>
    [Test]
    procedure StoredCheckAsksTheStore;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Parser,
  Atlas.Common.Findings.Contract,
  Rules.Internals.Builtin,
  Rules.Contract,
  Rules.Contract.Api,
  Rules.Providers.TextChecks,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Severity.Contract;

const
  cAssignedFree = 'unit U;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'implementation'#10#10 +
    'procedure Weg(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'end.'#10;

type
  /// <summary>Befund-Cache, der jede Datei mit dem Treffer Hit rechnen lässt.</summary>
  TFakeStore = class(TInterfacedObject, IFindingsStore)
  public
    Hit: TFindingsCacheHit;
    FileName: string;
    Text: string;
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
  end;

  /// <summary>Unit-Suche, die nur System findet.</summary>
  TOnlySystem = class(TInterfacedObject, IUnitLookup)
  public
    function Find(const AUnitName, AInPath, AFromFile: string; ASources: TUnitSources): TUnitAnswer;
    function FindPackage(const APackage: string): TUnitAnswer;
    function FindFile(const AFileName, AFromFile: string): TUnitAnswer;
    function KnownUnits(ASources: TUnitSources): TArray<string>;
    function FolderOutsidePaths(const AUnitName: string): string;
    function ReadProject(out AFileName, AText: string): Boolean;
  end;

function TOnlySystem.Find(const AUnitName, AInPath, AFromFile: string; ASources: TUnitSources): TUnitAnswer;
begin
  Result := TUnitAnswer.Missing;
  if SameText(AUnitName, 'System') then
  begin
    Result := TUnitAnswer.Found;
  end;
end;

function TOnlySystem.FindPackage(const APackage: string): TUnitAnswer;
begin
  Result := TUnitAnswer.Unknown;
end;

function TOnlySystem.FindFile(const AFileName, AFromFile: string): TUnitAnswer;
begin
  Result := TUnitAnswer.Unknown;
end;

function TOnlySystem.KnownUnits(ASources: TUnitSources): TArray<string>;
begin
  Result := nil;
end;

function TOnlySystem.FolderOutsidePaths(const AUnitName: string): string;
begin
  Result := '';
end;

function TOnlySystem.ReadProject(out AFileName, AText: string): Boolean;
begin
  AFileName := '';
  AText := '';
  Result := False;
end;

function TFakeStore.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
begin
  FileName := AFileName;
  Text := AText;
  Result := ARun(Hit);
end;

function HasRule(const AFindings: TArray<TRuleFinding>; const ARuleId: string): Boolean;
var
  mFinding: TRuleFinding;
begin
  Result := False;
  for mFinding in AFindings do
  begin
    if mFinding.RuleId = ARuleId then
    begin
      Exit(True);
    end;
  end;
end;

{ TRuleTextChecksProviderTests }

procedure TRuleTextChecksProviderTests.FindsRuleFindings;
var
  mChecks: IRuleTextChecks;
begin
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil);
  Assert.IsTrue(HasRule(mChecks.Check('C:\P\Src\U.pas', 'Src\U.pas', cAssignedFree, TServerSettings.Default),
    'redundant-assigned-free'));
end;

procedure TRuleTextChecksProviderTests.StoredCheckAsksTheStore;
const
  cRule = 'redundant-assigned-free';
var
  mFake: TFakeStore;
  mStore: IFindingsStore;
  mChecks: IRuleTextChecks;
begin
  mFake := TFakeStore.Create;
  mStore := mFake;
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil, mStore);
  mFake.Hit := TFindingsCacheHit.None;
  Assert.IsTrue(HasRule(mChecks.CheckStored('C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default), cRule));
  Assert.AreEqual('C:\P\U.pas', mFake.FileName);
  Assert.AreEqual(cAssignedFree, mFake.Text);
  mFake.Hit := TFindingsCacheHit.UnitOnly;
  Assert.IsFalse(HasRule(mChecks.CheckStored('C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default), cRule),
    'unit-lokale Regel rechnet nicht neu');
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil);
  Assert.IsTrue(HasRule(mChecks.CheckStored('C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default), cRule),
    'ohne Befund-Cache');
end;

procedure TRuleTextChecksProviderTests.ExcludesRelativePath;
var
  mChecks: IRuleTextChecks;
  mIssues: TArray<TConfigurationIssue>;
  mSettings: TServerSettings;
begin
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil);
  mSettings := TConfigurationParser.Parse('{"rules": {"redundant-assigned-free": "off"}}', mIssues);
  Assert.IsFalse(HasRule(mChecks.Check('C:\P\Src\U.pas', 'Src\U.pas', cAssignedFree, mSettings),
    'redundant-assigned-free'));
end;

procedure TRuleTextChecksProviderTests.AsksProjectAndSourceForFile;
var
  mChecks: IRuleTextChecks;
  mProjectFile, mSourceFile: string;
  mProject: TCheckProjectFunc;
  mSource: TPascalSourceFunc;
begin
  mProjectFile := '';
  mSourceFile := '';
  mProject :=
    function(const AFileName: string): TCheckProject
    begin
      mProjectFile := AFileName;
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
    end;
  mSource :=
    function(const AFileName: string): TPascalSource
    begin
      mSourceFile := AFileName;
      Result := TPascalSource.Default;
    end;
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, mProject, mSource);
  mChecks.Check('C:\P\Src\U.pas', 'Src\U.pas', cAssignedFree, TServerSettings.Default);
  Assert.AreEqual('C:\P\Src\U.pas', mProjectFile);
  Assert.AreEqual('C:\P\Src\U.pas', mSourceFile);
end;

procedure TRuleTextChecksProviderTests.OffersFixInRange;
var
  mChecks: IRuleTextChecks;
  mActions: TArray<TCodeAction>;
  mAction: TCodeAction;
  mFixes: Integer;
begin
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil);
  // Zeile 11 (ab 0): "  if Assigned(AList) then".
  mActions := mChecks.Actions('C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default,
    TTextRange.Create(11, 0, 11, 100));
  mFixes := 0;
  for mAction in mActions do
  begin
    if Length(mAction.Edits) > 0 then
    begin
      Inc(mFixes);
    end;
  end;
  Assert.IsTrue(mFixes > 0);
  Assert.AreEqual(0, Integer(Length(mChecks.Actions('C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default,
    TTextRange.Create(0, 0, 0, 5)))));
end;

const
  cSystem =
    'unit System;'#10 +
    'interface'#10 +
    'type'#10 +
    '  Integer = -2147483648..2147483647;'#10 +
    '  TObject = class'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'end.';
  cMelde = 'unit Basis;'#10'interface'#10'procedure Melde(%s);'#10'implementation'#10'procedure Melde(%s);'#10 +
    'begin'#10'end;'#10'end.';
  cRuf = 'unit Nutzer;'#10'interface'#10'implementation'#10'uses Basis;'#10'procedure Los;'#10'begin'#10 +
    '  Melde(1);'#10'end;'#10'end.'#10;

/// <summary>Index mit System und Basis, deren Melde die Parameter AParameters hat.</summary>
function IndexWith(const AParameters: string): ISymbolIndex;
begin
  Result := TSymbolIndex.Create;
  Result.AddUnit(TIndexExtractor.ExtractText(cSystem, 'C:\Lib\System.pas', nil));
  Result.AddUnit(TIndexExtractor.ExtractText(Format(cMelde, [AParameters, AParameters]), 'C:\P\Basis.pas', nil));
end;

procedure TRuleTextChecksProviderTests.ChecksOverGivenIndex;
var
  mChecks: IRuleTextChecks;
  mProject: TCheckProjectFunc;
begin
  mProject :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
      Result.Services.Index := IndexWith('A: Integer');
    end;
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, mProject, nil);
  Assert.IsFalse(HasRule(mChecks.Check('C:\P\Nutzer.pas', 'Nutzer.pas', cRuf, TServerSettings.Default),
    'argument-count-mismatch'));
  Assert.IsTrue(HasRule(mChecks.CheckOver(IndexWith('A, B: Integer'), nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', cRuf,
    TServerSettings.Default), 'argument-count-mismatch'));
end;

procedure TRuleTextChecksProviderTests.ChecksOnlyGivenRules;
var
  mChecks: IRuleTextChecks;
  mAll, mSome: TArray<TRuleFinding>;
begin
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, nil, nil);
  mAll := mChecks.CheckOver(IndexWith('A: Integer'), nil, 'C:\P\U.pas', 'U.pas', cAssignedFree, TServerSettings.Default);
  mSome := mChecks.CheckOver(IndexWith('A: Integer'), ['Argument-Count-Mismatch'], 'C:\P\U.pas', 'U.pas', cAssignedFree,
    TServerSettings.Default);
  Assert.IsTrue(HasRule(mAll, 'redundant-assigned-free'));
  Assert.IsFalse(HasRule(mSome, 'redundant-assigned-free'));
  Assert.IsTrue(HasRule(mChecks.CheckOver(IndexWith('A, B: Integer'), ['Argument-Count-Mismatch'],
    'C:\P\Nutzer.pas', 'Nutzer.pas', cRuf, TServerSettings.Default), 'argument-count-mismatch'));
end;

type
  /// <summary>Regel mit der Kennung einer eingebauten, die in jeder Datei einen Befund hat.</summary>
  TAlways = class(TInterfacedObject, IRule)
  private
    FId: string;
  public
    constructor Create(const AId: string);
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

constructor TAlways.Create(const AId: string);
begin
  inherited Create;
  FId := AId;
end;

function TAlways.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create(FId, TRuleSeverity.Warning, FId);
end;

procedure TAlways.Check(const AContext: TRuleContext; const AReport: IRuleReport);
begin
  AReport.Add(TTextRange.Create(0, 0, 0, 4), FId);
end;

procedure TRuleTextChecksProviderTests.SkipsRulesAboutOtherBodiesOverGivenIndex;
const
  cBodies = 'unused-public-member';
var
  mBodies, mOther: IRule;
  mChecks: IRuleTextChecks;
  mAll: TArray<TRuleFinding>;
begin
  mBodies := TAlways.Create(cBodies);
  mOther := TAlways.Create('argument-count-mismatch');
  mChecks := TRuleTextChecksProvider.Create(TArray<IRule>.Create(mBodies, mOther), nil, nil);
  Assert.IsTrue(HasRule(mChecks.Check('C:\P\Nutzer.pas', 'Nutzer.pas', cRuf, TServerSettings.Default), cBodies));
  mAll := mChecks.CheckOver(IndexWith('A: Integer'), nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', cRuf,
    TServerSettings.Default);
  Assert.IsFalse(HasRule(mAll, cBodies));
  Assert.IsTrue(HasRule(mAll, 'argument-count-mismatch'));
  Assert.IsTrue(HasRule(mChecks.CheckOver(IndexWith('A: Integer'), [cBodies], 'C:\P\Nutzer.pas', 'Nutzer.pas', cRuf,
    TServerSettings.Default), cBodies));
end;

procedure TRuleTextChecksProviderTests.KnowsUnitsOfGivenIndex;
const
  cRule = 'uses-unit-not-found';
var
  mChecks: IRuleTextChecks;
  mUnits: IUnitLookup;
  mProject: TCheckProjectFunc;
  mText: string;
begin
  mUnits := TOnlySystem.Create;
  mProject :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
      Result.Services.Units := mUnits;
    end;
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, mProject, nil);
  Assert.IsTrue(HasRule(mChecks.Check('C:\P\Nutzer.pas', 'Nutzer.pas', cRuf, TServerSettings.Default), cRule));
  Assert.IsFalse(HasRule(mChecks.CheckOver(IndexWith('A: Integer'), nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', cRuf,
    TServerSettings.Default), cRule));
  mText := StringReplace(cRuf, 'uses Basis;', 'uses Basis, Fehlt;', []);
  Assert.IsTrue(HasRule(mChecks.CheckOver(IndexWith('A: Integer'), nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', mText,
    TServerSettings.Default), cRule), 'fehlt auch im übergebenen Index');
end;

procedure TRuleTextChecksProviderTests.KnowsUnitsOfGivenIndexByShortName;
const
  cRule = 'uses-unit-not-found';
  cNeu = 'unit Firma.Neu;'#10'interface'#10'implementation'#10'end.';
var
  mChecks: IRuleTextChecks;
  mUnits: IUnitLookup;
  mProject: TCheckProjectFunc;
  mSaved, mPlanned: ISymbolIndex;
  mText: string;
begin
  mUnits := TOnlySystem.Create;
  mSaved := IndexWith('A: Integer');
  mProject :=
    function(const AFileName: string): TCheckProject
    begin
      Result := Default(TCheckProject);
      Result.FileName := AFileName;
      Result.Services.Units := mUnits;
      Result.Services.Index := mSaved;
      Result.Services.Namespaces := ['Winapi', 'Firma'];
    end;
  mPlanned := IndexWith('A: Integer');
  mPlanned.AddUnit(TIndexExtractor.ExtractText(cNeu, 'C:\P\Firma.Neu.pas', nil));
  mText := StringReplace(cRuf, 'uses Basis;', 'uses Neu;', []);
  mChecks := TRuleTextChecksProvider.Create(BuiltinRules, mProject, nil);
  Assert.IsFalse(HasRule(mChecks.CheckOver(mPlanned, nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', mText,
    TServerSettings.Default), cRule));
  // Kennt auch der Index des Projekts die Unit, hat die Unit-Suche recht.
  mSaved.AddUnit(TIndexExtractor.ExtractText(cNeu, 'C:\P\Firma.Neu.pas', nil));
  Assert.IsTrue(HasRule(mChecks.CheckOver(mPlanned, nil, 'C:\P\Nutzer.pas', 'Nutzer.pas', mText,
    TServerSettings.Default), cRule), 'schon im Index');
end;

initialization
  TDUnitX.RegisterTestFixture(TRuleTextChecksProviderTests);

end.
