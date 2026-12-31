/// <summary>MCP-Modus: Quelle des Werkzeugs refactor mit den Code-Aktionen und Refactorings des Servers.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Quelle des Werkzeugs refactor (#2150). Legt dieselben Code-Aktionen
/// (TLspCodeActions) und Refactorings des Servers (TShellRefactorings samt ihrer Befehle) wie die Komposition an,
/// aber über den Diensten des MCP-Laufs und mit eigenem Dokumentspeicher: Run öffnet die Datei für einen Aufruf
/// und schließt sie danach wieder. Regelkorrekturen bleiben bei apply_code_action (ohne Regelkontext).</remarks>
unit Shell.Mcp.RefactorHost;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CodeActions,
  Editing.Contract.CodeActions,
  Mcp.EditTools,
  Mcp.RefactorTools,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Refactorings,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Einstellungen der Datei (atlas.json ihres Arbeitsbereichs).</summary>
  TMcpRefactorSettingsFunc = reference to function(const AFileName: string): TServerSettings;

  /// <summary>refactor über den Code-Aktionen des Servers; lebt so lange wie die Werkzeuge, die es halten.</summary>
  IMcpRefactorHost = interface
    ['{2BD0AEF6-9A39-4A3E-8966-B708304A4EA2}']
    /// <summary>refactor für ARequest; ARequest.FileName ist mit seinem Text für den Aufruf geöffnet. Liest die Datei
    /// über AEdit.ReadText; EMcpToolError, wenn sie nicht lesbar ist oder (mit ARequest.Kind) noch Merge-Konflikte
    /// enthält.</summary>
    function Run(AEdit: TMcpEditTools; const ARequest: TMcpRefactorRequest): string;
  end;

  /// <summary>Was refactor vom MCP-Lauf braucht.</summary>
  TMcpRefactorHostServices = record
    Logger: ILogger;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    Namespaces: TShellNamesFunc;
    ProjectFiles: TShellNamesFunc;
    /// <summary>Lesen von der Platte; geöffnete Dokumente des Hosts haben Vorrang.</summary>
    ReadText: TReferenceReadText;
    SettingsFor: TMcpRefactorSettingsFunc;
    FormatStyleFor: TShellFormatStyleFunc;
    DelphiVersionFor: TShellUriTextFunc;
    NewNamesFor: TShellNewNamesFunc;
    ProjectFor: TShellProjectFunc;
  end;

  TMcpRefactorHost = class(TInterfacedObject, IMcpRefactorHost)
  private
    FServices: TMcpRefactorHostServices;
    FDocuments: IDocumentStore;
    FCommands: TLspCommands;
    FRefactorings: TShellRefactorings;
    FCodeActions: TLspCodeActions;
    /// <summary>Text von AFileName; offenes Dokument vor der Platte.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Einstellungen für die Datei AUri.</summary>
    function Settings(const AUri: string): TServerSettings;
    function Refactoring(const AUri: string): TRefactoringSettings;
    /// <summary>Sprachstand für die Datei AUri.</summary>
    function LanguageLevel(const AUri: string): string;
    /// <summary>Dienste für die Refactorings.</summary>
    function RefactoringServices: TShellRefactoringServices;
    /// <summary>Einstellungen der Quelltextaktionen.</summary>
    function SourceActionSettings: TEditingCodeActionSettings;
    /// <summary>Setzt die Rückfragen der Code-Aktionen.</summary>
    procedure ConfigureCodeActions;
    /// <summary>Quelle für das Werkzeug refactor.</summary>
    function Source: TMcpRefactorSource;
  public
    /// <summary>Quelle mit den Diensten AServices und eigenem Dokumentspeicher.</summary>
    constructor Create(const AServices: TMcpRefactorHostServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(AEdit: TMcpEditTools; const ARequest: TMcpRefactorRequest): string;
  end;

implementation

uses
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Limits,
  System.JSON,
  Adapters.Lsp.CompanionFiles,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Documents.ConflictGuard,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Contract.Api,
  Rules.Providers.DocumentActions,
  Adapters.Lsp.RuleActions,
  Adapters.Lsp.SourceActions,
  Editing.Composition,
  Mcp.Server,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Semantics.Refactoring.Settings,
  Atlas.Common.Semantics.ClassCompletion.Settings;

type
{$SCOPEDENUMS ON}
  TRefactorHostText = (IsNotReadable);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TRefactorHostText] of TAtlasText = (
    (De: '%s ist nicht lesbar'; En: '%s is not readable'));

