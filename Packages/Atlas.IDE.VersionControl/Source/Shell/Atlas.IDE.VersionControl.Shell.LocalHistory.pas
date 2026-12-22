/// <summary>Lokaler Verlauf in der IDE starten und anhalten: Aufzeichner, Ereignisse, Takt, Marken vor Befehlen von Git
/// und SVN und der Befehl „Marke setzen …“.</summary>
/// <remarks>
/// #4005: Setzt den Aufzeichner (LocalHistory.Recorder) mit Ablage, Editor und Ereignissen zusammen.
/// - Speichern, Testläufe, Umbauten und Compilerläufe meldet Base über den Scope des Moduls.
/// - Jede Sekunde sieht der Takt nach, ob ein anderer Ordner gilt und ob ein Puffer neu geändert ist (Ausgangsstand);
///   er vergleicht nur Namen. Läuft ein Compile oder ist ein modaler Dialog offen, wartet er.
/// - Vor git pull, checkout, merge, stash und svn update, switch, merge setzt Marking die Marke im Thread des Befehls.
/// Mit vcs.localHistory = aus steht der Takt, und kein Ereignis hält etwas fest; der bisherige Verlauf bleibt liegen.
/// Fenster und Befehle bekommen den Verlauf als IAtlasLocalHistoryAccess (TRunningLocalHistory.Recorder); das Fenster
/// „Atlas-Lokaler Verlauf“ folgt Start, Stop, ApplySettings und ThemeChanged. Nur die Shell ruft die Unit, alles außer
/// dem Lauf eines Befehls über Marking im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.LocalHistory;

interface

uses
  Atlas.VersionControl.Repository.Contract,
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
    /// <summary>Läufer, der vor den ändernden Befehlen von ARunner eine Marke setzt, solange der Verlauf läuft. Darf
    /// vor Start entstehen.</summary>
    class function Marking(const ARunner: IAtlasVcsRunner): IAtlasVcsRunner; static;
    /// <summary>Ist der lokale Verlauf eingeschaltet?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Befehl „Marke setzen …“: fragt nach dem Namen und setzt die Marke.</summary>
    class procedure AskForMark; static;
  end;

implementation

uses
  System.SysUtils,
  System.SyncObjs,
  System.IOUtils,
  Vcl.Dialogs,
  Vcl.ExtCtrls,
  Atlas.Text.AppData,
  Atlas.Text.Locked,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.LocalHistory.Contract,
  Atlas.Plugin.LocalHistory.Providers.Store,
  Atlas.IDE.Base.Core.VersionControl,
  Atlas.IDE.Base.Platform.Compile.Progress,
  Atlas.IDE.Base.Platform.Files.DirtyExport,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Recorder,
  Atlas.IDE.VersionControl.LocalHistory.Providers.MarkingRunner,
  Atlas.IDE.VersionControl.Shell.LocalHistoryEvents,
  Atlas.IDE.VersionControl.Shell.LocalHistoryPlace,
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
    FVcs: IAtlasVcsService;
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
    /// <summary>Nach dem Ende eines Compilerlaufs die Marke, dann Ordner und geänderte Puffer nachsehen.</summary>
    procedure Tick;
    /// <summary>Setzt die eigene Marke AText und meldet, ob es gelang.</summary>
    procedure SetOwnMark(const AText: string);
    /// <summary>Aufzeichner, für das Fenster als IAtlasLocalHistoryAccess.</summary>
    property Recorder: IAtlasLocalHistoryRecorder read FRecorder;
  end;

var
  /// <summary>nil, solange der Verlauf steht. Nur im Hauptthread.</summary>
  GRunning: TRunningLocalHistory;
  /// <summary>Schützt GMarker: Befehle laufen im Hintergrund.</summary>
  GMarkerLock: TCriticalSection;
  /// <summary>Aufzeichner für Marken vor Befehlen von Git und SVN; nil, solange der Verlauf steht.</summary>
  GMarker: IAtlasLocalHistoryRecorder;

/// <summary>Setzt den Aufzeichner für Marken vor Befehlen.</summary>
procedure ShareMarker(const ARecorder: IAtlasLocalHistoryRecorder);
begin
  GMarkerLock.Enter;
  try
    GMarker := ARecorder;
  finally
    GMarkerLock.Leave;
  end;
end;

/// <summary>Gleich läuft der Befehl ACommand („git pull“) im Ordner AFolder, im Thread des Befehls.</summary>
procedure BeforeCommand(ACommand, AFolder: string);
var
  mRecorder: IAtlasLocalHistoryRecorder;
begin
  mRecorder := TTextLocked.Read<IAtlasLocalHistoryRecorder>(GMarkerLock, GMarker);
  if mRecorder <> nil then
  begin
    mRecorder.BeforeVcs(ACommand, AFolder);
  end;
end;

