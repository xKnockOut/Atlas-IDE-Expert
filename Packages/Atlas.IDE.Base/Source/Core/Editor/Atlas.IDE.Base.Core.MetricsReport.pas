/// <summary>Metrikbericht als Markdown aus der Antwort des Servers und Name der Berichtsdatei je Projekt.</summary>
/// <remarks>
/// Metrikbericht (#66), ohne VCL und OTA: Markdown aus der Antwort von atlas.server.metrics im Modus "markdown"
/// (ein JSON-String) und Name der Berichtsdatei je Projekt. Die Kennzahlen selbst liest
/// Atlas.Plugin.Metrics.Values.</remarks>
unit Atlas.IDE.Base.Core.MetricsReport;

interface

type
  TAtlasMetricsReportFile = class
  public
    /// <summary>Ordner der Berichte unter ABase (%LOCALAPPDATA%\Atlas): ABase\Berichte.</summary>
    class function Folder(const ABase: string): string; static;
    /// <summary>Ordner der Berichte unter TAppData.Local\Atlas, immer absolut (#4068).</summary>
    class function DefaultFolder: string; static;
    /// <summary>Metriken-Projektname.md im Ordner (z. B. Metriken-Kasse.md); ohne Projekt Metriken.md.</summary>
    class function FileName(const AFolder, AProject: string): string; static;
    /// <summary>Text der Antwort im Modus "markdown" (JSON-String); False bei leerer oder anderer Antwort.</summary>
    class function MarkdownFrom(const AJson: string; out AText: string): Boolean; static;
    /// <summary>Schreibt den Bericht AText als UTF-8 nach AFileName und legt den Ordner bei Bedarf an.</summary>
    class procedure Save(const AFileName, AText: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Atlas.Text.AppData,
  Atlas.Text.Json;

{ TAtlasMetricsReportFile }

class function TAtlasMetricsReportFile.Folder(const ABase: string): string;
begin
  Result := IncludeTrailingPathDelimiter(ABase) + 'Berichte';
end;

class function TAtlasMetricsReportFile.DefaultFolder: string;
begin
  Result := Folder(IncludeTrailingPathDelimiter(TAppData.Local) + 'Atlas');
end;

class function TAtlasMetricsReportFile.FileName(const AFolder, AProject: string): string;
var
  mName: string;
begin
  mName := ChangeFileExt(ExtractFileName(AProject), '');
  if mName = '' then
  begin
    mName := 'Metriken';
  end
  else
  begin
    mName := 'Metriken-' + mName;
  end;
  Result := IncludeTrailingPathDelimiter(AFolder) + mName + '.md';
end;

class function TAtlasMetricsReportFile.MarkdownFrom(const AJson: string; out AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  AText := '';
  mValue := TJsonRead.Parse(AJson);
  try
    if mValue is TJSONString then
    begin
      AText := TJSONString(mValue).Value;
    end;
  finally
    mValue.Free;
  end;
  Result := Trim(AText) <> '';
end;

class procedure TAtlasMetricsReportFile.Save(const AFileName, AText: string);
begin
  ForceDirectories(ExtractFileDir(AFileName));
  TFile.WriteAllText(AFileName, AText, TEncoding.UTF8);
end;

end.
