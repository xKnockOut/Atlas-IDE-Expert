/// <summary>Liest Dateien, ohne das atomare Ersetzen zu blockieren, und ersetzt Dateien atomar (Server und
/// Plugin).</summary>
/// <remarks>
/// Dateien lesen, ohne das atomare Ersetzen zu blockieren, und Dateien atomar
/// ersetzen (gemeinsam für Server und Plugin, TAtlasAtomicReplace; der Server
/// setzt es über Atlas.Windows.Documents.AtomicReplace in TAtomicFile ein).
/// Die RTL teilt beim Lesen nie FILE_SHARE_DELETE:
/// TFile.ReadAllBytes teilt nur Lesen, TFileStream mit fmShareDenyNone Lesen
/// und Schreiben. Solange jemand eine Datei so offen hat, kann ein anderer sie
/// nicht durch ihre neue Fassung ersetzen (settings.json, atlas.json, Units nach
/// dem Umbenennen, Index-Cache). Der Server trägt ReadAllBytes über
/// TWindowsSharedRead in TFileEncoding.Reader ein, das Plugin liest über
/// TAtlasTextFile.ReadAllBytes.
/// Fehler als Ausnahme der RTL (EFOpenError, EReadError) wie bei TFile.ReadAllBytes;
/// Beim Ersetzen bleibt, was der alten Datei gehört (TAtlasAtomicReplace.Keep):
/// Zugriffsrechte (DACL) und Besitzer, die Attribute Versteckt, System und
/// „nicht indizieren“, die Erstellungszeit und benannte Datenströme gehen auf
/// die Nachbardatei über, bevor sie an die Stelle der alten tritt. Eine neue
/// Datei bekäme sonst nur, was der Ordner vererbt. Eine schreibgeschützte Datei
/// und eine mit weiteren Namen (Hardlinks) meldet Keep dem Aufrufer: Die erste
/// bleibt unverändert, die zweite wird an Ort und Stelle geschrieben, weil das
/// Umbenennen die Namen trennte.
/// TryReadAllBytes meldet sie ohne Ausnahme. Wer mit fehlenden oder gesperrten
/// Dateien rechnet (Datendateien von Atlas während eines Builds), nimmt TryReadAllBytes:
/// In der IDE kostet jede Ausnahme Hunderte Millisekunden (exceptiondiag sammelt den Stapel).</remarks>
unit Atlas.WinBase.Files;

interface

uses
  System.SysUtils,
  System.Classes;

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
    /// <summary>Öffnet die Datei zum Lesen und teilt Lesen, Schreiben und Löschen, damit ihr Schreiber sie weiter
    /// öffnen und umbenennen kann (Logdateien). Freigeben schließt sie; nil, wenn sie fehlt oder gesperrt ist.
    /// </summary>
    class function OpenStream(const AFileName: string): TStream; static;
    /// <summary>Kennung der offenen Datei AStream (aus OpenStream) auf ihrem Datenträger und Zeit des letzten
    /// Schreibens (FILETIME als Zahl, nur zum Vergleichen); beides 0, wenn Windows nichts dazu sagt.</summary>
    class procedure Identify(AStream: TStream; out AFileId, AWritten: UInt64); static;
    /// <summary>Größe und Zeit des letzten Schreibens (wie Identify) von AFileName, ohne den Inhalt zu öffnen: Das
    /// stört auch ein Programm nicht, das die Datei ohne Freigabe öffnet. False, wenn Windows nichts dazu sagt.
    /// </summary>
    class function Look(const AFileName: string; out ASize: Int64; out AWritten: UInt64): Boolean; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wie eine vorhandene Zieldatei zu ersetzen ist (TAtlasAtomicReplace.Keep).</summary>
  TAtlasReplaceTarget = (
    /// <summary>Durch die Nachbardatei ersetzen.</summary>
    Replaceable,
    /// <summary>Hat weitere Namen (Hardlinks): an Ort und Stelle schreiben, damit sie zusammenbleiben.</summary>
    Linked,
    /// <summary>Schreibgeschützt: nicht schreiben.</summary>
    ReadOnly);
{$SCOPEDENUMS OFF}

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
    /// <summary>Vor dem Ersetzen: überträgt Zugriffsrechte, Besitzer, Attribute, Erstellungszeit und benannte
    /// Datenströme der vorhandenen ATarget auf die fertige Nachbardatei ASource (nach Kräften, ohne Ausnahme)
    /// und sagt, wie ATarget zu ersetzen ist. Ohne ATarget Replaceable; bei ReadOnly und Linked bleibt ASource
    /// unberührt.</summary>
    class function Keep(const ASource, ATarget: string): TAtlasReplaceTarget; static;
  end;

  /// <summary>Dateiversion aus den Versionsangaben einer Programmdatei.</summary>
  TAtlasFileVersion = record
  public
    /// <summary>Dateiversion von AFileName als „1.2.3.4“; leer ohne Datei oder ohne Versionsangaben.</summary>
    class function Read(const AFileName: string): string; static;
  end;

