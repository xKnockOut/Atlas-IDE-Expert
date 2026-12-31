/// <summary>AtlasServer --build als eigener Prozess: starten, Fortschritt und Ergebnis lesen, beenden.</summary>
/// <remarks>
/// Bauprozess des Bau-Zwillings (#2303): der AtlasServer des Plugins mit --build. stdout (das Ergebnis) und stderr (der
/// Fortschritt, je Zeile ein JSON-Objekt) gehen je in eine temporäre Datei; Poll fragt ab, ob Neues dazukam und ob der
/// Prozess fertig ist. Beendet wird nur, was der Server selbst gestartet hat, nie eine andere IDE: Er läuft in einem
/// Job (TAtlasProcessJob), in den auch MSBuild und die Bau-IDE fallen; der endet als Ganzes, auch wenn die eigene IDE
/// abstürzt. So baut niemand mehr in der Kopie, sobald deren Sperre fort ist. Nimmt Windows den Server nicht in den Job
/// auf, endet nur er selbst und beendet dabei seine eigenen Kindprozesse. Es läuft höchstens ein Prozess. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Build.Twin.Providers.Process;

interface

uses
  System.SysUtils,
  Atlas.WinBase.Process.Job,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Process;

type
  /// <summary>Der eine Bauprozess des Bau-Zwillings.</summary>
  TAtlasTwinProcess = class(TInterfacedObject, IAtlasTwinProcess)
  private type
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
    TRunning = record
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
  private
    /// <summary>Pfad des Servers.</summary>
    FServer: TFunc<string>;
    /// <summary>Der laufende Prozess.</summary>
    FRunning: TRunning;
    /// <summary>Startet den Server mit AArguments in der Sprache der Oberfläche; False mit dem Grund und seinem Pfad.
    /// </summary>
    function Launch(const AFolder, AArguments: string; out AReason: string): Boolean;
    /// <summary>Vergisst den Prozess und löscht seine Dateien; ADone aus Run kommt nicht mehr.</summary>
    procedure Forget;
  public
    /// <summary>AServer nennt den Pfad von AtlasServer.exe; gefragt wird bei jedem Start.</summary>
    constructor Create(const AServer: TFunc<string>);
    /// <summary>Vergisst den Prozess und löscht seine Dateien.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone; out AReason: string): Boolean;
    /// <inheritdoc/>
    procedure Poll(const AProgress: TProc<string>);
    /// <inheritdoc/>
    function Kill(out AMessage: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.IOUtils,
  Atlas.Text.CommandLine,
  Atlas.WinBase.Process,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Build.Twin.Internals.Texts;

const
  /// <summary>Sprache der Gründe und Meldungen des Servers.</summary>
  cArgLocale = ' --locale ';
  /// <summary>Exit-Code eines abgebrochenen Laufs.</summary>
  cKilledExitCode = 1;
  /// <summary>So lange wartet Kill höchstens auf einen Prozess, der schon im Enden ist.</summary>
  cEndingMs = 1000;

{ TAtlasTwinProcess.TOutputFile }

function TAtlasTwinProcess.TOutputFile.Open: Boolean;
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

procedure TAtlasTwinProcess.TOutputFile.Close;
begin
  if Handle <> 0 then
  begin
    CloseHandle(Handle);
    Handle := 0;
  end;
end;

function TAtlasTwinProcess.TOutputFile.Text: string;
var
  mBytes: TBytes;
begin
  Result := '';
  if (Name <> '') and TAtlasTextFile.TryReadAllBytes(Name, mBytes) then
  begin
    Result := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

procedure TAtlasTwinProcess.TOutputFile.Remove;
begin
  Close;
  if (Name <> '') and FileExists(Name) then
  begin
    // Hält sie noch jemand offen, bleibt sie im Temp-Ordner liegen.
    System.SysUtils.DeleteFile(Name);
  end;
  Name := '';
end;

{ TAtlasTwinProcess }

constructor TAtlasTwinProcess.Create(const AServer: TFunc<string>);
begin
  inherited Create;
  FServer := AServer;
end;

destructor TAtlasTwinProcess.Destroy;
begin
  Forget;
  inherited Destroy;
end;

function TAtlasTwinProcess.Launch(const AFolder, AArguments: string; out AReason: string): Boolean;
var
  mInfo: TProcessInformation;
  mLaunch: TAtlasProcessLaunch;
  mServer: string;
begin
  AReason := '';
  mServer := FServer();
  mLaunch := TAtlasProcessLaunch.Create(mServer, TTextCommandLine.Quote(mServer) + ' ' + AArguments + cArgLocale +
    TAtlasTextLanguage.Code, AFolder, 0, FRunning.Output.Handle, FRunning.Progress.Handle);
  // Erst in den Job, dann laufen lassen: Sonst entkäme ein Prozess, den der Server sofort startet.
  mLaunch.Flags := mLaunch.Flags or CREATE_SUSPENDED;
  Result := TAtlasProcessLauncher.Launch(mLaunch, mInfo);
  if not Result then
  begin
    AReason := SysErrorMessage(GetLastError) + ' (' + mServer + ')';
    Exit;
  end;
  FRunning.Handle := mInfo.hProcess;
  FRunning.Job := TAtlasProcessJob.Create;
  FRunning.Job.Assign(mInfo.hProcess);
  ResumeThread(mInfo.hThread);
  CloseHandle(mInfo.hThread);
end;

function TAtlasTwinProcess.Run(const AFolder, AArguments: string; const ADone: TAtlasTwinDone;
  out AReason: string): Boolean;
begin
  Forget;
  Result := FRunning.Output.Open and FRunning.Progress.Open;
  if not Result then
  begin
    AReason := SysErrorMessage(GetLastError);
  end
  else
  begin
    Result := Launch(AFolder, AArguments, AReason);
  end;
  // Der Prozess hat seine eigenen Enden geerbt.
  FRunning.Output.Close;
  FRunning.Progress.Close;
  if not Result then
  begin
    Forget;
    Exit;
  end;
  FRunning.Done := ADone;
end;

procedure TAtlasTwinProcess.Poll(const AProgress: TProc<string>);
var
  mDone: TAtlasTwinDone;
  mEnded: Boolean;
  mExit: Cardinal;
  mText: string;
begin
  if FRunning.Handle = 0 then
  begin
    Exit;
  end;
  // Erst das Ende abfragen, dann lesen: So fehlt die letzte Zeile des Fortschritts nicht.
  mEnded := WaitForSingleObject(FRunning.Handle, 0) = WAIT_OBJECT_0;
  mText := FRunning.Progress.Text;
  if mText <> FRunning.Seen then
  begin
    FRunning.Seen := mText;
    AProgress(mText);
  end;
  if not mEnded then
  begin
    Exit;
  end;
  mExit := High(Cardinal);
  GetExitCodeProcess(FRunning.Handle, mExit);
  mText := FRunning.Output.Text;
  mDone := FRunning.Done;
  // Vor dem Rückruf: Er startet oft schon das nächste Ziel.
  Forget;
  if Assigned(mDone) then
  begin
    mDone(mText, Integer(mExit), '');
  end;
end;

function TAtlasTwinProcess.Kill(out AMessage: string): Boolean;
begin
  AMessage := '';
  Result := True;
  if FRunning.Handle = 0 then
  begin
    Exit;
  end;
  FRunning.Job.Terminate(cKilledExitCode);
  // Auch einzeln, falls Windows ihn nicht in den Job aufnahm. Endet er schon, lehnt Windows das ab.
  if not TerminateProcess(FRunning.Handle, cKilledExitCode) then
  begin
    AMessage := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStopFailed, [SysErrorMessage(GetLastError)]);
    Result := WaitForSingleObject(FRunning.Handle, cEndingMs) = WAIT_OBJECT_0;
  end;
end;

procedure TAtlasTwinProcess.Forget;
begin
  if FRunning.Handle <> 0 then
  begin
    CloseHandle(FRunning.Handle);
  end;
  FRunning.Job.Free;
  FRunning.Output.Remove;
  FRunning.Progress.Remove;
  FRunning := Default(TRunning);
end;

end.
