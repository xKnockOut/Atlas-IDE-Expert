/// <summary>MCP-Werkzeug check_file_format.</summary>
/// <remarks>
/// Hosted-Feature Mcp: MCP-Modus (--mcp, #48), Werkzeug check_file_format (#4055): UTF-8-BOM, Zeilenenden und UTF-8
/// der Delphi-Dateien unter einem Pfad; mit fix korrigiert es BOM und Zeilenenden wie AtlasServer
/// --check-file-format=fix (derselbe Lauf, TFileFormatScan). Geschützte Dateien (assistants.protected) lehnt es vor
/// dem Schreiben ab. In der IDE offene Dateien lässt es liegen und nennt sie: Ein BOM lässt sich nicht als
/// Textänderung über das Plugin geben, und an der IDE vorbei geschrieben gingen beim Neuladen ungespeicherte
/// Änderungen verloren. Geschriebene Dateien stehen im Protokoll wie bei den anderen Werkzeugen.</remarks>
unit Mcp.Internals.Tools.FileFormat;

interface

uses
  Mcp.Internals.Tools.Context;

/// <summary>Meldet check_file_format an.</summary>
procedure RegisterFileFormatTool(const AContext: TMcpToolContext);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.JSON,
  Atlas.Common.Formatting.FileFormat,
  Mcp.Internals.Arguments,
  Mcp.Internals.Server,
  Mcp.Internals.ProtectedFiles,
  Mcp.Internals.IdeConnection,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMcpFileFormatText = (Tool, Path, Fix, Format, Unsaved, Open);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMcpFileFormatText] of TAtlasText = (
    (De: 'Dateiformat der Delphi-Dateien (#4055): .pas, .dpr, .dpk und .dproj ohne UTF-8-BOM, .inc und .dfm und diese ' +
    'mit anderen als CRLF oder gemischten Zeilenenden, ungültiges UTF-8 (mit Zeile), UTF-16/UTF-32 und Binäres ' +
    '(binäre Formulare, NUL-Bytes). .editorconfig ' +
    '(charset, end_of_line) geht den Vorgaben vor, bei Quelltexten format.endOfLine aus der atlas.json noch davor; ' +
    'Ausschlüsse aus der atlas.json gelten; andere Dateien ' +
    '(Baseline-JSONs, Skripte) bleiben ungeprüft. Mit fix ergänzt es den BOM und setzt die Zeilenenden, sonst ' +
    'bleibt jedes Byte; ungültiges UTF-8 und Binäres wird nur gemeldet, in der IDE offene Dateien bleiben ' +
    'liegen und werden genannt. Die Antwort nennt je Datei die Befunde ' +
    'und was korrigiert wurde, wie AtlasServer --check-file-format[=fix].';
    En: 'File format of the Delphi files (#4055): .pas, .dpr, .dpk and .dproj without a UTF-8 BOM, .inc and .dfm and ' +
    'these with line breaks other than CRLF or mixed ones, invalid UTF-8 (with line), UTF-16/UTF-32 and binary ' +
    'content (binary forms, NUL bytes). .editorconfig ' +
    '(charset, end_of_line) takes precedence over the defaults, for sources format.endOfLine from atlas.json over ' +
    'both; exclusions from atlas.json apply; other files ' +
    '(baseline JSONs, scripts) stay unchecked. With fix it adds the BOM and sets the line breaks, every other byte ' +
    'stays; invalid UTF-8 and binary content are only reported, files open in the IDE are left alone and named. ' +
    'The answer names the findings per file and what ' +
    'was corrected, like AtlasServer --check-file-format[=fix].'),
    (De: 'Datei oder Ordner (rekursiv); leer = der Arbeitsbereich'; En: 'File or folder (recursive); empty = the workspace'),
    (De: 'BOM und Zeilenenden korrigieren (Vorgabe false: nur prüfen)';
    En: 'Correct BOM and line breaks (default false: only check)'),
    (De: 'text (Vorgabe) oder json'; En: 'text (default) or json'),
    (De: 'ungespeicherte Änderungen in der IDE'; En: 'unsaved changes in the IDE'),
    (De: 'in der IDE offen'; En: 'open in the IDE'));

/// <summary>Lehnt die Korrektur ab, wenn eine zu ändernde Datei geschützt ist (#2608).</summary>
procedure EnsureFixAllowed(const AContext: TMcpToolContext; const AReport: TFileFormatReport);
var
  mFiles: TArray<string>;
  mEntry: TFileFormatEntry;
  mProtection: TMcpProtectedFiles;
