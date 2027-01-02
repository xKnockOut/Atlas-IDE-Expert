/// <summary>Windows-Job, mit dem Kindprozesse samt allem enden, was sie selbst gestartet haben.</summary>
/// <remarks>
/// TerminateProcess beendet nur den einen Prozess; seine Kinder laufen weiter. Ein Job mit „beim Schließen beenden“
/// nimmt jeden Prozess auf, den ein Mitglied startet, und beendet alle, sobald sein letztes Handle schließt: durch
/// Terminate, beim Freigeben und auch, wenn der eigene Prozess unerwartet endet. Den Prozess angehalten starten
/// (CREATE_SUSPENDED), zuordnen und erst dann laufen lassen: So entkommt auch ein sofort startender Enkelprozess nicht.
///
/// Ohne „beim Schließen beenden“ beendet nur Terminate die Prozesse; was nach dem letzten Handle noch läuft, läuft
/// weiter. KeepOnClose stellt einen Job nachträglich so um: Endet der Hauptprozess von selbst, darf weiterlaufen, was
/// er im Hintergrund gestartet hat; bis dahin nimmt ein unerwartetes Ende des eigenen Prozesses alle mit.
///
/// Genutzt vom Prozessläufer des Servers (WholeTree, #3857), vom Monitor (#1900) und, mit KeepOnClose nach dem
/// normalen Ende, vom Prozessläufer der Versionsverwaltung (#4337).</remarks>
unit Atlas.WinBase.Process.Job;

interface

uses
  Winapi.Windows;

type
  /// <summary>Job für einen Prozess und alles, was er startet. Legt Windows keinen an, bleibt er leer: Assign liefert
  /// dann False, und die Prozesse laufen ohne Job.</summary>
  TAtlasProcessJob = class
  private
    FHandle: THandle;
  public
    /// <summary>Neuer Job ohne Prozesse, der beim Schließen beendet, was noch darin läuft.</summary>
    constructor Create; overload;
    /// <summary>Neuer Job ohne Prozesse. AKillOnClose: beim Schließen beenden, was noch darin läuft.</summary>
    constructor Create(AKillOnClose: Boolean); overload;
    /// <summary>Schließt den Job; mit „beim Schließen beenden“ beendet Windows alle Prozesse, die noch darin laufen.
    /// </summary>
    destructor Destroy; override;
    /// <summary>Nimmt AProcess auf; was er danach startet, gehört auch dazu. False, wenn das nicht geht.</summary>
    function Assign(AProcess: THandle): Boolean;
    /// <summary>Hebt „beim Schließen beenden“ auf: Was noch im Job läuft, überlebt das Freigeben. False, wenn das nicht
    /// geht; dann beendet das Freigeben es wie zuvor.</summary>
    function KeepOnClose: Boolean;
    /// <summary>Beendet alle Prozesse des Jobs mit AExitCode; der Job bleibt offen. False, wenn das nicht geht. Darf
    /// aus einem anderen Thread kommen.</summary>
    function Terminate(AExitCode: Cardinal): Boolean;
  end;

implementation

type
  /// <summary>JOBOBJECT_BASIC_LIMIT_INFORMATION.</summary>
  TJobBasicLimits = record
    PerProcessUserTimeLimit: Int64;
    PerJobUserTimeLimit: Int64;
    LimitFlags: DWORD;
    MinimumWorkingSetSize: NativeUInt;
    MaximumWorkingSetSize: NativeUInt;
    ActiveProcessLimit: DWORD;
    Affinity: NativeUInt;
    PriorityClass: DWORD;
    SchedulingClass: DWORD;
  end;

  /// <summary>IO_COUNTERS.</summary>
  TJobIoCounters = record
    ReadOperationCount: UInt64;
    WriteOperationCount: UInt64;
    OtherOperationCount: UInt64;
    ReadTransferCount: UInt64;
    WriteTransferCount: UInt64;
    OtherTransferCount: UInt64;
  end;

  /// <summary>JOBOBJECT_EXTENDED_LIMIT_INFORMATION.</summary>
  TJobExtendedLimits = record
    Basic: TJobBasicLimits;
    IoInfo: TJobIoCounters;
    ProcessMemoryLimit: NativeUInt;
    JobMemoryLimit: NativeUInt;
    PeakProcessMemoryUsed: NativeUInt;
    PeakJobMemoryUsed: NativeUInt;
  end;

const
  /// <summary>JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE und JobObjectExtendedLimitInformation (selbst deklariert, nicht in
  /// jeder Fassung von Winapi.Windows gleich typisiert).</summary>
  cJobKillOnClose = $00002000;
  cJobExtendedLimitClass = 9;

function CreateJob(AAttributes: Pointer; AName: PWideChar): THandle; stdcall;
  external kernel32 name 'CreateJobObjectW';
function SetJobInformation(AJob: THandle; AClass: Integer; AInfo: Pointer; ALength: DWORD): BOOL; stdcall;
  external kernel32 name 'SetInformationJobObject';
function AssignToJob(AJob, AProcess: THandle): BOOL; stdcall;
  external kernel32 name 'AssignProcessToJobObject';
function TerminateJob(AJob: THandle; AExitCode: UINT): BOOL; stdcall;
  external kernel32 name 'TerminateJobObject';

/// <summary>Setzt die Grenzen des Jobs AJob auf AFlags (JOB_OBJECT_LIMIT_…); 0 hebt alle auf.</summary>
function SetLimitFlags(AJob: THandle; AFlags: DWORD): Boolean;
var
  mLimits: TJobExtendedLimits;
begin
  FillChar(mLimits, SizeOf(mLimits), 0);
  mLimits.Basic.LimitFlags := AFlags;
  Result := SetJobInformation(AJob, cJobExtendedLimitClass, @mLimits, SizeOf(mLimits));
end;

{ TAtlasProcessJob }

constructor TAtlasProcessJob.Create;
begin
  Create(True);
end;

constructor TAtlasProcessJob.Create(AKillOnClose: Boolean);
begin
  inherited Create;
  FHandle := CreateJob(nil, nil);
  if AKillOnClose and (FHandle <> 0) then
  begin
    SetLimitFlags(FHandle, cJobKillOnClose);
  end;
end;

destructor TAtlasProcessJob.Destroy;
begin
  if FHandle <> 0 then
  begin
    CloseHandle(FHandle);
  end;
  inherited;
end;

function TAtlasProcessJob.Assign(AProcess: THandle): Boolean;
begin
  Result := (FHandle <> 0) and AssignToJob(FHandle, AProcess);
end;

function TAtlasProcessJob.KeepOnClose: Boolean;
begin
  Result := (FHandle <> 0) and SetLimitFlags(FHandle, 0);
end;

function TAtlasProcessJob.Terminate(AExitCode: Cardinal): Boolean;
begin
  Result := (FHandle <> 0) and TerminateJob(FHandle, AExitCode);
end;

end.
