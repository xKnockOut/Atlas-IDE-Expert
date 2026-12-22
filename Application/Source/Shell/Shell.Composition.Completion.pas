/// <summary>Vervollständigung im Editor und in den Debug-Dialogen samt ihren Rückfragen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Vervollständigung im Editor und in den Debug-Dialogen (#538) samt der Rückfragen, die nur
/// sie stellt: Abgleich, Postfix-Vorlagen (#188), with auflösen (#50) und Methode aus Aufruf anlegen (#472). Die
/// Komposition reicht Dokumente, Index, Quelltext und die Einstellungen der Arbeitsbereiche als Dienste herein.
/// </remarks>
unit Shell.Composition.Completion;

interface

uses
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Editing.Contract,
  Lsp.Documentation,
  Lsp.ConditionalSymbols,
  Editing.Refactorings,
  Lsp.Completion,
  Lsp.Completion.Hooks,
  Lsp.SignatureHelp,
  Lsp.ExpressionCompletion,
  Atlas.Common.Completion.Request;

type
  TShellCompletionRefactoringFunc = reference to function(const AUri: string): TRefactoringSettings;
  TShellLanguageLevelFunc = reference to function(const AUri: string): string;
  TShellRefactoringContextFunc = reference to function(const AUri: string): TRefactoringContext;

  /// <summary>Typen aus der IDE (atlas/ideTypes); derselbe Typ wie in den Hooks, nur ohne deren Unit.</summary>
  TShellCompletionIdeTypesFunc = TCompletionIdeTypesFunc;

  /// <summary>Was die Vervollständigung von der Komposition braucht.</summary>
  TShellCompletionServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    ReadText: TDocumentReadText;
    /// <summary>Abschnitt für Interface-Methoden (#466), Typumwandlung von Sender (#480), Abgleich.</summary>
    CompletionSettingsFor: TCompletionSettingsFunc;
    RefactoringSettingsFor: TShellCompletionRefactoringFunc;
    LanguageLevelFor: TShellLanguageLevelFunc;
    /// <summary>Kontext der Refactorings für with auflösen und Methode anlegen.</summary>
    RefactoringContextFor: TShellRefactoringContextFunc;
    SlashCommandsFor: TSlashCommandsProvider;
    RuleIdsFor: TSlashRuleIdsFunc;
    /// <summary>Präfix der Namensvorschläge (#452).</summary>
    NamingFor: TCompletionNamingFunc;
    /// <summary>Für completionItem/resolve (Detailpanel von Atlas, #405); Anzeige von XMLDoc (#654).</summary>
    HintsFor: TDocHintsProvider;
    /// <summary>„Parameter abgleichen“ in ///-Blöcken (#88) hängt an completeBlocks.docComment.</summary>
    DocCommentsFor: TCompletionEnabledFunc;
    /// <summary>Bedingte Symbole in {$IFDEF } und Co. (#102).</summary>
    SymbolsFor: TConditionalContextFunc;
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
    /// <summary>Formatroutinen je Dokument für Platzhalter in Format-Strings (#2579).</summary>
    FormatRoutinesFor: TFormatRoutinesFunc;
  end;

  /// <summary>Vervollständigung im Editor und in den Debug-Dialogen.</summary>
  TShellCompletion = class
  private
    FServices: TShellCompletionServices;
    FCompletion: TLspCompletion;
    FExpressionCompletion: TLspExpressionCompletion;
    /// <summary>Abgleich der Vervollständigung für die Datei AUri.</summary>
    function MatchingFor(const AUri: string): TCompletionMatching;
    /// <summary>Optionen der Postfix-Vorlagen für die Datei AUri nach Einstellung und Sprachversion.</summary>
    function PostfixOptionsFor(const AUri: string): TPostfixOptions;
    /// <summary>Änderungen für „with auflösen“ zu ARequest in AEdits; False ohne.</summary>
    function WithEdits(ARequest: TCompletionRequest; out AEdits: TArray<TTextEdit>): Boolean;
    /// <summary>Änderungen für „Methode anlegen“ zu ARequest mit Titel und Detail; False ohne.</summary>
    function CreateMethod(ARequest: TCompletionRequest; out ATitle, ADetail: string;
      out AEdits: TArray<TTextEdit>): Boolean;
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
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Completion.Contract,
  Editing.Completion.CreateMethod,
  Editing.Completion.ContextSnippets,
  Editing.Completion.Declare,
  Editing.Completion.Properties,
  Editing.Completion.Slash,
  Atlas.Common.Pascal.LanguageFeatures,
  Rules.Contract.Api,
  Rules.Providers.CatalogInfo;

{ TShellCompletion }

