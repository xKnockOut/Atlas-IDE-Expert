/// <summary>Logdateien des Startprofils im Ereignisprotokoll: Mitlesen starten, Zeilen abholen, Liste bearbeiten.
/// </summary>
/// <remarks>
/// Logdateien des Startprofils im Ereignisprotokoll (#4002): Beim Start der Sitzung liest je Datei des aktiven Profils
/// ein Thread (IAtlasLogReaders) ab ihrem Ende mit, nach dem Ende der Sitzung noch den Rest. Makros wie in den
/// Projektoptionen, dazu OUTPUTDIR und OUTPUTPATH der Ausgabedatei. Ohne eingetragene Datei läuft nichts. Ein
/// Startverbund kündigt jedes Programm mit Projekt und Profil an (Announce); die Dateien des zweiten und jedes weiteren
/// kommen zur laufenden Sitzung dazu. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogFiles;

interface

uses
  System.SysUtils,
  Atlas.Plugin.StartProfiles.LogFiles,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Hosting.Context;

type
  /// <summary>Liest die Logdateien des Startprofils während der Debug-Sitzung mit.</summary>
  TAtlasIdeDebugLogFiles = class
  private
    FDebug: TAtlasDebugContext;
    /// <summary>Lesende Threads: je Datei dieser Sitzung einer und frühere, die ihren Rest noch lesen.</summary>
    FReaders: IAtlasLogReaders;
    /// <summary>Programme dieser Sitzung und angekündigte.</summary>
    FPrograms: TAtlasStartLogPrograms;
    /// <summary>Liest die Logdateien von AProgram mit, außer denen, die schon jemand liest; je Datei eine Meldung.
    /// </summary>
    function Follow(const AProgram: TAtlasStartLogProgram): TArray<string>;
  public
    /// <summary>Legt den Teil an; er arbeitet mit den übergebenen Diensten und gibt sie nicht frei.</summary>
    constructor Create(ADebug: TAtlasDebugContext);
    /// <summary>Der Startverbund startet das Projekt AProject gleich mit dem Startprofil AProfile ('' = das aktive).
    /// </summary>
    procedure Announce(const AProject, AProfile: string);
    /// <summary>Der Lauf des Startverbunds ist zu Ende: Die nächste Sitzung startet wieder die IDE.</summary>
    procedure Withdraw;
    /// <summary>Neue Sitzung mit den angekündigten Programmen, ohne solche mit dem Projekt der Sitzung; FollowNew
    /// liest dann ihre Logdateien. Threads, die schon laufen, lesen nur noch ihren Rest.</summary>
    procedure StartSession;
    /// <summary>Alle Programme der laufenden Sitzung noch einmal für FollowNew: Liste geändert oder Mitlesen wieder
    /// eingeschaltet. Dateien, die schon jemand mitliest, liest er weiter.</summary>
    procedure Restart;
    /// <summary>Liest ab jetzt die Logdateien der Programme mit, die seit dem letzten Aufruf dazukamen; liefert je
    /// neuer Datei eine Meldung für das Protokoll. Dateien, die nach Restart niemand mehr nennt, werden nicht weiter
    /// mitgelesen.</summary>
    function FollowNew: TArray<string>;
    /// <summary>Die Sitzung ist beendet: den Rest noch lesen.</summary>
    procedure EndSession;
    /// <summary>Neue Zeilen aller Dateien seit dem letzten Aufruf.</summary>
    function NewLines: TArray<string>;
    /// <summary>Liest noch ein Thread?</summary>
    function Busy: Boolean;
    /// <summary>Zeigt den Dialog zu den Logdateien des Startprofils; True, wenn die Liste gespeichert ist. Fehler gehen
    /// als Meldung an AMessage.</summary>
    function Edit(const AMessage: TProc<string>): Boolean;
    /// <summary>Bricht das Mitlesen ab; wartet auf hängende Dateizugriffe höchstens bis zur Zeitgrenze.</summary>
    procedure Release;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  ToolsAPI,
  Atlas.WinBase.Files,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LogFilesDialog;

