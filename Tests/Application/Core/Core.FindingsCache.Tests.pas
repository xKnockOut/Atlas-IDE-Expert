unit Core.FindingsCache.Tests;

// Tests des gemeinsamen Teils des Befund-Caches (#3957, Teil 5): wovon Laufschlüssel, Stand des Projekts und Stand der
// Deklarationen abhängen, und was ein Eintrag nach einer Änderung noch taugt.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.Checks.FindingsCache,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Core.FindingsCache;

type
  [TestFixture]
  TCoreFindingsCacheTests = class
  private
    FFolder: string;
    function Path(const AName: string): string;
    procedure PutFile(const AName, AText: string);
    /// <summary>Stand über den Testordner mit der Projekt-Unit U.pas und der Einstellung ASetting.</summary>
    function StateWith(const ASetting: string): ICoreFindingsState;
    /// <summary>Stand mit der Unit-Suche ALookup des Projekts P.dpk (Suchpfad lib).</summary>
    function StateWithSearch(const ALookup: IUnitLookup): ICoreFindingsState;
    /// <summary>Nimmt AFindings zur Unit U.pas in ACache auf, zum Stand vor ihrer Prüfung.</summary>
    procedure StoreUnit(const ACache: ICoreFindingsCache; const AFindings: TArray<TRuleFinding>);
    /// <summary>Stand der Unit U.pas.</summary>
    function StateOfUnit: TFindingsCacheState;
    function NewCache: ICoreFindingsCache;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunKeyFollowsRunLines;
    [Test]
    procedure RunKeyFollowsProjectFiles;
    [Test]
    procedure RunKeyFollowsNamedFile;
    [Test]
    procedure SourceFileChangesProjectOnly;
    /// <summary>Ein frischer Checkout ändert Zeitstempel, nicht den Inhalt: Laufschlüssel und Stand bleiben.</summary>
    [Test]
    procedure NewTimeWithSameContentChangesNothing;
    /// <summary>Die Lizenzdatei einer Bibliothek unter dem Projektordner zählt zu Projekt und Deklarationen, nicht zum
    /// Laufschlüssel.</summary>
    [Test]
    procedure LicenseFileChangesProjectAndDeclarations;
    /// <summary>Eine Bibliotheks-Unit, die jünger ist als die Map-Datei, macht diese ungültig: Die Stückliste rechnet
    /// neu.</summary>
    [Test]
    procedure NewerLibraryUnitOutdatesMap;
    [Test]
    procedure HiddenFoldersDoNotCount;
    /// <summary>Eine übersetzte Unit ohne Quelltext, ein Package aus requires und ein Suchpfad kommen dazu oder fallen
    /// weg: Regeln über das Projekt rechnen neu, eigene Befunde bleiben.</summary>
    [Test]
    procedure UnitSearchChangesProjectAndDeclarations;
    /// <summary>Beim Beenden bricht der Aufbau auch zwischen zwei Ordnern ab.</summary>
    [Test]
    procedure CheckpointStopsFolders;
    /// <summary>Verknüpfungen auf Ordner zählen nicht: Zwei davon auf den Elternordner ergäben sonst einen Baum ohne
    /// Ende.</summary>
    [Test]
    procedure LinkedFoldersDoNotCount;
    /// <summary>Ein Ergebnis mit einer gescheiterten Regel (rule-failed) kommt nicht in den Cache: Die Befunde der Regel
    /// fehlen darin.</summary>
    [Test]
    procedure FailedRuleIsNotStored;
    [Test]
    procedure ReusesUnchangedEntry;
    [Test]
    procedure RechecksPartAfterProjectChange;
    /// <summary>Ändert sich das Formular während der Prüfung, gilt ihr Ergebnis beim nächsten Mal nicht.</summary>
    [Test]
    procedure FormChangedDuringCheckIsCheckedAgain;
    [Test]
    procedure SuppressionNeedsWholeCheck;
    [Test]
    procedure ClearDropsEntries;
    [Test]
    procedure CoversOnlyIndexedText;
    /// <summary>Solange ein Projekt seine Komponenten mit OSV.dev abgleicht, kommt kein Programm aus dem Cache (#3616).
    /// </summary>
    [Test]
    procedure ProgramsAreNotCoveredWhileComparingComponents;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Diagnostics.CheckCache,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Index.Cache,
  Atlas.Common.Projects.Contract,
  Core.FindingsCache.Stamps;

