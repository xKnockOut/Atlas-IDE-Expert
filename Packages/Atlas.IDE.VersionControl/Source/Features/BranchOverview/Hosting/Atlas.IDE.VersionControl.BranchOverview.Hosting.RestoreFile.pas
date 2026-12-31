/// <summary>Datei mit den letzten Ständen gelöschter Branches (#2586): je Löschen ein Abschnitt am Ende.</summary>
/// <remarks>Den Abschnitt baut IAtlasBranchOverviewPlan.RestoreText. Geschrieben wird vor dem Löschen; scheitert das,
/// löscht der Ablauf nichts.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.RestoreFile;

interface

type
  /// <summary>Wiederherstellungsliste auf diesem Rechner.</summary>
  TAtlasBranchRestoreFile = class
  public
    /// <summary>%LOCALAPPDATA%\Atlas\deleted-branches.txt.</summary>
    class function DefaultFile: string; static;
    /// <summary>Hängt AText an AFileName an, nach einer Leerzeile hinter dem Bisherigen. False, wenn sich die Datei
    /// nicht lesen oder schreiben lässt; sie bleibt dann, wie sie ist.</summary>
    class function Append(const AFileName, AText: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Text.AppData,
  Atlas.Plugin.Files.DataFile;

const
  cFileName = 'deleted-branches.txt';

{ TAtlasBranchRestoreFile }

class function TAtlasBranchRestoreFile.DefaultFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFileName);
end;

class function TAtlasBranchRestoreFile.Append(const AFileName, AText: string): Boolean;
var
  mText: string;
begin
  mText := '';
  // Unlesbar (gesperrt, ein Ordner gleichen Namens): nicht ersetzen, sonst wären die früheren Stände verloren.
  if (FileExists(AFileName) or DirectoryExists(AFileName)) and not TAtlasDataFile.TryRead(AFileName, mText) then
  begin
    Exit(False);
  end;
  if mText <> '' then
  begin
    mText := mText + #13#10;
  end;
  Result := True;
  try
    TAtlasDataFile.Write(AFileName, mText + AText);
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten('Wiederherstellungsliste', E);
      Result := False;
    end;
  end;
end;

end.
