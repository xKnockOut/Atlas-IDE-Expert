/// <summary>Ablauf des Fensters „Atlas-Branches“ in der IDE (#2586): lesen, messen, umschalten und löschen.</summary>
/// <remarks>
/// - ShowWindow zeigt das Fenster und liest die Branches des aktiven Projekts im Hintergrund (IAtlasVcsService.Run).
///   Zuerst steht die Liste, dann folgen Abstand und Stand Branch für Branch. Jedes neue Lesen zählt FGeneration
///   weiter; spätere Ergebnisse des alten verfallen.
/// - Umschalten zählt vorher die lokalen Änderungen und fragt, wenn es welche gibt. Mit ungespeicherten Dateien der
///   Arbeitskopie im Editor schaltet es nicht um: Beim Speichern überschriebe die IDE den neuen Branch.
/// - Löschen zeigt immer erst den Dialog mit den Befehlen. Danach kommen die letzten Stände in die
///   Wiederherstellungsliste (IAtlasBranchRestoreStore); lässt sie sich nicht schreiben, wird nichts gelöscht.
/// - vcs.branches.show aus schließt das Fenster.
/// - Beim allerersten Anlegen dockt das Fenster als Reiter neben der Projektverwaltung an, gemerkt in
///   BranchesWindowPlaced; danach stellt die IDE die Lage aus ihrem Desktop wieder her.
/// Was gilt, entscheidet IAtlasBranchOverviewPlan. Dienste und Umgebung kommen aus der Shell, der das Fenster gehört.
/// Nach dem Freigeben erreicht nichts mehr das Fenster. Nur im Hauptthread; Protokoll ohne Namen.</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Hosting.Flow;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.Base.Foundation.IssueWork,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.BranchOverview.Contract,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Frame;

type
  /// <summary>Was die Branch-Übersicht von außen bekommt (aus der Shell).</summary>
  TAtlasBranchOverviewServices = record
    Plan: IAtlasBranchOverviewPlan;
    /// <summary>Wiederherstellungsliste.</summary>
    Restore: IAtlasBranchRestoreStore;
    /// <summary>Arbeitskopie je Ordner, Meldungen und Arbeit im Hintergrund.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Das größere aus dem übergebenen Mindestwert und dem eingestellten Zeitlimit.</summary>
    AtLeast: TFunc<Cardinal, Cardinal>;
    /// <summary>SVN-Vorgaben für ein Projekt (Ort der Branches).</summary>
    SvnOptions: TFunc<string, TAtlasVcsSvnBranchOptions>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Im Editor geänderte, nicht gespeicherte Dateien mit vollem Pfad.</summary>
    UnsavedFiles: TFunc<TArray<string>>;
    /// <summary>Issue zu einem Branch; nil ohne Tracker. Wird bei jedem Lesen neu gefragt, weil Module kommen und
    /// gehen.</summary>
    Issues: TFunc<IAtlasBranchIssues>;
    /// <summary>Die Arbeitskopie des Projekts hat sich geändert (Bereich „Projekte“ neu abfragen).</summary>
    Changed: TProc<string>;
  end;

  /// <summary>Fenster „Atlas-Branches“ von außen: zeigen, Einstellungen und Thema.</summary>
  TAtlasIdeBranchOverview = class
  private
    /// <summary>Ablauf (IBranchOverviewState).</summary>
    FState: IInterface;
    FWindow: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Frame des Fensters; nil ohne.</summary>
    function CurrentFrame: TAtlasBranchOverviewFrame;
    /// <summary>Zeigt das Fenster, beim allerersten Mal als Reiter neben der Projektverwaltung; False ohne Frame.
    /// </summary>
    function Present: Boolean;
  public
    /// <summary>Startet den Ablauf mit den Diensten aus der Shell und meldet das Fenster bei der IDE an.</summary>
    constructor Create(const AServices: TAtlasBranchOverviewServices);
    /// <summary>Hält den Ablauf an und gibt das Fenster frei; Ergebnisse, die noch unterwegs sind, verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Fenster zeigen und die Branches lesen; nichts, solange vcs.branches.show aus ist.</summary>
    procedure ShowWindow;
    /// <summary>Übernimmt geänderte Einstellungen; ist die Funktion aus, wird das Fenster versteckt.</summary>
    procedure ApplySettings;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ThemeChanged;
    /// <summary>True, wenn die Funktion in den Einstellungen an ist.</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.UITypes,
  Vcl.Controls,
  Vcl.Dialogs,
  Vcl.Forms,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Windows.DockWindow,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Cells,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.DeleteDialog,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Settings,
  Atlas.IDE.VersionControl.BranchOverview.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasBranches';
  /// <summary>Zeitlimit je lokalem Aufruf (Git, svn info) in ms; vcs.timeoutSeconds, wenn größer.</summary>
  cLocalTimeoutMs = 10000;
  /// <summary>Zeitlimit für Aufrufe mit dem Server (svn, git push) und das Umschalten in ms.</summary>
  cServerTimeoutMs = 120000;

