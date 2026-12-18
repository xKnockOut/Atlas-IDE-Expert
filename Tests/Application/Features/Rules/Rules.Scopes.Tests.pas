unit Rules.Scopes.Tests;

// Reichweite der Regeln für den Befund-Cache (#3957, Rules.Scopes): Kennungen der projektweiten Regeln gibt es im
// Katalog, Regeln mit IRuleCrossFile gelten als projektweit, und ein Wächter belegt für jede eingebaute Regel, dass
// sie unit-lokal sein darf: Liest ihre Datei (oder eine Hilfsdatei unter Builtin/Internals, die sie einbindet) etwas
// außerhalb der eigenen Unit und ihrer uses-Hülle, muss sie in der Liste stehen.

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
    /// Liste der projektweiten Regeln.</summary>
    [Test]
    procedure RulesReadingTheProjectAreProjectWide;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.Files,
  Rules.Contract,
  Rules.Catalog,
  Rules.Builtin,
  Rules.Scopes;

const
  /// <summary>Zugriffe, deren Ergebnis von Units außerhalb der uses-Hülle oder von weiteren Dateien abhängt: globale
  /// Abfragen des Index, Dateien und Ordner, projektweite Dienste des Kontexts. Bewusst grob (lieber zu viel).
  /// </summary>
  cProjectReads: array[0..17] of string = ('.Descendants(', 'UsageCount(', 'UsageFiles(', 'UsagesCounted(',
    'UnavailableUnits', 'Index.Units', 'FindFile(', 'FindSymbols(', 'HasSymbol(', 'ReadFile(', 'FileExists(',
    'FolderExists(', 'ListUnits(', 'ProjectFiles', 'NameFacts', '.Naming', '.Queries', 'IRuleCrossFile');

type
  /// <summary>Quelltexte der Regeln unter Application/Source/Features/Rules (Builtin und Internals).</summary>
  TRuleSources = class
  private
    FTexts: TDictionary<string, string>;
    FReads: TDictionary<string, Boolean>;
    procedure AddFolder(const AFolder: string);
    /// <summary>True, wenn AText einen der Zugriffe aus cProjectReads enthält.</summary>
    class function ReadsDirectly(const AText: string): Boolean; static;
    /// <summary>True, wenn AText die Unit AUnitName in einer uses-Liste nennt (Name, dann Komma, Semikolon oder
    /// Zeilenende).</summary>
    class function Names(const AText, AUnitName: string): Boolean; static;
  public
    constructor Create;
    destructor Destroy; override;
    /// <summary>True, wenn die Unit AUnitName selbst oder eine eingebundene Hilfs-Unit das Projekt liest; True auch,
    /// wenn es die Datei nicht gibt (nicht belegbar).</summary>
    function ReadsProject(const AUnitName: string): Boolean;
    function Found: Boolean;
  end;

constructor TRuleSources.Create;
var
  mRoot: string;
begin
  inherited Create;
  FTexts := TDictionary<string, string>.Create;
  FReads := TDictionary<string, Boolean>.Create;
  mRoot := TTestData.Path(TPath.Combine('..', TPath.Combine('Application', TPath.Combine('Source',
    TPath.Combine('Features', 'Rules')))));
  if mRoot <> '' then
  begin
    AddFolder(TPath.Combine(mRoot, 'Builtin'));
    AddFolder(TPath.Combine(mRoot, 'Internals'));
  end;
end;

destructor TRuleSources.Destroy;
begin
  FReads.Free;
  FTexts.Free;
  inherited Destroy;
end;

procedure TRuleSources.AddFolder(const AFolder: string);
var
  mFileName: string;
begin
  if not TDirectory.Exists(AFolder) then
  begin
    Exit;
  end;
  for mFileName in TDirectory.GetFiles(AFolder, '*.pas') do
  begin
    FTexts.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(mFileName), '')),
      TFile.ReadAllText(mFileName, TEncoding.UTF8));
  end;
end;

function TRuleSources.Found: Boolean;
begin
  Result := FTexts.Count > 0;
end;

class function TRuleSources.ReadsDirectly(const AText: string): Boolean;
var
  mRead: string;
begin
  for mRead in cProjectReads do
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

function TRuleSources.ReadsProject(const AUnitName: string): Boolean;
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
    // Eine Ebene Hilfs-Units: die Zugriffe der eingebundenen Units unter Builtin und Internals zählen mit.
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

procedure TRuleScopesTests.RulesReadingTheProjectAreProjectWide;
var
  mSources: TRuleSources;
  mRule: IRule;
  mMissing: string;
begin
  mSources := TRuleSources.Create;
  try
    if not mSources.Found then
    begin
      Assert.Pass('Quelltext der Regeln nicht gefunden');
      Exit;
    end;
    mMissing := '';
    for mRule in BuiltinRules do
    begin
      if mSources.ReadsProject((mRule as TObject).UnitName) and not TRuleScopes.IsProject(mRule.Descriptor.Id) then
      begin
        mMissing := mMissing + ' ' + LowerCase(mRule.Descriptor.Id);
      end;
    end;
    Assert.AreEqual('', mMissing, 'Regeln, die außerhalb ihrer uses-Hülle lesen, gehören in TRuleScopes');
  finally
    mSources.Free;
  end;
end;

end.
