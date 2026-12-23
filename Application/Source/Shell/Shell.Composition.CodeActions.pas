/// <summary>Code-Aktionen, Dokumentlinks auf Include-Dateien und Farben im Editor.</summary>
/// <remarks>
/// Internals-Rolle Shell: Code-Aktionen (#122, #182, #621), Dokumentlinks auf Include-Dateien und Farben im
/// Editor. uses nach Herkunft gliedern (#2794): Die Gruppe einer Unit folgt aus ihrer Datei im Index und deren
/// Fundort, den die Komposition kennt (UnitFileOf). Die Komposition reicht Dokumente, Index, Prüfkontext, Einstellungen
/// je Datei und die Lage des
/// Arbeitsbereichs als Dienste herein; die Code-Aktionen entstehen hier.</remarks>
unit Shell.Composition.CodeActions;

interface

uses
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Editing.Contract,
  Atlas.Common.Pascal.UsesGroups,
  Editing.Contract.CodeActions,
  Lsp.SyntaxDiagnostics,
  Rules.CheckContext,
  Lsp.CodeActions,
  Lsp.Commands,
  Lsp.Completion.Hooks,
  Lsp.UnitSummary,
  Editing.DocumentLinks.Protocol,
  Lsp.Colors,
  Atlas.Common.Semantics.Contract;

type
  /// <summary>Was die Code-Aktionen vom Arbeitsbereich einer Datei brauchen; Found False ohne Arbeitsbereich.
  /// </summary>
  TShellCodeActionWorkspace = record
    Found: Boolean;
    MemberOrder: TMemberOrderSettings;
    SortUses: Boolean;
    SortUsesByNamespace: Boolean;
    SortUsesByOrigin: Boolean;
    UsesGroupStyle: TUsesGroupStyle;
    /// <summary>format.maxLineLength; 0 = Vorgabe.</summary>
    MaxLineLength: Integer;
    UsesKeep: TArray<string>;
    Namespaces: TArray<string>;
    IncludePaths: TArray<string>;
  end;

  TShellCodeActionWorkspaceFunc = reference to function(const AUri: string): TShellCodeActionWorkspace;
  /// <summary>Fundort der Datei AFileName einer Unit aus Sicht der Datei AUri (#2794).</summary>
  TShellUsesUnitFileFunc = reference to function(const AUri, AFileName: string): TUsesUnitFile;
  TShellCodeActionLevelFunc = reference to function(const AUri: string): string;

  /// <summary>Was die Code-Aktionen von der Komposition brauchen.</summary>
  TShellCodeActionServices = record
    Documents: IDocumentStore;
    /// <summary>Text einer Datei, offene aus dem Editor; für die Sperre bei Merge-Konflikten.</summary>
    ReadText: TDocumentReadText;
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
    UnitFileOf: TShellUsesUnitFileFunc;
    /// <summary>Namensindex der Bibliothek (#4020) für „Unit einbinden“; nil = nur der Index.</summary>
    LibraryNamesFor: TCompletionLibraryNamesFunc;
    /// <summary>Für die Einstellungen der Erzeuger; nil ohne.</summary>
    SlashHost: ISlashHost;
  end;

  /// <summary>Code-Aktionen, Dokumentlinks und Farben.</summary>
  TShellCodeActions = class
  private
    FServices: TShellCodeActionServices;
    FCodeActions: TLspCodeActions;
    FUnitSummary: TLspUnitSummary;
    FDocumentLinks: TDocumentLinksProtocol;
    FColors: TLspColors;
    /// <summary>Umgebung der Klassenaktionen für die Datei AUri.</summary>
    function ClassEnvironmentOf(const AUri: string): TEditingClassEnvironment;
    /// <summary>Einstellungen der Quelltextaktionen.</summary>
    function SourceActionSettings: TEditingCodeActionSettings;
    /// <summary>Reihenfolge der Klassenmitglieder für die Datei AUri.</summary>
    function MemberOrderOf(const AUri: string): TMemberOrderSettings;
    /// <summary>Sortierung und Gliederung der uses-Liste für die Datei AUri.</summary>
    function UsesOrderOf(const AUri: string): TUsesRewrite;
    /// <summary>Gruppe einer Unit nach ihrer Herkunft für die Datei AUri; ohne Index nach dem Namen.</summary>
    function GroupOf(const AUri: string): TUsesGroupFunc;
    /// <summary>Include-Pfade für die Datei AUri.</summary>
    function IncludePathsOf(const AUri: string): TArray<string>;
    /// <summary>Namen der Module und Klassen der Formulardatei zur Unit AUri.</summary>
    procedure FormNamesOf(const AUri: string; out AModules, AClasses: TArray<string>);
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
  System.StrUtils,
  System.JSON,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Documents.Uris,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Pascal.UsesClauses,
  Lsp.Contract,
  Rules.Contract.Api,
  Rules.Providers.DocumentActions,
  Adapters.Lsp.RuleActions,
  Adapters.Lsp.SourceActions,
  Editing.Composition,
  Lsp.FormFiles,
  Atlas.Common.Semantics.UsesUsage,
  Atlas.Common.Semantics.UsesActions,
  Core.Bootstrap,
  Platform.Server;

