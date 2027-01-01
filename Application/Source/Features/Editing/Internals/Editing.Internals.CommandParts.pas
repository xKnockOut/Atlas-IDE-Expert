/// <summary>Was die Refactoring-Befehle vom Host brauchen, und die gemeinsame Basis ihrer Teile.</summary>
/// <remarks>Jeder Teil meldet seine Befehle selbst an und liefert seine Code-Aktionen; die Prüfung der Argumente, der
/// Einstellung und des geöffneten Dokuments steht in TDocumentCommands einmal.</remarks>
unit Editing.Internals.CommandParts;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.DocumentCommands,
  Atlas.Common.Semantics.NameResolver,
  Editing.Contract.ChangeType,
  Editing.Internals.Refactorings;

type
  /// <summary>Text zu einer Datei, z. B. Sprachstand oder Delphi-Version.</summary>
  TEditingUriTextFunc = reference to function(const AUri: string): string;
  /// <summary>Präfixe neuer Namen für die Datei AUri.</summary>
  TEditingNamesFunc = reference to function(const AUri: string): TPascalNamePrefixes;
  /// <summary>Code-Aktionen eines anderen Features für den Bereich ARange der Datei AUri.</summary>
  TEditingActionsFunc = reference to function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
  /// <summary>Datenfluss für „Typ ändern“ über die Dateien AFiles mit der Namensauflösung AResolver.</summary>
  TEditingFlowFunc = reference to function(AResolver: TNameResolver; const AFiles: TArray<string>): TChangeTypeFlow;

  /// <summary>Was die Refactoring-Befehle vom Host brauchen; seine Arbeitsbereiche kennt das Feature nicht.</summary>
  TEditingCommandServices = record
    /// <summary>Dokumente, Index und Projekt, die jeder Befehl am Dokument braucht.</summary>
    Base: TDocumentCommandServices;
    ProjectFiles: TDocumentNamesFunc;
    /// <summary>Begleitdateien zu einer Datei für „Unit aufteilen“; nil = keine.</summary>
    CompanionFilesFor: TFunc<string, TArray<string>>;
    SettingsFor: TRefactoringSettingsFunc;
    FormatStyleFor: TFormatStyleFunc;
    LanguageLevelFor: TEditingUriTextFunc;
    DelphiVersionFor: TEditingUriTextFunc;
    /// <summary>uses-Umfeld einer Datei; False ohne Projekt.</summary>
    UsesContextFor: TUsesContextProvider;
    /// <summary>Meldungen des letzten Compilerlaufs zu einer Datei.</summary>
    MessagesFor: TCompilerMessagesFunc;
    NewNamesFor: TEditingNamesFunc;
    /// <summary>Präfixe nach der Konfiguration der Namensregel, auch wenn sie nicht läuft (Code-Vorlagen, #2656);
    /// nil = Vorgaben der Regel.</summary>
    NamingFor: TEditingNamesFunc;
    /// <summary>classCompletion.typeComment der Datei (#1838).</summary>
    TypeCommentFor: TEditingUriTextFunc;
    /// <summary>Code-Aktionen zu Namenstabellen von Aufzählungen, zwischen denen dieses Features; nil = keine.
    /// </summary>
    EnumTableActions: TEditingActionsFunc;
    /// <summary>Code-Aktionen „Unit nicht gefunden“, zwischen denen dieses Features; nil = keine.</summary>
    MissingUnitActions: TEditingActionsFunc;
    /// <summary>Datenfluss für „Typ ändern“ (#2153).</summary>
    ChangeTypeFlow: TEditingFlowFunc;
    /// <summary>Prüfung nach „Typ ändern“; nil = keine.</summary>
    ChangeTypeCheck: TChangeTypeCheck;
  end;

  /// <summary>Basis der Teile: Zugriff auf die Dienste des Hosts.</summary>
  TEditingCommandPart = class(TDocumentCommands)
  private
    FServices: TEditingCommandServices;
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
    /// <summary>Begleitdateien zu AFileName (siehe TEditingCommandServices.CompanionFilesFor); leer ohne.</summary>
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
    /// <summary>Code-Aktionen aus AProvider für den Bereich; leer, wenn AProvider fehlt.</summary>
    class function Foreign(const AProvider: TEditingActionsFunc; const AUri: string;
      const ARange: TTextRange): TArray<TJSONObject>; static;
    /// <summary>uses-Umfeld einer Datei; als Wert für Kontexte (geerbte Methoden als Methodenreferenz bringen Free
    /// Pascal zum Absturz).</summary>
    property UsesProvider: TUsesContextProvider read FServices.UsesContextFor;
    /// <summary>Dienste des Hosts.</summary>
    property Services: TEditingCommandServices read FServices;
  public
    /// <summary>Teil der Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TEditingCommandServices);
    /// <summary>Meldet die Befehle des Teils an.</summary>
    procedure Register(const ACommands: IServerCommandRegistrar); virtual; abstract;
    /// <summary>Code-Aktionen des Teils für den Bereich.</summary>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>; virtual; abstract;
  end;

