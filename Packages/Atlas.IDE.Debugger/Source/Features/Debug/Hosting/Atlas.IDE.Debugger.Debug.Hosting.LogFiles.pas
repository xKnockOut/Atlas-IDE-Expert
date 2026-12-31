/// <summary>Logdateien des Startprofils im Ereignisprotokoll: Mitlesen starten, Zeilen abholen, Liste bearbeiten.
/// </summary>
/// <remarks>
/// Logdateien des Startprofils im Ereignisprotokoll (#4002): Beim Start der Sitzung liest je Datei des aktiven Profils
/// ein Thread (TAtlasIdeLogReader) ab ihrem Ende mit, nach dem Ende der Sitzung noch den Rest. Makros wie in den
/// Projektoptionen, dazu OUTPUTDIR und OUTPUTPATH der Ausgabedatei. Ohne eingetragene Datei läuft nichts. Ein
/// Startverbund kündigt jedes Programm mit Projekt und Profil an (Announce); die Dateien des zweiten und jedes weiteren
/// kommen zur laufenden Sitzung dazu. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.LogFiles;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.StartProfiles.LogFiles,
  Atlas.IDE.Debugger.Debug.Hosting.LogReader;

type
  /// <summary>Liest die Logdateien des Startprofils während der Debug-Sitzung mit.</summary>
  TAtlasIdeDebugLogFiles = class
  private class var
    /// <summary>Lesende Threads: je Datei dieser Sitzung einer und frühere, die ihren Rest noch lesen.</summary>
    FReaders: TObjectList<TAtlasIdeLogReader>;
    /// <summary>Programme dieser Sitzung und angekündigte.</summary>
    FPrograms: TAtlasStartLogPrograms;
    /// <summary>Liest die Logdateien von AProgram mit, außer denen, die schon jemand liest; je Datei eine Meldung.
    /// </summary>
    class function Follow(const AProgram: TAtlasStartLogProgram): TArray<string>; static;
  public
    /// <summary>Der Startverbund startet das Projekt AProject gleich mit dem Startprofil AProfile ('' = das aktive).
    /// </summary>
    class procedure Announce(const AProject, AProfile: string); static;
    /// <summary>Der Lauf des Startverbunds ist zu Ende: Die nächste Sitzung startet wieder die IDE.</summary>
    class procedure Withdraw; static;
    /// <summary>Neue Sitzung mit den angekündigten Programmen, ohne solche mit dem Projekt der Sitzung; FollowNew
    /// liest dann ihre Logdateien. Threads, die schon laufen, lesen nur noch ihren Rest.</summary>
    class procedure StartSession; static;
    /// <summary>Alle Programme der laufenden Sitzung noch einmal für FollowNew: Liste geändert oder Mitlesen wieder
    /// eingeschaltet.</summary>
    class procedure Restart; static;
    /// <summary>Liest ab jetzt die Logdateien der Programme mit, die seit dem letzten Aufruf dazukamen; liefert je
    /// Datei eine Meldung für das Protokoll.</summary>
    class function FollowNew: TArray<string>; static;
    /// <summary>Die Sitzung ist beendet: den Rest noch lesen.</summary>
    class procedure EndSession; static;
    /// <summary>Neue Zeilen aller Dateien seit dem letzten Aufruf.</summary>
    class function NewLines: TArray<string>; static;
    /// <summary>Liest noch ein Thread?</summary>
    class function Busy: Boolean; static;
    /// <summary>Zeigt den Dialog zu den Logdateien des Startprofils; True, wenn die Liste gespeichert ist. Fehler gehen
    /// als Meldung an AMessage.</summary>
    class function Edit(const AMessage: TProc<string>): Boolean; static;
    /// <summary>Bricht das Mitlesen ab; wartet auf hängende Dateizugriffe höchstens bis zur Zeitgrenze.</summary>
    class procedure Release; static;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  ToolsAPI,
  Atlas.WinBase.Files,
  Atlas.Plugin.Projects.PathCheck,
  Atlas.Plugin.StartProfiles.Store,
  Atlas.IDE.Debugger.Debug.Contract.LogTail,
  Atlas.IDE.Debugger.Debug.Hosting.Host,
  Atlas.IDE.Debugger.Debug.Hosting.EventLogTexts,
  Atlas.IDE.Debugger.Debug.Hosting.LogFilesDialog,
  Atlas.IDE.Debugger.Debug.Hosting.Session,
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic;

