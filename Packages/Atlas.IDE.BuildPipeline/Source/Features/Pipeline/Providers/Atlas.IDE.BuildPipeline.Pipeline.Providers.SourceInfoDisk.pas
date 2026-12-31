/// <summary>Platte für die Include-Datei mit dem Quelltextstand: lesen und schreiben (UTF-8 mit BOM).</summary>
/// <remarks>
/// Platte für die Include-Datei mit dem Quelltextstand (#2628, #532): liest und schreibt sie (UTF-8 mit BOM, wie die
/// übrigen Quelltexte). Die Projektoptionen reicht die Shell herein (Atlas.IDE.BuildPipeline.Shell.SourceInfo).
/// </remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.SourceInfoDisk;

interface

uses
  Atlas.IDE.BuildPipeline.Pipeline.Contract.SourceInfo;

type
  /// <summary>Setzt IAtlasSourceInfoDisk mit den Dateiroutinen des Plugins um.</summary>
  TAtlasSourceInfoDisk = class(TInterfacedObject, IAtlasSourceInfoDisk)
  public
    /// <inheritdoc/>
    function ReadFile(const AFileName: string): string;
    /// <inheritdoc/>
    procedure WriteFile(const AFileName, AText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.TextFile;

function TAtlasSourceInfoDisk.ReadFile(const AFileName: string): string;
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

procedure TAtlasSourceInfoDisk.WriteFile(const AFileName, AText: string);
begin
  ForceDirectories(ExtractFilePath(AFileName));
  // Atomar über den gemeinsamen Weg des Plugins (#111), UTF-8 mit BOM; TEncoding.UTF8 gehört der RTL (früher
  // Leck je Schreiben, #116).
  TAtlasTextFile.Replace(AFileName, TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes(AText));
end;

end.