implementation

uses
  Winapi.Windows,
  System.RTLConsts;

function OpenShared(const AFileName: string): THandle;
begin
  Result := CreateFile(PChar(AFileName), GENERIC_READ, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,
    nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL or FILE_FLAG_SEQUENTIAL_SCAN, 0);
end;

type
  /// <summary>Lesender Strom über ein eigenes Handle.</summary>
  TSharedReadStream = class(THandleStream)
  public
    destructor Destroy; override;
  end;

destructor TSharedReadStream.Destroy;
begin
  CloseHandle(Handle);
  inherited Destroy;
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

const
  // Aus accctrl.h und winnt.h; eigene Deklarationen, unabhängig von der Delphi-Version.
  cFileObject = 1; // SE_FILE_OBJECT
  cOwnerInformation = $00000001;
  cDaclInformation = $00000004;
  cProtectedDaclInformation = $80000000;
  cUnprotectedDaclInformation = $20000000;
  cDaclProtected = $1000; // SE_DACL_PROTECTED
  cFindStreamInfoStandard = 0;
  // Hauptstrom der Datei in der Liste von FindFirstStreamW.
  cMainStream = '::$DATA';
  // Größere benannte Ströme bleiben aus (üblich sind wenige Bytes, etwa Zone.Identifier).
  cMaxStreamBytes = 1024 * 1024;
  // Attribute, die der Datei gehören und nicht aus dem Schreiben entstehen. Archiv bleibt, wie Windows es an der
  // neuen Datei setzt: Sie ist geändert.
  cKeptAttributes = FILE_ATTRIBUTE_HIDDEN or FILE_ATTRIBUTE_SYSTEM or FILE_ATTRIBUTE_NOT_CONTENT_INDEXED;

type
  /// <summary>WIN32_FIND_STREAM_DATA.</summary>
  TFindStreamData = record
    StreamSize: Int64;
    StreamName: array[0..MAX_PATH + 35] of WideChar;
  end;

function NamedSecurityInfo(AName: PWideChar; AObjectType, AInformation: DWORD; AOwner, AGroup, ADacl,
  ASacl: PPointer; var ADescriptor: Pointer): DWORD; stdcall; external advapi32 name 'GetNamedSecurityInfoW';
function SetNamedSecurity(AName: PWideChar; AObjectType, AInformation: DWORD; AOwner, AGroup, ADacl,
  ASacl: Pointer): DWORD; stdcall; external advapi32 name 'SetNamedSecurityInfoW';
function DescriptorControl(ADescriptor: Pointer; var AControl: Word; var ARevision: DWORD): BOOL; stdcall;
  external advapi32 name 'GetSecurityDescriptorControl';
function FindFirstStream(AFileName: PWideChar; AInfoLevel: DWORD; AData: Pointer; AFlags: DWORD): THandle; stdcall;
  external kernel32 name 'FindFirstStreamW';
function FindNextStream(AFind: THandle; AData: Pointer): BOOL; stdcall; external kernel32 name 'FindNextStreamW';

/// <summary>Zugriffsrechte (DACL, mit oder ohne Vererbung wie bei ATarget) und Besitzer von ATarget auf ASource.
/// Den Besitzer setzt Windows nur, wenn der Benutzer das darf; sonst bleibt der Schreiber Besitzer.</summary>
procedure CopySecurity(const ASource, ATarget: string);
var
  mDescriptor, mOwner, mDacl: Pointer;
  mControl: Word;
  mRevision, mInformation: DWORD;
