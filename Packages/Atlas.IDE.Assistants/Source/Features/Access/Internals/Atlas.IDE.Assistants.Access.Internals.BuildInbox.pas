/// <summary>Protokoll des Eingangs für Builds von KI-Assistenten (MCP-Werkzeug build_project), ohne Open Tools
/// API.</summary>
/// <remarks>
/// Builds für KI-Assistenten über die IDE (#261, MCP-Werkzeug build_project), ohne
/// Open Tools API. Ohne Kommandozeilen-Compiler (Starter Edition) baut das
/// Plugin selbst über IOTAProjectBuilder (Atlas.IDE.BuildPipeline.Pipeline.Hosting.Runner). Der
/// MCP-Server legt den Auftrag in den Eingang des Plugins:
///   %LOCALAPPDATA%\Atlas\ide-builds\&lt;pid&gt;\&lt;id&gt;.json
///   {"project": Pfad der .dproj, "mode": "make"|"build"|"check",
///    "configuration": "", "platform": "",          ('' = wie in der IDE)
///    "client": Name des MCP-Clients, "session": Sitzung des MCP-Prozesses}  (#2616, fehlen bei älteren Servern)
/// Mit "temporary": true (#3932) öffnet der Eingang das Projekt nur für diesen Build und lässt das aktive Projekt,
/// wie es ist: So baut der Server eine Arbeitskopie eines früheren Standes, ohne dass sie offen bleibt.
/// Das Plugin übernimmt ihn durch Umbenennen in &lt;id&gt;.taken (wer das Umbenennen
/// gewinnt, hat ihn; sonst zieht der MCP-Server ihn nach seiner Frist zurück)
/// und antwortet mit &lt;id&gt;.result.json:
///   {"ok": true, "build": {project, kind, configuration, platform, success,
///    durationMs, finishedAt, requestedBy: "mcp", messages[]}}
///   {"ok": false, "reason": "…"}
/// "build" hat das Format der build-*.json des Servers (get_last_build);
/// Zeilen und Spalten sind 1-basiert, Info-Meldungen bleiben weg.
/// Gegenstück im MCP-Server: Mcp.Internals.IdeBuilds. Die Gründe einer
/// Ablehnung kommen in der Sprache der Oberfläche als TAtlasBuildInboxTexts
/// herein (#1458), so bleibt das Protokoll ohne Sprachtabelle testbar.
/// Finden, Übernehmen und Antworten teilt er mit den anderen Eingängen
/// (TAtlasFileInbox in Atlas.IDE.Assistants.Access.Internals.Inbox).</remarks>
unit Atlas.IDE.Assistants.Access.Internals.BuildInbox;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Build.Events,
  Atlas.Text.AssistantOrigin.Contract,
  Atlas.Plugin.Build.Contract.Requests,
  Atlas.Text.TestSeam;

