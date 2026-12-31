/// <summary>Verbindet „Änderungen prüfen“ (#2585) mit Server, Arbeitskopie, Editor, Commit-Dialog und Takt.</summary>
/// <remarks>
/// - Den Befehl atlas.server.checkChanges beantwortet der laufende Server in kurzen Scheiben zwischen den anderen
///   Anfragen; die Antwort kommt nur bei offenem Scope des Moduls. Vorher bekommt er den Stand aller offenen Dateien,
///   die er schon kennt; Texte anderer ungespeicherter Dateien gehen mit der Anfrage mit.
/// - Marke der Arbeitskopie, Größe und Zeit der geprüften Dateien liest der Hintergrund (IAtlasVcsService.Run).
/// - Der Takt läuft nur mit vcs.checkChanges.beforeCommit und solange eine Prüfung läuft oder ihr Ergebnis gilt. Den
///   Commit-Dialog der IDE erkennt eine eigene TAtlasCommitDialogWatch, damit ihn die Commit-Nachricht (#2587) daneben
///   auch einmal genannt bekommt.
/// Nur Shell.Commits und der Befehl in Shell.Commands rufen sie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.ChangesCheck;

interface

uses
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Startet und beendet die Prüfung der Änderungen.</summary>
  TAtlasVcsShellChangesCheck = class
  public
    /// <summary>Startet den Ablauf mit dem Dienst AVcs; Antworten des Servers nur, solange AScope offen ist.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService); static;
    /// <summary>Hält Ablauf, Takt und Hinweis an.</summary>
    class procedure Stop; static;
    /// <summary>Befehl „Änderungen prüfen“ für die Arbeitskopie des Projekts AProject; nichts, solange der Teil
    /// steht.</summary>
    class procedure Check(const AProject: string); static;
    /// <summary>Übernimmt vcs.checkChanges.beforeCommit.</summary>
    class procedure ApplySettings; static;
    /// <summary>Die IDE hat AFileName gespeichert.</summary>
    class procedure FileSaved(const AFileName: string); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  Vcl.ExtCtrls,
  Vcl.Forms,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Status.Registry,
  Atlas.Plugin.Style.Palette,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Windows.CommitDialog,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.IDE.VersionControl.ChangesCheck.Contract,
  Atlas.IDE.VersionControl.ChangesCheck.Contract.Flow,
  Atlas.IDE.VersionControl.ChangesCheck.Providers.Flow,
  Atlas.IDE.VersionControl.ChangesCheck.Providers.Plan,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Display,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Notice,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Core.ServerAsk,
  Atlas.IDE.VersionControl.Shell.Settings;

const
  /// <summary>Zeitlimit je Scheibe; der Server antwortet sonst nach seiner Vorgabe von wenigen Sekunden.</summary>
  cServerMs = 60000;
  /// <summary>Takt in Millisekunden.</summary>
  cTickMs = 700;

