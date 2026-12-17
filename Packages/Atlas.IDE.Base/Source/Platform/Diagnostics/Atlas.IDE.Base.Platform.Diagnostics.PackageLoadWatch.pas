/// <summary>Hört beim Start der IDE auf das Laden von Packages, ohne Open Tools API.</summary>
/// <remarks>
/// Hört beim Start der IDE auf das Laden von Packages (#516), ohne Open Tools API: Windows ruft die Funktion, die
/// LdrRegisterDllNotification anmeldet, nach jedem geladenen Modul auf (die Initialisierung des Moduls ist dann schon
/// gelaufen). Atlas merkt sich nur Dateiname und Zeitpunkt der .bpl-Dateien; ausgewertet wird später im Hauptthread
/// (Atlas.Plugin.Diagnostics.PackageLoads).
/// - Der Aufruf kommt unter der Sperre des Laders und aus jedem Thread: Er legt nur in einen festen Speicher ab, ohne
///   Zuweisungen, Sperren oder Protokoll.
/// - Fehlt die Funktion (andere Windows-Version) oder lehnt sie die Anmeldung ab, bleibt die Liste leer.
/// - Was vor der Anmeldung geladen war, kennt Atlas nur nach Name und Dateigröße (Earlier) und der Zeit vom
///   Prozessstart bis zur Anmeldung (BeforeMs).
/// - Stop meldet wieder ab; vor dem Entladen von Atlas muss es gelaufen sein.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.PackageLoadWatch;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.PackageLoads;

type
  TAtlasPackageLoadWatch = class
  public
    /// <summary>Beginnt zu hören und liest die schon geladenen Module; ein zweiter Aufruf tut nichts.</summary>
    class procedure Start;
    /// <summary>Meldet ab; die gemerkten Zeitpunkte bleiben bis zum nächsten Start.</summary>
    class procedure Stop;
    /// <summary>True, solange die Benachrichtigung von Windows angemeldet ist.</summary>
    class function Active: Boolean; static;
    /// <summary>Geladene Packages seit Start, in der Reihenfolge des Ladens (Zeit: TAtlasWatchdog.Timestamp).</summary>
    class function Events: TArray<TAtlasPackageLoadEvent>; static;
    /// <summary>Module, die schon vor Start geladen waren.</summary>
    class function Earlier: TArray<TAtlasEarlierModule>; static;
    /// <summary>Zeit vom Start des Prozesses bis zu Start in ms; 0, wenn Windows sie nicht nennt.</summary>
    class function BeforeMs: Int64; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.PsAPI,
  System.Math,
  System.SyncObjs,
  Atlas.IDE.Base.Platform.Diagnostics.Watchdog;

const
  cReasonLoaded = 1;
  cExtension = '.bpl';
  // Platz für die Packages einer Sitzung und für Dateinamen bis 127 Zeichen.
  cMaxSlots = 1024;
  cNameLength = 128;
  // Module, die Atlas beim Start liest; FILETIME zählt 100-ns-Schritte, das obere Wort liegt 32 Bit höher.
  cMaxModules = 1024;
  cFileTimeTicksPerMs = 10000;
  cHighWordShift = 32;

type
  TUnicodeStr = record
    Length: Word;
    MaximumLength: Word;
    Buffer: PWideChar;
  end;
  PUnicodeStr = ^TUnicodeStr;

  TLdrLoaded = record
    Flags: ULONG;
    FullDllName: PUnicodeStr;
    BaseDllName: PUnicodeStr;
    DllBase: Pointer;
    SizeOfImage: ULONG;
  end;
  PLdrLoaded = ^TLdrLoaded;

  TLdrRegister = function(AFlags: ULONG; ACallback: Pointer; AContext: Pointer; out ACookie: Pointer): Integer;
    stdcall;
  TLdrUnregister = function(ACookie: Pointer): Integer; stdcall;

  TLoadSlot = record
    Length: Integer;
    Name: array[0..cNameLength - 1] of WideChar;
    AtMs: Int64;
  end;

var
  GSlots: array[0..cMaxSlots - 1] of TLoadSlot;
  GCount: Integer;
  GCookie: Pointer;
  GEarlier: TArray<TAtlasEarlierModule>;
  GBeforeMs: Int64;
  GUnregister: TLdrUnregister;

