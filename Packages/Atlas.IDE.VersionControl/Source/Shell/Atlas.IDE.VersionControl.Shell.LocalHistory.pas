/// <summary>Lokaler Verlauf in der IDE starten und anhalten: Aufzeichner, Ereignisse, Takt, Fenster und
/// der Befehl „Marke setzen …“.</summary>
/// <remarks>
/// #4005: Setzt den Aufzeichner (LocalHistory.Providers.Recorder) mit Ablage, Editor und Ereignissen zusammen.
/// - Testläufe, Umbauten und Compilerläufe meldet Base über den Scope des Moduls.
/// - Jede Sekunde nennt der Takt dem Aufzeichner die offenen und die ungespeicherten Dateien, nur mit Namen: So fallen
///   geöffnete und gespeicherte Dateien auf und der Ausgangsstand vor der ersten Änderung. Ob ein anderer Ordner gilt,
///   sieht er nach, wenn kein Compile läuft und kein modaler Dialog offen ist.
/// - Marken vor Befehlen von Git und SVN setzt Shell.LocalHistoryMarker mit dem Aufzeichner von hier.
/// Mit vcs.localHistory = aus steht der Takt, und kein Ereignis hält etwas fest; der bisherige Verlauf bleibt liegen.
/// Das Fenster „Atlas-Lokaler Verlauf“ (Shell.LocalHistoryWindow) bekommt den Aufzeichner als IAtlasLocalHistoryAccess
/// und endet vor ihm; „Marke setzen …“ geht im Fenster und als Befehl denselben Weg (AskOwnMark). Nur die Shell ruft
/// die Unit, alles im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistory;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Lokaler Verlauf für die Komposition des Moduls.</summary>
  TAtlasVcsShellLocalHistory = class
  public
    /// <summary>Beginnt mit dem Aufzeichnen; Arbeitskopien kommen aus AVcs, die Ereignisse der IDE über AScope.
    /// </summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält alles an; Gemeldetes kommt noch hinein, solange die Zeit reicht.</summary>
    class procedure Stop; static;
    /// <summary>Übernimmt geänderte Einstellungen.</summary>
    class procedure ApplySettings; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Ist der lokale Verlauf eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl „Marke setzen …“: fragt nach dem Namen und setzt die Marke.</summary>
    class procedure AskForMark; static;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Vcl.Dialogs,
  Vcl.ExtCtrls,
  Atlas.Text.AppData,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Store,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.Vcl.Compile.Progress,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Places,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Place,
  Atlas.IDE.VersionControl.LocalHistory.Providers.OwnMark,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Places,
  Atlas.IDE.VersionControl.LocalHistory.Providers.Recorder,
  Atlas.IDE.VersionControl.Shell.LocalHistoryEvents,
  Atlas.IDE.VersionControl.Shell.LocalHistoryMarker,
  Atlas.IDE.VersionControl.Shell.LocalHistoryWindow,
  Atlas.IDE.VersionControl.Shell.Settings,
  Atlas.IDE.VersionControl.Shell.Texts;

const
  /// <summary>Takt in Millisekunden.</summary>
  cTickMs = 1000;
  /// <summary>Ordner aller Verläufe unter %LOCALAPPDATA%\Atlas.</summary>
  cBaseFolder = 'LocalHistory';

type
  /// <summary>Laufender Verlauf mit allen Teilen.</summary>
  TRunningLocalHistory = class
  private
    FEnvironment: IAtlasLocalHistoryEnvironment;
    FRecorder: IAtlasLocalHistoryRecorder;
    FTimer: TTimer;
    /// <summary>Umgebung, zu der der jetzige Ort gehört.</summary>
    FPlaceKey: string;
    /// <summary>Zeitgeber: ein Takt, abgesichert.</summary>
    procedure TimerTick(Sender: TObject);
  public
    /// <summary>Alle Teile; ohne UsePlace steht der Takt noch.</summary>
    constructor Create(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Bestimmt Ordner und Regeln neu; abgeschaltet steht danach der Takt.</summary>
    procedure UsePlace;
    /// <summary>Nach dem Ende eines Compilerlaufs die Marke, dann Ordner, offene und geänderte Dateien nachsehen.
    /// </summary>
    procedure Tick;
    /// <summary>Aufzeichner, für das Fenster als IAtlasLocalHistoryAccess.</summary>
    property Recorder: IAtlasLocalHistoryRecorder read FRecorder;
    /// <summary>Auskünfte der IDE, auch für das Fenster.</summary>
    property Environment: IAtlasLocalHistoryEnvironment read FEnvironment;
  end;

var
  /// <summary>nil, solange der Verlauf steht. Nur im Hauptthread.</summary>
  GRunning: TRunningLocalHistory;

/// <summary>Ablage des Ordners ARoot unter %LOCALAPPDATA%\Atlas\LocalHistory.</summary>
function OpenHistory(ARoot: string): IAtlasLocalHistory;
begin
  Result := TAtlasLocalHistoryStore.Create(TAtlasLocalHistorySources.Standard(
    TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cBaseFolder), ARoot));
end;

/// <summary>Einstellungen vcs.localHistory.* für Ort und Regeln.</summary>
function PlaceSettings: TAtlasLocalHistoryPlaceSettings;
var
  mValues: TAtlasVersionControlShellValues;
begin
  mValues := TAtlasVersionControlShellSettings.Current;
  Result.Enabled := mValues.VcsLocalHistory;
  Result.Exclude := mValues.VcsLocalHistoryExclude;
  Result.Days := mValues.VcsLocalHistoryDays;
  Result.MaxMB := mValues.VcsLocalHistoryMaxMB;
end;

