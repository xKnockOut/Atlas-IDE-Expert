/// <summary>Startoptionen eines Projekts in der IDE: Parameter, Arbeitsordner, Host-Anwendung und Umgebung.</summary>
/// <remarks>
/// Startoptionen eines Projekts in der IDE (#575, #585, #1455): Base kapselt
/// das Lesen und Schreiben von Parametern, Arbeitsordner, Host-Anwendung und
/// Umgebung der aktiven Konfiguration für die aktive Plattform (wie Start ›
/// Parameter, #396) und das Auslösen von „Start“ bzw. „Ohne Debugger
/// starten“. Zwei Module nutzen das: die Startprofile (Modul Build, #575) und
/// „Test debuggen“ (Modul Tests, #585). Deshalb liegt es in Base und nicht in
/// einem der beiden; ein Modul kennt das andere nicht (Modulregel 9).
/// - Vorübergehende Startparameter (Test debuggen, #585): RunTemporary merkt
///   die Startoptionen in der lokalen Datei der Startprofile ("temporary"),
///   schreibt die neuen Parameter, macht das Projekt aktiv und löst „Start“
///   aus; EndTemporary stellt sie zurück. Solange sie gelten
///   (TemporaryProject), setzen die Startprofile das aktive Profil nicht
///   wieder. Bleibt ein Eintrag nach einem Absturz stehen, stellt
///   RecoverTemporary ihn zurück. Das geht auch ohne Startprofile.
/// - Meldungen in der Meldungsansicht (Gruppe Atlas, über TAtlasIdeMessages), nie als Dialog; das
///   Protokoll bekommt keine Parameter oder Pfade.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Platform.StartOptions;

interface

uses
  System.SysUtils,
  System.Actions,
  ToolsAPI,
  Atlas.Plugin.StartProfiles.Store;

type
  TAtlasIdeStartOptions = class
  private class var
    /// <summary>Projekt mit vorübergehenden Startparametern (#585); '' ohne.</summary>
    FTemporary: string;
  private
    /// <summary>Aktive Konfiguration des Projekts AProject; nil ohne Projekt oder Konfigurationen.</summary>
    class function BuildConfiguration(const AProject: IOTAProject): IOTABuildConfiguration; static;
  public
    /// <summary>Ordner der lokalen Datei der Startprofile (je Projekt eine).</summary>
    class function Folder: string; static;
    /// <summary>Meldung in der Meldungsansicht, Gruppe Atlas.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Läuft ein Prozess im Debugger?</summary>
    class function Debugging: Boolean; static;
    /// <summary>Geöffnetes Projekt AFileName; nil, wenn es nicht offen ist.</summary>
    class function FindProject(const AFileName: string): IOTAProject; static;
    /// <summary>Projekt AFileName, bei Bedarf zur offenen Projektgruppe hinzu geöffnet (#2895); nil, wenn die Datei
    /// fehlt oder die IDE sie nicht öffnet.</summary>
    class function OpenProject(const AFileName: string): IOTAProject; static;
    /// <summary>Öffnet das Projekt oder die Projektgruppe AFileName, wenn sie nicht schon offen ist; eine
    /// Projektgruppe ersetzt die offene (#4381). False, wenn die Datei fehlt oder die IDE sie nicht öffnet.</summary>
    class function OpenProjectFile(const AFileName: string): Boolean; static;
    /// <summary>Aktives Projekt, nur gespeicherte .dproj (die lokale Datei hängt am Pfad); sonst nil.</summary>
    class function ActiveProject: IOTAProject; static;
    /// <summary>AProject zum aktiven Projekt der Gruppe machen („Start“ startet das aktive Projekt).</summary>
    class procedure MakeActive(const AProject: IOTAProject); static;
    /// <summary>Startoptionen roh, ohne geerbte Werte; False, wenn die Konfiguration fehlt.</summary>
    class function ReadOptions(const AProject: IOTAProject; out AOptions: TAtlasStartOptions): Boolean; static;
    /// <summary>Startoptionen schreiben, nur bei Abweichung (sonst gälte das Projekt bei jedem Wechsel als
    /// geändert). False mit Grund.</summary>
    class function WriteOptions(const AProject: IOTAProject; const AOptions: TAtlasStartOptions;
      out AReason: string): Boolean; static;
    /// <summary>Aktion „Start“ (ADebugger) bzw. „Ohne Debugger starten“ der IDE; nil, wenn die IDE sie nicht hat
    /// (#2300: Das Modul Build hängt sich daran, um Aufgaben vor dem Start und nach dem Ende auszuführen).</summary>
    class function FindAction(ADebugger: Boolean): TContainedAction; static;
    /// <summary>Programmdatei, die AProject baut (IOTAProjectOptions.TargetName, mit Pfad); '' unbekannt.</summary>
    class function TargetFile(const AProject: IOTAProject): string; static;
    /// <summary>„Start“ (ADebugger) bzw. „Ohne Debugger starten“ der IDE auslösen; False mit Grund.</summary>
    class function Execute(ADebugger: Boolean; out AReason: string): Boolean; static;
    /// <summary>Für „Test debuggen“ (#585): Parameter vorübergehend auf AParameters(bisherige Parameter) setzen
    /// (Arbeitsordner, Host und Umgebung bleiben), AProject aktiv machen und „Start“ bzw. „Ohne Debugger
    /// starten“ auslösen. Das Projekt muss geöffnet sein; der Debugger darf nicht laufen. Scheitert der Start,
    /// stellt es die Parameter gleich zurück. False mit Grund.</summary>
    class function RunTemporary(const AProject: string; const AParameters: TFunc<string, string>;
      ADebugger: Boolean; out AReason: string): Boolean; static;
    /// <summary>Vorübergehende Parameter von AProject zurückstellen. AChanged: Jemand hat sie während des Laufs
    /// geändert, sie bleiben. False, wenn das Projekt nicht offen ist oder Schreiben scheitert.</summary>
    class function EndTemporary(const AProject: string; out AChanged: Boolean): Boolean; static;
    /// <summary>Offenen Eintrag "temporary" von AProject zurückstellen (nach einem Absturz); True, wenn einer offen
    /// war. Nichts, solange der Lauf noch gilt oder der Debugger läuft.</summary>
    class function RecoverTemporary(const AProject: IOTAProject): Boolean; static;
    /// <summary>Projekt, dessen vorübergehende Parameter gerade gelten; '' ohne.</summary>
    class function TemporaryProject: string; static;
  end;

