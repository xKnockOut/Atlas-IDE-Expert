/// <summary>Baselines des Servers, Sammelkorrektur, Auftrag für KI-Assistenten und Probelauf einer Regel.</summary>
/// <remarks>
/// Host-Rolle Shell: Baselines des Servers (#97, #530), die Sammelkorrektur (#1352) und der Auftrag für
/// KI-Assistenten aus markierten Befunden (#2570, prüft wie die Baseline) und der Probelauf einer Regel mit der
/// Baseline nur für diese Regel (#2602) sowie der Vorschlag einer Regel aus dem Code (#2609). Die Komposition reicht
/// Metrikquelle, Prüfkontext, Defines und Include-Suche als Dienste herein. Dateien liest und schreibt
/// Core.BaselineFiles, die Protokollzeilen bildet Core.Commands.BaselineLog.</remarks>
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
    FChecks: ILspBaselineCheckSource;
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
  System.SysUtils,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.Providers.DiskFileSystem,
  Rules.Contract.Api,
  Rules.Providers.FindingPrompts,
  Rules.Providers.BulkFix,
  Rules.Providers.RulePreview,
  Rules.Providers.RuleExample,
  Core.BaselineFiles,
  Core.Commands.BaselineLog,
  Adapters.Lsp.BaselineCheck,
  Adapters.Lsp.FindingsPrompt,
  Adapters.Lsp.BulkFix,
  Adapters.Lsp.RulePreview,
  Adapters.Lsp.MinimalCase,
  Rules.Providers.MinimalCase,
  Adapters.Lsp.RuleExample,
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

function BaselineFiles: TLspBaselineFiles;
begin
  Result := Default(TLspBaselineFiles);
  Result.Exists :=
    function(const AFileName: string): Boolean
    begin
      Result := TCoreBaselineFiles.Exists(AFileName);
    end;
  Result.Read :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := TCoreBaselineFiles.Read(AFileName, AText);
    end;
  Result.Write :=
    procedure(const AFileName, AText: string)
    begin
      TCoreBaselineFiles.Write(TDiskIndexFileSystem.Create as IIndexFileSystem, AFileName, AText);
    end;
  Result.SetAside :=
    function(const AFileName: string; out ATarget: string): Boolean
    begin
      Result := TCoreBaselineFiles.SetAside(AFileName, ATarget);
    end;
end;

{ TShellBaselines }

constructor TShellBaselines.Create(const AServices: TShellBaselineServices);
begin
  inherited Create;
  FServices := AServices;
  FChecks := TLspBaselineCheckAdapter.Create(ReadText, BulkFixContext, TShellRules.Checks);
  FFeatures := NewFeatures;
end;

destructor TShellBaselines.Destroy;
begin
  FFeatures := nil;
  FChecks := nil;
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
begin
  Result := FChecks.CheckFor(AFileName, ACheck);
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

end.
