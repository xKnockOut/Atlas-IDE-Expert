unit Rules.Internals.Scopes.Tests;

// Reichweite der Regeln für den Befund-Cache (#3957, Rules.Internals.Scopes): Kennungen der projektweiten Regeln gibt es im
// Katalog, Regeln mit IRuleCrossFile gelten als projektweit, und ein Wächter belegt für jede eingebaute Regel, dass
// sie unit-lokal sein darf: Liest ihre Datei (oder eine Hilfsdatei der Regeln, die sie einbindet) etwas
// außerhalb der eigenen Unit und des sichtbaren Teils ihrer uses-Hülle, muss sie in der Liste stehen; Ausnahmen stehen
// mit Grund in cHullOnly. Dazu zählt, was der Index aus fremden Rümpfen ableitet (ParamOwnership, InlineRefs), und die
// Vorfahren (TAncestry): Kennt der Index einen nicht über uses, sucht er ihn in allen Units. Ohne die Quelltexte der
// Regeln belegen die Wächter nichts und scheitern. Ein zweiter Wächter belegt für jede
// projektweite Regel, die nicht als „liest Rümpfe“ (TRuleReach.Bodies) gilt, dass sie keine fremden Rümpfe liest;
// Regeln, die nur Projekt-, Formular- oder Include-Dateien lesen, stehen mit Grund in cNoBodies.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuleScopesTests = class
  public
    [Test]
    procedure ProjectRulesAreKnown;
    [Test]
    procedure UnusedPublicMemberIsProjectWide;
    [Test]
    procedure EmptyExceptIsUnitLocal;
    [Test]
    procedure CaseDoesNotMatter;
    [Test]
    procedure CrossFileRulesAreProjectWide;
    /// <summary>Wächter: Jede eingebaute Regel, deren Datei Zugriffe außerhalb der uses-Hülle enthält, steht in der
    /// Liste der projektweiten Regeln oder mit Grund in cHullOnly.</summary>
    [Test]
    procedure RulesReadingTheProjectAreProjectWide;
    [Test]
    procedure ReachOfRules;
    [Test]
    procedure BodyRulesAreProjectWide;
    /// <summary>Wächter: Jede projektweite Regel, deren Datei fremde Rümpfe lesen kann, hat die Reichweite Bodies oder
    /// steht mit Grund in cNoBodies.</summary>
    [Test]
    procedure RulesReadingBodiesReachBodies;
    /// <summary>cHullOnly und cNoBodies enthalten nur Regeln, die ohne den Eintrag auffielen.</summary>
    [Test]
    procedure ReasonsAreNeeded;
    /// <summary>Auswahl für den Befund-Cache: Regeln ab einer Reichweite, dazu die, die neue Namen vorgeben.</summary>
    [Test]
    procedure RulesFromKeepsNameGivers;
    /// <summary>Tritt eine ausgewählte Regel vor einer anderen zurück, läuft auch diese mit.</summary>
    [Test]
    procedure RulesFromKeepsCoveringRules;
    [Test]
    procedure FindingsFromSelectsByReach;
    /// <summary>Eine gescheiterte Regel (rule-failed) meldet auch der Teillauf; sonst gälte der Eintrag im Cache weiter.
    /// </summary>
    [Test]
    procedure FindingsFromKeepsFailedRules;
    /// <summary>Was beim Treffer im Befund-Cache neu rechnet; None = alle Regeln.</summary>
    [Test]
    procedure ReachAtFollowsTheHit;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.Files,
  Rules.Contract,
  Rules.Internals.Catalog,
  Rules.Internals.Builtin,
  Rules.Internals.Scopes,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Checks.Contract;

