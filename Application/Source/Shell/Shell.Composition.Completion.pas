/// <summary>Vervollständigung im Editor und in den Debug-Dialogen samt ihren Rückfragen.</summary>
/// <remarks>
/// Host-Rolle Shell: Vervollständigung im Editor und in den Debug-Dialogen (#538) samt der Rückfragen, die nur
/// sie stellt: Abgleich, Postfix-Vorlagen (#188), with auflösen (#50) und Methode aus Aufruf anlegen (#472). Die
/// Komposition reicht Dokumente, Index, Quelltext und die Einstellungen der Arbeitsbereiche als Dienste herein.
/// </remarks>
unit Shell.Composition.Completion;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Editing.Contract,
  Editing.Contract.CommandServices,
  Editing.Composition.Completion,
  Lsp.Adapters.Completion,
  Lsp.Adapters.SignatureHelp,
  Lsp.Adapters.ExpressionCompletion,
  Lsp.Contract.Completion,
  Lsp.Contract.Editor,
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Semantics.Contract;

type
  TShellCompletionRefactoringFunc = reference to function(const AUri: string): TRefactoringSettings;
  TShellLanguageLevelFunc = reference to function(const AUri: string): string;

  /// <summary>Was die Vervollständigung von der Komposition braucht.</summary>
  TShellCompletionServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    ReadText: TDocumentReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Abschnitt für Interface-Methoden (#466), Typumwandlung von Sender (#480), Abgleich.</summary>
    CompletionSettingsFor: TCompletionSettingsFunc;
    RefactoringSettingsFor: TShellCompletionRefactoringFunc;
    LanguageLevelFor: TShellLanguageLevelFunc;
    /// <summary>Dienste der Refactorings für with auflösen und Methode anlegen.</summary>
    Editing: TEditingCommandServices;
    SlashCommandsFor: TSlashCommandsProvider;
    RuleIdsFor: TSlashRuleIdsFunc;
    /// <summary>Präfix der Namensvorschläge (#452).</summary>
    NamingFor: TCompletionNamingFunc;
    /// <summary>Einstellungen je Datei.</summary>
    SettingsFor: TLspSettingsFunc;
    /// <summary>„Parameter abgleichen“ in ///-Blöcken (#88) hängt an completeBlocks.docComment.</summary>
    DocCommentsFor: TCompletionEnabledFunc;
    /// <summary>Projekt und Symbole je Datei, für Direktiven (#102).</summary>
    DirectivesFor: TLspDirectiveSourceFunc;
    /// <summary>Teilergebnisse (#616) als $/progress.</summary>
    Notify: TCompletionNotifyProc;
    /// <summary>Zeiten je Anfrage im Debug-Protokoll.</summary>
    Log: TCompletionLogProc;
    /// <summary>Typen aus den Packages der IDE (atlas/ideTypes).</summary>
    IdeTypesFor: TCompletionIdeTypesFunc;
    /// <summary>Unit-Dateien der Pfade des Projekts für den uses-Abschnitt (#4019).</summary>
    UnitFilesFor: TCompletionUnitFilesFunc;
    /// <summary>Namensindex der Bibliothek zum Dokument (#4020).</summary>
    LibraryNamesFor: TCompletionLibraryNamesFunc;
    /// <summary>Findet der Compiler eine Unit der Bibliothek (#4338)?</summary>
    UnitUsableFor: TUnitUsableForFunc;
    /// <summary>Formatroutinen je Dokument für Platzhalter in Format-Strings (#2579).</summary>
    FormatRoutinesFor: TFormatRoutinesFunc;
  end;

  /// <summary>Vervollständigung im Editor und in den Debug-Dialogen.</summary>
  TShellCompletion = class
  private
    FServices: TShellCompletionServices;
    FCompletion: TLspCompletion;
    FExpressionCompletion: TLspExpressionCompletion;
    /// <summary>„with auflösen“ aus Editing.</summary>
    FWithEdits: TEditingWithEditsFunc;
    /// <summary>Abgleich der Vervollständigung für die Datei AUri.</summary>
    function MatchingFor(const AUri: string): TCompletionMatching;
    /// <summary>Postfix-Vorlagen für die Datei AUri nach Einstellung und Sprachversion.</summary>
    function PostfixSettingsFor(const AUri: string): TCompletionPostfixSettings;
    /// <summary>Änderungen für „with auflösen“ zu ARequest in AEdits; False ohne.</summary>
    function WithEdits(ARequest: TCompletionRequest; out AEdits: TArray<TTextEdit>): Boolean;
    /// <summary>Setzt die Rückfragen der Vervollständigung.</summary>
    procedure WireCallbacks;
  public
    /// <summary>Vervollständigung mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellCompletionServices);
    destructor Destroy; override;
    /// <summary>Anfragen der Vervollständigung am Dispatcher.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Vervollständigung im Editor; das Erzeugen-Menü (#719) und die Fähigkeiten des Clients greifen zu.
    /// </summary>
    property Completion: TLspCompletion read FCompletion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Contract.Api,
  Rules.Providers.CatalogInfo;

{ TShellCompletion }

constructor TShellCompletion.Create(const AServices: TShellCompletionServices);
begin
  inherited Create;
  FServices := AServices;
  FWithEdits := TEditingCompletionComposition.WithEdits(FServices.Editing);
  FCompletion := TLspCompletion.Create(FServices.Documents, AServices.SourceOf, FServices.Index, FServices.EnsureUnit);
  WireCallbacks;
  // Ausdrücke in den Debug-Dialogen (#538) mit denselben Einträgen wie im Editor.
  FExpressionCompletion := TLspExpressionCompletion.Create(FServices.Documents,
    FCompletion.CompleteFunc());
end;

destructor TShellCompletion.Destroy;
begin
  FreeAndNil(FExpressionCompletion);
  FreeAndNil(FCompletion);
  inherited Destroy;
end;

function TShellCompletion.MatchingFor(const AUri: string): TCompletionMatching;
begin
  Result := FServices.CompletionSettingsFor(AUri).Matching;
end;

function TShellCompletion.PostfixSettingsFor(const AUri: string): TCompletionPostfixSettings;
begin
  // Postfix-Vorlagen (#188): abschaltbar mit completion.postfixTemplates; for var und var Name := nur, wenn die
  // Sprachversion Inline-Variablen kennt und refactoring.inlineVar sie nicht abschaltet.
  Result.Enabled := FServices.CompletionSettingsFor(AUri).PostfixTemplates;
  Result.InlineVar := FServices.RefactoringSettingsFor(AUri).InlineVar and
    TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable, FServices.LanguageLevelFor(AUri));