type
  /// <summary>Gründe, aus denen ein Auftrag nicht lesbar ist, in der Sprache der Oberfläche.</summary>
  TAtlasBuildInboxTexts = record
    Unreadable: string;
    NoProject: string;
    /// <summary>Format mit %s für den Wert von "mode".</summary>
    UnknownMode: string;
  end;

  TAtlasBuildInbox = class
  public const
    /// <summary>Wert von "requestedBy" in den Compile-Ereignissen und im Ergebnis.</summary>
    cRequestedBy = 'mcp';
  public
    /// <summary>Eingang des Prozesses APid unter ABase (%LOCALAPPDATA%\Atlas).</summary>
    class function Folder(const ABase: string; APid: Cardinal): string; static;
    /// <summary>"make", "build", "check" → Art; False bei anderem Text. '' gilt als "make".</summary>
    class function KindOf(const AMode: string; out AKind: TAtlasCompileKind): Boolean; static;
    /// <summary>Liest einen Auftrag; False mit Grund in AReason.</summary>
    class function ParseRequest(const AText: string; const ATexts: TAtlasBuildInboxTexts;
      out ARequest: TAtlasBuildRequest; out AReason: string): Boolean; static;
    /// <summary>Übernimmt den Auftrag AFileName und liest ihn. False, wenn ihn schon jemand hat (AReason = '') oder
    /// er unlesbar ist (dann ist er mit Grund beantwortet). Ohne den Assistenten (für Tests).</summary>
    [TestSeam]
    class function Take(const AFileName: string; const ATexts: TAtlasBuildInboxTexts;
      out ARequest: TAtlasBuildRequest; out AReason: string): Boolean; overload; static;
    /// <summary>Wie Take ohne AOrigin, dazu der Assistent des Auftrags (#2616; leer bei älteren Servern).</summary>
    class function Take(const AFileName: string; const ATexts: TAtlasBuildInboxTexts;
      out ARequest: TAtlasBuildRequest; out AOrigin: TAtlasAssistantOrigin; out AReason: string): Boolean; overload;
      static;
    /// <summary>Assistent (client, session) aus dem Text eines Auftrags; leer, wenn unlesbar.</summary>
    class function OriginOf(const AText: string): TAtlasAssistantOrigin; static;
    /// <summary>Objekt "build" der Antwort; der Aufrufer gibt es frei.</summary>
    class function BuildJson(const AReport: TAtlasBuildReport): TJSONObject; static;
    /// <summary>{"ok": true, "build": …}.</summary>
    class function SuccessText(const AReport: TAtlasBuildReport): string; static;
    /// <summary>{"ok": false, "reason": …}.</summary>
    class function RefusalText(const AReason: string): string; static;
    /// <summary>{"ok": false, "busy": true, "reason": …}: Die IDE ist gerade beschäftigt, der Server fragt später
    /// erneut (#3932).</summary>
    class function BusyText(const AReason: string): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Json,
  Atlas.Plugin.Build.Messages,
  System.IOUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.IDE.Assistants.Access.Internals.Inbox;

{ TAtlasBuildInbox }

class function TAtlasBuildInbox.Folder(const ABase: string; APid: Cardinal): string;
begin
  Result := TPath.Combine(TPath.Combine(ABase, 'ide-builds'), IntToStr(APid));
end;

class function TAtlasBuildInbox.KindOf(const AMode: string; out AKind: TAtlasCompileKind): Boolean;
const
  cModes: array[0..2] of string = ('make', 'build', 'check');
  cKinds: array[0..2] of TAtlasCompileKind = (TAtlasCompileKind.Make, TAtlasCompileKind.Build,
    TAtlasCompileKind.Check);
var
  mIndex: Integer;
begin
  AKind := TAtlasCompileKind.Make;
  mIndex := IndexText(AMode, cModes);
  Result := (AMode = '') or (mIndex >= 0);
  if mIndex >= 0 then
  begin
    AKind := cKinds[mIndex];
  end;
end;

class function TAtlasBuildInbox.ParseRequest(const AText: string; const ATexts: TAtlasBuildInboxTexts;
  out ARequest: TAtlasBuildRequest; out AReason: string): Boolean;
var
  mValue: TJSONValue;
  mRoot: TJSONObject;
  mMode: string;
begin
  ARequest := Default(TAtlasBuildRequest);
  AReason := '';
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    if not (mValue is TJSONObject) then
    begin
      AReason := ATexts.Unreadable;
      Exit(False);
    end;
    mRoot := TJSONObject(mValue);
    ARequest.Project := mRoot.GetValue<string>('project', '');
    mMode := mRoot.GetValue<string>('mode', '');
    ARequest.Configuration := mRoot.GetValue<string>('configuration', '');
    ARequest.Platform := mRoot.GetValue<string>('platform', '');
    ARequest.Group := mRoot.GetValue<string>('group', '');
    ARequest.Temporary := mRoot.GetValue<Boolean>('temporary', False);
  finally
    mValue.Free;
  end;
  if ARequest.Project = '' then
  begin
    AReason := ATexts.NoProject;
    Exit(False);
  end;
  if not KindOf(mMode, ARequest.Kind) then
  begin
    AReason := Format(ATexts.UnknownMode, [mMode]);
    Exit(False);
  end;
  Result := True;
end;

