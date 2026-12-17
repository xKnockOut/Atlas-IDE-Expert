/// <summary>Beobachter „Quelltext-Editor offen“ und „Projekt offen“, damit Takte nur laufen, wenn es Arbeit
/// gibt.</summary>
/// <remarks>
/// Beobachter „Quelltext-Editor offen“ und „Projekt offen“ für Takte, die nur
/// mit Arbeit laufen sollen. Vorher liefen Brotkrumen (150 ms),
/// Übersichtsleiste (200 ms), Unit-Beziehungen (250 ms), Statusfeld der Tests
/// (500 ms) und andere auch auf der Willkommensseite ohne Projekt und Editor.
/// Vorbild: Atlas.IDE.Designer.Forms.Hosting.OpenWatch (offene Formular-Designer).
/// - Register meldet einen Zuhörer an; er hört, sobald sich EditorOpen oder
///   ProjectOpen ändert, und liest dann beide neu. Der erste Zuhörer meldet die
///   Notifier an (INTAEditServicesNotifier, IOTAIDENotifier), der letzte ab.
/// - Ereignisse (Fenster, Ansicht aktiviert, Datei geöffnet oder geschlossen)
///   zählen sofort neu und noch einmal nach cSettleMs: Beim Schließen meldet die
///   IDE vor dem Abbau, die Ansicht besteht im Ereignis noch.
/// - Unregister: Danach erreicht den Zuhörer nichts mehr (auch nicht aus einer
///   laufenden Meldung an andere Zuhörer).
/// - RegisterProjects meldet einen Zuhörer für die Projekte der Gruppe an: Er
///   hört, sobald sich ProjectsKey ändert (anderes Projekt oder andere Gruppe
///   geöffnet, Projekt hinzugefügt oder entfernt), etwa damit ein Fenster nicht
///   die Daten des vorigen Projekts zeigt. Abmelden ebenso mit Unregister.
/// Über Package-Grenzen gehen nur Methodenreferenzen und Boolean (Regel 6).
/// Nur im Hauptthread.</remarks>
unit Atlas.ToolsApi.Files.OpenWatch;

interface

uses
  System.SysUtils;

type
  TAtlasIdeOpenWatch = class
  public const
    /// <summary>Nach einem Ereignis noch einmal zählen (die IDE baut Ansichten erst nach der Meldung ab).</summary>
    cSettleMs = 300;
  public
    /// <summary>AChanged: EditorOpen oder ProjectOpen hat sich geändert. Ergebnis für Unregister.</summary>
    class function Register(const AChanged: TProc): Integer; static;
    /// <summary>AChanged: ProjectsKey hat sich geändert. Ergebnis für Unregister.</summary>
    class function RegisterProjects(const AChanged: TProc): Integer; static;
    /// <summary>Meldet den Zuhörer mit dem Ergebnis von Register bzw. RegisterProjects ab; beim letzten auch die
    /// Notifier der IDE und den Zeitgeber.</summary>
    class procedure Unregister(AHandle: Integer); static;
    /// <summary>Ist mindestens eine Quelltext-Ansicht offen (nicht Willkommensseite, nicht nur Designer)?</summary>
    class function EditorOpen: Boolean; static;
    /// <summary>Ist mindestens ein Projekt geladen?</summary>
    class function ProjectOpen: Boolean; static;
    /// <summary>Gruppe und ihre Projekte (Dateinamen); '' ohne Projekt. Gleich, solange dieselben Projekte offen sind.
    /// </summary>
    class function ProjectsKey: string; static;
  end;

implementation

uses
  System.Classes,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  ToolsAPI,
  DockForm,
  Atlas.Plugin.Diagnostics.Guard;

type
  TEditWatch = class(TNotifierObject, INTAEditServicesNotifier)
  public
    procedure WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
    procedure WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
    procedure WindowActivated(const EditWindow: INTAEditWindow);
    procedure WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
    procedure EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
    procedure DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
    procedure DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
  end;

  TFileWatch = class(TNotifierObject, IOTAIDENotifier)
  public
    procedure FileNotification(NotifyCode: TOTAFileNotification; const FileName: string; var Cancel: Boolean);
    procedure BeforeCompile(const Project: IOTAProject; var Cancel: Boolean); overload;
    procedure AfterCompile(Succeeded: Boolean); overload;
  end;

  TSettleTicker = class
  public
    procedure Tick(Sender: TObject);
  end;

  /// <summary>Zuhörer: auf EditorOpen/ProjectOpen oder (Projects) auf ProjectsKey.</summary>
  TWatchEntry = record
    Changed: TProc;
    Projects: Boolean;
  end;

