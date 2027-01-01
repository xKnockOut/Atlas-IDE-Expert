unit Core.Workspace.Parts.Tests;

// Teile des Arbeitsbereichs: Ordnerlisten, Vorgaben und Ereignisse, Projektwahl (#46, #615), Stand des Projekts,
// Index-Cache (#49, #62), Indexauftrag (#648), Regelprojekte (#1112, #1378), Aufträge (#40, #550), Packages und
// Gruppe (#1016), Laden (#648) und Indexaufbau.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCoreWorkspacePartsTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Geteilte Listen trennen .pas und .dcu; nicht vorhandene Ordner und Dateien liefern nichts.</summary>
    [Test]
    procedure ListingsAndFileAccess;
    [Test]
    procedure SetupDefaultsAndEvents;
    /// <summary>Wahl nur, wenn das Projekt sie kennt; verschwindet sie aus dem Projekt, gelten die Vorgaben.</summary>
    [Test]
    procedure BuildChoiceSelectsAndDrops;
    [Test]
    procedure BuildChoiceNormalizesDefines;
    [Test]
    procedure StateKnowsFilesAndProject;
    /// <summary>SourceFunc nennt je Datei die Symbole des Projekts und beantwortet Declared aus dem Index.</summary>
    [Test]
    procedure StateSourceKnowsDefinesAndDeclared;
    /// <summary>Verwerfen löscht Projekt-, Bibliotheks- und Suchpfad-Cache (#49).</summary>
    [Test]
    procedure CacheDiscardsFiles;
    [Test]
    procedure RequestsKeyAndExclude;
    /// <summary>Ein Prüflauf wartet nur ohne Cache auf die andere Instanz (#2995); LSP und MCP immer (#62).</summary>
    [Test]
    procedure CheckRunReadsExistingCacheWithoutWaiting;
    [Test]
    procedure RuleProjectsMembersAndWarnings;
    /// <summary>Was RuleProjectOf aus der .dpr liest, gilt mit TCoreMainSourceFacts, bis sich ihr Text ändert
    /// (#3957).</summary>
    [Test]
    procedure RuleProjectsMainFactsFollowText;
    /// <summary>Präfixe aus dem Projektkontext der IDE für die Prüfregeln (#1111), mit Konstanten.</summary>
    [Test]
    procedure RuleProjectsNamingFromIdeContext;
    [Test]
    procedure JobsWithoutInstallation;
    /// <summary>Projekte mit gleichen Defines und Bibliothekspfaden teilen den Cache der Units aus dem
    /// Bibliothekspfad, andere Defines bekommen einen eigenen; ohne Installation gibt es keinen.</summary>
    [Test]
    procedure RequestsShareLibraryPathCache;
    /// <summary>Das eigene Projekt und nicht lesbare Gruppenprojekte tragen keine Ausgabe bei.</summary>
    [Test]
    procedure GroupOutputsSkipOwnAndUnreadable;
    /// <summary>Ohne Vorgabe die einzige .dproj im Ordner; eine fehlende feste Projektdatei ergibt keine.</summary>
    [Test]
    procedure LoaderFindsProjectFile;
    /// <summary>"project" aus einer atlas.json über der Wurzel gilt relativ zu deren Ordner, nicht zur Wurzel.
    /// </summary>
    [Test]
    procedure LoaderResolvesProjectAgainstConfigFolder;
    /// <summary>uses-Vervollständigung und Namensindex (#4019, #4020) lesen nur die Ordner der Plattform, die in der
    /// IDE aktiv ist; nach einem Wechsel die der neuen.</summary>
    [Test]
    procedure LoaderTakesLibraryFoldersOfTheActivePlatform;
  end;

implementation

uses
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Index.Extractor,
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.MissingUnit,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Index.IdeProject,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Processes,
  System.JSON,
  Rules.Internals.Checker,
  Core.Compiler,
  Core.Workspace.Listings,
  Core.Workspace.Setup,
  Core.Workspace.Build,
  Core.Workspace.State,
  Core.Workspace.Cache,
  Core.Workspace.Requests,
  Core.Workspace.RuleProjects,
  Core.Workspace.Jobs,
  Core.Workspace.Packages,
  Core.Workspace.Loader,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Index.Service,
  Atlas.Common.Compiler.Settings;

