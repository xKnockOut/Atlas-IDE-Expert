/// <summary>Adapter für Updates (#1519): Dateizugriffe unter Windows, jeder Fehler als EInOutError mit der Meldung des
/// Systems.</summary>
/// <remarks>
/// Framework-Feature "Updates" (#1519), Adapter: IUpdateFiles über Windows.
/// Jeder Fehler beim Schreiben, Umbenennen oder Löschen wird EInOutError mit
/// der Meldung des Systems (gesperrt, keine Rechte): Der Tausch legt dann eine
/// laufende EXE beiseite oder nimmt alles zurück.</remarks>
unit Atlas.Windows.Updates.Adapters.Files;

interface

uses
  System.SysUtils,
  Atlas.Common.Updates.Contract;

type
  TUpdateWindowsFiles = class(TInterfacedObject, IUpdateFiles)
  public
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function DirectoryExists(const ADirectory: string): Boolean;
    /// <inheritdoc/>
    function FilesIn(const ADirectory: string): TArray<string>;
    /// <inheritdoc/>
    procedure CopyFile(const ASource, ATarget: string);
    /// <inheritdoc/>
    procedure MoveFile(const ASource, ATarget: string);
    /// <inheritdoc/>
    procedure DeleteFile(const AFileName: string);
    /// <inheritdoc/>
    procedure DeleteDirectory(const ADirectory: string);
    /// <inheritdoc/>
    procedure ForceDirectories(const ADirectory: string);
    /// <inheritdoc/>
    function ReadText(const AFileName: string): string;
    /// <inheritdoc/>
    procedure WriteText(const AFileName, AText: string);
    /// <inheritdoc/>
    procedure AppendText(const AFileName, AText: string);
    /// <inheritdoc/>
    function CanWrite(const ADirectory: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.IOUtils;

procedure RaiseFileError(const AFileName: string);
begin
  raise EInOutError.Create(ExtractFileName(AFileName) + ': ' + SysErrorMessage(GetLastError));
end;

procedure MakeDirectory(const ADirectory: string);
begin
  if (ADirectory <> '') and not System.SysUtils.ForceDirectories(ADirectory) then
  begin
    RaiseFileError(ADirectory);
  end;
end;

{ TUpdateWindowsFiles }

function TUpdateWindowsFiles.FileExists(const AFileName: string): Boolean;
begin
  Result := System.SysUtils.FileExists(AFileName);
end;

function TUpdateWindowsFiles.DirectoryExists(const ADirectory: string): Boolean;
begin
  Result := System.SysUtils.DirectoryExists(ADirectory);
end;

function TUpdateWindowsFiles.FilesIn(const ADirectory: string): TArray<string>;
var
  mBase, mPath: string;
begin
  Result := nil;
  if not System.SysUtils.DirectoryExists(ADirectory) then
  begin
    Exit;
  end;
  mBase := IncludeTrailingPathDelimiter(ADirectory);
  for mPath in TDirectory.GetFiles(ADirectory, '*', TSearchOption.soAllDirectories) do
  begin
    Result := Result + [mPath.Substring(Length(mBase))];
  end;
end;

procedure TUpdateWindowsFiles.CopyFile(const ASource, ATarget: string);
begin
  MakeDirectory(ExtractFileDir(ATarget));
  if not Winapi.Windows.CopyFile(PChar(ASource), PChar(ATarget), False) then
  begin
    RaiseFileError(ATarget);
  end;
end;

procedure TUpdateWindowsFiles.MoveFile(const ASource, ATarget: string);
begin
  MakeDirectory(ExtractFileDir(ATarget));
  if not MoveFileEx(PChar(ASource), PChar(ATarget), MOVEFILE_REPLACE_EXISTING) then
  begin
    RaiseFileError(ASource);
  end;
end;

procedure TUpdateWindowsFiles.DeleteFile(const AFileName: string);
begin
  if System.SysUtils.FileExists(AFileName) and not System.SysUtils.DeleteFile(AFileName) then
  begin
    RaiseFileError(AFileName);
  end;
end;

procedure TUpdateWindowsFiles.DeleteDirectory(const ADirectory: string);
begin
  if System.SysUtils.DirectoryExists(ADirectory) then
  begin
    TDirectory.Delete(ADirectory, True);
  end;
end;

procedure TUpdateWindowsFiles.ForceDirectories(const ADirectory: string);
begin
  MakeDirectory(ADirectory);
end;

function TUpdateWindowsFiles.ReadText(const AFileName: string): string;
begin
  Result := '';
  if System.SysUtils.FileExists(AFileName) then
  begin
    Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  end;
end;

procedure TUpdateWindowsFiles.WriteText(const AFileName, AText: string);
var
  mEncoding: TEncoding;
  mTemp: string;
begin
  MakeDirectory(ExtractFileDir(AFileName));
  // Erst daneben schreiben, dann ersetzen: Das Plugin liest state.json, während sie entsteht.
  mTemp := AFileName + '.tmp';
  mEncoding := TUTF8Encoding.Create(False);
  try
    TFile.WriteAllText(mTemp, AText, mEncoding);
  finally
    mEncoding.Free;
  end;
  MoveFile(mTemp, AFileName);
end;

procedure TUpdateWindowsFiles.AppendText(const AFileName, AText: string);
var
  mEncoding: TEncoding;
begin
  MakeDirectory(ExtractFileDir(AFileName));
  mEncoding := TUTF8Encoding.Create(False);
  try
    TFile.AppendAllText(AFileName, AText, mEncoding);
  finally
    mEncoding.Free;
  end;
end;

function TUpdateWindowsFiles.CanWrite(const ADirectory: string): Boolean;
var
  mProbe: string;
  mHandle: THandle;
begin
  if not System.SysUtils.ForceDirectories(ADirectory) then
  begin
    Exit(False);
  end;
  mProbe := IncludeTrailingPathDelimiter(ADirectory) + 'atlas-write-test.tmp';
  mHandle := CreateFile(PChar(mProbe), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_FLAG_DELETE_ON_CLOSE, 0);
  Result := mHandle <> INVALID_HANDLE_VALUE;
  if Result then
  begin
    CloseHandle(mHandle);
  end;
end;

end.