implementation

uses
  System.IOUtils,
  System.Variants,
  System.Classes,
  Vcl.ActnList,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Localization.FoundationTexts,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Windows.Messages,
  Atlas.Text.AppData,
  Atlas.Text.PathKeys;

const
  cRunAction = 'RunRunCommand';
  cRunNoDebugAction = 'RunRunNoDebugCommand';
  cRunParamsOption = 'RunParams';

{ TAtlasIdeStartOptions }

class function TAtlasIdeStartOptions.BuildConfiguration(const AProject: IOTAProject): IOTABuildConfiguration;
var
  mConfigurations: IOTAProjectOptionsConfigurations;
  mPlatformed: IOTABuildConfiguration;
begin
  Result := nil;
  if (AProject = nil) or not Supports(AProject.ProjectOptions, IOTAProjectOptionsConfigurations,
    mConfigurations) then
  begin
    Exit;
  end;
  Result := mConfigurations.ActiveConfiguration;
  if (Result = nil) or (AProject.CurrentPlatform = '') then
  begin
    Exit;
  end;
  // Die IDE legt die Startoptionen je Konfiguration und Plattform ab (Cfg_1_Win32).
  mPlatformed := Result.PlatformConfiguration[AProject.CurrentPlatform];
  if mPlatformed <> nil then
  begin
    Result := mPlatformed;
  end;
end;

class function TAtlasIdeStartOptions.Folder: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TAtlasStartProfiles.cFolderName);
end;

class procedure TAtlasIdeStartOptions.Say(const AText: string);
begin
  TAtlasIdeMessages.Add(AText);
end;

class function TAtlasIdeStartOptions.Debugging: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

class function TAtlasIdeStartOptions.FindProject(const AFileName: string): IOTAProject;
var
  mServices: IOTAModuleServices;
begin
  Result := nil;
  if (AFileName <> '') and Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Supports(mServices.FindModule(AFileName), IOTAProject, Result);
  end;
end;

class function TAtlasIdeStartOptions.ActiveProject: IOTAProject;
begin
  Result := GetActiveProject;
  if (Result <> nil) and not SameText(ExtractFileExt(Result.FileName), '.dproj') then
  begin
    Result := nil;
  end;