/// <summary>Programm, dessen Liste der Dialog zeigt: das erste der laufenden Sitzung (APrograms), sonst das aktive
/// Projekt mit seinem aktiven Profil; ohne Projekt leer.</summary>
function ProgramToEdit(ADebug: TAtlasDebugContext; const APrograms: TAtlasStartLogPrograms): TAtlasStartLogProgram;
var
  mProject: IOTAProject;
begin
  if ADebug.Session.Active and APrograms.First(Result) then
  begin
    Exit;
  end;
  Result := Default(TAtlasStartLogProgram);
  mProject := ADebug.Host.ActiveProject();
  if mProject <> nil then
  begin
    Result.Project := mProject.FileName;
  end;
end;

/// <summary>Stand der Startprofile von AProject, frisch gelesen.</summary>
function StateOf(ADebug: TAtlasDebugContext; const AProject: string): TAtlasStartProfileState;
begin
  Result := TAtlasStartProfiles.Load(ADebug.Host.StartFolder(), AProject);
end;

/// <summary>Logdateien, die für den Start von AProgram gelten.</summary>
function ListOf(ADebug: TAtlasDebugContext; const AProgram: TAtlasStartLogProgram): TAtlasStartLogFileList;
begin
  Result := TAtlasStartLogFiles.ForProfile(ADebug.Host.TeamFor(AProgram.Project),
    StateOf(ADebug, AProgram.Project), AProgram.Profile);
end;

/// <summary>Werte der Makros von AProject samt Ausgabedatei; nil, wenn das Projekt nicht geöffnet ist.</summary>
function MacrosOf(ADebug: TAtlasDebugContext; const AProject: string): TAtlasPathVariable;
var
  mProject: IOTAProject;
  mMacros: TAtlasPathMacros;
begin
  Result := nil;
  mProject := ADebug.Host.FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  mMacros := ADebug.Host.Macros(ADebug.Host.ReadContext(mProject));
  if mProject.ProjectOptions <> nil then
  begin
    mMacros.AddOutput(mProject.ProjectOptions.TargetName);
  end;
  Result := mMacros.Variable();
end;

/// <summary>Meldung im Protokoll zur Logdatei AFile.</summary>
function StartText(const AFile: TAtlasStartLogFile): string;
begin
  if AFile.UnknownMacro <> '' then
  begin
    Result := TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.LogFilesSkipped, [AFile.UnknownMacro, AFile.Entry]);
  end
  else
  begin
    Result := TAtlasEventLogStrings.Fmt(TAtlasEventLogTextId.LogFilesFollowing, [AFile.FileName]);
  end;
end;

/// <summary>Heißt AError beim Öffnen von AFileName, dass es die Datei sicher nicht gibt? Eine gesperrte Datei und eine
/// auf einem gerade nicht erreichbaren Netzlaufwerk zählen nicht dazu.</summary>
function IsMissing(const AFileName: string; AError: Cardinal): Boolean;
var
  mRoot: string;
begin
  Result := AError = ERROR_FILE_NOT_FOUND;
  if AError = ERROR_PATH_NOT_FOUND then
  begin
    // Auch ein nicht verbundener Laufwerksbuchstabe meldet „Pfad nicht gefunden“, nicht nur ein fehlender Ordner.
    mRoot := IncludeTrailingPathDelimiter(ExtractFileDrive(AFileName));
    Result := GetFileAttributes(PChar(mRoot)) <> INVALID_FILE_ATTRIBUTES;
  end;
end;

/// <summary>Mitlesen der Datei AFileName, geöffnet ohne ihren Schreiber zu stören.</summary>
function NewTail(ADebug: TAtlasDebugContext; const AFileName: string): IAtlasLogTail;
begin
  Result := ADebug.StopLogic.LogTail.NewLogTail(AFileName,
    function(const AName: string; out AMissing: Boolean; out AStamp: TAtlasLogStamp): TStream
    begin
      Result := TAtlasSharedRead.OpenStream(AName);
      // Der Fehler des Öffnens selbst: Ein zweiter Zugriff könnte auf dem Netzlaufwerk noch einmal so lange hängen.
      AMissing := (Result = nil) and IsMissing(AName, GetLastError);
      TAtlasSharedRead.Identify(Result, AStamp.FileId, AStamp.Written);
    end,
    function(const AName: string; out ASight: TAtlasLogSight): Boolean
    begin
      Result := TAtlasSharedRead.Look(AName, ASight.Size, ASight.Written);
    end, Integer(GetACP));
