/// <summary>Sammelkorrektur (--fix): wendet je Datei die sicheren Korrekturen der gewählten Regeln an.</summary>
/// <remarks>
/// Host-Rolle Core: Sammelkorrektur (#1352). --fix &lt;Regeln|all&gt; wendet je Datei die sicheren Korrekturen
/// dieser Regeln an (TBulkFix: Konfidenz ab fix.minConfidence, Katalogfeld safeFix, bis zu drei Durchgänge, keine
/// neuen Syntaxfehler) und schreibt alle geänderten Dateien oder keine, in ihrer Kodierung und mit ihren
/// Zeilenenden; --fix-dry-run gibt stattdessen den vereinigten Diff aus. Es gelten --units, --changed, --diff,
/// --changed-lines (nur Treffer in geänderten Zeilen), --baseline (deren Treffer bleiben) und --profile. Die
/// Zusammenfassung (Regeln, Dateien, Korrekturen je Regel, übersprungene Treffer) steht auf stderr. Für den
/// Exit-Code zählen die Treffer, die nach der Korrektur bleiben.</remarks>
unit Core.Linter.Fix;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Projects.PackageReader,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.BulkFix,
  Core.CommandLine,
  Core.VersionControlChanges,
  Core.WorkspaceGroup,
  Core.Linter.Host,
  Atlas.Common.Checks.Contract;

type
  /// <summary>Was die Prüfung einer Datei für die Sammelkorrektur braucht.</summary>
  TLinterFixCheck = record
    /// <summary>nil = ohne Regeln.</summary>
    Rules: TCoreLinterCheckText;
    Settings: TServerSettings;
    RelativePath: string;
    /// <summary>Pfad für die Regeln, relativ zum Konfigurationsordner; leer = RelativePath.</summary>
    RulePath: string;
    FileName: string;
    Project: TCheckProject;
    Source: TPascalSource;
    /// <summary>Deren Treffer bleiben; nil ohne Baseline.</summary>
    Baseline: IRuleBaseline;
    Filter: TFindingFilter;
    /// <summary>Mit Git und ChangedLines nur Treffer in geänderten Zeilen des Ausgangstexts.</summary>
    Git: TVcsChanges;
    ChangedLines: Boolean;
  end;

  TLinterFix = class
  private
    FOptions: TCommandLineOptions;
    FHost: TCoreLinterHost;
    FSettings: TServerSettings;
    FFilter: TFindingFilter;
    FAllRules: TCoreLinterCheckText;
    FFixRules: TCoreLinterCheckText;
    FFixOptions: TBulkFixOptions;
    FBaseline: IRuleBaseline;
    FGit: TVcsChanges;
    FGroup: TCoreWorkspaceGroup;
    FRoot: string;
    /// <summary>Ordner der geltenden atlas.json; Regeln bekommen Pfade relativ dazu.</summary>
    FRulesRoot: string;
    FPackages: TArray<TPackageSource>;
    /// <summary>Programme des Ziels, einmal je Lauf gelesen (ProjectOf je Unit, #3957).</summary>
    FPrograms: TArray<TProgramFacts>;
    FFormats: TDictionary<string, TFileFormat>;
    FRelative: TDictionary<string, string>;
    FResults: TArray<TBulkFixFile>;
    FRemaining: TArray<TCheckedFile>;
    /// <summary>Eine Datei war nicht lesbar: Exit-Code 3 wie bei --check.</summary>
    FReadFailed: Boolean;
    /// <summary>Andere Dateien, die Korrekturen mit ändern (.dproj zur .dpr); legt Execute an.</summary>
    FOthers: TBulkFixOtherReader;
    /// <summary>Lädt Einstellungen, Regeln und Baseline unter AConfigRoot; False mit Meldung bei einem
    /// Fehler.</summary>
    function Prepare(const AConfigRoot: string): Boolean;
    /// <summary>Dateien des Ziels, mit dem Leser der Quelltexte in ASources.</summary>
    function Candidates(const AConfigRoot: string; out ASources: TPascalSourceFunc): TArray<string>;
    /// <summary>Angaben für die Sammelkorrektur einer Datei.</summary>
    function CheckOf(const AFileName, ARelativePath: string; const ASource: TPascalSource): TLinterFixCheck;
    /// <summary>Korrigiert eine Datei und merkt Ergebnis und verbleibende Treffer.</summary>
    procedure FixFile(const AFileName: string; const ASource: TPascalSource);
    /// <summary>Gibt die geänderten Dateien und die verbleibenden Treffer aus.</summary>
    procedure Report;
  public
    /// <summary>Lauf mit den Optionen AOptions; AHost liefert die äußeren Dienste.</summary>
    constructor Create(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost);
    destructor Destroy; override;
    /// <summary>Korrigiert das Ziel; Exit-Code nach den verbliebenen Treffern, 3 bei Fehlern.</summary>
    function Execute(const AConfigRoot: string): Integer;
    /// <summary>--fix: Sammelkorrektur statt Prüfung.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
    /// <summary>Treffer einer Datei für die Sammelkorrektur und den Exit-Code: Regeln, Filter, Baseline (deren
    /// Treffer bleiben) und mit --changed-lines nur Treffer in geänderten Zeilen des Ausgangstexts. Eigene Routine,
    /// damit die anonyme Methode nur ihren Parameter einfängt.</summary>
    class function CheckFunc(const ACheck: TLinterFixCheck): TBulkFixCheck; static;
  end;

