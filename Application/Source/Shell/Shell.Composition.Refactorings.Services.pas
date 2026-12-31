/// <summary>Was die Refactorings des Servers von der Komposition brauchen, und die gemeinsame Basis ihrer
/// Teile.</summary>
/// <remarks>
/// Internals-Rolle Shell: Was die Refactorings des Servers von der Komposition brauchen, und die gemeinsame Basis
/// ihrer Teile. Jeder Teil meldet seine Befehle selbst an und liefert seine Code-Aktionen; die Prüfung der
/// Argumente, der Einstellung und des geöffneten Dokuments steht hier einmal.</remarks>
unit Shell.Composition.Refactorings.Services;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.NameResolver,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CompilerExplain,
  Lsp.Adapters.CodeActions,
  Editing.Refactorings,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.DocumentCommands,
  Lsp.Contract.Diagnostics,
  Lsp.Contract.Editor,
  Lsp.Providers.MissingUnitActions,
  Rules.Contract.CheckContext;

type
  TShellNamesFunc = TDocumentNamesFunc;
  TShellRefactoringSettingsFunc = TLspRefactoringFunc;
  /// <summary>Formatstil für AUri; derselbe Typ wie bei den Code-Aktionen (Delphi 12 hält zwei gleich gebaute
  /// Methodenreferenztypen auseinander).</summary>
  TShellFormatStyleFunc = TCodeActionStyleProvider;
  /// <summary>Text zu einer Datei, z. B. Sprachversion oder Delphi-Version.</summary>
  TShellUriTextFunc = reference to function(const AUri: string): string;
  TShellCompilerMessagesFunc = TLspCompilerMessagesFunc;
  TShellProjectFunc = TDocumentProjectFunc;
  TShellNewNamesFunc = reference to function(const AUri: string): TPascalNamePrefixes;
  TShellMissingUnitSetupFunc = TLspMissingUnitSetupFunc;

  /// <summary>Was die Refactorings vom Server brauchen; die Arbeitsbereiche bleiben in der Komposition.</summary>
  TShellRefactoringServices = record
    Logger: ILogger;
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    Namespaces: TShellNamesFunc;
    ProjectFiles: TShellNamesFunc;
    /// <summary>Begleitdateien zu einer Datei für „Unit aufteilen“; nil = keine.</summary>
    CompanionFilesFor: TFunc<string, TArray<string>>;
    ReadText: TReferenceReadText;
    SettingsFor: TShellRefactoringSettingsFunc;
    FormatStyleFor: TShellFormatStyleFunc;
    LanguageLevelFor: TShellUriTextFunc;
    DelphiVersionFor: TShellUriTextFunc;
    /// <summary>uses-Umfeld einer Datei; False ohne Projekt.</summary>
    UsesContextFor: TUsesContextProvider;
    /// <summary>Meldungen des letzten Compilerlaufs zu einer Datei.</summary>
    MessagesFor: TShellCompilerMessagesFunc;
    /// <summary>Projekt des Arbeitsbereichs einer Datei.</summary>
    ProjectFor: TShellProjectFunc;
    NewNamesFor: TShellNewNamesFunc;
    /// <summary>Präfixe nach der Konfiguration der Namensregel, auch wenn sie nicht läuft (Code-Vorlagen, #2656);
    /// nil = Vorgaben der Regel.</summary>
    NamingFor: TShellNewNamesFunc;
    MissingUnitSetupFor: TShellMissingUnitSetupFunc;
    /// <summary>classCompletion.typeComment der Datei (#1838).</summary>
    TypeCommentFor: TShellUriTextFunc;
    /// <summary>Umfeld der Prüfregeln einer Datei, z. B. für die Prüfung nach „Typ ändern“ (#2153); nil = keine
    /// Prüfung.</summary>
    RuleContextFor: TRuleContextProvider;
    /// <summary>Fallen des Projekts zu einer Datei (compiler.trapCatalog, #2618); nil = keine.</summary>
    TrapCatalogFor: TLspTrapCatalogFunc;
  end;

  /// <summary>Basis der Teile: Zugriff auf die Dienste und die Prüfungen, die jeder Befehl braucht.</summary>
  TShellRefactoringPart = class(TDocumentCommands)
  private
    FServices: TShellRefactoringServices;
  protected
    /// <summary>Einstellungen der Refactorings für die Datei AUri.</summary>
    function Settings(const AUri: string): TRefactoringSettings;
    /// <summary>Typkommentare mitnehmen (#1838): classCompletion.typeComment nicht off.</summary>
    function TypeComments(const AUri: string): Boolean;
    /// <summary>Präfixe nach der Konfiguration der Namensregel (NamingFor), ohne Dienst die Vorgaben m, F, A, c.
    /// </summary>
    function Naming(const AUri: string): TPascalNamePrefixes;
    /// <summary>Dateien der geladenen Projekte.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Begleitdateien zu AFileName (siehe TShellRefactoringServices.CompanionFilesFor); leer ohne.</summary>
    function CompanionFiles(const AFileName: string): TArray<string>;
    /// <summary>Formatierstil für die Datei AUri.</summary>
    function FormatStyle(const AUri: string): TFormatStyle;
    /// <summary>Sprachstand für die Datei AUri.</summary>
    function LanguageLevel(const AUri: string): string;
    /// <summary>Delphi-Version für die Datei AUri.</summary>
    function DelphiVersion(const AUri: string): string;
    /// <summary>uses-Kontext der Datei AUri; False mit leerem Kontext.</summary>
    function UsesContext(const AUri: string; out AContext: TUsesContext): Boolean;
    /// <summary>Compilermeldungen zu AFileName.</summary>
    function Messages(const AFileName: string): TArray<TCompilerMessage>;
    /// <summary>uses-Umfeld einer Datei; als Wert für Kontexte (geerbte Methoden als Methodenreferenz bringen Free
    /// Pascal zum Absturz).</summary>
    property UsesProvider: TUsesContextProvider read FServices.UsesContextFor;
    /// <summary>Regelkontext je Datei.</summary>
    property RuleContextProvider: TRuleContextProvider read FServices.RuleContextFor;
    /// <summary>Fallenkatalog je Datei.</summary>
    property TrapCatalogProvider: TLspTrapCatalogFunc read FServices.TrapCatalogFor;
  public
    /// <summary>Teil der Refactorings mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellRefactoringServices);
    /// <summary>Meldet die Befehle des Teils an.</summary>
    procedure Register(ACommands: TLspCommands); virtual; abstract;
    /// <summary>Code-Aktionen des Teils für den Bereich.</summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; virtual; abstract;
    /// <summary>Umfeld der Refactorings aus Editing.Refactorings für eine Datei.</summary>
    function ContextFor(const AUri: string): TRefactoringContext;
  end;

