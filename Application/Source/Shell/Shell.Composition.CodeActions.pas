/// <summary>Code-Aktionen, Dokumentlinks auf Include-Dateien und Farben im Editor.</summary>
/// <remarks>
/// Host-Rolle Shell: Code-Aktionen (#122, #182, #621), Dokumentlinks auf Include-Dateien und Farben im
/// Editor. Das Umfeld der uses-Liste bildet Core.UsesContext. Die Komposition reicht Dokumente, Index, Prüfkontext, Einstellungen
/// je Datei und die Lage des Arbeitsbereichs als Dienste herein; die Code-Aktionen entstehen hier.</remarks>
unit Shell.Composition.CodeActions;

interface

uses
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Editing.Contract,
  Editing.Contract.CodeActions,
  Rules.Contract.CheckContext,
  Lsp.Adapters.CodeActions,
  Lsp.Adapters.Commands,
  Lsp.Contract.Diagnostics,
  Lsp.Adapters.DocumentLinks,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Lsp.Contract.Completion,
  Core.UsesContext;

type
  /// <summary>Was die Code-Aktionen vom Arbeitsbereich einer Datei brauchen; Found False ohne Arbeitsbereich.
  /// </summary>
  TShellCodeActionWorkspace = record
    Found: Boolean;
    MemberOrder: TMemberOrderSettings;
    /// <summary>Einstellungen und Namespaces für die uses-Liste.</summary>
    UsesList: TCoreUsesWorkspace;
    IncludePaths: TArray<string>;
  end;

  TShellCodeActionWorkspaceFunc = reference to function(const AUri: string): TShellCodeActionWorkspace;
  TShellCodeActionLevelFunc = reference to function(const AUri: string): string;

  /// <summary>Was die Code-Aktionen von der Komposition brauchen.</summary>
  TShellCodeActionServices = record
    Documents: IDocumentStore;
    /// <summary>Text einer Datei, offene aus dem Editor; für die Sperre bei Merge-Konflikten.</summary>
    ReadText: TDocumentReadText;
    /// <summary>Codepages je Ordner für Dateien ohne BOM; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    RuleContextFor: TRuleContextProvider;
    StringLiteralFor: TEditingStringLiteralFunc;
    DocCommentsFor: TEditingDocCommentsFunc;
    FormatStyleFor: TCodeActionStyleProvider;
    RefactoringFor: TCodeActionRefactoringProvider;
    DefinesFor: TDefinesProvider;
    /// <summary>Aktionen der Testunits und Refactorings.</summary>
    ExtraActions: TExtraActionsFunc;
    LanguageLevelFor: TShellCodeActionLevelFunc;
    /// <summary>Lage des Arbeitsbereichs der Datei, unter dessen Sperre gelesen.</summary>
    WorkspaceOf: TShellCodeActionWorkspaceFunc;
    /// <summary>Fundort einer Unit-Datei (#2794); nil = Gruppe nur nach Namespace.</summary>
    UnitFileOf: TCoreUsesUnitFileFunc;
    /// <summary>Namensindex der Bibliothek (#4020) für „Unit einbinden“; nil = nur der Index.</summary>
    LibraryNamesFor: TCompletionLibraryNamesFunc;
    /// <summary>Findet der Compiler eine Unit der Bibliothek (#4338)?</summary>
    UnitUsableFor: TUnitUsableForFunc;
    /// <summary>Für die Einstellungen der Erzeuger; nil ohne.</summary>
    SlashHost: ISlashHost;
  end;

  /// <summary>Code-Aktionen, Dokumentlinks und Farben.</summary>
  TShellCodeActions = class
  private
    FServices: TShellCodeActionServices;
    FUses: TCoreUsesContext;
    FCodeActions: TLspCodeActions;
    FUnitSummary: IServerCommandFeature;
    FDocumentLinks: IJsonRpcFeature;
    FColors: IJsonRpcFeature;
    /// <summary>Dienste für die uses-Liste.</summary>
    function UsesServices: TCoreUsesContextServices;
    /// <summary>Umgebung der Klassenaktionen für die Datei AUri.</summary>
    function ClassEnvironmentOf(const AUri: string): TEditingClassEnvironment;
    /// <summary>Einstellungen der Quelltextaktionen.</summary>
    function SourceActionSettings: TEditingCodeActionSettings;
    /// <summary>Reihenfolge der Klassenmitglieder für die Datei AUri.</summary>
    function MemberOrderOf(const AUri: string): TMemberOrderSettings;
    /// <summary>Sortierung und Gliederung der uses-Liste für die Datei AUri.</summary>
    function UsesOrderOf(const AUri: string): TUsesRewrite;
    /// <summary>Include-Pfade für die Datei AUri.</summary>
    function IncludePathsOf(const AUri: string): TArray<string>;
  public
    /// <summary>Code-Aktionen mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellCodeActionServices);
    destructor Destroy; override;
    /// <summary>Meldet Code-Aktionen, Dokumentlinks und Farben bei ADispatcher an.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Befehl atlas.server.unitSummary (#2571); liest nur, läuft nebenläufig.</summary>
    procedure RegisterCommands(ACommands: TLspCommands);
    /// <summary>Index und Einstellungen für die uses-Aktionen und die Diagnosen zu ungenutzten uses (#621).
    /// </summary>
    function UsesContextOf(const AUri: string; out AContext: TUsesContext): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CodeActions.Contract,
  Core.CodeActions.Forms,
  Lsp.Contract,
  Rules.Contract.Api,
  Rules.Providers.DocumentActions,
  Adapters.Lsp.RuleActions,
  Adapters.Lsp.SourceActions,
  Editing.Composition,
  Lsp.Adapters.UnitSummary,
  Lsp.Adapters.Colors,
  Framework.Server;