implementation

uses
  Atlas.Common.Findings.Contract,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Diagnostics.CheckProfile,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Changes,
  Core.Linter.Index,
  Core.Linter.Baseline,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TLinterFixText = (Header, Affected, Changed, Conflicts);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterFixText] of TAtlasText = (
    (De: 'Sammelkorrektur: %s (Konfidenz ab %s)'; En: 'Bulk fix: %s (confidence from %s)'),
    (De: 'Betroffene Dateien: %s'; En: 'Affected files: %s'),
    (De: 'Geänderte Dateien: %s'; En: 'Changed files: %s'),
    (De: '--fix verträgt sich nicht mit --metrics, --todos, --suppression-stats, --suppression-patterns, ' +
      '--baseline-report, --prune-baseline und --update-baseline';
    En: '--fix does not go with --metrics, --todos, --suppression-stats, --suppression-patterns, ' +
      '--baseline-report, --prune-baseline and --update-baseline'));

/// <summary>Nur die Treffer aus AFindings, deren Zeile im Ausgangstext laut ALines geändert ist.</summary>
function InChangedLines(const ACheck: TLinterFixCheck; const AFindings: TArray<TRuleFinding>;
  const ALines: TBulkFixLineMap): TArray<TRuleFinding>;
var
  mChanged: TChangedLines;
  mFinding: TRuleFinding;
begin
  Result := nil;
  if not TChangedFiles.LinesOf(ACheck.Git.Lines, ACheck.Git.RepoRoot, ACheck.FileName, mChanged) then
  begin
    Exit;
  end;
  for mFinding in AFindings do
  begin
    if mChanged.Contains(ALines.Original(mFinding.Range.StartPos.Line)) then
    begin
      Result := Result + [mFinding];
    end;
  end;
end;

/// <summary>Treffer von AText nach Regeln, Baseline und Filter.</summary>
function FindingsOf(const ACheck: TLinterFixCheck; const AText: string): TArray<TRuleFinding>;
var
  mScopes: TFindingScopes;
  mRulePath: string;
begin
  if not Assigned(ACheck.Rules) then
  begin
    Exit(nil);
  end;
  mRulePath := ACheck.RulePath;
  if mRulePath = '' then
  begin
    mRulePath := ACheck.RelativePath;
  end;
  Result := ACheck.Rules(ACheck.Settings, mRulePath, AText, ACheck.Project, ACheck.Source, mScopes);
  if ACheck.Baseline <> nil then
  begin
    Result := TLinterBaseline.NewFindings(ACheck.Baseline.Classify(ACheck.RelativePath, AText, mScopes, Result));
  end;
  Result := ACheck.Filter.Apply(Result);
end;

{ TLinterFix }

constructor TLinterFix.Create(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost);
begin
  inherited Create;
  FOptions := AOptions;
  FHost := AHost;
  FFormats := TDictionary<string, TFileFormat>.Create;
  FRelative := TDictionary<string, string>.Create;
end;

/// <summary>Schreibt in der Kodierung und mit den Zeilenenden, mit denen die Datei gelesen wurde (#121).</summary>
function WriterOf(const AFormats: TDictionary<string, TFileFormat>): TBulkFixWrite;
begin
  Result :=
    procedure(const AFileName, AText: string)
    begin
      // Jede Datei der Ergebnisse steht in AFormats: Beide füllt FixFile.
      TFileEncoding.SaveToFile(AFileName, AText, AFormats[AFileName]); // lsp-ignore: dictionary-get-without-check
    end;
end;

destructor TLinterFix.Destroy;
begin
  TLinterIndex.Release(FGroup);
  FOthers.Free;
  FGit.Free;
  FRelative.Free;
  FFormats.Free;
  inherited Destroy;
end;