type
  /// <summary>Zugang zum laufenden Ablauf hinter FState.</summary>
  IBranchOverviewState = interface
    ['{B7C0E3D9-52A8-4B1E-9F46-0D83A6C5E217}']
    /// <summary>Hört auf: löst das Fenster, spätere Ergebnisse verfallen.</summary>
    procedure Close;
    /// <summary>Liest die Branches des aktiven Projekts neu; nichts, solange umgeschaltet oder gelöscht wird (danach
    /// liest der Ablauf selbst neu).</summary>
    procedure Load;
    /// <summary>Liest, wenn der Frame neu und noch leer ist.</summary>
    procedure EnsureData;
  end;

  /// <summary>Ablauf des Fensters; lebt, bis das letzte Ergebnis aus dem Hintergrund da ist.</summary>
  TBranchOverviewState = class(TInterfacedObject, IBranchOverviewState)
  private
    FServices: TAtlasBranchOverviewServices;
    /// <summary>Frame des Fensters; nil ohne.</summary>
    FFrameOf: TFunc<TAtlasBranchOverviewFrame>;
    FClosed: Boolean;
    /// <summary>Umschalten oder Löschen läuft.</summary>
    FBusy: Boolean;
    /// <summary>Der Frame ist neu (auch nach dem Wechsel des Desktops) und noch leer.</summary>
    FNewFrame: Boolean;
    /// <summary>Zählt jedes Lesen; Ergebnisse eines älteren verfallen.</summary>
    FGeneration: Integer;
    FProject: string;
    FOptions: TAtlasVcsSvnBranchOptions;
    /// <summary>Gewählte Basis; '' = Hauptbranch.</summary>
    FBase: string;
    FData: TAtlasBranchOverviewData;
    { IBranchOverviewState }
    procedure Close;
    procedure Load;
    procedure EnsureData;
    /// <summary>Gilt ein Ergebnis des Lesens AGeneration noch?</summary>
    function Current(AGeneration: Integer): Boolean;
    /// <summary>Frame des Fensters; nil ohne Fenster oder nach Close.</summary>
    function Frame: TAtlasBranchOverviewFrame;
    /// <summary>Name des Projekts für die Statuszeile.</summary>
    function ProjectName: string;
    /// <summary>Arbeitskopie des Projekts für den Hintergrund; AServer: mit dem längeren Zeitlimit.</summary>
    function Opener(AServer: Boolean): TFunc<IAtlasVersionControl>;
    /// <summary>Startet AWork und danach ADone, wenn das Lesen von jetzt dann noch gilt. Ohne laufenden Dienst steht
    /// der Hinweis „keine Arbeitskopie“ im Fenster.</summary>
    procedure Run(const AWork, ADone: TProc);
    /// <summary>Umschalten oder Löschen beginnt bzw. endet; laufende Messungen verfallen beim Beginn.</summary>
    procedure SetBusy(ABusy: Boolean);
    /// <summary>Neuen Frame mit den Rückrufen verbinden.</summary>
    procedure Wire(AFrame: TAtlasBranchOverviewFrame);
    /// <summary>Issue je Branch vom Tracker holen; ohne Tracker keine.</summary>
    procedure ReadIssues;
    /// <summary>Gelesene Daten zeigen und mit dem Messen beginnen.</summary>
    procedure ShowData(const AData: TAtlasBranchOverviewData);
    /// <summary>Misst den Branch AIndex und danach die folgenden.</summary>
    procedure Measure(AIndex: Integer);
    /// <summary>Basis gewechselt: Stand aller Branches neu ermitteln.</summary>
    procedure ChangeBase(const ABase: string);
    /// <summary>Lokale Änderungen zählen, gegebenenfalls fragen und auf den Branch AIndex umschalten.</summary>
    procedure Switch(AIndex: Integer);
    /// <summary>Umschalten ohne weitere Frage.</summary>
    procedure SwitchNow(const ABranch: TAtlasVcsBranchStatus);
    /// <summary>Gibt es im Editor ungespeicherte Dateien der Arbeitskopie?</summary>
    function Unsaved: Boolean;
    /// <summary>Dialog zum Löschen der Branches AIndexes und nach der Bestätigung DeleteNow.</summary>
    procedure Delete(const AIndexes: TArray<Integer>);
    /// <summary>Bestätigten Auftrag ARequest im Hintergrund ausführen (neu lesen, Wiederherstellungsliste, löschen) und
    /// melden.</summary>
    procedure DeleteNow(const ARequest: TAtlasVcsCleanupRequest);
    /// <summary>Nach Umschalten oder Löschen: melden, Knöpfe freigeben und neu lesen.</summary>
    procedure Finish(const AMessage: string);
    /// <summary>Wiederherstellungsliste mit dem Programm für .txt öffnen.</summary>
    procedure OpenRestoreList;
  public
    /// <summary>Verbindet das Fenster, dessen Frame AFrameOf liefert, mit den Diensten AServices.</summary>
    constructor Create(const AServices: TAtlasBranchOverviewServices;
      const AFrameOf: TFunc<TAtlasBranchOverviewFrame>);
  end;