type
  /// <summary>Unit-Suche mit festen Namen; findet nur das Package Found.</summary>
  TFixedLookup = class(TInterfacedObject, IUnitLookup)
  private
    FUnits: TArray<string>;
    FFound: string;
  public
    constructor Create(const AUnits: TArray<string>; const AFound: string);
    function Find(const AUnitName, AInPath, AFromFile: string; ASources: TUnitSources): TUnitAnswer;
    function FindPackage(const APackage: string): TUnitAnswer;
    function FindFile(const AFileName, AFromFile: string): TUnitAnswer;
    function KnownUnits(ASources: TUnitSources): TArray<string>;
    function FolderOutsidePaths(const AUnitName: string): string;
    function ReadProject(out AFileName, AText: string): Boolean;
  end;

constructor TFixedLookup.Create(const AUnits: TArray<string>; const AFound: string);
begin
  inherited Create;
  FUnits := AUnits;
  FFound := AFound;
end;

function TFixedLookup.Find(const AUnitName, AInPath, AFromFile: string; ASources: TUnitSources): TUnitAnswer;
begin
  Result := TUnitAnswer.Unknown;
end;

function TFixedLookup.FindPackage(const APackage: string): TUnitAnswer;
begin
  Result := TUnitAnswer.Missing;
  if APackage = FFound then
  begin
    Result := TUnitAnswer.Found;
  end;
end;

function TFixedLookup.FindFile(const AFileName, AFromFile: string): TUnitAnswer;
begin
  Result := TUnitAnswer.Unknown;
end;

function TFixedLookup.KnownUnits(ASources: TUnitSources): TArray<string>;
begin
  Result := FUnits;
end;

function TFixedLookup.FolderOutsidePaths(const AUnitName: string): string;
begin
  Result := '';
end;

function TFixedLookup.ReadProject(out AFileName, AText: string): Boolean;
begin
  AFileName := '';
  AText := '';
  Result := False;
end;

const
  cUnitText = 'unit U;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10;
  cResults: array[TCheckCacheResult] of string = ('Reused', 'BodyRules', 'ProjectRules', 'NewFile', 'FileChanged',
    'UsedUnitChanged', 'Suppressions', 'ProjectFindings', 'Sample');

function Finding(const ARuleId: string): TRuleFinding;
begin
  Result := Default(TRuleFinding);
  Result.RuleId := ARuleId;
  Result.Message := ARuleId;
end;

/// <summary>Lauf, der AFindings liefert.</summary>
function RunWith(const AFindings: TArray<TRuleFinding>): TFindingsRun;
begin
  Result :=
    function(AHit: TFindingsCacheHit): TArray<TRuleFinding>
    begin
      Result := AFindings;
    end;
end;

function TCoreFindingsCacheTests.Path(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
end;

procedure TCoreFindingsCacheTests.PutFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText);
end;

procedure TCoreFindingsCacheTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-CoreFindings-' + Copy(TGUID.NewGuid.ToString, 2, 8));
  PutFile('U.pas', cUnitText);
end;

procedure TCoreFindingsCacheTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

/// <summary>Angaben mit der Projekt-Unit AFileName, gelesen von der Platte, und der Bibliotheks-Unit ALibraryUnit ('' =
/// keine).</summary>
function InputsWith(const AFileName: string; const ALibraryUnit: string = ''): TCoreFindingsInputs;
var
  mUnit, mLibrary: TUnitIndex;
  mUnits: TArray<TUnitIndex>;
  mStamps: ICoreContentStamps;
begin
  mStamps := TCoreContentStamps.Create('');
  mUnit := Default(TUnitIndex);
  mUnit.UnitName := 'U';
  mUnit.FileName := AFileName;
  mUnit.Hash := TIndexCache.HashOf(cUnitText);
  mUnits := TArray<TUnitIndex>.Create(mUnit);
  if ALibraryUnit <> '' then
  begin
    mLibrary := Default(TUnitIndex);
    mLibrary.UnitName := TPath.GetFileNameWithoutExtension(ALibraryUnit);
    mLibrary.FileName := ALibraryUnit;
    mLibrary.Library_ := True;
    mUnits := mUnits + TArray<TUnitIndex>.Create(mLibrary);
  end;
  Result := TCoreFindingsInputs.Create(mUnits, nil,
    function(const AName: string; out AText: string): Boolean
    begin
      Result := TFile.Exists(AName);
      if Result then
      begin
        AText := TFile.ReadAllText(AName, TEncoding.UTF8);
      end;
    end, mStamps);