begin
  mDescriptor := nil;
  mOwner := nil;
  mDacl := nil;
  if NamedSecurityInfo(PChar(ATarget), cFileObject, cOwnerInformation or cDaclInformation, @mOwner, nil, @mDacl, nil,
    mDescriptor) <> ERROR_SUCCESS then
  begin
    Exit;
  end;
  try
    if mDacl <> nil then
    begin
      mControl := 0;
      mRevision := 0;
      mInformation := cDaclInformation or cUnprotectedDaclInformation;
      if DescriptorControl(mDescriptor, mControl, mRevision) and ((mControl and cDaclProtected) <> 0) then
      begin
        mInformation := cDaclInformation or cProtectedDaclInformation;
      end;
      SetNamedSecurity(PChar(ASource), cFileObject, mInformation, nil, nil, mDacl, nil);
    end;
    if mOwner <> nil then
    begin
      SetNamedSecurity(PChar(ASource), cFileObject, cOwnerInformation, mOwner, nil, nil, nil);
    end;
  finally
    LocalFree(HLOCAL(mDescriptor));
  end;
end;

/// <summary>Schreibt ABytes in den Strom AName (Datei:Strom:$DATA); False, wenn es nicht ging.</summary>
function WriteStream(const AName: string; const ABytes: TBytes): Boolean;
var
  mHandle: THandle;
  mWritten: DWORD;
