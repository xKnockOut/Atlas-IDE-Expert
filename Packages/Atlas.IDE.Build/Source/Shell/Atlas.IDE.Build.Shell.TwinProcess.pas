/// <summary>Das Skript des Bau-Zwillings als eigener Prozess: starten, Fortschritt und Ergebnis lesen, beenden.
/// </summary>
/// <remarks>
/// Skriptprozess des Bau-Zwillings (#2303): pwsh (sonst Windows PowerShell) mit Tools\Build-Ide.ps1. stdout (das
/// Ergebnis) und stderr (der Fortschritt, je Zeile ein JSON-Objekt) gehen je in eine temporäre Datei; Poll fragt ab, ob
/// Neues dazukam und ob der Prozess fertig ist. Beendet wird nur der eigene Prozessbaum (taskkill /T auf die
/// Prozessnummer des Skripts), nie eine andere IDE. Das Ende meldet Poll erst, wenn auch taskkill fertig ist: Ein neuer
/// Lauf träfe sonst auf die Bau-IDE des alten. Es läuft höchstens ein Prozess. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TwinProcess;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Der eine Skriptprozess des Bau-Zwillings.</summary>
  TAtlasBuildShellTwinProcess = class
  public
    /// <summary>Startet das Skript mit AArguments im Ordner AFolder; das Ende kommt über ADone aus Poll. False mit
    /// AReason, wenn keine PowerShell startet.</summary>
    class function Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
      static;
    /// <summary>Gibt neuen Fortschritt an AProgress (alles, was das Skript seit seinem Start gemeldet hat) und ruft
    /// nach dem Ende des Prozesses ADone aus Run. Nichts, solange keiner läuft.</summary>
    class procedure Poll(const AProgress: TProc<string>); static;
    /// <summary>Beendet den Prozessbaum des Skripts samt der Bau-IDE, die es gestartet hat; das Ende meldet Poll.
    /// </summary>
    class procedure Kill; static;
    /// <summary>Vergisst den Prozess und löscht seine Dateien; ADone aus Run kommt nicht mehr.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.WinBase.Process,
  Atlas.Plugin.Files.TextFile;

type
  /// <summary>Temporäre Datei, in die der Prozess eine seiner Ausgaben schreibt.</summary>
  TOutputFile = record
    /// <summary>Unser Ende der Datei, das der Prozess erbt; 0 = keins.</summary>
    Handle: THandle;
    /// <summary>Name; '' = keine Datei.</summary>
    Name: string;
    /// <summary>Legt die Datei an; False, wenn das nicht geht (GetLastError).</summary>
    function Open: Boolean;
    /// <summary>Schließt unser Ende; die Datei bleibt lesbar.</summary>
    procedure Close;
    /// <summary>Bisheriger Inhalt, auch während der Prozess noch schreibt; '' ohne lesbare Datei.</summary>
    function Text: string;
    /// <summary>Schließt und löscht die Datei.</summary>
    procedure Remove;
  end;

  /// <summary>Der laufende Prozess samt seinen Ausgaben.</summary>
  TTwinProcess = record
    /// <summary>Prozess; 0 = keiner läuft.</summary>
    Handle: THandle;
    /// <summary>Prozessnummer für das Beenden.</summary>
    Pid: Cardinal;
    /// <summary>Laufendes taskkill; 0 = keins.</summary>
    Killer: THandle;
    /// <summary>stdout: das Ergebnis.</summary>
    Output: TOutputFile;
    /// <summary>stderr: der Fortschritt.</summary>
    Progress: TOutputFile;
    /// <summary>Zuletzt weitergegebener Fortschritt.</summary>
    Seen: string;
    /// <summary>Empfänger des Endes.</summary>
    Done: TAtlasTwinDone;
  end;

const
  /// <summary>PowerShell-Programme in der Reihenfolge, in der sie versucht werden.</summary>
  cShells: array[0..1] of string = ('pwsh.exe', 'powershell.exe');
  /// <summary>Beendet einen Prozess samt allem, was er gestartet hat.</summary>
  cKillCommand = 'taskkill.exe /T /F /PID ';

var
  /// <summary>Der laufende Prozess.</summary>
  GProcess: TTwinProcess;

{ TOutputFile }

function TOutputFile.Open: Boolean;
begin
  Name := TPath.GetTempFileName;
  Handle := CreateFile(PChar(Name), GENERIC_WRITE, FILE_SHARE_READ, nil, CREATE_ALWAYS, FILE_ATTRIBUTE_TEMPORARY, 0);
  Result := Handle <> INVALID_HANDLE_VALUE;
  if not Result then
  begin
    Handle := 0;
  end;