type
  /// <summary>Installation unter C:\Delphi mit einem Bibliothekspfad außerhalb.</summary>
  TFakeLibraryPaths = class(TInterfacedObject, ILibraryPathProvider)
  public
    function LibraryPaths(const APlatform: string): TArray<string>;
    function BrowsingPaths(const APlatform: string): TArray<string>;
    function Variables: TArray<TPair<string, string>>;
  end;

  /// <summary>Installation mit eigenen Ordnern je Plattform.</summary>
  TPlatformLibraryPaths = class(TInterfacedObject, ILibraryPathProvider)
  public
    /// <inheritdoc/>
    function LibraryPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function BrowsingPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function Variables: TArray<TPair<string, string>>;
  end;

function TPlatformLibraryPaths.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := TArray<string>.Create('Lib-' + APlatform);
end;

function TPlatformLibraryPaths.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := TArray<string>.Create('Quellen-' + APlatform);
end;

function TPlatformLibraryPaths.Variables: TArray<TPair<string, string>>;
begin
  Result := nil;
end;

function TFakeLibraryPaths.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := TArray<string>.Create('C:\Komponenten');
end;

function TFakeLibraryPaths.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TFakeLibraryPaths.Variables: TArray<TPair<string, string>>;
begin
  Result := TArray<TPair<string, string>>.Create(TPair<string, string>.Create('BDS', 'C:\Delphi'));
end;

function ProjectWith(const AConfigs, APlatforms: TArray<string>): TProjectInfo;
begin
  Result := Default(TProjectInfo);
  Result.FileName := 'P.dproj';
  Result.MainSource := 'P.dpr';
  Result.Configs := AConfigs;
  Result.Platforms := APlatforms;
end;

{ TCoreWorkspacePartsTests }

procedure TCoreWorkspacePartsTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-ws-parts-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TCoreWorkspacePartsTests.TearDown;
begin
  TSharedUnitListings.Clear;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TCoreWorkspacePartsTests.ListingsAndFileAccess;
var
  mText: string;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'A.pas'), 'unit A;', TEncoding.UTF8);
  TFile.WriteAllText(TPath.Combine(FFolder, 'B.dcu'), 'x', TEncoding.UTF8);
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Sub'));
  Assert.AreEqual(1, Integer(Length(TSharedUnitListings.List(FFolder))), '.pas');
  Assert.AreEqual(2, Integer(Length(TSharedUnitListings.ListUnitFiles(FFolder))), '.pas und .dcu');
  Assert.AreEqual(2, Integer(Length(TSharedUnitListings.ListUnitFilesFunc()(FFolder))), 'als Rückruf');
  Assert.AreEqual(0, Integer(Length(TSharedUnitListings.List(TPath.Combine(FFolder, 'Fehlt')))));
  Assert.AreEqual(1, Integer(Length(TCoreFileAccess.Folders(FFolder))), 'Unterordner');
  Assert.AreEqual(1, Integer(Length(TCoreFileAccess.PasFilesFunc()(FFolder))));
  Assert.IsTrue(TCoreFileAccess.ExistsFunc()(TPath.Combine(FFolder, 'A.pas')));
  Assert.IsTrue(TCoreFileAccess.ReadTextFunc(nil)(TPath.Combine(FFolder, 'A.pas'), mText));
  Assert.AreEqual('unit A;', mText);
  Assert.IsFalse(TCoreFileAccess.ReadText(TPath.Combine(FFolder, 'Fehlt.pas'), nil, mText));
  Assert.AreEqual('', mText);
end;

procedure TCoreWorkspacePartsTests.SetupDefaultsAndEvents;
var
  mSetup: TCoreWorkspaceSetup;
  mEvents: TCoreWorkspaceEvents;
  mContext: TIdeProjectContext;
  mSeen: string;
