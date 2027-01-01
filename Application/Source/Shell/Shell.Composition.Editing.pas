/// <summary>Bearbeiten im Editor: Gliederung, Faltbereiche, Auswahlbereiche, Formatieren und Erzeugen-Menü.</summary>
/// <remarks>
/// Host-Rolle Shell: Bearbeiten im Editor. Gliederung, Faltbereiche, Auswahlbereiche, Formatieren mit
/// Schnellbefehlen nach Enter und das Erzeugen-Menü (#719). Die Komposition reicht Dokumente, Formatstil, Schalter
/// und Sprachstand als Dienste herein; Host der Schnellbefehle, Index und Vervollständigung kommen nach, sobald sie
/// bestehen.</remarks>
unit Shell.Composition.Editing;

interface

uses
  Atlas.Common.Pascal.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Editing.Contract,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Adapters.Commands,
  Lsp.Adapters.Completion,
  Lsp.Adapters.DocumentSymbols,
  Editing.Adapters.Formatting,
  Editing.Adapters.SlashMenu;

type
  /// <summary>Was das Bearbeiten von der Komposition braucht.</summary>
  TShellEditingServices = record
    Documents: IDocumentStore;
    /// <summary>Formatstil mit Editor-Optionen.</summary>
    FormatStyleFor: TFormatStyleProvider;
    /// <summary>Einrückung wie beim Formatieren (#43), ohne Editor-Optionen: .editorconfig und "format".</summary>
    ResolvedFormatStyleFor: TSlashMenuStyleFunc;
    SlashCommandsFor: TSlashCommandsProvider;
    LanguageLevelFor: TFormattingVersionFunc;
    DocCommentsFor: TFormattingEnabledFunc;
    /// <summary>Quelltext für die Standardsichtbarkeit published über die Vorfahren (#537).</summary>
    ReadText: TDocumentReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  /// <summary>Gliederung, Falt- und Auswahlbereiche, Formatieren und Erzeugen-Menü.</summary>
  TShellEditing = class
  private
    FServices: TShellEditingServices;
    FDocumentSymbols: TLspDocumentSymbols;
    FFoldingRanges: IJsonRpcFeature;
    FBlockFolds: IJsonRpcFeature;
    FFormatting: TFormattingProtocol;
    FSlashMenu: TSlashMenuProtocol;
    FSelectionRanges: IJsonRpcFeature;
    /// <summary>Sprachstand für die Datei AUri.</summary>
    function LanguageLevel(const AUri: string): string;
    /// <summary>Host der Schnellbefehle aus dem Formatieren.</summary>
    function GetSlashHost: ISlashHost;
  public
    /// <summary>Bearbeiten mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellEditingServices);
    destructor Destroy; override;
    /// <summary>Anfragen des Bearbeitens am Dispatcher.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Befehle des Erzeugen-Menüs.</summary>
    procedure RegisterCommands(ACommands: TLspCommands);
    /// <summary>Host der Schnellbefehle für Formatieren und Erzeugen-Menü.</summary>
    procedure UseSlashHost(const AHost: ISlashHost);
    /// <summary>Index, sobald er besteht.</summary>
    procedure UseIndex(const AIndex: ISymbolIndex);
    /// <summary>„Interface implementieren“ im Erzeugen-Menü (#719, #466) wie in der Vervollständigung.</summary>
    procedure UseCompletion(ACompletion: TLspCompletion);
    /// <summary>Host der Schnellbefehle.</summary>
    property SlashHost: ISlashHost read GetSlashHost;
  end;

implementation

uses
  Atlas.Common.Completion.Contract,
  System.SysUtils,
  Atlas.Common.Documents.FileEncoding,
  Lsp.Adapters.FoldingRanges,
  Lsp.Adapters.BlockFolds,
  Lsp.Adapters.SelectionRanges;

