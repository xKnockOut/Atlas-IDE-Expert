unit Atlas.WinBase.Files;

// Dateien lesen, ohne das atomare Ersetzen zu blockieren, und Dateien atomar
// ersetzen (gemeinsam für Server und Plugin, TAtlasAtomicReplace; der Server
// setzt es über Atlas.Windows.Documents.AtomicReplace in TAtomicFile ein).
// Die RTL teilt beim Lesen nie FILE_SHARE_DELETE:
// TFile.ReadAllBytes teilt nur Lesen, TFileStream mit fmShareDenyNone Lesen
// und Schreiben. Solange jemand eine Datei so offen hat, kann ein anderer sie
// nicht durch ihre neue Fassung ersetzen (settings.json, atlas.json, Units nach
// dem Umbenennen, Index-Cache). Der Server trägt ReadAllBytes über
// TWindowsSharedRead in TFileEncoding.Reader ein, das Plugin liest über
// TAtlasTextFile.ReadAllBytes.
// Fehler als Ausnahme der RTL (EFOpenError, EReadError) wie bei TFile.ReadAllBytes;
// TryReadAllBytes meldet sie ohne Ausnahme. Wer mit fehlenden oder gesperrten
// Dateien rechnet (Datendateien von Atlas während eines Builds), nimmt TryReadAllBytes:
// In der IDE kostet jede Ausnahme Hunderte Millisekunden (exceptiondiag sammelt den Stapel).

interface

uses
  System.SysUtils;

type
  TAtlasSharedRead = record
  public
    /// <summary>Liest die ganze Datei und teilt Lesen, Schreiben und Löschen. Ersetzt ein anderer die Datei
    /// währenddessen, liest es den alten Stand zu Ende; wird sie an Ort und Stelle kürzer, das, was da ist.
    /// EFOpenError, wenn sie fehlt oder gesperrt ist; EReadError bei einem Lesefehler.</summary>
    class function ReadAllBytes(const AFileName: string): TBytes; static;
    /// <summary>Wie ReadAllBytes, aber ohne Ausnahme: False (ABytes leer), wenn die Datei fehlt, gesperrt oder
    /// nicht lesbar ist.</summary>
    class function TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean; static;
  end;

  /// <summary>
  /// Ersetzt eine Datei in einem Schritt durch eine vollständig geschriebene Nachbardatei (gemeinsam für Server
  /// und Plugin): mit POSIX-Semantik, wo Windows und das Dateisystem es können (Leser, die Löschen teilen, lesen
  /// den alten Stand zu Ende), sonst klassisch mit MoveFileEx.
  /// </summary>
  TAtlasAtomicReplace = record
  public const
    /// <summary>
    /// Netz, nicht die Behebung: Versuche, solange ein fremdes Programm die Zieldatei ohne FILE_SHARE_DELETE
    /// offen hält (Virenscanner, Sicherung, Synchronisation). Atlas selbst blockiert das Ersetzen nicht mehr.
    /// Danach scheitert das Schreiben, statt die Datei an Ort und Stelle zu überschreiben: Das hinterließ
    /// bei einem Abbruch eine halbe Datei und konnte Lesern einen halben Stand zeigen.
    /// </summary>
    cAttempts = 10;
    cWaitMs = 50;
  public
    /// <summary>Ein Versuch; False mit dem Fehlercode in AError.</summary>
    class function TryReplace(const ASource, ATarget: string; out AError: Cardinal): Boolean; static;
    /// <summary>Bis zu cAttempts Versuche im Abstand von cWaitMs; False mit dem letzten Fehlercode.</summary>
    class function Replace(const ASource, ATarget: string; out AError: Cardinal): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.RTLConsts;

function OpenShared(const AFileName: string): THandle;
begin
  Result := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
end;

/// <summary>Liest die offene Datei AHandle ganz; False (ABytes leer) bei einem Lesefehler. Schließt AHandle nicht.
/// </summary>
function ReadOpened(AHandle: THandle; out ABytes: TBytes): Boolean;
var
  mSize: Int64;
  mTotal, mCount: Integer;
begin
  ABytes := nil;
  Result := False;
  mSize := FileSeek(AHandle, Int64(0), 2);
  if (mSize < 0) or (mSize > MaxInt) or (FileSeek(AHandle, Int64(0), 0) <> 0) then
  begin
    Exit;
  end;
  SetLength(ABytes, Integer(mSize));
  mTotal := 0;
  while mTotal < Length(ABytes) do
  begin
    mCount := FileRead(AHandle, ABytes[mTotal], Length(ABytes) - mTotal);
    if mCount < 0 then
    begin
      ABytes := nil;
      Exit;
    end;
    // Kürzer geworden (jemand schreibt an Ort und Stelle): lesen, was da ist.
    if mCount = 0 then
    begin
      Break;
    end;
    Inc(mTotal, mCount);
  end;
  SetLength(ABytes, mTotal);
  Result := True;
end;

const
  // Aus winbase.h (Windows 10 1607 und neuer); Delphis Winapi.Windows kennt sie nicht.
  cFileRenameInfoEx = 22;
  cFILE_RENAME_FLAG_REPLACE_IF_EXISTS = $00000001;
  cFILE_RENAME_FLAG_POSIX_SEMANTICS = $00000002;