begin
  mSetup := nil;
  mEvents := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mEvents := TCoreWorkspaceEvents.Create;
    Assert.AreNotEqual('', mSetup.CacheRoot, 'Vorgabe-Ordner der Caches');
    Assert.AreEqual(0, Integer(Length(mSetup.PackageFolders)), 'Ohne Rückruf keine Ordner');
    Assert.IsFalse(mSetup.IdeContext('P.dproj', mContext), 'Ohne IDE-Projekte kein Kontext');
    mEvents.IndexEvent('ohne Empfänger');
    mEvents.ProjectLoaded;
    mSeen := '';
    mEvents.OnIndexEvent :=
      procedure(AText: string)
      begin
        mSeen := AText;
      end;
    mEvents.IndexEvent('index start');
    Assert.AreEqual('index start', mSeen);
  finally
    mEvents.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.BuildChoiceSelectsAndDrops;
var
  mSetup: TCoreWorkspaceSetup;
  mBuild: TCoreBuildChoice;
  mLogger: ILogger;
  mOptions: TDprojOptions;
  mError: string;
begin
  mSetup := nil;
  mBuild := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mLogger := TLogger.Create;
    mBuild := TCoreBuildChoice.Create('Test', mLogger, mSetup);
    Assert.IsFalse(mBuild.Chosen);
    Assert.IsFalse(mBuild.Select(ProjectWith(['Debug'], ['Win32']), 'Release', '', nil, False, mError));
    Assert.AreNotEqual('', mError, 'Grund für die unbekannte Konfiguration');
    Assert.IsTrue(mBuild.Select(ProjectWith(['Debug', 'Release'], ['Win32']), 'Release', '', nil, False, mError),
      mError);
    Assert.IsTrue(mBuild.Chosen);
    mOptions := Default(TDprojOptions);
    mOptions.Config := 'Debug';
    mOptions.Platform := 'Win64';
    mBuild.ApplyTo(mOptions);
    Assert.AreEqual('Release', mOptions.Config, 'Gewählte Konfiguration gilt');
    Assert.AreEqual('Win64', mOptions.Platform, 'Ungewählte Plattform bleibt');
    Assert.IsFalse(mBuild.DropUnknown(ProjectWith(['Debug', 'Release'], ['Win32'])), 'Projekt kennt die Wahl');
    Assert.IsTrue(mBuild.DropUnknown(ProjectWith(['Debug'], ['Win32'])), 'Wahl gibt es nicht mehr');
    Assert.IsFalse(mBuild.Chosen, 'Danach gelten die Vorgaben');
  finally
    mBuild.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.BuildChoiceNormalizesDefines;
var
  mSetup: TCoreWorkspaceSetup;
  mBuild: TCoreBuildChoice;
  mLogger: ILogger;
  mProject: TProjectInfo;
  mError: string;
begin
  mSetup := nil;
  mBuild := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mLogger := TLogger.Create;
    mBuild := TCoreBuildChoice.Create('Test', mLogger, mSetup);
    Assert.AreEqual('DEBUG;TRACE', string.Join(';', TCoreBuildChoice.NormalizedDefines([' debug', 'TRACE', '',
      'Debug '])));
    mProject := ProjectWith(nil, nil);
    mProject.Defines := TArray<string>.Create('ALT');
    mBuild.ApplyDefines(mProject);
    Assert.AreEqual('ALT', string.Join(';', mProject.Defines), 'Ohne Symbole der IDE bleiben die der Datei');
    Assert.IsTrue(mBuild.Select(mProject, '', '', ['ide'], True, mError), mError);
    mBuild.ApplyDefines(mProject);
    Assert.AreEqual('IDE', string.Join(';', mProject.Defines), 'Symbole der IDE gelten vor denen der Datei');
  finally
    mBuild.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.StateKnowsFilesAndProject;
var
  mSetup: TCoreWorkspaceSetup;
  mState: TCoreProjectState;
  mFiles: TCoreIndexedFiles;
  mInstall: TCoreInstallInfo;
  mProject: TProjectInfo;
  mDefines: TArray<string>;
