/// <summary>Protokoll des Eingangs für schreibende MCP-Werkzeuge bei laufender IDE, ohne Open Tools API.</summary>
/// <remarks>
/// Schreibende MCP-Werkzeuge bei laufender IDE (#397), ohne Open Tools API:
/// Der MCP-Server schreibt eine Datei, die in der IDE offen ist, nicht selbst,
/// sondern legt einen Auftrag in den Eingang des Plugins:
///   %LOCALAPPDATA%\Atlas\ide-edits\&lt;pid&gt;\&lt;id&gt;.json
///   {"file": Pfad, "expected": bisheriger Text, "text": neuer Text, "hold": true, "client": Name,
///    "session": Kennung}
/// "hold" (optional, #2605): Ist die Datei ungespeichert geändert, die Änderung zurückhalten statt ablehnen;
/// "client" und "session" (optional, #2616): Name des MCP-Clients und Kennung seines Prozesses für Hinweis,
/// Protokoll und Randmarken (TAtlasAssistantOrigin); fehlen sie, kommt der Auftrag vom unbekannten Assistenten.
/// Das Plugin übernimmt ihn durch Umbenennen in &lt;id&gt;.taken (wer das Umbenennen
/// gewinnt, hat ihn; der MCP-Server löscht nach seinem Zeitlimit sonst die
/// .json und schreibt selbst), ändert den Puffer und antwortet mit
///   &lt;id&gt;.result.json  {"applied": true|false, "reason": "...", "notOpen": true, "held": true}
/// Gegenstück im MCP-Server: Mcp.Internals.IdeEdits. Welche Dateien offen
/// sind, steht unter "open" in editor-dirty-&lt;pid&gt;.json (TAtlasDirtyExport).
/// Finden, Übernehmen und Antworten teilt er mit den anderen Eingängen
/// (TAtlasFileInbox in Atlas.IDE.Assistants.Access.Internals.Inbox).</remarks>
unit Atlas.IDE.Assistants.Access.Internals.EditInbox;

interface

uses
  System.SysUtils,
  Atlas.Text.AssistantOrigin.Contract;

type
  TAtlasEditRequest = record
    Id: string;
    FileName: string;
    Expected: string;
    Text: string;
    /// <summary>Ungespeichert geänderte Datei: zurückhalten statt ablehnen (#2605).</summary>
    Hold: Boolean;
    /// <summary>clientInfo.name des MCP-Clients (bereinigt); '' unbekannt.</summary>
    Client: string;
    /// <summary>Kennung des MCP-Prozesses (#2616); '' unbekannt.</summary>
    Session: string;
    /// <summary>Herkunft des Auftrags aus Client und Sitzung.</summary>
    function Origin: TAtlasAssistantOrigin;
  end;

  TAtlasEditInbox = class
  public const
    cReasonUnreadable = 'Auftrag nicht lesbar'; // german-ok Grund an den MCP-Server
  public
    /// <summary>Eingang des Prozesses APid unter ABase (%LOCALAPPDATA%\Atlas).</summary>
    class function Folder(const ABase: string; APid: Cardinal): string; static;
    /// <summary>Übernimmt den Auftrag AFileName und liest ihn; False, wenn ihn schon jemand hat
    /// oder er unlesbar ist (dann ist er gelöscht).</summary>
    class function Take(const AFileName: string; out ARequest: TAtlasEditRequest): Boolean; static;
    /// <summary>Antwort schreiben (erst daneben, dann umbenennen) und den übernommenen Auftrag löschen. AHeld: Die
    /// Änderung wartet auf den Benutzer (#2605).</summary>
    class procedure Answer(const AFolder: string; const ARequest: TAtlasEditRequest; AApplied, ANotOpen: Boolean;
      const AReason: string; AHeld: Boolean); static;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.IDE.Assistants.Access.Internals.Inbox;

{ TAtlasEditRequest }

function TAtlasEditRequest.Origin: TAtlasAssistantOrigin;
begin
  Result := TAtlasAssistantOrigin.Make(Client, Session);
end;

{ TAtlasEditInbox }

class function TAtlasEditInbox.Folder(const ABase: string; APid: Cardinal): string;
begin
  Result := TPath.Combine(TPath.Combine(ABase, 'ide-edits'), IntToStr(APid));
end;

class function TAtlasEditInbox.Take(const AFileName: string; out ARequest: TAtlasEditRequest): Boolean;
var
  mText: string;
  mJson: TJSONValue;
  mOrigin: TAtlasAssistantOrigin;
begin
  ARequest := Default(TAtlasEditRequest);
  if not TAtlasFileInbox.Claim(AFileName, ARequest.Id, mText) then
  begin
    Exit(False);
  end;
  mJson := TJSONObject.ParseJSONValue(mText);
  try
    Result := (mJson is TJSONObject) and TJSONObject(mJson).TryGetValue<string>('file', ARequest.FileName) and
      TJSONObject(mJson).TryGetValue<string>('expected', ARequest.Expected) and
      TJSONObject(mJson).TryGetValue<string>('text', ARequest.Text);
    if Result then
    begin
      ARequest.Hold := TJSONObject(mJson).GetValue<Boolean>('hold', False);
      mOrigin := TAtlasAssistantOrigin.Read(TJSONObject(mJson));
      ARequest.Client := mOrigin.Client;
      ARequest.Session := mOrigin.Session;
    end;
  finally
    mJson.Free;
  end;
  if not Result then
  begin
    Answer(ExtractFilePath(AFileName), ARequest, False, False, cReasonUnreadable, False);
  end;
end;

class procedure TAtlasEditInbox.Answer(const AFolder: string; const ARequest: TAtlasEditRequest; AApplied,
  ANotOpen: Boolean; const AReason: string; AHeld: Boolean);
var
  mJson: TJSONObject;
  mText: string;
begin
  mJson := TJSONObject.Create;
  try
    mJson.AddPair('applied', TJSONBool.Create(AApplied));
    if ANotOpen then
    begin
      mJson.AddPair('notOpen', TJSONBool.Create(True));
    end;
    if AHeld then
    begin
      mJson.AddPair('held', TJSONBool.Create(True));
    end;
    if AReason <> '' then
    begin
      mJson.AddPair('reason', AReason);
    end;
    mText := mJson.ToJSON;
  finally
    mJson.Free;
  end;
  TAtlasFileInbox.Answer(AFolder, ARequest.Id, mText);
end;

end.
