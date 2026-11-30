unit Platform.Server;

// Host-Rolle Platform: Plattformdienste des Servers an einer Stelle (#1109). Unter Windows die
// Units aus Atlas.Windows, unter Linux (Free Pascal, Tools/Linux) die aus Atlas.Linux. Die übrigen
// Host-Units binden nur diese Unit ein und kennen keine Plattform. Typen mit gleicher Form heißen auf
// beiden Plattformen gleich; was es nur unter einer Plattform gibt, kapselt TServerPlatform.
// Adapter und Provider (Prozessläufer, Delphi-Installation, Log-Senke, Prober) erzeugt nur die Shell
// (Shell.Composition.Platform): Platform importiert von Platform-Features nur Contract und Root.

interface

uses
  System.SysUtils,
  Atlas.Common.Pascal.Colors,
{$IFDEF MSWINDOWS}
  Atlas.Windows.Console.StdStreams,
  Atlas.Windows.Process.ParentWatcher,
  Atlas.Windows.Process.Instances,
  Atlas.Windows.Documents.FileWatcher,
  Atlas.Windows.Diagnostics.DebugOutput,
  Atlas.Windows.Diagnostics.StackTrace,
  Atlas.Windows.Diagnostics.ProcessInfo,
  Atlas.Windows.Http.Listener;
{$ELSE}
  Atlas.Linux.Console.StdStreams,
  Atlas.Linux.Process.ParentWatcher,
  Atlas.Linux.Process.Instances,
  Atlas.Linux.Documents.FileWatcher,
  Atlas.Linux.Diagnostics.DebugOutput,
  Atlas.Linux.Diagnostics.StackTrace,
  Atlas.Linux.Diagnostics.ProcessInfo,
  Atlas.Linux.Http.Listener;
{$ENDIF}

type
{$IFDEF MSWINDOWS}
  TStdStreams = Atlas.Windows.Console.StdStreams.TStdStreams;
  TParentWatcher = Atlas.Windows.Process.ParentWatcher.TParentWatcher;
  TProcessInstances = Atlas.Windows.Process.Instances.TProcessInstances;
  TFileWatcherChanged = Atlas.Windows.Documents.FileWatcher.TFileWatcherChanged;
  TFileWatcher = Atlas.Windows.Documents.FileWatcher.TFileWatcher;
  TDebugOutput = Atlas.Windows.Diagnostics.DebugOutput.TDebugOutput;
  TStackTrace = Atlas.Windows.Diagnostics.StackTrace.TStackTrace;
  TProcessInfo = Atlas.Windows.Diagnostics.ProcessInfo.TProcessInfo;
  THttpLoopback = Atlas.Windows.Http.Listener.THttpLoopback;
{$ELSE}
  TStdStreams = Atlas.Linux.Console.StdStreams.TStdStreams;
  TParentWatcher = Atlas.Linux.Process.ParentWatcher.TParentWatcher;
  TProcessInstances = Atlas.Linux.Process.Instances.TProcessInstances;
  TFileWatcherChanged = Atlas.Linux.Documents.FileWatcher.TFileWatcherChanged;
  TFileWatcher = Atlas.Linux.Documents.FileWatcher.TFileWatcher;
  TDebugOutput = Atlas.Linux.Diagnostics.DebugOutput.TDebugOutput;
  TStackTrace = Atlas.Linux.Diagnostics.StackTrace.TStackTrace;
  TProcessInfo = Atlas.Linux.Diagnostics.ProcessInfo.TProcessInfo;
  THttpLoopback = Atlas.Linux.Http.Listener.THttpLoopback;
{$ENDIF}

  TServerPlatform = record
  public
    /// <summary>Pfad in der Schreibweise des Dateisystems (Windows: echte Groß- und Kleinschreibung, langer
    /// Name; Linux: ohne symbolische Verweise); unverändert, wenn es ihn nicht gibt.</summary>
    class function CanonicalizePath(const APath: string): string; static;
    /// <summary>Nummer des eigenen Prozesses.</summary>
    class function CurrentProcessId: Cardinal; static;
    /// <summary>Schutz, den nur eine Plattform braucht: unter Windows die Schutzseite nach einem
    /// Stapelüberlauf (#1094) und Lesen mit FILE_SHARE_DELETE. Linux ersetzt geöffnete Dateien
    /// ohnehin und meldet einen Stapelüberlauf als Signal; dort tut Install nichts.</summary>
    class procedure InstallGuards; static;
    /// <summary>Aufrufkette der Exception AError bis zum raise.</summary>
    class function StackTraceOf(AError: Exception): string; static;
    /// <summary>Benennt ASource in ATarget um und ersetzt ein vorhandenes ATarget in einem Schritt.</summary>
    class function MoveReplacing(const ASource, ATarget: string): Boolean; static;
    /// <summary>Warteschritt für das Warten auf eine Datei in AFolder (Antwort des Plugins): Unter Windows
    /// kehrt er zurück, sobald sich dort Dateinamen ändern, spätestens nach ASafetyMs; lässt sich der Ordner nicht
    /// beobachten, und unter Linux, schläft er APollMs.</summary>
    class function FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc; static;
    /// <summary>Belegter Speicher in Byte für --timings (#1480): unter Windows der Heap (über alle Threads),
    /// unter Linux der Prozess im RAM, weil der Heap von Free Pascal je Thread zählt.</summary>
    class function MemoryInUseBytes: Int64; static;
  end;