function TLinterFix.Prepare(const AConfigRoot: string): Boolean;
var
  mBaselinePath: string;
begin
  FRulesRoot := TLinterSettings.ConfigFolderOf(AConfigRoot);
  FSettings := TLinterSettings.Load(AConfigRoot);
  FHost.Encodings.SetFolder(AConfigRoot, FSettings.DefaultEncoding);
  TLinterSettings.ApplyProfile(FOptions, FSettings);
  FFilter := TLinterSettings.FilterOf(FOptions);
  FAllRules := FHost.Rules.CheckAll;
  FFixRules := FHost.Rules.FixCheck(FOptions.FixRules);
  FFixOptions := TBulkFixOptions.Create(FOptions.FixRules, FSettings.FixMinConfidence, FHost.Rules.SafeFixRules());
  // Baseline (#97): Ihre Treffer bleiben unberührt. --fix verträgt sich nicht mit --update-baseline.
  mBaselinePath := TLinterBaseline.PathOf(FOptions, AConfigRoot);
  Result := TLinterBaseline.Load(FOptions, mBaselinePath, FBaseline);
  if Result then
  begin
    TLinterOutput.Error(cTexts[TLinterFixText.Header].Fmt([string.Join(', ', FOptions.FixRules),
      TFindingsOutput.ConfidenceText(FFixOptions.MinConfidence)]));
  end;
end;

function TLinterFix.Candidates(const AConfigRoot: string; out ASources: TPascalSourceFunc): TArray<string>;
var
  mTimings: TCheckTimings;
begin
  // Die Sammelkorrektur misst nicht (--timings gilt nur für die Prüfung).
  mTimings := Default(TCheckTimings);
  if not FOptions.NoIndex then
  begin
    FGroup := TLinterIndex.Load(FOptions, AConfigRoot, mTimings, nil, FHost);
  end;
  Result := TLinterFiles.Collect(FOptions.CheckTarget, FSettings, FHost.InstalledVersions, FHost.Encodings, FRoot,
    ASources);
  FPackages := TLinterFiles.Packages(Result, FHost.Encodings);
  FPrograms := TProjectFacts.ProgramsOf(TLinterFiles.Programs(Result, FHost.Encodings));
  if FOptions.ChangedRef <> '' then
  begin
    FGit := TLinterChanges.Detect(AConfigRoot, FSettings, FHost);
    Result := TLinterChanges.Select(FOptions, Result, FGit, FHost.Encodings);
  end;
end;

function TLinterFix.CheckOf(const AFileName, ARelativePath: string; const ASource: TPascalSource): TLinterFixCheck;
begin
  Result := Default(TLinterFixCheck);
  Result.Rules := FFixRules;
  Result.Settings := FSettings;
  Result.RelativePath := ARelativePath;
  Result.FileName := AFileName;
  Result.Project := TLinterIndex.ProjectOf(AFileName, FPackages, FPrograms, FGroup, FHost.Encodings);
  Result.Source := ASource;
  Result.Baseline := FBaseline;
  Result.Filter := FFilter;
  Result.Git := FGit;
  Result.ChangedLines := FOptions.ChangedLines;
end;

procedure TLinterFix.FixFile(const AFileName: string; const ASource: TPascalSource);
var
  mRelativePath, mText: string;
  mFormat: TFileFormat;
  mCheck: TLinterFixCheck;
  mRemainingCheck: TBulkFixCheck;
  mResult: TBulkFixFile;
  mChecked: TCheckedFile;
  mOptions: TBulkFixOptions;
  mOther: TBulkFixOtherFile;
  mOtherFormat: TFileFormat;
