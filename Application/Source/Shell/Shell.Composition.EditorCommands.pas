/// <summary>Befehle des Plugins am Editor aus dem Feature Editing: Methodenreihenfolge, qualifizierte Namen,
/// Einrückung,
/// gelernte Vorschläge und Einfügen als Delphi-Typen.</summary>
/// <remarks>
/// Internals-Rolle Shell: Methodenrümpfe in Deklarationsreihenfolge (#660), Mitglied verschieben (#2373), qualifizierte
/// Namen, die Einrückung beim Tippen (#1827), gelernte Vorschläge (#1890) und Einfügen als Delphi-Typen (#2558). Die
/// Befehle am Cursor (Austrittspunkte, Typ eines Ausdrucks, Literale …) meldet TLspEditorCommands an. Die Komposition
/// reicht Dokumente, Index, Namensräume und Einstellungen als Dienste herein.</remarks>
unit Shell.Composition.EditorCommands;

interface

uses
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Lsp.Adapters.Commands,
  Editing.SmartIndent.Protocol,
  Editing.PasteAsTypes.Protocol,
  Editing.LearnedSuggestions.Protocol,
  Editing.MethodOrder.Protocol;

type
  TShellNamespacesFunc = reference to function: TArray<string>;

  /// <summary>Was die Befehle am Editor von der Komposition brauchen.</summary>
  TShellEditorCommandServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    /// <summary>Namensräume des Projekts, wie die Navigation sie zuletzt bekam.</summary>
    Namespaces: TShellNamespacesFunc;
    /// <summary>Einrückung beim Tippen (#1827) je Datei.</summary>
    SmartIndentFor: TSmartIndentOptionsFunc;
    /// <summary>Einstellungen zum Ordnen der Methodenrümpfe (#1834) je Datei.</summary>
    MethodOrderFor: TMethodOrderOptionsFunc;
    /// <summary>Einrückung und eigene Muster der gelernten Vorschläge (#1890) je Datei.</summary>
    LearnedOptionsFor: TLearnedOptionsFunc;
    /// <summary>Namenspräfixe und Einrückung für Einfügen als Delphi-Typen (#2558) je Datei.</summary>
    PasteAsFor: TPasteAsOptionsFunc;
  end;

  /// <summary>Befehle des Plugins am Editor.</summary>
  TShellEditorCommands = class
  private
    FServices: TShellEditorCommandServices;
    /// <summary>Befehl Methodenrümpfe in Deklarationsreihenfolge.</summary>
    function RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Mitglied verschieben.</summary>
    function RunReorderMember(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl qualifizierte Namen.</summary>
    function RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Befehl Einrückung nach Enter; ungültige Argumente als Fehler der Anfrage.</summary>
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
    /// <summary>Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TShellEditorCommandServices);
    /// <summary>Methodenreihenfolge und Verschieben eines Mitglieds.</summary>
    procedure RegisterMarkCommands(ACommands: TLspCommands);
    /// <summary>Textbefehle: qualifizierte Namen, Einrückung beim Tippen, gelernte Vorschläge, Einfügen als
    /// Delphi-Typen.</summary>
    procedure RegisterTextCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.SysUtils,
  Editing.ReorderMember.Protocol,
  Atlas.Common.Semantics.QualifiedNames,
  Atlas.Common.JsonRpc.Contract,
  System.Generics.Collections;

{ TShellEditorCommands }

constructor TShellEditorCommands.Create(const AServices: TShellEditorCommandServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TShellEditorCommands.RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TMethodOrderProtocol.Execute(FServices.Documents, FServices.MethodOrderFor, AArguments);
end;

function TShellEditorCommands.RunReorderMember(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TReorderMemberProtocol.Execute(FServices.Documents, AArguments);
end;

function TShellEditorCommands.RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TQualifiedNames.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit, FServices.Namespaces(),
    AArguments);
end;

function TShellEditorCommands.RunSmartIndent(const AArguments: TJSONArray): TJSONValue;
begin
  try
    Result := TSmartIndentProtocol.Execute(FServices.Documents, FServices.SmartIndentFor, AArguments);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
end;

function TShellEditorCommands.RunSuggestNext(const AArguments: TJSONArray): TJSONValue;
begin
  try
    Result := TLearnedSuggestionsProtocol.ExecuteSuggest(FServices.Documents, FServices.Index, FServices.LearnedOptionsFor,
      AArguments);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
end;

function TShellEditorCommands.RunLearnedPatterns(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLearnedSuggestionsProtocol.ExecuteList(FServices.Index, FServices.LearnedOptionsFor, AArguments);
end;

function TShellEditorCommands.RunSuggestionContext(const AArguments: TJSONArray): TJSONValue;
begin
  try
    Result := TLearnedSuggestionsProtocol.ExecuteContext(FServices.Documents, FServices.Index, AArguments);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
end;

function TShellEditorCommands.RunCheckSuggestion(const AArguments: TJSONArray): TJSONValue;
begin
  try
    Result := TLearnedSuggestionsProtocol.ExecuteCheck(FServices.Documents, FServices.Index, AArguments);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
end;

function TShellEditorCommands.RunPasteAs(const AArguments: TJSONArray): TJSONValue;
begin
  try
    Result := TPasteAsProtocol.Execute(FServices.Documents, FServices.PasteAsFor, AArguments);
  except
    on E: EArgumentException do
      Exception.RaiseOuterException(EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, E.Message));
  end;
end;

procedure TShellEditorCommands.RegisterMarkCommands(ACommands: TLspCommands);
begin
  // Beide lesen nur Dokumente: nebenläufig.
  // Methodenrümpfe in Deklarationsreihenfolge für Befehl und Einfügen im Plugin (#660).
  ACommands.RegisterConcurrent(TMethodOrderProtocol.cCommand, RunMethodOrder);
  // Mitglied in der Klasse umordnen, aus der Gliederung per Ziehen (#2373); liest nur und liefert die Änderung.
  ACommands.RegisterConcurrent(TReorderMemberProtocol.cCommand, RunReorderMember);
end;

procedure TShellEditorCommands.RegisterTextCommands(ACommands: TLspCommands);
begin
  // Alle lesen nur Dokumente und Index: nebenläufig.
  ACommands.RegisterConcurrent(TQualifiedNames.cCommand, RunQualifiedNames);
  ACommands.RegisterConcurrent(TSmartIndentProtocol.cCommand, RunSmartIndent);
  ACommands.RegisterConcurrent(TLearnedSuggestionsProtocol.cSuggestCommand, RunSuggestNext);
  ACommands.RegisterConcurrent(TLearnedSuggestionsProtocol.cListCommand, RunLearnedPatterns);
  // Wissen und Prüfung für Vorschläge eines KI-Anbieters im Plugin (#1922).
  ACommands.RegisterConcurrent(TLearnedSuggestionsProtocol.cContextCommand, RunSuggestionContext);
  ACommands.RegisterConcurrent(TLearnedSuggestionsProtocol.cCheckCommand, RunCheckSuggestion);
  // Einfügen als Delphi-Typen (#2558): JSON und Tabellen aus der Zwischenablage.
  ACommands.RegisterConcurrent(TPasteAsProtocol.cCommand, RunPasteAs);
end;

end.