end;

function TCoreFindingsCacheTests.StateWithSearch(const ALookup: IUnitLookup): ICoreFindingsState;
var
  mInputs: TCoreFindingsInputs;
  mProject: TProjectInfo;
begin
  mProject := Default(TProjectInfo);
  mProject.FileName := Path('P.dproj');
  mProject.MainSource := Path('P.dpk');
  mProject.SearchPaths := TArray<string>.Create(Path('lib'));
  mInputs := InputsWith(Path('U.pas'));
  try
    mInputs.AddUnitSearch(mProject, ALookup);
    Result := mInputs.State;
  finally
    mInputs.Free;
  end;
end;

procedure TCoreFindingsCacheTests.StoreUnit(const ACache: ICoreFindingsCache;
  const AFindings: TArray<TRuleFinding>);
var
  mLookup: TCoreFindingsLookup;
begin
  mLookup := ACache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  ACache.Store('U.pas', mLookup, AFindings, TFindingScopeReader.FromTree(nil));
end;

function TCoreFindingsCacheTests.StateWith(const ASetting: string): ICoreFindingsState;
var
  mInputs: TCoreFindingsInputs;
begin
  mInputs := InputsWith(Path('U.pas'));
  try
    mInputs.AddRunLine('config', ASetting);
    mInputs.AddRunFile(Path('aussen/P.dproj'));
    mInputs.AddFolder(Path('quelle'));
    // Einen Ordner, den es nicht gibt, übergeht der Stand.
    mInputs.AddFolder(Path('fehlt'));
    Result := mInputs.State;
  finally
    mInputs.Free;
  end;
end;

function TCoreFindingsCacheTests.StateOfUnit: TFindingsCacheState;
var
  mState: ICoreFindingsState;
begin
  mState := StateWith('');
  Result := mState.StateOf(Path('U.pas'), cUnitText);
end;

function TCoreFindingsCacheTests.NewCache: ICoreFindingsCache;
begin
  Result := TCoreFindingsCache.Create(Path('cache.atlasidx'), 'r',
    function(const ARuleId: string): TRuleReach
    begin
      Result := TRuleReach.Hull;
      if ARuleId = 'projekt' then
      begin
        Result := TRuleReach.Declarations;
      end;
    end);
end;

procedure TCoreFindingsCacheTests.RunKeyFollowsRunLines;
begin
  Assert.AreEqual(StateWith('a').RunKey, StateWith('a').RunKey);
  Assert.AreNotEqual(StateWith('a').RunKey, StateWith('b').RunKey);
end;

procedure TCoreFindingsCacheTests.RunKeyFollowsProjectFiles;
var
  mBefore: string;
begin
  mBefore := StateWith('').RunKey;
  PutFile('quelle/unter/atlas.json', '{}');
  Assert.AreNotEqual(mBefore, StateWith('').RunKey);
end;

procedure TCoreFindingsCacheTests.RunKeyFollowsNamedFile;
var
  mBefore: string;
begin
  mBefore := StateWith('').RunKey;
  PutFile('aussen/P.dproj', '<Project/>');
  Assert.AreNotEqual(mBefore, StateWith('').RunKey);
end;

procedure TCoreFindingsCacheTests.SourceFileChangesProjectOnly;
var
  mBefore, mAfter: TFindingsCacheState;
  mRunKey: string;
begin
  mBefore := StateOfUnit;
  mRunKey := StateWith('').RunKey;
  PutFile('quelle/Fremd.dfm', 'object F: TF end');
  mAfter := StateOfUnit;
  Assert.AreEqual(mRunKey, StateWith('').RunKey);
  Assert.AreEqual(mBefore.Key, mAfter.Key);
  Assert.AreNotEqual(mBefore.Project, mAfter.Project);
  Assert.AreNotEqual(mBefore.Declarations, mAfter.Declarations);
end;

procedure TCoreFindingsCacheTests.NewTimeWithSameContentChangesNothing;
const
  cFiles: array[0..5] of string = ('quelle/atlas.json', 'quelle/App.dproj', 'quelle/Fremd.pas', 'quelle/Fremd.dfm',
    'aussen/P.dproj', 'U.dfm');
