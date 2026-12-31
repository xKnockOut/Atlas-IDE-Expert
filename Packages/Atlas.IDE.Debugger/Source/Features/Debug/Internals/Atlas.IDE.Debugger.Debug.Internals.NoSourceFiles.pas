/// <summary>Was Atlas beim Halt ohne Quelltext auf der Platte nachsieht: Modul im Windows-Ordner, {$D-} im
/// Quelltext.</summary>
/// <remarks>Tatsachen für TAtlasNoSource.Decide (#869). Fehlt eine Datei oder ist sie nicht lesbar, gibt es keinen
/// Befund.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.NoSourceFiles;

interface

type
  /// <summary>Nachsehen auf der Platte für den Halt ohne Quelltext.</summary>
  TAtlasNoSourceFiles = class
  public const
    /// <summary>Größe, bis zu der Atlas einen Quelltext nach {$D-} liest.</summary>
    cMaxSourceBytes = 4 * 1024 * 1024;
  public
    /// <summary>Liegt das Modul AModule (ohne Endung) in System32 oder SysWOW64 unter AWindowsFolder? False ohne
    /// Modul oder Ordner.</summary>
    class function IsSystemModule(const AModule, AWindowsFolder: string): Boolean; static;
    /// <summary>Schaltet der Quelltext in AFileName die Debug-Informationen ab? False auch, wenn die Datei fehlt,
    /// nicht lesbar oder größer als cMaxSourceBytes ist.</summary>
    class function SourceDebugInfoOff(const AFileName: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.IDE.Debugger.Debug.Internals.NoSource;

const
  cSystemFolders: array[0..1] of string = ('System32', 'SysWOW64');
  cModuleExtensions: array[0..2] of string = ('.dll', '.exe', '.drv');

{ TAtlasNoSourceFiles }

class function TAtlasNoSourceFiles.IsSystemModule(const AModule, AWindowsFolder: string): Boolean;
var
  mFolder, mExt: string;
begin
  Result := False;
  if (AModule = '') or (AWindowsFolder = '') then
  begin
    Exit;
  end;
  for mFolder in cSystemFolders do
  begin
    for mExt in cModuleExtensions do
    begin
      if FileExists(TPath.Combine(TPath.Combine(AWindowsFolder, mFolder), AModule + mExt)) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

class function TAtlasNoSourceFiles.SourceDebugInfoOff(const AFileName: string): Boolean;
begin
  Result := False;
  try
    if TFile.GetSize(AFileName) <= cMaxSourceBytes then
    begin
      Result := TAtlasNoSource.DebugInfoOff(TFile.ReadAllText(AFileName, TEncoding.UTF8));
    end;
  except
    // Nicht lesbar: kein Befund.
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := False;
    end;
  end;
end;

end.
