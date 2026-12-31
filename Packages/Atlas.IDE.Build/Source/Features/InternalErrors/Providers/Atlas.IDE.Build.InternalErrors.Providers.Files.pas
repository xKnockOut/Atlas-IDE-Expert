/// <summary>Dateien der Hilfe bei internen Compilerfehlern: Ordner für den Fehlerbericht und Gedächtnis der
/// Schritte.</summary>
/// <remarks>
/// Hilfe bei internen Compilerfehlern (#566), alles im Datenordner von Atlas (in der IDE %LOCALAPPDATA%\Atlas):
/// - MakeReport: der Ordner für den Fehlerbericht unter reports mit report.txt und einer Kopie der Projektdatei; wie er
///   geöffnet wird, reicht die Shell herein,
/// - LoadMemory, SaveMemory: das Gedächtnis der Schritte je Projekt in internal-fixes.txt.
/// Ein Fehler steht nur im Protokoll.</remarks>
unit Atlas.IDE.Build.InternalErrors.Providers.Files;

interface

uses
  Atlas.IDE.Build.InternalErrors.Contract;

type
  TAtlasInternalFiles = class(TInterfacedObject, IAtlasInternalFiles)
  private
    FFolder: string;
    FOpenFolder: TAtlasInternalFolderOpener;
    /// <summary>Datei des Gedächtnisses der Schritte.</summary>
    function MemoryFile: string;
  public
    /// <summary>Dateien im Ordner AFolder; AOpenFolder zeigt einen fertigen Bericht.</summary>
    constructor Create(const AFolder: string; const AOpenFolder: TAtlasInternalFolderOpener);
    /// <inheritdoc/>
    function MakeReport(const AFolderName, AReport, AProjectFile: string): string;
    /// <inheritdoc/>
    function LoadMemory: string;
    /// <inheritdoc/>
    procedure SaveMemory(const AText: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Files.DataFile;

const
  /// <summary>Name der Funktion im Protokoll.</summary>
  cProtocolName = 'Hilfe bei internen Compilerfehlern'; // german-ok Protokoll
  cMemoryFile = 'internal-fixes.txt';
  cReportFolder = 'reports';
  cReportFile = 'report.txt';

{ TAtlasInternalFiles }

constructor TAtlasInternalFiles.Create(const AFolder: string; const AOpenFolder: TAtlasInternalFolderOpener);
begin
  inherited Create;
  FFolder := AFolder;
  FOpenFolder := AOpenFolder;
end;

function TAtlasInternalFiles.MemoryFile: string;
begin
  Result := TPath.Combine(FFolder, cMemoryFile);
end;

function TAtlasInternalFiles.MakeReport(const AFolderName, AReport, AProjectFile: string): string;
var
  mFolder: string;
begin
  Result := '';
  try
    mFolder := TPath.Combine(TPath.Combine(FFolder, cReportFolder), AFolderName);
    TDirectory.CreateDirectory(mFolder);
    TFile.WriteAllText(TPath.Combine(mFolder, cReportFile), AReport, TEncoding.UTF8);
    // Die Projektoptionen (die .dproj) gehören dazu, der Quelltext nicht.
    if (AProjectFile <> '') and TFile.Exists(AProjectFile) then
    begin
      TFile.Copy(AProjectFile, TPath.Combine(mFolder, ExtractFileName(AProjectFile)), True);
    end;
    FOpenFolder(mFolder);
    Result := mFolder;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
    end;
  end;
end;

function TAtlasInternalFiles.LoadMemory: string;
begin
  if not TAtlasDataFile.TryRead(MemoryFile, Result) then
  begin
    Result := '';
  end;
end;

procedure TAtlasInternalFiles.SaveMemory(const AText: string);
begin
  try
    TAtlasDataFile.Write(MemoryFile, AText);
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
    end;
  end;
end;

end.