/// <summary>Zugänge des Aufzeichners; Puffer und Projektdateien kommen aus AEnvironment.</summary>
function RecorderServices(AEnvironment: IAtlasLocalHistoryEnvironment): TAtlasLocalHistoryServices;
begin
  Result := TAtlasLocalHistoryRecorder.StandardServices;
  Result.Module := HInstance;
  Result.Open := OpenHistory;
  Result.Buffers :=
    function(ARoot: string): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := AEnvironment.Buffers(ARoot, True);
    end;
  Result.ProjectFiles :=
    function: TArray<string>
    begin
      Result := AEnvironment.ProjectFiles + TAtlasDirtyExport.OpenFiles;
    end;
end;

/// <summary>Fragt nach dem Namen einer eigenen Marke; '' = abgebrochen.</summary>
function AskMarkName: string;
begin
  Result := '';
  if not InputQuery(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryMarkTitle),
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryMarkName), Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Meldet als Ergebnis des Befehls, ob die eigene Marke AName gesetzt ist.</summary>
procedure ReportOwnMark(AName: string; AOutcome: TAtlasLocalHistoryOutcome);
begin
  if AOutcome.Error = '' then
  begin
    TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.VcsLocalHistoryMarkSet, [AName]));
  end
  else
  begin
    TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.VcsLocalHistoryMarkFailed,
      [AName, AOutcome.Error]));
  end;
end;

{ TRunningLocalHistory }

constructor TRunningLocalHistory.Create(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasLocalHistoryServices;
  mPlaces: IAtlasLocalHistoryPlaces;
begin
  inherited Create;
  mPlaces := TAtlasLocalHistoryPlaces.Create;
  FEnvironment := TAtlasIdeLocalHistoryEnvironment.Create(AVcs, mPlaces, PlaceSettings);
  mServices := RecorderServices(FEnvironment);
  FRecorder := TAtlasLocalHistoryRecorder.Create(mServices);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  TAtlasVcsShellLocalHistoryEvents.Start(AScope, FRecorder, mServices.UtcNow);
end;

destructor TRunningLocalHistory.Destroy;
begin
  // Zuerst Takt und Ereignisse: Danach kommt nichts mehr an (Regel 3).
  FTimer.Free;
  TAtlasVcsShellLocalHistoryEvents.Stop;
  FRecorder.Stop;
  inherited Destroy;
end;

procedure TRunningLocalHistory.UsePlace;
var
  mPlace: TAtlasLocalHistoryPlace;
begin
  mPlace := FEnvironment.Current;
  FPlaceKey := FEnvironment.Key;
  FRecorder.Use(mPlace);
  FTimer.Enabled := mPlace.Enabled;
end;

procedure TRunningLocalHistory.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.LocalHistory, Tick);
end;

procedure TRunningLocalHistory.Tick;
var
  mBusy: Boolean;
begin
  mBusy := TAtlasIdeCompilerProgress.Busy;
  TAtlasVcsShellLocalHistoryEvents.Tick(mBusy);
  if not mBusy and (FEnvironment.Key <> FPlaceKey) then
  begin
    UsePlace;
  end;
  FRecorder.Opened(TAtlasDirtyExport.OpenFiles);
  FRecorder.Modified(TAtlasDirtyExport.ModifiedFiles);
end;

/// <summary>„Marke setzen …“ aus Fenster und Befehl: fragt nach dem Namen und setzt die Marke; ADone bekommt beides.
/// False, wenn der Benutzer abbricht oder es keinen Verlauf gibt.</summary>
function AskOwnMark(ADone: TProc<string, TAtlasLocalHistoryOutcome>): Boolean;
begin
  Result := (GRunning <> nil) and (TAtlasLocalHistoryOwnMark.Create as IAtlasLocalHistoryOwnMark).Ask(
    GRunning.Recorder, AskMarkName, ADone);
end;

{ TAtlasVcsShellLocalHistory }

class procedure TAtlasVcsShellLocalHistory.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  if GRunning <> nil then
  begin
    Exit;
  end;
  GRunning := TRunningLocalHistory.Create(AScope, AVcs);
  GRunning.UsePlace;
  TAtlasVcsShellLocalHistoryMarker.Use(GRunning.Recorder);
  TAtlasVcsShellLocalHistoryWindow.Start(GRunning.Recorder, GRunning.Environment, AskOwnMark);
end;

class procedure TAtlasVcsShellLocalHistory.Stop;
begin
  // Das Fenster zuerst, solange der Verlauf noch antwortet.
  TAtlasVcsShellLocalHistoryWindow.Stop;
  TAtlasVcsShellLocalHistoryMarker.Use(nil);
  FreeAndNil(GRunning);
end;

class procedure TAtlasVcsShellLocalHistory.ApplySettings;
begin
  if GRunning <> nil then
  begin
    // Ob der Verlauf an ist, erfährt das Fenster über seinen Zugang.
    GRunning.UsePlace;
  end;
end;

class procedure TAtlasVcsShellLocalHistory.ThemeChanged;
begin
  TAtlasVcsShellLocalHistoryWindow.ThemeChanged;
end;

class function TAtlasVcsShellLocalHistory.Enabled: Boolean;
begin
  Result := (GRunning <> nil) and (GRunning.Recorder.Availability <> TAtlasLocalHistoryAvailability.Off);
end;

class procedure TAtlasVcsShellLocalHistory.AskForMark;
begin
  if (GRunning <> nil) and (GRunning.Recorder.Availability = TAtlasLocalHistoryAvailability.NoFolder) then
  begin
    TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryNoFolder));
  end
  else
  begin
    AskOwnMark(ReportOwnMark);
  end;
end;

end.
