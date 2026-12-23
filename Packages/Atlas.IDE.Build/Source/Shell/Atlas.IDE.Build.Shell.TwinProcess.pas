/// <summary>AtlasServer --build als eigener Prozess: starten, Fortschritt und Ergebnis lesen, beenden.</summary>
/// <remarks>
/// Bauprozess des Bau-Zwillings (#2303): der AtlasServer des Plugins mit --build. stdout (das Ergebnis) und stderr (der
/// Fortschritt, je Zeile ein JSON-Objekt) gehen je in eine temporäre Datei; Poll fragt ab, ob Neues dazukam und ob der
/// Prozess fertig ist. Beendet wird nur, was der Server selbst gestartet hat, nie eine andere IDE: Er läuft in einem
/// Job (TAtlasProcessJob), in den auch MSBuild und die Bau-IDE fallen; der endet als Ganzes, auch wenn die eigene IDE
/// abstürzt. So baut niemand mehr in der Kopie, sobald deren Sperre fort ist. Nimmt Windows den Server nicht in den Job
/// auf, endet nur er selbst und beendet dabei seine eigenen Kindprozesse. Es läuft höchstens ein Prozess. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Shell.TwinProcess;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Der eine Bauprozess des Bau-Zwillings.</summary>
  TAtlasBuildShellTwinProcess = class
  public
    /// <summary>Startet den Server mit AArguments im Ordner AFolder; das Ende kommt über ADone aus Poll. False mit
    /// AReason, wenn er nicht startet.</summary>
    class function Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
      static;
    /// <summary>Gibt neuen Fortschritt an AProgress (alles, was der Server seit seinem Start gemeldet hat) und ruft
    /// nach dem Ende des Prozesses ADone aus Run. Nichts, solange keiner läuft.</summary>
    class procedure Poll(const AProgress: TProc<string>); static;
    /// <summary>Beendet den Server samt MSBuild bzw. der Bau-IDE; das Ende meldet Poll. False mit AReason, wenn er sich
    /// nicht beenden lässt; True auch, wenn keiner läuft.</summary>
    class function Kill(out AReason: string): Boolean; static;
    /// <summary>Vergisst den Prozess und löscht seine Dateien; ADone aus Run kommt nicht mehr.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.CommandLine,
  Atlas.WinBase.Process,
  Atlas.WinBase.Process.Job,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Core.Session.Paths;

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
    /// <summary>Job des Prozesses und aller, die er startet; nil = keiner läuft.</summary>
    Job: TAtlasProcessJob;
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
  /// <summary>Sprache der Gründe und Meldungen des Servers.</summary>
  cArgLocale = ' --locale ';
  /// <summary>Exit-Code eines abgebrochenen Laufs.</summary>
  cKilledExitCode = 1;
  /// <summary>So lange wartet Kill höchstens auf einen Prozess, der schon im Enden ist.</summary>
  cEndingMs = 1000;

var
  /// <summary>Der laufende Prozess.</summary>
  GProcess: TTwinProcess;

{ TOutputFile }

function TOutputFile.Open: Boolean;
begin
  // Nicht TPath.GetTempFileName: Ist der Temp-Ordner voll oder nicht beschreibbar, löst es eine Ausnahme aus; nach
  // CreateFile nennt GetLastError den Grund.
  Name := TPath.Combine(TPath.GetTempPath, 'atlas-twin-' + TGUID.NewGuid.ToString.Trim(['{', '}']) + '.log');
  Handle := CreateFile(PChar(Name), GENERIC_WRITE, FILE_SHARE_READ, nil, CREATE_NEW, FILE_ATTRIBUTE_TEMPORARY, 0);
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

/// <summary>Startet den Server mit AArguments in der Sprache der Oberfläche; False mit dem Grund und seinem Pfad.
/// </summary>
function Launch(const AFolder, AArguments: string; out AReason: string): Boolean;
var
  mInfo: TProcessInformation;
  mLaunch: TAtlasProcessLaunch;
  mServer, mLspArguments: string;
begin
  AReason := '';
  // Die Argumente aus den Optionen gelten dem Sprachserver, nicht diesem Lauf.
  mServer := TAtlasCodeInsightPaths.ServerPath(mLspArguments);
  mLaunch := TAtlasProcessLaunch.Create(mServer, TTextCommandLine.Quote(mServer) + ' ' + AArguments + cArgLocale +
    TAtlasTextLanguage.Code, AFolder, 0, GProcess.Output.Handle, GProcess.Progress.Handle);
  // Erst in den Job, dann laufen lassen: Sonst entkäme ein Prozess, den der Server sofort startet.
  mLaunch.Flags := mLaunch.Flags or CREATE_SUSPENDED;
  Result := TAtlasProcessLauncher.Launch(mLaunch, mInfo);
  if not Result then
  begin
    AReason := SysErrorMessage(GetLastError) + ' (' + mServer + ')';
    Exit;
  end;
  GProcess.Handle := mInfo.hProcess;
  GProcess.Job := TAtlasProcessJob.Create;
  GProcess.Job.Assign(mInfo.hProcess);
  ResumeThread(mInfo.hThread);
  CloseHandle(mInfo.hThread);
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
  mEnded := WaitForSingleObject(GProcess.Handle, 0) = WAIT_OBJECT_0;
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

class function TAtlasBuildShellTwinProcess.Kill(out AReason: string): Boolean;
begin
  AReason := '';
  Result := True;
  if GProcess.Handle = 0 then
  begin
    Exit;
  end;
  GProcess.Job.Terminate(cKilledExitCode);
  // Auch einzeln, falls Windows ihn nicht in den Job aufnahm. Endet er schon, lehnt Windows das ab.
  if not TerminateProcess(GProcess.Handle, cKilledExitCode) then
  begin
    AReason := SysErrorMessage(GetLastError);
    Result := WaitForSingleObject(GProcess.Handle, cEndingMs) = WAIT_OBJECT_0;
  end;
end;

class procedure TAtlasBuildShellTwinProcess.Release;
begin
  if GProcess.Handle <> 0 then
  begin
    CloseHandle(GProcess.Handle);
  end;
  GProcess.Job.Free;
  GProcess.Output.Remove;
  GProcess.Progress.Remove;
  GProcess := Default(TTwinProcess);
end;

end.