var
  Listeners: TDictionary<Integer, TWatchEntry>;
  NextHandle: Integer;
  EditIndex: Integer = -1;
  FileIndex: Integer = -1;
  Settle: TTimer;
  SettleTicker: TSettleTicker;
  EditorState: Boolean;
  ProjectState: Boolean;
  ProjectsState: string;

function CountEditorOpen: Boolean;
var
  mServices: IOTAModuleServices;
  mModule: IOTAModule;
  mSource: IOTASourceEditor;
  mModuleIndex, mFileIndex: Integer;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  for mModuleIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mModule := mServices.Modules[mModuleIndex];
    for mFileIndex := 0 to mModule.ModuleFileCount - 1 do
    begin
      if Supports(mModule.ModuleFileEditors[mFileIndex], IOTASourceEditor, mSource) and
        (mSource.EditViewCount > 0) then
      begin
        Exit(True);
      end;
    end;
  end;
end;

function CountProjectOpen: Boolean;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
begin
  Result := False;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  Result := (mGroup <> nil) and (mGroup.ProjectCount > 0);
end;

function CountProjectsKey: string;
var
  mServices: IOTAModuleServices;
  mGroup: IOTAProjectGroup;
  mIndex: Integer;
begin
  Result := '';
  if not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mGroup := mServices.MainProjectGroup;
  if (mGroup = nil) or (mGroup.ProjectCount = 0) then
  begin
    Exit;
  end;
  Result := mGroup.FileName;
  for mIndex := 0 to mGroup.ProjectCount - 1 do
  begin
    Result := Result + #10 + mGroup.Projects[mIndex].FileName;
  end;
  Result := AnsiUpperCase(Result);
end;

/// <summary>Ruft jeden Zuhörer der Art AProjects, der dann noch angemeldet ist.</summary>
procedure Notify(AProjects: Boolean);
var
  mHandles: TArray<Integer>;
  mHandle: Integer;
  mEntry: TWatchEntry;
begin
  if Listeners = nil then
  begin
    Exit;
  end;
  mHandles := Listeners.Keys.ToArray;
  for mHandle in mHandles do
  begin
    // Ein Zuhörer kann andere (oder sich) abmelden; danach erreicht ihn nichts mehr.
    if (Listeners <> nil) and Listeners.TryGetValue(mHandle, mEntry) and (mEntry.Projects = AProjects) then
      try
        mEntry.Changed();
      except
        on E: Exception do
          TAtlasGuard.Log('Offen-Beobachter: Zuhörer fehlgeschlagen: ' + E.ClassName); // german-ok: Protokollzeile
      end;
  end;
end;

/// <summary>Neu zählen und bei einer Änderung jeden Zuhörer rufen, der dann noch angemeldet ist.</summary>
procedure Recount;
var
  mEditor, mProject: Boolean;
  mProjects: string;
  mOpenChanged, mProjectsChanged: Boolean;
begin
  if Listeners = nil then
  begin
    Exit;
  end;
  try
    mEditor := CountEditorOpen;
    mProject := CountProjectOpen;
    mProjects := CountProjectsKey;
  except
    on E: Exception do
    begin
      TAtlasGuard.Log('Offen-Beobachter: Zählen fehlgeschlagen: ' + E.ClassName); // german-ok: Protokollzeile
      Exit;
    end;
  end;
  mOpenChanged := (mEditor <> EditorState) or (mProject <> ProjectState);
  mProjectsChanged := mProjects <> ProjectsState;
  EditorState := mEditor;
  ProjectState := mProject;
  ProjectsState := mProjects;
  if mOpenChanged then
  begin
    Notify(False);
  end;
  // Ein Zuhörer kann den letzten abmelden; Notify prüft das.
  if mProjectsChanged then
  begin
    Notify(True);
  end;
end;

/// <summary>Sofort zählen und nach cSettleMs noch einmal.</summary>
// Aus den Notifiern der IDE: keine Exception an die IDE.
procedure Changed;
begin
  if Listeners = nil then
  begin
    Exit;
  end;
  try
    Recount;
    if Settle <> nil then
    begin
      Settle.Enabled := False;
      Settle.Enabled := True;
    end;
  except
    on E: Exception do
      TAtlasGuard.Log('Open files: ' + TAtlasGuard.ErrorText(E));
  end;
end;

{ TSettleTicker }

procedure TSettleTicker.Tick(Sender: TObject);
begin
  if Settle <> nil then
  begin
    Settle.Enabled := False;
  end;
  Recount;
end;

{ TEditWatch }

procedure TEditWatch.WindowShow(const EditWindow: INTAEditWindow; Show, LoadedFromDesktop: Boolean);
begin
  Changed;
end;

procedure TEditWatch.WindowNotification(const EditWindow: INTAEditWindow; Operation: TOperation);
begin
  Changed;
end;