end;

class procedure TAtlasIdeStartOptions.MakeActive(const AProject: IOTAProject);
var
  mServices: IOTAModuleServices;
begin
  if (AProject <> nil) and Supports(BorlandIDEServices, IOTAModuleServices, mServices) and
    (mServices.MainProjectGroup <> nil) and (mServices.MainProjectGroup.ActiveProject <> AProject) then
  begin
    mServices.MainProjectGroup.ActiveProject := AProject;
  end;
end;

class function TAtlasIdeStartOptions.ReadOptions(const AProject: IOTAProject;
  out AOptions: TAtlasStartOptions): Boolean;
var
  mBuild: IOTABuildConfiguration;
begin
  AOptions := Default(TAtlasStartOptions);
  Result := False;
  try
    mBuild := BuildConfiguration(AProject);
    if mBuild = nil then
    begin
      Exit;
    end;
    // Roh, ohne geerbte Werte: genau das, was „Kein Startprofil“ zurückschreibt.
    AOptions.Parameters := mBuild.GetValue(TAtlasStartProfiles.cParametersOption, False);
    AOptions.WorkingDir := mBuild.GetValue(TAtlasStartProfiles.cWorkingDirOption, False);
    AOptions.Host := mBuild.GetValue(TAtlasStartProfiles.cHostOption, False);
    AOptions.Environment := mBuild.GetValue(TAtlasStartProfiles.cEnvironmentOption, False);
    Result := True;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Startoptionen nicht lesbar: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
      Result := False;
    end;
  end;
end;

/// <summary>Projektoption RunParams (die Startparameter, wie sie der Dialog „Parameter“ setzt). Kennt die IDE die
/// Option nicht, bleibt es still bei der Konfiguration.</summary>
procedure SetRunParams(const AProject: IOTAProject; const AParameters: string);
begin
  try
    if (AProject.ProjectOptions <> nil) and (VarToStr(AProject.ProjectOptions.Values[cRunParamsOption]) <>
      AParameters) then
    begin
      AProject.ProjectOptions.Values[cRunParamsOption] := AParameters;
    end;
  except
    on E: Exception do
      TAtlasGuard.Log('Startparameter: RunParams nicht gesetzt: ' + TAtlasGuard.ErrorText(E)); // german-ok Protokoll
  end;
end;

class function TAtlasIdeStartOptions.WriteOptions(const AProject: IOTAProject; const AOptions: TAtlasStartOptions;
  out AReason: string): Boolean;
var
  mBuild: IOTABuildConfiguration;
  mCurrent: TAtlasStartOptions;
begin
  AReason := '';
  Result := False;
  try
    mBuild := BuildConfiguration(AProject);
    if mBuild = nil then
    begin
      AReason := ExtractFileName(AProject.FileName);
      Exit;
    end;
    if ReadOptions(AProject, mCurrent) and mCurrent.SameAs(AOptions) then
    begin
      Exit(True);
    end;
    mBuild.SetValue(TAtlasStartProfiles.cParametersOption, AOptions.Parameters);
    mBuild.SetValue(TAtlasStartProfiles.cWorkingDirOption, AOptions.WorkingDir);
    mBuild.SetValue(TAtlasStartProfiles.cHostOption, AOptions.Host);
    mBuild.SetValue(TAtlasStartProfiles.cEnvironmentOption, AOptions.Environment);
    // Die IDE liest die Startparameter beim Laden in eigene Optionen; ein später gesetzter Wert in der
    // Konfiguration erreicht den Start nicht (#3116). Darum auch die Projektoption RunParams setzen.
    SetRunParams(AProject, AOptions.Parameters);
    Result := True;
  except
    on E: Exception do
      AReason := E.Message;
  end;
end;

