/// <summary>Zugang zum Server der Versionsverwaltung ohne Prozess: Zustand aus Exit-Code und Fehlerkennungen,
/// Umgebung ohne Rückfragen (#1287).</summary>
/// <remarks>
/// - State ordnet Exit-Code und feste Fehlerkennungen aus stderr von git bzw.
///   svn einem Zustand zu (erreichbar, Anmeldung nötig, nicht erreichbar, kein
///   Server). stderr wird nur durchsucht, nie weitergegeben oder protokolliert.
/// - OutcomeOf macht daraus das Ergebnis eines Aufrufs: „Anmeldung nötig“ wird
///   TAtlasVcsOutcome.LoginNeeded, damit fetch, pull und push (#755, #762, #764)
///   nicht still scheitern.
/// - NoPromptEnvironment ergänzt die Umgebung jedes Prozesses um
///   GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never: git und Git Credential
///   Manager fragen nie nach Zugangsdaten (der Prozessläufer ist unsichtbar).
/// - BytesEnvironment setzt LC_ALL=C, SvnPathMissing erkennt einen fehlenden
///   Pfad auf dem Server.
/// Auch der Server übersetzt diese Unit (über Atlas.VersionControl.Repository.Tools); deshalb
/// nur RTL und Atlas.VersionControl.Repository.Contract.</remarks>
unit Atlas.VersionControl.Repository.ServerAccess;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
  TAtlasVcsServerAccess = class
  public
    /// <summary>Zustand aus dem Ergebnis eines Aufrufs von git (AKind Git) bzw. svn (AKind Svn), der mit dem
    /// Server spricht. Ok mit Exit-Code 0 = Reachable; TimedOut = Unreachable.</summary>
    class function State(AKind: TAtlasVcsKind; const AResult: TAtlasVcsRunResult): TAtlasVcsServerState; static;
    /// <summary>Ergebnis eines Aufrufs mit dem Server: wie TAtlasVcsCommand.Run (Failed bei Exit-Code ungleich
    /// 0), aber LoginNeeded, wenn die Anmeldung fehlt.</summary>
    class function OutcomeOf(AKind: TAtlasVcsKind; const AResult: TAtlasVcsRunResult): TAtlasVcsOutcome; static;
    /// <summary>Meldet svn, dass es den gefragten Pfad in dieser Revision nicht gibt? False, wenn dabei der Server
    /// nicht zu erreichen war.</summary>
    class function SvnPathMissing(const AResult: TAtlasVcsRunResult): Boolean; static;
    /// <summary>AEnvironment (Einträge NAME=Wert) mit GIT_TERMINAL_PROMPT=0 und GCM_INTERACTIVE=never;
    /// vorhandene Einträge gleichen Namens (Groß-/Kleinschreibung egal) werden ersetzt.</summary>
    class function NoPromptEnvironment(const AEnvironment: TArray<string>): TArray<string>; static;
    /// <summary>AEnvironment mit LC_ALL=C: git vergleicht einzelne Bytes statt Zeichen; ein vorhandenes LC_ALL wird
    /// ersetzt.</summary>
    class function BytesEnvironment(const AEnvironment: TArray<string>): TArray<string>; static;
    /// <summary>Name eines Eintrags NAME=Wert; '' ohne „=“ (Einträge wie „=C:=C:\“ bleiben unberührt).</summary>
    class function VariableName(const AEntry: string): string; static;
  end;

implementation

