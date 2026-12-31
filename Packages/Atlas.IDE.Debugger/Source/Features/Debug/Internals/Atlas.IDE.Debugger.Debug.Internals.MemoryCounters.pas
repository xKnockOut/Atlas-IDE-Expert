/// <summary>Speicherwerte eines fremden Prozesses für den Speicherverlauf (#858), dünner Adapter auf
/// Windows.</summary>
/// <remarks>
/// Privater Speicher und Arbeitssatz (GetProcessMemoryInfo), Handles (GetProcessHandleCount), GDI- und USER-Objekte
/// (GetGuiResources). Geöffnet wird mit PROCESS_QUERY_INFORMATION und PROCESS_VM_READ (verlangt GetProcessMemoryInfo
/// vor Windows 8.1), sonst mit PROCESS_QUERY_LIMITED_INFORMATION; Atlas liest nichts aus dem Speicher des Prozesses.
/// Jeder Aufruf dauert wenige Mikrosekunden, deshalb misst der Zeitgeber im Hauptthread. Grenze: Die IDE ist ein
/// 32-Bit-Prozess. Werte über 4 GB eines 64-Bit-Programms liefert Windows ihr gekappt.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.MemoryCounters;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Memory;

type
  /// <summary>Speicherwerte eines geöffneten Prozesses.</summary>
  TAtlasMemoryCounters = class(TInterfacedObject, IAtlasMemoryCounters)
  private
    FProcess: THandle;
    FLastError: Cardinal;
  public
    /// <summary>Schließt den Prozess.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Open(AProcessId: Cardinal): Boolean;
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function Read(out AValues: TAtlasMemoryValues): Boolean;
    /// <inheritdoc/>
    function IsOpen: Boolean;
    /// <inheritdoc/>
    function LastError: Cardinal;
  end;

implementation

uses
  Winapi.Windows;

const
  // Fehlen in Delphis Winapi.Windows bzw. Winapi.PsAPI nicht überall in derselben Form; selbst deklariert.
  cProcessQueryLimitedInformation = $1000;
  cGrGdiObjects = 0;
  cGrUserObjects = 1;

type
  /// <summary>PROCESS_MEMORY_COUNTERS_EX: PrivateUsage gibt es nur in der erweiterten Form.</summary>
  TProcessMemoryCountersEx = record
    Cb: DWORD;
    PageFaultCount: DWORD;
    PeakWorkingSetSize: SIZE_T;
    WorkingSetSize: SIZE_T;
    QuotaPeakPagedPoolUsage: SIZE_T;
    QuotaPagedPoolUsage: SIZE_T;
    QuotaPeakNonPagedPoolUsage: SIZE_T;
    QuotaNonPagedPoolUsage: SIZE_T;
    PagefileUsage: SIZE_T;
    PeakPagefileUsage: SIZE_T;
    PrivateUsage: SIZE_T;
  end;

/// <summary>Speicherwerte von AProcess nach ACounters (ASize Bytes).</summary>
function AtlasGetProcessMemoryInfo(AProcess: THandle; var ACounters: TProcessMemoryCountersEx;
  ASize: DWORD): BOOL; stdcall; external kernel32 name 'K32GetProcessMemoryInfo';

/// <summary>Anzahl der offenen Handles von AProcess.</summary>
function AtlasGetProcessHandleCount(AProcess: THandle; var ACount: DWORD): BOOL; stdcall;
  external kernel32 name 'GetProcessHandleCount';

/// <summary>Anzahl der GDI- (AFlags 0) bzw. USER-Objekte (AFlags 1) von AProcess.</summary>
function AtlasGetGuiResources(AProcess: THandle; AFlags: DWORD): DWORD; stdcall;
  external user32 name 'GetGuiResources';

{ TAtlasMemoryCounters }

destructor TAtlasMemoryCounters.Destroy;
begin
  Close;
  inherited Destroy;
end;

function TAtlasMemoryCounters.Open(AProcessId: Cardinal): Boolean;
begin
  Close;
  FLastError := 0;
  FProcess := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, AProcessId);
  if FProcess = 0 then
  begin
    FProcess := OpenProcess(cProcessQueryLimitedInformation, False, AProcessId);
  end;
  if FProcess = 0 then
  begin
    FLastError := GetLastError;
    Exit(False);
  end;
  Result := True;
end;

procedure TAtlasMemoryCounters.Close;
begin
  if FProcess <> 0 then
  begin
    CloseHandle(FProcess);
  end;
  FProcess := 0;
end;

function TAtlasMemoryCounters.Read(out AValues: TAtlasMemoryValues): Boolean;
var
  mCounters: TProcessMemoryCountersEx;
  mHandles: DWORD;
  mExit: DWORD;
begin
  AValues := Default(TAtlasMemoryValues);
  if FProcess = 0 then
  begin
    Exit(False);
  end;
  // Beendet: Die Werte eines toten Prozesses wären 0 und verfälschten den Verlauf.
  if GetExitCodeProcess(FProcess, mExit) and (mExit <> STILL_ACTIVE) then
  begin
    Exit(False);
  end;
  mCounters := Default(TProcessMemoryCountersEx);
  mCounters.Cb := SizeOf(mCounters);
  if not AtlasGetProcessMemoryInfo(FProcess, mCounters, SizeOf(mCounters)) then
  begin
    FLastError := GetLastError;
    Exit(False);
  end;
  AValues[TAtlasMemorySeries.PrivateBytes] := mCounters.PrivateUsage;
  AValues[TAtlasMemorySeries.WorkingSet] := mCounters.WorkingSetSize;
  mHandles := 0;
  if AtlasGetProcessHandleCount(FProcess, mHandles) then
  begin
    AValues[TAtlasMemorySeries.Handles] := mHandles;
  end;
  AValues[TAtlasMemorySeries.GdiObjects] := AtlasGetGuiResources(FProcess, cGrGdiObjects);
  AValues[TAtlasMemorySeries.UserObjects] := AtlasGetGuiResources(FProcess, cGrUserObjects);
  Result := True;
end;

function TAtlasMemoryCounters.IsOpen: Boolean;
begin
  Result := FProcess <> 0;
end;

function TAtlasMemoryCounters.LastError: Cardinal;
begin
  Result := FLastError;
end;

end.