begin
  mSetup := nil;
  mState := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mState := TCoreProjectState.Create(mSetup);
    Assert.IsFalse(mState.Project(mProject), 'Vor dem Laden kein Projekt');
    Assert.IsFalse(mState.Defines(mDefines));
    Assert.AreEqual(Int64(-1), mState.Stats.LastIndexMs, 'Noch kein Lauf');
    mSetup.ProjectFile := 'Fest.dproj';
    Assert.AreEqual('Fest.dproj', mState.ProjectFileName, 'Feste Projektdatei vor dem Laden');
    mSetup.ProjectFile := '';
    mInstall := Default(TCoreInstallInfo);
    mInstall.LibraryPaths := TArray<string>.Create('Lib');
    mState.SetProject(ProjectWith(nil, nil), mInstall);
    Assert.AreEqual('P.dproj', mState.ProjectFileName);
    mFiles := Default(TCoreIndexedFiles);
    mFiles.Defines := TArray<string>.Create('X');
    mFiles.SearchPaths := TArray<string>.Create('Such');
    mFiles.ProjectFiles := TArray<string>.Create('C:\P\Haupt.pas');
    mFiles.SearchFiles := TArray<string>.Create('C:\P\Such.pas');
    mState.SetIndexedFiles(mFiles);
    Assert.IsTrue(mState.ContainsFile('c:\p\haupt.pas'), 'Ohne Groß-/Kleinschreibung');
    Assert.IsTrue(mState.ContainsFile('C:\P\Such.pas'), 'Suchpfad-Unit gehört dazu');
    Assert.AreEqual('C:\P\Haupt.pas|C:\P\Such.pas', string.Join('|', mState.OwnFiles));
    Assert.IsFalse(mState.ContainsFile('C:\P\Fremd.pas'));
    Assert.AreEqual('Such;Lib', string.Join(';', mState.IncludePaths), 'Suchpfade, dann Bibliothek');
    Assert.IsTrue(mState.Defines(mDefines));
    Assert.AreEqual('X', string.Join(';', mDefines));
  finally
    mState.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.StateSourceKnowsDefinesAndDeclared;
var
  mSetup: TCoreWorkspaceSetup;
  mState: TCoreProjectState;
  mFiles: TCoreIndexedFiles;
  mIndex: ISymbolIndex;
  mSource: TPascalSource;