{ TMcpRefactorHost }

constructor TMcpRefactorHost.Create(const AServices: TMcpRefactorHostServices);
var
  mRules: IRuleCodeActions;
begin
  inherited Create;
  FServices := AServices;
  FDocuments := TDocumentStore.Create;
  FCommands := TLspCommands.Create;
  FCommands.ReadText := ReadText;
  FRefactorings := TShellRefactorings.Create(RefactoringServices);
  FRefactorings.Register(FCommands);
  // Ohne Umfeld der Prüfregeln: Syntaxfehler mit Korrektur (#1022), keine Regeltreffer.
  mRules := TRuleCodeActionsProvider.Create(nil);
  FCodeActions := TLspCodeActions.Create(FDocuments, TLspRuleActionsAdapter.Wrap(mRules));
  ConfigureCodeActions;
end;

destructor TMcpRefactorHost.Destroy;
begin
  FreeAndNil(FCodeActions);
  if FRefactorings <> nil then
  begin
    FRefactorings.StopForeignWork;
  end;
  FreeAndNil(FRefactorings);
  FreeAndNil(FCommands);
  FDocuments := nil;
  inherited;
end;

function TMcpRefactorHost.ReadText(const AFileName: string; out AText: string): Boolean;
var
  mDocument: ITextDocument;
begin
  if FDocuments.TryGet(TDocumentUris.FromPath(AFileName), mDocument) then
  begin
    AText := mDocument.Text;
    Exit(True);
  end;
  Result := FServices.ReadText(AFileName, AText);
end;

/// <summary>Einstellungen der Umbauten; die Zielgröße von „Unit aufteilen“ ist wie im Editor die Grenze der
/// Längenmetrik (sonst bietet refactor das Aufteilen nie an, #3851).</summary>
function TMcpRefactorHost.Refactoring(const AUri: string): TRefactoringSettings;
var
  mSettings: TServerSettings;
begin
  mSettings := Settings(AUri);
  Result := TRefactoringSection.From(mSettings);
  Result.SplitUnitMaxLines := TMetricSettings.Limits(mSettings).Structure[TStructureKind.UnitLength];
end;

function TMcpRefactorHost.Settings(const AUri: string): TServerSettings;
begin
  Result := FServices.SettingsFor(TDocumentUris.ToPath(AUri));
end;

function TMcpRefactorHost.LanguageLevel(const AUri: string): string;
begin
  Result := TLanguageFeatures.LanguageLevel(FServices.DelphiVersionFor(AUri), Settings(AUri).MinDelphiVersion);
end;