type
  /// <summary>Laufender Ablauf mit Takt, Hinweis und Blick auf den Commit-Dialog.</summary>
  TRunningChangesCheck = class
  private
    FScope: IAtlasModuleScope;
    FVcs: IAtlasVcsService;
    FTimer: TTimer;
    FNotice: TAtlasChangesCheckNotice;
    FDialogs: TAtlasCommitDialogWatch;
    /// <summary>nil vor dem Start und nach dem Anhalten.</summary>
    FFlow: IAtlasChangesCheckFlow;
    /// <summary>Zugänge des Hinweises.</summary>
    function NoticeServices: TAtlasChangesCheckNoticeServices;
    /// <summary>Projekt, ungespeicherte Puffer und Commit-Dialog der IDE in AServices.</summary>
    procedure AddIde(var AServices: TAtlasChangesCheckServices);
    /// <summary>Server, Arbeitskopie und Hintergrund in AServices.</summary>
    procedure AddWork(var AServices: TAtlasChangesCheckServices);
    /// <summary>Statusfeld, Ergebnisfenster, Hinweis und Meldungen in AServices.</summary>
    procedure AddOutput(var AServices: TAtlasChangesCheckServices);
    /// <summary>Zeitgeber: ein Takt, abgesichert.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Ein Takt des Ablaufs; danach erscheint ein Hinweis, der auf die IDE gewartet hat.</summary>
    procedure Tick;
    /// <summary>Hält den Ablauf an; danach erreicht ihn nichts mehr.</summary>
    procedure CloseFlow;
  public
    /// <summary>Startet den Ablauf über den Dienst AVcs mit Antworten, solange AScope offen ist.</summary>
    constructor Create(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Laufender Ablauf.</summary>
    property Flow: IAtlasChangesCheckFlow read FFlow;
  end;

var
  /// <summary>nil, solange der Teil steht.</summary>
  GRunning: TRunningChangesCheck;

/// <summary>Texte ungespeicherter Dateien, die der Server nicht kennt; gleicht vorher die bekannten ab.</summary>
function UnsentTexts(const APlan: IAtlasChangesCheckPlan): TArray<TAtlasChangesCheckText>;
var
  mEdits: IAtlasCodeEdits;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  Result := nil;
  mEdits := TAtlasVcsFeatureServices.CodeEdits;
  if (mEdits = nil) or (TAtlasIdeHost.ActiveSession = nil) then
  begin
    Exit;
  end;
  mEdits.SyncOpenBuffers;
  mFiles := APlan.Unsent(TAtlasDirtyExport.ModifiedFiles, TAtlasIdeHost.ActiveSession.SyncedFiles);
  SetLength(Result, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    Result[mIndex].FileName := mFiles[mIndex];
    Result[mIndex].Text := mEdits.CurrentText(mFiles[mIndex]);
  end;
end;

/// <summary>Namen der ungespeicherten Dateien und Stand ihrer Puffer. Ein Formular, das schon ungespeichert war, ändert
/// sich im Designer, ohne dass sich hier etwas ändert.</summary>
function EditsKey: string;
var
  mBuffers: TArray<IOTAEditBuffer>;
  mView: IOTAEditView;
  mParts: TArray<string>;
  mIndex, mFiles: Integer;
begin
  mParts := TAtlasDirtyExport.ModifiedFiles;
  mFiles := Length(mParts);
  mBuffers := TAtlasIdeFiles.ModifiedBuffers;
  SetLength(mParts, mFiles + Length(mBuffers));
  for mIndex := 0 to High(mBuffers) do
  begin
    mView := mBuffers[mIndex].TopView;
    if mView <> nil then
    begin
      mParts[mFiles + mIndex] := UIntToStr(TAtlasEditorSnapshots.Get(mView).Version);
    end;
  end;
  Result := string.Join(sLineBreak, mParts);
end;

/// <summary>Marke der Arbeitskopie mit dem Projekt AProject; '' ohne. Läuft im Hintergrund.</summary>
function MarkerOf(const AVcs: IAtlasVcsService; const AProject: string): string;
var
  mCopy: IAtlasVersionControl;
begin
  Result := '';
  mCopy := AVcs.ForFolder(ExtractFileDir(AProject), 0);
  if mCopy <> nil then
  begin
    Result := mCopy.ChangeMarker;
  end;
end;

/// <summary>Fenster „Atlas-Ergebnisse“; nil ohne.</summary>
function ResultsWindow: IAtlasResultsItems;
var
  mResults: IAtlasResultsItems;
begin
  Result := nil;
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasResultsItems, mResults) then
  begin
    Result := mResults;
  end;
end;

{ TRunningChangesCheck }

constructor TRunningChangesCheck.Create(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
var
  mServices: TAtlasChangesCheckServices;
begin
  inherited Create;
  FScope := AScope;
  FVcs := AVcs;
  FDialogs := TAtlasCommitDialogWatch.Create;
  FNotice := TAtlasChangesCheckNotice.Create(NoticeServices);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := TimerTick;
  mServices := Default(TAtlasChangesCheckServices);
  mServices.Plan := TAtlasChangesCheckPlan.Create;
  AddIde(mServices);
  AddWork(mServices);
  AddOutput(mServices);
  FFlow := TAtlasChangesCheckFlow.Create(mServices);
  FFlow.ApplySettings;
end;

destructor TRunningChangesCheck.Destroy;
begin
  // Zuerst Ablauf und Takt: Danach erreicht keine Antwort mehr Hinweis und Fenster (Regel 3).
  CloseFlow;
  FTimer.Free;
  FNotice.Free;
  FDialogs.Free;
  inherited Destroy;
end;

procedure TRunningChangesCheck.CloseFlow;
begin
  if FFlow <> nil then
  begin
    FFlow.Close;
    FFlow := nil;
  end;
end;

function TRunningChangesCheck.NoticeServices: TAtlasChangesCheckNoticeServices;
begin
  Result.Colors :=
    function: TAtlasColors
    begin
      Result := TAtlasIdeStyle.Colors;
    end;
  Result.Active :=
    function: Boolean
    begin
      Result := Application.Active;
    end;
  Result.Show :=
    procedure
    begin
      if FFlow <> nil then
      begin
        FFlow.ShowResults;
      end;
    end;
end;

procedure TRunningChangesCheck.AddIde(var AServices: TAtlasChangesCheckServices);
var
  mPlan: IAtlasChangesCheckPlan;
begin
  mPlan := AServices.Plan;
  AServices.BeforeCommit :=
    function: Boolean
    begin
      Result := TAtlasVersionControlShellSettings.Current.VcsCheckChangesBeforeCommit;
    end;
  AServices.ChangedLinesOnly :=
    function: Boolean
    begin
      Result := TAtlasVersionControlShellSettings.Current.VcsCheckChangesChangedLinesOnly;
    end;
  AServices.ActiveProject :=
    function: string
    begin
      Result := TAtlasVcsFeatureServices.SummaryProject;
    end;
  AServices.CommitDialogOpened :=
    function: Boolean
    begin
      Result := Application.Active and (FDialogs.Take(Screen.ActiveForm) <> nil);
    end;
  AServices.UnsentTexts :=
    function: TArray<TAtlasChangesCheckText>
    begin
      Result := UnsentTexts(mPlan);
    end;
  AServices.Edits :=
    function: string
    begin
      Result := EditsKey;
    end;
end;

procedure TRunningChangesCheck.AddWork(var AServices: TAtlasChangesCheckServices);
var
  mVcs: IAtlasVcsService;
  mCommand: string;
begin
  mVcs := FVcs;
  mCommand := AServices.Plan.Command;
  AServices.Marker :=
    function(AProject: string): string
    begin
      Result := MarkerOf(mVcs, AProject);
    end;
  AServices.Ask :=
    function(const AArguments: string; const ADone: TProc<string>): Boolean
    begin
      Result := TAtlasVcsServerAsk.Run(FScope, TAtlasFeature.ChangesCheck, mCommand,
        AArguments, cServerMs, ADone);
    end;
  AServices.Work :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := FVcs.Run(AWork, ADone);
    end;
  AServices.Ticks :=
    function: UInt64
    begin
      Result := TThread.GetTickCount64;
    end;
  AServices.UtcNow :=
    function: TDateTime
    begin
      Result := TTimeZone.Local.ToUniversalTime(Now);
    end;
end;

procedure TRunningChangesCheck.AddOutput(var AServices: TAtlasChangesCheckServices);
begin
  AServices.Display := TAtlasChangesCheckDisplay.Create(TAtlasStatusRegistry.Default);
  AServices.Results :=
    function: IAtlasResultsItems
    begin
      Result := ResultsWindow;
    end;
  AServices.Notify :=
    procedure(AText: string; AHasErrors: Boolean)
    begin
      FNotice.Notify(AText, AHasErrors);
    end;
  AServices.Dismiss :=
    procedure
    begin
      FNotice.Dismiss;
    end;
  AServices.Report :=
    procedure(AText: string)
    begin
      FVcs.Report(AText);
    end;
  AServices.Beat :=
    procedure(AOn: Boolean)
    begin
      FTimer.Enabled := AOn;
    end;
end;

procedure TRunningChangesCheck.TimerTick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.ChangesCheck, Tick);
end;

procedure TRunningChangesCheck.Tick;
begin
  FFlow.Tick;
  FNotice.ShowWaiting;
end;

{ TAtlasVcsShellChangesCheck }

class procedure TAtlasVcsShellChangesCheck.Start(const AScope: IAtlasModuleScope; const AVcs: IAtlasVcsService);
begin
  if GRunning = nil then
  begin
    GRunning := TRunningChangesCheck.Create(AScope, AVcs);
  end;
end;

class procedure TAtlasVcsShellChangesCheck.Stop;
begin
  FreeAndNil(GRunning);
end;

class procedure TAtlasVcsShellChangesCheck.Check(const AProject: string);
begin
  if GRunning <> nil then
  begin
    GRunning.Flow.Check(AProject);
  end;
end;

class procedure TAtlasVcsShellChangesCheck.ApplySettings;
begin
  if GRunning <> nil then
  begin
    GRunning.Flow.ApplySettings;
  end;
end;

class procedure TAtlasVcsShellChangesCheck.FileSaved(const AFileName: string);
begin
  if GRunning <> nil then
  begin
    GRunning.Flow.FileSaved(AFileName);
  end;
end;

end.