end;

procedure TOutputFile.Close;
begin
  if Handle <> 0 then
  begin
    CloseHandle(Handle);
    Handle := 0;
  end;
end;

function TOutputFile.Text: string;
var
  mBytes: TBytes;
begin
  Result := '';
  if (Name <> '') and TAtlasTextFile.TryReadAllBytes(Name, mBytes) then
  begin
    Result := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

procedure TOutputFile.Remove;
begin
  Close;
  if (Name <> '') and FileExists(Name) then
  begin
    // Hält sie noch jemand offen, bleibt sie im Temp-Ordner liegen.
    System.SysUtils.DeleteFile(Name);
  end;
  Name := '';
end;

/// <summary>Startet die erste vorhandene PowerShell mit AArguments; False mit dem Grund der letzten.</summary>
function Launch(const AFolder, AArguments: string; out AReason: string): Boolean;
var
  mInfo: TProcessInformation;
  mShell: string;
begin
  AReason := '';
  for mShell in cShells do
  begin
    Result := TAtlasProcessLauncher.Launch(TAtlasProcessLaunch.Create('', mShell + ' ' + AArguments, AFolder, 0,
      GProcess.Output.Handle, GProcess.Progress.Handle), mInfo);
    if Result then
    begin
      CloseHandle(mInfo.hThread);
      GProcess.Handle := mInfo.hProcess;
      GProcess.Pid := mInfo.dwProcessId;
      Exit;
    end;
    AReason := SysErrorMessage(GetLastError);
  end;
  Result := False;
end;

{ TAtlasBuildShellTwinProcess }

class function TAtlasBuildShellTwinProcess.Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone;
  out AReason: string): Boolean;
begin
  Release;
  Result := GProcess.Output.Open and GProcess.Progress.Open;
  if not Result then
  begin
    AReason := SysErrorMessage(GetLastError);
  end
  else
  begin
    Result := Launch(AFolder, AArguments, AReason);
  end;
  // Der Prozess hat seine eigenen Enden geerbt.
  GProcess.Output.Close;
  GProcess.Progress.Close;
  if not Result then
  begin
    Release;
    Exit;
  end;
  GProcess.Done := ADone;
end;

class procedure TAtlasBuildShellTwinProcess.Poll(const AProgress: TProc<string>);
var
  mDone: TAtlasTwinDone;
  mEnded: Boolean;
  mExit: Cardinal;
  mText: string;
begin
  if GProcess.Handle = 0 then
  begin
    Exit;
  end;
  // Erst das Ende abfragen, dann lesen: So fehlt die letzte Zeile des Fortschritts nicht.
  mEnded := (WaitForSingleObject(GProcess.Handle, 0) = WAIT_OBJECT_0) and
    ((GProcess.Killer = 0) or (WaitForSingleObject(GProcess.Killer, 0) = WAIT_OBJECT_0));
  mText := GProcess.Progress.Text;
  if mText <> GProcess.Seen then
  begin
    GProcess.Seen := mText;
    AProgress(mText);
  end;
  if not mEnded then
  begin
    Exit;
  end;
  mExit := High(Cardinal);
  GetExitCodeProcess(GProcess.Handle, mExit);
  mText := GProcess.Output.Text;
  mDone := GProcess.Done;
  // Vor dem Rückruf: Er startet oft schon das nächste Ziel.
  Release;
  if Assigned(mDone) then
  begin
    mDone(mText, Integer(mExit), '');
  end;
end;

class procedure TAtlasBuildShellTwinProcess.Kill;
var
  mInfo: TProcessInformation;
begin
  if (GProcess.Pid = 0) or (GProcess.Killer <> 0) then
  begin
    Exit;
  end;
  if TAtlasProcessLauncher.Launch(TAtlasProcessLaunch.Create('', cKillCommand + IntToStr(GProcess.Pid), '', 0, 0, 0),
    mInfo) then
  begin
    CloseHandle(mInfo.hThread);
    GProcess.Killer := mInfo.hProcess;
  end;
end;

class procedure TAtlasBuildShellTwinProcess.Release;
begin
  if GProcess.Handle <> 0 then
  begin
    CloseHandle(GProcess.Handle);
  end;
  if GProcess.Killer <> 0 then
  begin
    CloseHandle(GProcess.Killer);
  end;
  GProcess.Output.Remove;
  GProcess.Progress.Remove;
  GProcess := Default(TTwinProcess);
end;

end.
