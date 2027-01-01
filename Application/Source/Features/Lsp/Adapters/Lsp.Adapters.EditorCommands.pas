/// <summary>Befehle des Plugins am Cursor: Austrittspunkte, neu zugewiesene Variablen, Typ eines Ausdrucks, Marken,
/// Aufzählungswerte, resourcestring und Zeichenkettenliterale.</summary>
/// <remarks>Austrittspunkte (#698), neu zugewiesene Variablen (#712), Typ des markierten Ausdrucks (#689),
/// Überschreibungen
/// (#768), erfüllte Interface-Methoden (#1785), Aufzählungswerte, Werte ändern beim Debuggen (#868), resourcestring
/// (#473), Klartext und Literal (#312). Die Befehle selbst stehen in Lsp.Internals.</remarks>
unit Lsp.Adapters.EditorCommands;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Contract.Commands,
  Atlas.Common.Semantics.Contract.DocumentCommands,
  Atlas.Common.Semantics.DocumentCommands,
  Lsp.Contract.Editor,
  Lsp.Internals.EnumValueCommands,
  Lsp.Internals.StringLiteralCommands;

type
  /// <summary>Was die Befehle am Cursor vom Server brauchen.</summary>
  TLspEditorCommandServices = record
    /// <summary>Dokumente, Index, Quelltext und Namensräume.</summary>
    Base: TDocumentCommandServices;
    /// <summary>Einstellungen je Datei.</summary>
    SettingsFor: TLspSettingsFunc;
    /// <summary>Sprachversion je Datei, für mehrzeilige Zeichenketten.</summary>
    LanguageLevelFor: TLspLanguageLevelFunc;
    /// <summary>Schreibt einen resourcestring in eine andere Unit (#473).</summary>
    ResourceStringWrite: TLspResourceStringWrite;
  end;

  /// <summary>Befehle des Plugins am Cursor; alle lesen nur, bis auf den resourcestring.</summary>
  TLspEditorCommands = class(TInterfacedObject, IServerCommandFeature)
  public const
    /// <summary>Befehl Werte eines Aufzählungstyps.</summary>
    cEnumValueCommand = TEnumValueCommands.cCommand;
    /// <summary>Befehl Literal als Klartext.</summary>
    cPlainTextCommand = TStringLiteralCommands.cPlainTextCommand;
    /// <summary>Befehl Text als Literal.</summary>
    cToLiteralCommand = TStringLiteralCommands.cToLiteralCommand;
  private
    FServices: TLspEditorCommandServices;
    /// <summary>Austrittspunkte einer Routine.</summary>
    function RunExitPoints(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Neu zugewiesene Variablen; ACancellation bricht ab.</summary>
    function RunReassigned(const AArguments: TJSONArray; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
    /// <summary>Typ des markierten Ausdrucks.</summary>
    function RunExpressionType(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Marken für überschriebene Methoden.</summary>
    function RunOverrideMarks(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Methoden der Schnittstellen einer Klasse.</summary>
    function RunInterfaceMethods(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Werte eines Aufzählungstyps.</summary>
    function RunEnumValue(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Typ und Art der Eingabe zum Ändern eines Werts beim Debuggen.</summary>
    function RunValueEdit(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Trägt einen resourcestring ein.</summary>
    function RunAddResourceString(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Literal als Klartext.</summary>
    function RunPlainText(const AArguments: TJSONArray): TJSONValue;
    /// <summary>Text als Literal, mehrzeilig nach Einstellung und Sprachversion der Datei.</summary>
    function RunToLiteral(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehle mit den Diensten AServices.</summary>
    constructor Create(const AServices: TLspEditorCommandServices);
    /// <summary>Meldet die Befehle an: nebenläufig bis auf den resourcestring, der die Datei schreibt.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Pascal.StringLiterals,
  Atlas.Common.Pascal.StringLiterals.Settings,
  Lsp.Internals.ExitPoints,
  Lsp.Internals.ExpressionType,
  Lsp.Internals.InterfaceMethods,
  Lsp.Internals.OverrideMarks,
  Lsp.Internals.Reassigned,
  Lsp.Internals.ResourceStringCommands,
  Lsp.Internals.ValueEdit;

{ TLspEditorCommands }

constructor TLspEditorCommands.Create(const AServices: TLspEditorCommandServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TLspEditorCommands.RunExitPoints(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspExitPoints.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(),
    TExitPointsReaders.Create(FServices.Base.ReadText, FServices.SettingsFor), AArguments);
end;

function TLspEditorCommands.RunReassigned(const AArguments: TJSONArray;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
begin
  Result := TLspReassigned.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), AArguments, ACancellation);
end;

function TLspEditorCommands.RunExpressionType(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspExpressionType.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), AArguments);
end;

function TLspEditorCommands.RunOverrideMarks(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspOverrideMarks.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), AArguments);
end;

function TLspEditorCommands.RunInterfaceMethods(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspInterfaceMethods.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), AArguments);
end;

function TLspEditorCommands.RunEnumValue(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TEnumValueCommands.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), FServices.Base.ReadText, AArguments);
end;

function TLspEditorCommands.RunValueEdit(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TLspValueEdit.Execute(FServices.Base.Documents, FServices.Base.SourceOf, FServices.Base.Index,
    FServices.Base.EnsureUnit,
    FServices.Base.Namespaces(), FServices.Base.ReadText, AArguments);
end;

function TLspEditorCommands.RunAddResourceString(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TResourceStringCommands.ExecuteAdd(FServices.Base.ReadText, FServices.ResourceStringWrite, AArguments);
end;

function TLspEditorCommands.RunPlainText(const AArguments: TJSONArray): TJSONValue;
begin
  Result := TStringLiteralCommands.ExecutePlainText(FServices.Base.Documents, AArguments);
end;

function TLspEditorCommands.RunToLiteral(const AArguments: TJSONArray): TJSONValue;
var
  mUri: string;
  mSettings: TStringLiteralSettings;
  mMultiline: Boolean;
begin
  mSettings := TStringLiteralSettings.Default;
  mMultiline := False;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mUri := AArguments.Items[0].Value;
    mSettings := TStringLiteralSection.From(FServices.SettingsFor(mUri));
    mMultiline := TStringLiterals.UseMultiline(mSettings.Style, FServices.LanguageLevelFor(mUri));
  end;
  Result := TStringLiteralCommands.ExecuteToLiteral(FServices.Base.Documents, mSettings, mMultiline, AArguments);
end;

procedure TLspEditorCommands.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  // Lesen nur Dokumente und Index wie Hover und Hervorhebung: nebenläufig.
  ARegistrar.RegisterConcurrent(TLspExitPoints.cCommand, RunExitPoints);
  // Rechnet bis zur ganzen Datei und bricht deshalb beim Zeitlimit des Plugins ab, statt weiterzulaufen.
  ARegistrar.RegisterConcurrentCancellable(TLspReassigned.cCommand, RunReassigned);
  ARegistrar.RegisterConcurrent(TLspExpressionType.cCommand, RunExpressionType);
  ARegistrar.RegisterConcurrent(TLspOverrideMarks.cCommand, RunOverrideMarks);
  ARegistrar.RegisterConcurrent(TLspInterfaceMethods.cCommand, RunInterfaceMethods);
  ARegistrar.RegisterConcurrent(cEnumValueCommand, RunEnumValue);
  ARegistrar.RegisterConcurrent(TLspValueEdit.cCommand, RunValueEdit);
  ARegistrar.Register(TResourceStringCommands.cAddCommand, RunAddResourceString);
  ARegistrar.RegisterConcurrent(cPlainTextCommand, RunPlainText);
  ARegistrar.RegisterConcurrent(cToLiteralCommand, RunToLiteral);
end;

end.