function TMcpRefactorHost.RefactoringServices: TShellRefactoringServices;
begin
  Result := Default(TShellRefactoringServices);
  Result.Logger := FServices.Logger;
  Result.Documents := FDocuments;
  Result.Index := FServices.Index;
  Result.EnsureUnit := FServices.EnsureUnit;
  Result.Namespaces := FServices.Namespaces;
  Result.ProjectFiles := FServices.ProjectFiles;
  Result.CompanionFilesFor := TLspCompanionFiles.Provider();
  Result.ReadText := ReadText;
  Result.SettingsFor :=
    function(const AUri: string): TRefactoringSettings
    begin
      Result := Refactoring(AUri);
    end;
  Result.FormatStyleFor := FServices.FormatStyleFor;
  Result.LanguageLevelFor := LanguageLevel;
  Result.DelphiVersionFor := FServices.DelphiVersionFor;
  Result.TypeCommentFor :=
    function(const AUri: string): string
    begin
      Result := TClassCompletionSection.From(Settings(AUri)).TypeComment;
    end;
  // Ohne Compilerlauf keine Compilermeldungen; ohne uses-Umfeld keine uses-Folgeschritte.
  Result.MessagesFor :=
    function(const AFileName: string): TArray<TCompilerMessage>
    begin
      Result := nil;
    end;
  Result.UsesContextFor :=
    function(const AUri: string; out AContext: TUsesContext): Boolean
    begin
      AContext := Default(TUsesContext);
      Result := False;
    end;
  Result.ProjectFor := FServices.ProjectFor;
  Result.NewNamesFor := FServices.NewNamesFor;
end;

function TMcpRefactorHost.SourceActionSettings: TEditingCodeActionSettings;
begin
  Result := Default(TEditingCodeActionSettings);
  Result.ClassEnvironmentFor :=
    function(const AUri: string): TEditingClassEnvironment
    begin
      Result := Default(TEditingClassEnvironment);
      Result.Index := FServices.Index;
      Result.DelphiVersion := LanguageLevel(AUri);
      Result.EnsureUnit := FServices.EnsureUnit;
    end;
end;

procedure TMcpRefactorHost.ConfigureCodeActions;
begin
  FCodeActions.ReadText := ReadText;
  FCodeActions.FormatStyleFor := FServices.FormatStyleFor;
  FCodeActions.RefactoringFor :=
    function(const AUri: string): TRefactoringSettings
    begin
      Result := Refactoring(AUri);
    end;
  // Klasse, Anweisung und Deklarationen aus Editing; ohne uses-Umfeld keine uses-Aktionen.
  FCodeActions.SourceActions := TLspSourceActionsAdapter.Wrap(TEditingComposition.CodeActions(SourceActionSettings));
  // Actions ist virtuell: über eine anonyme Methode (FPC übersetzt die direkte Zuweisung nicht).
  FCodeActions.ExtraActions :=
    function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>
    begin
      Result := FRefactorings.Actions(AUri, ARange);
    end;
end;

function TMcpRefactorHost.Source: TMcpRefactorSource;
begin
  Result := Default(TMcpRefactorSource);
  Result.Actions :=
    function(const AFileName: string; const ARange: TTextRange): TJSONArray
    begin
      Result := FCodeActions.ActionsAt(TDocumentUris.FromPath(AFileName), ARange);
    end;
  Result.Execute :=
    function(const ACommand: string; const AArguments: TJSONArray): TJSONValue
    begin
      Result := FCommands.Execute(ACommand, AArguments);
    end;
end;

function TMcpRefactorHost.Run(AEdit: TMcpEditTools; const ARequest: TMcpRefactorRequest): string;
var
  mRead: TReferenceReadText;
  mText, mUri, mReason: string;
begin
  mRead := AEdit.ReadText;
  if not mRead(ARequest.FileName, mText) then
  begin
    raise EMcpToolError.CreateFmt(cTexts[TRefactorHostText.IsNotReadable].Text, [ARequest.FileName]);
  end;
  // Vor der Suche: Am Konflikt fehlen die Umbauten, sonst hieße die Meldung „Kein Umbau an dieser Stelle“.
  if (ARequest.Kind <> '') and TConflictGuard.Blocks(mText, mReason) then
  begin
    raise EMcpToolError.Create(mReason);
  end;
  mUri := TDocumentUris.FromPath(ARequest.FileName);
  FDocuments.Open(mUri, 'pascal', 1, mText);
  try
    Result := TMcpRefactorTools.Run(AEdit, Source, ARequest);
  finally
    FDocuments.Close(mUri);
  end;
end;

initialization
  TAtlasTextTables.Add('Shell.Mcp.RefactorHost', cTexts);

end.