/// <summary>Umfeld der Refactorings aus Editing.Internals.Refactorings für die Datei AUri mit den Diensten AServices.
/// </summary>
function RefactoringContext(const AServices: TEditingCommandServices; const AUri: string): TRefactoringContext;

implementation

uses
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.LanguageFeatures;

function RefactoringContext(const AServices: TEditingCommandServices; const AUri: string): TRefactoringContext;
var
  mLevel: string;
begin
  mLevel := AServices.LanguageLevelFor(AUri);
  Result := Default(TRefactoringContext);
  Result.Settings := AServices.SettingsFor(AUri);
  Result.Index := AServices.Base.Index;
  Result.EnsureUnit := AServices.Base.EnsureUnit;
  Result.Namespaces := AServices.Base.Namespaces();
  Result.FileName := TDocumentUris.ToPath(AUri);
  Result.ReadText := AServices.Base.ReadText;
  Result.SourceOf := AServices.Base.SourceOf;
  Result.InlineVar := Result.Settings.InlineVar and
    TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable, mLevel);
  Result.IfExpression := TLanguageFeatures.IsAvailable(TLanguageFeature.IfExpression, mLevel);
  Result.Style := AServices.FormatStyleFor(AUri);
  Result.NewNames := AServices.NewNamesFor(AUri);
end;

{ TEditingCommandPart }

constructor TEditingCommandPart.Create(const AServices: TEditingCommandServices);
begin
  inherited Create(AServices.Base);
  FServices := AServices;
end;

class function TEditingCommandPart.Foreign(const AProvider: TEditingActionsFunc; const AUri: string;
  const ARange: TTextRange): TArray<TJSONObject>;
begin
  Result := nil;
  if Assigned(AProvider) then
  begin
    Result := AProvider(AUri, ARange);
  end;
end;

function TEditingCommandPart.Settings(const AUri: string): TRefactoringSettings;
begin
  Result := FServices.SettingsFor(AUri);
end;

function TEditingCommandPart.TypeComments(const AUri: string): Boolean;
begin
  Result := not Assigned(FServices.TypeCommentFor) or not SameText(FServices.TypeCommentFor(AUri), 'off');
end;

function TEditingCommandPart.Naming(const AUri: string): TPascalNamePrefixes;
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

function TEditingCommandPart.ProjectFiles: TArray<string>;
begin
  Result := FServices.ProjectFiles();
end;

function TEditingCommandPart.CompanionFiles(const AFileName: string): TArray<string>;
begin
  Result := nil;
  if Assigned(FServices.CompanionFilesFor) then
  begin
    Result := FServices.CompanionFilesFor(AFileName);
  end;
end;

function TEditingCommandPart.FormatStyle(const AUri: string): TFormatStyle;
begin
  Result := FServices.FormatStyleFor(AUri);
end;

function TEditingCommandPart.LanguageLevel(const AUri: string): string;
begin
  Result := FServices.LanguageLevelFor(AUri);
end;

function TEditingCommandPart.DelphiVersion(const AUri: string): string;
begin
  Result := FServices.DelphiVersionFor(AUri);
end;

function TEditingCommandPart.UsesContext(const AUri: string; out AContext: TUsesContext): Boolean;
begin
  Result := FServices.UsesContextFor(AUri, AContext);
  if not Result then
  begin
    AContext := Default(TUsesContext);
  end;
end;

function TEditingCommandPart.Messages(const AFileName: string): TArray<TCompilerMessage>;
begin
  Result := FServices.MessagesFor(AFileName);
end;

end.
