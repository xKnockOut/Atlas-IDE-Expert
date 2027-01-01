/// <summary>Was die Refactoring-Befehle und die Vervollständigung von Editing vom Host brauchen.</summary>
/// <remarks>Die Shell füllt TEditingCommandServices und reicht es hinein (Editing.Adapters.RefactoringCommands,
/// Editing.Composition.Completion); Code-Aktionen, Datenfluss und Prüfregeln anderer Features kommen als
/// Methodenreferenzen.</remarks>
unit Editing.Contract.CommandServices;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Editing.Contract.ChangeType;

type
  /// <summary>Text zu einer Datei, z. B. Sprachstand oder Delphi-Version.</summary>
  TEditingUriTextFunc = reference to function(const AUri: string): string;
  /// <summary>Präfixe neuer Namen für die Datei AUri.</summary>
  TEditingNamesFunc = reference to function(const AUri: string): TPascalNamePrefixes;
  /// <summary>Code-Aktionen eines anderen Features für den Bereich ARange der Datei AUri.</summary>
  TEditingActionsFunc = reference to function(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
  /// <summary>Datenfluss für „Typ ändern“ über die Dateien AFiles; der Host löst die Namen selbst auf.</summary>
  TEditingFlowFunc = reference to function(const AFiles: TArray<string>): TChangeTypeFlow;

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

implementation

end.