/// <summary>Führt AProc geschützt aus; Fehler gehen ins Protokoll.</summary>
procedure Guarded(const AProc: TProc);
begin
  TAtlasGuard.Run(TAtlasFeature.Branches, AProc);
end;

/// <summary>Ja/Nein-Frage AText im Thema der IDE; vorgewählt ist „Nein“.</summary>
function Confirmed(const AText: string): Boolean;
var
  mDialog: TForm;
begin
  mDialog := CreateMessageDialog(AText, mtConfirmation, [mbYes, mbNo], mbNo);
  try
    TAtlasIdeDockWindow.ApplyIdeTheme(mDialog);
    mDialog.Position := poMainFormCenter;
    Result := mDialog.ShowModal = mrYes;
  finally
    mDialog.Free;
  end;
end;

/// <summary>Hängt vor dem Löschen den Abschnitt der Arbeitskopie ARoot an die Wiederherstellungsliste AStore.</summary>
function RestoreSaver(const APlan: IAtlasBranchOverviewPlan; const AStore: IAtlasBranchRestoreStore;
  const ARoot: string): TAtlasBranchRestoreSave;
begin
  Result :=
    function(const ARequest: TAtlasVcsCleanupRequest): Boolean
    begin
      Result := AStore.Append(APlan.RestoreText(ARequest, ARoot, Now));
    end;
end;

{ TBranchOverviewState }

constructor TBranchOverviewState.Create(const AServices: TAtlasBranchOverviewServices;
  const AFrameOf: TFunc<TAtlasBranchOverviewFrame>);
begin
  inherited Create;
  FServices := AServices;
  FFrameOf := AFrameOf;
end;

procedure TBranchOverviewState.Close;
var
  mFrame: TAtlasBranchOverviewFrame;
begin
  mFrame := Frame;
  FClosed := True;
  Inc(FGeneration);
  if mFrame <> nil then
  begin
    mFrame.Unbind;
  end;
  FServices := Default(TAtlasBranchOverviewServices);
  FFrameOf := nil;
end;

function TBranchOverviewState.Current(AGeneration: Integer): Boolean;
begin
  Result := not FClosed and (AGeneration = FGeneration);
end;

function TBranchOverviewState.Frame: TAtlasBranchOverviewFrame;
begin
  Result := nil;
  if not FClosed then
  begin
    Result := FFrameOf();
  end;
end;