begin
  mFiles := nil;
  for mEntry in AReport.Entries do
  begin
    if mEntry.Found.Fixable <> [] then
    begin
      mFiles := mFiles + [mEntry.FileName];
    end;
  end;
  if (mFiles = nil) or (AContext.Workspace = nil) then
  begin
    Exit;
  end;
  mProtection := TMcpProtectedFiles.Create(AContext.Root, AContext.Workspace.Settings.AssistantProtected);
  try
    mProtection.EnsureAllowed(mFiles);
  finally
    mProtection.Free;
  end;
end;

/// <summary>Grund aus den Dateien, die jetzt in der IDE offen sind; nil ohne IDE.</summary>
function HoldOpenFiles(const AContext: TMcpToolContext): TFileFormatHold;
var
  mIde: TMcpIde;
  mUnsaved, mOpen: TArray<string>;
begin
  Result := nil;
  if AContext.Adapters.Process = nil then
  begin
    Exit;
  end;
  mIde := TMcpIde.Create(AContext.Adapters.Process);
  mUnsaved := mIde.EditorDirtyFiles;
  mOpen := mIde.EditorOpenFiles;
  Result :=
    function(const AFileName: string): string
    begin
      Result := '';
      if MatchText(AFileName, mUnsaved) then
      begin
        Result := cTexts[TMcpFileFormatText.Unsaved].Text;
      end
      else if MatchText(AFileName, mOpen) then
      begin
        Result := cTexts[TMcpFileFormatText.Open].Text;
      end;
    end;
end;

/// <summary>Trägt die korrigierten Dateien ins Protokoll ein.</summary>
procedure AuditFixed(const AContext: TMcpToolContext; const AReport: TFileFormatReport);
var
  mFiles: TArray<string>;
  mEntry: TFileFormatEntry;
begin
  mFiles := nil;
  for mEntry in AReport.Entries do
  begin
    if mEntry.Fixed <> [] then
    begin
      mFiles := mFiles + [mEntry.FileName];
    end;
  end;
  if AContext.Edit <> nil then
  begin
    AContext.Edit.AuditWritten('check_file_format', mFiles);
  end;
end;

function ToolCheckFileFormat(const AContext: TMcpToolContext; const AArguments: TJSONObject): string;
var
  mOptions: TFileFormatScanOptions;
  mTarget: string;
  mReport: TFileFormatReport;
  mFix: Boolean;
begin
  mTarget := TMcpArgs.OptionalString(AArguments, 'path');
  if mTarget = '' then
  begin
    mTarget := AContext.Root;
  end;
  mTarget := AContext.Guard.Resolve(mTarget);
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := AContext.Root;
  if AContext.Workspace <> nil then
  begin
    mOptions.Excluded := TFileFormatScan.ExcludedBy(AContext.Workspace.Settings);
    mOptions.Formatting := AContext.Workspace.Settings.Formatting;
  end;
  mReport := TFileFormatScan.Run([mTarget], mOptions);
  if (AArguments = nil) or not AArguments.TryGetValue<Boolean>('fix', mFix) then
  begin
    mFix := False;
  end;
  if mFix and (mReport.Entries <> nil) then
  begin
    EnsureFixAllowed(AContext, mReport);
    mOptions.Fix := True;
    mOptions.Hold := HoldOpenFiles(AContext);
    mReport := TFileFormatScan.Run([mTarget], mOptions);
    AuditFixed(AContext, mReport);
  end;
  if TextFormatOf(AArguments) = 'json' then
  begin
    Result := TFileFormatScan.Json(mReport);
  end
  else
  begin
    Result := TFileFormatScan.Text(mReport);
  end;
end;

procedure RegisterFileFormatTool(const AContext: TMcpToolContext);
begin
  AContext.Server.AddTool('check_file_format', cTexts[TMcpFileFormatText.Tool].Text,
    SchemaWith('{"type":"object","properties":{' +
      '"path":{"type":"string","description":%s},' +
      '"fix":{"type":"boolean","default":false,"description":%s},' +
      '"format":{"type":"string","enum":["text","json"],"description":%s}}}',
      [cTexts[TMcpFileFormatText.Path].Text, cTexts[TMcpFileFormatText.Fix].Text,
      cTexts[TMcpFileFormatText.Format].Text]),
    ContextTool(AContext, ToolCheckFileFormat), TMcpToolKind.Write);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.Tools.FileFormat', cTexts);

end.