/// <summary>Code-Aktion für binär gespeicherte Formulare (#122): Umwandeln in Text.</summary>
function FormActionsFunc(): TFormActionsFunc;
begin
  Result :=
    function(const AUri, AText: string; const ARange: TTextRange): TArray<TCodeAction>
    var
      mAction: TCodeAction;
    begin
      Result := nil;
      if TFormModel.IsBinary(AText) then
      begin
        mAction := Default(TCodeAction);
        mAction.Title := 'Formular in Text umwandeln';
        mAction.Kind := cQuickFixKind;
        mAction.IsPreferred := True;
        mAction.Command := TLspFormFiles.cConvertCommand;
        mAction.CommandArguments := [AUri];
        Result := [mAction];
      end;
    end;
end;

/// <summary>Units, die AName im interface auf oberster Ebene deklarieren.</summary>
function DeclaringFunc(const AIndex: ISymbolIndex): TUnitsDeclaringFunc;
begin
  Result :=
    function(const AName: string): TArray<string>
    var
      mLocation: TSymbolLocation;
    begin
      Result := nil;
      for mLocation in AIndex.FindSymbols(AName) do
      begin
        if mLocation.Symbol.InInterface and (mLocation.Symbol.Container = '') and
          (IndexText(mLocation.UnitName, Result) < 0) then
        begin
          Result := Result + [mLocation.UnitName];
        end;
      end;
    end;
end;

/// <summary>Units, die AName laut Namensindex der Bibliothek deklarieren und zum Framework der Datei AUri passen,
/// höchstens cMaxLibraryUnits.</summary>
function LibraryUnitsOf(const AServices: TShellCodeActionServices; const AUri, AName: string): TArray<string>;
const
  cMaxLibraryUnits = 10;
var
  mUnits, mUsed: TArray<string>;
  mDocument: ITextDocument;
  mFramework: TUnitFramework;
  mUnitName: string;
begin
  Result := nil;
  if not Assigned(AServices.LibraryNamesFor) then
  begin
    Exit;
  end;
  mUnits := TLibraryNameIndex.UnitsDeclaring(AServices.LibraryNamesFor(AUri), AName);
  if mUnits = nil then
  begin
    Exit;
  end;
  mUsed := nil;
  if (AServices.Documents <> nil) and AServices.Documents.TryGet(AUri, mDocument) then
  begin
    mUsed := TPascalUses.UsedUnitsOf(mDocument.Text);
  end;
  mFramework := TUnitFrameworks.OfProject(mUsed, AServices.Index);
  for mUnitName in mUnits do
  begin
    if (Length(Result) < cMaxLibraryUnits) and TUnitFrameworks.Fits(mUnitName, mFramework) then
    begin
      Result := Result + [mUnitName];
    end;
  end;
end;