/// <summary>Systemfarbe AIndex (GetSysColor) für Farbangaben im Quelltext; unter Linux keine.</summary>
function PlatformSystemColor(AIndex: Integer; out AColor: TRgbColor): Boolean;

implementation

uses
  Atlas.Common.Diagnostics.ShutdownLeaks,
{$IFDEF MSWINDOWS}
  Winapi.Windows,
  Atlas.Windows.Documents.PathCanonicalizer,
  Atlas.Windows.Documents.SharedRead,
  Atlas.Windows.Diagnostics.StackGuard,
  Atlas.Windows.Pascal.SystemColors;
{$ELSE}
  BaseUnix,
  Atlas.Linux.Documents.PathCanonicalizer;
{$ENDIF}

function PlatformSystemColor(AIndex: Integer; out AColor: TRgbColor): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := WindowsSystemColor(AIndex, AColor);
{$ELSE}
  AColor := Default(TRgbColor);
  Result := False;
{$ENDIF}
end;

{$IFDEF MSWINDOWS}
type
  /// <summary>Änderungssignal eines Ordners (FindFirstChangeNotification) für FolderWait.</summary>
  TFolderChangeWait = class(TInterfacedObject)
  private
    FHandle: THandle;
  public
    constructor Create(const AFolder: string);
    destructor Destroy; override;
    /// <summary>Wartet auf eine Änderung, höchstens AMs; False, wenn der Ordner nicht beobachtet wird.</summary>
    function Wait(AMs: Cardinal): Boolean;
  end;

{ TFolderChangeWait }

constructor TFolderChangeWait.Create(const AFolder: string);
begin
  inherited Create;
  FHandle := INVALID_HANDLE_VALUE;
  if ForceDirectories(AFolder) then
  begin
    FHandle := FindFirstChangeNotification(PChar(AFolder), False, FILE_NOTIFY_CHANGE_FILE_NAME);
  end;
end;

destructor TFolderChangeWait.Destroy;
begin
  if FHandle <> INVALID_HANDLE_VALUE then
  begin
    FindCloseChangeNotification(FHandle);
  end;
  inherited Destroy;
end;

function TFolderChangeWait.Wait(AMs: Cardinal): Boolean;
begin
  if FHandle = INVALID_HANDLE_VALUE then
  begin
    Exit(False);
  end;
  if (WaitForSingleObject(FHandle, AMs) = WAIT_OBJECT_0) and not FindNextChangeNotification(FHandle) then
  begin
    // Nicht wieder scharf zu machen (Ordner gelöscht): ab jetzt im Takt.
    FindCloseChangeNotification(FHandle);
    FHandle := INVALID_HANDLE_VALUE;
  end;
  Result := True;
end;

function FolderChangeWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
var
  mWait: TFolderChangeWait;
  mKeep: IInterface;
begin
  mWait := TFolderChangeWait.Create(AFolder);
  mKeep := mWait;
  Result :=
    procedure
    begin
      // mKeep hält das Signal, solange der Warteschritt lebt.
      if (mKeep = nil) or not mWait.Wait(ASafetyMs) then
      begin
        Sleep(APollMs);
      end;
    end;
end;
{$ENDIF}

{ TServerPlatform }

class function TServerPlatform.CanonicalizePath(const APath: string): string;
begin
{$IFDEF MSWINDOWS}
  Result := TWindowsPathCanonicalizer.Canonicalize(APath);
{$ELSE}
  Result := TLinuxPathCanonicalizer.Canonicalize(APath);
{$ENDIF}
end;

class function TServerPlatform.CurrentProcessId: Cardinal;
begin
  Result := TParentWatcher.CurrentProcessId;
end;

class procedure TServerPlatform.InstallGuards;
begin
{$IFDEF MSWINDOWS}
  // Ohne neue Schutzseite beendet Windows den Prozess beim nächsten Überlauf (#1094).
  TWindowsStackGuard.Install;
  // Lesen teilt auch Löschen, damit Plugin und zweiter Server Dateien atomar ersetzen können.
  TWindowsSharedRead.Install;
{$ENDIF}
end;

class function TServerPlatform.StackTraceOf(AError: Exception): string;
begin
{$IFDEF MSWINDOWS}
  Result := AError.StackTrace;
{$ELSE}
  Result := TStackTrace.OfException(AError);
{$ENDIF}
end;

class function TServerPlatform.MoveReplacing(const ASource, ATarget: string): Boolean;
begin
{$IFDEF MSWINDOWS}
  Result := MoveFileEx(PChar(ASource), PChar(ATarget), MOVEFILE_REPLACE_EXISTING);
{$ELSE}
  // rename(2) ersetzt ein vorhandenes Ziel atomar.
  Result := FpRename(UTF8String(ASource), UTF8String(ATarget)) = 0;
{$ENDIF}
end;

class function TServerPlatform.FolderWait(const AFolder: string; APollMs, ASafetyMs: Cardinal): TProc;
begin
{$IFDEF MSWINDOWS}
  Result := FolderChangeWait(AFolder, APollMs, ASafetyMs);
{$ELSE}
  // Unter Linux läuft keine IDE mit Plugin; das Warten endet dort ohnehin nach der ersten Frist.
  Result :=
    procedure
    begin
      Sleep(APollMs);
    end;
{$ENDIF}
end;

class function TServerPlatform.MemoryInUseBytes: Int64;
begin
{$IFDEF MSWINDOWS}
  Result := TShutdownLeaks.AllocatedBytes;
{$ELSE}
  Result := TProcessInfo.ResidentBytes;
{$ENDIF}
end;

end.
