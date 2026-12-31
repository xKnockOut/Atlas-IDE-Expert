/// <summary>Programme ohne Debugger starten, abfragen und beenden, Adapter zu Windows.</summary>
/// <remarks>
/// Startverbünde (#867), Konsole im Fenster (#581) und Profiler starten hierüber (TAtlasProcessLauncher mit
/// Arbeitsordner und Umgebung). Dazu die Abfragen der Probe (Atlas.IDE.Debugger.Debug.Internals.LaunchProbe): nimmt ein
/// Port Verbindungen an, hat ein Prozess ein sichtbares Hauptfenster (EnumWindows nach Prozess-ID)?</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LaunchPrograms;

interface

type
  /// <summary>Programme starten, abfragen und beenden.</summary>
  TAtlasLaunchPrograms = record
  public
    /// <summary>Startet AExe ohne Debugger; 0 bei Fehler. AEnvironment (Variablen wie in den Startoptionen) ergänzt
    /// bzw. ersetzt die geerbte Umgebung.</summary>
    class function Start(const AExe, AArgs, AWorkingDir, AEnvironment: string): Cardinal; static;
    /// <summary>Umgebungsblock (Name=Wert#0…#0#0): geerbte Umgebung mit den Variablen aus AEnvironment, geschrieben wie
    /// in den Startoptionen; '' ohne Variablen.</summary>
    class function EnvironmentBlock(const AEnvironment: string): string; static;
    /// <summary>Beendet APid hart (TerminateProcess); False ohne Zugriff.</summary>
    class function Kill(APid: Cardinal): Boolean; static;
    /// <summary>Läuft APid noch?</summary>
    class function Running(APid: Cardinal): Boolean; static;
    /// <summary>Nimmt localhost:APort innerhalb von ATimeoutMs eine Verbindung an?</summary>
    class function PortAccepts(APort, ATimeoutMs: Integer): Boolean; static;
    /// <summary>Hat der Prozess APid ein sichtbares Hauptfenster?</summary>
    class function HasMainWindow(APid: Cardinal): Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.Winsock2,
  System.SysUtils,
  System.Classes,
  Atlas.WinBase.Process,
  Atlas.Plugin.Settings.TeamFile,
  Atlas.Plugin.StartProfiles.Store;

const
  cProcessTerminate = $0001;
  cProcessQueryLimitedInformation = $1000;
  cWinsockVersion = $0202;
  cLocalhost = '127.0.0.1';

{ TAtlasLaunchPrograms }

class function TAtlasLaunchPrograms.Start(const AExe, AArgs, AWorkingDir, AEnvironment: string): Cardinal;
var
  mLaunch: TAtlasProcessLaunch;
  mInfo: TProcessInformation;
begin
  Result := 0;
  // Ohne Standard-Handles erbt das Programm nichts (auch keine Pipes anderer Atlas-Threads).
  mLaunch := Default(TAtlasProcessLaunch);
  mLaunch.CommandLine := '"' + AExe + '"';
  if AArgs <> '' then
  begin
    mLaunch.CommandLine := mLaunch.CommandLine + ' ' + AArgs;
  end;
  mLaunch.WorkingDir := AWorkingDir;
  if mLaunch.WorkingDir = '' then
  begin
    mLaunch.WorkingDir := ExtractFileDir(AExe);
  end;
  mLaunch.Environment := EnvironmentBlock(AEnvironment);
  if not TAtlasProcessLauncher.Launch(mLaunch, mInfo) then
  begin
    Exit;
  end;
  CloseHandle(mInfo.hThread);
  CloseHandle(mInfo.hProcess);
  Result := mInfo.dwProcessId;
end;

class function TAtlasLaunchPrograms.EnvironmentBlock(const AEnvironment: string): string;
var
  mStrings: PChar;
  mEntry: PChar;
  mList: TStringList;
  mBuilder: TStringBuilder;
  mVariables: TArray<TAtlasTeamVariable>;
  mVariable: TAtlasTeamVariable;
  mIndex: Integer;
