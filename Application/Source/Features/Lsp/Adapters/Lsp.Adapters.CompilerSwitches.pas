/// <summary>Wirksame Compiler-Schalter an der Cursorposition (atlas/compilerSwitches, #558): Präprozessor mit den
/// Symbolen und Optionen des Projekts, Ergebnis je Schalter mit Herkunft.</summary>
/// <remarks>Die Auswertung selbst steht in Lsp.Internals.CompilerSwitchAnswer.</remarks>
unit Lsp.Adapters.CompilerSwitches;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Contract,
  Lsp.Contract.Editor;

type
  TLspCompilerSwitches = class(TInterfacedObject, IJsonRpcFeature)
  public const
    cMethod = 'atlas/compilerSwitches';
  private
    FStore: IDocumentStore;
    FDirectivesFor: TLspDirectiveSourceFunc;
    /// <summary>Beantwortet atlas/compilerSwitches (Arbeitsthread): die Schalter an der Position aus AParams; JSON-null
    /// für unbekannte Dokumente.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Anfrage über AStore; ADirectivesFor liefert Symbole und Projektoptionen zur Datei, darf nil sein (dann
    /// nur
    /// die Vorgaben des Compilers).</summary>
    constructor Create(const AStore: IDocumentStore; const ADirectivesFor: TLspDirectiveSourceFunc);
    /// <summary>Registriert atlas/compilerSwitches als nebenläufige Anfrage.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts,
  Lsp.Internals.CompilerSwitchAnswer,
  Lsp.Internals.DirectiveContexts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompilerSwitchesText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TCompilerSwitchesText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

{ TLspCompilerSwitches }

constructor TLspCompilerSwitches.Create(const AStore: IDocumentStore; const ADirectivesFor: TLspDirectiveSourceFunc);
begin
  inherited Create;
  FStore := AStore;
  FDirectivesFor := ADirectivesFor;
end;

function TLspCompilerSwitches.Handle(const AParams: TJSONValue;
  const ACancellation: IJsonRpcCancellationToken): TJSONValue;
var
  mUri: string;
  mPositionValue: TJSONValue;
  mDocument: ITextDocument;
  mContext: TCompilerSwitchContext;
begin
  if not ((AParams is TJSONObject) and TJSONObject(AParams).TryGetValue<string>('textDocument.uri', mUri) and
    TJSONObject(AParams).TryGetValue<TJSONValue>('position', mPositionValue)) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams,
      cTexts[TCompilerSwitchesText.FieldsTextDocumentUriAndPosition].Text + cMethod);
  end;
  if not FStore.TryGet(mUri, mDocument) then
  begin
    Exit(TJSONNull.Create);
  end;
  mContext := TDirectiveContexts.Switches(mUri, FDirectivesFor);
  ACancellation.ThrowIfCancellationRequested;
  Result := TCompilerSwitchAnswer.ToJson(TCompilerSwitchAnswer.StateAt(mDocument.Text,
    TLspPositions.ReadPosition(mPositionValue), mContext), mContext);
end;

procedure TLspCompilerSwitches.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterConcurrentRequest(cMethod, Handle);
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.CompilerSwitches', cTexts);

end.
