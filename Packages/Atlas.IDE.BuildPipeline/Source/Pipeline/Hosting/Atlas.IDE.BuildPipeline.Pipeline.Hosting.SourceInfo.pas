unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.SourceInfo;

// Platte für die Include-Datei mit dem Quelltextstand (#2628, #532): liest und schreibt sie (UTF-8 mit BOM, wie die
// übrigen Quelltexte). Die Projektoptionen reicht die Shell herein (Atlas.IDE.BuildPipeline.Shell.SourceInfo).

interface

uses
  System.SysUtils;

type
  TAtlasIdeSourceInfo = class
  public
    /// <summary>Inhalt von AFileName; '' ohne Datei oder nicht lesbar.</summary>
    class function ReadFile(const AFileName: string): string; static;
    /// <summary>AText in AFileName schreiben (Ordner wird angelegt); Fehler gehen als Ausnahme weiter.</summary>
    class procedure WriteFile(const AFileName, AText: string); static;
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard;

class function TAtlasIdeSourceInfo.ReadFile(const AFileName: string): string;
begin
  Result := '';
  if not TFile.Exists(AFileName) then
  begin
    Exit;
  end;
  try
    Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  except
    on E: Exception do
    begin
      // Nicht lesbar: sie wird neu geschrieben.
      TAtlasGuard.Log('Quelltextstand: Datei nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
    end;
  end;
end;

class procedure TAtlasIdeSourceInfo.WriteFile(const AFileName, AText: string);
begin
  ForceDirectories(ExtractFilePath(AFileName));
  TFile.WriteAllText(AFileName, AText, TUTF8Encoding.Create(True));
end;

end.