var
  mFile, mRunKey: string;
  mBefore, mAfter: TFindingsCacheState;
begin
  for mFile in cFiles do
  begin
    PutFile(mFile, mFile);
  end;
  mRunKey := StateWith('').RunKey;
  mBefore := StateOfUnit;
  for mFile in cFiles do
  begin
    TFile.SetLastWriteTime(Path(mFile), Now - 1);
  end;
  Assert.AreEqual(mRunKey, StateWith('').RunKey);
  mAfter := StateOfUnit;
  Assert.AreEqual(mBefore.Key, mAfter.Key);
  Assert.AreEqual(mBefore.Project, mAfter.Project);
  Assert.AreEqual(mBefore.Declarations, mAfter.Declarations);
end;

procedure TCoreFindingsCacheTests.NewerLibraryUnitOutdatesMap;
var
  mBefore: string;

  function ProjectState: string;
  var
    mInputs: TCoreFindingsInputs;
    mState: ICoreFindingsState;
  begin
    mInputs := InputsWith(Path('U.pas'), Path('lib/B.pas'));
    try
      mInputs.AddFolder(Path('quelle'));
      mState := mInputs.State;
    finally
      mInputs.Free;
    end;
    Result := mState.StateOf(Path('U.pas'), cUnitText).Project;
  end;

begin
  PutFile('lib/B.pas', 'unit B;');
  PutFile('quelle/App.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup>' +
    '<MainSource>App.dpr</MainSource></PropertyGroup></Project>');
  PutFile('quelle/App.map', 'Karte');
  TFile.SetLastWriteTime(Path('lib/B.pas'), Now - 1);
  mBefore := ProjectState;
  TFile.SetLastWriteTime(Path('lib/B.pas'), Now + 1);
  Assert.AreNotEqual(mBefore, ProjectState);
end;

procedure TCoreFindingsCacheTests.LicenseFileChangesProjectAndDeclarations;
var
  mRunKey: string;
  mBefore, mAfter: TFindingsCacheState;
begin
  PutFile('quelle/Vendor/Foo/LICENSE', 'Alt');
  mRunKey := StateWith('').RunKey;
  mBefore := StateOfUnit;
  PutFile('quelle/Vendor/Foo/LICENSE', 'Neu');
  mAfter := StateOfUnit;
  Assert.AreEqual(mRunKey, StateWith('').RunKey);
  Assert.AreEqual(mBefore.Key, mAfter.Key);
  Assert.AreNotEqual(mBefore.Project, mAfter.Project);
  Assert.AreNotEqual(mBefore.Declarations, mAfter.Declarations);
end;

procedure TCoreFindingsCacheTests.HiddenFoldersDoNotCount;
var
  mBefore: TFindingsCacheState;
begin
  PutFile('quelle/X.inc', '');
  mBefore := StateOfUnit;
  PutFile('quelle/.git/Y.pas', '');
  PutFile('quelle/__history/Z.pas', '');
  Assert.AreEqual(mBefore.Project, StateOfUnit.Project);
end;

procedure TCoreFindingsCacheTests.UnitSearchChangesProjectAndDeclarations;
var
  mBefore: ICoreFindingsState;
  mNone: IUnitLookup;

  procedure CheckDiffers(const AUnits: TArray<string>; const AFound, AWhat: string);
  var
    mLookup: IUnitLookup;
    mAfter: ICoreFindingsState;
    mOld, mNew: TFindingsCacheState;
  begin
    mLookup := TFixedLookup.Create(AUnits, AFound);
    mAfter := StateWithSearch(mLookup);
    mOld := mBefore.StateOf(Path('U.pas'), cUnitText);
    mNew := mAfter.StateOf(Path('U.pas'), cUnitText);
    Assert.AreEqual(mBefore.RunKey, mAfter.RunKey, AWhat);
    Assert.AreEqual(mOld.Key, mNew.Key, AWhat);
    Assert.AreNotEqual(mOld.Project, mNew.Project, AWhat);
    Assert.AreNotEqual(mOld.Declarations, mNew.Declarations, AWhat);
  end;