/// <summary>Programm, dessen Liste der Dialog zeigt: das erste der laufenden Sitzung (APrograms), sonst das aktive
/// Projekt mit seinem aktiven Profil; ohne Projekt leer.</summary>
function ProgramToEdit(const APrograms: TAtlasStartLogPrograms): TAtlasStartLogProgram;
var
  mProject: IOTAProject;
begin
  if TAtlasIdeDebugSession.Active and APrograms.First(Result) then
  begin
    Exit;
  end;
  Result := Default(TAtlasStartLogProgram);
  mProject := TAtlasDebugHostSlot.Get.ActiveProject();
  if mProject <> nil then
  begin
    Result.Project := mProject.FileName;
  end;
end;

/// <summary>Stand der Startprofile von AProject, frisch gelesen.</summary>
function StateOf(const AProject: string): TAtlasStartProfileState;
begin
  Result := TAtlasStartProfiles.Load(TAtlasDebugHostSlot.Get.StartFolder(), AProject);
end;

/// <summary>Logdateien, die für den Start von AProgram gelten.</summary>
function ListOf(const AProgram: TAtlasStartLogProgram): TAtlasStartLogFileList;
begin
  Result := TAtlasStartLogFiles.ForProfile(TAtlasDebugHostSlot.Get.TeamFor(AProgram.Project),
    StateOf(AProgram.Project), AProgram.Profile);
end;

/// <summary>Werte der Makros von AProject samt Ausgabedatei; nil, wenn das Projekt nicht geöffnet ist.</summary>
function MacrosOf(const AProject: string): TAtlasPathVariable;
var
  mProject: IOTAProject;
  mMacros: TAtlasPathMacros;
begin
  Result := nil;
  mProject := TAtlasDebugHostSlot.Get.FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  mMacros := TAtlasDebugHostSlot.Get.Macros(TAtlasDebugHostSlot.Get.ReadContext(mProject));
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
function NewTail(const AFileName: string): IAtlasLogTail;
begin
  Result := TAtlasDebugLogTailSlot.Get.NewLogTail(AFileName,
    function(const AName: string; out AMissing: Boolean; out AStamp: TAtlasLogStamp): TStream
    begin
      Result := TAtlasSharedRead.OpenStream(AName);
      // Der Fehler des Öffnens selbst: Ein zweiter Zugriff könnte auf dem Netzlaufwerk noch einmal so lange hängen.
      AMissing := (Result = nil) and IsMissing(AName, GetLastError);
      TAtlasSharedRead.Identify(Result, AStamp.FileId, AStamp.Written);
    end, Integer(GetACP));
end;

{ TAtlasIdeDebugLogFiles }

class procedure TAtlasIdeDebugLogFiles.Announce(const AProject, AProfile: string);
begin
  FPrograms.Announce(TAtlasStartLogProgram.Create(AProject, AProfile), TAtlasIdeDebugSession.Active);
end;

class procedure TAtlasIdeDebugLogFiles.Withdraw;
begin
  FPrograms.Withdraw;
end;

class procedure TAtlasIdeDebugLogFiles.StartSession;
begin
  EndSession;
  FPrograms.StartSession(TAtlasIdeDebugSession.LaunchProject);
end;

class procedure TAtlasIdeDebugLogFiles.Restart;
begin
  EndSession;
  FPrograms.Restart;
end;