const
  /// <summary>Zugriffe, deren Ergebnis von Units außerhalb der uses-Hülle oder von weiteren Dateien abhängt: globale
  /// Abfragen des Index, Dateien und Ordner, Packages, projektweite Dienste des Kontexts, aus Rümpfen abgeleitete
  /// Angaben des Index. Bewusst grob (lieber zu viel); Ausnahmen mit Grund in cHullOnly.</summary>
  cProjectReads: array[0..27] of string = ('.Descendants(', 'UsageCount(', 'UsageFiles(', 'UsagesCounted(',
    'UnavailableUnits', 'Index.Units', 'FindFile(', 'FindSymbols(', 'HasSymbol(', 'ReadFile(', 'FileExists(',
    'FolderExists(', 'ListUnits(', 'ProjectFiles', 'NameFacts', '.Naming', '.Queries', 'IRuleCrossFile', 'ParamOwnership',
    'TCallOwnership', 'InlineRefs', '.FindUnit(', 'EnsureUnit', 'PackageProvides', 'PackageRequires', 'Libraries',
    'TAncestry', 'TDataFieldNames.Lookup(');
  /// <summary>Zugriffe, deren Ergebnis von den Rümpfen anderer Units abhängen kann: Verwendungen im Index und Texte
  /// anderer Dateien. Bewusst grob; Ausnahmen mit Grund in cNoBodies.</summary>
  cBodyReads: array[0..12] of string = ('UsageCount(', 'UsageFiles(', 'UsagesCounted(', '.Usages', 'Index.Units',
    '.ReadFile', 'ReadFile(', '.ReadText(', 'NameIn(', '.Queries.Execute', 'IRuleCrossFile', 'LocalRoutines',
    '.Patterns');

type
  /// <summary>Grund, aus dem eine Regel trotz eines Zugriffs aus cProjectReads bzw. cBodyReads eine kleinere
  /// Reichweite hat.</summary>
  TScopeReason = record
    /// <summary>Kennung der Regel.</summary>
    Id: string;
    /// <summary>Was sie stattdessen liest.</summary>
    Reason: string;
  end;