begin
  PutFile('P.dpk', 'package P; requires rtl, Extern; end.');
  mNone := TFixedLookup.Create(TArray<string>.Create('A', 'B'), '');
  mBefore := StateWithSearch(mNone);
  mNone := TFixedLookup.Create(TArray<string>.Create('B', 'A'), '');
  Assert.AreEqual(mBefore.StateOf(Path('U.pas'), cUnitText).Project,
    StateWithSearch(mNone).StateOf(Path('U.pas'), cUnitText).Project, 'andere Reihenfolge');
  CheckDiffers(TArray<string>.Create('A', 'B', 'C'), '', 'Unit');
  CheckDiffers(TArray<string>.Create('A', 'B'), 'Extern', 'Package');
  ForceDirectories(Path('lib'));
  CheckDiffers(TArray<string>.Create('A', 'B'), '', 'Suchpfad');
end;

procedure TCoreFindingsCacheTests.CheckpointStopsFolders;
var
  mInputs: TCoreFindingsInputs;
  mSteps: Integer;
begin
  PutFile('quelle/unter/X.pas', 'unit X;');
  mSteps := 0;
  mInputs := InputsWith(Path('U.pas'));
  try
    mInputs.Checkpoint :=
      procedure
      begin
        Inc(mSteps);
        if mSteps = 2 then
        begin
          raise EAbort.Create('Ende');
        end;
      end;
    Assert.WillRaise(
      procedure
      begin
        mInputs.AddFolder(Path('quelle'));
      end, EAbort);
    Assert.AreEqual(2, mSteps, 'im zweiten Ordner');
  finally
    mInputs.Free;
  end;
end;

procedure TCoreFindingsCacheTests.LinkedFoldersDoNotCount;
var
  mInputs: TCoreFindingsInputs;
  mFolders: Integer;
begin
  PutFile('quelle/unter/X.pas', 'unit X;');
  ForceDirectories(Path('quelle/Links'));
  if not FileCreateSymLink(Path('quelle/Links/a'), Path('quelle')) or
    not FileCreateSymLink(Path('quelle/Links/b'), Path('quelle')) then
  begin
    // Unter Windows braucht das Anlegen ein Recht, das nicht jedes Konto hat.
    Assert.IsFalse(TDirectory.Exists(Path('quelle/Links/b')), 'keine Verknüpfungen möglich');
    Exit;
  end;
  mFolders := 0;
  mInputs := InputsWith(Path('U.pas'));
  try
    mInputs.Checkpoint :=
      procedure
      begin
        Inc(mFolders);
        if mFolders > 20 then
        begin
          raise EInvalidOpException.Create('folgt den Verknüpfungen');
        end;
      end;
    mInputs.AddFolder(Path('quelle'));
    Assert.AreEqual(3, mFolders, 'quelle, unter und Links');
  finally
    mInputs.Free;
  end;
end;

procedure TCoreFindingsCacheTests.FailedRuleIsNotStored;
var
  mCache: ICoreFindingsCache;
  mLookup: TCoreFindingsLookup;
begin
  mCache := NewCache;
  StoreUnit(mCache, [Finding('eigen'), Finding('rule-failed')]);
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.AreEqual<TFindingsCacheHit>(TFindingsCacheHit.None, mLookup.Hit);
  StoreUnit(mCache, [Finding('eigen')]);
  StoreUnit(mCache, [Finding('rule-failed')]);
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.AreEqual('eigen', mLookup.Findings[0].RuleId, 'das letzte vollständige Ergebnis bleibt');
end;

procedure TCoreFindingsCacheTests.FormChangedDuringCheckIsCheckedAgain;
var
  mCache: ICoreFindingsCache;
  mLookup: TCoreFindingsLookup;
begin
  PutFile('U.dfm', 'object F: TF end');
  mCache := NewCache;
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  // Die Prüfung läuft; danach steht im Formular schon etwas anderes, als sie gelesen hat.
  PutFile('U.dfm', 'object F: TF Left = 1 end');
  TFile.SetLastWriteTime(Path('U.dfm'), Now + 2 / SecsPerDay);
  mCache.Store('U.pas', mLookup, [Finding('eigen')], TFindingScopeReader.FromTree(nil));
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.AreEqual<TFindingsCacheHit>(TFindingsCacheHit.None, mLookup.Hit);
end;

procedure TCoreFindingsCacheTests.ReusesUnchangedEntry;
var
  mCache: ICoreFindingsCache;
  mState: ICoreFindingsState;
  mLookup: TCoreFindingsLookup;
  mResult: TCheckCacheResult;
