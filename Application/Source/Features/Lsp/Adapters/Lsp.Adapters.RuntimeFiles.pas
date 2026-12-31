/// <summary>Laufzeitdateien eines Projekts für das IDE-Plugin (atlas.server.runtimeFiles, #573): DLLs, BPLs und weitere
/// Dateien, die die exe zur Laufzeit braucht.</summary>
/// <remarks>
/// Laufzeitdateien eines Projekts für das IDE-Plugin (#573), Befehl „Laufzeitdateien ermitteln“.
///
/// Befehl atlas.server.runtimeFiles über workspace/executeCommand:
///   Argumente [{"project": .dproj, .groupproj oder Ordner, "config": Konfiguration (optional, Release),
///   "platform": Plattform (optional, Win32)}].
///   Antwort {"entries": [{"project", "config", "platform", "exeFolder", "tableError", "files": [{"name", "kind":
///   "package" oder "library", "reason", "file" (Fundort, '' ohne), "location": notFound, programFolder,
///   systemFolder, searchPath oder installation, "version", "supplier", "sha256", "canCopy"}]}]}.
/// Gesucht wird wie Windows (Programmordner, System, PATH) und in den Ordnern der Delphi-Installation; der Befehl
/// liest nur und schreibt nichts. Den Host fragt der Befehl über ILspRuntimeFiles.</remarks>
unit Lsp.Adapters.RuntimeFiles;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspRuntimeFiles = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.runtimeFiles';
  private
    FFiles: ILspRuntimeFiles;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Answer(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Befehl über AFiles.</summary>
    constructor Create(const AFiles: ILspRuntimeFiles);
    /// <summary>Meldet den Befehl an; er läuft in der Reihenfolge der Nachrichten.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Befehl atlas.server.runtimeFiles; AFiles ermittelt die Dateien (nil = der Befehl meldet, dass er
    /// nicht verfügbar ist). Der Aufrufer übernimmt das Ergebnis.</summary>
    class function Execute(const AFiles: ILspRuntimeFiles; const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TRuntimeFilesText = (Arguments, Unavailable);

const
  cTexts: array[TRuntimeFilesText] of TAtlasText = (
    (De: 'Argumente: [{"project": Projektdatei, "config": Konfiguration, "platform": Plattform}]';
     En: 'Arguments: [{"project": project file, "config": configuration, "platform": platform}]'),
    (De: 'Die Laufzeitdateien sind in diesem Server nicht verfügbar';
     En: 'The runtime files are not available here'));

{$SCOPEDENUMS OFF}

/// <summary>Anfrage aus den Argumenten; wirft bei fehlendem Projekt.</summary>
function RequestOf(const AArguments: TJSONArray): TLspRuntimeFilesRequest;
var
  mArguments: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRuntimeFilesText.Arguments].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  Result := Default(TLspRuntimeFilesRequest);
  Result.Project := TDocumentUris.PathOrSelf(Trim(mArguments.GetValue<string>('project', '')));
  Result.Config := Trim(mArguments.GetValue<string>('config', ''));
  Result.Platform := Trim(mArguments.GetValue<string>('platform', ''));
  if Result.Project = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TRuntimeFilesText.Arguments].Text);
  end;
end;

{ TLspRuntimeFiles }

constructor TLspRuntimeFiles.Create(const AFiles: ILspRuntimeFiles);
begin
  inherited Create;
  FFiles := AFiles;
end;

function TLspRuntimeFiles.Answer(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Execute(FFiles, AArguments);
end;

procedure TLspRuntimeFiles.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.Register(cCommand, Answer);
end;

class function TLspRuntimeFiles.Execute(const AFiles: ILspRuntimeFiles; const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspRuntimeFilesRequest;
  mJson, mError: string;
begin
  mRequest := RequestOf(AArguments);
  if AFiles = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TRuntimeFilesText.Unavailable].Text);
  end;
  if not AFiles.Run(mRequest, mJson, mError) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  Result := TJSONObject.ParseJSONValue(mJson);
  if Result = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TRuntimeFilesText.Unavailable].Text);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.RuntimeFiles', cTexts);

end.