begin
  Result := '';
  mVariables := TAtlasStartProfiles.DecodeEnvironment(AEnvironment);
  if mVariables = nil then
  begin
    Exit;
  end;
  mList := TStringList.Create;
  try
    mList.CaseSensitive := False;
    mStrings := GetEnvironmentStrings;
    try
      mEntry := mStrings;
      while mEntry^ <> #0 do
      begin
        mList.Add(mEntry);
        Inc(mEntry, StrLen(mEntry) + 1);
      end;
    finally
      FreeEnvironmentStrings(mStrings);
    end;
    for mVariable in mVariables do
    begin
      mIndex := mList.IndexOfName(mVariable.Name);
      if mIndex >= 0 then
      begin
        mList.Delete(mIndex);
      end;
      mList.Add(mVariable.Name + '=' + mVariable.Value);
    end;
    mBuilder := TStringBuilder.Create;
    try
      for mIndex := 0 to mList.Count - 1 do
      begin
        mBuilder.Append(mList[mIndex]).Append(#0);
      end;
      mBuilder.Append(#0);
      Result := mBuilder.ToString;
    finally
      mBuilder.Free;
    end;
  finally
    mList.Free;
  end;
end;

class function TAtlasLaunchPrograms.Kill(APid: Cardinal): Boolean;
var
  mProcess: THandle;
begin
  mProcess := OpenProcess(cProcessTerminate, False, APid);
  Result := mProcess <> 0;
  if not Result then
  begin
    Exit;
  end;
  try
    Result := TerminateProcess(mProcess, 1);
  finally
    CloseHandle(mProcess);
  end;
end;

class function TAtlasLaunchPrograms.Running(APid: Cardinal): Boolean;
var
  mProcess: THandle;
  mCode: DWORD;
begin
  mProcess := OpenProcess(cProcessQueryLimitedInformation, False, APid);
  Result := mProcess <> 0;
  if not Result then
  begin
    Exit;
  end;
  try
    Result := GetExitCodeProcess(mProcess, mCode) and (mCode = STILL_ACTIVE);
  finally
    CloseHandle(mProcess);
  end;
end;

class function TAtlasLaunchPrograms.PortAccepts(APort, ATimeoutMs: Integer): Boolean;
var
  mData: TWSAData;
  mSocket: TSocket;
  mAddress: TSockAddrIn;
  mMode: u_long;
  mWrite: TFdSet;
  mTime: TTimeVal;
begin
  Result := False;
  if WSAStartup(cWinsockVersion, mData) <> 0 then
  begin
    Exit;
  end;
  try
    mSocket := socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if mSocket = INVALID_SOCKET then
    begin
      Exit;
    end;
    try
      mMode := 1;
      ioctlsocket(mSocket, Integer(FIONBIO), mMode);
      mAddress := Default(TSockAddrIn);
      mAddress.sin_family := AF_INET;
      mAddress.sin_port := htons(APort);
      mAddress.sin_addr.S_addr := inet_addr(PAnsiChar(AnsiString(cLocalhost)));
      connect(mSocket, PSockAddr(@mAddress)^, SizeOf(mAddress));
      FD_ZERO(mWrite);
      _FD_SET(mSocket, mWrite);
      mTime.tv_sec := 0;
      mTime.tv_usec := ATimeoutMs * 1000;
      Result := select(0, nil, @mWrite, nil, @mTime) > 0;
    finally
      closesocket(mSocket);
    end;
  finally
    WSACleanup;
  end;
end;

type
  /// <summary>Suche nach dem Hauptfenster des Prozesses Pid.</summary>
  TWindowSearch = record
    Pid: Cardinal;
    Found: Boolean;
  end;
  PWindowSearch = ^TWindowSearch;

/// <summary>EnumWindows: hält beim ersten sichtbaren Fenster ohne Besitzer des gesuchten Prozesses an.</summary>
function FindWindowOf(AWindow: HWND; AParam: LPARAM): BOOL; stdcall;
var
  mSearch: PWindowSearch;
  mPid: DWORD;
begin
  mSearch := PWindowSearch(AParam);
  GetWindowThreadProcessId(AWindow, @mPid);
  if (mPid = mSearch.Pid) and IsWindowVisible(AWindow) and (GetWindow(AWindow, GW_OWNER) = 0) then
  begin
    mSearch.Found := True;
    Exit(False);
  end;
  Result := True;
end;

class function TAtlasLaunchPrograms.HasMainWindow(APid: Cardinal): Boolean;
var
  mSearch: TWindowSearch;
begin
  mSearch.Pid := APid;
  mSearch.Found := False;
  EnumWindows(@FindWindowOf, LPARAM(@mSearch));
  Result := mSearch.Found;
end;

end.