{ TShellCodeActions }

constructor TShellCodeActions.Create(const AServices: TShellCodeActionServices);
var
  mRules: IRuleCodeActions;
  mActions: ILspRuleActions;
begin
  inherited Create;
  FServices := AServices;
  FUses := TCoreUsesContext.Create(UsesServices);
  mRules := TRuleCodeActionsProvider.Create(FServices.RuleContextFor);
  mActions := TLspRuleActionsAdapter.Wrap(mRules);
  FCodeActions := TLspCodeActions.Create(FServices.Documents, AServices.SourceOf, mActions);
  FUnitSummary := TLspUnitSummary.Create(FServices.Documents, mActions);
  FCodeActions.ReadText := FServices.ReadText;
  FCodeActions.FormActions :=
    function(const AUri, AText: string; const ARange: TTextRange): TArray<TCodeAction>
    begin
      Result := TCoreFormActions.ActionsFor(AUri, AText, TLspFormCommand.cConvertBinary);
    end;
  // try/finally rückt wie das Formatieren ein (#42, #43).
  FCodeActions.FormatStyleFor := FServices.FormatStyleFor;
  FCodeActions.RefactoringFor := FServices.RefactoringFor;
  // Klasse, Anweisung, uses und Deklarationen: Editing meldet die Aktionen an, Lsp kennt Editing nicht.
  FCodeActions.SourceActions := TLspSourceActionsAdapter.Wrap(TEditingComposition.CodeActions(SourceActionSettings));
  FCodeActions.ExtraActions := FServices.ExtraActions;
  FDocumentLinks := TDocumentLinksProtocol.Create(FServices.Documents, IncludePathsOf);
  FColors := TLspColors.Create(FServices.Documents, PlatformSystemColor);
end;

destructor TShellCodeActions.Destroy;
begin
  FreeAndNil(FCodeActions);
  FreeAndNil(FUses);
  inherited Destroy;
end;

function TShellCodeActions.UsesServices: TCoreUsesContextServices;
var
  mWorkspaceOf: TShellCodeActionWorkspaceFunc;
  mNamesFor: TCompletionLibraryNamesFunc;
begin
  Result := Default(TCoreUsesContextServices);
  Result.Documents := FServices.Documents;
  Result.Encodings := FServices.Encodings;
  Result.Index := FServices.Index;
  Result.EnsureUnit := FServices.EnsureUnit;
  Result.UnitFileOf := FServices.UnitFileOf;
  Result.UnitUsableFor := FServices.UnitUsableFor;
  mWorkspaceOf := FServices.WorkspaceOf;
  Result.WorkspaceOf :=
    function(const AUri: string): TCoreUsesWorkspace
    begin
      Result := mWorkspaceOf(AUri).UsesList;
    end;
  mNamesFor := FServices.LibraryNamesFor;
  if Assigned(mNamesFor) then
  begin
    Result.LibraryNamesFor :=
      function(const AUri: string): TLibraryNames
      begin
        Result := mNamesFor(AUri);
      end;
  end;
end;

function TShellCodeActions.ClassEnvironmentOf(const AUri: string): TEditingClassEnvironment;
begin
  Result := Default(TEditingClassEnvironment);
  Result.Index := FServices.Index;
  Result.DelphiVersion := FServices.LanguageLevelFor(AUri);
  Result.Host := FServices.SlashHost;
  Result.EnsureUnit := FServices.EnsureUnit;
  Result.SourceOf := FServices.SourceOf;
end;

/// <summary>Symbole des Projekts aus ADefinesFor für die uses-Aktionen; nil ohne.</summary>
function EditingDefines(const ADefinesFor: TDefinesProvider): TEditingDefinesFunc;
begin
  Result := nil;
  if Assigned(ADefinesFor) then
  begin
    Result :=
      function(const AUri: string; out ADefines: TArray<string>): Boolean
      begin
        Result := ADefinesFor(AUri, ADefines);
      end;
  end;
end;

function TShellCodeActions.SourceActionSettings: TEditingCodeActionSettings;
begin
  Result := Default(TEditingCodeActionSettings);
  Result.StringLiteralFor := FServices.StringLiteralFor;
  Result.DocCommentsFor := FServices.DocCommentsFor;
  Result.ClassEnvironmentFor := ClassEnvironmentOf;
  Result.MemberOrderFor := MemberOrderOf;
  Result.UsesOrderFor := UsesOrderOf;
  Result.UsesContextFor := UsesContextOf;
  Result.DefinesFor := EditingDefines(FServices.DefinesFor);
end;

function TShellCodeActions.MemberOrderOf(const AUri: string): TMemberOrderSettings;
begin
  Result := FServices.WorkspaceOf(AUri).MemberOrder;
end;

function TShellCodeActions.UsesOrderOf(const AUri: string): TUsesRewrite;
begin
  Result := FUses.OrderOf(AUri);
end;

function TShellCodeActions.IncludePathsOf(const AUri: string): TArray<string>;
begin
  Result := FServices.WorkspaceOf(AUri).IncludePaths;
end;

procedure TShellCodeActions.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FCodeActions.Attach(ADispatcher);
  FDocumentLinks.Attach(ADispatcher);
  FColors.Attach(ADispatcher);
end;

procedure TShellCodeActions.RegisterCommands(ACommands: TLspCommands);
begin
  FUnitSummary.RegisterCommands(ACommands);
end;

function TShellCodeActions.UsesContextOf(const AUri: string; out AContext: TUsesContext): Boolean;
begin
  Result := FUses.ContextOf(AUri, AContext);
end;

end.
