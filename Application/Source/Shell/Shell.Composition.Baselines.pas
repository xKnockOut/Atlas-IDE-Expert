/// <summary>Baselines des Servers, Sammelkorrektur, Auftrag für KI-Assistenten und Probelauf einer Regel.</summary>
/// <remarks>
/// Internals-Rolle Shell: Baselines des Servers (#97, #530), die Sammelkorrektur (#1352) und der Auftrag für
/// KI-Assistenten aus markierten Befunden (#2570, prüft wie die Baseline) und der Probelauf einer Regel mit der
/// Baseline nur für diese Regel (#2602) sowie der Vorschlag einer Regel aus dem Code (#2609). Die Komposition reicht
/// Metrikquelle, Prüfkontext, Defines und Include-Suche als Dienste herein; Dateien liest und schreibt die Unit
/// selbst. Die Befehle dazu schreiben nur Zahlen ins Log, keine Pfade.</remarks>
unit Shell.Composition.Baselines;

interface

uses
  Atlas.Common.Logging.Contract,
  Lsp.Adapters.Commands,
  Lsp.Contract.Metrics,
  Lsp.Contract.Baseline,
  Lsp.Contract.Diagnostics,
  Rules.Contract.CheckContext,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TShellReadTextFunc = reference to function(const AFileName: string; out AText: string): Boolean;
  TShellRuleContextFunc = reference to function(const AUri: string; out AContext: TRuleCheckContext): Boolean;
  TShellIncludeResolverFunc = reference to function(const AUri: string): TIncludeResolver;
  TShellRefreshProc = reference to procedure;

  /// <summary>Was die Baselines von der Komposition brauchen.</summary>
  TShellBaselineServices = record
    MetricsSourceFor: TLspMetricsSourceFunc;
    ReadText: TShellReadTextFunc;
    RuleContextFor: TShellRuleContextFunc;
    DefinesFor: TDefinesProvider;
    IncludeResolverFor: TShellIncludeResolverFunc;
    /// <summary>Offene Dokumente bald neu prüfen.</summary>
    RefreshLater: TShellRefreshProc;
    Logger: ILogger;
  end;

  /// <summary>Baseline der Befunde, Baseline der Compilermeldungen, Sammelkorrektur und Auftrag aus Befunden.</summary>
  TShellBaselines = class
  private
    FServices: TShellBaselineServices;
    /// <summary>Befehle zur Baseline und zu Regeln über das ganze Projekt.</summary>
    FFeatures: TArray<IServerCommandFeature>;
    /// <summary>Erzeugt die Befehle über den Diensten.</summary>
    function NewFeatures: TArray<IServerCommandFeature>;
    /// <summary>Quelle für die Metriken von AFileName (mit AProject das ganze Projekt) in ASource.</summary>
    function MetricsSource(const AFileName: string; AProject: Boolean; out ASource: TLspMetricsSource): Boolean;
    /// <summary>Liest den Text von AFileName.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Prüfung für die Baseline von AFileName in ACheck; False ohne Regelkontext.</summary>
    function CheckFor(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
    /// <summary>Regelkontext für die Sammelkorrektur der Datei AUri.</summary>
    function BulkFixContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
    /// <summary>Quelltext von AFileName mit den Symbolen seines Projekts für die Sammelkorrektur.</summary>
    function BulkFixSource(const AFileName: string): TPascalSource;
  public
    /// <summary>Baselines mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellBaselineServices);
    destructor Destroy; override;
    /// <summary>Baseline aktualisieren, Sammelkorrektur, veraltete Aufrufe, Compilermeldungen in die Baseline und Auftrag aus Befunden.
    /// </summary>
    procedure RegisterCommands(ACommands: TLspCommands);
    /// <summary>Dateizugriff der Baseline; nach dem Schreiben prüft der Server die offenen Dokumente neu.</summary>
    function RefreshingFiles: TLspBaselineFiles;
  end;

/// <summary>Dateizugriffe der Baselines: lesen mit erkannter Kodierung, atomar schreiben, defekte
/// beiseitelegen.</summary>
function BaselineFiles: TLspBaselineFiles;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Rules.Contract.Api,
  Rules.Providers.FindingPrompts,
  Rules.Providers.BulkFix,
  Rules.Providers.RulePreview,
  Rules.Providers.RuleExample,
  Adapters.Lsp.FindingsPrompt,
  Adapters.Lsp.BulkFix,
  Adapters.Lsp.RulePreview,
  Adapters.Lsp.MinimalCase,
  Rules.Providers.MinimalCase,
  Adapters.Lsp.RuleExample,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json,
  Adapters.JsonRpc.CommandLog,
  Shell.Composition.Rules,
  Lsp.Providers.Baseline,
  Lsp.Adapters.BulkFix,
  Lsp.Adapters.RuleExample,
  Lsp.Adapters.FindingsPrompt,
  Lsp.Adapters.MinimalCase,
  Lsp.Adapters.DeprecatedUsages,
  Lsp.Adapters.CompilerBaseline,
  Lsp.Adapters.RulePreview;

type
{$SCOPEDENUMS ON}
  TBaselineHostText = (NotWritten, MinimalCaseDone);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TBaselineHostText] of TAtlasText = (
    (De: '%s nicht geschrieben (%s)'; En: '%s not written (%s)'),
    (De: 'Minimalfall berechnet: %d von %d Zeilen, %d Prüfungen, %d ms';
     En: 'Minimal case built: %d of %d lines, %d checks, %d ms'));