class function TAtlasIdeDebugLogFiles.FollowNew: TArray<string>;
var
  mProgram: TAtlasStartLogProgram;
begin
  Result := nil;
  while FPrograms.Next(mProgram) do
  begin
    Result := Result + Follow(mProgram);
  end;
end;

class function TAtlasIdeDebugLogFiles.Follow(const AProgram: TAtlasStartLogProgram): TArray<string>;
var
  mFile: TAtlasStartLogFile;
begin
  Result := nil;
  if FReaders = nil then
  begin
    FReaders := TObjectList<TAtlasIdeLogReader>.Create(True);
  end;
  for mFile in TAtlasStartLogFiles.Resolve(ListOf(AProgram), MacrosOf(AProgram.Project)) do
  begin
    if mFile.FileName = '' then
    begin
      Result := Result + [StartText(mFile)];
    end
    else if FPrograms.AddFile(mFile.FileName) then
    begin
      Result := Result + [StartText(mFile)];
      FReaders.Add(TAtlasIdeLogReader.Create(NewTail(mFile.FileName)));
    end;
  end;
end;

class procedure TAtlasIdeDebugLogFiles.EndSession;
var
  mReader: TAtlasIdeLogReader;
begin
  if FReaders <> nil then
  begin
    for mReader in FReaders do
    begin
      mReader.Finish;
    end;
  end;
end;

class function TAtlasIdeDebugLogFiles.NewLines: TArray<string>;
var
  mIndex: Integer;
  mEnded: Boolean;
begin
  Result := nil;
  if FReaders = nil then
  begin
    Exit;
  end;
  mIndex := 0;
  while mIndex < FReaders.Count do
  begin
    // Vor dem Abholen gefragt: Ist der Thread zu Ende, kommt nach diesen Zeilen nichts mehr.
    mEnded := FReaders[mIndex].Finished;
    Result := Result + FReaders[mIndex].TakeLines;
    if mEnded then
    begin
      FReaders.Delete(mIndex);
    end
    else
    begin
      Inc(mIndex);
    end;
  end;
end;

class function TAtlasIdeDebugLogFiles.Busy: Boolean;
begin
  Result := (FReaders <> nil) and (FReaders.Count > 0);
end;

class function TAtlasIdeDebugLogFiles.Edit(const AMessage: TProc<string>): Boolean;
var
  mProgram: TAtlasStartLogProgram;
  mList: TAtlasStartLogFileList;
  mFiles: TArray<string>;
  mState: TAtlasStartProfileState;
begin
  Result := False;
  mProgram := ProgramToEdit(FPrograms);
  if mProgram.Project = '' then
  begin
    if Assigned(AMessage) then
    begin
      AMessage(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesNoProject));
    end;
    Exit;
  end;
  mList := ListOf(mProgram);
  if not TAtlasLogFilesDialog.Execute(mList, MacrosOf(mProgram.Project), mFiles) then
  begin
    Exit;
  end;
  mState := StateOf(mProgram.Project);
  Result := TAtlasStartLogFiles.Put(mState, mList, mFiles) and
    TAtlasStartProfiles.Save(TAtlasDebugHostSlot.Get.StartFolder(), mState);
  if not Result and Assigned(AMessage) then
  begin
    AMessage(TAtlasEventLogStrings.Text(TAtlasEventLogTextId.LogFilesNotSaved));
  end;
end;

class procedure TAtlasIdeDebugLogFiles.Release;
var
  mReaders: TArray<TAtlasIdeLogReader>;
begin
  FPrograms := Default(TAtlasStartLogPrograms);
  if FReaders = nil then
  begin
    Exit;
  end;
  // Ab hier gibt StopAll die Threads frei, auch einen, dessen Dateizugriff noch hängt.
  mReaders := FReaders.ToArray;
  FReaders.OwnsObjects := False;
  FreeAndNil(FReaders);
  TAtlasIdeLogReader.StopAll(mReaders, HInstance);
end;

end.
