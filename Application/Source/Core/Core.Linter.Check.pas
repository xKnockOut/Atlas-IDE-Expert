/// <summary>--check: die Prüfung ohne Editor, auch mit Auswertung der Unterdrückungen statt der Treffer.</summary>
/// <remarks>
/// Host-Rolle Core: --check (#95), die Prüfung ohne Editor. Mit --suppression-stats statt der Treffer die
/// Auswertung der Unterdrückungskommentare, mit --suppression-patterns (#2614) die Muster darin und in der Baseline,
/// mit --metrics die Code-Metriken (#66), mit --todos die offenen TODO-Einträge (#68). Bekannte Treffer aus der
/// Baseline werden ausgeblendet; --update-baseline schreibt sie neu (#97), --baseline-report berichtet über sie und
/// --prune-baseline entfernt ihre Einträge ohne Treffer (#2606, Core.Linter.BaselineRun). Mit --format sarif trägt
/// jedes Ergebnis partialFingerprints und mit Baseline baselineState, --format gitlab nimmt denselben Fingerabdruck
/// (#1433). Mit --format github (#1432) hängt der Lauf an $GITHUB_STEP_SUMMARY eine Zusammenfassung an. Mit --timings
/// (#1356) misst der Lauf die
/// Prüfung je Unit und je Regel, mit --index-coverage (#2993) folgen danach die Lücken im Index. Exit-Code: 1, wenn
/// ein Treffer --fail-on erreicht, sonst 0; 3 Aufruf- oder Lesefehler.
///
/// Threads (#2952): Mit checkThreads bzw. --threads verteilt der Lauf die Dateien auf Arbeitsthreads (TOrderedRun).
/// Jeder Thread liest und prüft eine Datei und legt das Ergebnis im Platz der Datei ab (TCheckSlot); übernommen
/// werden die Plätze im Thread des Aufrufers in Dateireihenfolge. Ergebnislisten, Baseline, Unterdrückungsauswertung,
/// Fehlermeldungen und Fortschritt entstehen damit genau wie mit einem Thread; die Ausgabe hängt nicht von der Zahl
/// der Threads ab.
///
/// Befund-Cache (#3957, Core.Linter.FindingsCache): Beim reinen Prüflauf (auch mit --update-baseline und
/// --suppression-stats) übernimmt CheckFile die Befunde einer Datei aus dem letzten Lauf, solange sie, ihr Formular
/// und der interface-Teil ihrer uses-Hülle gleich sind. Hat sich sonst etwas im Projekt geändert, rechnen nur die
/// projektweiten Regeln neu, nach Änderungen nur an Rümpfen nur die, die fremde Rümpfe lesen (Rules.Scopes); weichen
/// deren Befunde ab, prüft der Lauf die Datei ganz.
/// --verify-findings-cache prüft eine Stichprobe trotzdem und endet bei einer Abweichung mit mindestens 1.</remarks>
unit Core.Linter.Check;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Baseline,
  Atlas.Common.Findings.Scopes,
  Atlas.Common.Findings.SuppressionStats,
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Todos.Contract,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Diagnostics.CheckCache,
  Atlas.Common.Diagnostics.CheckMemory,
  Core.CommandLine,
  Core.VersionControlChanges,
  Core.WorkspaceGroup,
  Core.Linter.Baseline,
  Core.Linter.Patterns,
  Core.Linter.BaselineRun,
  Core.Linter.FindingsCache,
  Core.Linter.Host;

