unit Shell.Composition.EditorCommands;

// Internals-Rolle Shell: Befehle des Plugins am Editor. Austrittspunkte (#698), neu zugewiesene Variablen (#712),
// Typ des markierten Ausdrucks (#689), Methodenrümpfe in Deklarationsreihenfolge (#660), Überschreibungen (#768),
// erfüllte Interface-Methoden (#1785), qualifizierte Namen, Aufzählungswerte, resourcestring (#473),
// Zeichenkettenliterale, die Einrückung beim Tippen (#1827), gelernte Vorschläge (#1890) und Einfügen als
// Delphi-Typen (#2558). Die Komposition reicht
// Dokumente, Index, Quelltext, Namensräume und Einstellungen als Dienste herein.

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Lsp.Commands,
  Lsp.DocumentHighlights,
  Lsp.Documentation,
  Lsp.ResourceStringCommands,
  Editing.SmartIndent.Protocol,
  Editing.PasteAsTypes.Protocol,
  Editing.LearnedSuggestions.Protocol,
  Editing.MethodOrder.Protocol;

type
  TShellEditorReadText = reference to function(const AFileName: string; out AText: string): Boolean;
  TShellNamespacesFunc = reference to function: TArray<string>;
  TShellStringLiteralFunc = reference to function(const AUri: string; out AMultiline: Boolean): TStringLiteralSettings;

  /// <summary>Was die Befehle am Editor von der Komposition brauchen.</summary>
  TShellEditorCommandServices = record
    Documents: IDocumentStore;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    ReadText: TShellEditorReadText;
    /// <summary>Namensräume des Projekts, wie die Navigation sie zuletzt bekam.</summary>
    Namespaces: TShellNamespacesFunc;
    HighlightSettingsFor: THighlightSettingsProvider;
    /// <summary>Einstellungen "hints" für die Doku am Rumpf der Ausgänge (#2426).</summary>
    HintsFor: TDocHintsProvider;
    StringLiteralFor: TShellStringLiteralFunc;
    /// <summary>Schreibt einen resourcestring in eine andere Unit (#473); über den Host der Schnellbefehle.</summary>
    ResourceStringWrite: TResourceStringWrite;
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
    function ReadText(const AFileName: string; out AText: string): Boolean;
    function RunExitPoints(const AArguments: TJSONArray): TJSONValue;
    function RunReassigned(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    function RunExpressionType(const AArguments: TJSONArray): TJSONValue;
    function RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
    function RunReorderMember(const AArguments: TJSONArray): TJSONValue;
    function RunOverrideMarks(const AArguments: TJSONArray): TJSONValue;
    function RunInterfaceMethods(const AArguments: TJSONArray): TJSONValue;
    function RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
    function RunEnumValue(const AArguments: TJSONArray): TJSONValue;
    function RunValueEdit(const AArguments: TJSONArray): TJSONValue;
    function RunAddResourceString(const AArguments: TJSONArray): TJSONValue;
    function RunPlainText(const AArguments: TJSONArray): TJSONValue;
    function RunToLiteral(const AArguments: TJSONArray): TJSONValue;
    function RunSmartIndent(const AArguments: TJSONArray): TJSONValue;
    function RunSuggestNext(const AArguments: TJSONArray): TJSONValue;
    function RunLearnedPatterns(const AArguments: TJSONArray): TJSONValue;
    function RunSuggestionContext(const AArguments: TJSONArray): TJSONValue;
    function RunCheckSuggestion(const AArguments: TJSONArray): TJSONValue;
    function RunPasteAs(const AArguments: TJSONArray): TJSONValue;
  public
    constructor Create(const AServices: TShellEditorCommandServices);
    /// <summary>Markierungen im Plugin: Austrittspunkte, neu zugewiesene Variablen, Ausdruckstyp,
    /// Methodenreihenfolge, Überschreibungen.</summary>
    procedure RegisterMarkCommands(ACommands: TLspCommands);
    /// <summary>Textbefehle: qualifizierte Namen, Aufzählungswerte, resourcestring, Zeichenkettenliterale,
    /// Einrückung beim Tippen, gelernte Vorschläge, Einfügen als Delphi-Typen.</summary>
    procedure RegisterTextCommands(ACommands: TLspCommands);
  end;

implementation

uses
  System.SysUtils,
  Lsp.ExitPoints,
  Lsp.Reassigned,
  Lsp.ExpressionType,
  Lsp.OverrideMarks,
  Lsp.InterfaceMethods,
  Editing.ReorderMember.Protocol,
  Atlas.Common.Semantics.QualifiedNames,
  Lsp.EnumValueCommands,
  Lsp.ValueEdit,
  Lsp.StringLiteralCommands,
  System.Generics.Collections;

{ TShellEditorCommands }

constructor TShellEditorCommands.Create(const AServices: TShellEditorCommandServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TShellEditorCommands.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FServices.ReadText(AFileName, AText);
end;

function TShellEditorCommands.RunExitPoints(const AArguments: TJSONArray): TJSONValue;
var
  mReaders: TExitPointsReaders;
begin
  mReaders := TExitPointsReaders.Create(ReadText, FServices.HighlightSettingsFor);
  mReaders.HintsFor := FServices.HintsFor;
  Result := TLspExitPoints.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit, FServices.Namespaces(),
    mReaders, AArguments);
end;

function TShellEditorCommands.RunReassigned(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := TLspReassigned.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit, FServices.Namespaces(),
    AArguments, ACancellation);
end;

function TShellEditorCommands.RunExpressionType(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspExpressionType.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit,
    FServices.Namespaces(), AArguments);
end;

function TShellEditorCommands.RunMethodOrder(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TMethodOrderProtocol.Execute(FServices.Documents, FServices.MethodOrderFor, AArguments);
end;

function TShellEditorCommands.RunReorderMember(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TReorderMemberProtocol.Execute(FServices.Documents, AArguments);
end;

function TShellEditorCommands.RunOverrideMarks(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspOverrideMarks.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit,
    FServices.Namespaces(), AArguments);
end;

function TShellEditorCommands.RunInterfaceMethods(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspInterfaceMethods.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit,
    FServices.Namespaces(), AArguments);
end;

function TShellEditorCommands.RunQualifiedNames(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TQualifiedNames.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit, FServices.Namespaces(),
    AArguments);
end;

function TShellEditorCommands.RunEnumValue(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TEnumValueCommands.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit,
    FServices.Namespaces(), ReadText, AArguments);
end;

function TShellEditorCommands.RunValueEdit(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspValueEdit.Execute(FServices.Documents, FServices.Index, FServices.EnsureUnit,
    FServices.Namespaces(), ReadText, AArguments);
end;

function TShellEditorCommands.RunAddResourceString(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TResourceStringCommands.ExecuteAdd(ReadText, FServices.ResourceStringWrite, AArguments);
end;

function TShellEditorCommands.RunPlainText(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TStringLiteralCommands.ExecutePlainText(FServices.Documents, AArguments);
end;

function TShellEditorCommands.RunToLiteral(const AArguments: TJSONArray): TJSONValue;
var
  mSettings: TStringLiteralSettings;
  mMultiline: Boolean;
begin
  mSettings := TStringLiteralSettings.Default;
  mMultiline := False;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mSettings := FServices.StringLiteralFor(AArguments.Items[0].Value, mMultiline);
  end;
  Result := TStringLiteralCommands.ExecuteToLiteral(FServices.Documents, mSettings, mMultiline, AArguments);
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
  // Alle Markierungen lesen nur Dokumente und Index wie Hover und Hervorhebung: nebenläufig.
  // Austrittspunkte am Cursor für die Hervorhebung im Plugin (#698).
  ACommands.RegisterConcurrent(TLspExitPoints.cCommand, RunExitPoints);
  // Neu zugewiesene Variablen für die Unterstreichung im Plugin (#712); rechnet bis zur ganzen Datei und bricht
  // deshalb beim Zeitlimit des Plugins ab, statt weiterzulaufen.
  ACommands.RegisterConcurrentCancellable(TLspReassigned.cCommand, RunReassigned);
  // Typ des markierten Ausdrucks für das Tastenkürzel im Plugin (#689).
  ACommands.RegisterConcurrent(TLspExpressionType.cCommand, RunExpressionType);
  // Methodenrümpfe in Deklarationsreihenfolge für Befehl und Einfügen im Plugin (#660).
  ACommands.RegisterConcurrent(TMethodOrderProtocol.cCommand, RunMethodOrder);
  // Mitglied in der Klasse umordnen, aus der Gliederung per Ziehen (#2373); liest nur und liefert die Änderung.
  ACommands.RegisterConcurrent(TReorderMemberProtocol.cCommand, RunReorderMember);
  // Überschreibungen für die Atlas-Spalte der Zeilenleiste (#768).
  ACommands.RegisterConcurrent(TLspOverrideMarks.cCommand, RunOverrideMarks);
  ACommands.RegisterConcurrent(TLspInterfaceMethods.cCommand, RunInterfaceMethods);
end;

procedure TShellEditorCommands.RegisterTextCommands(ACommands: TLspCommands);
begin
  // Nebenläufig bis auf den Ressourcenstring, der die Datei schreibt.
  ACommands.RegisterConcurrent(TQualifiedNames.cCommand, RunQualifiedNames);
  ACommands.RegisterConcurrent(TEnumValueCommands.cCommand, RunEnumValue);
  // Werte ändern beim Debuggen (#868): Typ und Art der Eingabe.
  ACommands.RegisterConcurrent(TLspValueEdit.cCommand, RunValueEdit);
  ACommands.Register(TResourceStringCommands.cAddCommand, RunAddResourceString);
  ACommands.RegisterConcurrent(TStringLiteralCommands.cPlainTextCommand, RunPlainText);
  ACommands.RegisterConcurrent(TStringLiteralCommands.cToLiteralCommand, RunToLiteral);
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