procedure TEditWatch.WindowActivated(const EditWindow: INTAEditWindow);
begin
end;

procedure TEditWatch.WindowCommand(const EditWindow: INTAEditWindow; Command, Param: Integer; var Handled: Boolean);
begin
end;

procedure TEditWatch.EditorViewActivated(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
  Changed;
end;

procedure TEditWatch.EditorViewModified(const EditWindow: INTAEditWindow; const EditView: IOTAEditView);
begin
end;

procedure TEditWatch.DockFormVisibleChanged(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TEditWatch.DockFormUpdated(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

procedure TEditWatch.DockFormRefresh(const EditWindow: INTAEditWindow; DockForm: TDockableForm);
begin
end;

{ TFileWatch }

procedure TFileWatch.FileNotification(NotifyCode: TOTAFileNotification; const FileName: string;
  var Cancel: Boolean);
begin
  // Datei, Projekt oder Gruppe geöffnet bzw. geschlossen; Schließen meldet die IDE vorher, daher auch cSettleMs.
  if NotifyCode in [ofnFileOpened, ofnFileClosing, ofnProjectDesktopLoad, ofnActiveProjectChanged] then
  begin
    Changed;
  end;
end;

procedure TFileWatch.BeforeCompile(const Project: IOTAProject; var Cancel: Boolean);
begin
end;

procedure TFileWatch.AfterCompile(Succeeded: Boolean);
begin
end;

/// <summary>Meldet AChanged an (AProjects: auf ProjectsKey); legt beim ersten Zuhörer Zustand und Notifier an.
/// </summary>
function AddListener(const AChanged: TProc; AProjects: Boolean): Integer;
var
  mEditors: IOTAEditorServices;
  mServices: IOTAServices;
  mEntry: TWatchEntry;
begin
  if Listeners = nil then
  begin
    Listeners := TDictionary<Integer, TWatchEntry>.Create;
    SettleTicker := TSettleTicker.Create;
    Settle := TTimer.Create(nil);
    Settle.Enabled := False;
    // Klassenkonstante mit Klassennamen, sonst E2003 in Delphi (#2095)
    Settle.Interval := TAtlasIdeOpenWatch.cSettleMs;
    Settle.OnTimer := SettleTicker.Tick;
    EditorState := CountEditorOpen;
    ProjectState := CountProjectOpen;
    ProjectsState := CountProjectsKey;
  end;
  if (EditIndex < 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    EditIndex := mEditors.AddNotifier(TEditWatch.Create);
  end;
  if (FileIndex < 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    FileIndex := mServices.AddNotifier(TFileWatch.Create);
  end;
  Inc(NextHandle);
  Result := NextHandle;
  mEntry.Changed := AChanged;
  mEntry.Projects := AProjects;
  Listeners.Add(Result, mEntry);
end;

{ TAtlasIdeOpenWatch }

class function TAtlasIdeOpenWatch.Register(const AChanged: TProc): Integer;
begin
  Result := AddListener(AChanged, False);
end;

class function TAtlasIdeOpenWatch.RegisterProjects(const AChanged: TProc): Integer;
begin
  Result := AddListener(AChanged, True);
end;

class procedure TAtlasIdeOpenWatch.Unregister(AHandle: Integer);
var
  mEditors: IOTAEditorServices;
  mServices: IOTAServices;
begin
  if Listeners = nil then
  begin
    Exit;
  end;
  Listeners.Remove(AHandle);
  if Listeners.Count > 0 then
  begin
    Exit;
  end;
  // Letzter Zuhörer: erst die Notifier abmelden, dann freigeben.
  if (EditIndex >= 0) and Supports(BorlandIDEServices, IOTAEditorServices, mEditors) then
  begin
    mEditors.RemoveNotifier(EditIndex);
  end;
  EditIndex := -1;
  if (FileIndex >= 0) and Supports(BorlandIDEServices, IOTAServices, mServices) then
  begin
    mServices.RemoveNotifier(FileIndex);
  end;
  FileIndex := -1;
  FreeAndNil(Settle);
  FreeAndNil(SettleTicker);
  FreeAndNil(Listeners);
  ProjectsState := '';
end;

class function TAtlasIdeOpenWatch.EditorOpen: Boolean;
begin
  if Listeners = nil then
  begin
    Exit(CountEditorOpen);
  end;
  Result := EditorState;
end;

class function TAtlasIdeOpenWatch.ProjectOpen: Boolean;
begin
  if Listeners = nil then
  begin
    Exit(CountProjectOpen);
  end;
  Result := ProjectState;
end;

class function TAtlasIdeOpenWatch.ProjectsKey: string;
begin
  if Listeners = nil then
  begin
    Exit(CountProjectsKey);
  end;
  Result := ProjectsState;
end;

end.