/// <summary>Kennt AIndex ein Mitglied namens AName? Dann steht der Name im Text meist für dieses und nicht für eine
/// Routine aus einer nicht eingebundenen Unit.</summary>
function IsMemberName(const AIndex: ISymbolIndex; const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in AIndex.FindSymbols(AName) do
  begin
    if mLocation.Symbol.Container <> '' then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Wie ADeclaring; Namen, die der Index nicht kennt, sucht sie im Namensindex der Bibliothek.</summary>
function SuggestingFunc(const AServices: TShellCodeActionServices; const AUri: string;
  const ADeclaring: TUnitsDeclaringFunc): TUnitsDeclaringFunc;
var
  mServices: TShellCodeActionServices;
begin
  mServices := AServices;
  Result :=
    function(const AName: string): TArray<string>
    begin
      Result := ADeclaring(AName);
      if (Result = nil) and not IsMemberName(mServices.Index, AName) then
      begin
        Result := LibraryUnitsOf(mServices, AUri, AName);
      end;
    end;
end;

{ TShellCodeActions }

constructor TShellCodeActions.Create(const AServices: TShellCodeActionServices);
var
  mRules: IRuleCodeActions;
  mActions: ILspRuleActions;
begin
  inherited Create;
  FServices := AServices;
  mRules := TRuleCodeActionsProvider.Create(FServices.RuleContextFor);
  mActions := TLspRuleActionsAdapter.Wrap(mRules);
  FCodeActions := TLspCodeActions.Create(FServices.Documents, mActions);
  FUnitSummary := TLspUnitSummary.Create(FServices.Documents, mActions);
  FCodeActions.ReadText := FServices.ReadText;
  FCodeActions.FormActions := FormActionsFunc();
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
  FreeAndNil(FUnitSummary);
  FreeAndNil(FCodeActions);
  FreeAndNil(FDocumentLinks);
  FreeAndNil(FColors);
  inherited Destroy;
end;

function TShellCodeActions.ClassEnvironmentOf(const AUri: string): TEditingClassEnvironment;
begin
  Result := Default(TEditingClassEnvironment);
  Result.Index := FServices.Index;
  Result.DelphiVersion := FServices.LanguageLevelFor(AUri);
  Result.Host := FServices.SlashHost;
  Result.EnsureUnit := FServices.EnsureUnit;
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
var
  mWorkspace: TShellCodeActionWorkspace;
begin
  mWorkspace := FServices.WorkspaceOf(AUri);
  Result := Default(TUsesRewrite);
  Result.Sort := mWorkspace.SortUses;
  Result.ByNamespace := mWorkspace.SortUsesByNamespace;
  if mWorkspace.SortUses and (FServices.Index <> nil) then
  begin
    // Gleichnamige Deklarationen: Sortieren ändert nicht, aus welcher Unit ein Bezeichner kommt (#3445).
    Result.DeclaredOf := TUsesActions.DeclaredNames(TUsesUsage.UnitInfo(FServices.Index, FServices.EnsureUnit, nil),
      mWorkspace.Namespaces);
  end;
  if mWorkspace.SortUses and mWorkspace.SortUsesByOrigin then
  begin
    Result.GroupOf := GroupOf(AUri);
    Result.GroupStyle := mWorkspace.UsesGroupStyle;
    Result.MaxLineLength := mWorkspace.MaxLineLength;
  end;
end;

/// <summary>Unit AUnitName im Index, auch über die Unit-Namespaces (SysUtils als System.SysUtils).</summary>
function FindIndexedUnit(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; const AUnitName: string;
  out AUnit: TUnitIndex): Boolean;
var
  mNamespace: string;
begin
  Result := AIndex.FindUnit(AUnitName, AUnit);
  for mNamespace in ANamespaces do
  begin
    if Result then
    begin
      Exit;
    end;
    Result := AIndex.FindUnit(mNamespace + '.' + AUnitName, AUnit);
  end;
end;

/// <summary>Gruppe nach Fundort der Datei im Index (#2794), ohne Treffer nach Namespace.</summary>
function IndexGroupFunc(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; const AUri: string;
  const AFileOf: TShellUsesUnitFileFunc): TUsesGroupFunc;
begin
  Result :=
    function(const AUnitName: string): TUsesGroup
    var
      mUnit: TUnitIndex;
    begin
      if FindIndexedUnit(AIndex, ANamespaces, AUnitName, mUnit) then
      begin
        Result := TUsesGroups.OfFile(mUnit.UnitName, AFileOf(AUri, mUnit.FileName));
      end
      else
      begin
        Result := TUsesGroups.OfName(AUnitName);
      end;
    end;
end;

function TShellCodeActions.GroupOf(const AUri: string): TUsesGroupFunc;
begin
  if (FServices.Index = nil) or not Assigned(FServices.UnitFileOf) then
  begin
    Result :=
      function(const AUnitName: string): TUsesGroup
      begin
        Result := TUsesGroups.OfName(AUnitName);
      end;
    Exit;
  end;
  Result := IndexGroupFunc(FServices.Index, FServices.WorkspaceOf(AUri).Namespaces, AUri, FServices.UnitFileOf);
end;

function TShellCodeActions.IncludePathsOf(const AUri: string): TArray<string>;
begin
  Result := FServices.WorkspaceOf(AUri).IncludePaths;
end;

procedure TShellCodeActions.FormNamesOf(const AUri: string; out AModules, AClasses: TArray<string>);
var
  mFileName, mText: string;
begin
  AModules := nil;
  AClasses := nil;
  mFileName := TDocumentUris.ToPath(AUri);
  if not SameText(ExtractFileExt(mFileName), '.pas') then
  begin
    Exit;
  end;
  // Verweise der Formulardatei auf andere Module halten deren uses-Eintrag (dfm-reference-unit-missing),
  // ebenso die Klassen ihrer Komponenten (Felder im interface-Teil).
  // Offene Dokumente zuerst: Der Designer schickt den ungespeicherten Stand der Formulardatei (#402).
  if TCoreBootstrap.ReadSourceText(FServices.Documents, ChangeFileExt(mFileName, '.dfm'), mText) or
    TCoreBootstrap.ReadSourceText(FServices.Documents, ChangeFileExt(mFileName, '.fmx'), mText) then
  begin
    TFormModel.UsesNamesOf(mText, AModules, AClasses);
  end;
end;

procedure TShellCodeActions.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FCodeActions.Attach(ADispatcher);
  FDocumentLinks.Attach(ADispatcher);
  FColors.Attach(ADispatcher);
end;

procedure TShellCodeActions.RegisterCommands(ACommands: TLspCommands);
begin
  // Liest nur die abgelegten Treffer; wartet so nicht hinter einem Neuladen, während die Leiste auf die Zahlen wartet.
  ACommands.RegisterConcurrent(TLspUnitSummary.cCommand,
    function(const AArguments: TJSONArray): TJSONValue
    begin
      Result := FUnitSummary.Execute(AArguments);
    end);
end;

function TShellCodeActions.UsesContextOf(const AUri: string; out AContext: TUsesContext): Boolean;
var
  mWorkspace: TShellCodeActionWorkspace;
  mSource: TUsesUsageSource;
  mModules, mClasses: TArray<string>;
begin
  AContext := Default(TUsesContext);
  mWorkspace := FServices.WorkspaceOf(AUri);
  AContext.Keep := mWorkspace.UsesKeep;
  AContext.Namespaces := mWorkspace.Namespaces;
  FormNamesOf(AUri, mModules, mClasses);
  AContext.Info := TUsesUsage.UnitInfo(FServices.Index, FServices.EnsureUnit, mModules, mClasses);
  // Namensauflösung für ungenutzte uses (#1925): dieselbe Analyse wie die Regel unused-uses.
  mSource := Default(TUsesUsageSource);
  mSource.Index := FServices.Index;
  mSource.EnsureUnit := FServices.EnsureUnit;
  mSource.Namespaces := mWorkspace.Namespaces;
  AContext.Resolve := TUsesUsage.ResolveFunc(mSource, TDocumentUris.ToPath(AUri), AContext.Info);
  AContext.ResolveTree := TUsesUsage.ResolveTreeFunc(mSource, TDocumentUris.ToPath(AUri), AContext.Info);
  AContext.Declaring := DeclaringFunc(FServices.Index);
  AContext.Suggesting := SuggestingFunc(FServices, AUri, AContext.Declaring);
  AContext.GroupOf := GroupOf(AUri);
  Result := True;
end;

end.
