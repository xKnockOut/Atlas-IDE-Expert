unit Core.Linter.Parts.Tests;

// Teile des Linter-Modus (#95): Ziel und Einstellungen, Dateien, Baseline (#97), gespeicherte Abfragen (#1351),
// Formatieren (#1358), Befehlszeile der Prüfung, Berichte (#66, #68), Projekt einer Datei (#1112), Testprogramme
// (#1353), Sammelkorrektur (#1352) und Architekturübersicht (#1118). Die Befehle selbst prüft Shell.Linter.Tests
// über TLinterShell; Core.Linter.Changes und Core.Linter.Hotspots brauchen eine Versionsverwaltung und laufen
// nur dort mit.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterPartsTests = class
  private
    FFolder: string;
    function Path(const AName: string): string;
    procedure WriteFile(const AName, AText: string);
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    /// <summary>Fehlendes Ziel scheitert; ohne Ziel gilt der aktuelle Ordner; Titel ohne Endung.</summary>
    [Test]
    procedure TargetResolvesFolderAndFile;
    /// <summary>atlas.json wird nach oben bis zum Stamm des Repositorys gesucht.</summary>
    [Test]
    procedure ConfigFileFoundUpToRepositoryRoot;
    /// <summary>Read liest dieselben Einstellungen wie Load, lässt aber die Statusdatei in Ruhe (#2585): Im laufenden
    /// Server gilt deren Schalter aus dem Arbeitsbereich.</summary>
    [Test]
    procedure ReadSettingsLeavesTheStatusFileAlone;
    /// <summary>--profile vor profile.cli vor profile; Filter aus der Befehlszeile; --source-root gewinnt.</summary>
    [Test]
    procedure ProfileFilterAndSourceRoot;
    /// <summary>Arbeitsthreads: --threads vor checkThreads, nie mehr als Dateien, 0 wählt mindestens einen.</summary>
    [Test]
    procedure ThreadsFromCommandLineAndSetting;
    [Test]
    procedure FilesKindsAndFolderCollect;
    /// <summary>.dpr-Texte und nicht lesbare Dateien; Index aus den Dateien.</summary>
    [Test]
    procedure FilesProgramsReadTextAndIndex;
    /// <summary>Include-Dateien kommen von der Platte oder über den übergebenen Leser (#2585).</summary>
    [Test]
    procedure IncludesComeFromDiskOrTheReader;
    /// <summary>Mit den Quelltexten geht auch der übergebene Leser; er hält ungespeicherte Texte (#2585).</summary>
    [Test]
    procedure SourcesReleaseTheReader;
    /// <summary>Regeln bekommen Pfade relativ zur atlas.json, außerhalb davon den Ersatz.</summary>
    [Test]
    procedure RulePathRelativeToConfiguration;
    /// <summary>--update-baseline schreibt unter dem neuen Namen; eine genannte fehlende Baseline scheitert.</summary>
    [Test]
    procedure BaselinePathAndLoad;
    /// <summary>Nur neue Treffer; nicht mehr gefundene tragen den Standard-Schweregrad und durchlaufen den Filter.
    /// </summary>
    [Test]
    procedure BaselineNewAndKeptMarks;
    [Test]
    procedure QueryResolvesSavedQueries;
    /// <summary>findings bei --query (#3924): Treffer der Regeln je Zeile, nur für gefragte Dateien geprüft.
    /// </summary>
    [Test]
    procedure QueryCountsFindingsOfTheRules;
    /// <summary>findings bei --query: Profil und Filter der Kommandozeile gelten wie bei --check.</summary>
    [Test]
    procedure QueryUsesProfileAndFilterLikeCheck;
    [Test]
    procedure FormattingKindOf;
    [Test]
    procedure CheckValidate;
    [Test]
    procedure ReportsSlashPathAndMetrics;
    /// <summary>Ohne Gruppe nur Dateiname und Formulare; mit testUnits.project dessen .dpr.</summary>
    [Test]
    procedure ProjectOfAndTestPrograms;
    /// <summary>Ohne Regeln keine Treffer; die Ausgabe schreibt UTF-8 ohne BOM.</summary>
    [Test]
    procedure FixCheckAndUtf8Output;
    /// <summary>Anhängen an eine nicht schreibbare Datei (GITHUB_STEP_SUMMARY im Container) meldet nur.</summary>
    [Test]
    procedure AppendingSurvivesMissingFolder;
    [Test]
    procedure ArchitectureOverviewOfFolder;
    /// <summary>--timings nennt Units anonym (name#N), im Klartext nur mit --log-names (#1478).</summary>
    [Test]
    procedure TimingsHideUnitNamesWithoutLogNames;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.Group,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Formatting.Output,
  Atlas.Common.Index.Contract,
  Atlas.Common.Architecture.Overview.Model,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.Query.Contract,
  Core.CommandLine,
  Core.Linter.Host,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Index,
  Core.Linter.Baseline,
  Core.Linter.Reports,
  Core.Linter.Architecture,
  Core.Linter.Query,
  Core.Linter.Formatting,
  Core.Linter.AffectedTests,
  Core.Linter.Fix,
  Atlas.Tests.TempFolder,
  Atlas.Common.Logging.Providers.Logger,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Index.SymbolIndex,
  Core.Bootstrap,
  Core.WorkspaceGroup,
  Shell.Composition.Platform,
  Shell.Linter,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Testing.TestUnits.Settings,
  Atlas.Common.Query.SavedQueries.Settings,
  Atlas.Common.Documents.FileEncoding;