/// <summary>Der Teil von AServices, den jeder Befehl am Dokument braucht.</summary>
function BaseServices(const AServices: TShellRefactoringServices): TDocumentCommandServices;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.LanguageFeatures,
  System.Generics.Collections;

function BaseServices(const AServices: TShellRefactoringServices): TDocumentCommandServices;
begin
  Result := Default(TDocumentCommandServices);
  Result.Logger := AServices.Logger;
  Result.Documents := AServices.Documents;
  Result.Index := AServices.Index;
  Result.EnsureUnit := AServices.EnsureUnit;
  Result.Namespaces := AServices.Namespaces;
  Result.ReadText := AServices.ReadText;
  Result.ProjectFor := AServices.ProjectFor;
end;

{ TShellRefactoringPart }

constructor TShellRefactoringPart.Create(const AServices: TShellRefactoringServices);
begin
  inherited Create(BaseServices(AServices));
  FServices := AServices;
end;

function TShellRefactoringPart.Settings(const AUri: string): TRefactoringSettings;
begin
  Result := FServices.SettingsFor(AUri);
end;

function TShellRefactoringPart.TypeComments(const AUri: string): Boolean;
begin
  Result := not Assigned(FServices.TypeCommentFor) or not SameText(FServices.TypeCommentFor(AUri), 'off');
end;

function TShellRefactoringPart.Naming(const AUri: string): TPascalNamePrefixes;
begin
  if Assigned(FServices.NamingFor) then
  begin
    Exit(FServices.NamingFor(AUri));
  end;
  Result.LocalPrefix := 'm';
  Result.FieldPrefix := 'F';
  Result.ParameterPrefix := 'A';
  Result.ConstantPrefix := 'c';
end;

function TShellRefactoringPart.ProjectFiles: TArray<string>;
begin
  Result := FServices.ProjectFiles();
end;

function TShellRefactoringPart.CompanionFiles(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.CompanionFilesFor) then
  begin
    Result := FServices.CompanionFilesFor(AFileName);
  end;
end;

function TShellRefactoringPart.FormatStyle(const AUri: string): TFormatStyle;
begin
  Result := FServices.FormatStyleFor(AUri);
end;

function TShellRefactoringPart.LanguageLevel(const AUri: string): string;
begin
  Result := FServices.LanguageLevelFor(AUri);
end;

function TShellRefactoringPart.DelphiVersion(const AUri: string): string;
begin
  Result := FServices.DelphiVersionFor(AUri);
end;

function TShellRefactoringPart.UsesContext(const AUri: string; out AContext: TUsesContext): Boolean;
begin
  Result := FServices.UsesContextFor(AUri, AContext);
  if not Result then
  begin
    AContext := Default(TUsesContext);
  end;
end;

function TShellRefactoringPart.Messages(const AFileName: string): TArray<TCompilerMessage>;
begin
  Result := FServices.MessagesFor(AFileName);
end;

function TShellRefactoringPart.ContextFor(const AUri: string): TRefactoringContext;
var
  mLevel: string;
begin
  mLevel := LanguageLevel(AUri);
  Result := Default(TRefactoringContext);
  Result.Settings := Settings(AUri);
  Result.Index := FServices.Index;
  Result.EnsureUnit := FServices.EnsureUnit;
  Result.Namespaces := FServices.Namespaces();
  Result.FileName := TDocumentUris.ToPath(AUri);
  Result.ReadText := Reader;
  Result.InlineVar := Result.Settings.InlineVar and
    TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable, mLevel);
  Result.IfExpression := TLanguageFeatures.IsAvailable(TLanguageFeature.IfExpression, mLevel);
  Result.Style := FormatStyle(AUri);
  Result.NewNames := FServices.NewNamesFor(AUri);
end;

end.