class function TAtlasBuildInbox.OriginOf(const AText: string): TAtlasAssistantOrigin;
var
  mValue: TJSONValue;
begin
  Result := Default(TAtlasAssistantOrigin);
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    if mValue is TJSONObject then
    begin
      Result := TAtlasAssistantOrigin.Read(TJSONObject(mValue));
    end;
  finally
    mValue.Free;
  end;
end;

class function TAtlasBuildInbox.Take(const AFileName: string; const ATexts: TAtlasBuildInboxTexts;
  out ARequest: TAtlasBuildRequest; out AReason: string): Boolean;
var
  mOrigin: TAtlasAssistantOrigin;
begin
  Result := Take(AFileName, ATexts, ARequest, mOrigin, AReason);
end;

class function TAtlasBuildInbox.Take(const AFileName: string; const ATexts: TAtlasBuildInboxTexts;
  out ARequest: TAtlasBuildRequest; out AOrigin: TAtlasAssistantOrigin; out AReason: string): Boolean;
var
  mText, mId: string;
begin
  ARequest := Default(TAtlasBuildRequest);
  AOrigin := Default(TAtlasAssistantOrigin);
  AReason := '';
  if not TAtlasFileInbox.Claim(AFileName, mId, mText) then
  begin
    Exit(False);
  end;
  Result := ParseRequest(mText, ATexts, ARequest, AReason);
  ARequest.Id := mId;
  AOrigin := OriginOf(mText);
  if not Result then
  begin
    TAtlasFileInbox.Answer(ExtractFilePath(AFileName), mId, RefusalText(AReason));
  end;
end;

class function TAtlasBuildInbox.BuildJson(const AReport: TAtlasBuildReport): TJSONObject;
var
  mItems: TJSONArray;
  mMessage: TAtlasCompilerMessage;
  mItem: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('project', AReport.Project.FileName);
  Result.AddPair('kind', TAtlasCompileEvents.KindText(AReport.Project.Kind));
  Result.AddPair('configuration', AReport.Project.Configuration);
  Result.AddPair('platform', AReport.Project.Platform);
  TJsonBuild.AddText(Result, 'output', AReport.Project.OutputFile);
  Result.AddPair('success', TJSONBool.Create(AReport.Succeeded));
  Result.AddPair('durationMs', TJSONNumber.Create(AReport.DurationMs));
  Result.AddPair('finishedAt', DateToISO8601(AReport.FinishedAt, False));
  Result.AddPair('requestedBy', cRequestedBy);
  mItems := TJSONArray.Create;
  Result.AddPair('messages', mItems);
  for mMessage in AReport.Messages do
  begin
    if mMessage.Severity = TAtlasCompilerSeverity.Info then
    begin
      Continue;
    end;
    mItem := TJSONObject.Create;
    mItem.AddPair('file', mMessage.FileName);
    mItem.AddPair('line', TJSONNumber.Create(mMessage.Line));
    mItem.AddPair('column', TJSONNumber.Create(mMessage.Column));
    mItem.AddPair('severity', TAtlasCompilerMessages.SeverityText(mMessage.Severity));
    mItem.AddPair('code', mMessage.Code);
    mItem.AddPair('text', mMessage.Text);
    mItems.AddElement(mItem);
  end;
end;

class function TAtlasBuildInbox.SuccessText(const AReport: TAtlasBuildReport): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('ok', TJSONBool.Create(True));
    mRoot.AddPair('build', BuildJson(AReport));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

/// <summary>Antwort ohne Ergebnis mit AReason; ABusy: mit "busy".</summary>
function NoBuildText(const AReason: string; ABusy: Boolean): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('ok', TJSONBool.Create(False));
    if ABusy then
    begin
      mRoot.AddPair('busy', TJSONBool.Create(True));
    end;
    mRoot.AddPair('reason', AReason);
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBuildInbox.RefusalText(const AReason: string): string;
begin
  Result := NoBuildText(AReason, False);
end;

class function TAtlasBuildInbox.BusyText(const AReason: string): string;
begin
  Result := NoBuildText(AReason, True);
end;

end.