/// <summary>Ablage des Ordners ARoot unter %LOCALAPPDATA%\Atlas\LocalHistory.</summary>
function OpenHistory(ARoot: string): IAtlasLocalHistory;
begin
  Result := TAtlasLocalHistoryStore.Create(TAtlasLocalHistorySources.Standard(
    TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cBaseFolder), ARoot));
end;

/// <summary>Zugänge des Aufzeichners.</summary>
function RecorderServices: TAtlasLocalHistoryServices;
begin
  Result := TAtlasLocalHistoryServices.Standard;
  Result.Module := HInstance;
  Result.Open := OpenHistory;
  Result.Buffers :=
    function(ARoot: string): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := TAtlasVcsShellLocalHistoryPlace.Buffers(ARoot);
    end;
  Result.ProjectFiles :=
    function: TArray<string>
    begin
      Result := TAtlasVcsShellLocalHistoryPlace.ProjectFiles;
    end;
end;

/// <summary>Meldung zum Ergebnis der eigenen Marke AText.</summary>
function OwnMarkDone(const AText: string): TProc<TAtlasLocalHistoryOutcome>;
var
  mText: string;
begin
  mText := AText;
  Result :=
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      if AOutcome.Error = '' then
      begin
        TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.VcsLocalHistoryMarkSet, [mText]));
      end
      else
      begin
        TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Fmt(TAtlasVcsShellTextId.VcsLocalHistoryMarkFailed,
          [mText, AOutcome.Error]));
      end;
    end;
end;

{ TRunningLocalHistory }

constructor TRunningLocalHistory.Create(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasLocalHistoryServices;
begin
  inherited Create;
  FVcs := AVcs;
  mServices := RecorderServices;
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
  mPlace := TAtlasVcsShellLocalHistoryPlace.Current(FVcs);
  FPlaceKey := TAtlasVcsShellLocalHistoryPlace.Key;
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
  if mBusy then
  begin
    Exit;
  end;
  if TAtlasVcsShellLocalHistoryPlace.Key <> FPlaceKey then
  begin
    UsePlace;
  end;
  FRecorder.Modified(TAtlasDirtyExport.ModifiedFiles);
end;

procedure TRunningLocalHistory.SetOwnMark(const AText: string);
var
  mMark: TAtlasLocalHistoryMark;
begin
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.Own;
  mMark.Text := AText;
  FRecorder.SetMark(mMark, OwnMarkDone(AText));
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
  ShareMarker(GRunning.Recorder);
  // Fenster „Atlas-Lokaler Verlauf“: startet hier mit GRunning.Recorder als IAtlasLocalHistoryAccess.
end;

class procedure TAtlasVcsShellLocalHistory.Stop;
begin
  // Fenster „Atlas-Lokaler Verlauf“: endet hier, solange der Verlauf noch antwortet.
  ShareMarker(nil);
  FreeAndNil(GRunning);
end;

class procedure TAtlasVcsShellLocalHistory.ApplySettings;
begin
  if GRunning <> nil then
  begin
    GRunning.UsePlace;
  end;
  // Fenster „Atlas-Lokaler Verlauf“: übernimmt hier die Einstellungen; ob der Verlauf an ist, meldet sein Zugang.
end;

class procedure TAtlasVcsShellLocalHistory.ThemeChanged;
begin
  // Fenster „Atlas-Lokaler Verlauf“: übernimmt hier das Thema; ohne Fenster gibt es nichts zu färben.
end;

class function TAtlasVcsShellLocalHistory.Marking(const ARunner: IAtlasVcsRunner): IAtlasVcsRunner;
begin
  Result := TAtlasLocalHistoryMarkingRunner.Create(ARunner, BeforeCommand);
end;

class function TAtlasVcsShellLocalHistory.Enabled: Boolean;
begin
  Result := (GRunning <> nil) and (GRunning.Recorder.Availability <> TAtlasLocalHistoryAvailability.Off);
end;

class procedure TAtlasVcsShellLocalHistory.AskForMark;
var
  mText: string;
begin
  if (GRunning = nil) or (GRunning.Recorder.Availability = TAtlasLocalHistoryAvailability.Off) then
  begin
    Exit;
  end;
  if GRunning.Recorder.Availability = TAtlasLocalHistoryAvailability.NoFolder then
  begin
    TAtlasIdeVcs.Report(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryNoFolder));
    Exit;
  end;
  mText := '';
  // Während der Abfrage kann das Modul anhalten.
  if InputQuery(TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryMarkTitle),
    TAtlasVcsShellTexts.Text(TAtlasVcsShellTextId.VcsLocalHistoryMarkName), mText) and (Trim(mText) <> '') and
    (GRunning <> nil) then
  begin
    GRunning.SetOwnMark(Trim(mText));
  end;
end;

initialization
  GMarkerLock := TCriticalSection.Create;

finalization
  FreeAndNil(GMarkerLock);

end.