function TBranchOverviewState.ProjectName: string;
begin
  Result := ChangeFileExt(ExtractFileName(FProject), '');
end;

function TBranchOverviewState.Opener(AServer: Boolean): TFunc<IAtlasVersionControl>;
var
  mVcs: IAtlasVcsService;
  mFolder: string;
  mTimeoutMs: Cardinal;
begin
  // Nur eigene Kopien einfangen: Der Hintergrund liest keine Felder.
  mVcs := FServices.Vcs;
  mFolder := ExtractFileDir(FProject);
  mTimeoutMs := FServices.AtLeast(cLocalTimeoutMs);
  if AServer or (FData.Kind = TAtlasVcsKind.Svn) then
  begin
    mTimeoutMs := FServices.AtLeast(cServerTimeoutMs);
  end;
  Result :=
    function: IAtlasVersionControl
    begin
      Result := mVcs.ForFolder(mFolder, mTimeoutMs);
    end;
end;

procedure TBranchOverviewState.Run(const AWork, ADone: TProc);
var
  mKeep: IInterface;
  mDone: TProc;
  mGeneration: Integer;
begin
  mKeep := Self;
  mDone := ADone;
  mGeneration := FGeneration;
  if not FServices.Vcs.Run(AWork,
    procedure
    begin
      if (mKeep <> nil) and Current(mGeneration) then
      begin
        Guarded(mDone);
      end;
    end) then
  begin
    SetBusy(False);
    if Frame <> nil then
    begin
      Frame.ShowNotice(ProjectName, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.NoVcs));
    end;
  end;
end;

procedure TBranchOverviewState.SetBusy(ABusy: Boolean);
begin
  FBusy := ABusy;
  if ABusy then
  begin
    Inc(FGeneration);
  end;
  if Frame <> nil then
  begin
    Frame.SetBusy(ABusy);
  end;
end;

procedure TBranchOverviewState.Wire(AFrame: TAtlasBranchOverviewFrame);
var
  mHandlers: TAtlasBranchOverviewHandlers;
begin
  mHandlers := Default(TAtlasBranchOverviewHandlers);
  mHandlers.Refresh :=
    procedure
    begin
      Guarded(Load);
    end;
  mHandlers.BaseChanged :=
    procedure(ABase: string)
    begin
      Guarded(
        procedure
        begin
          ChangeBase(ABase);
        end);
    end;
  mHandlers.Switch :=
    procedure(AIndex: Integer)
    begin
      Guarded(
        procedure
        begin
          Switch(AIndex);
        end);
    end;
  mHandlers.Delete :=
    procedure(AIndexes: TArray<Integer>)
    begin
      Guarded(
        procedure
        begin
          Delete(AIndexes);
        end);
    end;
  mHandlers.OpenRestoreList :=
    procedure
    begin
      Guarded(OpenRestoreList);
    end;
  AFrame.Bind(FServices.Plan, mHandlers);
  FNewFrame := True;
end;

procedure TBranchOverviewState.EnsureData;
begin
  if FNewFrame then
  begin
    Load;
  end;
end;

procedure TBranchOverviewState.Load;
var
  mProject, mConfigured, mBase: string;
  mPlan: IAtlasBranchOverviewPlan;
  mOpen: TFunc<IAtlasVersionControl>;
  mOptions: TAtlasVcsSvnBranchOptions;
  mData: TAtlasBranchOverviewData;
  mEmpty: Boolean;
begin
  if (Frame = nil) or FBusy then
  begin
    Exit;
  end;
  mEmpty := FNewFrame;
  mProject := FServices.ActiveProject();
  Inc(FGeneration);
  if not SameText(mProject, FProject) or (Length(FData.Branches) = 0) then
  begin
    FBase := '';
    FData := Default(TAtlasBranchOverviewData);
    FProject := mProject;
    mEmpty := True;
  end;
  if mEmpty then
  begin
    Frame.ShowNotice(ProjectName, TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.Loading));
  end;
  if mProject = '' then
  begin
    Frame.ShowNotice('', TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.NoVcs));
    Exit;
  end;
  FNewFrame := False;
  FOptions := FServices.SvnOptions(mProject);
  mConfigured := FServices.Vcs.MainBranchOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject));
  mBase := FBase;
  mPlan := FServices.Plan;
  mOptions := FOptions;
  mOpen := Opener(True);
  mData := Default(TAtlasBranchOverviewData);
  // Arbeit und Ergebnis teilen sich mData; das Ergebnis kommt erst nach der Arbeit.
  Run(
    procedure
    begin
      mData := mPlan.Read(mOpen(), mOptions, mConfigured, mBase);
    end,
    procedure
    begin
      ShowData(mData);
    end);
