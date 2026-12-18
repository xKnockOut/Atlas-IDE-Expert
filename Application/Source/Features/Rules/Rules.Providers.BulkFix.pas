/// <summary>Anbieter von IRuleBulkFix und IRuleWorkspaceBulkFix: sichere Sammelkorrektur je Datei.</summary>
/// <remarks>
/// Anbieter von IRuleBulkFix und IRuleWorkspaceBulkFix (Rules.Contract.Api): TBulkFix je Datei.
/// IRuleBulkFix (fix_findings): Regeln, Projekte und Symbole gibt der Host beim Anlegen mit, die Prüfung je Durchgang
/// läuft ohne Baseline. IRuleWorkspaceBulkFix (atlas.server.fixFindings): Text, Regeln, Einstellungen, Projekt und
/// Baseline je Datei aus dem Umfeld der Prüfung (TRuleContextProvider) wie im Editor. Korrekturen, die eine andere
/// Datei mit ändern (.dproj zum Formular-Kommentar der .dpr), lesen beide wie die Regel von der Platte
/// (TBulkFixOtherReader), aber keine, die selbst korrigiert wird oder schon zu einer früheren gehört.
/// </remarks>
unit Rules.Providers.BulkFix;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Rules.Checker,
  Rules.CheckContext,
  Rules.Contract.Api,
  Atlas.Common.Pascal.Contract;

