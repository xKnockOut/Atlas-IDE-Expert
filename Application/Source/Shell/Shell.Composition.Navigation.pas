/// <summary>Navigation im Quelltext: Definition, Hover, Symbolsuche, Hervorhebungen und weitere.</summary>
/// <remarks>
/// Host-Rolle Shell: Navigation im Quelltext. Definition, Hover, Symbolsuche mit Lesezeichen (#306),
/// Hervorhebungen, verknüpftes Bearbeiten (#658), Werte beim Debuggen (#508), Compilerschalter, nicht debugbare
/// Stellen, Referenzen und Umbenennen. Die Komposition reicht Dokumente, Index, Quelltext, Projektdateien und die
/// Einstellungen der Arbeitsbereiche als Dienste herein.</remarks>
unit Shell.Composition.Navigation;

interface

uses
  Atlas.Common.Pascal.Contract,
  Lsp.Adapters.Rename,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Editing.Contract.Bookmarks,
  Lsp.Adapters.Hover,
  Lsp.Adapters.WorkspaceSymbols,
  Lsp.Contract.Editor,
  Atlas.Common.Semantics.References,
  Atlas.Common.Semantics.Contract,
  Atlas.Common.JsonRpc.Contract;

type
  TShellNavigationReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Was die Navigation von der Komposition brauchen.</summary>
  TShellNavigationServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    /// <summary>Index für Hover und Parameterhilfe: der gemeinsame samt Ersatz-Units der IDE; nil = Index.
    /// </summary>
    EditorIndex: ISymbolIndex;
    ReadText: TShellNavigationReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    ProjectFiles: TReferenceFilesProvider;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensindex der Bibliothek (#4020) für die Symbolsuche; nil = nur der Index.</summary>
    LibraryNames: TLibraryNamesFunc;
    DelphiVersionFor: THoverVersionProvider;
    /// <summary>Einstellungen je Datei.</summary>
    SettingsFor: TLspSettingsFunc;
    RationaleOptionsFor: THoverRationaleProvider;
    /// <summary>Projekt und Symbole je Datei, für Direktiven und Compilerschalter.</summary>
    DirectivesFor: TLspDirectiveSourceFunc;
    ReferenceSettingsFor: TReferenceSettingsProvider;
    /// <summary>Typkommentare beim Umbenennen anpassen (#1838).</summary>
    RenameTypeCommentsFor: TRenameTypeCommentsFunc;
  end;

  /// <summary>Navigation mit ihren Anfragen.</summary>
  TShellNavigation = class
  private
    FServices: TShellNavigationServices;
    FDefinition: INamespaceFeature;
    FHover: TLspHover;
    FWorkspaceSymbols: IJsonRpcFeature;
    /// <summary>Lesezeichen "// @bookmark Name" für die Symbolsuche (#306).</summary>
    FBookmarks: IEditingBookmarks;
    FDocumentHighlights: INamespaceFeature;
    FLinkedEditing: INamespaceFeature;
    FInlineValues: INamespaceFeature;
    FCompilerSwitches: IJsonRpcFeature;
    FDebugUnavailable: IJsonRpcFeature;
    FWithQualify: INamespaceFeature;
    FReferences: INamespaceFeature;
    FRename: INamespaceFeature;
    /// <summary>Quelltext über den Dienst; als eigene Methode an alle Leser mit ihren eigenen Typen.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
    /// <summary>Dateien der geladenen Projekte.</summary>
    function ProjectFiles: TArray<string>;
    /// <summary>Namespaces des Projekts.</summary>
    function GetNamespaces: TArray<string>;
    /// <summary>Legt die Ansichten zu Symbolen an (Definition, Hover, Symbolsuche und weitere).</summary>
    procedure CreateSymbolViews;
    /// <summary>Legt die Ansichten im Editor an (Hervorhebungen, verknüpftes Bearbeiten und weitere).</summary>
    procedure CreateEditorViews;
  public
    /// <summary>Navigation mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellNavigationServices);
    destructor Destroy; override;
    /// <summary>Anfragen der Navigation am Dispatcher.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Die Lesezeichen als benannte Stellen für die Symbolsuche (#306).</summary>
    function CollectPlaces: TArray<TWorkspacePlace>;
    /// <summary>Namensräume des Projekts an alle Navigationen, die Namen auflösen.</summary>
    procedure SetNamespaces(const ANamespaces: TArray<string>);
    /// <summary>Zuletzt gesetzte Namensräume.</summary>
    property Namespaces: TArray<string> read GetNamespaces;
    /// <summary>Hover, damit die Komposition Markdown nach den Fähigkeiten des Clients schaltet.</summary>
    property Hover: TLspHover read FHover;
  end;

implementation

uses
  Editing.Adapters.WithQualify,
  Editing.Composition,
  System.SysUtils,
  System.IOUtils,
  Lsp.Adapters.InlineValues,
  Lsp.Adapters.LinkedEditing,
  Lsp.Adapters.References,
  Lsp.Adapters.DebugUnavailable,
  Lsp.Adapters.Definition,
  Lsp.Adapters.DocumentHighlights,
  Lsp.Adapters.CompilerSwitches;

{ TShellNavigation }

constructor TShellNavigation.Create(const AServices: TShellNavigationServices);
begin
  inherited Create;
  FServices := AServices;
  CreateSymbolViews;
  CreateEditorViews;
end;

destructor TShellNavigation.Destroy;
begin
  FreeAndNil(FHover);
  inherited Destroy;
end;

function TShellNavigation.GetNamespaces: TArray<string>;
begin
  Result := FDefinition.Namespaces;
end;

function TShellNavigation.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

function TShellNavigation.ProjectFiles: TArray<string>;
begin
  Result := FServices.ProjectFiles();
end;

procedure TShellNavigation.CreateSymbolViews;
var
  mDefinition: TLspDefinition;
  mSymbols: TLspWorkspaceSymbols;
  mReferences: TLspReferences;
  mRename: TLspRename;
begin
  mDefinition := TLspDefinition.Create(FServices.Documents, FServices.SourceOf, FServices.Index, FServices.EnsureUnit);
  mDefinition.ReadText := ReadText;
  FDefinition := mDefinition;
  FHover := TLspHover.Create(FServices.Documents, FServices.SourceOf, FServices.EditorIndex, ReadText,
    FServices.EnsureUnit);
  FHover.VersionProvider := FServices.DelphiVersionFor;
  FHover.SettingsFor := FServices.SettingsFor;
  FHover.RationaleFor := FServices.RationaleOptionsFor;
  FHover.UseDirectives(FServices.SettingsFor, FServices.DirectivesFor);
  mSymbols := TLspWorkspaceSymbols.Create(FServices.Index);
  FBookmarks := TEditingComposition.Bookmarks(FServices.Documents, ReadText);
  mSymbols.PlacesFor := CollectPlaces;
  mSymbols.LibraryNames := FServices.LibraryNames;
  FWorkspaceSymbols := mSymbols;
  mReferences := TLspReferences.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText, ProjectFiles,
    FServices.EnsureUnit);
  mReferences.SettingsFor := FServices.ReferenceSettingsFor;
  FReferences := mReferences;
  mRename := TLspRename.Create(FServices.Documents, FServices.SourceOf, FServices.Index, ReadText, ProjectFiles,
    FServices.EnsureUnit);
  mRename.SettingsFor := FServices.ReferenceSettingsFor;
  mRename.TypeCommentsFor := FServices.RenameTypeCommentsFor;
  FRename := mRename;