/// <summary>.editorconfig ist nach seiner Vorgabe UTF-8, deshalb ohne Vorgabe-Kodierungen.</summary>
function ReadEditorConfig(const AFileName: string; out AText: string): Boolean;
begin
  Result := FileExists(AFileName);
  if Result then
  begin
    AText := TFileEncoding.LoadText(AFileName, nil);
  end;
end;

{ TShellEditing }

constructor TShellEditing.Create(const AServices: TShellEditingServices);
begin
  inherited Create;
  FServices := AServices;
  FDocumentSymbols := TLspDocumentSymbols.Create(FServices.Documents, AServices.SourceOf);
  FDocumentSymbols.ReadText := FServices.ReadText;
  FFoldingRanges := TLspFoldingRanges.Create(FServices.Documents, AServices.SourceOf);
  FBlockFolds := TLspBlockFolds.Create(FServices.Documents, AServices.SourceOf);
  FFormatting := TFormattingProtocol.Create(FServices.Documents, AServices.SourceOf, FServices.FormatStyleFor,
    ReadEditorConfig);
  FFormatting.SlashCommandsFor := FServices.SlashCommandsFor;
  FFormatting.DelphiVersionFor := FServices.LanguageLevelFor;
  FFormatting.DocCommentsFor := FServices.DocCommentsFor;
  // Erzeugen-Menü (#719): dieselben Schalter, Versionen und derselbe Host wie die Schnellbefehle nach Enter.
  FSlashMenu := TSlashMenuProtocol.Create(FServices.Documents, AServices.SourceOf);
  FSlashMenu.SlashCommandsFor := FServices.SlashCommandsFor;
  FSlashMenu.DelphiVersionFor := LanguageLevel;
  FSlashMenu.FormatStyleFor := FServices.ResolvedFormatStyleFor;
  FSelectionRanges := TLspSelectionRanges.Create(FServices.Documents, AServices.SourceOf);
end;

destructor TShellEditing.Destroy;
begin
  FreeAndNil(FDocumentSymbols);
  FreeAndNil(FFormatting);
  FreeAndNil(FSlashMenu);
  inherited Destroy;
end;

function TShellEditing.GetSlashHost: ISlashHost;
begin
  Result := FFormatting.SlashHost;
end;

function TShellEditing.LanguageLevel(const AUri: string): string;
begin
  Result := FServices.LanguageLevelFor(AUri);
end;

procedure TShellEditing.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  FDocumentSymbols.Attach(ADispatcher);
  FFoldingRanges.Attach(ADispatcher);
  FBlockFolds.Attach(ADispatcher);
  FFormatting.Attach(ADispatcher);
  FSelectionRanges.Attach(ADispatcher);
end;

procedure TShellEditing.RegisterCommands(ACommands: TLspCommands);
begin
  FSlashMenu.RegisterCommands(ACommands);
end;

procedure TShellEditing.UseSlashHost(const AHost: ISlashHost);
begin
  FFormatting.SlashHost := AHost;
  FSlashMenu.SlashHost := AHost;
end;

procedure TShellEditing.UseIndex(const AIndex: ISymbolIndex);
begin
  FFormatting.Index := AIndex;
  // Standardsichtbarkeit published über die Vorfahren (#537).
  FDocumentSymbols.Index := AIndex;
  FSlashMenu.Index := AIndex;
end;

/// <summary>Fehlende Interface-Methoden für das Erzeugen-Menü aus der Vervollständigung ACompletion; nil ohne.
/// </summary>
function InterfaceItemsOf(ACompletion: TLspCompletion): TSlashInterfaceItemsFunc;
begin
  Result := nil;
  if ACompletion <> nil then
  begin
    Result :=
      function(const AUri, AText: string; const APosition: TTextPosition; out AItems: TArray<TCompletionItem>): Boolean
      begin
        Result := ACompletion.InterfaceItemsAt(AUri, AText, APosition, AItems);
      end;
  end;
end;

procedure TShellEditing.UseCompletion(ACompletion: TLspCompletion);
begin
  FSlashMenu.InterfaceItemsFor := InterfaceItemsOf(ACompletion);
end;

end.
