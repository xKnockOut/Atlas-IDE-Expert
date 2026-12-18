/// <summary>Wirksame Compiler-Schalter an der Cursorposition (atlas/compilerSwitches, #558): Präprozessor mit den
/// Symbolen und Optionen des Projekts, Ergebnis je Schalter mit Herkunft.</summary>
/// <remarks>
/// Wirksame Compiler-Schalter an der Cursorposition (#558), Anfrage
/// atlas/compilerSwitches mit textDocument und position. Der Präprozessor (#15)
/// läuft mit den Symbolen und Schalterständen des Projekts und den
/// Include-Dateien über die ganze Datei; TCompilerSwitches spielt die
/// Direktiven bis zur Position nach. Antwort:
///   { configuration, platform, hasProject, summary,
///     switches: [{ name, longName, value, projectValue, deviates, origin }],
///     hints, warnings: { … wie oben },
///     warns: [{ name, value, projectValue, deviates, origin }],
///     defines: [{ name, origin }] }
/// origin: { kind: "default" | "project" | "directive" | "include", text,
/// file, line } (file und line nur bei Direktiven).</remarks>
unit Lsp.CompilerSwitches;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.JsonRpc.Dispatcher,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Preprocessor,
  Atlas.Common.Pascal.CompilerSwitches;

type
  /// <summary>Was zum Projekt einer Datei bekannt ist; liefert die Composition.</summary>
  TCompilerSwitchContext = record
    FileName: string;
    ResolveInclude: TIncludeResolver;
    HasProject: Boolean;
    Configuration: string;
    Platform: string;
    Input: TCompilerSwitchInput;
  end;

  TCompilerSwitchContextFunc = reference to function(const AUri: string): TCompilerSwitchContext;

  TLspCompilerSwitches = class
  public const
    cMethod = 'atlas/compilerSwitches';
  private
    FStore: IDocumentStore;
    FContextFor: TCompilerSwitchContextFunc;
    /// <summary>Beantwortet atlas/compilerSwitches (Arbeitsthread): die Schalter an der Position aus AParams; JSON-null
    /// für unbekannte Dokumente.</summary>
    function Handle(const AParams: TJSONValue; const ACancellation: IJsonRpcCancellationToken): TJSONValue;
  public
    /// <summary>Anfrage über AStore; AContextFor liefert Symbole und Projektoptionen zur Datei, darf nil sein (dann nur
    /// die Vorgaben des Compilers).</summary>
    constructor Create(const AStore: IDocumentStore; const AContextFor: TCompilerSwitchContextFunc);
    /// <summary>Registriert atlas/compilerSwitches als nebenläufige Anfrage.</summary>
    procedure Attach(ADispatcher: TJsonRpcDispatcher);
    /// <summary>Stand an APosition von AText.</summary>
    class function StateAt(const AText: string; const APosition: TTextPosition;
      const AContext: TCompilerSwitchContext): TCompilerSwitchState; static;
    /// <summary>Antwort wie im Kopf beschrieben; gehört dem Aufrufer.</summary>
    class function ToJson(const AState: TCompilerSwitchState; const AContext: TCompilerSwitchContext): TJSONObject;
      static;
    /// <summary>Ein Schalter wie in switches (für #840); gehört dem Aufrufer.</summary>
    class function EntryToJson(const AEntry: TSwitchEntry): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Positions,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TCompilerSwitchesText = (FieldsTextDocumentUriAndPosition);

const
  cTexts: array[TCompilerSwitchesText] of TAtlasText = (
    (De: 'Felder "textDocument.uri" und "position" fehlen in ';
     En: 'Fields "textDocument.uri" and "position" missing in '));

{$SCOPEDENUMS OFF}

const
  cOriginKinds: array[TSwitchOriginKind] of string = ('default', 'project', 'directive', 'include');

function OriginJson(const AOrigin: TSwitchOrigin): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cOriginKinds[AOrigin.Kind]);
  Result.AddPair('text', AOrigin.Text);
  if AOrigin.FileName <> '' then
  begin
    Result.AddPair('file', AOrigin.FileName);
    Result.AddPair('line', TJSONNumber.Create(AOrigin.Line));
  end;
end;

function EntryJson(const AEntry: TSwitchEntry; AWithValue: Boolean): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AEntry.Name);
  if AWithValue then
  begin
    if AEntry.LongName <> '' then
    begin
      Result.AddPair('longName', AEntry.LongName);
    end;
    Result.AddPair('value', AEntry.Value);
    Result.AddPair('projectValue', AEntry.ProjectValue);
    Result.AddPair('deviates', TJSONBool.Create(AEntry.Deviates));
  end;
  Result.AddPair('origin', OriginJson(AEntry.Origin));
end;

function EntriesJson(const AEntries: TSwitchEntries; AWithValue: Boolean): TJSONArray;
var
  mEntry: TSwitchEntry;
begin
  Result := TJSONArray.Create;
  for mEntry in AEntries do
  begin
    Result.AddElement(EntryJson(mEntry, AWithValue));
  end;
end;

{ TLspCompilerSwitches }

constructor TLspCompilerSwitches.Create(const AStore: IDocumentStore; const AContextFor: TCompilerSwitchContextFunc);
begin
  inherited Create;
  FStore := AStore;
  FContextFor := AContextFor;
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
  mContext := Default(TCompilerSwitchContext);
  if Assigned(FContextFor) then
  begin
    mContext := FContextFor(mUri);
  end;
  ACancellation.ThrowIfCancellationRequested;
  Result := ToJson(StateAt(mDocument.Text, TLspPositions.ReadPosition(mPositionValue), mContext), mContext);
end;

procedure TLspCompilerSwitches.Attach(ADispatcher: TJsonRpcDispatcher);
begin
  ADispatcher.RegisterConcurrentRequest(cMethod, Handle);
end;

class function TLspCompilerSwitches.StateAt(const AText: string; const APosition: TTextPosition;
  const AContext: TCompilerSwitchContext): TCompilerSwitchState;
var
  mOptions: TPreprocessorOptions;
begin
  mOptions := TPreprocessorOptions.Default;
  mOptions.Defines := AContext.Input.Defines;
  mOptions.FileName := AContext.FileName;
  mOptions.ResolveInclude := AContext.ResolveInclude;
  Result := TCompilerSwitches.At(TPascalPreprocessor.Process(AText, mOptions), APosition, AContext.Input);
end;

class function TLspCompilerSwitches.ToJson(const AState: TCompilerSwitchState;
  const AContext: TCompilerSwitchContext): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('configuration', AContext.Configuration);
  Result.AddPair('platform', AContext.Platform);
  Result.AddPair('hasProject', TJSONBool.Create(AContext.HasProject));
  Result.AddPair('summary', AState.Summary);
  Result.AddPair('switches', EntriesJson(AState.Switches, True));
  Result.AddPair('hints', EntryJson(AState.Hints, True));
  Result.AddPair('warnings', EntryJson(AState.Warnings, True));
  Result.AddPair('warns', EntriesJson(AState.Warns, True));
  Result.AddPair('defines', EntriesJson(AState.Defines, False));
end;

class function TLspCompilerSwitches.EntryToJson(const AEntry: TSwitchEntry): TJSONObject;
begin
  Result := EntryJson(AEntry, True);
end;

initialization
  TAtlasTextTables.Add('Lsp.CompilerSwitches', cTexts);

end.