begin
  mRelativePath := ExtractRelativePath(IncludeTrailingPathDelimiter(FRoot), AFileName);
  if not FFilter.AcceptsFile(mRelativePath) then
  begin
    Exit;
  end;
  try
    mText := TFileEncoding.LoadFromFile(AFileName, FHost.Encodings, mFormat);
  except
    on E: Exception do
    begin
      FReadFailed := True;
      TLinterOutput.Error(Format('%s: %s', [AFileName, E.Message]));
      Exit;
    end;
  end;
  mCheck := CheckOf(AFileName, mRelativePath, ASource);
  mCheck.RulePath := TLinterFiles.RulePathOf(FRulesRoot, AFileName, mRelativePath);
  mOptions := FFixOptions;
  mOptions.ReadOther := FOthers.Reader();
  mResult := TBulkFix.Run(AFileName, mText, mOptions, CheckFunc(mCheck), TBulkFix.SyntaxErrorsWith(mCheck.Source));
  FOthers.Lock(mResult);
  FResults := FResults + [mResult];
  FFormats.AddOrSetValue(AFileName, mFormat);
  FRelative.AddOrSetValue(AFileName, StringReplace(mRelativePath, '\', '/', [rfReplaceAll]));
  // Andere Dateien schreibt WriteAll mit: in ihrer gelesenen Kodierung.
  for mOther in mResult.Others do
  begin
    if FOthers.TryGetFormat(mOther.FileName, mOtherFormat) then
    begin
      FFormats.AddOrSetValue(mOther.FileName, mOtherFormat);
    end;
  end;
  // Für den Exit-Code zählen alle Treffer, die nach der Korrektur bleiben.
  mCheck.Rules := FAllRules;
  mChecked := Default(TCheckedFile);
  mChecked.Path := mRelativePath;
  mChecked.FullPath := TPath.GetFullPath(AFileName);
  mRemainingCheck := CheckFunc(mCheck);
  mChecked.Findings := mRemainingCheck(mResult.NewText, mResult.Lines);
  FRemaining := FRemaining + [mChecked];
end;

procedure TLinterFix.Report;
var
  mResult: TBulkFixFile;
  mOther: TBulkFixOtherFile;
  mOutput, mChangedNames: string;
begin
  mOutput := '';
  mChangedNames := '';
  for mResult in FResults do
  begin
    if mResult.Changed then
    begin
      mOutput := mOutput + TBulkFix.Diff(FRelative[mResult.FileName], mResult);
      mChangedNames := mChangedNames + ', ' + FRelative[mResult.FileName];
      for mOther in mResult.Others do
      begin
        mChangedNames := mChangedNames + ', ' + StringReplace(ExtractRelativePath(IncludeTrailingPathDelimiter(FRoot),
          mOther.FileName), '\', '/', [rfReplaceAll]);
      end;
    end;
  end;
  mChangedNames := Copy(mChangedNames, 3, MaxInt);
  if FOptions.FixDryRun then
  begin
    TLinterOutput.Write(FOptions, mOutput);
  end
  else
  begin
    TBulkFix.WriteAll(FResults, WriterOf(FFormats));
  end;
  TLinterOutput.Error(TBulkFix.Summary(FResults, FOptions.FixDryRun, sLineBreak));
  if (mChangedNames <> '') and FOptions.FixDryRun then
  begin
    TLinterOutput.Error(cTexts[TLinterFixText.Affected].Fmt([mChangedNames]));
  end
  else if mChangedNames <> '' then
  begin
    TLinterOutput.Error(cTexts[TLinterFixText.Changed].Fmt([mChangedNames]));
  end;
end;

function TLinterFix.Execute(const AConfigRoot: string): Integer;
var
  mFileName: string;
  mFiles: TArray<string>;
  mSources: TPascalSourceFunc;
begin
  if not Prepare(AConfigRoot) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mFiles := Candidates(AConfigRoot, mSources);
  FreeAndNil(FOthers);
  FOthers := TBulkFixOtherReader.Create(mFiles);
  for mFileName in mFiles do
  begin
    FixFile(mFileName, mSources(mFileName));
  end;
  Report;
  Result := TFindingsOutput.ExitCode(FRemaining, FOptions.FailOn);
  if FReadFailed then
  begin
    Result := TFindingsOutput.cExitFailure;
  end;
end;

class function TLinterFix.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mTarget: TLinterTarget;
  mFix: TLinterFix;
begin
  TLinterOutput.Warnings(AOptions);
  if AOptions.Metrics or AOptions.Todos or AOptions.SuppressionStats or AOptions.SuppressionPatterns or
    AOptions.BaselineReport or AOptions.PruneBaseline or AOptions.UpdateBaseline then
  begin
    TLinterOutput.Error(cTexts[TLinterFixText.Conflicts].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.Resolve(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    mFix := TLinterFix.Create(AOptions, AHost);
    try
      Result := mFix.Execute(mTarget.ConfigRoot);
    finally
      mFix.Free;
    end;
  except
    on E: Exception do
    begin
      TLinterOutput.Error(Format('%s: %s', [E.ClassName, E.Message]));
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

class function TLinterFix.CheckFunc(const ACheck: TLinterFixCheck): TBulkFixCheck;
var
  mCheck: TLinterFixCheck;
begin
  mCheck := ACheck;
  Result :=
    function(const AText: string; const ALines: TBulkFixLineMap): TArray<TRuleFinding>
    begin
      Result := FindingsOf(mCheck, AText);
      if (mCheck.Git <> nil) and mCheck.ChangedLines then
      begin
        Result := InChangedLines(mCheck, Result, ALines);
      end;
    end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Fix', cTexts);

end.