type
  TLinterCheck = class
  private type
    /// <summary>Ergebnis der Arbeit an einer Datei, bis der Aufrufer es in Dateireihenfolge übernimmt (#2952). Ein
    /// Thread schreibt nur den Platz seiner Datei.</summary>
    TCheckSlot = record
      FileName: string;
      RelativePath: string;
      Text: string;
      /// <summary>Lesefehler mit Dateiname; '' = gelesen oder von --units/--rules ausgeschlossen.</summary>
      Error: string;
      /// <summary>Die Datei wurde gelesen und geprüft bzw. ausgewertet.</summary>
      Checked: Boolean;
      Scopes: TFindingScopes;
      Findings: TArray<TRuleFinding>;
      /// <summary>--suppression-patterns hat die Regeln für diese Datei gelaufen (Treffer hinter der Baseline).</summary>
      RanRules: Boolean;
      Metrics: TFileMetrics;
      Todos: TArray<TFileTodos>;
    end;
  private
    FOptions: TCommandLineOptions;
    FHost: TCoreLinterHost;
    FConfigRoot: string;
    /// <summary>Ordner der geltenden atlas.json; Regeln bekommen Pfade relativ dazu.</summary>
    FRulesRoot: string;
    FSettings: TServerSettings;
    FFilter: TFindingFilter;
    FRules: TCoreLinterCheckText;
    FRuleInfos: TArray<TFindingRuleInfo>;
    FBaselinePath: string;
    FBaseline: IRuleBaseline;
    FRoot: string;
    FPackages: TArray<TPackageSource>;
    /// <summary>Programme des Ziels, einmal je Lauf gelesen (ProjectOf je Unit, #3957).</summary>
    FPrograms: TArray<TProgramFacts>;
    FGit: TVcsChanges;
    FGroup: TCoreWorkspaceGroup;
    FTimings: TCheckTimings;
    FProfiler: TCheckProfiler;
    /// <summary>Speicher des Laufs mit --timings (#1480); sonst nil.</summary>
    FMemory: TCheckMemoryTrack;
    FStats: TSuppressionStats;
    /// <summary>Sammler von --suppression-patterns (#2614); sonst nil.</summary>
    FPatterns: TLinterPatterns;
    /// <summary>Lauf von --baseline-report und --prune-baseline (#2606); sonst nil.</summary>
    FBaselineRun: TLinterBaselineRun;
    FCheckedPaths: TList<string>;
    FFiles: TArray<TCheckedFile>;
    FSlots: TArray<TCheckSlot>;
    FBaselineSources: TArray<TBaselineSource>;
    FMetrics: TArray<TFileMetrics>;
    FTodos: TArray<TFileTodos>;
    /// <summary>Gedächtnis der Regeln für diesen Lauf (#3957): Was mehrere Dateien brauchen, etwa die Namen aller
    /// Formulare für unused-public-member, entsteht einmal.</summary>
    FRuleMemory: ICheckMemory;
    /// <summary>Befund-Cache des Laufs (#3957); nil, wenn aus.</summary>
    FFindingsCache: TLinterFindingsCache;
    /// <summary>Abweichungen der Stichprobe von --verify-findings-cache.</summary>
    FCacheDeviations: Integer;
    /// <summary>Lädt Einstellungen, Regeln, Profil und Baseline; False mit Meldung bei einem Fehler.</summary>
    function Prepare: Boolean;
    /// <summary>Dateien des Ziels, mit dem Leser der Quelltexte in ASources.</summary>
    function Candidates(out ASources: TPascalSourceFunc): TArray<string>;
    /// <summary>Filter für die Treffer mit den Änderungen AGit; AChangedLines nur Treffer in geänderten
    /// Zeilen.</summary>
    function MarkFilter(AGit: TVcsChanges; AChangedLines: Boolean): TLinterMarkFilter;
    /// <summary>Prüft die Dateien AFiles in mehreren Threads, in fester Reihenfolge übernommen.</summary>
    procedure CheckFiles(const AFiles: TArray<string>; const ASources: TPascalSourceFunc);
    /// <summary>Zahl der Threads für AFiles Dateien aus Einstellung bzw. --threads.</summary>
    function ThreadCount(AFiles: Integer): Integer;
    procedure CheckFile(AIndex: Integer; const AFileName: string; const ASources: TPascalSourceFunc);
    procedure TakeFile(AIndex, ATotal: Integer);
    /// <summary>Treffer der Regeln ARules in einer Datei, mit den Gültigkeitsbereichen der Unterdrückungen in
    /// AScopes.</summary>
    function RunRules(const ARules: TCoreLinterCheckText; const AFileName, ARelativePath, AText: string;
      const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;
    /// <summary>Bei einem Treffer ALookup, der nur zum Teil gilt: rechnet die betroffenen Regeln für die Datei neu.
    /// Liefern sie dieselben Befunde wie im Cache, gilt er und wird zum jetzigen Stand aufgenommen; sonst (False)
    /// nennt AResult den Grund für die ganze Prüfung.</summary>
    function StillMatches(const AFileName, ARelativePath, AText: string; const ASource: TPascalSource;
      const ALookup: TLinterFindingsLookup; out AResult: TCheckCacheResult): Boolean;
    /// <summary>Wie RunRules, aber mit dem Befund-Cache: Treffer ohne Prüfung bzw. nur mit den betroffenen Regeln
    /// (StillMatches), sonst prüfen und aufnehmen; die Stichprobe von --verify-findings-cache prüft trotz Treffer und
    /// vergleicht. AIndex: Nummer der Datei.</summary>
    function CachedRules(AIndex: Integer; const AFileName, ARelativePath, AText: string; const ASource: TPascalSource;
      out AScopes: TFindingScopes): TArray<TRuleFinding>;
    /// <summary>Öffnet den Befund-Cache für den reinen Prüflauf über AFiles (#3957).</summary>
    procedure OpenFindingsCache(const AFiles: TArray<string>);
    /// <summary>Exit-Code nach der Stichprobe von --verify-findings-cache: bei Abweichungen mindestens 1.</summary>
    function ApplyCacheVerify(AResult: Integer): Integer;
    /// <summary>Übernimmt die Treffer einer Datei, gegen die Baseline abgeglichen.</summary>
    procedure AddFindings(const AFileName, ARelativePath, AText: string; const AScopes: TFindingScopes;
      const AFindings: TArray<TRuleFinding>);
    /// <summary>Übernimmt die Muster der Unterdrückungen aus dem Ergebnis einer Datei.</summary>
    procedure TakePatterns(const ASlot: TCheckSlot);
    /// <summary>--suppression-patterns zählt Baseline-Treffer, braucht also einen Lauf der Regeln (und den Index).
    /// </summary>
    function PatternsNeedRules: Boolean;
    /// <summary>Der Lauf lädt den Index: nicht bei --no-index, Metriken und TODOs, die Muster nur mit Baseline.
    /// </summary>
    function NeedsIndex: Boolean;
    /// <summary>SARIF: Baseline-Einträge von Dateien, die es nicht mehr gibt, als „absent“ (nur bei vollem
    /// Lauf).</summary>
    procedure AddAbsentFiles;
    /// <summary>Befunde co-change-missing (#3921) aus coChange gegen die geänderten Dateien von --changed/--diff;
    /// ohne Basis nur ein Hinweis.</summary>
    procedure AddCoChange;
    /// <summary>Schreibt die Baseline mit den Treffern des Laufs neu; Exit-Code.</summary>
    function WriteBaseline: Integer;
    /// <summary>Ausgabe des Laufs im gewählten Format (Treffer, Metriken oder TODO-Bericht).</summary>
    function Render: string;
    /// <summary>Schließt Zeitprofil und Speichermessung des Laufs nach AElapsedMs ab.</summary>
    procedure FinishTimings(AElapsedMs: Int64);
    /// <summary>--format github: Zusammenfassung an $GITHUB_STEP_SUMMARY anhängen, wenn gesetzt (#1432).</summary>
    procedure WriteStepSummary;
    /// <summary>Schreibt mit --index-coverage die Lücken im Symbolindex des Laufs.</summary>
    procedure WriteIndexCoverage;
    /// <summary>--index-verify (#2996): Exit-Code nach dem Vergleich des Index mit der XML-Ausgabe von dcc: 3 ohne
    /// Index oder Ordner, 1 bei Abweichungen, sonst AResult.</summary>
    function ApplyIndexVerify(AResult: Integer): Integer;
  public
    /// <summary>Lauf mit den Optionen AOptions und der atlas.json unter AConfigRoot; AHost liefert die äußeren
    /// Dienste.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const AConfigRoot: string; const AHost: TCoreLinterHost);
    destructor Destroy; override;
    /// <summary>Prüft das Ziel ohne Ausgabe (--leak-gaps, #3840): AChecked sind die Dateien mit ihren Befunden,
    /// AFiles alle Dateien des Ziels; False, wenn die Vorbereitung scheitert (Meldung auf stderr).</summary>
    function Collect(out AChecked: TArray<TCheckedFile>; out AFiles: TArray<string>): Boolean;
    /// <summary>Prüft das Ziel und schreibt das Ergebnis; Exit-Code.</summary>
    function Execute: Integer;
    /// <summary>--check; Fehler in der Befehlszeile und unerwartete Fehler geben 3.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Findings.BulkFix,
  Atlas.Common.Findings.Output.Ci,
  Atlas.Common.Diagnostics.ServerActivity,
  Atlas.Common.History.CoChange,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Changes,
  Core.Linter.Index,
  Core.Linter.IndexCoverage,
  Core.Linter.IndexVerify,
  Core.Linter.Reports,
  Atlas.Common.Checks.Memory,
  Atlas.Common.Checks.FindingsReuse,
  Atlas.Common.Checks.OrderedRun;

{ TLinterCheck }

constructor TLinterCheck.Create(const AOptions: TCommandLineOptions; const AConfigRoot: string;
  const AHost: TCoreLinterHost);
begin
  inherited Create;
  FOptions := AOptions;
  FHost := AHost;
  FConfigRoot := AConfigRoot;
  FTimings := Default(TCheckTimings);
  FTimings.IndexMs := -1;
  FTimings.ClearHeap;
  FRuleMemory := TCheckRunMemory.Create;
  FStats := TSuppressionStats.Create;
  FCheckedPaths := TList<string>.Create;
end;

destructor TLinterCheck.Destroy;
begin
  FFindingsCache.Free;
  FProfiler.Free;
  TLinterIndex.Release(FGroup);
  // Erst nach der Gruppe: Der Indexaufbau meldet sich bis zum Anhalten bei FMemory.
  FMemory.Free;
  FCheckedPaths.Free;
  FGit.Free;
  FBaselineRun.Free;
  FPatterns.Free;
  FStats.Free;
  inherited Destroy;
end;

function TLinterCheck.Prepare: Boolean;
begin
  FSettings := TLinterSettings.Load(FConfigRoot);
  FRulesRoot := TLinterSettings.ConfigFolderOf(FConfigRoot);
  TFileEncodingDefaults.SetFolder(FConfigRoot, FSettings.DefaultEncoding);
  // Regelprofil der Kommandozeile (#146), z. B. "strict" im CI.
  TLinterSettings.ApplyProfile(FOptions, FSettings);
  FFilter := TLinterSettings.FilterOf(FOptions);
  FRules := FHost.Rules.CheckAll;
  FRuleInfos := FHost.Rules.Infos(FSettings, not FOptions.NoIndex);
  if FOptions.SuppressionPatterns then
  begin
    FreeAndNil(FPatterns);
    FPatterns := TLinterPatterns.Create(FOptions, FRuleInfos);
  end;
  FBaselinePath := TLinterBaseline.PathOf(FOptions, FConfigRoot);
  Result := TLinterBaseline.Load(FOptions, FBaselinePath, FBaseline);
  if Result and (FOptions.BaselineReport or FOptions.PruneBaseline) then
  begin
    Result := TLinterBaselineRun.Start(FOptions, FBaseline, FBaselinePath, FFilter,
      TBulkFixOptions.Create([TBulkFixOptions.cAll], FSettings.FixMinConfidence, FHost.Rules.SafeFixRules()),
      FBaselineRun);
  end;
end;

function TLinterCheck.Candidates(out ASources: TPascalSourceFunc): TArray<string>;
begin
  Result := TLinterFiles.Collect(FOptions.CheckTarget, FSettings, FHost.InstalledVersions, FRoot, ASources);
  FPackages := TLinterFiles.Packages(Result);
  FPrograms := TProjectFacts.ProgramsOf(TLinterFiles.Programs(Result));
  // Kennzahlen, TODOs und Muster gelten nur für Quelltexte, Befunde auch für Formulare mit Konfliktmarken (#1892).
  if not (FOptions.Metrics or FOptions.Todos or FOptions.SuppressionPatterns) then
  begin
    Result := Result + TLinterFiles.ConflictFiles(FOptions.CheckTarget, Result);
  end;
  // Die Baseline gilt immer für alle Dateien; den Hinweis dazu gibt TLinterSettings.Validate.
  if (FOptions.ChangedRef <> '') and not FOptions.UpdateBaseline and (FBaselineRun = nil) then
  begin
    FGit := TLinterChanges.Detect(FConfigRoot, FSettings, FHost);
    Result := TLinterChanges.Select(FOptions, Result, FGit);
  end;
end;

function TLinterCheck.MarkFilter(AGit: TVcsChanges; AChangedLines: Boolean): TLinterMarkFilter;
begin
  Result := Default(TLinterMarkFilter);
  Result.Filter := FFilter;
  Result.Settings := FSettings;
  Result.Rules := FRuleInfos;
  Result.Git := AGit;
  Result.ChangedLines := AChangedLines;
end;

function TLinterCheck.ThreadCount(AFiles: Integer): Integer;
var
  mConfigured: Integer;
begin
  mConfigured := FSettings.CheckThreads;
  if FOptions.ThreadsGiven then
  begin
    mConfigured := FOptions.Threads;
  end;
  Result := TOrderedRun.ThreadsFor(mConfigured, AFiles);
end;

procedure TLinterCheck.CheckFiles(const AFiles: TArray<string>; const ASources: TPascalSourceFunc);
var
  mTotal: Integer;
begin
  mTotal := Length(AFiles);
  FSlots := nil;
  SetLength(FSlots, mTotal);
  // Fortschritt für die Statusdatei (#1901); TakeFile zählt nach jeder übernommenen Datei weiter.
  TServerActivity.Shared.SetProgress(0, mTotal);
  TOrderedRun.Execute(mTotal, ThreadCount(mTotal),
    procedure(AIndex: Integer)
    begin
      CheckFile(AIndex, AFiles[AIndex], ASources);
    end,
    procedure(AIndex: Integer)
    begin
      TakeFile(AIndex, mTotal);
    end);
  FSlots := nil;
end;

/// <summary>Arbeit an einer Datei, auf einem Arbeitsthread: lesen, prüfen bzw. auswerten. Schreibt nur den Platz
/// AIndex.</summary>
procedure TLinterCheck.CheckFile(AIndex: Integer; const AFileName: string; const ASources: TPascalSourceFunc);
var
  mSlot: TCheckSlot;
  mFormat: TFileFormat;
begin
  mSlot := Default(TCheckSlot);
  mSlot.FileName := AFileName;
  mSlot.RelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(FRoot), AFileName);
  // Der Baseline-Lauf braucht nur Dateien mit Einträgen.
  if FFilter.AcceptsFile(mSlot.RelativePath) and ((FBaselineRun = nil) or FBaselineRun.Wants(mSlot.RelativePath)) then
  begin
    try
      mSlot.Text := TFileEncoding.LoadFromFile(AFileName, mFormat);
      mSlot.Checked := True;
    except
      on E: Exception do
      begin
        mSlot.Error := Format('%s: %s', [AFileName, E.Message]);
      end;
    end;
  end;
  if mSlot.Checked then
  begin
    if FOptions.Metrics then
    begin
      mSlot.Metrics := TLinterReports.MetricsOf(mSlot.RelativePath, mSlot.Text);
    end
    else if FOptions.Todos then
    begin
      mSlot.Todos := TLinterReports.TodosOf(mSlot.RelativePath, mSlot.Text, FSettings);
    end
    else if FOptions.SuppressionPatterns then
    begin
      // Die Treffer hinter der Baseline kennt nur ein Lauf der Regeln, und nur Dateien mit Einträgen brauchen ihn.
      mSlot.RanRules := PatternsNeedRules and (FBaseline.CountOf(mSlot.RelativePath) > 0);
      if mSlot.RanRules then
      begin
        mSlot.Findings := RunRules(FRules, AFileName, TLinterFiles.RulePathOf(FRulesRoot, AFileName,
          mSlot.RelativePath), mSlot.Text, ASources(AFileName), mSlot.Scopes);
      end;
    end
    else
    begin
      mSlot.Findings := CachedRules(AIndex, AFileName, TLinterFiles.RulePathOf(FRulesRoot, AFileName,
        mSlot.RelativePath), mSlot.Text, ASources(AFileName), mSlot.Scopes);
    end;
  end;
  FSlots[AIndex] := mSlot;
