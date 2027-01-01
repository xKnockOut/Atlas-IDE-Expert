/// <summary>Was die Refactorings des Servers von der Komposition brauchen, und die gemeinsame Basis der Teile, die die
/// Shell selbst anmeldet (Erklären, Profiler).</summary>
unit Shell.Composition.Refactorings.Services;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.Commands,
  Lsp.Adapters.CompilerExplain,
  Lsp.Adapters.CodeActions,
  Editing.Contract.CommandServices,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract.DocumentCommands,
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
  TShellUriTextFunc = TEditingUriTextFunc;
  TShellCompilerMessagesFunc = TLspCompilerMessagesFunc;
  TShellProjectFunc = TDocumentProjectFunc;
  TShellNewNamesFunc = TEditingNamesFunc;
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
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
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

  /// <summary>Basis der Teile, die die Shell selbst anmeldet: Zugriff auf die Dienste.</summary>
  TShellRefactoringPart = class(TDocumentCommands)
  private
    FServices: TShellRefactoringServices;
  protected
    /// <summary>Delphi-Version für die Datei AUri.</summary>
    function DelphiVersion(const AUri: string): string;
    /// <summary>Fallenkatalog je Datei.</summary>
    property TrapCatalogProvider: TLspTrapCatalogFunc read FServices.TrapCatalogFor;
    /// <summary>uses-Umfeld je Datei; False ohne Projekt.</summary>
    property UsesProvider: TUsesContextProvider read FServices.UsesContextFor;
  public
    /// <summary>Teil der Refactorings mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellRefactoringServices);
    /// <summary>Meldet die Befehle des Teils an.</summary>
    procedure Register(ACommands: TLspCommands); virtual; abstract;
  end;

/// <summary>Der Teil von AServices, den jeder Befehl am Dokument braucht.</summary>
function BaseServices(const AServices: TShellRefactoringServices): TDocumentCommandServices;

implementation

uses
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
  Result.SourceOf := AServices.SourceOf;
  Result.ProjectFor := AServices.ProjectFor;
end;

{ TShellRefactoringPart }

constructor TShellRefactoringPart.Create(const AServices: TShellRefactoringServices);
begin
  inherited Create(BaseServices(AServices));
  FServices := AServices;
end;

function TShellRefactoringPart.DelphiVersion(const AUri: string): string;
begin
  Result := FServices.DelphiVersionFor(AUri);
end;

end.