class function TAtlasIdeStartOptions.FindAction(ADebugger: Boolean): TContainedAction;
var
  mActions: INTAServices;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  if ADebugger then
  begin
    mName := cRunAction;
  end
  else
  begin
    mName := cRunNoDebugAction;
  end;
  if not Supports(BorlandIDEServices, INTAServices, mActions) or (mActions.ActionList = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to mActions.ActionList.ActionCount - 1 do
  begin
    if SameText(mActions.ActionList.Actions[mIndex].Name, mName) then
    begin
      Exit(mActions.ActionList.Actions[mIndex]);
    end;
  end;
end;

class function TAtlasIdeStartOptions.TargetFile(const AProject: IOTAProject): string;
var
  mOptions: IOTAProjectOptions;
begin
  Result := '';
  if AProject = nil then
  begin
    Exit;
  end;
  mOptions := AProject.ProjectOptions;
  if mOptions <> nil then
  begin
    Result := mOptions.TargetName;
  end;
end;

class function TAtlasIdeStartOptions.Execute(ADebugger: Boolean; out AReason: string): Boolean;
var
  mAction: TContainedAction;
begin
  AReason := '';
  mAction := FindAction(ADebugger);
  Result := mAction <> nil;
  if Result then
  begin
    mAction.Update;
    Result := not (mAction is TCustomAction) or TCustomAction(mAction).Enabled;
  end;
  if Result then
  begin
    mAction.Execute;
    Exit;
  end;
  AReason := TAtlasStrings.Text(TAtlasTextId.StartProfilesNoRunAction);
end;

class function TAtlasIdeStartOptions.OpenProject(const AFileName: string): IOTAProject;
var
  mActions: IOTAActionServices;
begin
  Result := FindProject(AFileName);
  if (Result <> nil) or (AFileName = '') or not FileExists(AFileName) or
    not Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    Exit;
  end;
  // Arbeit der IDE (Projekt laden), zählt nicht als Zeit von Atlas.
  TAtlasGuard.RunIde(
    procedure
    begin
      mActions.OpenProject(AFileName, False);
    end);
  Result := FindProject(AFileName);
end;

/// <summary>Ist AFileName die offene Projektgruppe?</summary>
function IsOpenGroup(const AFileName: string): Boolean;
var
  mServices: IOTAModuleServices;
begin
  Result := Supports(BorlandIDEServices, IOTAModuleServices, mServices) and (mServices.MainProjectGroup <> nil) and
    TPathKeys.Same(mServices.MainProjectGroup.FileName, AFileName);
end;

class function TAtlasIdeStartOptions.OpenProjectFile(const AFileName: string): Boolean;
var
  mActions: IOTAActionServices;
begin
  if not SameText(ExtractFileExt(AFileName), '.groupproj') then
  begin
    Exit(OpenProject(AFileName) <> nil);
  end;
  Result := IsOpenGroup(AFileName);
  if Result or not FileExists(AFileName) or not Supports(BorlandIDEServices, IOTAActionServices, mActions) then
  begin
    Exit;
  end;
  // Arbeit der IDE (Projektgruppe laden), zählt nicht als Zeit von Atlas.
  TAtlasGuard.RunIde(
    procedure
    begin
      mActions.OpenProject(AFileName, True);
    end);
  Result := IsOpenGroup(AFileName);
end;

/// <summary>Projekt für den Lauf: offen, aktiv, ein abgebrochener Lauf zurückgestellt; False mit AReason.</summary>
function ProjectForRun(const AFileName: string; out AProject: IOTAProject; out AReason: string): Boolean;
begin
  AReason := '';
  AProject := nil;
  if TAtlasIdeStartOptions.Debugging then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.StartProfilesDebuggerRunning);
    Exit(False);
  end;
  AProject := TAtlasIdeStartOptions.FindProject(AFileName);
  if AProject = nil then
  begin
    AReason := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesNotOpen, [ExtractFileName(AFileName)]);
    Exit(False);
  end;
  // „Start“ der IDE startet das aktive Projekt; die Startoptionen gelten für dessen Konfiguration und Plattform.
  TAtlasIdeStartOptions.MakeActive(AProject);
  // Ein Eintrag von einem abgebrochenen Lauf zuerst zurückstellen, sonst gälten danach dessen Parameter.
  TAtlasIdeStartOptions.RecoverTemporary(AProject);
  Result := True;
end;

/// <summary>Startoptionen für den Lauf bilden und den alten Stand merken (übersteht einen Absturz), bevor
/// geschrieben wird; False mit AReason.</summary>
function RememberTemporary(const AProject: IOTAProject; const AParameters: TFunc<string, string>;
  out AOptions: TAtlasStartOptions; out AReason: string): Boolean;
var
  mState: TAtlasStartProfileState;
  mCurrent: TAtlasStartOptions;
