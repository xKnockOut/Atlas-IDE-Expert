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
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Logging.Contract,
  Lsp.Adapters.Commands,
  Lsp.Metrics,
  Lsp.Baseline,
  Lsp.BulkFix,
  Lsp.DeprecatedUsages,
  Lsp.RulePreview,
  Lsp.RuleExample,
  Lsp.FindingsPrompt,
  Lsp.MinimalCase,
  Lsp.CompilerBaseline,
  Lsp.SyntaxDiagnostics,
  Rules.Contract.CheckContext,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.Preprocessor;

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
    FBaseline: TLspBaseline;
    FBulkFix: TLspBulkFix;
    FDeprecatedUsages: TLspDeprecatedUsages;
    FFindingsPrompt: TLspFindingsPrompt;
    FRulePreview: TLspRulePreview;
    FMinimalCase: TLspMinimalCase;
    FRuleExample: TLspRuleExample;
    FCompilerBaseline: TLspCompilerBaseline;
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
    /// <summary>Nach dem Schreiben einer Datei: Stand später auffrischen.</summary>
    procedure Written(AFileName: string);
    /// <summary>Befehl Baseline anlegen: prüft das ganze Projekt; ins Log nur Zahlen.</summary>
    function RunBaseline(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Auftrag aus markierten Befunden; ins Log nur die Zahl.</summary>
    function RunFindingsPrompt(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Sammelkorrektur: nur die Vorschau, geschrieben wird im Plugin.</summary>
    function RunBulkFix(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Übersicht veralteter Verwendungen; ersetzt wird im Plugin.</summary>
    function RunDeprecatedUsages(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Probelauf einer Regel; ACancellation bricht ab.</summary>
    function RunRulePreview(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Befehl Baseline für eine Regel.</summary>
    function RunRuleBaseline(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl minimaler Fall zu einem Befund; der Quelltext steht nur in der Antwort.</summary>
    function RunMinimalCase(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Beispiel zu einer Regel.</summary>
    function RunRuleExample(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Compilermeldung in die Baseline aufnehmen.</summary>
    function RunCompilerBaselineAdd(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Compilermeldungen gegen die Baseline einordnen.</summary>
    function RunCompilerBaselineClassify(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Baselines mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellBaselineServices);
    destructor Destroy; override;
    /// <summary>Baseline aktualisieren, Sammelkorrektur, veraltete Aufrufe, Compilermeldungen in die Baseline und Auftrag aus Befunden.
    /// </summary>
    procedure RegisterCommands(ACommands: TLspCommands);
    /// <summary>Compilermeldungen einordnen (Schnellbefehl im Editor).</summary>
    procedure RegisterClassifyCommand(ACommands: TLspCommands);
    /// <summary>Baseline der Prüfregeln.</summary>
    property Baseline: TLspBaseline read FBaseline;
    /// <summary>Baseline der Compilermeldungen.</summary>
    property CompilerBaseline: TLspCompilerBaseline read FCompilerBaseline;
  end;

/// <summary>Dateizugriffe der Baselines: lesen mit erkannter Kodierung, atomar schreiben, defekte
/// beiseitelegen.</summary>
function BaselineFiles: TLspBaselineFiles;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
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
  Shell.Composition.Rules;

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

{ TShellBaselines }

constructor TShellBaselines.Create(const AServices: TShellBaselineServices);
var
  mPrompts: IRuleFindingPrompts;
  mBulkFix: IRuleWorkspaceBulkFix;
  mRulePreview: IRuleWorkspacePreview;
  mCases: IRuleMinimalCase;
  mRuleExample: IRuleWorkspaceExample;
begin
  inherited Create;
  FServices := AServices;
  // Baseline (#97): dieselben Dateien wie die Metriken, Prüfung wie im Editor (Regeln, Index, Formulardatei).
  FBaseline := TLspBaseline.Create(MetricsSource, CheckFor, BaselineFiles);
  // Der Arbeitsbereich liest die Datei beim nächsten Prüfen neu; offene Dokumente gleich neu prüfen.
  FBaseline.OnWritten := Written;
  // Sammelkorrektur für das Plugin (#1352): Text, Regeln, Projekt, Index und Baseline wie die Editor-Prüfung, aber
  // nicht Live (unused-uses meldet sich nur außerhalb des Editors) und mit den Symbolen des Projekts wie der Linter.
  mBulkFix := TRuleBulkFixProvider.CreateForWorkspace(BulkFixContext, ReadText, BulkFixSource);
  FBulkFix := TLspBulkFix.Create(TLspBulkFixAdapter.Wrap(mBulkFix));
  // Veraltete Aufrufe projektweit (#568): Befunde der Regel deprecated-symbol wie im Editor, je Symbol gruppiert.
  FDeprecatedUsages := TLspDeprecatedUsages.Create(CheckFor);
  // Probelauf einer Regel (#2602): dasselbe Umfeld je Datei wie die Sammelkorrektur, die Regel allein unter dem
  // überlagerten Eintrag; die Baseline nur für diese Regel schreibt FBaseline.
  mRulePreview := TRulePreviewProvider.Create(BulkFixContext, ReadText);
  FRulePreview := TLspRulePreview.Create(MetricsSource, TLspRulePreviewAdapter.Wrap(mRulePreview), FBaseline);
  // Vorschlag einer Regel aus dem Code (#2609): dasselbe Umfeld und dieselbe Auflösung wie die Regel selbst.
  mRuleExample := TRuleExampleProvider.Create(BulkFixContext, ReadText);
  FRuleExample := TLspRuleExample.Create(TLspRuleExampleAdapter.Wrap(mRuleExample));
  // Compilermeldungen in derselben Baseline (#530): Text wie im Editor, offene Dokumente vor der Platte.
  FCompilerBaseline := TLspCompilerBaseline.Create(MetricsSource, ReadText, BaselineFiles);
  FCompilerBaseline.OnWritten := Written;
  // Auftrag für KI-Assistenten (#2570): Befunde wie die Baseline-Prüfung, Text wie im Editor.
  mPrompts := TRuleFindingPromptsProvider.Create;
  FFindingsPrompt := TLspFindingsPrompt.Create(CheckFor, ReadText, TLspFindingsPromptAdapter.Wrap(mPrompts));
  // Minimalfall zu einem Fehlalarm (#2604): Prüfung der gemeldeten Regel auf einem eigenen Index, Text wie im Editor.
  mCases := TRuleMinimalCaseProvider.Create(BulkFixContext, ReadText);
  FMinimalCase := TLspMinimalCase.Create(TLspMinimalCaseAdapter.Wrap(mCases));
end;

destructor TShellBaselines.Destroy;
begin
  FreeAndNil(FCompilerBaseline);
  FreeAndNil(FBaseline);
  FreeAndNil(FBulkFix);
  FreeAndNil(FDeprecatedUsages);
  FreeAndNil(FRulePreview);
  FreeAndNil(FRuleExample);
  FreeAndNil(FFindingsPrompt);
  FreeAndNil(FMinimalCase);
  inherited Destroy;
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

procedure TShellBaselines.Written(AFileName: string);
begin
  FServices.RefreshLater();
end;

function TShellBaselines.RunBaseline(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
  mAnswer: TJSONObject;
begin
  // Prüft das ganze Projekt: in großen Altprojekten dauert das; nur Zahlen ins Log, keine Pfade.
  mWatch := TStopwatch.StartNew;
  Result := FBaseline.Execute(AArguments);
  if Result is TJSONObject then
  begin
    mAnswer := TJSONObject(Result);
    FServices.Logger.Info(Format('Baseline aktualisiert: %d Treffer, %d Dateien geprüft ' +
      '(%d neu, %d entfernt, %d ohne Datei), %d ms', [mAnswer.GetValue<Integer>('total', -1),
      mAnswer.GetValue<Integer>('files', -1), mAnswer.GetValue<Integer>('added', -1),
      mAnswer.GetValue<Integer>('removed', -1), mAnswer.GetValue<Integer>('orphaned.count', -1),
      mWatch.ElapsedMilliseconds]));
  end;
end;

function TShellBaselines.RunDeprecatedUsages(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
begin
  // Nur die Übersicht; ersetzt wird im Plugin. Ins Log nur Zahlen, keine Pfade oder Namen.
  mWatch := TStopwatch.StartNew;
  Result := FDeprecatedUsages.Execute(AArguments);
  if Result is TJSONObject then
  begin
    FServices.Logger.Info(Format('Veraltete Aufrufe berechnet: %d Dateien, %d Gruppen, %d ms',
      [TJSONObject(Result).GetValue<Integer>('files', -1),
      (TJSONObject(Result).GetValue('groups') as TJSONArray).Count, mWatch.ElapsedMilliseconds]));
  end;
end;

function TShellBaselines.RunBulkFix(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
  mSummary: string;
begin
  // Nur die Vorschau; geschrieben wird im Plugin. Ins Log nur Zahlen und Regeln, keine Pfade.
  mWatch := TStopwatch.StartNew;
  Result := FBulkFix.Execute(AArguments);
  if not (Result is TJSONObject) then
  begin
    Exit;
  end;
  mSummary := TJSONObject(Result).GetValue<string>('summary', '');
  if Pos(sLineBreak, mSummary) > 0 then
  begin
    mSummary := Copy(mSummary, 1, Pos(sLineBreak, mSummary) - 1);
  end;
  FServices.Logger.Info(Format('Sammelkorrektur berechnet (%s), %d ms', [mSummary, mWatch.ElapsedMilliseconds]));
end;

function TShellBaselines.RunRulePreview(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mWatch: TStopwatch;
begin
  // Nur die Zahlen ins Log, keine Regel- oder Dateinamen.
  mWatch := TStopwatch.StartNew;
  Result := FRulePreview.Execute(AArguments, ACancellation);
  if Result is TJSONObject then
  begin
    FServices.Logger.Info(Format(
      'Probelauf einer Regel: %d von %d Dateien, %d Treffer, %d ms', // german-ok: Diagnoseprotokoll
      [TJSONObject(Result).GetValue<Integer>('next', -1), TJSONObject(Result).GetValue<Integer>('total', -1),
      TJSONObject(Result).GetValue<Integer>('after.findings', -1), mWatch.ElapsedMilliseconds]));
  end;
end;

function TShellBaselines.RunRuleBaseline(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
  mAnswer: TJSONObject;
begin
  mWatch := TStopwatch.StartNew;
  Result := FRulePreview.ExecuteBaseline(AArguments);
  if Result is TJSONObject then
  begin
    mAnswer := TJSONObject(Result);
    FServices.Logger.Info(Format(
      'Baseline für eine Regel: %d Einträge (%d neu, %d entfernt), %d ms', // german-ok: Diagnoseprotokoll
      [mAnswer.GetValue<Integer>('total', -1), mAnswer.GetValue<Integer>('added', -1),
      mAnswer.GetValue<Integer>('removed', -1), mWatch.ElapsedMilliseconds]));
  end;
end;

function TShellBaselines.RunRuleExample(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FRuleExample.Execute(AArguments);
end;

function TShellBaselines.RunFindingsPrompt(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
begin
  // Nur die Zahl ins Log; Pfade und Meldungen bleiben in der Antwort.
  mWatch := TStopwatch.StartNew;
  Result := FFindingsPrompt.Execute(AArguments);
  if Result is TJSONObject then
  begin
    FServices.Logger.Info(Format('Auftrag aus %d Befunden erzeugt, %d ms',
      [TJSONObject(Result).GetValue<Integer>('count', -1), mWatch.ElapsedMilliseconds]));
  end;
end;

function TShellBaselines.RunMinimalCase(const AArguments: TJSONArray): TJSONValue;
var
  mWatch: TStopwatch;
  mAnswer: TJSONObject;
begin
  // Nur Zahlen ins Log; der Fall mit dem Quelltext steht allein in der Antwort an das Plugin.
  mWatch := TStopwatch.StartNew;
  Result := FMinimalCase.Execute(AArguments);
  if Result is TJSONObject then
  begin
    mAnswer := TJSONObject(Result);
    FServices.Logger.Info(cTexts[TBaselineHostText.MinimalCaseDone].Fmt([mAnswer.GetValue<Integer>('lines', -1),
      mAnswer.GetValue<Integer>('originalLines', -1), mAnswer.GetValue<Integer>('checks', -1),
      Integer(mWatch.ElapsedMilliseconds)]));
  end;
end;

function TShellBaselines.RunCompilerBaselineAdd(const AArguments: TJSONArray): TJSONValue;
var
  mAnswer: TJSONObject;
begin
  Result := FCompilerBaseline.ExecuteAdd(AArguments);
  if Result is TJSONObject then
  begin
    mAnswer := TJSONObject(Result);
    FServices.Logger.Info(Format('Compilermeldungen in die Baseline: %d Einträge (%d neu, %d entfernt)',
      [mAnswer.GetValue<Integer>('total', -1), mAnswer.GetValue<Integer>('added', -1),
      mAnswer.GetValue<Integer>('removed', -1)]));
  end;
end;

function TShellBaselines.RunCompilerBaselineClassify(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FCompilerBaseline.ExecuteClassify(AArguments);
end;

procedure TShellBaselines.RegisterCommands(ACommands: TLspCommands);
begin
  ACommands.Register(TLspBaseline.cCommand, RunBaseline);
  ACommands.Register(TLspBulkFix.cCommand, RunBulkFix);
  ACommands.Register(TLspDeprecatedUsages.cCommand, RunDeprecatedUsages);
  ACommands.RegisterCancellable(TLspRulePreview.cCommand, RunRulePreview);
  ACommands.Register(TLspRulePreview.cBaselineCommand, RunRuleBaseline);
  ACommands.Register(TLspRuleExample.cCommand, RunRuleExample);
  ACommands.Register(TLspCompilerBaseline.cAddCommand, RunCompilerBaselineAdd);
  ACommands.Register(TLspFindingsPrompt.cCommand, RunFindingsPrompt);
  ACommands.Register(TLspMinimalCase.cCommand, RunMinimalCase);
end;

procedure TShellBaselines.RegisterClassifyCommand(ACommands: TLspCommands);
begin
  ACommands.Register(TLspCompilerBaseline.cClassifyCommand, RunCompilerBaselineClassify);
end;

initialization
  TAtlasTextTables.Add('Shell.Composition.Baselines', cTexts);

end.