type
  /// <summary>ARules im Konstruktor von TBoundRuleProvider: alle Regeln.</summary>
  TRuleBulkFixProvider = class(TBoundRuleProvider, IRuleBulkFix, IRuleWorkspaceBulkFix)
  private
    FContexts: TRuleContextProvider;
    FRead: TDocumentReadText;
    function IRuleWorkspaceBulkFix.Run = RunFiles;
  public
    /// <summary>Für IRuleWorkspaceBulkFix: AContexts gibt das Umfeld je Datei (URI), ARead den Text (Editor vor
    /// Platte), ASource die Symbole (nil = Vordefinitionen).</summary>
    constructor CreateForWorkspace(const AContexts: TRuleContextProvider; const ARead: TDocumentReadText;
      const ASource: TPascalSourceFunc);
    /// <inheritdoc/>
    function Run(const AFiles: TArray<TRuleBulkFixInput>; const AFixRules: TArray<string>;
      const AMinConfidence: string; const ASettings: TServerSettings; out ARun: TRuleBulkFixRun;
      out AError: string): Boolean;
    /// <summary>Sammelkorrektur der Dateien AFileNames mit Text und Umfeld aus dem Arbeitsbereich; False mit AError bei
    /// Fehlern.</summary>
    function RunFiles(const AFileNames: TArray<string>; const AFixRules: TArray<string>;
      const AMinConfidence: string; AIgnoreBaseline: Boolean; out ARun: TRuleBulkFixRun;
      out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Findings.Baseline,
  Rules.Contract,
  Atlas.Common.Findings.BulkFix,
  Rules.Catalog,
  Atlas.Common.Checks.Contract,
  Rules.BulkFixRules;

/// <summary>Ergebnis einer Datei für die API; Diff mit ADiffPath.</summary>
function OutputOf(const AResult: TBulkFixFile; const ADiffPath: string): TRuleBulkFixOutput;
var
  mIndex: Integer;
begin
  Result := Default(TRuleBulkFixOutput);
  Result.FileName := AResult.FileName;
  Result.OldText := AResult.OldText;
  Result.NewText := AResult.NewText;
  Result.Changed := AResult.Changed;
  Result.Rejected := AResult.Rejected;
  Result.Cycle := AResult.Cycle;
  Result.FixCount := AResult.FixCount;
  SetLength(Result.Applied, Length(AResult.Applied));
  for mIndex := 0 to High(AResult.Applied) do
  begin
    Result.Applied[mIndex].RuleId := AResult.Applied[mIndex].RuleId;
    Result.Applied[mIndex].Count := AResult.Applied[mIndex].Count;
  end;
  Result.Diff := TBulkFix.Diff(StringReplace(ADiffPath, '\', '/', [rfReplaceAll]), AResult);
  SetLength(Result.Others, Length(AResult.Others));
  for mIndex := 0 to High(AResult.Others) do
  begin
    Result.Others[mIndex].FileName := AResult.Others[mIndex].FileName;
    Result.Others[mIndex].OldText := AResult.Others[mIndex].OldText;
    Result.Others[mIndex].NewText := AResult.Others[mIndex].NewText;
  end;
end;


/// <summary>Projekt der Datei AFileName aus dem Umfeld der Prüfung.</summary>
function ProjectOf(const AContext: TRuleCheckContext; const AFileName: string): TCheckProject;
begin
  Result := Default(TCheckProject);
  Result.Application := AContext.Application;
  Result.Name := AContext.ProjectName;
  Result.AutoCreateForms := AContext.AutoCreateForms;
  Result.ProjectMainSource := AContext.ProjectMainSource;
  Result.FileName := AFileName;
  Result.Services := AContext.Services;
end;

/// <summary>Pfade der Eingaben.</summary>
function InputNames(const AFiles: TArray<TRuleBulkFixInput>): TArray<string>;
var
  mFile: TRuleBulkFixInput;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    Result := Result + [mFile.FileName];
  end;
end;

{ TRuleBulkFixProvider }

function TRuleBulkFixProvider.Run(const AFiles: TArray<TRuleBulkFixInput>; const AFixRules: TArray<string>;
  const AMinConfidence: string; const ASettings: TServerSettings; out ARun: TRuleBulkFixRun;
  out AError: string): Boolean;
var
  mConfidence: TRuleConfidence;
  mOptions: TBulkFixOptions;
  mRules: TArray<IRule>;
  mResults: TArray<TBulkFixFile>;
  mSource: TPascalSource;
  mIndex: Integer;
  mOthers: TBulkFixOtherReader;
begin
  ARun := Default(TRuleBulkFixRun);
  Result := TBulkFix.MinConfidenceOf(ASettings.FixMinConfidence, AMinConfidence, mConfidence, AError);
  if not Result then
  begin
    Exit;
  end;
  mOptions := TBulkFixOptions.Create(AFixRules, mConfidence,
    TRuleBulkFix.SafeRulesOf(TRuleCatalog.Shared.Entries));
  mRules := TRuleBulkFix.RulesFor(FRules, AFixRules);
  mResults := nil;
  SetLength(mResults, Length(AFiles));
  SetLength(ARun.Files, Length(AFiles));
  mOthers := TBulkFixOtherReader.Create(InputNames(AFiles));
  try
    mOptions.ReadOther := mOthers.Reader();
    for mIndex := 0 to High(AFiles) do
    begin
      mSource := TFileChecker.SourceOf(FSource, AFiles[mIndex].FileName);
      mResults[mIndex] := TBulkFix.Run(AFiles[mIndex].FileName, AFiles[mIndex].Text, mOptions,
        TRuleBulkFix.CheckWith(mRules, ASettings, AFiles[mIndex].RelativePath,
        TFileChecker.ProjectOf(FProject, AFiles[mIndex].FileName), mSource), TBulkFix.SyntaxErrorsWith(mSource));
      mOthers.Lock(mResults[mIndex]);
      ARun.Files[mIndex] := OutputOf(mResults[mIndex], AFiles[mIndex].RelativePath);
    end;
  finally
    mOthers.Free;
  end;
  ARun.PreviewSummary := TBulkFix.Summary(mResults, True, sLineBreak);
  ARun.WrittenSummary := TBulkFix.Summary(mResults, False, sLineBreak);
end;

constructor TRuleBulkFixProvider.CreateForWorkspace(const AContexts: TRuleContextProvider;
  const ARead: TDocumentReadText; const ASource: TPascalSourceFunc);
begin
  inherited Create(nil, nil, ASource);
  FContexts := AContexts;
  FRead := ARead;
end;

function TRuleBulkFixProvider.RunFiles(const AFileNames: TArray<string>; const AFixRules: TArray<string>;
  const AMinConfidence: string; AIgnoreBaseline: Boolean; out ARun: TRuleBulkFixRun;
  out AError: string): Boolean;
var
  mFileName, mText, mRelativePath: string;
  mContext: TRuleCheckContext;
  mConfidence: TRuleConfidence;
  mSource: TPascalSource;
  mOptions: TBulkFixOptions;
  mResults: TArray<TBulkFixFile>;
  mOthers: TBulkFixOtherReader;
  mBaseline: IRuleBaseline;
begin
  ARun := Default(TRuleBulkFixRun);
  AError := '';
  mResults := nil;
  mOthers := TBulkFixOtherReader.Create(AFileNames);
  try
    for mFileName in AFileNames do
    begin
      if not (Assigned(FRead) and FRead(mFileName, mText) and
        TRuleContexts.Lookup(FContexts, TDocumentUris.FromPath(mFileName), mContext)) then
      begin
        Continue;
      end;
      if not TBulkFix.MinConfidenceOf(mContext.Settings.FixMinConfidence, AMinConfidence, mConfidence, AError) then
      begin
        ARun := Default(TRuleBulkFixRun);
        Exit(False);
      end;
      mRelativePath := mContext.RelativePath;
      if mRelativePath = '' then
      begin
        mRelativePath := ExtractFileName(mFileName);
      end;
      mSource := TFileChecker.SourceOf(FSource, mFileName);
      mBaseline := mContext.Baseline;
      if AIgnoreBaseline then
      begin
        mBaseline := nil;
      end;
      mOptions := TBulkFixOptions.Create(AFixRules, mConfidence,
        TRuleBulkFix.SafeRulesOf(TRuleCatalog.Shared.Entries));
      mOptions.ReadOther := mOthers.Reader();
      mResults := mResults + [TBulkFix.Run(mFileName, mText, mOptions,
        TRuleBulkFix.CheckWith(TRuleBulkFix.RulesFor(mContext.Rules, AFixRules), mContext.Settings,
          mRelativePath, ProjectOf(mContext, mFileName), mSource, mBaseline),
        TBulkFix.SyntaxErrorsWith(mSource))];
      mOthers.Lock(mResults[High(mResults)]);
      ARun.Files := ARun.Files + [OutputOf(mResults[High(mResults)], mRelativePath)];
    end;
  finally
    mOthers.Free;
  end;
  ARun.PreviewSummary := TBulkFix.Summary(mResults, True, sLineBreak);
  ARun.WrittenSummary := TBulkFix.Summary(mResults, False, sLineBreak);
  Result := True;
end;

end.