type
  /// <summary>FILE_RENAME_INFO mit Flags statt ReplaceIfExists, für FileRenameInfoEx.</summary>
  TFileRenameInfoEx = record
    Flags: DWORD;
    RootDirectory: THandle;
    FileNameLength: DWORD;
    FileName: array[0..0] of WideChar;
  end;
  PFileRenameInfoEx = ^TFileRenameInfoEx;

// Mit DWORD statt der Aufzählung aus Winapi.Windows, die FileRenameInfoEx nicht enthält.
function SetFileInformation(AFile: THandle; AInformationClass: DWORD; AInformation: Pointer;
  ASize: DWORD): BOOL; stdcall; external kernel32 name 'SetFileInformationByHandle';

/// <summary>
/// Benennt ASource in ATarget um und ersetzt es mit POSIX-Semantik: Wer ATarget offen hat (und Löschen teilt),
/// liest weiter den alten Stand; wer danach öffnet, bekommt den neuen. ASource muss im selben Ordner liegen.
/// Schreibt ASource vorher auf die Platte, wie MOVEFILE_WRITE_THROUGH beim klassischen Ersetzen; scheitert
/// das, ersetzt es trotzdem (wie früher, als nie geleert wurde). False mit AError, wenn es nicht ging.
/// </summary>
function PosixReplace(const ASource, ATarget: string; out AError: DWORD): Boolean;
var
  mHandle: THandle;
  mName: string;
  mSize: Integer;
  mInfo: PFileRenameInfoEx;
begin
  Result := False;
  mHandle := CreateFile(PChar(ASource), GENERIC_WRITE or _DELETE or SYNCHRONIZE,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    AError := GetLastError;
    Exit;
  end;
  try
    // Voller Pfad: Ein bloßer Name gilt hier relativ zum aktuellen Verzeichnis des Prozesses, nicht zum
    // Ordner der Datei (die Dateien landeten sonst im Arbeitsverzeichnis von bds.exe bzw. der Tests).
    mName := ExpandFileName(ATarget);
    mSize := SizeOf(TFileRenameInfoEx) + Length(mName) * SizeOf(WideChar);
    GetMem(mInfo, mSize);
    try
      FillChar(mInfo^, mSize, 0);
      mInfo^.Flags := cFILE_RENAME_FLAG_REPLACE_IF_EXISTS or cFILE_RENAME_FLAG_POSIX_SEMANTICS;
      mInfo^.RootDirectory := 0;
      mInfo^.FileNameLength := Length(mName) * SizeOf(WideChar);
      Move(PChar(mName)^, mInfo^.FileName, Length(mName) * SizeOf(WideChar));
      FlushFileBuffers(mHandle);
      Result := SetFileInformation(mHandle, cFileRenameInfoEx, mInfo, mSize);
      if not Result then
      begin
        AError := GetLastError;
      end;
    finally
      FreeMem(mInfo);
    end;
  finally
    CloseHandle(mHandle);
  end;
end;

/// <summary>Windows oder das Dateisystem kennen das POSIX-Ersetzen nicht (vor Windows 10 1607, FAT, manche
/// Netzlaufwerke).</summary>
function PosixUnsupported(AError: DWORD): Boolean;
begin
  Result := (AError = ERROR_INVALID_PARAMETER) or (AError = ERROR_NOT_SUPPORTED) or
    (AError = ERROR_INVALID_FUNCTION);
end;

{ TAtlasAtomicReplace }

class function TAtlasAtomicReplace.TryReplace(const ASource, ATarget: string; out AError: Cardinal): Boolean;
begin
  Result := PosixReplace(ASource, ATarget, AError);
  if Result or not PosixUnsupported(AError) then
  begin
    Exit;
  end;
  // Klassisch ersetzen: gelingt nur, solange niemand die Zieldatei offen hat.
  Result := MoveFileEx(PChar(ASource), PChar(ATarget), MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH);
  if not Result then
  begin
    AError := GetLastError;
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
    // Netz (siehe cAttempts).
    Inc(mAttempt);
    Sleep(cWaitMs);
    Result := TryReplace(ASource, ATarget, AError);
  end;
end;

class function TAtlasSharedRead.ReadAllBytes(const AFileName: string): TBytes;
var
  mHandle: THandle;
  mRead: Boolean;
begin
  mHandle := OpenShared(AFileName);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    raise EFOpenError.CreateResFmt(@SFOpenErrorEx, [ExpandFileName(AFileName), SysErrorMessage(GetLastError)]);
  end;
  try
    mRead := ReadOpened(mHandle, Result);
  finally
    CloseHandle(mHandle);
  end;
  if not mRead then
  begin
    raise EReadError.CreateRes(@SReadError);
  end;
end;

class function TAtlasSharedRead.TryReadAllBytes(const AFileName: string; out ABytes: TBytes): Boolean;
var
  mHandle: THandle;
begin
  ABytes := nil;
  mHandle := OpenShared(AFileName);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    Exit(False);
  end;
  try
    Result := ReadOpened(mHandle, ABytes);
  finally
    CloseHandle(mHandle);
  end;
end;

end.