end;

procedure TBranchOverviewState.ReadIssues;
var
  mIssues: IAtlasBranchIssues;
  mNames: TArray<string>;
  mIndex: Integer;
begin
  FData.Issues := nil;
  mIssues := FServices.Issues();
  if mIssues <> nil then
  begin
    SetLength(mNames, Length(FData.Branches));
    for mIndex := 0 to High(mNames) do
    begin
      mNames[mIndex] := FData.Branches[mIndex].LocalName;
    end;
    FData.Issues := mIssues.IssuesOf(FProject, mNames);
  end;
end;

procedure TBranchOverviewState.ShowData(const AData: TAtlasBranchOverviewData);
begin
  FData := AData;
  TAtlasGuard.Log(Format('Branches: %s, %d, %s', [AtlasVcsKindName(FData.Kind), Length(FData.Branches),
    AtlasVcsOutcomeName(FData.Outcome)]));
  if Frame = nil then
  begin
    Exit;
  end;
  if FData.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Frame.ShowNotice(ProjectName, TAtlasBranchOverviewCells.Notice(FData));
    Exit;
  end;
  ReadIssues;
  Frame.SetData(FData, ProjectName, Length(FData.Branches) > 0);
  Measure(0);
end;

procedure TBranchOverviewState.Measure(AIndex: Integer);
var
  mPlan: IAtlasBranchOverviewPlan;
  mOpen: TFunc<IAtlasVersionControl>;
  mOptions: TAtlasVcsSvnBranchOptions;
  mData: TAtlasBranchOverviewData;
  mBranch: TAtlasVcsBranchStatus;
begin
  if AIndex > High(FData.Branches) then
  begin
    // Zustände, die der Tracker seit dem Lesen im Hintergrund nachgefragt hat.
    ReadIssues;
    Frame.SetIssues(FData.Issues);
    Exit;
  end;
  mPlan := FServices.Plan;
  mOptions := FOptions;
  mOpen := Opener(False);
  // Eigene Kopie für den Hintergrund: Das Fenster liest FData weiter.
  mData := FData;
  mData.Branches := Copy(FData.Branches);
  mBranch := mData.Branches[AIndex];
  Run(
    procedure
    begin
      mBranch := mPlan.Measure(mOpen(), mOptions, mData, AIndex);
    end,
    procedure
    begin
      FData.Branches[AIndex] := mBranch;
      if Frame <> nil then
      begin
        Frame.SetBranch(AIndex, mBranch, AIndex < High(FData.Branches));
        Measure(AIndex + 1);
      end;
    end);
end;

procedure TBranchOverviewState.ChangeBase(const ABase: string);
var
  mIndex: Integer;
begin
  if FBusy or (ABase = '') or (ABase = FData.Base) then
  begin
    Exit;
  end;
  Inc(FGeneration);
  FBase := ABase;
  FData.Base := ABase;
  for mIndex := 0 to High(FData.Branches) do
  begin
    FData.Branches[mIndex].Ahead := -1;
    FData.Branches[mIndex].Behind := -1;
    FData.Branches[mIndex].State := TAtlasVcsBranchMergeState.Unknown;
  end;
  if Frame <> nil then
  begin
    Frame.SetData(FData, ProjectName, True);
    Measure(0);
  end;
end;

procedure TBranchOverviewState.Switch(AIndex: Integer);
var
  mOpen: TFunc<IAtlasVersionControl>;
  mBranch: TAtlasVcsBranchStatus;
  mCount: Integer;