function BaselineFileExists(const AFileName: string): Boolean;
begin
  Result := TFile.Exists(AFileName);
end;

function ReadBaselineFile(const AFileName: string; out AText: string): Boolean;
var
  mFileFormat: TFileFormat;
begin
  Result := TFile.Exists(AFileName);
  if Result then
  begin
    AText := TFileEncoding.LoadFromFile(AFileName, mFileFormat);
  end
  else
  begin
    AText := '';
  end;
end;

procedure WriteBaselineFile(const AFileName, AText: string);
var
  mDisk: IIndexFileSystem;
  mError: string;
begin
  // Atomar wie der Index-Cache: Der Arbeitsbereich liest die Datei nach dem Zeitstempel und sah
  // mit TFile.WriteAllText womöglich einen halben Stand; ein Abbruch hinterließ eine kaputte Baseline.
  // UTF-8 ohne BOM wie bisher.
  mDisk := TDiskIndexFileSystem.Create;
  if not mDisk.WriteBytes(AFileName, TEncoding.UTF8.GetBytes(AText), mError) then
  begin
    raise EInOutError.Create(cTexts[TBaselineHostText.NotWritten].Fmt([AFileName, mError]));
  end;
end;

function SetBaselineAside(const AFileName: string; out ATarget: string): Boolean;
begin
  ATarget := AFileName + '.defekt';
  // Eine ältere beiseitegelegte Datei wird in einem Schritt ersetzt: Die jüngere hat den neueren Stand.
  Result := TAtomicFile.Replace(AFileName, ATarget);
end;

function BaselineFiles: TLspBaselineFiles;
begin
  Result := Default(TLspBaselineFiles);
  Result.Exists := BaselineFileExists;
  Result.Read := ReadBaselineFile;
  Result.Write := WriteBaselineFile;
  Result.SetAside := SetBaselineAside;
end;

// Protokollzeilen der Befehle: nur Zahlen und Regeln, keine Pfade oder Namen.

function BaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  // Prüft das ganze Projekt: In großen Altprojekten dauert das.
  Result := Format('Baseline aktualisiert: %d Treffer, %d Dateien geprüft (%d neu, %d entfernt, %d ohne Datei), %d ms',
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('files', -1),
    AAnswer.GetValue<Integer>('added', -1), AAnswer.GetValue<Integer>('removed', -1),
    AAnswer.GetValue<Integer>('orphaned.count', -1), AElapsedMs]);
end;

function BulkFixLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
var
  mSummary: string;
begin
  // Nur die Vorschau; geschrieben wird im Plugin.
  mSummary := AAnswer.GetValue<string>('summary', '');
  if Pos(sLineBreak, mSummary) > 0 then
  begin
    mSummary := Copy(mSummary, 1, Pos(sLineBreak, mSummary) - 1);
  end;
  Result := Format('Sammelkorrektur berechnet (%s), %d ms', [mSummary, AElapsedMs]);
end;

function DeprecatedUsagesLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Veraltete Aufrufe berechnet: %d Dateien, %d Gruppen, %d ms',
    [AAnswer.GetValue<Integer>('files', -1), Length(TJsonRead.Objects(AAnswer, 'groups')), AElapsedMs]);
end;

function RulePreviewLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Probelauf einer Regel: %d von %d Dateien, %d Treffer, %d ms', // german-ok: Diagnoseprotokoll
    [AAnswer.GetValue<Integer>('next', -1), AAnswer.GetValue<Integer>('total', -1),
    AAnswer.GetValue<Integer>('after.findings', -1), AElapsedMs]);
end;

function RuleBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format(
    'Baseline für eine Regel: %d Einträge (%d neu, %d entfernt), %d ms', // german-ok: Diagnoseprotokoll
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('added', -1),
    AAnswer.GetValue<Integer>('removed', -1), AElapsedMs]);
end;

function CompilerBaselineLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Compilermeldungen in die Baseline: %d Einträge (%d neu, %d entfernt), %d ms',
    [AAnswer.GetValue<Integer>('total', -1), AAnswer.GetValue<Integer>('added', -1),
    AAnswer.GetValue<Integer>('removed', -1), AElapsedMs]);
end;

function FindingsPromptLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  Result := Format('Auftrag aus %d Befunden erzeugt, %d ms', [AAnswer.GetValue<Integer>('count', -1), AElapsedMs]);
end;

function MinimalCaseLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
begin
  // Der Fall mit dem Quelltext steht allein in der Antwort an das Plugin.
  Result := cTexts[TBaselineHostText.MinimalCaseDone].Fmt([AAnswer.GetValue<Integer>('lines', -1),
    AAnswer.GetValue<Integer>('originalLines', -1), AAnswer.GetValue<Integer>('checks', -1), Integer(AElapsedMs)]);
end;

{ TShellBaselines }

constructor TShellBaselines.Create(const AServices: TShellBaselineServices);
begin
  inherited Create;
  FServices := AServices;
  FFeatures := NewFeatures;
end;

destructor TShellBaselines.Destroy;
begin
  FFeatures := nil;
  inherited Destroy;
end;

function TShellBaselines.NewFeatures: TArray<IServerCommandFeature>;
var
  mBaseline: ILspBaseline;
  mPrompts: IRuleFindingPrompts;
  mBulkFix: IRuleWorkspaceBulkFix;
  mRulePreview: IRuleWorkspacePreview;
  mCases: IRuleMinimalCase;
  mRuleExample: IRuleWorkspaceExample;
begin
  // Baseline (#97): dieselben Dateien wie die Metriken, Prüfung wie im Editor (Regeln, Index, Formulardatei).
  mBaseline := TLspBaseline.Create(MetricsSource, CheckFor, RefreshingFiles);
  // Sammelkorrektur für das Plugin (#1352): Text, Regeln, Projekt, Index und Baseline wie die Editor-Prüfung, aber
  // nicht Live (unused-uses meldet sich nur außerhalb des Editors) und mit den Symbolen des Projekts wie der Linter.
  mBulkFix := TRuleBulkFixProvider.CreateForWorkspace(BulkFixContext, ReadText, BulkFixSource);
  // Probelauf einer Regel (#2602): dasselbe Umfeld je Datei wie die Sammelkorrektur, die Regel allein unter dem
  // überlagerten Eintrag; die Baseline nur für diese Regel schreibt mBaseline.
  mRulePreview := TRulePreviewProvider.Create(BulkFixContext, ReadText);
  // Vorschlag einer Regel aus dem Code (#2609): dasselbe Umfeld und dieselbe Auflösung wie die Regel selbst.
  mRuleExample := TRuleExampleProvider.Create(BulkFixContext, ReadText);
  mPrompts := TRuleFindingPromptsProvider.Create;
  mCases := TRuleMinimalCaseProvider.Create(BulkFixContext, ReadText);
  Result := TArray<IServerCommandFeature>.Create(mBaseline,
    TLspBulkFix.Create(TLspBulkFixAdapter.Wrap(mBulkFix)),
    // Veraltete Aufrufe projektweit (#568): Befunde der Regel deprecated-symbol wie im Editor, je Symbol gruppiert.
    TLspDeprecatedUsages.Create(CheckFor),
    TLspRulePreview.Create(MetricsSource, TLspRulePreviewAdapter.Wrap(mRulePreview), mBaseline),
    TLspRuleExample.Create(TLspRuleExampleAdapter.Wrap(mRuleExample)),
    // Compilermeldungen in derselben Baseline (#530): Text wie im Editor, offene Dokumente vor der Platte.
    TLspCompilerBaseline.Create(MetricsSource, ReadText, RefreshingFiles),
    // Auftrag für KI-Assistenten (#2570): Befunde wie die Baseline-Prüfung, Text wie im Editor.
    TLspFindingsPrompt.Create(CheckFor, ReadText, TLspFindingsPromptAdapter.Wrap(mPrompts)),
    // Minimalfall zu einem Fehlalarm (#2604): Prüfung der gemeldeten Regel auf einem eigenen Index, Text wie im Editor.
    TLspMinimalCase.Create(TLspMinimalCaseAdapter.Wrap(mCases)));