{ TLinterPartsTests }

function TLinterPartsTests.Path(const AName: string): string;
begin
  // Namen mit \ für alle Plattformen.
  Result := TPath.Combine(FFolder, StringReplace(AName, '\', PathDelim, [rfReplaceAll]));
end;

procedure TLinterPartsTests.WriteFile(const AName, AText: string);
begin
  ForceDirectories(ExtractFileDir(Path(AName)));
  TFile.WriteAllText(Path(AName), AText, TEncoding.UTF8);
end;

procedure TLinterPartsTests.SetUp;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-linter-parts-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TLinterPartsTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TLinterPartsTests.TargetResolvesFolderAndFile;
var
  mTarget: TLinterTarget;
begin
  Assert.IsFalse(TLinterTarget.Resolve(Path('Fehlt'), mTarget));
  Assert.IsTrue(TLinterTarget.Resolve(FFolder, mTarget));
  Assert.IsTrue(mTarget.IsFolder);
  Assert.AreEqual(TPath.GetFullPath(FFolder), mTarget.ConfigRoot);
  Assert.AreEqual(ExtractFileName(FFolder), mTarget.Title);
  WriteFile('Src\Haupt.dproj', '<Project/>');
  Assert.IsTrue(TLinterTarget.Resolve(Path('Src\Haupt.dproj'), mTarget));
  Assert.IsFalse(mTarget.IsFolder);
  Assert.AreEqual(TPath.GetFullPath(Path('Src')), mTarget.ConfigRoot);
  Assert.AreEqual('Haupt', mTarget.Title);
  Assert.IsTrue(TLinterTarget.ResolveOrCurrent('', mTarget));
  Assert.AreEqual(GetCurrentDir, mTarget.Target);
end;

procedure TLinterPartsTests.ConfigFileFoundUpToRepositoryRoot;
begin
  TDirectory.CreateDirectory(Path('Repo\.git'));
  TDirectory.CreateDirectory(Path('Repo\A\B'));
  // Ohne Datei bleibt der Name im Ordner des Ziels.
  Assert.AreEqual(TPath.Combine(Path('Repo\A\B'), cConfigurationFileName),
    TLinterSettings.ConfigFileOf(Path('Repo\A\B')));
  WriteFile('Repo\' + cConfigurationFileName, '{}');
  Assert.AreEqual(IncludeTrailingPathDelimiter(Path('Repo')) + cConfigurationFileName,
    TLinterSettings.ConfigFileOf(Path('Repo\A\B')));
  // Über dem Stamm des Repositorys wird nicht gesucht.
  WriteFile(cConfigurationFileName, '{}');
  TDirectory.CreateDirectory(Path('Repo\A\.git'));
  Assert.AreEqual(TPath.Combine(Path('Repo\A\B'), cConfigurationFileName),
    TLinterSettings.ConfigFileOf(Path('Repo\A\B')));
end;

procedure TLinterPartsTests.ReadSettingsLeavesTheStatusFileAlone;
var
  mBefore: Boolean;
begin
  WriteFile(cConfigurationFileName, '{"profile": "strict"}');
  mBefore := TServerActivity.Shared.Enabled;
  try
    TServerActivity.Shared.Enabled := False;
    Assert.AreEqual('strict', TLinterSettings.Read(FFolder).Profile);
    Assert.IsFalse(TServerActivity.Shared.Enabled);
    // Load nimmt server.statusFile, ohne Angabe an.
    Assert.AreEqual('strict', TLinterSettings.Load(FFolder).Profile);
    Assert.IsTrue(TServerActivity.Shared.Enabled);
  finally
    TServerActivity.Shared.Enabled := mBefore;
  end;
end;

procedure TLinterPartsTests.ProfileFilterAndSourceRoot;
var
  mSettings: TServerSettings;
  mFilter: TFindingFilter;
begin
  mSettings := TServerSettings.Default;
  mSettings.Profile := 'basis';
  mSettings.CliProfile := 'ci';
  TLinterSettings.ApplyProfile(TCommandLineOptions.Parse(['--check', FFolder]), mSettings);
  Assert.AreEqual('ci', mSettings.Profile, 'profile.cli');
  TLinterSettings.ApplyProfile(TCommandLineOptions.Parse(['--check', FFolder, '--profile', 'strict']), mSettings);
  Assert.AreEqual('strict', mSettings.Profile, '--profile');
  mFilter := TLinterSettings.FilterOf(TCommandLineOptions.Parse(['--check', FFolder, '--units', 'A']));
  Assert.IsTrue(mFilter.AcceptsFile('Src/A.pas'));
  Assert.IsFalse(mFilter.AcceptsFile('Src/B.pas'));
  Assert.AreEqual(ExcludeTrailingPathDelimiter(TPath.GetFullPath(FFolder)),
    TLinterSettings.SourceRootOf(TCommandLineOptions.Parse(['--check', FFolder, '--source-root', FFolder]), '/x'));
end;

procedure TLinterPartsTests.ThreadsFromCommandLineAndSetting;
var
  mSettings: TServerSettings;
begin
  mSettings := Default(TServerSettings);
  mSettings.CheckThreads := 3;
  Assert.AreEqual(3, TLinterSettings.ThreadsFor(TCommandLineOptions.Parse(['--check', FFolder]), mSettings, 10));
  Assert.AreEqual(2, TLinterSettings.ThreadsFor(TCommandLineOptions.Parse(['--check', FFolder]), mSettings, 2));
  Assert.AreEqual(5, TLinterSettings.ThreadsFor(TCommandLineOptions.Parse(['--check', FFolder, '--threads', '5']),
    mSettings, 10));
  Assert.IsTrue(TLinterSettings.ThreadsFor(TCommandLineOptions.Parse(['--check', FFolder, '--threads', '0']),
    mSettings, 10) >= 1);
end;

procedure TLinterPartsTests.FilesKindsAndFolderCollect;
var
  mRoot: string;
  mSources: TPascalSourceFunc;
begin
  Assert.IsTrue(TLinterFiles.IsSourceFile('A.PAS'));
  Assert.IsTrue(TLinterFiles.IsSourceFile('P.dpk'));
  Assert.IsFalse(TLinterFiles.IsSourceFile('F.dfm'));
  Assert.IsTrue(TLinterFiles.IsReportFile('bericht.HTML'));
  Assert.IsFalse(TLinterFiles.IsReportFile('bericht.txt'));
  WriteFile('Src\A.pas', 'unit A; interface implementation end.');
  WriteFile('Src\Sub\B.dpr', 'program B; begin end.');
  WriteFile('Src\C.txt', 'x');
  Assert.AreEqual(2, Integer(Length(TLinterFiles.Collect(Path('Src'), TServerSettings.Default,
    TLinterShell.Host.InstalledVersions, nil, mRoot, mSources))));
  Assert.AreEqual(TPath.GetFullPath(Path('Src')), mRoot);
  Assert.AreEqual(1, Integer(Length(TLinterFiles.Collect(Path('Src\A.pas'), TServerSettings.Default,
    TLinterShell.Host.InstalledVersions, nil, mRoot, mSources))), 'einzelne Datei');
  Assert.IsTrue(Assigned(mSources));
end;

procedure TLinterPartsTests.RulePathRelativeToConfiguration;
begin
  Assert.AreEqual('Src' + PathDelim + 'A.pas', TLinterFiles.RulePathOf(FFolder, Path('Src\A.pas'), 'A.pas'));
  Assert.AreEqual('A.pas', TLinterFiles.RulePathOf('', Path('Src\A.pas'), 'A.pas'));
  Assert.AreEqual('A.pas', TLinterFiles.RulePathOf(Path('Anderer'), Path('Src\A.pas'), 'A.pas'));
  Assert.AreEqual(FFolder, TLinterSettings.ConfigFolderOf(FFolder));
end;

procedure TLinterPartsTests.FilesProgramsReadTextAndIndex;
var
  mText: string;
  mIndex: ISymbolIndex;
  mFiles: TArray<string>;
begin
  WriteFile('A.pas', 'unit A; interface type TA = class end; implementation end.');
  WriteFile('P.dpr', 'program P; begin end.');
  mFiles := TArray<string>.Create(Path('A.pas'), Path('P.dpr'));
  Assert.AreEqual(1, Integer(Length(TLinterFiles.Programs(mFiles, nil))));
  Assert.IsTrue(TLinterFiles.Programs(mFiles, nil)[0].StartsWith('program P'));
  Assert.AreEqual(0, Integer(Length(TLinterFiles.Packages(mFiles, nil))));
  Assert.IsFalse(TLinterFiles.ReadText(Path('Fehlt.pas'), nil, mText));
  Assert.AreEqual('', mText);
  mIndex := TLinterFiles.IndexOf(mFiles + [Path('Fehlt.pas')], TLinterFiles.DiskSourcesOf(nil, nil, nil), nil);
  Assert.AreEqual(2, mIndex.UnitCount, 'die fehlende Datei fällt weg');
end;

procedure TLinterPartsTests.IncludesComeFromDiskOrTheReader;
var
  mSource: TPascalSource;
  mFileName, mText: string;
begin
  WriteFile('Teil.inc', 'Platte');
  mSource := TLinterFiles.DiskSourcesOf(['PROBE'], nil, nil)(Path('A.pas'));
  Assert.AreEqual('PROBE', mSource.Defines[0]);
  Assert.IsTrue(mSource.ResolveInclude('Teil.inc', Path('A.pas'), mFileName, mText));
  Assert.AreEqual('Platte', mText);
  mSource := TLinterFiles.SourcesOf(nil, nil,
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := 'Editor ' + ExtractFileName(AFileName);
      Result := True;
    end)(Path('A.pas'));
  Assert.IsTrue(mSource.ResolveInclude('Teil.inc', Path('A.pas'), mFileName, mText));
  Assert.AreEqual(Path('Teil.inc'), mFileName);
  Assert.AreEqual('Editor Teil.inc', mText);
end;

/// <summary>Leser, der AProbe hält, solange es ihn gibt.</summary>
function ReaderHolding(const AProbe: IInterface): TProjectReadText;
begin
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := AProbe <> nil;
    end;
end;

/// <summary>Bindet AInclude über einen Leser mit AProbe ein. Eigene Routine: Zwischenergebnisse leben bis zu ihrem Ende.
/// </summary>
procedure IncludeWithReader(const AInclude: string; const AProbe: IInterface);
var
  mSources: TPascalSourceFunc;
  mFileName, mText: string;
begin
  mSources := TLinterFiles.SourcesOf(nil, nil, ReaderHolding(AProbe));
  Assert.IsTrue(mSources(AInclude).ResolveInclude(ExtractFileName(AInclude), AInclude, mFileName, mText));
end;

procedure TLinterPartsTests.SourcesReleaseTheReader;
var
  mObject: TInterfacedObject;
  mProbe: IInterface;
begin
  WriteFile('Teil.inc', 'Platte');
  mObject := TInterfacedObject.Create;
  mProbe := mObject;
  IncludeWithReader(Path('Teil.inc'), mProbe);
  Assert.AreEqual(1, Integer(mObject.RefCount));
end;

procedure TLinterPartsTests.BaselinePathAndLoad;
var
  mBaseline: IRuleBaseline;
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--check', FFolder, '--update-baseline']);
  Assert.AreEqual(TPath.Combine(FFolder, cBaselineFileName), TLinterBaseline.PathOf(mOptions, FFolder));
  Assert.IsTrue(TLinterBaseline.Load(mOptions, Path('Fehlt.json'), mBaseline), 'Neuschreiben ohne alte Datei');
  Assert.IsNull(mBaseline);
  mOptions := TCommandLineOptions.Parse(['--check', FFolder, '--baseline', Path('Fehlt.json')]);
  Assert.AreEqual(Path('Fehlt.json'), TLinterBaseline.PathOf(mOptions, FFolder));
  Assert.IsFalse(TLinterBaseline.Load(mOptions, Path('Fehlt.json'), mBaseline));
  // Ohne --baseline ist eine fehlende Datei keine Baseline.
  mOptions := TCommandLineOptions.Parse(['--check', FFolder]);
  Assert.IsTrue(TLinterBaseline.Load(mOptions, TLinterBaseline.PathOf(mOptions, FFolder), mBaseline));
  Assert.IsNull(mBaseline);
end;

function MarkOf(AState: TBaselineState; const ARuleId: string): TBaselineMark;
begin
  Result := Default(TBaselineMark);
  Result.State := AState;
  Result.Finding.RuleId := ARuleId;
  Result.Finding.Severity := TRuleSeverity.Error;
end;

procedure TLinterPartsTests.BaselineNewAndKeptMarks;
var
  mMarks, mKept: TArray<TBaselineMark>;
  mFilter: TLinterMarkFilter;
  mRule: TFindingRuleInfo;
begin
  mMarks := TArray<TBaselineMark>.Create(MarkOf(TBaselineState.New, 'neu'),
    MarkOf(TBaselineState.Unchanged, 'alt'), MarkOf(TBaselineState.Absent, 'weg'));
  Assert.AreEqual(1, Integer(Length(TLinterBaseline.NewFindings(mMarks))));
  Assert.AreEqual('neu', TLinterBaseline.NewFindings(mMarks)[0].RuleId);
  mRule := Default(TFindingRuleInfo);
  mRule.Id := 'weg';
  mRule.DefaultSeverity := TRuleSeverity.Warning;
  mFilter := Default(TLinterMarkFilter);
  mFilter.Settings := TServerSettings.Default;
  mFilter.Rules := TArray<TFindingRuleInfo>.Create(mRule);
  mKept := TLinterBaseline.KeptMarks(mMarks, mFilter, Path('A.pas'));
  Assert.AreEqual(3, Integer(Length(mKept)));
  Assert.AreEqual<TRuleSeverity>(TRuleSeverity.Warning, mKept[2].Finding.Severity, 'Standard-Schweregrad der Regel');
  mFilter.Filter.MinSeverity := TRuleSeverity.Error;
  Assert.AreEqual(2, Integer(Length(TLinterBaseline.KeptMarks(mMarks, mFilter, Path('A.pas')))), 'Filter');
end;

procedure TLinterPartsTests.QueryResolvesSavedQueries;
var
  mSettings: TServerSettings;
  mSaved: TSavedQuery;
  mQuery: TLinterQueryText;
  mSavedQuery: TSavedQuerySettings;
begin
  mSaved := Default(TSavedQuery);
  mSaved.Name := 'Leer';
  mSaved.Query := 'classes where methods = 0';
  mSaved.FailIfAny := True;
  mSettings := TServerSettings.Default;
  mSavedQuery := TSavedQuerySettings.From(mSettings);
  mSavedQuery.Items := TArray<TSavedQuery>.Create(mSaved);
  mSavedQuery.StoreIn(mSettings);
  Assert.IsTrue(TLinterQuery.Resolve('  units  ', False, mSettings, mQuery));
  Assert.AreEqual('units', mQuery.Text);
  Assert.IsFalse(mQuery.FailOnMatch);
  Assert.IsTrue(TLinterQuery.Resolve('@leer', False, mSettings, mQuery));
  Assert.AreEqual(mSaved.Query, mQuery.Text);
  Assert.IsTrue(mQuery.FailOnMatch, 'failIfAny');
  Assert.IsFalse(TLinterQuery.Resolve('@fehlt', False, mSettings, mQuery));
  // Mitgelieferte Kurzform (#3924): bleibt stehen, die Auswertung schreibt sie aus.
  Assert.IsTrue(TLinterQuery.Resolve('@examples TFoo', False, mSettings, mQuery));
  Assert.AreEqual('@examples TFoo', mQuery.Text);
  Assert.IsFalse(mQuery.FailOnMatch);
end;

procedure TLinterPartsTests.FormattingKindOf;
var
  mKind: TFormatOutputKind;
begin
  Assert.IsTrue(TLinterFormatting.KindOf(TCommandLineOptions.Parse(['--check', FFolder, '--format-check']),
    mKind));
  Assert.AreEqual<TFormatOutputKind>(TFormatOutputKind.Text, mKind);
  Assert.IsTrue(TLinterFormatting.KindOf(TCommandLineOptions.Parse(['--check', FFolder, '--format-check',
    '--format', 'json']), mKind));
  Assert.AreEqual<TFormatOutputKind>(TFormatOutputKind.Json, mKind);
  Assert.IsTrue(TLinterFormatting.KindOf(TCommandLineOptions.Parse(['--check', FFolder, '--format-check',
    '--format', 'diff']), mKind));
  Assert.AreEqual<TFormatOutputKind>(TFormatOutputKind.Diff, mKind);
  Assert.IsFalse(TLinterFormatting.KindOf(TCommandLineOptions.Parse(['--check', FFolder, '--format-check',
    '--format', 'sarif']), mKind));
  Assert.IsFalse(TLinterFormatting.KindOf(TCommandLineOptions.Parse(['--check', FFolder, '--format-check',
    '--metrics']), mKind));
end;

procedure TLinterPartsTests.CheckValidate;
begin
  Assert.IsTrue(TLinterSettings.Validate(TCommandLineOptions.Parse(['--check', FFolder])));
  Assert.IsFalse(TLinterSettings.Validate(TCommandLineOptions.Parse(['--check', FFolder, '--metrics', '--todos'])));
  Assert.IsFalse(TLinterSettings.Validate(TCommandLineOptions.Parse(['--check', FFolder, '--metrics', '--format',
    'sarif'])));
end;

procedure TLinterPartsTests.ReportsSlashPathAndMetrics;
begin
  Assert.AreEqual('Src/A.pas', TLinterReports.SlashPath('Src\A.pas'));
  Assert.AreEqual('Src/A.pas', TLinterReports.MetricsOf('Src\A.pas',
    'unit A; interface implementation procedure P; begin end; end.').Path);
  Assert.AreEqual(1, Integer(Length(TLinterReports.TodosOf('A.pas', '// TODO: weiter' + sLineBreak + 'unit A;',
    TServerSettings.Default))));
  Assert.AreEqual(0, Integer(Length(TLinterReports.TodosOf('A.pas', 'unit A;', TServerSettings.Default))));
  Assert.AreNotEqual('', TLinterReports.TodosText(nil, True, 'T'), 'JSON auch ohne Einträge');
end;

procedure TLinterPartsTests.ProjectOfAndTestPrograms;
var
  mProject: TCheckProject;
  mSettings: TServerSettings;
  mPrograms: TArray<string>;
  mTestUnit: TTestUnitSettings;
begin
  mProject := TLinterIndex.ProjectOf(Path('A.pas'), nil, nil, nil, nil);
  Assert.AreEqual(TPath.GetFullPath(Path('A.pas')), mProject.FileName);
  Assert.AreEqual('', mProject.Name);
  mSettings := TServerSettings.Default;
  mTestUnit := TTestUnitSettings.From(mSettings);
  mTestUnit.Project := TPath.Combine('Tests', 'Alle.dproj');
  mTestUnit.StoreIn(mSettings);
  mPrograms := TLinterAffectedTests.ProgramsOf(FFolder, FFolder, mSettings, nil, nil);
  Assert.AreEqual(1, Integer(Length(mPrograms)));
  Assert.AreEqual(TPath.GetFullPath(Path('Tests\Alle.dpr')), mPrograms[0]);
end;

/// <summary>Abfrage AQuery über den Ordner AFolder ohne Filter.</summary>
function QueryFolder(const AFolder: string; const ASettings: TServerSettings; const AQuery: string;
  const AHost: TCoreLinterHost): TQueryResult;
begin
  Result := TLinterQuery.InFolder(TLinterQueryScope.Create(AFolder, AFolder, ASettings), AQuery, AHost);
end;

procedure TLinterPartsTests.QueryCountsFindingsOfTheRules;
const
  cUnit = 'unit %s;'#10'interface'#10'type'#10'  TFoo%s = class end;'#10'  T%s = class(TFoo%s) end;'#10 +
    'implementation'#10'end.'#10;
var
  mHost: TCoreLinterHost;
  mSettings: TServerSettings;
  mChecked: TArray<string>;
  mResult: TQueryResult;
begin
  WriteFile('A.pas', Format(cUnit, ['A', '', 'A', '']));
  WriteFile('Sub\B.pas', Format(cUnit, ['B', '2', 'B', '2']));
  mSettings := TServerSettings.Default;
  mHost := Default(TCoreLinterHost);
  mHost.InstalledVersions :=
    function: TArray<string>
    begin
      Result := nil;
    end;
  mHost.Rules.CheckAll :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      mChecked := mChecked + [ARelativePath];
      Result := [Default(TRuleFinding), Default(TRuleFinding)];
      Result[0].Range.StartPos.Line := 4;
      Result[1].Range.StartPos.Line := 1;
    end;
  mResult := QueryFolder(FFolder, mSettings, 'usages where symbol = TFoo and findings = 1', mHost);
  Assert.AreEqual('', mResult.Error);
  Assert.AreEqual(1, mResult.Total);
  Assert.AreEqual('A.pas', mResult.Rows[0].Path);
  // Nur die Datei mit der Verwendung wird geprüft, und nur einmal.
  Assert.AreEqual('A.pas', string.Join(',', mChecked));
  // Ohne das Feld prüft niemand; ohne Regeln bleibt es leer.
  mChecked := nil;
  Assert.AreEqual(1, QueryFolder(FFolder, mSettings, 'usages where symbol = TFoo', mHost).Total);
  Assert.AreEqual(0, Integer(Length(mChecked)));
  mHost.Rules.CheckAll := nil;
  Assert.AreEqual(0, QueryFolder(FFolder, mSettings, 'usages where symbol = TFoo and findings = 1', mHost).Total);
end;

/// <summary>Arbeitsbereich ohne Projekt mit dem Ordner ARoot.</summary>
function NewGroup(const ARoot: string; const AIndex: ISymbolIndex): TCoreWorkspaceGroup;
begin
  Result := TCoreWorkspaceGroup.Create(ARoot, TDocumentStore.Create, TLogger.Create, AIndex, 'atlas-test-query',
    TShellPlatformAdapters.WorkspaceFactories(nil),
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBootstrap.ReadSourceText(AFileName, nil, AText);
    end);
end;

procedure TLinterPartsTests.QueryUsesProfileAndFilterLikeCheck;
const
  cUnit = 'unit A;'#10'interface'#10'type'#10'  TFoo = class end;'#10'  TA = class(TFoo) end;'#10 +
    'implementation'#10'end.'#10;
var
  mHost: TCoreLinterHost;
  mProfile: string;

  function Count(const AArguments: TArray<string>): string;
  var
    mFile: string;
  begin
    mFile := Path('Ergebnis.csv');
    mProfile := '';
    Assert.AreEqual(0, TLinterQuery.Run(TCommandLineOptions.Parse(TArray<string>.Create('--check', FFolder,
      '--no-index', '--query', 'usages where symbol = TFoo and findings > 0', '--format', 'csv', '--output', mFile) +
      AArguments), mHost));
    Result := IntToStr(Length(TFile.ReadAllLines(mFile)) - 1);
  end;

begin
  WriteFile('A.pas', cUnit);
  WriteFile('atlas.json', '{"profile": {"editor": "fast", "cli": "strict"}}');
  mHost := Default(TCoreLinterHost);
  mHost.Encodings := TFileEncodingDefaults.Create;
  mHost.NewGroup := NewGroup;
  mHost.InstalledVersions :=
    function: TArray<string>
    begin
      Result := nil;
    end;
  mHost.Rules.CheckAll :=
    function(const ASettings: TServerSettings; const ARelativePath, AText: string; const AProject: TCheckProject;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>
    begin
      mProfile := ASettings.Profile;
      Result := [Default(TRuleFinding)];
      Result[0].Range.StartPos.Line := 4;
      Result[0].RuleId := 'empty-except';
      Result[0].Severity := TRuleSeverity.Warning;
    end;
  Assert.AreEqual('1', Count(nil));
  Assert.AreEqual('strict', mProfile, 'cliProfile wie bei --check');
  Assert.AreEqual('1', Count(['--profile', 'security']));
  Assert.AreEqual('security', mProfile);
  Assert.AreEqual('1', Count(['--rules', 'empty-except']));
  Assert.AreEqual('0', Count(['--rules', 'line-length']));
  Assert.AreEqual('0', Count(['--min-severity', 'error']));
end;

procedure TLinterPartsTests.FixCheckAndUtf8Output;
var
  mCheck: TLinterFixCheck;
  mFunc: TBulkFixCheck;
  mBytes: TBytes;
begin
  mCheck := Default(TLinterFixCheck);
  mCheck.Settings := TServerSettings.Default;
  mCheck.RelativePath := 'A.pas';
  mCheck.FileName := Path('A.pas');
  mCheck.Source := TLinterFiles.DiskSourcesOf(nil, nil, nil)(Path('A.pas'));
  mFunc := TLinterFix.CheckFunc(mCheck);
  Assert.AreEqual(0, Integer(Length(mFunc('unit A; interface implementation end.', Default(TBulkFixLineMap)))));
  TLinterOutput.SaveUtf8(Path('aus.txt'), 'Grüße');
  mBytes := TFile.ReadAllBytes(Path('aus.txt'));
  Assert.AreEqual(Integer(Length(TEncoding.UTF8.GetBytes('Grüße'))), Integer(Length(mBytes)), 'ohne BOM');
end;

procedure TLinterPartsTests.AppendingSurvivesMissingFolder;
begin
  TLinterOutput.AppendUtf8(Path('summary.md'), 'eins ');
  TLinterOutput.AppendUtf8(Path('summary.md'), 'zwei');
  Assert.AreEqual('eins zwei', TFile.ReadAllText(Path('summary.md'), TEncoding.UTF8));
  // Darf nicht auslösen: Der Lauf endete sonst mit Exit-Code 3 statt mit dem der Treffer.
  TLinterOutput.AppendUtf8(TPath.Combine(Path('fehlt'), 'summary.md'), 'drei');
  Assert.IsFalse(TDirectory.Exists(Path('fehlt')));
end;

procedure TLinterPartsTests.ArchitectureOverviewOfFolder;
var
  mTarget: TLinterTarget;
  mOverview: TArchitectureOverview;
begin
  WriteFile('Src\A.pas', 'unit A; interface uses B; implementation end.');
  WriteFile('Src\B.pas', 'unit B; interface implementation end.');
  Assert.IsTrue(TLinterTarget.Resolve(Path('Src'), mTarget));
  mOverview := TLinterArchitecture.OverviewOf(mTarget, TServerSettings.Default, TLinterShell.Host);
  Assert.AreEqual(2, Integer(Length(mOverview.Units)));
end;

procedure TLinterPartsTests.TimingsHideUnitNamesWithoutLogNames;
var
  mOptions: TCommandLineOptions;
  mTimings: TCheckTimings;
  mProfiler: TCheckProfiler;
  mText: string;
begin
  mTimings := Default(TCheckTimings);
  mTimings.IndexMs := 100;
  mProfiler := TCheckProfiler.Create;
  try
    mProfiler.BeginRun(Now);
    mProfiler.AddUnit('C:\MarkerOrdner\MarkerUnitKunde.pas', 1000);
    mProfiler.FinishRun(1);
    mTimings.Profile := mProfiler.Snapshot(TCheckRunProfile.cTop);
  finally
    mProfiler.Free;
  end;
  mOptions := Default(TCommandLineOptions);
  mText := TLinterOutput.TimingsText(mOptions, mTimings);
  Assert.IsFalse(mText.Contains('MarkerUnitKunde'), mText);
  Assert.IsFalse(mText.Contains('MarkerOrdner'), mText);
  Assert.IsTrue(mText.Contains('anonymisiert'), mText);
  mOptions.TimingsFile := 'profil.json';
  mText := TLinterOutput.TimingsText(mOptions, mTimings);
  Assert.IsFalse(mText.Contains('MarkerUnitKunde'), mText);
  Assert.IsTrue(mText.Contains('"anonymized"'), mText);
  mOptions.TimingsFile := '';
  mOptions.LogNames := True;
  mText := TLinterOutput.TimingsText(mOptions, mTimings);
  Assert.IsTrue(mText.Contains('MarkerUnitKunde'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterPartsTests);

end.
