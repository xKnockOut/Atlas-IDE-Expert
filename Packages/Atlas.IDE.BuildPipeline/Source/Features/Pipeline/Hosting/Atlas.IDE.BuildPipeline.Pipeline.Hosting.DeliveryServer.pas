/// <summary>Abfrage der Bibliotheken und Pflichtdateien beim Server für die Prüfung der Bereitstellung.</summary>
/// <remarks>
/// Abfrage der Bibliotheken und Pflichtdateien beim Server (#2659); die Entscheidung trifft
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.Delivery.
/// - Serverbefehl atlas.server.loadedLibraries über die laufende Sitzung. Argument: [{"platform", "project", "files":
///   [Quelltexte des Projekts], "defines": [DCC_Define]}]. Antwort: {"libraries": [{"name", "file", "line", "kind":
///   "external"|"load"|"driver"}], "required": [Pflichtdateien aus deployment.required]} oder {"error": …}. Nur Namen,
///   die als Literal im Quelltext stehen; Systembibliotheken der Plattform fehlen in der Antwort.
/// - Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht (#874). Zeitlimit cTimeoutMs, danach gilt
///   die Prüfung als nicht möglich (der Build wartet nicht länger).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.DeliveryServer;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Delivery;

type
  TAtlasIdeDeliveryServer = class
  public const
    cCommand = 'atlas.server.loadedLibraries';
    cTimeoutMs = 3000;
  public
    /// <summary>Argumente des Befehls; das Ergebnis gehört dem Aufrufer.</summary>
    class function Arguments(const AProject, APlatform: string; const ASources, ADefines: TArray<string>):
      TJSONArray; static;
    /// <summary>Liest die Antwort: True mit AFiles (Bibliotheken, dann Pflichtdateien), False bei "error" oder
    /// unlesbarer Antwort.</summary>
    class function FilesOfAnswer(const AAnswer: TJSONValue; out AFiles: TAtlasDeliveryFiles): Boolean; static;
    /// <summary>Fragt den Server über ASession; False ohne Sitzung, bei Zeitlimit, Fehler oder unlesbarer Antwort.
    /// </summary>
    class function Query(const ASession: TLspSession; const AProject, APlatform: string;
      const ASources, ADefines: TArray<string>; out AFiles: TAtlasDeliveryFiles): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

const
  cKinds: array[TAtlasDeliveryOrigin] of string = ('external', 'load', 'driver', 'required');

class function TAtlasIdeDeliveryServer.Arguments(const AProject, APlatform: string; const ASources,
  ADefines: TArray<string>): TJSONArray;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  TJsonBuild.AddText(mObject, 'platform', APlatform);
  TJsonBuild.AddText(mObject, 'project', AProject);
  mObject.AddPair('files', TJsonBuild.Strings(ASources));
  mObject.AddPair('defines', TJsonBuild.Strings(ADefines));
  Result := TJSONArray.Create;
  Result.Add(mObject);
end;

/// <summary>Herkunft nach dem Namen der Art; unbekannte Arten gelten als Aufruf zur Laufzeit.</summary>
function OriginOfKind(const AKind: string): TAtlasDeliveryOrigin;
begin
  Result := TAtlasDeliveryOrigin.Load;
  if SameText(AKind, cKinds[TAtlasDeliveryOrigin.External]) then
  begin
    Result := TAtlasDeliveryOrigin.External;
  end
  else if SameText(AKind, cKinds[TAtlasDeliveryOrigin.Driver]) then
  begin
    Result := TAtlasDeliveryOrigin.Driver;
  end;
end;

class function TAtlasIdeDeliveryServer.FilesOfAnswer(const AAnswer: TJSONValue;
  out AFiles: TAtlasDeliveryFiles): Boolean;
var
  mObject, mItem: TJSONObject;
  mName: string;
  mFile: TAtlasDeliveryFile;
begin
  AFiles := nil;
  mObject := TJsonRead.AsObject(AAnswer);
  Result := (mObject <> nil) and (TJsonRead.Text(mObject, 'error') = '');
  if not Result then
  begin
    Exit;
  end;
  for mItem in TJsonRead.Objects(mObject, 'libraries') do
  begin
    mFile := Default(TAtlasDeliveryFile);
    mFile.Name := TJsonRead.Text(mItem, 'name');
    mFile.Origin := OriginOfKind(TJsonRead.Text(mItem, 'kind'));
    mFile.FileName := TJsonRead.Text(mItem, 'file');
    mFile.Line := TJsonRead.Int(mItem, 'line');
    AFiles := AFiles + [mFile];
  end;
  for mName in TJsonRead.Strings(mObject, 'required') do
  begin
    mFile := Default(TAtlasDeliveryFile);
    mFile.Name := mName;
    mFile.Origin := TAtlasDeliveryOrigin.Required;
    AFiles := AFiles + [mFile];
  end;
end;

class function TAtlasIdeDeliveryServer.Query(const ASession: TLspSession; const AProject, APlatform: string;
  const ASources, ADefines: TArray<string>; out AFiles: TAtlasDeliveryFiles): Boolean;
var
  mAnswer: TJSONValue;
begin
  AFiles := nil;
  Result := False;
  if ASession = nil then
  begin
    Exit;
  end;
  try
    // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
    mAnswer := ASession.ExecuteCommand(cCommand, Arguments(AProject, APlatform, ASources, ADefines), cTimeoutMs);
    try
      Result := FilesOfAnswer(mAnswer, AFiles);
    finally
      mAnswer.Free;
    end;
  except
    // Zeitlimit oder Server weg: keine Prüfung, der Build läuft (#493).
    on E: ELspClientError do
      Result := False;
  end;
end;

end.