end;

function TShellBaselines.RefreshingFiles: TLspBaselineFiles;
begin
  Result := BaselineFiles;
  // Der Arbeitsbereich liest die Datei beim nächsten Prüfen neu; offene Dokumente gleich neu prüfen.
  Result.Written :=
    procedure(AFileName: string)
    begin
      FServices.RefreshLater();
    end;
end;

function TShellBaselines.MetricsSource(const AFileName: string; AProject: Boolean;
  out ASource: TLspMetricsSource): Boolean;
begin
  Result := FServices.MetricsSourceFor(AFileName, AProject, ASource);
end;

function TShellBaselines.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

function TShellBaselines.CheckFor(const AFileName: string; out ACheck: TLspBaselineCheck): Boolean;
var
  mContext: TRuleCheckContext;
  mTree: TSyntaxTree;
  mExtension: string;
begin
  ACheck := Default(TLspBaselineCheck);
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := ((mExtension = '.pas') or (mExtension = '.dpr') or (mExtension = '.dpk')) and
    ReadText(AFileName, ACheck.Text) and FServices.RuleContextFor(TDocumentUris.FromPath(AFileName), mContext) and
    (mContext.RelativePath <> '');
  if not Result then
  begin
    Exit;
  end;
  ACheck.RelativePath := mContext.RelativePath;
  mTree := TSyntaxTreeCache.ParseFile(AFileName, ACheck.Text);
  try
    ACheck.Findings := TShellRules.Checks.Findings(mContext, ACheck.Text, TSyntaxTree.HandleOf(mTree));
  finally
    mTree.Free;
  end;
end;

function TShellBaselines.BulkFixContext(const AUri: string; out AContext: TRuleCheckContext): Boolean;
begin
  Result := FServices.RuleContextFor(AUri, AContext);
end;

function TShellBaselines.BulkFixSource(const AFileName: string): TPascalSource;
var
  mDefines: TArray<string>;
  mUri: string;
begin
  mUri := TDocumentUris.FromPath(AFileName);
  if not FServices.DefinesFor(mUri, mDefines) then
  begin
    mDefines := nil;
  end;
  Result := TPascalSource.Create(AFileName, mDefines, FServices.IncludeResolverFor(mUri));
end;

procedure TShellBaselines.RegisterCommands(ACommands: TLspCommands);
var
  mLog: TServerCommandLog;
begin
  mLog := TServerCommandLog.Create(ACommands, FServices.Logger);
  try
    mLog.Describe(TLspBaseline.cCommand, BaselineLine);
    mLog.Describe(TLspBulkFix.cCommand, BulkFixLine);
    mLog.Describe(TLspDeprecatedUsages.cCommand, DeprecatedUsagesLine);
    mLog.Describe(TLspRulePreview.cCommand, RulePreviewLine);
    mLog.Describe(TLspRulePreview.cBaselineCommand, RuleBaselineLine);
    mLog.Describe(TLspCompilerBaseline.cAddCommand, CompilerBaselineLine);
    mLog.Describe(TLspFindingsPrompt.cCommand, FindingsPromptLine);
    mLog.Describe(TLspMinimalCase.cCommand, MinimalCaseLine);
    mLog.Add(FFeatures);
  finally
    mLog.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.Baselines', cTexts);

end.