const
  // Variablen, die jeder Prozess der Versionsverwaltung bekommt.
  cNoPromptVariables: array[0..1] of string = ('GIT_TERMINAL_PROMPT=0', 'GCM_INTERACTIVE=never');
  // git: Anmeldung fehlt oder wird abgelehnt (HTTPS, Credential Manager, SSH); englisch und deutsch, weil git
  // seine eigenen Meldungen übersetzt (curl und ssh nicht).
  cGitLogin: array[0..13] of string = ('authentication failed', 'could not read username',
    'could not read password', 'terminal prompts disabled', 'http basic: access denied',
    'permission denied (publickey', 'the requested url returned error: 401',
    'the requested url returned error: 403', 'invalid username or password', 'access denied',
    'authentifizierung', 'benutzername', 'passwort', 'terminal-prompts deaktiviert');
  // git: Server nicht erreichbar.
  cGitUnreachable: array[0..8] of string = ('could not resolve host', 'could not resolve hostname',
    'failed to connect', 'connection refused', 'connection timed out', 'operation timed out',
    'network is unreachable', 'no route to host', 'connection reset');
  // git: kein Remote.
  cGitNoServer: array[0..4] of string = ('does not appear to be a git repository', 'no such remote',
    'no remote repository specified', 'scheint kein git-repository zu sein', 'kein solches remote'); // german-ok
  // svn: Anmeldung fehlt oder Zertifikat muss bestätigt werden.
  cSvnLogin: array[0..3] of string = ('e170001', 'e215004', 'e215000', 'e230001');
  // svn: Server nicht erreichbar.
  cSvnUnreachable: array[0..9] of string = ('e170013', 'e175002', 'e670002', 'e670008', 'e731001', 'e731004',
    'e730060', 'e730061', 'e730065', 'e730110');
  // svn: Pfad oder Knoten fehlt in der gefragten Revision; "svn cat" schreibt ihn als Warnung (W…).
  cSvnPathMissing: array[0..5] of string = ('e160013', 'w160013', 'e195012', 'w195012', 'e155010', 'w155010');
  // svn: keine Arbeitskopie bzw. keine Repository-Wurzel.
  cSvnNoServer: array[0..2] of string = ('e155007', 'e155010', 'e200009');

function HasAny(const AText: string; const AMarkers: array of string): Boolean;
var
  mMarker: string;
begin
  Result := False;
  for mMarker in AMarkers do
  begin
    if Pos(mMarker, AText) > 0 then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Zustand allein aus dem Ergebnis des Aufrufs; False, wenn er (Ok, Exit-Code ungleich 0) aus der Meldung
/// folgt.</summary>
function OutcomeState(const AResult: TAtlasVcsRunResult; out AState: TAtlasVcsServerState): Boolean;
begin
  Result := True;
  case AResult.Outcome of
    TAtlasVcsOutcome.Ok:
      begin
        AState := TAtlasVcsServerState.Reachable;
        Result := AResult.ExitCode = 0;
      end;
    TAtlasVcsOutcome.TimedOut:
      AState := TAtlasVcsServerState.Unreachable;
    TAtlasVcsOutcome.ToolMissing:
      AState := TAtlasVcsServerState.ToolMissing;
    TAtlasVcsOutcome.NoWorkingCopy:
      AState := TAtlasVcsServerState.NoServer;
    TAtlasVcsOutcome.LoginNeeded:
      AState := TAtlasVcsServerState.LoginNeeded;
  else
    AState := TAtlasVcsServerState.Failed;
  end;
end;

/// <summary>Zustand aus der Fehlermeldung von svn (klein geschrieben).</summary>
function SvnState(const AText: string): TAtlasVcsServerState;
begin
  // Feste Fehlerkennungen (svn: E170001: …); die Anmeldung zuerst, weil svn mehrere Zeilen schreibt.
  Result := TAtlasVcsServerState.Failed;
  if HasAny(AText, cSvnLogin) then
  begin
    Result := TAtlasVcsServerState.LoginNeeded;
  end
  else if HasAny(AText, cSvnUnreachable) then
  begin
    Result := TAtlasVcsServerState.Unreachable;
  end
  else if HasAny(AText, cSvnNoServer) then
  begin
    Result := TAtlasVcsServerState.NoServer;
  end;
end;