end;

{ TAtlasIdeDebugLogFiles }

constructor TAtlasIdeDebugLogFiles.Create(ADebug: TAtlasDebugContext);
begin
  inherited Create;
  FDebug := ADebug;
end;

procedure TAtlasIdeDebugLogFiles.Announce(const AProject, AProfile: string);
begin
  FPrograms.Announce(TAtlasStartLogProgram.Create(AProject, AProfile), FDebug.Session.Active);
end;

procedure TAtlasIdeDebugLogFiles.Withdraw;
begin
  FPrograms.Withdraw;
end;

procedure TAtlasIdeDebugLogFiles.StartSession;
begin
  EndSession;
  FPrograms.StartSession(FDebug.Session.Launch.Project);
end;

procedure TAtlasIdeDebugLogFiles.Restart;
begin
  FPrograms.Restart;
end;

function TAtlasIdeDebugLogFiles.FollowNew: TArray<string>;
var
  mProgram: TAtlasStartLogProgram;
begin
  Result := nil;
  while FPrograms.Next(mProgram) do
  begin
    Result := Result + Follow(mProgram);
  end;
  if FReaders <> nil then
  begin
    FReaders.KeepOnly(FPrograms.Files);
  end;
end;

function TAtlasIdeDebugLogFiles.Follow(const AProgram: TAtlasStartLogProgram): TArray<string>;
var
  mFile: TAtlasStartLogFile;
begin
  Result := nil;
  if FReaders = nil then
  begin
    FReaders := FDebug.StopLogic.LogTail.NewReaders;
  end;
  for mFile in TAtlasStartLogFiles.Resolve(ListOf(FDebug, AProgram), MacrosOf(FDebug, AProgram.Project)) do
  begin
    if mFile.FileName = '' then
    begin
      Result := Result + [StartText(mFile)];
    end
    else if FPrograms.AddFile(mFile.FileName) and not FReaders.Follows(mFile.FileName) then
    begin
      Result := Result + [StartText(mFile)];
      FReaders.Add(NewTail(FDebug, mFile.FileName));
    end;
  end;
end;

procedure TAtlasIdeDebugLogFiles.EndSession;
begin
  if FReaders <> nil then
  begin
    FReaders.Finish;
  end;
end;

function TAtlasIdeDebugLogFiles.NewLines: TArray<string>;
begin
  Result := nil;
  if FReaders <> nil then
  begin
    Result := FReaders.TakeLines;
  end;
end;

function TAtlasIdeDebugLogFiles.Busy: Boolean;
begin
  Result := (FReaders <> nil) and FReaders.Busy;
end;

function TAtlasIdeDebugLogFiles.Edit(const AMessage: TProc<string>): Boolean;
var
  mProgram: TAtlasStartLogProgram;
  mList: TAtlasStartLogFileList;
  mFiles: TArray<string>;
  mState: TAtlasStartProfileState;
begin
  Result := False;
  mProgram := ProgramToEdit(FDebug, FPrograms);
  if mProgram.Project = '' then
  begin
    if Assigned(AMessage) then
    begin
      AMessage(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesNoProject));
    end;
    Exit;
  end;
  mList := ListOf(FDebug, mProgram);
  if not TAtlasLogFilesDialog.Execute(mList, MacrosOf(FDebug, mProgram.Project), mFiles) then
  begin
    Exit;
  end;
  mState := StateOf(FDebug, mProgram.Project);
  Result := TAtlasStartLogFiles.Put(mState, mList, mFiles) and
    TAtlasStartProfiles.Save(FDebug.Host.StartFolder(), mState);
  if not Result and Assigned(AMessage) then
  begin
    AMessage(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesNotSaved));
  end;
end;

procedure TAtlasIdeDebugLogFiles.Release;
begin
  FPrograms := Default(TAtlasStartLogPrograms);
  if FReaders <> nil then
  begin
    FReaders.StopAll(HInstance);
    FReaders := nil;
  end;
end;

end.
