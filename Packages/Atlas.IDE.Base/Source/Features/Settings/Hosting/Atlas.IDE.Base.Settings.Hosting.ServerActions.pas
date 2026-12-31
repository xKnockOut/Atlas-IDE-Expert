/// <summary>Aktionen der Seite „Atlas.Server“, die AtlasServer.exe als Werkzeug aufrufen.</summary>
/// <remarks>
/// Aktionen der Seite „Atlas.Server“ (#227), die AtlasServer.exe als Werkzeug
/// aufrufen (TAtlasServerTool): RunTool im Projektordner und „Index-Cache
/// löschen“. Baseline und Unterdrückungen je Regel ruft das Modul Prüfregeln
/// über RunTool (Atlas.IDE.Rules.Baseline.Providers.Maintenance, #1755). Den Pfad der
/// AtlasServer.exe setzt die Registrierung der Optionsseiten (ServerPath).</remarks>
unit Atlas.IDE.Base.Settings.Hosting.ServerActions;

interface

uses
  System.SysUtils;

type
  TAtlasIdeServerActions = class
  private class var
    FServerPath: TFunc<string>;
  public
    /// <summary>AtlasServer.exe mit AArguments im Projektordner; '' bei Erfolg, sonst die Meldung. AOutput: Ausgabe
    /// des Werkzeugs.</summary>
    class function RunTool(const AArguments: string; ATimeoutMs: Cardinal; out AOutput: string): string; static;
    /// <summary>Index-Cache leeren (--clear-cache); Ausgabe des Werkzeugs oder die Meldung.</summary>
    class function ClearCache: string; static;
    /// <summary>Pfad der AtlasServer.exe nach den Einstellungen; nicht gesetzt: ''.</summary>
    class property ServerPath: TFunc<string> read FServerPath write FServerPath;
  end;

implementation

uses
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Settings.Hosting.ServerTool,
  Atlas.IDE.Base.Settings.Hosting.Texts,
  Atlas.ToolsApi.Files.Service;

const
  // Exit-Code des Servers bei einem Fehler des Werkzeugs und sein Text in der Meldung.
  cToolErrorExitText = 'Exit-Code 3';

function ServerExe: string;
begin
  Result := '';
  if Assigned(TAtlasIdeServerActions.ServerPath) then
  begin
    Result := TAtlasIdeServerActions.ServerPath();
  end;
end;

{ TAtlasIdeServerActions }

class function TAtlasIdeServerActions.RunTool(const AArguments: string; ATimeoutMs: Cardinal;
  out AOutput: string): string;
const
  // Exit-Code des Werkzeugs bei einem Fehler
  cToolErrorExit = 3;
var
  mCall: TAtlasServerToolCall;
  mResult: TAtlasServerToolResult;
begin
  Result := '';
  // Ausgabe des Werkzeugs in der Sprache der Oberfläche (#1458): Ohne --locale nähme es language aus
  // settings.json und sonst Englisch.
  mCall := TAtlasServerToolCall.Create(ServerExe, AArguments + ' --locale ' + TAtlasTextLanguage.Code,
    ExtractFileDir(TAtlasIdeFiles.ActiveProjectFile), ATimeoutMs);
  if not TAtlasServerTool.Run(mCall, mResult) then
  begin
    Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.ServerPageToolFailed, [mResult.Error]);
  end
  else if mResult.ExitCode = cToolErrorExit then
  begin
    Result := TAtlasSettingsStrings.Fmt(TAtlasSettingsTextId.ServerPageToolFailed, [cToolErrorExitText]);
  end;
  AOutput := mResult.Output;
end;

class function TAtlasIdeServerActions.ClearCache: string;
var
  mOutput: string;
begin
  Result := RunTool('--clear-cache', TAtlasServerTool.cShortTimeoutMs, mOutput);
  if Result = '' then
  begin
    Result := Trim(mOutput);
  end;
  if Result = '' then
  begin
    Result := TAtlasSettingsStrings.Text(TAtlasSettingsTextId.ServerPageToolDone);
  end;
end;

end.