begin
  mCache := NewCache;
  mState := StateWith('');
  mLookup := mCache.Lookup(mState, 'U.pas', Path('U.pas'), cUnitText);
  Assert.IsFalse(mCache.Reuses(mLookup, cUnitText, nil, mResult));
  Assert.AreEqual('NewFile', cResults[mResult]);
  mCache.Store('U.pas', mLookup, [Finding('eigen')], TFindingScopeReader.FromTree(nil));
  mLookup := mCache.Lookup(mState, 'U.pas', Path('U.pas'), cUnitText);
  Assert.IsTrue(mCache.Reuses(mLookup, cUnitText, nil, mResult));
  Assert.AreEqual('Reused', cResults[mResult]);
  Assert.AreEqual('eigen', mLookup.Findings[0].RuleId);
  mLookup := mCache.Lookup(mState, 'U.pas', Path('U.pas'), cUnitText + ' ');
  Assert.IsFalse(mCache.Reuses(mLookup, cUnitText, nil, mResult));
  Assert.AreEqual('FileChanged', cResults[mResult]);
end;

procedure TCoreFindingsCacheTests.RechecksPartAfterProjectChange;
var
  mCache: ICoreFindingsCache;
  mLookup: TCoreFindingsLookup;
  mResult: TCheckCacheResult;
begin
  mCache := NewCache;
  StoreUnit(mCache, [Finding('eigen'), Finding('projekt')]);
  PutFile('quelle/Neu.pas', 'unit Neu;');
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.IsTrue(mCache.Reuses(mLookup, cUnitText, RunWith([Finding('projekt')]), mResult));
  Assert.AreEqual('ProjectRules', cResults[mResult]);
  Assert.IsFalse(mCache.Reuses(mLookup, cUnitText, RunWith(nil), mResult), 'Befund der Projektregel fehlt jetzt');
  Assert.AreEqual('ProjectFindings', cResults[mResult]);
end;

procedure TCoreFindingsCacheTests.SuppressionNeedsWholeCheck;
var
  mCache: ICoreFindingsCache;
  mLookup: TCoreFindingsLookup;
  mResult: TCheckCacheResult;
begin
  mCache := NewCache;
  StoreUnit(mCache, nil);
  PutFile('quelle/Neu.pas', 'unit Neu;');
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.IsFalse(mCache.Reuses(mLookup, '// lsp-ignore: eigen', RunWith(nil), mResult));
  Assert.AreEqual('Suppressions', cResults[mResult]);
end;

procedure TCoreFindingsCacheTests.ClearDropsEntries;
var
  mCache: ICoreFindingsCache;
  mLookup: TCoreFindingsLookup;
begin
  mCache := NewCache;
  StoreUnit(mCache, nil);
  Assert.IsTrue(mCache.Save);
  mCache := NewCache;
  mCache.Clear;
  Assert.IsTrue(mCache.Save);
  mCache := NewCache;
  mLookup := mCache.Lookup(StateWith(''), 'U.pas', Path('U.pas'), cUnitText);
  Assert.AreEqual<TFindingsCacheHit>(TFindingsCacheHit.None, mLookup.Hit);
end;

procedure TCoreFindingsCacheTests.CoversOnlyIndexedText;
var
  mState: ICoreFindingsState;
begin
  mState := StateWith('');
  Assert.IsTrue(mState.Covers(Path('U.pas'), cUnitText));
  Assert.IsFalse(mState.Covers(Path('U.pas'), cUnitText + ' '), 'neuer als der Index');
  Assert.IsTrue(mState.Covers(Path('Aussen.pas'), 'egal'), 'außerhalb des Index folgt sie dem Projekt');
end;

procedure TCoreFindingsCacheTests.ProgramsAreNotCoveredWhileComparingComponents;
var
  mInputs: TCoreFindingsInputs;
  mState: ICoreFindingsState;
begin
  Assert.IsTrue(StateWith('').Covers(Path('P.dpr'), 'program P;'), 'ohne Abgleich');
  mInputs := InputsWith(Path('U.pas'));
  try
    mInputs.ComparesComponents := True;
    mState := mInputs.State;
  finally
    mInputs.Free;
  end;
  Assert.IsFalse(mState.Covers(Path('P.DPR'), 'program P;'));
  Assert.IsTrue(mState.Covers(Path('U.pas'), cUnitText), 'Units weiter aus dem Cache');
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreFindingsCacheTests);

end.
