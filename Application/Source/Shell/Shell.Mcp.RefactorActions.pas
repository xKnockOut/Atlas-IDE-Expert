/// <summary>MCP-Modus: Umbauten für das Werkzeug refactor mit den Code-Aktionen und Refactorings des Servers.</summary>
/// <remarks>
/// Host-Rolle Shell: MCP-Modus (--mcp, #48), Umbauten für das Werkzeug refactor (#2150). Legt dieselben Code-Aktionen
/// (TLspCodeActions) und Refactorings des Servers (TShellRefactorings samt ihrer Befehle) wie die Komposition an,
/// aber über die Dienste des MCP-Laufs und den Dokumentspeicher von AServices: Der MCP-Dienst öffnet die Datei für
/// einen Aufruf und schließt sie danach wieder. Regelkorrekturen bleiben bei apply_code_action (ohne
/// Regelkontext).</remarks>
unit Shell.Mcp.RefactorActions;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CodeActions,
  Editing.Contract.CodeActions,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Refactorings,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract,
  System.JSON,
  Adapters.Mcp.RefactorHost;

type
  /// <summary>Einstellungen der Datei (atlas.json ihres Arbeitsbereichs).</summary>
  TMcpRefactorSettingsFunc = reference to function(const AFileName: string): TServerSettings;

  /// <summary>Was refactor vom MCP-Lauf braucht.</summary>
  TMcpRefactorActionsServices = record
    Logger: ILogger;
    /// <summary>Dokumente des Laufs; derselbe Speicher wie beim Adapter.</summary>
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    Namespaces: TShellNamesFunc;
    ProjectFiles: TShellNamesFunc;
    /// <summary>Lesen von der Platte; geöffnete Dokumente des Hosts haben Vorrang.</summary>
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    SettingsFor: TMcpRefactorSettingsFunc;
    FormatStyleFor: TShellFormatStyleFunc;
    DelphiVersionFor: TShellUriTextFunc;
    NewNamesFor: TShellNewNamesFunc;
    ProjectFor: TShellProjectFunc;
  end;

  /// <summary>Code-Aktionen und Refactorings des Servers für refactor; lebt über New so lange wie der Adapter.
  /// </summary>
  TMcpRefactorActions = class(TInterfacedObject)
  private
    FServices: TMcpRefactorActionsServices;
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
    /// <summary>Aktionen an ARange des Dokuments AUri; der Aufrufer gibt das Ergebnis frei.</summary>
    function ActionsAt(const AUri: string; const ARange: TTextRange): TJSONArray;
    /// <summary>Führt ACommand aus; der Aufrufer gibt das Ergebnis frei.</summary>
    function Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
    /// <summary>ActionsAt und Execute als Methodenreferenzen; Owner hält dieses Objekt.</summary>
    function Routines: TMcpRefactorRoutines;
  public
    /// <summary>Quelle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TMcpRefactorActionsServices);
    destructor Destroy; override;
    /// <summary>Aktionen und Befehle für den Adapter; Owner hält das Objekt dahinter.</summary>
    class function New(const AServices: TMcpRefactorActionsServices): TMcpRefactorRoutines; static;
  end;

implementation

uses
  Atlas.Common.Metrics.Contract,
  Atlas.Common.Metrics.Limits,
  Core.CompanionFiles,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Contract.Api,
  Rules.Providers.DocumentActions,
  Adapters.Lsp.RuleActions,
  Adapters.Lsp.SourceActions,
  Editing.Composition,
  Atlas.Common.Semantics.Refactoring.Settings,
  Atlas.Common.Semantics.ClassCompletion.Settings;

{ TMcpRefactorActions }

constructor TMcpRefactorActions.Create(const AServices: TMcpRefactorActionsServices);
var
  mRules: IRuleCodeActions;
begin
  inherited Create;
  FServices := AServices;
  FDocuments := FServices.Documents;
  FCommands := TLspCommands.Create;
  FCommands.ReadText := ReadText;
  FRefactorings := TShellRefactorings.Create(RefactoringServices);
  FRefactorings.Register(FCommands);
  // Ohne Umfeld der Prüfregeln: Syntaxfehler mit Korrektur (#1022), keine Regeltreffer.
  mRules := TRuleCodeActionsProvider.Create(nil);
  FCodeActions := TLspCodeActions.Create(FDocuments, AServices.SourceOf, TLspRuleActionsAdapter.Wrap(mRules));
  ConfigureCodeActions;
end;

destructor TMcpRefactorActions.Destroy;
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

function TMcpRefactorActions.ReadText(const AFileName: string; out AText: string): Boolean;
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
function TMcpRefactorActions.Refactoring(const AUri: string): TRefactoringSettings;
var
  mSettings: TServerSettings;
begin
  mSettings := Settings(AUri);
  Result := TRefactoringSection.From(mSettings);
  Result.SplitUnitMaxLines := TMetricSettings.Limits(mSettings).Structure[TStructureKind.UnitLength];
end;

function TMcpRefactorActions.Settings(const AUri: string): TServerSettings;
begin
  Result := FServices.SettingsFor(TDocumentUris.ToPath(AUri));
end;

function TMcpRefactorActions.LanguageLevel(const AUri: string): string;
begin
  Result := TLanguageFeatures.LanguageLevel(FServices.DelphiVersionFor(AUri), Settings(AUri).MinDelphiVersion);
end;

function TMcpRefactorActions.RefactoringServices: TShellRefactoringServices;
begin
  Result := Default(TShellRefactoringServices);
  Result.Logger := FServices.Logger;
  Result.Documents := FDocuments;
  Result.Index := FServices.Index;
  Result.EnsureUnit := FServices.EnsureUnit;
  Result.Namespaces := FServices.Namespaces;
  Result.ProjectFiles := FServices.ProjectFiles;
  Result.CompanionFilesFor := TCoreCompanionFiles.Provider();
  Result.ReadText := ReadText;
  Result.SourceOf := FServices.SourceOf;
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

function TMcpRefactorActions.SourceActionSettings: TEditingCodeActionSettings;
begin
  Result := Default(TEditingCodeActionSettings);
  Result.ClassEnvironmentFor :=
    function(const AUri: string): TEditingClassEnvironment
    begin
      Result := Default(TEditingClassEnvironment);
      Result.Index := FServices.Index;
      Result.DelphiVersion := LanguageLevel(AUri);
      Result.EnsureUnit := FServices.EnsureUnit;
      Result.SourceOf := FServices.SourceOf;
    end;
end;

procedure TMcpRefactorActions.ConfigureCodeActions;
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

class function TMcpRefactorActions.New(const AServices: TMcpRefactorActionsServices): TMcpRefactorRoutines;
var
  mActions: TMcpRefactorActions;
begin
  mActions := TMcpRefactorActions.Create(AServices);
  Result := mActions.Routines;
end;

function TMcpRefactorActions.Routines: TMcpRefactorRoutines;
begin
  Result := Default(TMcpRefactorRoutines);
  Result.Owner := Self;
  Result.ActionsAt := ActionsAt;
  Result.Execute := Execute;
end;

function TMcpRefactorActions.ActionsAt(const AUri: string; const ARange: TTextRange): TJSONArray;
begin
  Result := FCodeActions.ActionsAt(AUri, ARange);
end;

function TMcpRefactorActions.Execute(const ACommand: string; const AArguments: TJSONArray): TJSONValue;
begin
  Result := FCommands.Execute(ACommand, AArguments);
end;

end.