begin
  mHandle := CreateFile(PChar(AName), GENERIC_WRITE, 0, nil, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    Exit(False);
  end;
  try
    mWritten := 0;
    Result := (Length(ABytes) = 0) or
      (WriteFile(mHandle, ABytes[0], Length(ABytes), mWritten, nil) and (Integer(mWritten) = Length(ABytes)));
  finally
    CloseHandle(mHandle);
  end;
end;

/// <summary>Benannte Datenströme von ATarget (etwa Zone.Identifier) auf ASource; ohne NTFS gibt es keine.
/// </summary>
procedure CopyStreams(const ASource, ATarget: string);
var
  mFind: THandle;
  mData: TFindStreamData;
  mName: string;
  mBytes: TBytes;
begin
  FillChar(mData, SizeOf(mData), 0);
  mFind := FindFirstStream(PChar(ATarget), cFindStreamInfoStandard, @mData, 0);
  if mFind = INVALID_HANDLE_VALUE then
  begin
    Exit;
  end;
  try
    repeat
      // Name mit Doppelpunkt vorn und Art hinten: ':Zone.Identifier:$DATA'.
      mName := mData.StreamName;
      if (mName <> '') and not SameText(mName, cMainStream) and (mData.StreamSize <= cMaxStreamBytes) and
        TAtlasSharedRead.TryReadAllBytes(ATarget + mName, mBytes) then
      begin
        WriteStream(ASource + mName, mBytes);
      end;
    until not FindNextStream(mFind, @mData);
  finally
    Winapi.Windows.FindClose(mFind);
  end;
end;

/// <summary>Zahl der Namen und Erstellungszeit von AFileName; False, wenn sie sich nicht öffnen lässt.</summary>
function FileFacts(const AFileName: string; out ALinks: DWORD; out ACreated: TFileTime): Boolean;
var
  mHandle: THandle;
  mInfo: TByHandleFileInformation;
begin
  ALinks := 1;
  ACreated := Default(TFileTime);
  // Ohne Zugriffsrecht auf den Inhalt: Es geht nur um die Angaben zur Datei.
  mHandle := CreateFile(PChar(AFileName), 0, FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil,
    OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    Exit(False);
  end;
  try
    Result := GetFileInformationByHandle(mHandle, mInfo);
    if Result then
    begin
      ALinks := mInfo.nNumberOfLinks;
      ACreated := mInfo.ftCreationTime;
    end;
  finally
    CloseHandle(mHandle);
  end;
end;

/// <summary>Setzt die Erstellungszeit von AFileName; die übrigen Zeiten bleiben.</summary>
procedure SetCreated(const AFileName: string; const ACreated: TFileTime);
var
  mHandle: THandle;
begin
  mHandle := CreateFile(PChar(AFileName), FILE_WRITE_ATTRIBUTES,
    FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE, nil, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0);
  if mHandle = INVALID_HANDLE_VALUE then
  begin
    Exit;
  end;
  try
    SetFileTime(mHandle, @ACreated, nil, nil);
  finally
    CloseHandle(mHandle);
  end;
end;

{ TAtlasAtomicReplace }

class function TAtlasAtomicReplace.Keep(const ASource, ATarget: string): TAtlasReplaceTarget;
var
  mAttributes, mOwn, mLinks: DWORD;
  mCreated: TFileTime;
  mKnown: Boolean;
begin
  Result := TAtlasReplaceTarget.Replaceable;
  mAttributes := GetFileAttributes(PChar(ATarget));
  if mAttributes = INVALID_FILE_ATTRIBUTES then
  begin
    Exit;
  end;
  if (mAttributes and FILE_ATTRIBUTE_READONLY) <> 0 then
  begin
    Exit(TAtlasReplaceTarget.ReadOnly);
  end;
  mKnown := FileFacts(ATarget, mLinks, mCreated);
  if mKnown and (mLinks > 1) then
  begin
    Exit(TAtlasReplaceTarget.Linked);
  end;
  // Ströme zuerst: Jeder neue Strom ändert die Datei. Die Attribute zuletzt: Versteckte und Systemdateien
  // lassen sich mit CREATE_ALWAYS nicht mehr anlegen.
  CopyStreams(ASource, ATarget);
  CopySecurity(ASource, ATarget);
  if mKnown then
  begin
    SetCreated(ASource, mCreated);
  end;
  if (mAttributes and cKeptAttributes) <> 0 then
  begin
    mOwn := GetFileAttributes(PChar(ASource));
    if mOwn <> INVALID_FILE_ATTRIBUTES then
    begin
      SetFileAttributes(PChar(ASource), mOwn or (mAttributes and cKeptAttributes));
    end;
  end;
end;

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

{ TAtlasFileVersion }

class function TAtlasFileVersion.Read(const AFileName: string): string;
var
  mHandle, mSize, mLength_: Cardinal;
  mBuffer: TBytes;
  mInfo: PVSFixedFileInfo;
begin
  Result := '';
  mSize := GetFileVersionInfoSize(PChar(AFileName), mHandle);
  if mSize = 0 then
  begin
    Exit;
  end;
  SetLength(mBuffer, mSize);
  if not GetFileVersionInfo(PChar(AFileName), 0, mSize, @mBuffer[0]) then
  begin
    Exit;
  end;
  if not VerQueryValue(@mBuffer[0], '\', Pointer(mInfo), mLength_) or (mLength_ = 0) then
  begin
    Exit;
  end;
  Result := Format('%d.%d.%d.%d', [HiWord(mInfo.dwFileVersionMS), LoWord(mInfo.dwFileVersionMS),
    HiWord(mInfo.dwFileVersionLS), LoWord(mInfo.dwFileVersionLS)]);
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

class function TAtlasSharedRead.OpenStream(const AFileName: string): TStream;
var
  mHandle: THandle;
begin
  Result := nil;
  mHandle := OpenShared(AFileName);
  if mHandle <> INVALID_HANDLE_VALUE then
  begin
    Result := TSharedReadStream.Create(mHandle);
  end;
end;

/// <summary>Eine Zahl aus ihren beiden Hälften, wie Windows sie liefert.</summary>
function Combined(AHigh, ALow: DWORD): UInt64;
const
  cHighShift = 32;
begin
  Result := (UInt64(AHigh) shl cHighShift) or ALow;
end;

class procedure TAtlasSharedRead.Identify(AStream: TStream; out AFileId, AWritten: UInt64);
var
  mInfo: TByHandleFileInformation;
begin
  AFileId := 0;
  AWritten := 0;
  if (AStream is THandleStream) and GetFileInformationByHandle(THandleStream(AStream).Handle, mInfo) then
  begin
    AFileId := Combined(mInfo.nFileIndexHigh, mInfo.nFileIndexLow);
    AWritten := Combined(mInfo.ftLastWriteTime.dwHighDateTime, mInfo.ftLastWriteTime.dwLowDateTime);
  end;
end;

class function TAtlasSharedRead.Look(const AFileName: string; out ASize: Int64; out AWritten: UInt64): Boolean;
var
  mData: TWin32FileAttributeData;
begin
  ASize := 0;
  AWritten := 0;
  Result := GetFileAttributesEx(PChar(AFileName), GetFileExInfoStandard, @mData) and
    (mData.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0);
  if Result then
  begin
    ASize := Int64(Combined(mData.nFileSizeHigh, mData.nFileSizeLow));
    AWritten := Combined(mData.ftLastWriteTime.dwHighDateTime, mData.ftLastWriteTime.dwLowDateTime);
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