end;

function TShellCompletion.WithEdits(ARequest: TCompletionRequest; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := FWithEdits(ARequest, AEdits);
end;

/// <summary>Kennungen des eingebauten Regelkatalogs für /ignore (#293).</summary>
function CatalogIds(const ACatalog: IRuleCatalogInfo): TSlashCatalogIdsFunc;
begin
  Result :=
    function: TArray<string>
    begin
      Result := ACatalog.RuleIds;
    end;
end;

procedure TShellCompletion.WireCallbacks;
var
  mCatalog: IRuleCatalogInfo;
  mSlash: TSlashCompletionServices;
begin
  FCompletion.Hooks.MatchingFor := MatchingFor;
  FCompletion.Hooks.SettingsFor := FServices.CompletionSettingsFor;
  mCatalog := TRuleCatalogInfo.Create;
  mSlash.CommandsFor := FServices.SlashCommandsFor;
  mSlash.RuleIdsAt := FServices.RuleIdsFor;
  mSlash.CatalogIds := CatalogIds(mCatalog);
  TEditingCompletionComposition.AddSources(FCompletion.Sources, FServices.Editing, mSlash);
  FCompletion.Hooks.PostfixFor := PostfixSettingsFor;
  // with auflösen über Strg+Leer auf with (#50), abschaltbar mit refactoring.resolveWith.
  FCompletion.Hooks.WithFor := WithEdits;
  FCompletion.Hooks.NamingFor := FServices.NamingFor;
  FCompletion.Hooks.IdeTypesFor := FServices.IdeTypesFor;
  FCompletion.Hooks.UnitFilesFor := FServices.UnitFilesFor;
  FCompletion.Hooks.LibraryNamesFor := FServices.LibraryNamesFor;
  FCompletion.Hooks.UnitUsableFor := FServices.UnitUsableFor;
  FCompletion.Hooks.FormatRoutinesFor := FServices.FormatRoutinesFor;
  FCompletion.Hooks.ServerSettingsFor := FServices.SettingsFor;
  FCompletion.Hooks.DocCommentsFor := FServices.DocCommentsFor;
  FCompletion.UseDirectives(FServices.SettingsFor, FServices.DirectivesFor);
  FCompletion.Hooks.ReadText := FServices.ReadText;
  FCompletion.Hooks.Notify := FServices.Notify;
  FCompletion.Hooks.Log := FServices.Log;
end;

procedure TShellCompletion.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FCompletion.Attach(ADispatcher);
  FExpressionCompletion.Attach(ADispatcher);
end;

end.
