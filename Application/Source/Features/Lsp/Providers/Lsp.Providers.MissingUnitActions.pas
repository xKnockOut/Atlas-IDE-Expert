/// <summary>Code-Aktionen auf Zeilen mit „Unit nicht gefunden“ des letzten Compilerlaufs (#550), nur mit
/// refactoring.missingUnit.</summary>
unit Lsp.Providers.MissingUnitActions;

interface

uses
  System.JSON,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Projects.MissingUnit,
  Lsp.Contract.Editor;

type
  /// <summary>Meldungen des letzten Compilerlaufs zu einer Datei.</summary>
  TLspCompilerMessagesFunc = reference to function(const AFileName: string): TArray<TCompilerMessage>;
  /// <summary>Bereitet die Suche nach AUnitName für die Datei AFileName vor; False ohne Projekt.</summary>
  TLspMissingUnitSetupFunc = reference to function(const AFileName, AUnitName: string;
    out ASetup: TMissingUnitSetup): Boolean;

  TLspMissingUnitActions = class(TInterfacedObject, ILspExtraActions)
  private
    FSettingsFor: TLspRefactoringFunc;
    FMessagesFor: TLspCompilerMessagesFunc;
    FSetupFor: TLspMissingUnitSetupFunc;
  public
    /// <summary>Aktionen mit den Einstellungen aus ASettingsFor zu den Meldungen aus AMessagesFor; gesucht wird mit
    /// ASetupFor.</summary>
    constructor Create(const ASettingsFor: TLspRefactoringFunc; const AMessagesFor: TLspCompilerMessagesFunc;
      const ASetupFor: TLspMissingUnitSetupFunc);
    /// <inheritdoc/>
    function Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
  end;

implementation

uses
  Atlas.Common.Documents.Uris,
  Lsp.Internals.MissingUnit;

/// <summary>Suche für die Units der Datei AFileName (eigene Routine: kein gemeinsamer Rahmen mit dem Aufrufer).
/// </summary>
function ResolveFor(const ASetupFor: TLspMissingUnitSetupFunc; const AFileName: string): TMissingUnitResolve;
begin
  Result :=
    function(const AUnitName: string; out AResult: TMissingUnitSetup): Boolean
    begin
      Result := ASetupFor(AFileName, AUnitName, AResult);
    end;
end;

{ TLspMissingUnitActions }

constructor TLspMissingUnitActions.Create(const ASettingsFor: TLspRefactoringFunc;
  const AMessagesFor: TLspCompilerMessagesFunc; const ASetupFor: TLspMissingUnitSetupFunc);
begin
  inherited Create;
  FSettingsFor := ASettingsFor;
  FMessagesFor := AMessagesFor;
  FSetupFor := ASetupFor;
end;

function TLspMissingUnitActions.Actions(const AUri: string; const ARange: TTextRange): TArray<TJSONObject>;
var
  mFileName: string;
  mMessages: TArray<TCompilerMessage>;
begin
  Result := nil;
  if not FSettingsFor(AUri).MissingUnit then
  begin
    Exit;
  end;
  mFileName := TDocumentUris.ToPath(AUri);
  mMessages := FMessagesFor(mFileName);
  if mMessages <> nil then
  begin
    Result := TLspMissingUnit.Actions(True, ARange.StartPos.Line, ARange.EndPos.Line, mMessages,
      ResolveFor(FSetupFor, mFileName));
  end;
end;

end.