begin
  mState := nil;
  mSetup := TCoreWorkspaceSetup.Create;
  try
    mState := TCoreProjectState.Create(mSetup);
    mState.SetProject(ProjectWith(nil, nil), Default(TCoreInstallInfo));
    mFiles := Default(TCoreIndexedFiles);
    mFiles.Defines := TArray<string>.Create('X');
    mState.SetIndexedFiles(mFiles);
    mIndex := TSymbolIndex.Create;
    mIndex.AddUnit(TIndexExtractor.ExtractText('unit Lib;'#10'interface'#10'type TFoo = class end;'#10 +
      'implementation'#10'end.', 'C:\Projekt\Lib.pas', nil));
    mSource := mState.SourceFunc(mIndex)('C:\Projekt\A.pas');
    Assert.AreEqual('X', string.Join(',', mSource.Defines));
    Assert.IsTrue(mSource.Declared('TFoo'));
    Assert.IsFalse(mSource.Declared('TBar'));
    mSource := mState.SourceFunc(nil)('C:\Projekt\A.pas');
    Assert.IsFalse(Assigned(mSource.Declared), 'ohne Index');
  finally
    mState.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.CacheDiscardsFiles;
var
  mFiles: TCoreCacheFiles;
  mLogger: ILogger;
  mSetup: TCoreWorkspaceSetup;
  mEvents: TCoreWorkspaceEvents;
  mCache: TCoreWorkspaceCache;
  mCacheFile: string;
  mProcesses: TArray<TIndexProcessInfo>;
begin
  mFiles := TCoreCacheFiles.Create(TPath.Combine(FFolder, 'p.idx'), TPath.Combine(FFolder, 'l.idx'),
    TPath.Combine(FFolder, 's.idx'), TPath.Combine(FFolder, 'b.idx'));
  TFile.WriteAllText(mFiles.ProjectFile, 'x');
  TFile.WriteAllText(mFiles.LibraryFile, 'x');
  TFile.WriteAllText(mFiles.SearchFile, 'x');
  TFile.WriteAllText(mFiles.LibraryPathFile, 'x');
  mLogger := TLogger.Create;
  TCoreWorkspaceCache.DiscardFiles(mFiles, mLogger)();
  Assert.IsFalse(TFile.Exists(mFiles.ProjectFile));
  Assert.IsFalse(TFile.Exists(mFiles.LibraryFile));
  Assert.IsFalse(TFile.Exists(mFiles.SearchFile));
  Assert.IsFalse(TFile.Exists(mFiles.LibraryPathFile));
  mSetup := nil;
  mEvents := nil;
  mCache := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mEvents := TCoreWorkspaceEvents.Create;
    mCache := TCoreWorkspaceCache.Create('Test', mLogger, mSetup, mEvents);
    Assert.IsFalse(mCache.Processes(mCacheFile, mProcesses), 'Ohne Cache keine Prozesse');
    Assert.IsFalse(mCache.Writes);
    mCache.SetFiles(mFiles);
    Assert.AreEqual(mFiles.LibraryFile, mCache.Files.LibraryFile);
  finally
    mCache.Free;
    mEvents.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.CheckRunReadsExistingCacheWithoutWaiting;
var
  mCache, mMissing: string;
begin
  mCache := TPath.Combine(FFolder, 'index-wait.atlasidx');
  mMissing := TPath.Combine(FFolder, 'index-missing.atlasidx');
  TFile.WriteAllText(mCache, 'x');
  Assert.IsFalse(TCoreIndexRequests.WaitsForWriter(TIndexProcessInfo.cKindCheck, mCache),
    'Prüflauf liest den vorhandenen Cache sofort');
  Assert.IsTrue(TCoreIndexRequests.WaitsForWriter(TIndexProcessInfo.cKindCheck, mMissing),
    'Ohne Cache wartet auch der Prüflauf');
  Assert.IsTrue(TCoreIndexRequests.WaitsForWriter(TIndexProcessInfo.cKindLsp, mCache), 'LSP wartet wie bisher');
  Assert.IsTrue(TCoreIndexRequests.WaitsForWriter(TIndexProcessInfo.cKindMcp, mCache), 'MCP wartet wie bisher');
end;

procedure TCoreWorkspacePartsTests.RequestsKeyAndExclude;
var
  mFiles: TCoreIndexFiles;
  mKey: string;
  mProject: TProjectInfo;
begin
  Assert.IsTrue(TCoreIndexRequests.ExcludedOf(['**/Gen/**'])('C:/P/Gen/A.pas'), 'Muster trifft');
  Assert.IsFalse(TCoreIndexRequests.ExcludedOf(['**/Gen/**'])('C:/P/Src/A.pas'));
  Assert.IsFalse(TCoreIndexRequests.ExcludedOf(nil)('C:/P/Src/A.pas'), 'Ohne Muster nichts ausgeschlossen');
  mFiles := Default(TCoreIndexFiles);
  mFiles.Files := TArray<string>.Create('a.pas');
  mKey := mFiles.Key('sig');
  mFiles.SearchFiles := TArray<string>.Create('b.pas');
  Assert.AreNotEqual(mKey, mFiles.Key('sig'), 'Neue Suchpfad-Unit ändert den Schlüssel');
  mProject := Default(TProjectInfo);
  Assert.AreEqual('C:\Ordner', TCoreIndexRequests.CacheOriginOf(mProject, 'C:\Ordner'), 'Ohne Projekt der Ordner');
  mProject.FileName := 'P.dproj';
  Assert.AreEqual('P.dproj', TCoreIndexRequests.CacheOriginOf(mProject, 'C:\Ordner'));
end;

procedure TCoreWorkspacePartsTests.RuleProjectsMembersAndWarnings;
var
  mProject: TProjectInfo;
  mUnit: TProjectUnit;
begin
  mProject := ProjectWith(nil, nil);
  mUnit.Name := 'U';
  mUnit.FileName := 'U.pas';
  mProject.Units := [mUnit];
  mProject.Properties := [TPair<string, string>.Create('DCC_ConsoleTarget', 'true'),
    TPair<string, string>.Create('DCC_WARNINGS', ' TRUE '), TPair<string, string>.Create('Sonst', 'x')];
  Assert.IsTrue(TCoreRuleProjects.IsMember(mProject, 'u.pas'));
  Assert.IsTrue(TCoreRuleProjects.IsMember(mProject, 'P.dpr'), 'Hauptquelltext gehört dazu');
  Assert.IsFalse(TCoreRuleProjects.IsMember(mProject, 'V.pas'));
  Assert.AreEqual('true', TCoreRuleProjects.ConsoleTargetOf(mProject));
  Assert.AreEqual('WARNINGS=true', string.Join(';', TCoreRuleProjects.ProjectWarningsOf(mProject)));
end;

procedure TCoreWorkspacePartsTests.RuleProjectsMainFactsFollowText;
var
  mProject: TProjectInfo;
  mUnit: TProjectUnit;
  mFacts: TCoreMainSourceFacts;
  mText: string;
  mRead: TProjectReadText;
  mWithout, mWith: TCheckProject;
begin
  mProject := ProjectWith(nil, nil);
  mUnit.Name := 'U';
  mUnit.FileName := 'U.pas';
  mProject.Units := [mUnit];
  mText := 'program P;'#10'uses Vcl.Forms, U;'#10'begin'#10'  Application.CreateForm(TfrmA, frmA);'#10'end.';
  mRead :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := mText;
      Result := True;
    end;
  mFacts := TCoreMainSourceFacts.Create;
  try
    mWithout := TCoreRuleProjects.RuleProjectOf(mProject, 'U.pas', mRead, nil);
    mWith := TCoreRuleProjects.RuleProjectOf(mProject, 'U.pas', mRead, mFacts);
    Assert.AreEqual('frmA', string.Join(',', mWith.AutoCreateForms));
    Assert.AreEqual(Ord(mWithout.Application), Ord(mWith.Application));
    Assert.AreEqual('P', mWith.Name);
    Assert.AreEqual('P.dpr', mWith.ProjectMainSource);
    // Geänderte .dpr: neu gelesen, nicht der gemerkte Stand.
    mText := 'program P;'#10'uses Vcl.Forms, U;'#10'begin'#10'  Application.CreateForm(TfrmB, frmB);'#10'end.';
    Assert.AreEqual('frmB', string.Join(',',
      TCoreRuleProjects.RuleProjectOf(mProject, 'U.pas', mRead, mFacts).AutoCreateForms));
    Assert.AreEqual(0, Integer(Length(TCoreRuleProjects.RuleProjectOf(mProject, 'V.pas', mRead,
      mFacts).AutoCreateForms)), 'keine Unit des Projekts');
  finally
    mFacts.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.RuleProjectsNamingFromIdeContext;
var
  mValue: TJSONValue;
  mContext: TIdeProjectContext;
  mNaming: TProjectNaming;
begin
  mValue := TJSONObject.ParseJSONValue(
    '{"project":"C:\\P\\A.dproj","naming":{"field":"F","local":"m","constant":"c"}}');
  try
    mContext := TIdeProjectContext.FromJson(mValue);
  finally
    mValue.Free;
  end;
  mNaming := TCoreRuleProjects.NamingOf(mContext);
  Assert.IsTrue(mNaming.Known[TProjectNamingKind.Field]);
  Assert.AreEqual('F', mNaming.Prefixes[TProjectNamingKind.Field]);
  Assert.AreEqual('m', mNaming.Prefixes[TProjectNamingKind.Local]);
  Assert.AreEqual('c', mNaming.Prefixes[TProjectNamingKind.Constant]);
  Assert.IsFalse(mNaming.Known[TProjectNamingKind.Parameter]);
end;

procedure TCoreWorkspacePartsTests.JobsWithoutInstallation;
var
  mJob: TCoreCompileJob;
  mError: string;
  mSetup: TMissingUnitSetup;
begin
  Assert.IsFalse(TCoreWorkspaceJobs.CompileJobOf(ProjectWith(nil, nil), Default(TCoreInstallInfo),
    Default(TCompilerSettings), mJob, mError));
  Assert.AreEqual('Delphi-Installation nicht gefunden', mError);
  mSetup := TCoreWorkspaceJobs.MissingUnitSetupOf(ProjectWith(nil, nil), Default(TCoreInstallInfo),
    Default(TCoreWorkspaceFactories));
  Assert.AreEqual('P.dproj', mSetup.Project.FileName);
  Assert.AreEqual(0, Integer(Length(mSetup.Platforms)), 'Ohne Installation keine Plattformen');
  Assert.AreEqual(0, Integer(Length(mSetup.Targets)), 'Ohne Konfigurationen keine Ziele');
end;

procedure TCoreWorkspacePartsTests.GroupOutputsSkipOwnAndUnreadable;
var
  mLogger: ILogger;
  mOutputs: TArray<TUnitLookupGroupOutput>;
begin
  mLogger := TLogger.Create;
  Assert.AreEqual(0, Integer(Length(TCorePackageLookups.GroupOutputsFor('Eigen.dproj', ['Eigen.dproj',
    TPath.Combine(FFolder, 'Fehlt.dproj')], Default(TDprojOptions), nil, mLogger))));
  // Package der Gruppe ohne Ausgabeordner: zählt mit seinem Namen für requires.
  TFile.WriteAllText(TPath.Combine(FFolder, 'Atlas.Text.dproj'), '<Project/>', TEncoding.UTF8);
  mOutputs := TCorePackageLookups.GroupOutputsFor('Eigen.dproj', [TPath.Combine(FFolder, 'Atlas.Text.dproj')],
    Default(TDprojOptions), nil, mLogger);
  Assert.AreEqual(1, Integer(Length(mOutputs)));
  Assert.AreEqual('Atlas.Text', mOutputs[0].ProjectName);
  Assert.AreEqual('', mOutputs[0].DcuFolder);
end;

procedure TCoreWorkspacePartsTests.LoaderFindsProjectFile;
var
  mSetup: TCoreWorkspaceSetup;
  mBuild: TCoreBuildChoice;
  mLoader: TCoreProjectLoader;
  mLogger: ILogger;
  mSettings: TServerSettings;
begin
  TFile.WriteAllText(TPath.Combine(FFolder, 'Einzig.dproj'), '<Project/>');
  mSetup := nil;
  mBuild := nil;
  mLoader := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mLogger := TLogger.Create;
    mBuild := TCoreBuildChoice.Create('Test', mLogger, mSetup);
    mLoader := TCoreProjectLoader.Create('Test', FFolder, '', mLogger, mSetup, mBuild);
    mSettings := Default(TServerSettings);
    Assert.AreEqual(TPath.Combine(FFolder, 'Einzig.dproj'), mLoader.FindProjectFile(mSettings));
    mSetup.ProjectFile := TPath.Combine(FFolder, 'Fehlt.dproj');
    Assert.AreEqual('', mLoader.FindProjectFile(mSettings), 'Feste, fehlende Projektdatei');
  finally
    mLoader.Free;
    mBuild.Free;
    mSetup.Free;
  end;
end;

procedure TCoreWorkspacePartsTests.LoaderResolvesProjectAgainstConfigFolder;
var
  mSetup: TCoreWorkspaceSetup;
  mBuild: TCoreBuildChoice;
  mLoader: TCoreProjectLoader;
  mLogger: ILogger;
  mSettings: TServerSettings;
  mSub: string;
begin
  mSub := TPath.Combine(FFolder, 'Teil');
  TDirectory.CreateDirectory(mSub);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Gruppe.dproj'), '<Project/>');
  mSetup := nil;
  mBuild := nil;
  mLoader := nil;
  try
    mSetup := TCoreWorkspaceSetup.Create;
    mLogger := TLogger.Create;
    mBuild := TCoreBuildChoice.Create('Test', mLogger, mSetup);
    mLoader := TCoreProjectLoader.Create('Test', mSub, IncludeTrailingPathDelimiter(FFolder), mLogger, mSetup,
      mBuild);
    mSettings := Default(TServerSettings);
    mSettings.Project := 'Gruppe.dproj';
    Assert.AreEqual(TPath.Combine(FFolder, 'Gruppe.dproj'), mLoader.FindProjectFile(mSettings));
  finally
    mLoader.Free;
    mBuild.Free;
    mSetup.Free;
  end;
end;

/// <summary>Installation 37.0 mit eigenen Ordnern je Plattform.</summary>
function PlatformFactories: TCoreWorkspaceFactories;
begin
  Result := Default(TCoreWorkspaceFactories);
  Result.InstalledVersions :=
    function: TArray<string>
    begin
      Result := TArray<string>.Create('37.0');
    end;
  Result.Installation :=
    function(const AVersion: string): ILibraryPathProvider
    begin
      Result := TPlatformLibraryPaths.Create;
    end;
end;

procedure TCoreWorkspacePartsTests.LoaderTakesLibraryFoldersOfTheActivePlatform;
var
  mSetup: TCoreWorkspaceSetup;
  mBuild: TCoreBuildChoice;
  mLoader: TCoreProjectLoader;
  mIde: TIdeProjects;
  mLogger: ILogger;
  mContext: TIdeProjectContext;
  mLoaded: TCoreLoadedProject;
  mPlatform: string;
begin
  mContext := Default(TIdeProjectContext);
  mContext.Project := TPath.Combine(FFolder, 'Einzig.dproj');
  mContext.BdsVersion := '37.0';
  TFile.WriteAllText(mContext.Project, '<Project/>');
  mLogger := TLogger.Create;
  mBuild := nil;
  mLoader := nil;
  mIde := TIdeProjects.Create;
  mSetup := TCoreWorkspaceSetup.Create;
  try
    mSetup.Factories := PlatformFactories;
    mSetup.IdeProjects := mIde;
    mBuild := TCoreBuildChoice.Create('Test', mLogger, mSetup);
    mLoader := TCoreProjectLoader.Create('Test', FFolder, '', mLogger, mSetup, mBuild);
    for mPlatform in TArray<string>.Create('Win32', 'Win64', 'Android64') do
    begin
      mContext.Platform := mPlatform;
      Assert.IsTrue(mIde.Update(mContext), 'neuer Kontext');
      Assert.IsTrue(mLoader.Load(mContext.Project, TServerSettings.Default, mLoaded));
      Assert.AreEqual('Lib-' + mPlatform + ';Quellen-' + mPlatform, string.Join(';', mLoaded.LibraryPaths));
    end;
  finally
    mLoader.Free;
    mBuild.Free;
    mSetup.Free;
    mIde.Free;
  end;
  mLoaded := Default(TCoreLoadedProject);
end;

procedure TCoreWorkspacePartsTests.RequestsShareLibraryPathCache;
var
  mLoaded: TCoreLoadedProject;
  mTarget: TCoreRequestTarget;
  mFirst, mSecond, mOther: TIndexRequest;
begin
  mLoaded := Default(TCoreLoadedProject);
  mLoaded.Version := '37.0';
  mLoaded.Installation := TFakeLibraryPaths.Create;
  mLoaded.CompilerLibraryPaths := mLoaded.Installation.LibraryPaths('Win64');
  mLoaded.Project.FileName := 'C:\P\Eins.dproj';
  mTarget := Default(TCoreRequestTarget);
  mTarget.CacheRoot := 'C:\Cache';
  mFirst := TCoreIndexRequests.RequestOf(mLoaded, Default(TCoreIndexFiles), mTarget);
  mLoaded.Project.FileName := 'C:\P\Zwei.dproj';
  mSecond := TCoreIndexRequests.RequestOf(mLoaded, Default(TCoreIndexFiles), mTarget);
  mLoaded.Project.Defines := TArray<string>.Create('DEBUG');
  mOther := TCoreIndexRequests.RequestOf(mLoaded, Default(TCoreIndexFiles), mTarget);
  Assert.AreNotEqual('', mFirst.LibraryPathCacheFile);
  Assert.AreEqual(mFirst.LibraryPathCacheFile, mSecond.LibraryPathCacheFile, 'gleiche Defines: ein Cache');
  Assert.AreNotEqual(mFirst.CacheFile, mFirst.LibraryPathCacheFile);
  Assert.AreNotEqual(mFirst.LibraryPathCacheFile, mOther.LibraryPathCacheFile, 'andere Defines: eigener Cache');
  mLoaded.Installation := nil;
  mOther := TCoreIndexRequests.RequestOf(mLoaded, Default(TCoreIndexFiles), mTarget);
  Assert.AreEqual('', mOther.LibraryPathCacheFile, 'ohne Installation keiner');
  mLoaded := Default(TCoreLoadedProject);
  mFirst := Default(TIndexRequest);
  mSecond := Default(TIndexRequest);
  mOther := Default(TIndexRequest);
end;

initialization
  TDUnitX.RegisterTestFixture(TCoreWorkspacePartsTests);

end.