begin
  if FBusy or not FServices.Plan.CanSwitch(FData, AIndex) then
  begin
    Exit;
  end;
  mBranch := FData.Branches[AIndex];
  mOpen := Opener(False);
  // Unbekannt ist nicht „keine“: Dann fragt Atlas auch.
  mCount := -1;
  SetBusy(True);
  Run(
    procedure
    var
      mVcs: IAtlasVersionControl;
      mChanges: TArray<TAtlasVcsChange>;
    begin
      mVcs := mOpen();
      if (mVcs <> nil) and (mVcs.Changes(mChanges) = TAtlasVcsOutcome.Ok) then
      begin
        mCount := TAtlasVcsBranchPlan.LocalChanges(mChanges);
      end;
    end,
    procedure
    begin
      if Unsaved then
      begin
        FServices.Vcs.Report(TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.SwitchUnsaved));
        Finish('');
      end
      else if (mCount = 0) or Confirmed(TAtlasBranchOverviewCells.SwitchQuestion(mBranch.LocalName,
        mCount)) then
      begin
        SwitchNow(mBranch);
      end
      else
      begin
        Finish('');
      end;
    end);
end;

function TBranchOverviewState.Unsaved: Boolean;
begin
  Result := Assigned(FServices.UnsavedFiles) and
    TAtlasVcsBranchPlan.AnyInFolder(FServices.UnsavedFiles(), FData.Root);
end;

procedure TBranchOverviewState.SwitchNow(const ABranch: TAtlasVcsBranchStatus);
var
  mPlan: IAtlasBranchOverviewPlan;
  mOpen: TFunc<IAtlasVersionControl>;
  mOptions: TAtlasVcsSvnBranchOptions;
  mBranch: TAtlasVcsBranchStatus;
  mOutcome: TAtlasVcsOutcome;
begin
  mPlan := FServices.Plan;
  mOptions := FOptions;
  mBranch := ABranch;
  mOutcome := TAtlasVcsOutcome.Failed;
  mOpen := Opener(True);
  Run(
    procedure
    begin
      mOutcome := mPlan.Switch(mOpen(), mOptions, mBranch);
    end,
    procedure
    begin
      TAtlasGuard.Log('Branches: umschalten, ' + AtlasVcsOutcomeName(mOutcome));
      if mOutcome = TAtlasVcsOutcome.Ok then
      begin
        Finish(TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.SwitchDone, [mBranch.LocalName]));
      end
      else
      begin
        Finish(TAtlasBranchOverviewTexts.Fmt(TAtlasBranchOverviewTextId.SwitchFailed, [mBranch.LocalName,
          TAtlasBranchOverviewCells.Reason(FData.Kind, mOutcome)]));
      end;
    end);
end;

procedure TBranchOverviewState.Delete(const AIndexes: TArray<Integer>);
var
  mRequest: TAtlasVcsCleanupRequest;
begin
  if not FBusy and (Length(AIndexes) > 0) and
    TAtlasBranchDeleteDialog.Execute(FServices.Plan, FData, AIndexes, mRequest) then
  begin
    DeleteNow(mRequest);
  end;
end;

procedure TBranchOverviewState.DeleteNow(const ARequest: TAtlasVcsCleanupRequest);
var
  mPlan: IAtlasBranchOverviewPlan;
  mOpen: TFunc<IAtlasVersionControl>;
  mOptions: TAtlasVcsSvnBranchOptions;
  mRequest: TAtlasVcsCleanupRequest;
  mRun: TAtlasBranchDeleteRun;
  mFile: string;
  mSave: TAtlasBranchRestoreSave;
begin
  mPlan := FServices.Plan;
  mOptions := FOptions;
  mRequest := ARequest;
  mFile := FServices.Restore.FileName;
  mSave := RestoreSaver(mPlan, FServices.Restore, FData.Root);
  mRun := Default(TAtlasBranchDeleteRun);
  mOpen := Opener(True);
  SetBusy(True);
  Run(
    procedure
    begin
      mRun := mPlan.Delete(mOpen(), mOptions, mRequest, mSave);
    end,
    procedure
    begin
      TAtlasGuard.Log(Format('Branches: %d deleted, %d failed, %d changed, %s', [mRun.Deleted,
        Length(mRun.Failed), Length(mRun.Changed), AtlasVcsOutcomeName(mRun.Reason)]));
      if Length(mRun.Changed) > 0 then
      begin
        FServices.Vcs.Report(TAtlasBranchOverviewCells.ChangedMessage(mRun));
      end;
      Finish(TAtlasBranchOverviewCells.DeleteMessage(mRequest.Kind, mRun, mFile));
    end);
