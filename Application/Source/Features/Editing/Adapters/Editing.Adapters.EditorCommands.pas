/// <summary>Befehle des Plugins am Editor: Methodenreihenfolge, qualifizierte Namen, Einrückung, gelernte Vorschläge
/// und Einfügen als Delphi-Typen.</summary>
/// <remarks>Zwei Features, weil der Client die Befehle in der Reihenfolge der Anmeldung sieht: TEditingMemberCommands
/// (Methodenrümpfe in Deklarationsreihenfolge, #660; Mitglied verschieben, #2373) und TEditingTextCommands
/// (qualifizierte Namen, Einrückung beim Tippen, #1827; gelernte Vorschläge, #1890; Einfügen als Delphi-Typen, #2558).
/// Alle lesen nur Dokumente und Index und laufen nebenläufig.</remarks>
unit Editing.Adapters.EditorCommands;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.JSON,
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Editing.Contract.EditorCommands,
  Editing.Internals.EditorOptions,
  Editing.Internals.QualifiedNames.Protocol;

type
  /// <summary>Was die Befehle am Editor vom Host brauchen.</summary>
  TEditingEditorCommandServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume des Projekts, wie die Navigation sie zuletzt bekam.</summary>
    Namespaces: TFunc<TArray<string>>;
    Options: TEditingEditorOptionSources;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
  end;

  /// <summary>Gemeinsames der Befehle am Editor: Dienste und Optionen je Datei.</summary>
  TEditingEditorCommandsBase = class abstract(TInterfacedObject, IServerCommandFeature)
  private
    FServices: TEditingEditorCommandServices;
    FOptions: TEditingEditorOptions;
  public
    /// <summary>Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TEditingEditorCommandServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar); virtual; abstract;
  end;

  /// <summary>Methodenrümpfe ordnen und Mitglieder verschieben.</summary>
  TEditingMemberCommands = class(TEditingEditorCommandsBase)
  private
    /// <summary>Befehl Methodenrümpfe in Deklarationsreihenfolge.</summary>
    function RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Mitglied verschieben.</summary>
    function RunReorderMember(const AArguments: TJSONArray): TJSONValue;
  public
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar); override;
  end;

  /// <summary>Textbefehle: qualifizierte Namen, Einrückung beim Tippen, gelernte Vorschläge, Einfügen als
  /// Delphi-Typen.</summary>
  TEditingTextCommands = class(TEditingEditorCommandsBase)
  public const
    /// <summary>Befehl qualifizierte Namen, für executeCommandProvider.</summary>
    cQualifiedNameCommand = TQualifiedNamesProtocol.cCommand;
  private
    /// <summary>Befehl qualifizierte Namen.</summary>
    function RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Einrückung nach Enter; ungültige Argumente als EArgumentException.</summary>
    function RunSmartIndent(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl nächster gelernter Vorschlag.</summary>
    function RunSuggestNext(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl gelernte Muster auflisten.</summary>
    function RunLearnedPatterns(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Kontext eines Vorschlags.</summary>
    function RunSuggestionContext(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Vorschlag prüfen.</summary>
    function RunCheckSuggestion(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Einfügen als.</summary>
    function RunPasteAs(const AArguments: TJSONArray): TJSONValue;
  public
    /// <inheritdoc/>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar); override;
  end;

implementation

uses
  Atlas.Common.JsonRpc.Contract,
  Editing.Internals.LearnedSuggestions,
  Editing.Internals.LearnedSuggestions.Protocol,
  Editing.Internals.MethodOrder,
  Editing.Internals.MethodOrder.Protocol,
  Editing.Internals.PasteAsTypes.Code,
  Editing.Internals.PasteAsTypes.Protocol,
  Editing.Internals.ReorderMember.Protocol,
  Editing.Internals.SmartIndent,
  Editing.Internals.SmartIndent.Protocol;

/// <summary>AHandler, der ungültige Argumente als Fehler der Anfrage meldet.</summary>
function Checked(const AHandler: TServerCommandHandler): TServerCommandHandler;
var
  mHandler: TServerCommandHandler;
begin
  mHandler := AHandler;
  Result :=
    function(const AArguments: TJSONArray): TJSONValue
    begin
      try
        Result := mHandler(AArguments);
      except
        on E: EArgumentException do
        begin
          Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
        end;
      end;
    end;
end;

/// <summary>Optionen der gelernten Vorschläge aus AOptions.</summary>
function LearnedOptionsOf(AOptions: TEditingEditorOptions): TLearnedOptionsFunc;
begin
  Result :=
    function(const AUri: string; const AEditorOptions: TJSONValue): TLearnedOptions
    begin
      Result := AOptions.LearnedFor(AUri, AEditorOptions);
    end;
end;

{ TEditingEditorCommandsBase }

constructor TEditingEditorCommandsBase.Create(const AServices: TEditingEditorCommandServices);
begin
  inherited Create;
  FServices := AServices;
  FOptions := TEditingEditorOptions.Create(FServices.Options);
end;

destructor TEditingEditorCommandsBase.Destroy;
begin
  FreeAndNil(FOptions);
  inherited;
end;

{ TEditingMemberCommands }

function TEditingMemberCommands.RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TMethodOrderProtocol.Execute(FServices.Documents, FServices.SourceOf,
    function(const AUri: string): TMethodOrderOptions
    begin
      Result := FOptions.MethodOrderFor(AUri);
    end, AArguments);
end;

function TEditingMemberCommands.RunReorderMember(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TReorderMemberProtocol.Execute(FServices.Documents, FServices.SourceOf, AArguments);
end;

procedure TEditingMemberCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  // Methodenrümpfe in Deklarationsreihenfolge für Befehl und Einfügen im Plugin (#660).
  ARegistrar.RegisterConcurrent(TMethodOrderProtocol.cCommand, RunMethodOrder);
  // Mitglied in der Klasse umordnen, aus der Gliederung per Ziehen (#2373); liest nur und liefert die Änderung.
  ARegistrar.RegisterConcurrent(TReorderMemberProtocol.cCommand, RunReorderMember);
end;

{ TEditingTextCommands }

function TEditingTextCommands.RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TQualifiedNamesProtocol.Execute(FServices.Documents, FServices.SourceOf, FServices.Index,
    FServices.EnsureUnit,
    FServices.Namespaces(), AArguments);
end;

function TEditingTextCommands.RunSmartIndent(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TSmartIndentProtocol.Execute(FServices.Documents,
    function(const AUri: string; const AEditorOptions: TJSONValue; out AOptions: TSmartIndentOptions): Boolean
    begin
      Result := FOptions.SmartIndentFor(AUri, AEditorOptions, AOptions);
    end, AArguments);
end;

function TEditingTextCommands.RunSuggestNext(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLearnedSuggestionsProtocol.ExecuteSuggest(FServices.Documents, FServices.SourceOf, FServices.Index,
    LearnedOptionsOf(FOptions), AArguments);
end;

function TEditingTextCommands.RunLearnedPatterns(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLearnedSuggestionsProtocol.ExecuteList(FServices.Index, LearnedOptionsOf(FOptions), AArguments);
end;

function TEditingTextCommands.RunSuggestionContext(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLearnedSuggestionsProtocol.ExecuteContext(FServices.Documents, FServices.Index, AArguments);
end;

function TEditingTextCommands.RunCheckSuggestion(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLearnedSuggestionsProtocol.ExecuteCheck(FServices.Documents, FServices.SourceOf, FServices.Index,
    AArguments);
end;

function TEditingTextCommands.RunPasteAs(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TPasteAsProtocol.Execute(FServices.Documents,
    function(const AUri: string; const AEditorOptions: TJSONValue): TPasteAsOptions
    begin
      Result := FOptions.PasteAsFor(AUri, AEditorOptions);
    end, AArguments);
end;

procedure TEditingTextCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(TQualifiedNamesProtocol.cCommand, RunQualifiedNames);
  ARegistrar.RegisterConcurrent(TSmartIndentProtocol.cCommand, Checked(RunSmartIndent));
  ARegistrar.RegisterConcurrent(TLearnedSuggestionsProtocol.cSuggestCommand, Checked(RunSuggestNext));
  ARegistrar.RegisterConcurrent(TLearnedSuggestionsProtocol.cListCommand, RunLearnedPatterns);
  // Wissen und Prüfung für Vorschläge eines KI-Anbieters im Plugin (#1922).
  ARegistrar.RegisterConcurrent(TLearnedSuggestionsProtocol.cContextCommand, Checked(RunSuggestionContext));
  ARegistrar.RegisterConcurrent(TLearnedSuggestionsProtocol.cCheckCommand, Checked(RunCheckSuggestion));
  // Einfügen als Delphi-Typen (#2558): JSON und Tabellen aus der Zwischenablage.
  ARegistrar.RegisterConcurrent(TPasteAsProtocol.cCommand, Checked(RunPasteAs));
end;

end.