begin
  AReason := '';
  AOptions := Default(TAtlasStartOptions);
  if not TAtlasIdeStartOptions.ReadOptions(AProject, mCurrent) then
  begin
    AReason := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesWriteFailed, [ExtractFileName(AProject.FileName)]);
    Exit(False);
  end;
  AOptions := TAtlasStartProfiles.TemporaryOptions(mCurrent, AParameters(mCurrent.Parameters));
  mState := TAtlasStartProfiles.Load(TAtlasIdeStartOptions.Folder, AProject.FileName);
  TAtlasStartProfiles.BeginTemporary(mState, mCurrent, AOptions.Parameters);
  Result := TAtlasStartProfiles.Save(TAtlasIdeStartOptions.Folder, mState);
  if not Result then
  begin
    AReason := TAtlasStrings.Text(TAtlasTextId.StartProfilesSaveFailed);
  end;
end;

class function TAtlasIdeStartOptions.RunTemporary(const AProject: string; const AParameters: TFunc<string, string>;
  ADebugger: Boolean; out AReason: string): Boolean;
var
  mProject: IOTAProject;
  mOptions: TAtlasStartOptions;
  mChanged: Boolean;
begin
  Result := ProjectForRun(AProject, mProject, AReason) and
    RememberTemporary(mProject, AParameters, mOptions, AReason);
  if not Result then
  begin
    Exit;
  end;
  FTemporary := mProject.FileName;
  Result := WriteOptions(mProject, mOptions, AReason);
  if not Result then
  begin
    AReason := TAtlasStrings.Fmt(TAtlasTextId.StartProfilesWriteFailed, [AReason]);
  end
  else
  begin
    try
      Result := Execute(ADebugger, AReason);
    except
      // Bricht der Start mit einer Exception ab (EAbort, wenn eine Prüfung vor dem Start ablehnt), gelten die
      // vorübergehenden Parameter nicht weiter (#2895).
      EndTemporary(mProject.FileName, mChanged);
      raise;
    end;
  end;
  if not Result then
  begin
    EndTemporary(mProject.FileName, mChanged);
  end;
end;

class function TAtlasIdeStartOptions.EndTemporary(const AProject: string; out AChanged: Boolean): Boolean;
var
  mProject: IOTAProject;
  mState: TAtlasStartProfileState;
  mCurrent, mBefore: TAtlasStartOptions;
  mReason: string;
begin
  AChanged := False;
  Result := False;
  if SameText(FTemporary, AProject) then
  begin
    FTemporary := '';
  end;
  mProject := FindProject(AProject);
  if mProject = nil then
  begin
    Exit;
  end;
  mState := TAtlasStartProfiles.Load(Folder, mProject.FileName);
  if not mState.HasTemporary then
  begin
    Exit(True);
  end;
  ReadOptions(mProject, mCurrent);
  if TAtlasStartProfiles.EndTemporary(mState, mCurrent, mBefore) then
  begin
    if not WriteOptions(mProject, mBefore, mReason) then
    begin
      Say(TAtlasStrings.Fmt(TAtlasTextId.StartProfilesWriteFailed, [mReason]));
      Exit;
    end;
  end
  else
  begin
    AChanged := True;
  end;
  // Die Startprofile sehen die geänderte lokale Datei bei ihrer nächsten Prüfung und setzen das Profil wieder.
  Result := TAtlasStartProfiles.Save(Folder, mState);
end;

class function TAtlasIdeStartOptions.RecoverTemporary(const AProject: IOTAProject): Boolean;
var
  mState: TAtlasStartProfileState;
  mChanged: Boolean;
begin
  Result := False;
  if (AProject = nil) or TPathKeys.Same(FTemporary, AProject.FileName) or Debugging then
  begin
    Exit;
  end;
  mState := TAtlasStartProfiles.Load(Folder, AProject.FileName);
  if not mState.HasTemporary then
  begin
    Exit;
  end;
  Result := True;
  if EndTemporary(AProject.FileName, mChanged) and not mChanged then
  begin
    Say(TAtlasFoundationStrings.Fmt(TAtlasFoundationTextId.StartProfilesTemporaryRestored,
      [ExtractFileName(AProject.FileName)]));
  end;
end;

class function TAtlasIdeStartOptions.TemporaryProject: string;
begin
  Result := FTemporary;
end;

end.