constructor TShellCompletion.Create(const AServices: TShellCompletionServices);
begin
  inherited Create;
  FServices := AServices;
  FCompletion := TLspCompletion.Create(FServices.Documents, FServices.Index, FServices.EnsureUnit);
  WireCallbacks;
  // Ausdrücke in den Debug-Dialogen (#538) mit denselben Einträgen wie im Editor.
  FExpressionCompletion := TLspExpressionCompletion.Create(FServices.Documents, FCompletion);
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

function TShellCompletion.PostfixOptionsFor(const AUri: string): TPostfixOptions;
begin
  // Postfix-Vorlagen (#188): abschaltbar mit completion.postfixTemplates; for var und var Name := nur, wenn die
  // Sprachversion Inline-Variablen kennt und refactoring.inlineVar sie nicht abschaltet.
  Result := TPostfixOptions.Default;
  Result.Enabled := FServices.CompletionSettingsFor(AUri).PostfixTemplates;
  Result.InlineVar := FServices.RefactoringSettingsFor(AUri).InlineVar and
    TLanguageFeatures.IsAvailable(TLanguageFeature.InlineVariable, FServices.LanguageLevelFor(AUri));
end;

function TShellCompletion.WithEdits(ARequest: TCompletionRequest; out AEdits: TArray<TTextEdit>): Boolean;
var
  mContext: TRefactoringContext;
  mAction: TCodeAction;
begin
  AEdits := nil;
  mContext := FServices.RefactoringContextFor(ARequest.Uri);
  mContext.CaretMarker := True;
  Result := mContext.Settings.ResolveWith and TEditingRefactorings.WithAction(ARequest.Resolver, ARequest.Tree,
    ARequest.Text, ARequest.Position, mContext, mAction);
  if Result then
  begin
    AEdits := mAction.Edits;
  end;
end;

function TShellCompletion.CreateMethod(ARequest: TCompletionRequest; out ATitle, ADetail: string;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mContext: TRefactoringContext;
  mCreated: TCreatedMethod;
begin
  ATitle := '';
  ADetail := '';
  AEdits := nil;
  mContext := FServices.RefactoringContextFor(ARequest.Uri);
  // Nur Änderungen in dieser Datei; die Klasse in einer anderen Unit bekommt die Code-Aktion.
  Result := mContext.Settings.CreateMethod and TEditingRefactorings.CreateMethod(ARequest.Resolver, ARequest.Tree,
    ARequest.Text, ARequest.Position, mContext, mCreated) and (mCreated.FileEdits = nil);
  if Result then
  begin
    ATitle := mCreated.Title;
    ADetail := mCreated.Detail;
    AEdits := mCreated.Edits;
  end;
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
begin
  FCompletion.Hooks.MatchingFor := MatchingFor;
  FCompletion.Hooks.SettingsFor := FServices.CompletionSettingsFor;
  // Schnellbefehle nach "/" (#293) samt Argumenten; /ignore mit den Regeln der Zeile darunter (#297).
  mCatalog := TRuleCatalogInfo.Create;
  FCompletion.Sources.Add(TCompletionSlot.Slash, TEditingSlashCompletion.Source(FServices.SlashCommandsFor,
    FServices.RuleIdsFor, CatalogIds(mCatalog)));
  FCompletion.Hooks.PostfixFor := PostfixOptionsFor;
  // with auflösen über Strg+Leer auf with (#50), abschaltbar mit refactoring.resolveWith.
  FCompletion.Hooks.WithFor := WithEdits;
  // Methode aus Aufruf anlegen nach "(" bzw. mit Strg+Leer (#472), abschaltbar mit refactoring.createMethod.
  FCompletion.Sources.Add(TCompletionSlot.CreateMethod, TEditingCreateMethodCompletion.Source(CreateMethod));
  // Zugriffe in "property … read/write" samt Anlegen (#31, #467) allein in der property-Zeile.
  FCompletion.Sources.Add(TCompletionSlot.PropertyAccess, TEditingPropertyCompletion.Source());
  // Code-Vorlagen am Zeilenanfang (#51) am Ende der Liste.
  FCompletion.Sources.Add(TCompletionSlot.ContextSnippets, TEditingContextSnippetCompletion.Source());
  // Unbekannte Namen deklarieren (#471) ganz am Ende.
  FCompletion.Sources.Add(TCompletionSlot.Declare, TEditingDeclareCompletion.Source());
  FCompletion.Hooks.NamingFor := FServices.NamingFor;
  FCompletion.Hooks.IdeTypesFor := FServices.IdeTypesFor;
  FCompletion.Hooks.UnitFilesFor := FServices.UnitFilesFor;
  FCompletion.Hooks.LibraryNamesFor := FServices.LibraryNamesFor;
  FCompletion.Hooks.FormatRoutinesFor := FServices.FormatRoutinesFor;
  FCompletion.Hooks.HintsFor := FServices.HintsFor;
  FCompletion.Hooks.DocCommentsFor := FServices.DocCommentsFor;
  FCompletion.Hooks.SymbolsFor := FServices.SymbolsFor;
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