/// <summary>Endet AName (AChars Zeichen) auf ".bpl", Groß- und Kleinschreibung egal?</summary>
function IsPackageName(AName: PWideChar; AChars: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := AChars > Length(cExtension);
  if not Result then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(cExtension) do
  begin
    if UpCase(AName[AChars - Length(cExtension) + mIndex - 1]) <> UpCase(cExtension[mIndex]) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Aufruf des Laders: nur ablegen, nichts zuweisen.</summary>
procedure LoadCallback(AReason: ULONG; AData: PLdrLoaded; AContext: Pointer); stdcall;
var
  mIndex, mChars: Integer;
begin
  if (AReason <> cReasonLoaded) or (AData = nil) or (AData.BaseDllName = nil) or (AData.BaseDllName.Buffer = nil) then
  begin
    Exit;
  end;
  mChars := AData.BaseDllName.Length div SizeOf(WideChar);
  if (mChars >= cNameLength) or not IsPackageName(AData.BaseDllName.Buffer, mChars) then
  begin
    Exit;
  end;
  mIndex := TInterlocked.Increment(GCount) - 1;
  if mIndex >= cMaxSlots then
  begin
    Exit;
  end;
  Move(AData.BaseDllName.Buffer^, GSlots[mIndex].Name[0], mChars * SizeOf(WideChar));
  GSlots[mIndex].Length := mChars;
  GSlots[mIndex].AtMs := TAtlasWatchdog.Timestamp;
end;

/// <summary>Größe der Datei AFileName; 0, wenn sie sich nicht lesen lässt.</summary>
function FileSizeOf(const AFileName: string): Int64;
var
  mData: TWin32FileAttributeData;
begin
  Result := 0;
  if GetFileAttributesEx(PChar(AFileName), GetFileExInfoStandard, @mData) then
  begin
    Result := (Int64(mData.nFileSizeHigh) shl cHighWordShift) or mData.nFileSizeLow;
  end;
end;

procedure ReadEarlier;
var
  mModules: array of HMODULE;
  mNeeded: Cardinal;
  mIndex: Integer;
  mPath: array[0..MAX_PATH] of Char;
  mModule: TAtlasEarlierModule;
begin
  GEarlier := nil;
  SetLength(mModules, cMaxModules);
  if not EnumProcessModules(GetCurrentProcess, @mModules[0], Length(mModules) * SizeOf(HMODULE), mNeeded) then
  begin
    Exit;
  end;
  for mIndex := 0 to Integer(mNeeded div SizeOf(HMODULE)) - 1 do
  begin
    if (mIndex < Length(mModules)) and (GetModuleFileName(mModules[mIndex], mPath, Length(mPath)) > 0) then
    begin
      mModule.Name := ExtractFileName(string(mPath));
      mModule.Size := FileSizeOf(string(mPath));
      mModule.IsPackage := SameText(ExtractFileExt(mModule.Name), cExtension);
      GEarlier := GEarlier + [mModule];
    end;
  end;
end;

procedure ReadBefore;
var
  mCreated, mExit, mKernel, mUser: TFileTime;
  mNow: TFileTime;
begin
  GBeforeMs := 0;
  if GetProcessTimes(GetCurrentProcess, mCreated, mExit, mKernel, mUser) then
  begin
    GetSystemTimeAsFileTime(mNow);
    // FILETIME zählt 100-ns-Schritte.
    GBeforeMs := Max(((Int64(mNow.dwHighDateTime) shl cHighWordShift or mNow.dwLowDateTime) -
      (Int64(mCreated.dwHighDateTime) shl cHighWordShift or mCreated.dwLowDateTime)) div cFileTimeTicksPerMs,
      Int64(0));
  end;
end;

{ TAtlasPackageLoadWatch }

class procedure TAtlasPackageLoadWatch.Start;
var
  mRegister: TLdrRegister;
  mNtdll: HMODULE;
begin
  if Active then
  begin
    Exit;
  end;
  GCount := 0;
  ReadEarlier;
  ReadBefore;
  mNtdll := GetModuleHandle('ntdll.dll');
  if mNtdll = 0 then
  begin
    Exit;
  end;
  mRegister := GetProcAddress(mNtdll, 'LdrRegisterDllNotification');
  GUnregister := GetProcAddress(mNtdll, 'LdrUnregisterDllNotification');
  if not Assigned(mRegister) or not Assigned(GUnregister) then
  begin
    GUnregister := nil;
    Exit;
  end;
  if mRegister(0, @LoadCallback, nil, GCookie) <> 0 then
  begin
    GCookie := nil;
  end;
end;

class procedure TAtlasPackageLoadWatch.Stop;
begin
  if Active then
  begin
    GUnregister(GCookie);
  end;
  GCookie := nil;
end;

class function TAtlasPackageLoadWatch.Active: Boolean;
begin
  Result := (GCookie <> nil) and Assigned(GUnregister);
end;

class function TAtlasPackageLoadWatch.Events: TArray<TAtlasPackageLoadEvent>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  mCount := Min(GCount, cMaxSlots);
  SetLength(Result, mCount);
  for mIndex := 0 to mCount - 1 do
  begin
    SetString(Result[mIndex].Name, PWideChar(@GSlots[mIndex].Name[0]), GSlots[mIndex].Length);
    Result[mIndex].AtMs := GSlots[mIndex].AtMs;
  end;
end;

class function TAtlasPackageLoadWatch.Earlier: TArray<TAtlasEarlierModule>;
begin
  Result := Copy(GEarlier);
end;

class function TAtlasPackageLoadWatch.BeforeMs: Int64;
begin
  Result := GBeforeMs;
end;

end.
