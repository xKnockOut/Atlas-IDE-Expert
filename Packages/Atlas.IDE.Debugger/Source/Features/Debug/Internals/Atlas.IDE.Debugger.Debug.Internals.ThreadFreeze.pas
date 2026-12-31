/// <summary>Threads einfrieren (#852, experimentell): Atlas hält einzelne Threads des Programms über SuspendThread an
/// und lässt sie wieder laufen.</summary>
/// <remarks>
/// Threads einfrieren (#852, experimentell): Die ToolsAPI kann einzelne Threads nicht anhalten. Atlas öffnet den
/// Thread des Programms mit OpenThread(THREAD_SUSPEND_RESUME) und hält ihn mit SuspendThread an; beim Fortsetzen läuft
/// er nicht weiter, bis ResumeThread ihn auftaut. Das Handle bleibt offen, solange der Thread eingefroren ist.
///   - Geht nur, wenn das Programm auf diesem Rechner läuft (nicht beim Remote-Debuggen).
///   - Die Freigabe taut alle Threads auf.
/// Windows-Aufrufe stehen hier und nicht in Atlas.Windows: Das Plugin requiret nur Base, Base nicht Atlas.Windows.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ThreadFreeze;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Threads;

type
  /// <summary>Hält Threads des Programms an und merkt sich, welche.</summary>
  TAtlasDebugThreadFreeze = class(TInterfacedObject, IAtlasDebugThreadFreeze)
  private
    FFrozen: TAtlasDebugThreadSet;
    /// <summary>Handle je Eintrag von FFrozen, in derselben Reihenfolge.</summary>
    FHandles: TArray<THandle>;
    /// <summary>Index von AThreadId unter den eingefrorenen Threads; -1, wenn er nicht eingefroren ist.</summary>
    function IndexOf(AThreadId: Cardinal): Integer;
  public
    /// <summary>Taut alle eingefrorenen Threads auf.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Freeze(AThreadId: Cardinal): Boolean;
    /// <inheritdoc/>
    function Thaw(AThreadId: Cardinal): Boolean;
    /// <inheritdoc/>
    procedure ThawAll;
    /// <inheritdoc/>
    function Count: Integer;
    /// <inheritdoc/>
    function Frozen: TAtlasDebugThreadSet;
  end;

implementation

uses
  Winapi.Windows;

// Fehlen in Delphis Winapi.Windows (FPC kennt beide): selbst deklariert.
const
  cTHREAD_SUSPEND_RESUME = $0002;

/// <summary>Öffnet den Thread AThreadId mit den Rechten ADesiredAccess; 0 bei Fehler.</summary>
function OpenThread(ADesiredAccess: DWORD; AInheritHandle: BOOL; AThreadId: DWORD): THandle; stdcall;
  external kernel32 name 'OpenThread';

{ TAtlasDebugThreadFreeze }

destructor TAtlasDebugThreadFreeze.Destroy;
begin
  ThawAll;
  inherited Destroy;
end;

function TAtlasDebugThreadFreeze.IndexOf(AThreadId: Cardinal): Integer;
var
  mIndex: Integer;
  mIds: TArray<Cardinal>;
begin
  mIds := FFrozen.Ids;
  for mIndex := 0 to High(mIds) do
  begin
    if mIds[mIndex] = AThreadId then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasDebugThreadFreeze.Freeze(AThreadId: Cardinal): Boolean;
var
  mHandle: THandle;
begin
  Result := FFrozen.Contains(AThreadId);
  if Result then
  begin
    Exit;
  end;
  mHandle := OpenThread(cTHREAD_SUSPEND_RESUME, False, AThreadId);
  if mHandle = 0 then
  begin
    Exit;
  end;
  if SuspendThread(mHandle) = DWORD(-1) then
  begin
    CloseHandle(mHandle);
    Exit;
  end;
  FFrozen.Add(AThreadId);
  FHandles := FHandles + [mHandle];
  Result := True;
end;

function TAtlasDebugThreadFreeze.Thaw(AThreadId: Cardinal): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AThreadId);
  Result := mIndex >= 0;
  if not Result then
  begin
    Exit;
  end;
  // Ist der Thread inzwischen beendet, scheitert ResumeThread; das Handle wird trotzdem geschlossen.
  ResumeThread(FHandles[mIndex]);
  CloseHandle(FHandles[mIndex]);
  Delete(FHandles, mIndex, 1);
  FFrozen.Remove(AThreadId);
end;

procedure TAtlasDebugThreadFreeze.ThawAll;
var
  mId: Cardinal;
begin
  for mId in FFrozen.Ids do
  begin
    Thaw(mId);
  end;
  FFrozen.Clear;
  FHandles := nil;
end;

function TAtlasDebugThreadFreeze.Count: Integer;
begin
  Result := FFrozen.Count;
end;

function TAtlasDebugThreadFreeze.Frozen: TAtlasDebugThreadSet;
begin
  Result := FFrozen;
end;

end.