const
  /// <summary>Unit-lokale Regeln mit einem Zugriff aus cProjectReads, die trotzdem nur ihre Unit und den sichtbaren
  /// Teil ihrer uses-Hülle lesen.</summary>
  cHullOnly: array[0..32] of TScopeReason = (
    (Id: 'unresolved-identifier'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'type-mismatch'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'exit-array-literal'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'caption-string-helper'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'uses-order-hides-type'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'interface-uses-missing'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'managed-result-read-before-set'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'trygetvalue-out-default'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'record-array-shared'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'extractfile-forward-slash'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'hash-overflow-checked'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'method-without-self'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'automation-invalid'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'message-method-invalid'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'interface-declaration-invalid'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'implements-clause-invalid'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'calling-convention-required'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'dispinterface-invalid'; Reason: 'schlägt nur Units der eigenen uses-Liste nach'),
    (Id: 'metric-method-length'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-nesting-depth'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-cyclomatic-complexity'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-cognitive-complexity'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-parameter-count'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-boolean-operands'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-local-count'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-exit-points'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-class-size'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-unit-length'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'metric-uses-count'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'load-without-encoding'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'registry-hklm-write'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'now-for-elapsed-time'; Reason: 'TAncestry fragt eine andere Regel derselben Unit'),
    (Id: 'ota-notifier-not-removed'; Reason: 'bindet die Hilfs-Units nur zur Anmeldung ein'));

  /// <summary>Projektweite Regeln mit einem Zugriff aus cBodyReads, die keine fremden Rümpfe lesen.</summary>
  cNoBodies: array[0..67] of TScopeReason = (
    (Id: 'license-not-allowed'; Reason: 'Projektdateien, LICENSE- und README-Dateien der Komponenten'),
    (Id: 'license-review'; Reason: 'Projektdateien, LICENSE- und README-Dateien der Komponenten'),
    (Id: 'sbom-component-incomplete'; Reason: 'Projektdateien, LICENSE- und README-Dateien der Komponenten'),
    (Id: 'component-known-vulnerability'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'project-files-out-of-sync'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'search-path-invalid'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'release-build-events'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'project-output-shared'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'release-config-debug'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'project-source-layout'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'package-kind-mismatch'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'undefined-conditional'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'form-autocreate-and-manual'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'self-free-in-event-handler'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'dfm-reference-unit-missing'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'unused-declaration'; Reason: 'Projektdateien (.dproj, .dpr, .dpk, atlas.json)'),
    (Id: 'unused-uses'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'unused-unit'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'uses-only-in-implementation'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'uses-cycle'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'project-unit-not-listed'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'project-unit-orphan'; Reason: 'uses-Listen und Programme, keine Rümpfe von Units'),
    (Id: 'interface-not-implemented'; Reason: 'Include-Dateien der Unit'),
    (Id: 'declared-not-implemented'; Reason: 'Include-Dateien der Unit'),
    (Id: 'signature-mismatch'; Reason: 'Include-Dateien der Unit'),
    (Id: 'implemented-not-declared'; Reason: 'Include-Dateien der Unit'),
    (Id: 'typed-constant-modified'; Reason: 'Include-Dateien der Unit'),
    (Id: 'default-parameter-invalid'; Reason: 'Include-Dateien der Unit'),
    (Id: 'compiler-directive-invalid'; Reason: 'Include-Dateien der Unit'),
    (Id: 'unit-name-mismatch'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'unit-name-conflict'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'text-after-final-end'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'exports-invalid'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'implicit-variants-unit'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'compiler-hints'; Reason: 'Kopf und Deklarationen der genannten Datei'),
    (Id: 'control-char'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'bidi-control'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'invisible-char'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'confusable-identifier'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'file-encoding-unsupported'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'component-palette-icon'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'form-resource-missing'; Reason: 'die eigene Datei und ihre Ressourcen'),
    (Id: 'project-form-comment'; Reason: 'Formularressourcen, Formulare und Direktiven der Units'),
    (Id: 'project-define-scope'; Reason: 'Formularressourcen, Formulare und Direktiven der Units'),
    (Id: 'inherited-form-handler-without-inherited'; Reason: 'Formularressourcen, Formulare und Direktiven der Units'),
    (Id: 'pair-without-finally'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'thread-vcl-access'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'lock-without-finally'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'exception-freed'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'except-handler-order'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'reraise-outside-handler'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'reraise-exception-object';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'exception-in-destructor'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'generic-exception-raised';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'inherited-constructor-after-try';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'hides-virtual'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'destroy-without-override';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'component-create-without-override';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'virtual-instead-of-override';
     Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'string-concat-in-loop'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'loop-invariant-call'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'missing-begin-update'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'setlength-in-loop'; Reason: 'nur gemeinsame Hilfen; die Rümpfe liest eine andere Regel der Hilfs-Unit'),
    (Id: 'self-assignment'; Reason: 'Randomize sucht in derselben Unit nur random-without-randomize'),
    (Id: 'ifthen-side-effect'; Reason: 'Randomize sucht in derselben Unit nur random-without-randomize'),
    (Id: 'assert-side-effect'; Reason: 'Randomize sucht in derselben Unit nur random-without-randomize'),
    (Id: 'for-high-to-low'; Reason: 'Randomize sucht in derselben Unit nur random-without-randomize'),
    (Id: 'exception-not-raised'; Reason: 'Randomize sucht in derselben Unit nur random-without-randomize'));

const
  /// <summary>Anfänge der Unit-Namen (klein) unter Features/Rules, deren Zugriffe der Wächter nicht den Regeln
  /// zurechnet: Vertrag, Katalog und Dienste nennen sie nur; Rules.Internals.Derived fragt den ganzen Index allein nach
  /// Routinen mit noreturn, und die stehen im Schlüssel jeder Unit (TLinterFindingsKeys).</summary>
  cFramework: array[0..10] of string = ('rules.contract', 'Rules.Internals.Catalog', 'rules.providers.', 'rules.internals.derived',
    'Rules.Internals.Engine', 'Rules.Internals.Checker', 'Rules.Internals.CheckContext', 'Rules.Internals.Scopes', 'rules.goldencorpus',
    'rules.internals.registry', 'Rules.Internals.CodeActions');

type
  /// <summary>Quelltexte der Regeln und ihrer Hilfs-Units unter Application/Source/Features/Rules.</summary>
  TRuleSources = class
  private
    FTokens: TArray<string>;
    FTexts: TDictionary<string, string>;
    FReads: TDictionary<string, Boolean>;
    /// <summary>Nimmt die Units aus AFolder auf, außer denen aus cFramework.</summary>
    procedure AddFolder(const AFolder: string);
    /// <summary>True, wenn AText einen der gesuchten Zugriffe enthält.</summary>
    function ReadsDirectly(const AText: string): Boolean;
    /// <summary>True, wenn AText die Unit AUnitName in einer uses-Liste nennt (Name, dann Komma, Semikolon oder
    /// Zeilenende).</summary>
    class function Names(const AText, AUnitName: string): Boolean; static;
  public
    /// <summary>Quelltexte, in denen ATokens (cProjectReads oder cBodyReads) gesucht werden.</summary>
    constructor Create(const ATokens: array of string);
    destructor Destroy; override;
    /// <summary>True, wenn die Unit AUnitName selbst oder eine eingebundene Hilfs-Unit einen der Zugriffe enthält;
    /// True auch, wenn es die Datei nicht gibt (nicht belegbar).</summary>
    function Reads(const AUnitName: string): Boolean;
    function Found: Boolean;
  end;

constructor TRuleSources.Create(const ATokens: array of string);
var
  mRoot, mToken: string;
begin
  inherited Create;
  for mToken in ATokens do
  begin
    FTokens := FTokens + [mToken];
  end;
  FTexts := TDictionary<string, string>.Create;
  FReads := TDictionary<string, Boolean>.Create;
  mRoot := TTestData.Path(TPath.Combine('..', TPath.Combine('Application', TPath.Combine('Source',
    TPath.Combine('Features', 'Rules')))));
  if mRoot <> '' then
  begin
    AddFolder(mRoot);
    AddFolder(TPath.Combine(mRoot, 'Builtin'));
    AddFolder(TPath.Combine(mRoot, 'Internals'));
    AddFolder(TPath.Combine(TPath.Combine(mRoot, 'Internals'), 'Builtin'));
  end;
end;

destructor TRuleSources.Destroy;
begin
  FReads.Free;
  FTexts.Free;
  inherited Destroy;
end;

/// <summary>True, wenn die Unit AUnitName (klein) mit einem Eintrag aus cFramework beginnt.</summary>
function IsFramework(const AUnitName: string): Boolean;
var
  mStart: string;
begin
  Result := False;
  for mStart in cFramework do
  begin
    Result := Result or StartsStr(mStart, AUnitName);
  end;
end;

procedure TRuleSources.AddFolder(const AFolder: string);
var
  mFileName, mUnitName: string;
begin
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFileName in TDirectory.GetFiles(AFolder, '*.pas') do
  begin
    mUnitName := LowerCase(ChangeFileExt(ExtractFileName(mFileName), ''));
    if not IsFramework(mUnitName) then
    begin
      FTexts.AddOrSetValue(mUnitName, TFile.ReadAllText(mFileName, TEncoding.UTF8));
    end;
  end;
end;

function TRuleSources.Found: Boolean;
begin
  Result := FTexts.Count > 0;
end;

function TRuleSources.ReadsDirectly(const AText: string): Boolean;
var
  mRead: string;
begin
  for mRead in FTokens do
  begin
    if Pos(mRead, AText) > 0 then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TRuleSources.Names(const AText, AUnitName: string): Boolean;
var
  mLower: string;
begin
  mLower := LowerCase(AText);
  Result := (Pos(AUnitName + ',', mLower) > 0) or (Pos(AUnitName + ';', mLower) > 0) or
    (Pos(AUnitName + #13, mLower) > 0) or (Pos(AUnitName + #10, mLower) > 0);
end;

function TRuleSources.Reads(const AUnitName: string): Boolean;
var
  mKey, mText: string;
  mPair: TPair<string, string>;
begin
  mKey := LowerCase(AUnitName);
  if FReads.TryGetValue(mKey, Result) then
  begin
    Exit;
  end;
  if not FTexts.TryGetValue(mKey, mText) then
  begin
    Exit(True);
  end;
  Result := ReadsDirectly(mText);
  if not Result then
  begin
    // Eine Ebene Hilfs-Units: die Zugriffe der eingebundenen Units zählen mit.
    for mPair in FTexts do
    begin
      if (mPair.Key <> mKey) and Names(mText, mPair.Key) and ReadsDirectly(mPair.Value) then
      begin
        Result := True;
        Break;
      end;
    end;
  end;
  FReads.Add(mKey, Result);
end;

{ TRuleScopesTests }

procedure TRuleScopesTests.ProjectRulesAreKnown;
var
  mId, mUnknown: string;
  mEntry: TRuleCatalogEntry;
begin
  mUnknown := '';
  for mId in TRuleScopes.ProjectIds do
  begin
    if not TRuleCatalog.Shared.TryFind(mId, mEntry) then
    begin
      mUnknown := mUnknown + ' ' + mId;
    end;
  end;
  Assert.AreEqual('', mUnknown, 'Kennungen ohne Katalogeintrag');
  Assert.IsTrue(Length(TRuleScopes.ProjectIds) > 0);
end;

procedure TRuleScopesTests.UnusedPublicMemberIsProjectWide;
begin
  Assert.IsTrue(TRuleScopes.IsProject('unused-public-member'));
end;

procedure TRuleScopesTests.EmptyExceptIsUnitLocal;
begin
  Assert.IsFalse(TRuleScopes.IsProject('empty-except'));
  Assert.IsFalse(TRuleScopes.IsProject(''));
end;

procedure TRuleScopesTests.CaseDoesNotMatter;
begin
  Assert.IsTrue(TRuleScopes.IsProject('Unused-Public-Member'));
end;

procedure TRuleScopesTests.CrossFileRulesAreProjectWide;
var
  mRule: IRule;
  mCrossFile: IRuleCrossFile;
begin
  for mRule in BuiltinRules do
  begin
    if Supports(mRule, IRuleCrossFile, mCrossFile) then
    begin
      Assert.IsTrue(TRuleScopes.IsProject(mRule.Descriptor.Id), mRule.Descriptor.Id);
    end;
  end;
end;

/// <summary>Grund aus AReasons zur Regel AId; '' ohne.</summary>
function ReasonOf(const AId: string; const AReasons: array of TScopeReason): string;
var
  mReason: TScopeReason;
begin
  Result := '';
  for mReason in AReasons do
  begin
    if SameText(mReason.Id, AId) then
    begin
      Result := mReason.Reason;
    end;
  end;
end;

/// <summary>Kennungen (klein) der eingebauten Regeln mit der Reichweite AReach, deren Datei einen Zugriff aus ATokens
/// enthält. Ohne die Quelltexte der Regeln scheitert der Test: Der Wächter belegte dann nichts.</summary>
function SuspectsOf(const ATokens: array of string; AReach: TRuleReach): TArray<string>;
var
  mSources: TRuleSources;
  mRule: IRule;
begin
  Result := nil;
  mSources := TRuleSources.Create(ATokens);
  try
    Assert.IsTrue(mSources.Found, 'Quelltext der Regeln nicht gefunden');
    for mRule in BuiltinRules do
    begin
      if (TRuleScopes.ReachOf(mRule.Descriptor.Id) = AReach) and mSources.Reads((mRule as TObject).UnitName) then
      begin
        Result := Result + [LowerCase(mRule.Descriptor.Id)];
      end;
    end;
  finally
    mSources.Free;
  end;
end;

/// <summary>Die Kennungen aus ASuspects ohne Grund in AReasons, je mit Leerzeichen davor.</summary>
function WithoutReason(const ASuspects: TArray<string>; const AReasons: array of TScopeReason): string;
var
  mId: string;
begin
  Result := '';
  for mId in ASuspects do
  begin
    if ReasonOf(mId, AReasons) = '' then
    begin
      Result := Result + ' ' + mId;
    end;
  end;
end;

/// <summary>Die Kennungen aus AReasons, die in ASuspects fehlen, je mit Leerzeichen davor.</summary>
function Unneeded(const AReasons: array of TScopeReason; const ASuspects: TArray<string>): string;
var
  mReason: TScopeReason;
begin
  Result := '';
  for mReason in AReasons do
  begin
    if IndexStr(mReason.Id, ASuspects) < 0 then
    begin
      Result := Result + ' ' + mReason.Id;
    end;
  end;
end;

procedure TRuleScopesTests.RulesReadingTheProjectAreProjectWide;
begin
  Assert.AreEqual('', WithoutReason(SuspectsOf(cProjectReads, TRuleReach.Hull), cHullOnly),
    'Regeln, die außerhalb ihrer uses-Hülle lesen, gehören in TRuleScopes');
end;

procedure TRuleScopesTests.ReachOfRules;
begin
  Assert.AreEqual(Ord(TRuleReach.Hull), Ord(TRuleScopes.ReachOf('empty-except')));
  Assert.AreEqual(Ord(TRuleReach.Declarations), Ord(TRuleScopes.ReachOf('Deprecated-Symbol')));
  Assert.AreEqual(Ord(TRuleReach.Bodies), Ord(TRuleScopes.ReachOf('Unused-Public-Member')));
  Assert.AreEqual(Ord(TRuleReach.Bodies), Ord(TRuleScopes.ReachOf('query:leer')), 'gespeicherte Abfrage');
end;

procedure TRuleScopesTests.BodyRulesAreProjectWide;
var
  mId: string;
begin
  Assert.IsTrue(Length(TRuleScopes.BodyIds) > 0);
  for mId in TRuleScopes.BodyIds do
  begin
    Assert.IsTrue(IndexStr(mId, TRuleScopes.ProjectIds) >= 0, mId);
  end;
end;

procedure TRuleScopesTests.RulesReadingBodiesReachBodies;
begin
  Assert.AreEqual('', WithoutReason(SuspectsOf(cBodyReads, TRuleReach.Declarations), cNoBodies),
    'Regeln, die fremde Rümpfe lesen können, gehören in cBodyIds (TRuleScopes)');
end;

procedure TRuleScopesTests.ReasonsAreNeeded;
begin
  Assert.AreEqual('', Unneeded(cHullOnly, SuspectsOf(cProjectReads, TRuleReach.Hull)),
    'cHullOnly nennt Regeln, die kein Wächter meldet');
  Assert.AreEqual('', Unneeded(cNoBodies, SuspectsOf(cBodyReads, TRuleReach.Declarations)),
    'cNoBodies nennt Regeln, die kein Wächter meldet');
end;

procedure TRuleScopesTests.RulesFromKeepsNameGivers;
var
  mRule: IRule;
  mNames: IRuleNewNames;
  mBodies, mGivers: Integer;
begin
  mBodies := 0;
  mGivers := 0;
  for mRule in TRuleScopes.RulesFrom(TRuleReach.Bodies, BuiltinRules) do
  begin
    if TRuleScopes.ReachOf(mRule.Descriptor.Id) = TRuleReach.Bodies then
    begin
      Inc(mBodies);
    end
    else
    begin
      Assert.IsTrue(Supports(mRule, IRuleNewNames, mNames), mRule.Descriptor.Id);
      Inc(mGivers);
    end;
  end;
  Assert.AreEqual(Integer(Length(TRuleScopes.BodyIds)), mBodies);
  Assert.IsTrue(mGivers > 0, 'Regeln mit neuen Namen laufen mit');
end;

procedure TRuleScopesTests.RulesFromKeepsCoveringRules;
var
  mRule, mCandidate: IRule;
  mYields: IRuleYields;
  mSelected: TArray<IRule>;
  mCovered, mFound: Integer;
begin
  mSelected := TRuleScopes.RulesFrom(TRuleReach.Declarations, BuiltinRules);
  mCovered := 0;
  mFound := 0;
  for mRule in mSelected do
  begin
    if Supports(mRule, IRuleYields, mYields) then
    begin
      Inc(mCovered);
      for mCandidate in mSelected do
      begin
        Inc(mFound, Ord(mCandidate.Descriptor.Id = mYields.YieldsTo));
      end;
    end;
  end;
  Assert.IsTrue(mCovered > 0, 'generic-exception-raised läuft mit');
  Assert.AreEqual(mCovered, mFound);
end;

procedure TRuleScopesTests.FindingsFromSelectsByReach;
var
  mAll: TArray<TRuleFinding>;
begin
  SetLength(mAll, 3);
  mAll[0].RuleId := 'empty-except';
  mAll[1].RuleId := 'deprecated-symbol';
  mAll[2].RuleId := 'unused-public-member';
  Assert.AreEqual(3, Integer(Length(TRuleScopes.FindingsFrom(TRuleReach.Hull, mAll))));
  Assert.AreEqual(2, Integer(Length(TRuleScopes.FindingsFrom(TRuleReach.Declarations, mAll))));
  Assert.AreEqual('unused-public-member', TRuleScopes.FindingsFrom(TRuleReach.Bodies, mAll)[0].RuleId);
end;

procedure TRuleScopesTests.FindingsFromKeepsFailedRules;
var
  mFindings: TArray<TRuleFinding>;
begin
  SetLength(mFindings, 1);
  mFindings[0].RuleId := 'rule-failed';
  Assert.AreEqual(1, Integer(Length(TRuleScopes.FindingsFrom(TRuleReach.Declarations, mFindings))), 'UnitOnly');
  Assert.AreEqual(1, Integer(Length(TRuleScopes.FindingsFrom(TRuleReach.Bodies, mFindings))), 'BodiesOnly');
end;

procedure TRuleScopesTests.ReachAtFollowsTheHit;
begin
  Assert.AreEqual(Ord(TRuleReach.Hull), Ord(TRuleScopes.ReachAt(TFindingsCacheHit.None)));
  Assert.AreEqual(Ord(TRuleReach.Declarations), Ord(TRuleScopes.ReachAt(TFindingsCacheHit.UnitOnly)));
  Assert.AreEqual(Ord(TRuleReach.Bodies), Ord(TRuleScopes.ReachAt(TFindingsCacheHit.BodiesOnly)));
end;

end.
