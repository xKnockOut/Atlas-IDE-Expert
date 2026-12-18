/// <summary>Größe der exe nach Units für das IDE-Plugin (atlas.server.exeSize, #559): Code-, Daten- und BSS-Anteile je
/// Unit aus der Map-Datei, gruppiert nach Herkunft, für das Fenster „Größe der exe“.</summary>
/// <remarks>
/// Größe der exe nach Units für das IDE-Plugin (#559), Fenster „Größe der exe“.
///
/// Befehl atlas.server.exeSize über workspace/executeCommand:
///   Argumente [{"project": .dproj, .groupproj oder Ordner, "config": Konfiguration (optional, Release),
///   "platform": Plattform (optional, Win32), "threshold": Schwelle in Bytes für kleine Units (optional, 64)}].
///   Antwort {"entries": [{"project", "config", "platform", "state": ok, noMap, notDetailed oder unreadable,
///   "stale", "mapFile", "total", "threshold", "groups": [{"origin", "units", "total"}], "units": [{"name", "code",
///   "data", "bss", "tls", "total", "origin": project, library, installation oder unknown, "small", "initOnly"}]}]}.
/// Der Befehl liest die Map-Datei und schreibt nichts; ohne detaillierte Map ist das kein Fehler (state).
/// Den Host fragt der Befehl über ILspExeSize.</remarks>
unit Lsp.ExeSize;

interface

uses
  System.SysUtils,
  System.JSON,
  Lsp.Contract;

type
  TLspExeSize = class
  public const
    cCommand = 'atlas.server.exeSize';
  public
    /// <summary>Befehl atlas.server.exeSize; ASizes wertet aus (nil = der Befehl meldet, dass er nicht verfügbar
    /// ist). Der Aufrufer übernimmt das Ergebnis.</summary>
    class function Execute(const ASizes: ILspExeSize; const AArguments: TJSONArray): TJSONValue; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TExeSizeText = (Arguments, Unavailable);

const
  cTexts: array[TExeSizeText] of TAtlasText = (
    (De: 'Argumente: [{"project": Projektdatei, "config": Konfiguration, "platform": Plattform, ' +
      '"threshold": Bytes}]';
     En: 'Arguments: [{"project": project file, "config": configuration, "platform": platform, ' +
      '"threshold": bytes}]'),
    (De: 'Die Größe der exe ist in diesem Server nicht verfügbar';
     En: 'The exe size is not available here'));

{$SCOPEDENUMS OFF}

/// <summary>Anfrage aus den Argumenten; wirft bei fehlendem Projekt.</summary>
function RequestOf(const AArguments: TJSONArray): TLspExeSizeRequest;
var
  mArguments: TJSONObject;
begin
  if (AArguments = nil) or (AArguments.Count < 1) or not (AArguments.Items[0] is TJSONObject) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TExeSizeText.Arguments].Text);
  end;
  mArguments := TJSONObject(AArguments.Items[0]);
  Result := Default(TLspExeSizeRequest);
  Result.Project := TDocumentUris.PathOrSelf(Trim(mArguments.GetValue<string>('project', '')));
  Result.Config := Trim(mArguments.GetValue<string>('config', ''));
  Result.Platform := Trim(mArguments.GetValue<string>('platform', ''));
  Result.Threshold := mArguments.GetValue<Int64>('threshold', -1);
  if Result.Project = '' then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TExeSizeText.Arguments].Text);
  end;
end;

{ TLspExeSize }

class function TLspExeSize.Execute(const ASizes: ILspExeSize; const AArguments: TJSONArray): TJSONValue;
var
  mRequest: TLspExeSizeRequest;
  mJson, mError: string;
begin
  mRequest := RequestOf(AArguments);
  if ASizes = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TExeSizeText.Unavailable].Text);
  end;
  if not ASizes.Run(mRequest, mJson, mError) then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, mError);
  end;
  Result := TJSONObject.ParseJSONValue(mJson);
  if Result = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cRequestFailed, cTexts[TExeSizeText.Unavailable].Text);
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.ExeSize', cTexts);

end.
