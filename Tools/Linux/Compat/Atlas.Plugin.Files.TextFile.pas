{$mode delphi}{$H+}
{$modeswitch unicodestrings}{$modeswitch advancedrecords}
unit Atlas.Plugin.Files.TextFile;

// Ersatz für Atlas.Plugin.Files.TextFile im Linux-Bau der Tests. Die echte Unit
// ersetzt Dateien über die Windows-API und fällt bei Convert-ForFpc.py heraus.
// Hier nur die Teile, die plattformunabhängige Units brauchen
// (Atlas.Plugin.Files.DataFile): Lesen, atomar Ersetzen und Umbenennen mit
// Ersetzen. rename(2) ersetzt unter Linux in einem Schritt wie MoveFileEx mit
// MOVEFILE_REPLACE_EXISTING unter Windows.

interface

uses
  SysUtils,
  Classes,
  Atlas.Plugin.Files.Contract;

type
  /// <summary>Aliase wie in der echten Unit; die Deklarationen stehen in Atlas.Plugin.Files.Contract.</summary>
  TAtlasTextEncoding = Atlas.Plugin.Files.Contract.TAtlasTextEncoding;
  TAtlasTextFileContent = Atlas.Plugin.Files.Contract.TAtlasTextFileContent;
  EAtlasTextFileError = Atlas.Plugin.Files.Contract.EAtlasTextFileError;

  TAtlasTextFile = class
  public
    /// <summary>Alle Bytes von AFileName; EFOpenError, wenn die Datei fehlt.</summary>
    class function ReadAllBytes(const AFileName: string): TBytes; static;
    /// <summary>Wie ReadAllBytes ohne Ausnahme nach außen: False, wenn die Datei fehlt oder nicht lesbar ist.
    /// </summary>
    class function TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean; static;
    /// <summary>Ersetzt AFileName atomar durch ABytes: erst daneben schreiben, dann umbenennen.</summary>
    class procedure Replace(const AFileName: string; const ABytes: TBytes); static;
    /// <summary>Benennt ASource in ATarget um und ersetzt eine vorhandene ATarget in einem Schritt.</summary>
    class function MoveReplacing(const ASource, ATarget: string): Boolean; static;
    /// <summary>Text von AFileName als UTF-8 (BOM weg, AHasBom meldet ihn); '' ohne Datei (auch bei leerem Namen).
    /// </summary>
    class function LoadIfExists(const AFileName: string; out AHasBom: Boolean): string; static;
    /// <summary>Wie in der echten Unit: Dateifehler oder EAtlasTextFileError.</summary>
    class function IsReadError(AE: Exception): Boolean; static;
  end;

implementation

uses
  Atlas.Text.Files;

class function TAtlasTextFile.IsReadError(AE: Exception): Boolean;
begin
  Result := TTextFiles.IsFileError(AE) or (AE is EAtlasTextFileError);
end;

class function TAtlasTextFile.LoadIfExists(const AFileName: string; out AHasBom: Boolean): string;
const
  cBom: array[0..2] of Byte = ($EF, $BB, $BF);
var
  mBytes: TBytes;
begin
  Result := '';
  AHasBom := False;
  if (AFileName = '') or not FileExists(AFileName) then
  begin
    Exit;
  end;
  mBytes := ReadAllBytes(AFileName);
  AHasBom := (Length(mBytes) >= Length(cBom)) and (mBytes[0] = cBom[0]) and (mBytes[1] = cBom[1]) and
    (mBytes[2] = cBom[2]);
  if AHasBom then
  begin
    Result := TEncoding.UTF8.GetString(mBytes, Length(cBom), Length(mBytes) - Length(cBom));
  end
  else
  begin
    Result := TEncoding.UTF8.GetString(mBytes);
  end;
end;

class function TAtlasTextFile.ReadAllBytes(const AFileName: string): TBytes;
var
  mStream: TFileStream;
begin
  Result := nil;
  mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
  try
    SetLength(Result, mStream.Size);
    if Length(Result) > 0 then
    begin
      mStream.ReadBuffer(Result[0], Length(Result));
    end;
  finally
    mStream.Free;
  end;
end;

class function TAtlasTextFile.TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  Result := FileExists(AFileName);
  if not Result then
  begin
    Exit;
  end;
  try
    ABytes := ReadAllBytes(AFileName);
  except
    // Nur im Linux-Bau der Tests: Die echte Unit liest ohne Ausnahme (TAtlasSharedRead.TryReadAllBytes).
    on EStreamError do
    begin
      ABytes := nil;
      Result := False;
    end;
  end;
end;

class procedure TAtlasTextFile.Replace(const AFileName: string; const ABytes: TBytes);
var
  mTemporary: string;
  mStream: TFileStream;
begin
  mTemporary := AFileName + '.~neu';
  mStream := TFileStream.Create(mTemporary, fmCreate);
  try
    if Length(ABytes) > 0 then
    begin
      mStream.WriteBuffer(ABytes[0], Length(ABytes));
    end;
  finally
    mStream.Free;
  end;
  if not RenameFile(mTemporary, AFileName) then
  begin
    DeleteFile(mTemporary);
    raise EAtlasTextFileError.Create('Datei lässt sich nicht ersetzen');
  end;
end;

class function TAtlasTextFile.MoveReplacing(const ASource, ATarget: string): Boolean;
begin
  Result := RenameFile(ASource, ATarget);
end;

end.
