{$mode delphi}{$H+}
{$modeswitch unicodestrings}{$modeswitch advancedrecords}
unit Atlas.WinBase.Files;

// Ersatz für Atlas.WinBase.Files im Linux-Bau der Tests. Die echte Unit liest und ersetzt Dateien über die
// Windows-API und fällt bei Convert-ForFpc.py heraus; mit diesem Ersatz übersetzt die echte
// Atlas.Plugin.Files.TextFile (Dekodieren, Laden, Speichern) auch unter FPC.
// Lesen: Unter Linux sperrt Lesen das Ersetzen nie. Ersetzen: rename(2) ersetzt das Ziel in einem Schritt wie
// MoveFileEx mit MOVEFILE_REPLACE_EXISTING unter Windows. Keep wie TLinuxAtomicReplace.Keep
// (Atlas.Linux.Documents.AtomicReplace): schreibgeschützt, weitere Namen, Besitzer und Modus.

interface

uses
  SysUtils;

type
  TAtlasSharedRead = record
  public
    /// <summary>Die ganze Datei; EFOpenError, wenn sie fehlt, EReadError bei einem Lesefehler.</summary>
    class function ReadAllBytes(const AFileName: string): TBytes; static;
    /// <summary>Wie ReadAllBytes ohne Ausnahme: False (ABytes leer), wenn die Datei fehlt oder nicht lesbar ist.
    /// </summary>
    class function TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean; static;
  end;

{$SCOPEDENUMS ON}
  TAtlasReplaceTarget = (Replaceable, Linked, ReadOnly);
{$SCOPEDENUMS OFF}

  TAtlasAtomicReplace = record
  public const
    cAttempts = 10;
    cWaitMs = 50;
  public
    /// <summary>Ein Versuch; False mit errno in AError.</summary>
    class function TryReplace(const ASource, ATarget: string; out AError: Cardinal): Boolean; static;
    /// <summary>Bis zu cAttempts Versuche im Abstand von cWaitMs.</summary>
    class function Replace(const ASource, ATarget: string; out AError: Cardinal): Boolean; static;
    /// <summary>Besitzer und Modus der vorhandenen ATarget auf ASource; sagt, wie ATarget zu ersetzen ist.</summary>
    class function Keep(const ASource, ATarget: string): TAtlasReplaceTarget; static;
  end;

  TAtlasFileVersion = record
  public
    /// <summary>Unter Linux ohne Versionsangaben: immer leer.</summary>
    class function Read(const AFileName: string): string; static;
  end;

implementation

uses
  Classes,
  BaseUnix;

const
  // Schreibrecht für Besitzer, Gruppe oder andere (oktal 222).
  cAnyWriteBit = $92;
  // Rechte samt setuid, setgid und Sticky-Bit (oktal 7777).
  cModeBits = $FFF;
  // "Nicht ändern" für chown.
  cKeepOwner = High(Cardinal);

class function TAtlasSharedRead.ReadAllBytes(const AFileName: string): TBytes;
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

class function TAtlasSharedRead.TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean;
begin
  ABytes := nil;
  try
    ABytes := ReadAllBytes(AFileName);
    Result := True;
  except
    on EStreamError do
    begin
      ABytes := nil;
      Result := False;
    end;
  end;
end;

class function TAtlasAtomicReplace.TryReplace(const ASource, ATarget: string; out AError: Cardinal): Boolean;
begin
  Result := fpRename(UTF8String(ASource), UTF8String(ATarget)) = 0;
  if Result then
  begin
    AError := 0;
  end
  else
  begin
    AError := Cardinal(fpGetErrno);
  end;
end;

class function TAtlasAtomicReplace.Replace(const ASource, ATarget: string; out AError: Cardinal): Boolean;
var
  mAttempt: Integer;
begin
  mAttempt := 1;
  Result := TryReplace(ASource, ATarget, AError);
  while not Result and (mAttempt < cAttempts) do
  begin
    Inc(mAttempt);
    Sleep(cWaitMs);
    Result := TryReplace(ASource, ATarget, AError);
  end;
end;

class function TAtlasAtomicReplace.Keep(const ASource, ATarget: string): TAtlasReplaceTarget;
var
  mSource, mTarget: UTF8String;
  mInfo: Stat;
begin
  Result := TAtlasReplaceTarget.Replaceable;
  mSource := UTF8String(ASource);
  mTarget := UTF8String(ATarget);
  if fpStat(PAnsiChar(mTarget), mInfo) <> 0 then
  begin
    Exit;
  end;
  if ((mInfo.st_mode and cAnyWriteBit) = 0) or (fpAccess(PAnsiChar(mTarget), W_OK) <> 0) then
  begin
    Exit(TAtlasReplaceTarget.ReadOnly);
  end;
  if mInfo.st_nlink > 1 then
  begin
    Exit(TAtlasReplaceTarget.Linked);
  end;
  if fpChown(PAnsiChar(mSource), mInfo.st_uid, mInfo.st_gid) <> 0 then
  begin
    fpChown(PAnsiChar(mSource), cKeepOwner, mInfo.st_gid);
  end;
  fpChmod(PAnsiChar(mSource), mInfo.st_mode and cModeBits);
end;

class function TAtlasFileVersion.Read(const AFileName: string): string;
begin
  Result := '';
end;

end.
