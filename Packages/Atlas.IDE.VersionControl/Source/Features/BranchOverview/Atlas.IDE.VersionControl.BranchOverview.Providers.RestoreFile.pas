/// <summary>Datei mit den letzten Ständen gelöschter Branches (#2586): je Löschen ein Abschnitt am Ende.</summary>
/// <remarks>Den Abschnitt baut IAtlasBranchOverviewPlan.RestoreText. Geschrieben wird vor dem Löschen; scheitert das,
/// löscht der Ablauf nichts.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Providers.RestoreFile;

interface

uses
  Atlas.IDE.VersionControl.BranchOverview.Contract;

type
  /// <summary>Wiederherstellungsliste als Textdatei.</summary>
  TAtlasBranchRestoreFile = class(TInterfacedObject, IAtlasBranchRestoreStore)
  private
    FFileName: string;
  public
    /// <summary>Liste in der Datei AFileName; die Shell nimmt DefaultFile.</summary>
    constructor Create(const AFileName: string);
    /// <summary>%LOCALAPPDATA%\Atlas\deleted-branches.txt.</summary>
    class function DefaultFile: string; static;
    /// <inheritdoc/>
    function FileName: string;
    /// <inheritdoc/>
    function Append(const AText: string): Boolean;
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

constructor TAtlasBranchRestoreFile.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
end;

class function TAtlasBranchRestoreFile.DefaultFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFileName);
end;

function TAtlasBranchRestoreFile.FileName: string;
begin
  Result := FFileName;
end;

function TAtlasBranchRestoreFile.Append(const AText: string): Boolean;
var
  mText: string;
begin
  mText := '';
  // Unlesbar (gesperrt, ein Ordner gleichen Namens): nicht ersetzen, sonst wären die früheren Stände verloren.
  if (FileExists(FFileName) or DirectoryExists(FFileName)) and not TAtlasDataFile.TryRead(FFileName, mText) then
  begin
    Exit(False);
  end;
  if mText <> '' then
  begin
    mText := mText + #13#10;
  end;
  Result := True;
  try
    TAtlasDataFile.Write(FFileName, mText + AText);
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten('Wiederherstellungsliste', E);
      Result := False;
    end;
  end;
end;

end.