end;

/// <summary>Übernimmt das Ergebnis der Datei AIndex im Thread des Aufrufers, in Dateireihenfolge.</summary>
procedure TLinterCheck.TakeFile(AIndex, ATotal: Integer);
var
  mSlot: TCheckSlot;
begin
  mSlot := FSlots[AIndex];
  FSlots[AIndex] := Default(TCheckSlot);
  if mSlot.Error <> '' then
  begin
    TLinterOutput.Error(mSlot.Error);
  end
  else if mSlot.Checked then
  begin
    if FOptions.Metrics then
    begin
      FMetrics := FMetrics + [mSlot.Metrics];
    end
    else if FOptions.Todos then
    begin
      FTodos := FTodos + mSlot.Todos;
    end
    else if FOptions.SuppressionPatterns then
    begin
      TakePatterns(mSlot);
    end
    else
    begin
      if FOptions.SuppressionStats then
      begin
        FStats.Add(mSlot.Text, mSlot.Findings);
      end;
      AddFindings(mSlot.FileName, mSlot.RelativePath, mSlot.Text, mSlot.Scopes, mSlot.Findings);
    end;
  end;
  TServerActivity.Shared.SetProgress(AIndex + 1, ATotal);
end;

function TLinterCheck.RunRules(const ARules: TCoreLinterCheckText; const AFileName, ARelativePath, AText: string;
  const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;
var
  mProject: TCheckProject;
  mPrevious: TCheckProfiler;
  mWatch: TStopwatch;
begin
  mProject := TLinterIndex.ProjectOf(AFileName, FPackages, FPrograms, FGroup);
  mProject.Services.Memory := FRuleMemory;
  // Zeitprofil (#1356): Die Engine meldet ihre Regelzeiten an den angehängten Profiler.
  mPrevious := TCheckProfiler.Attach(FProfiler);
  mWatch := TStopwatch.StartNew;
  try
    Result := ARules(FSettings, ARelativePath, AText, mProject, ASource, AScopes);
  finally
    TCheckProfiler.Attach(mPrevious);
    if FProfiler <> nil then
    begin
      FProfiler.AddUnit(AFileName, TCheckProfiler.TicksToMicroseconds(mWatch.ElapsedTicks, TStopwatch.Frequency));
    end;
  end;
end;

function TLinterCheck.StillMatches(const AFileName, ARelativePath, AText: string; const ASource: TPascalSource;
  const ALookup: TLinterFindingsLookup; out AResult: TCheckCacheResult): Boolean;
var
  mRules: TCoreLinterCheckText;
  mScopes: TFindingScopes;
begin
  mRules := FHost.Rules.CheckProject;
  AResult := TCheckCacheResult.ProjectRules;
  if ALookup.Hit = TFindingsCacheHit.BodiesOnly then
  begin
    mRules := FHost.Rules.CheckBodies;
    AResult := TCheckCacheResult.BodyRules;
  end;
  if not TFindingsReuse.RechecksAlone(AText) then
  begin
    AResult := TCheckCacheResult.Suppressions;
    Exit(False);
  end;
  Result := Assigned(mRules) and FFindingsCache.SameRechecked(ALookup, RunRules(mRules, AFileName, ARelativePath,
    AText, ASource, mScopes));
  if Result then
  begin
    FFindingsCache.Store(ARelativePath, AFileName, AText, ALookup.Findings, ALookup.Scopes);
  end
  else
  begin
    AResult := TCheckCacheResult.ProjectFindings;
  end;
end;

function TLinterCheck.CachedRules(AIndex: Integer; const AFileName, ARelativePath, AText: string;
  const ASource: TPascalSource; out AScopes: TFindingScopes): TArray<TRuleFinding>;
var
  mLookup: TLinterFindingsLookup;
  mResult: TCheckCacheResult;
  mReused: Boolean;
begin
  if (FFindingsCache = nil) or not FFindingsCache.Covers(AFileName) then
  begin
    Exit(RunRules(FRules, AFileName, ARelativePath, AText, ASource, AScopes));
  end;
  mLookup := FFindingsCache.Lookup(ARelativePath, AFileName, AText);
  mResult := mLookup.Miss;
  mReused := False;
  if FFindingsCache.Verifies(AIndex, mLookup, AText) then
  begin
    mResult := TCheckCacheResult.Sample;
  end
  else if mLookup.Hit = TFindingsCacheHit.Complete then
  begin
    mResult := TCheckCacheResult.Reused;
    mReused := True;
  end
  else if mLookup.Hit <> TFindingsCacheHit.None then
  begin
    mReused := StillMatches(AFileName, ARelativePath, AText, ASource, mLookup, mResult);
  end;
  if FProfiler <> nil then
  begin
    FProfiler.AddCacheResult(mResult);
  end;
  if mReused then
  begin
    AScopes := mLookup.Scopes;
    Exit(mLookup.Findings);
  end;
  Result := RunRules(FRules, AFileName, ARelativePath, AText, ASource, AScopes);
  if mResult = TCheckCacheResult.Sample then
  begin
    FFindingsCache.Compare(ARelativePath, AFileName, AText, mLookup, Result, AScopes);
  end
  else
  begin
    FFindingsCache.Store(ARelativePath, AFileName, AText, Result, AScopes);
  end;
end;

procedure TLinterCheck.OpenFindingsCache(const AFiles: TArray<string>);
var
  mRun: TLinterFindingsCacheRun;
begin
  FreeAndNil(FFindingsCache);
  // Nur der reine Prüflauf: Metriken, TODOs, Muster und der Baseline-Lauf prüfen anders oder nur einen Teil.
  if FOptions.Metrics or FOptions.Todos or FOptions.SuppressionPatterns or (FBaselineRun <> nil) then
  begin
    Exit;
  end;
  mRun := Default(TLinterFindingsCacheRun);
  mRun.ConfigRoot := FConfigRoot;
  mRun.Root := FRoot;
  mRun.Settings := FSettings;
  mRun.InstalledVersions := FHost.InstalledVersions();
  mRun.FileCount := Length(AFiles);
  mRun.ReachOf := FHost.Rules.ReachOf;
  FFindingsCache := TLinterFindingsCache.Open(FOptions, FGroup, mRun);
end;

function TLinterCheck.ApplyCacheVerify(AResult: Integer): Integer;
begin
  Result := AResult;
  if (FCacheDeviations > 0) and (AResult = TFindingsOutput.cExitClean) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

procedure TLinterCheck.AddFindings(const AFileName, ARelativePath, AText: string; const AScopes: TFindingScopes;
  const AFindings: TArray<TRuleFinding>);
var
  mSource: TBaselineSource;
  mMarks: TArray<TBaselineMark>;
  mChecked: TCheckedFile;
begin
  if FBaselineRun <> nil then
  begin
    FBaselineRun.Add(ARelativePath, AText, AScopes, AFindings);
    Exit;
  end;
  if FOptions.UpdateBaseline then
  begin
    mSource := Default(TBaselineSource);
    mSource.Path := ARelativePath;
    mSource.Text := AText;
    mSource.Findings := AFindings;
    FBaselineSources := FBaselineSources + [mSource];
    Exit;
  end;
  FCheckedPaths.Add(LowerCase(TRuleBaseline.NormalizePath(ARelativePath)));
  // Zustand je Treffer (#97): mit Baseline neu oder unverändert, für SARIF mit Fingerabdrücken.
  mMarks := nil;
  mChecked := Default(TCheckedFile);
  mChecked.Findings := AFindings;
  if FBaseline <> nil then
  begin
    mMarks := FBaseline.Classify(ARelativePath, AText, AScopes, AFindings);
    mChecked.Findings := TLinterBaseline.NewFindings(mMarks);
  end
  else if TFindingsOutput.NeedsMarks(FOptions.CheckFormat) then
  begin
    mMarks := TRuleBaseline.Mark(AText, AScopes, AFindings);
  end;
  mChecked.Path := ARelativePath;
  mChecked.FullPath := TPath.GetFullPath(AFileName);
  mChecked.Findings := FFilter.Apply(mChecked.Findings);
  if (FGit <> nil) and FOptions.ChangedLines then
  begin
    mChecked.Findings := TLinterChanges.InChangedLines(mChecked.Findings, FGit, AFileName);
  end;
  if TFindingsOutput.NeedsMarks(FOptions.CheckFormat) then
  begin
    mChecked.Marks := TLinterBaseline.KeptMarks(mMarks, MarkFilter(FGit, FOptions.ChangedLines), AFileName);
  end;
  FFiles := FFiles + [mChecked];
end;

procedure TLinterCheck.TakePatterns(const ASlot: TCheckSlot);
var
  mMarks: TArray<TBaselineMark>;
begin
  mMarks := nil;
  if ASlot.RanRules then
  begin
    mMarks := FBaseline.Classify(ASlot.RelativePath, ASlot.Text, ASlot.Scopes, ASlot.Findings);
  end;
  FPatterns.Add(ASlot.RelativePath, ASlot.Text, mMarks);
end;

function TLinterCheck.PatternsNeedRules: Boolean;
begin
  Result := FOptions.SuppressionPatterns and (FBaseline <> nil) and (FBaseline.Count > 0);
end;

function TLinterCheck.NeedsIndex: Boolean;
begin
  // Metriken und TODOs brauchen keinen Index, die Muster nur mit Baseline (die Regeln laufen dann).
  Result := not (FOptions.NoIndex or FOptions.Metrics or FOptions.Todos);
  if Result and FOptions.SuppressionPatterns then
  begin
    Result := PatternsNeedRules;
  end;
end;

procedure TLinterCheck.AddAbsentFiles;
var
  mPath: string;
  mOrphan: TCheckedFile;
begin
  // SARIF: Einträge von Dateien, die es nicht mehr gibt, als "absent" (nur bei vollem Lauf).
  if (FBaseline = nil) or (FOptions.CheckFormat <> TFindingsFormat.Sarif) or (FOptions.ChangedRef <> '') or
    FOptions.SuppressionStats or FOptions.SuppressionPatterns then
  begin
    Exit;
  end;
  for mPath in FBaseline.Paths do
  begin
    if not FCheckedPaths.Contains(LowerCase(mPath)) and FFilter.AcceptsFile(mPath) and
      not TFile.Exists(TLinterBaseline.EntryFile(FRoot, mPath)) then
    begin
      mOrphan := Default(TCheckedFile);
      mOrphan.Path := mPath;
      mOrphan.FullPath := TLinterBaseline.EntryFile(FRoot, mPath);
      mOrphan.Marks := TLinterBaseline.KeptMarks(FBaseline.AbsentOf(mPath), MarkFilter(nil, False),
        mOrphan.FullPath);
      if Length(mOrphan.Marks) > 0 then
      begin
        FFiles := FFiles + [mOrphan];
      end;
    end;
  end;
end;

procedure TLinterCheck.AddCoChange;
var
  mFile, mKept: TCheckedFile;
begin
  if (Length(FSettings.CoChange) = 0) or FOptions.SuppressionStats or FOptions.SuppressionPatterns or
    FOptions.Metrics or FOptions.Todos then
  begin
    Exit;
  end;
  if FGit = nil then
  begin
    TLinterOutput.Error(TCoChange.NoBaseNotice);
    Exit;
  end;
  for mFile in TCoChange.CheckedFiles(FSettings, FRulesRoot, FGit.Files) do
  begin
    mKept := mFile;
    mKept.Findings := FFilter.Apply(mFile.Findings);
    if Length(mKept.Findings) > 0 then
    begin
      FFiles := FFiles + [mKept];
    end;
  end;
end;

function TLinterCheck.WriteBaseline: Integer;
var
  mUpdate: TBaselineUpdate;
  mRoot: string;
begin
  mRoot := FRoot;
  mUpdate := TRuleBaseline.Update(FBaseline, FBaselineSources,
    function(const APath: string): Boolean
    begin
      Result := TFile.Exists(TLinterBaseline.EntryFile(mRoot, APath));
    end);
  TLinterBaseline.ReportOrphans(mUpdate);
  TLinterOutput.SaveUtf8(FBaselinePath, mUpdate.Json);
  TLinterBaseline.ReportUpdate(mUpdate, FBaselinePath);
  Result := TFindingsOutput.cExitClean;
end;

function TLinterCheck.Render: string;
var
  mTitle: string;
  mJson: Boolean;
begin
  mTitle := ChangeFileExt(ExtractFileName(ExcludeTrailingPathDelimiter(FOptions.CheckTarget)), '');
  mJson := FOptions.CheckFormat = TFindingsFormat.Json;
  if FOptions.Metrics then
  begin
    Result := TLinterReports.MetricsText(FMetrics, FSettings, mJson, mTitle);
  end
  else if FOptions.Todos then
  begin
    Result := TLinterReports.TodosText(FTodos, mJson, mTitle);
  end
  else if FOptions.SuppressionStats then
  begin
    Result := FStats.Render(FOptions.CheckFormat);
  end
  else if FOptions.SuppressionPatterns then
  begin
    Result := FPatterns.Render(FOptions.CheckFormat);
  end
  else
  begin
    Result := TCiOutput.Render(FFiles, FOptions.CheckFormat, FRuleInfos,
      TLinterSettings.SourceRootOf(FOptions, FConfigRoot), FOptions.FailOn);
  end;
end;

procedure TLinterCheck.FinishTimings(AElapsedMs: Int64);
begin
  if FProfiler = nil then
  begin
    Exit;
  end;
  FProfiler.FinishRun(AElapsedMs);
  FTimings.Profile := FProfiler.Snapshot(TCheckRunProfile.cTop);
  FMemory.Finish;
  FTimings.ReadyBytes := FMemory.ReadyBytes;
  FTimings.GroupBytes := FMemory.GroupBytes;
  FTimings.PeakBytes := FMemory.PeakBytes;
  FTimings.TotalBytes := FMemory.EndBytes;
  TLinterOutput.Timings(FOptions, FTimings);
end;

procedure TLinterCheck.WriteStepSummary;
var
  mSummaryFile, mSummary: string;
begin
  // Nur die Treffer im Format github und nur in GitHub Actions (#1432): Die Variable nennt die Datei des Schritts.
  if (FOptions.CheckFormat <> TFindingsFormat.Github) or FOptions.SuppressionStats or FOptions.SuppressionPatterns or
    FOptions.Metrics or FOptions.Todos then
  begin
    Exit;
  end;
  if TCiOutput.TryStepSummary(FFiles, TLinterSettings.SourceRootOf(FOptions, FConfigRoot),
    function(const AName: string): string
    begin
      Result := GetEnvironmentVariable(AName);
    end, mSummaryFile, mSummary) then
  begin
    TLinterOutput.AppendUtf8(mSummaryFile, mSummary);
  end;
end;

procedure TLinterCheck.WriteIndexCoverage;
begin
  if not FOptions.IndexCoverage then
  begin
    Exit;
  end;
  if FGroup = nil then
  begin
    TLinterIndexCoverage.Write(FOptions, nil, nil, FSettings, FHost);
    Exit;
  end;
  TLinterIndexCoverage.Write(FOptions, FGroup.Index, FGroup.Main.State.Namespaces, FSettings, FHost);
end;

function TLinterCheck.ApplyIndexVerify(AResult: Integer): Integer;
var
  mDeviations: Integer;
begin
  Result := AResult;
  if FOptions.IndexVerifyFolder = '' then
  begin
    Exit;
  end;
  mDeviations := -1;
  if FGroup <> nil then
  begin
    mDeviations := TLinterIndexVerify.Write(FOptions, FGroup.Index);
  end
  else
  begin
    TLinterIndexVerify.Write(FOptions, nil);
  end;
  if mDeviations < 0 then
  begin
    Result := TFindingsOutput.cExitFailure;
  end
  else if (mDeviations > 0) and (AResult = TFindingsOutput.cExitClean) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

function TLinterCheck.Collect(out AChecked: TArray<TCheckedFile>; out AFiles: TArray<string>): Boolean;
var
  mSources: TPascalSourceFunc;
begin
  AChecked := nil;
  AFiles := nil;
  Result := Prepare;
  if not Result then
  begin
    Exit;
  end;
  if NeedsIndex then
  begin
    FGroup := TLinterIndex.Load(FOptions, FConfigRoot, FTimings, FMemory, FHost);
  end;
  AFiles := Candidates(mSources);
  CheckFiles(AFiles, mSources);
  AChecked := FFiles;
end;

function TLinterCheck.Execute: Integer;
var
  mOutput: string;
  mFiles: TArray<string>;
  mSources: TPascalSourceFunc;
  mWatch: TStopwatch;
begin
  if not Prepare then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  if FOptions.Timings then
  begin
    FMemory := TLinterIndex.MemoryTrack;
  end;
  if NeedsIndex then
  begin
    FGroup := TLinterIndex.Load(FOptions, FConfigRoot, FTimings, FMemory, FHost);
  end;
  if FOptions.Timings then
  begin
    FreeAndNil(FProfiler);
    FProfiler := TCheckProfiler.Create;
    FProfiler.BeginRun(Now);
  end;
  mWatch := TStopwatch.StartNew;
  mFiles := Candidates(mSources);
  OpenFindingsCache(mFiles);
  CheckFiles(mFiles, mSources);
  if FFindingsCache <> nil then
  begin
    FCacheDeviations := FFindingsCache.Finish;
  end;
  TServerActivity.Shared.SetProgress(Length(mFiles), Length(mFiles));
  if FBaselineRun <> nil then
  begin
    Exit(FBaselineRun.Finish(FRoot));
  end;
  if FOptions.UpdateBaseline then
  begin
    Exit(ApplyCacheVerify(WriteBaseline));
  end;
  AddAbsentFiles;
  AddCoChange;
  mOutput := Render;
  FinishTimings(mWatch.ElapsedMilliseconds);
  TLinterOutput.Write(FOptions, mOutput);
  WriteStepSummary;
  WriteIndexCoverage;
  Result := TFindingsOutput.cExitClean;
  if not (FOptions.SuppressionStats or FOptions.SuppressionPatterns or FOptions.Metrics or FOptions.Todos) then
  begin
    Result := TFindingsOutput.ExitCode(FFiles, FOptions.FailOn);
  end;
  Result := ApplyCacheVerify(ApplyIndexVerify(Result));
end;

class function TLinterCheck.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mTarget: TLinterTarget;
  mCheck: TLinterCheck;
begin
  TLinterOutput.Warnings(AOptions);
  if not TLinterSettings.Validate(AOptions) or not TLinterTarget.ResolveCheck(AOptions, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mCheck := TLinterCheck.Create(AOptions, mTarget.ConfigRoot, AHost);
    try
      Result := mCheck.Execute;
    finally
      mCheck.Free;
    end;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

end.