/// <summary>Zustand aus der Fehlermeldung von git (klein geschrieben).</summary>
function GitState(const AText: string): TAtlasVcsServerState;
begin
  // git endet bei Fehlern mit dem Server mit 128; die Meldung unterscheidet die Ursache.
  Result := TAtlasVcsServerState.Failed;
  if HasAny(AText, cGitNoServer) then
  begin
    Result := TAtlasVcsServerState.NoServer;
  end
  else if HasAny(AText, cGitLogin) then
  begin
    Result := TAtlasVcsServerState.LoginNeeded;
  end
  else if HasAny(AText, cGitUnreachable) then
  begin
    Result := TAtlasVcsServerState.Unreachable;
  end;
end;

{ TAtlasVcsServerAccess }

class function TAtlasVcsServerAccess.State(AKind: TAtlasVcsKind;
  const AResult: TAtlasVcsRunResult): TAtlasVcsServerState;
begin
  if OutcomeState(AResult, Result) then
  begin
    Exit;
  end;
  case AKind of
    TAtlasVcsKind.Svn:
      Result := SvnState(LowerCase(AResult.ErrorText));
    TAtlasVcsKind.Git:
      Result := GitState(LowerCase(AResult.ErrorText));
  else
    Result := TAtlasVcsServerState.Failed;
  end;
end;

class function TAtlasVcsServerAccess.SvnPathMissing(const AResult: TAtlasVcsRunResult): Boolean;
var
  mText: string;
begin
  mText := LowerCase(AResult.ErrorText);
  // Eine falsche Adresse des Repositorys meldet svn mit beiden Kennungen: Dann sagt der fehlende Pfad nichts.
  Result := (AResult.Outcome = TAtlasVcsOutcome.Ok) and (AResult.ExitCode <> 0) and
    HasAny(mText, cSvnPathMissing) and not HasAny(mText, cSvnUnreachable);
end;

class function TAtlasVcsServerAccess.OutcomeOf(AKind: TAtlasVcsKind;
  const AResult: TAtlasVcsRunResult): TAtlasVcsOutcome;
begin
  Result := AResult.Outcome;
  if (Result <> TAtlasVcsOutcome.Ok) or (AResult.ExitCode = 0) then
  begin
    Exit;
  end;
  Result := TAtlasVcsOutcome.Failed;
  if State(AKind, AResult) = TAtlasVcsServerState.LoginNeeded then
  begin
    Result := TAtlasVcsOutcome.LoginNeeded;
  end;
end;

/// <summary>AEnvironment mit den Einträgen AVariables; vorhandene gleichen Namens werden ersetzt.</summary>
function WithVariables(const AEnvironment: TArray<string>; const AVariables: array of string): TArray<string>;
var
  mEntry, mVariable: string;
  mReplaced: Boolean;
begin
  Result := nil;
  for mEntry in AEnvironment do
  begin
    mReplaced := False;
    for mVariable in AVariables do
    begin
      if SameText(TAtlasVcsServerAccess.VariableName(mEntry), TAtlasVcsServerAccess.VariableName(mVariable)) then
      begin
        mReplaced := True;
      end;
    end;
    if not mReplaced then
    begin
      Result := Result + [mEntry];
    end;
  end;
  for mVariable in AVariables do
  begin
    Result := Result + [mVariable];
  end;
end;

class function TAtlasVcsServerAccess.NoPromptEnvironment(const AEnvironment: TArray<string>): TArray<string>;
begin
  Result := WithVariables(AEnvironment, cNoPromptVariables);
end;

class function TAtlasVcsServerAccess.BytesEnvironment(const AEnvironment: TArray<string>): TArray<string>;
begin
  Result := WithVariables(AEnvironment, ['LC_ALL=C']);
end;

class function TAtlasVcsServerAccess.VariableName(const AEntry: string): string;
var
  mAt: Integer;
begin
  // Einträge der Laufwerke („=C:=C:\…“) sind keine Variablen.
  if AEntry.StartsWith('=') then
  begin
    Exit('');
  end;
  mAt := Pos('=', AEntry);
  if mAt <= 1 then
  begin
    Exit('');
  end;
  Result := Copy(AEntry, 1, mAt - 1);
end;

end.