end;

procedure TBranchOverviewState.Finish(const AMessage: string);
begin
  if AMessage <> '' then
  begin
    FServices.Vcs.Report(AMessage);
    FServices.Changed(FProject);
  end;
  SetBusy(False);
  Load;
end;

procedure TBranchOverviewState.OpenRestoreList;
var
  mFile: string;
begin
  mFile := FServices.Restore.FileName;
  if FileExists(mFile) then
  begin
    ShellExecute(0, 'open', PChar(mFile), nil, nil, SW_SHOWNORMAL);
  end
  else
  begin
    FServices.Vcs.Report(TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.RestoreMissing));
  end;
end;

{ TAtlasIdeBranchOverview }

constructor TAtlasIdeBranchOverview.Create(const AServices: TAtlasBranchOverviewServices);
var
  mState: TBranchOverviewState;
  mAlive: IAtlasRequestAlive;
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  mAlive := FAlive;
  mState := TBranchOverviewState.Create(AServices,
    function: TAtlasBranchOverviewFrame
    begin
      Result := CurrentFrame;
    end);
  FState := mState;
  // Früh anmelden, damit die IDE das Fenster im Desktop speichert und wiederherstellt (#879).
  FWindow := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasBranchOverviewTexts.Text(TAtlasBranchOverviewTextId.Caption);
    end, TAtlasBranchOverviewFrame,
    procedure(AFrame: TCustomFrame)
    begin
      mState.Wire(TAtlasBranchOverviewFrame(AFrame));
      // Vom Desktop wiederhergestellt: lesen, sobald der Aufbau durch ist (dann ist meist auch das Projekt da).
      TAtlasMainThread.ForceQueue(TAtlasFeature.Branches,
        procedure
        begin
          if mAlive.Alive and Enabled and FWindow.Visible then
          begin
            (FState as IBranchOverviewState).EnsureData;
          end;
        end);
    end);
end;

destructor TAtlasIdeBranchOverview.Destroy;
var
  mState: IBranchOverviewState;
begin
  FAlive.Kill;
  if Supports(FState, IBranchOverviewState, mState) then
  begin
    mState.Close;
  end;
  FState := nil;
  FWindow.Free;
  inherited Destroy;
end;

function TAtlasIdeBranchOverview.CurrentFrame: TAtlasBranchOverviewFrame;
begin
  Result := nil;
  // Beim Anmelden kann die IDE den Frame schon liefern, bevor FWindow steht.
  if FWindow <> nil then
  begin
    Result := TAtlasBranchOverviewFrame(FWindow.Frame);
  end;
end;

function TAtlasIdeBranchOverview.Present: Boolean;
var
  mNext: TAtlasBranchOverviewValues;
begin
  // Lebt die Form noch (X versteckt nur), wird sie samt Gastgebern gezeigt; sonst neu angelegt.
  if FWindow.PresentBesideProjectManager(TAtlasBranchOverviewSettings.Stored.BranchesWindowPlaced) then
  begin
    mNext := TAtlasBranchOverviewSettings.Stored;
    mNext.BranchesWindowPlaced := True;
    TAtlasBranchOverviewSettings.Update(mNext);
  end;
  Result := CurrentFrame <> nil;
end;

procedure TAtlasIdeBranchOverview.ShowWindow;
begin
  if Enabled and Present then
  begin
    (FState as IBranchOverviewState).Load;
    CurrentFrame.FocusList;
  end;
end;

procedure TAtlasIdeBranchOverview.ApplySettings;
begin
  if not Enabled then
  begin
    FWindow.Hide;
  end;
end;

procedure TAtlasIdeBranchOverview.ThemeChanged;
begin
  FWindow.ApplyTheme;
end;

class function TAtlasIdeBranchOverview.Enabled: Boolean;
begin
  Result := TAtlasBranchOverviewSettings.Current.VcsBranchesShow and not TAtlasGuard.Disabled(TAtlasFeature.Branches);
end;

end.