end;

procedure TShellNavigation.CreateEditorViews;
var
  mHighlights: TLspDocumentHighlights;
begin
  mHighlights := TLspDocumentHighlights.Create(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit);
  mHighlights.SettingsFor := FServices.SettingsFor;
  FDocumentHighlights := mHighlights;
  // Lokale Bezeichner brauchen den Index (#658).
  FLinkedEditing := TLspLinkedEditing.Create(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit);
  // Werte beim Debuggen am Zeilenende (#508).
  FInlineValues := TLspInlineValues.Create(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit);
  FCompilerSwitches := TLspCompilerSwitches.Create(FServices.Documents, FServices.DirectivesFor);
  FDebugUnavailable := TLspDebugUnavailable.Create(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit,
    FServices.DirectivesFor);
  // with-Variable für Strg+F7 im Fenster „Auswerten“.
  FWithQualify := TWithQualifyProtocol.Create(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit);
end;

procedure TShellNavigation.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FDefinition.Attach(ADispatcher);
  FHover.Attach(ADispatcher);
  FWorkspaceSymbols.Attach(ADispatcher);
  FDocumentHighlights.Attach(ADispatcher);
  FLinkedEditing.Attach(ADispatcher);
  FInlineValues.Attach(ADispatcher);
  FCompilerSwitches.Attach(ADispatcher);
  FDebugUnavailable.Attach(ADispatcher);
  FWithQualify.Attach(ADispatcher);
  FReferences.Attach(ADispatcher);
  FRename.Attach(ADispatcher);
end;

function TShellNavigation.CollectPlaces: TArray<TWorkspacePlace>;
var
  mHits: TArray<TBookmarkHit>;
  mIndex: Integer;
begin
  mHits := FBookmarks.Collect(ProjectFiles());
  Result := nil;
  SetLength(Result, Length(mHits));
  for mIndex := 0 to High(mHits) do
  begin
    Result[mIndex].Name := mHits[mIndex].Bookmark.Name;
    Result[mIndex].FileName := mHits[mIndex].FileName;
    Result[mIndex].Range := mHits[mIndex].Bookmark.Range;
  end;
end;

procedure TShellNavigation.SetNamespaces(const ANamespaces: TArray<string>);
begin
  FDefinition.Namespaces := ANamespaces;
  FHover.Namespaces := ANamespaces;
  FDocumentHighlights.Namespaces := ANamespaces;
  FLinkedEditing.Namespaces := ANamespaces;
  FInlineValues.Namespaces := ANamespaces;
  FReferences.Namespaces := ANamespaces;
  FRename.Namespaces := ANamespaces;
  FWithQualify.Namespaces := ANamespaces;
end;

end.
