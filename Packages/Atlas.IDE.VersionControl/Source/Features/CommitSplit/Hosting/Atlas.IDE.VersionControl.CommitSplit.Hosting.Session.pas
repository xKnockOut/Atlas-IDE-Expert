/// <summary>Ablauf des Fensters „Atlas-Commits aufteilen“ (#2589): Vorschlag holen, umsortieren, anlegen und
/// zurücknehmen; ohne Open Tools API.</summary>
/// <remarks>
/// - Load fragt den Server nach dem Vorschlag zum aktiven Projekt und im Hintergrund, ob sich das letzte Aufteilen noch
///   zurücknehmen lässt. Jedes Laden zählt RunCount weiter; Antworten von davor verfallen. Bis zum Vorschlag steht der
///   Fortschritt des Servers im Fenster, und Stop bricht ab.
/// - Beim erneuten Zeigen und nach dem Zurücknehmen vergleicht der Server die Dateien. Haben sie sich geändert, ersetzt
///   der neue Vorschlag die Aufteilung; eine von Hand geänderte bleibt mit einer Warnung stehen. Das gilt auch, wenn
///   erst das Nachrechnen es merkt, weil der Server neu gestartet ist (#4352).
/// - Jede Änderung steht sofort im Fenster. Nachrichten und Abhängigkeiten rechnet danach der Server neu; bis dahin ist
///   „Commits anlegen“ gesperrt. Es läuft höchstens eine Anfrage: Ändert sich inzwischen etwas, verfällt ihre Antwort,
///   und es folgt eine neue. Rechnet der Server dann noch, bricht er ab.
/// - Ein neuer Titel oder eine eigene Nachricht braucht den Server nicht.
/// - Anlegen und Zurücknehmen laufen im Hintergrund, solange ist alles gesperrt. Nach dem Zurücknehmen steht die
///   Aufteilung von vorher wieder da und wird mit ihrer Kennung geprüft.
/// Was gilt, entscheidet IAtlasCommitSplitPlan. Nach Close erreicht nichts mehr das Fenster. Nur im Hauptthread;
/// Protokoll ohne Namen.</remarks>
unit Atlas.IDE.VersionControl.CommitSplit.Hosting.Session;

interface

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.ToolsApi.Windows.Contract.DockSession,
  Atlas.ToolsApi.Windows.DockSession,
  Atlas.IDE.VersionControl.CommitSplit.Contract,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Cells,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Frame,
  Atlas.IDE.VersionControl.CommitSplit.Hosting.Texts;

type
  /// <summary>Hört, wie weit der Server ist: Schritt, fertige und alle Dateien. False: Er soll aufhören.</summary>
  TAtlasCommitSplitProgress = TFunc<string, Integer, Integer, Boolean>;

  /// <summary>Fragt den Server mit den Argumenten AArguments; rechnet er länger, hört AProgress davon. ADone bekommt
  /// die Antwort, '' ohne und nach dem Abbruch. False: kein Server.</summary>
  TAtlasCommitSplitAsk = reference to function(const AArguments: string; const AProgress: TAtlasCommitSplitProgress;
    const ADone: TProc<string>): Boolean;

  /// <summary>Was der Ablauf von außen bekommt (aus der Shell).</summary>
  TAtlasCommitSplitServices = record
    /// <summary>Frame des Fensters; nil ohne. Die IDE gibt ihn mit dem Fenster frei, deshalb jedes Mal gefragt.
    /// </summary>
    Frame: TFunc<TAtlasCommitSplitFrame>;
    /// <summary>Rechnung zur Aufteilung.</summary>
    Plan: IAtlasCommitSplitPlan;
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasCommitSplitAsk;
    /// <summary>Arbeit im Hintergrund.</summary>
    Run: TAtlasDockRun;
    /// <summary>Verteiler der Arbeitskopie zu einem Ordner; nil ohne. Nur im Hintergrund.</summary>
    Open: TFunc<string, IAtlasVcsCommitSplit>;
    /// <summary>Projektdatei des aktiven Projekts; '' ohne.</summary>
    ActiveProject: TFunc<string>;
    /// <summary>Geänderte, nicht gespeicherte Dateien im Editor.</summary>
    UnsavedFiles: TFunc<TArray<string>>;
    /// <summary>Datei an einer Zeile (0-basiert) im Editor zeigen.</summary>
    OpenFile: TProc<string, Integer>;
    /// <summary>Die Arbeitskopie des Projekts hat sich geändert (Bereich „Projekte“ neu abfragen).</summary>
    Changed: TProc<string>;
  end;

  /// <summary>Zugang zum laufenden Ablauf.</summary>
  IAtlasCommitSplitSession = interface(IAtlasDockSession)
    ['{6D0C2F5A-91B4-4E73-8A2C-7F3E15B9D064}']
    /// <summary>Verbindet den neuen Frame AFrame mit dem Ablauf und zeigt den Stand.</summary>
    procedure Wire(AFrame: TCustomFrame);
    /// <summary>Neuer Vorschlag für das aktive Projekt.</summary>
    procedure Load;
    /// <summary>Beim Zeigen des Fensters: Eine Aufteilung desselben Projekts bleibt und wird geprüft, sonst Load.
    /// </summary>
    procedure Refresh;
  end;

  /// <summary>Ablauf des Fensters; lebt, bis das letzte Ergebnis aus dem Hintergrund da ist.</summary>
  TAtlasCommitSplitSession = class(TAtlasDockSession, IAtlasDockSession, IAtlasCommitSplitSession)
  private
    FServices: TAtlasCommitSplitServices;
    /// <summary>Eine Anfrage an den Server läuft.</summary>
    FAsking: Boolean;
    /// <summary>Seit der laufenden Anfrage hat sich die Aufteilung geändert.</summary>
    FAskAgain: Boolean;
    /// <summary>Die laufende Anfrage vergleicht die Dateien.</summary>
    FChecking: Boolean;
    /// <summary>Die nächste Anfrage muss die Dateien vergleichen: Während der laufenden wurde es verlangt.</summary>
    FCheckAgain: Boolean;
    /// <summary>Der Benutzer hat die Aufteilung geändert; ein neuer Vorschlag ersetzt sie nur auf Befehl.</summary>
    FEdited: Boolean;
    /// <summary>Dateien der Arbeitskopie waren beim letzten Vorschlag ungespeichert.</summary>
    FUnsaved: Boolean;
    FProject: string;
    /// <summary>Meldung zum letzten Befehl; '' zeigt die zur Aufteilung.</summary>
    FNote: TAtlasSplitNote;
    /// <summary>Gezeigter Stand.</summary>
    FView: TAtlasCommitSplitView;
    { IAtlasCommitSplitSession }
    /// <inheritdoc/>
    procedure Load;
    /// <inheritdoc/>
    procedure Refresh;
    /// <inheritdoc/>
    procedure EnsureData;
    /// <summary>Frame des Fensters; nil ohne oder nach Close.</summary>
    function Frame: TAtlasCommitSplitFrame;
    /// <summary>Rückrufe des Fensters.</summary>
    function Handlers: TAtlasCommitSplitHandlers;
    /// <summary>Ist gerade eine Datei der Arbeitskopie im Editor geändert und nicht gespeichert?</summary>
    function HasUnsaved: Boolean;
    /// <summary>Meldung über dem Baum.</summary>
    function NoteNow: TAtlasSplitNote;
    /// <summary>Stand zeigen.</summary>
    procedure Show;
    /// <summary>Neu laden und danach ANote zeigen.</summary>
    procedure Reload(const ANote: TAtlasSplitNote);
    /// <summary>Aufteilung an den Server schicken; läuft schon eine Anfrage, danach. Mit ACheck vergleicht er die
    /// Dateien mit denen der Aufteilung.</summary>
    procedure Ask(ACheck: Boolean);
    /// <summary>Stellt die Anfrage, die während der letzten verlangt wurde; False, wenn keine verlangt ist.</summary>
    function AskedAgain: Boolean;
    /// <summary>Behält die von Hand geänderte Aufteilung, obwohl sich die Dateien geändert haben, und warnt.</summary>
    procedure KeepEdited;
    /// <summary>Zeigt beim Laden den Schritt AStage mit ADone von ATotal Dateien; False, wenn die Antwort der laufenden
    /// Anfrage nicht mehr zählt.</summary>
    function Progress(const AStage: string; ADone, ATotal: Integer): Boolean;
    /// <summary>Bricht das Laden ab.</summary>
    procedure Stop;
    /// <summary>Antwort AJson des Servers übernehmen.</summary>
    procedure Answer(const AJson: string);
    /// <summary>Geänderte Aufteilung zeigen und, wenn nötig, nachrechnen lassen.</summary>
    procedure Change(const AData: TAtlasCommitSplitData);
    /// <summary>AWork im Hintergrund, ADone danach, wenn der Lauf noch gilt.</summary>
    function Work(const AWork, ADone: TProc): Boolean;
    /// <summary>Alles sperren und AText zeigen.</summary>
    procedure Lock(AText: TAtlasCommitSplitTextId);
    /// <summary>Im Hintergrund fragen, ob sich das letzte Aufteilen zurücknehmen lässt.</summary>
    procedure CheckUndo;
    /// <summary>Commits bzw. Änderungslisten anlegen. Kamen seit dem Vorschlag ungespeicherte Dateien dazu, warnt der
    /// erste Aufruf nur.</summary>
    procedure Apply;
    /// <summary>Ergebnis von Apply zeigen.</summary>
    procedure Applied(AOutcome: TAtlasVcsOutcome; const AResult: TAtlasVcsSplitResult);
    /// <summary>Letztes Aufteilen zurücknehmen.</summary>
    procedure Undo;
    /// <summary>Ergebnis von Undo zeigen.</summary>
    procedure Undone(AOutcome: TAtlasVcsOutcome; const AResult: TAtlasVcsSplitResult);
    /// <summary>Blöcke in eine neue Gruppe verschieben und deren Titel anbieten.</summary>
    procedure Group(const ABlocks: TArray<Integer>);
    /// <summary>Neue Nachricht AText der Gruppe AGroup.</summary>
    procedure Word(AGroup: Integer; const AText: string);
    /// <summary>Block ABlock im Editor zeigen.</summary>
    procedure OpenBlock(ABlock: Integer);
  protected
    /// <inheritdoc/>
    function CurrentFrame: TCustomFrame; override;
    /// <inheritdoc/>
    procedure Attach(AFrame: TCustomFrame); override;
    /// <inheritdoc/>
    procedure Detach(AFrame: TCustomFrame); override;
  public
    /// <summary>Ablauf mit den Diensten AServices, noch ohne Fenster.</summary>
    constructor Create(const AServices: TAtlasCommitSplitServices);
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Uris;

/// <summary>Führt AProc geschützt aus; Fehler gehen ins Protokoll.</summary>
procedure Guarded(const AProc: TProc);
begin
  TAtlasGuard.Run(TAtlasFeature.CommitSplit, AProc);
end;

/// <summary>Hinweis mit dem Text AId.</summary>
function InfoNote(AId: TAtlasCommitSplitTextId): TAtlasSplitNote;
begin
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Info, TAtlasCommitSplitTexts.Text(AId));
end;

/// <summary>Warnung mit dem Text AId.</summary>
function WarningNote(AId: TAtlasCommitSplitTextId): TAtlasSplitNote;
begin
  Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning, TAtlasCommitSplitTexts.Text(AId));
end;

{ TAtlasCommitSplitSession }

constructor TAtlasCommitSplitSession.Create(const AServices: TAtlasCommitSplitServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasCommitSplitSession.CurrentFrame: TCustomFrame;
begin
  Result := FServices.Frame();
end;

procedure TAtlasCommitSplitSession.Attach(AFrame: TCustomFrame);
begin
  TAtlasCommitSplitFrame(AFrame).Bind(Handlers);
  Show;
end;

procedure TAtlasCommitSplitSession.Detach(AFrame: TCustomFrame);
begin
  if AFrame <> nil then
  begin
    TAtlasCommitSplitFrame(AFrame).Unbind;
  end;
  FServices := Default(TAtlasCommitSplitServices);
end;

function TAtlasCommitSplitSession.Frame: TAtlasCommitSplitFrame;
begin
  Result := TAtlasCommitSplitFrame(LiveFrame);
end;

function TAtlasCommitSplitSession.Handlers: TAtlasCommitSplitHandlers;
begin
  Result := Default(TAtlasCommitSplitHandlers);
  Result.Apply :=
    procedure
    begin
      Apply;
    end;
  Result.Undo :=
    procedure
    begin
      Undo;
    end;
  Result.Propose :=
    procedure
    begin
      Load;
    end;
  Result.Stop :=
    procedure
    begin
      Stop;
    end;
  Result.Move :=
    procedure(ABlocks: TArray<Integer>; AGroup: Integer)
    begin
      Change(FServices.Plan.Moved(FView.Data, ABlocks, AGroup));
    end;
  Result.Group :=
    procedure(ABlocks: TArray<Integer>)
    begin
      Group(ABlocks);
    end;
  Result.Shift :=
    procedure(AGroup, ADelta: Integer)
    begin
      Change(FServices.Plan.Shifted(FView.Data, AGroup, ADelta));
    end;
  Result.Word :=
    procedure(AGroup: Integer; AText: string)
    begin
      Word(AGroup, AText);
    end;
  Result.Open :=
    procedure(ABlock: Integer)
    begin
      OpenBlock(ABlock);
    end;
end;

function TAtlasCommitSplitSession.HasUnsaved: Boolean;
var
  mRoot, mFile: string;
begin
  Result := False;
  mRoot := IncludeTrailingPathDelimiter(FView.Data.Root);
  for mFile in FServices.UnsavedFiles() do
  begin
    Result := Result or mFile.StartsWith(mRoot, True);
  end;
end;

function TAtlasCommitSplitSession.NoteNow: TAtlasSplitNote;
begin
  Result := FNote;
  if (FNote.Text <> '') or (FView.Notice <> '') or (FView.Commits <> nil) then
  begin
    Exit;
  end;
  Result := TAtlasCommitSplitCells.DataNote(FView.Data);
  if FUnsaved then
  begin
    Result := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning,
      Trim(Result.Text + ' ' + TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Unsaved)));
  end;
end;

procedure TAtlasCommitSplitSession.Show;
var
  mFrame: TAtlasCommitSplitFrame;
begin
  mFrame := Frame;
  if mFrame <> nil then
  begin
    FView.Name := ChangeFileExt(ExtractFileName(FProject), '');
    FView.Note := NoteNow;
    FView.Waiting := FAsking;
    mFrame.ShowView(FView);
  end;
end;

procedure TAtlasCommitSplitSession.EnsureData;
begin
  if RunCount = 0 then
  begin
    Load;
  end;
end;

procedure TAtlasCommitSplitSession.Load;
begin
  Reload(Default(TAtlasSplitNote));
end;

procedure TAtlasCommitSplitSession.Refresh;
begin
  if FView.Busy then
  begin
    Exit;
  end;
  if (FView.Data.Groups <> nil) and (FView.Commits = nil) and SameText(FProject, FServices.ActiveProject()) then
  begin
    Ask(True);
    Show;
  end
  else
  begin
    Load;
  end;
end;

procedure TAtlasCommitSplitSession.Reload(const ANote: TAtlasSplitNote);
begin
  if FView.Busy then
  begin
    Exit;
  end;
  NextRun;
  FAsking := False;
  FAskAgain := False;
  FChecking := False;
  FCheckAgain := False;
  FEdited := False;
  FUnsaved := False;
  FNote := ANote;
  FView := Default(TAtlasCommitSplitView);
  FProject := FServices.ActiveProject();
  if FProject = '' then
  begin
    FView.Notice := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.NoVcs);
  end
  else
  begin
    FView.Notice := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Loading);
    Ask(False);
    CheckUndo;
  end;
  Show;
end;

procedure TAtlasCommitSplitSession.Ask(ACheck: Boolean);
var
  mKeep: IInterface;
  mRun: Integer;
begin
  if FAsking then
  begin
    FAskAgain := True;
    FCheckAgain := FCheckAgain or ACheck;
    Exit;
  end;
  mKeep := Self;
  mRun := RunCount;
  FAsking := True;
  FChecking := ACheck;
  if FServices.Ask(FServices.Plan.Arguments(TLspUris.FromPath(FProject), FView.Data, ACheck),
    function(AStage: string; ADone, ATotal: Integer): Boolean
    begin
      Result := (mKeep <> nil) and Current(mRun) and Progress(AStage, ADone, ATotal);
    end,
    procedure(AAnswer: string)
    begin
      if (mKeep <> nil) and Current(mRun) then
      begin
        Guarded(
          procedure
          begin
            Answer(AAnswer);
          end);
      end;
    end) then
  begin
    Exit;
  end;
  FAsking := False;
  if FView.Data.Status = TAtlasCommitSplitStatus.Ready then
  begin
    FNote := WarningNote(TAtlasCommitSplitTextId.RecalcFailed);
  end
  else
  begin
    FView.Notice := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.NoServer);
  end;
end;

function TAtlasCommitSplitSession.Progress(const AStage: string; ADone, ATotal: Integer): Boolean;
begin
  Result := not FAskAgain;
  if Result and (FView.Data.Status <> TAtlasCommitSplitStatus.Ready) then
  begin
    FView.Notice := TAtlasCommitSplitCells.LoadingText(AStage, ADone, ATotal);
    Show;
  end;
end;

procedure TAtlasCommitSplitSession.Stop;
begin
  if not FAsking or (FView.Data.Status = TAtlasCommitSplitStatus.Ready) then
  begin
    Exit;
  end;
  // Der Server hört auf, sobald er den nächsten Stand meldet; seine Antwort gehört zum alten Lauf.
  NextRun;
  FAsking := False;
  FView.Notice := TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.Stopped);
  CheckUndo;
  Show;
end;

function TAtlasCommitSplitSession.AskedAgain: Boolean;
var
  mCheck: Boolean;
begin
  Result := FAskAgain;
  if Result then
  begin
    // Die verfallene Antwort zählt nicht, auch ihr Vergleich nicht.
    mCheck := FChecking or FCheckAgain;
    FAskAgain := False;
    FCheckAgain := False;
    Ask(mCheck);
    Show;
  end;
end;

procedure TAtlasCommitSplitSession.KeepEdited;
begin
  FNote := WarningNote(TAtlasCommitSplitTextId.StaleKept);
  // Kam das beim Nachrechnen heraus, käme auf eine weitere Anfrage dieselbe Antwort.
  if FChecking and FView.Data.Dirty then
  begin
    Ask(False);
  end;
  Show;
end;

procedure TAtlasCommitSplitSession.Answer(const AJson: string);
var
  mAnswer: TAtlasCommitSplitData;
  mFresh: Boolean;
begin
  FAsking := False;
  if AskedAgain then
  begin
    Exit;
  end;
  mAnswer := FServices.Plan.Read(AJson);
  if FEdited and mAnswer.Stale then
  begin
    KeepEdited;
    Exit;
  end;
  mFresh := (FView.Data.Status <> TAtlasCommitSplitStatus.Ready) or mAnswer.Stale;
  FEdited := FEdited and not mFresh;
  FView.Notice := '';
  if FView.Data.Status <> TAtlasCommitSplitStatus.Ready then
  begin
    FView.Data := mAnswer;
  end
  else if mAnswer.Status = TAtlasCommitSplitStatus.Ready then
  begin
    FView.Data := FServices.Plan.Merged(FView.Data, mAnswer);
  end
  else
  begin
    FNote := WarningNote(TAtlasCommitSplitTextId.RecalcFailed);
  end;
  if mAnswer.Stale then
  begin
    FNote := Default(TAtlasSplitNote);
  end;
  TAtlasGuard.Log(Format('Commit split: %s, %d blocks, %d groups', [AtlasVcsKindName(FView.Data.Kind),
    Length(FView.Data.Blocks), Length(FView.Data.Groups)]));
  FUnsaved := HasUnsaved;
  // Unter SVN fasst das Lesen Dateien zusammen; Nachrichten und Abhängigkeiten passen dann erst nach dem Nachrechnen.
  if mFresh and FView.Data.Dirty then
  begin
    Ask(False);
  end;
  Show;
end;

procedure TAtlasCommitSplitSession.Change(const AData: TAtlasCommitSplitData);
begin
  FView.Data := AData;
  FNote := Default(TAtlasSplitNote);
  if FView.Data.Dirty then
  begin
    FEdited := True;
    Ask(False);
  end;
  Show;
end;

procedure TAtlasCommitSplitSession.Group(const ABlocks: TArray<Integer>);
var
  mFrame: TAtlasCommitSplitFrame;
begin
  Change(FServices.Plan.Grouped(FView.Data, ABlocks,
    TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.NewGroup)));
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.EditTitle(High(FView.Data.Groups));
  end;
end;

procedure TAtlasCommitSplitSession.Word(AGroup: Integer; const AText: string);
begin
  FView.Data := FServices.Plan.Worded(FView.Data, AGroup, AText);
  FEdited := True;
  // Die laufende Antwort kennt den neuen Titel nicht.
  FAskAgain := FAsking;
  if Frame <> nil then
  begin
    Frame.SetWords(FView.Data, AGroup);
  end;
end;

procedure TAtlasCommitSplitSession.OpenBlock(ABlock: Integer);
var
  mBlock: TAtlasSplitBlock;
begin
  mBlock := FView.Data.Blocks[ABlock];
  FServices.OpenFile(FView.Data.Files[mBlock.FileIndex].Path, mBlock.NewStart);
end;

function TAtlasCommitSplitSession.Work(const AWork, ADone: TProc): Boolean;
var
  mKeep: IInterface;
  mDone: TProc;
  mRun: Integer;
begin
  mKeep := Self;
  mDone := ADone;
  mRun := RunCount;
  Result := FServices.Run(AWork,
    procedure
    begin
      if (mKeep <> nil) and Current(mRun) then
      begin
        Guarded(mDone);
      end;
    end);
end;

procedure TAtlasCommitSplitSession.Lock(AText: TAtlasCommitSplitTextId);
begin
  FView.Busy := True;
  FNote := InfoNote(AText);
  Show;
end;

procedure TAtlasCommitSplitSession.CheckUndo;
var
  mOpen: TFunc<string, IAtlasVcsCommitSplit>;
  mFolder: string;
  mState: TAtlasVcsSplitProblem;
begin
  // Nur eigene Kopien einfangen: Der Hintergrund liest keine Felder.
  mOpen := FServices.Open;
  mFolder := ExtractFileDir(FProject);
  mState := TAtlasVcsSplitProblem.Nothing;
  Work(
    procedure
    var
      mSplit: IAtlasVcsCommitSplit;
      mProblem: TAtlasVcsSplitProblem;
    begin
      mSplit := mOpen(mFolder);
      if (mSplit <> nil) and (mSplit.UndoState(mProblem) = TAtlasVcsOutcome.Ok) then
      begin
        mState := mProblem;
      end;
    end,
    procedure
    begin
      FView.CanUndo := FView.CanUndo or
        (mState in [TAtlasVcsSplitProblem.None, TAtlasVcsSplitProblem.Interrupted]);
      if (mState = TAtlasVcsSplitProblem.Interrupted) and (FNote.Text = '') then
      begin
        FNote := TAtlasSplitNote.Create(TAtlasSplitNoteLevel.Warning,
          TAtlasCommitSplitTexts.Text(TAtlasCommitSplitTextId.ProblemInterrupted));
      end;
      Show;
    end);
end;

procedure TAtlasCommitSplitSession.Apply;
var
  mOpen: TFunc<string, IAtlasVcsCommitSplit>;
  mFolder: string;
  mPlan: TAtlasVcsSplitPlan;
  mOutcome: TAtlasVcsOutcome;
  mResult: TAtlasVcsSplitResult;
begin
  if FView.Busy or FAsking or (FView.Commits <> nil) or (FView.Data.Groups = nil) then
  begin
    Exit;
  end;
  if not FUnsaved and HasUnsaved then
  begin
    FUnsaved := True;
    FNote := Default(TAtlasSplitNote);
    Show;
    Exit;
  end;
  mOpen := FServices.Open;
  mFolder := ExtractFileDir(FProject);
  mPlan := FServices.Plan.ToPlan(FView.Data);
  mOutcome := TAtlasVcsOutcome.Failed;
  mResult := Default(TAtlasVcsSplitResult);
  Lock(TAtlasCommitSplitTextId.Applying);
  if not Work(
    procedure
    var
      mSplit: IAtlasVcsCommitSplit;
    begin
      mSplit := mOpen(mFolder);
      if mSplit <> nil then
      begin
        mOutcome := mSplit.Apply(mPlan, mResult);
      end;
    end,
    procedure
    begin
      Applied(mOutcome, mResult);
    end) then
  begin
    Applied(TAtlasVcsOutcome.Failed, mResult);
  end;
end;

procedure TAtlasCommitSplitSession.Applied(AOutcome: TAtlasVcsOutcome; const AResult: TAtlasVcsSplitResult);
var
  mCreated: Integer;
begin
  mCreated := TAtlasCommitSplitCells.CreatedCount(AResult.Commits);
  TAtlasGuard.Log(Format('Commit split: %d of %d created, %s, problem %d', [mCreated, Length(FView.Data.Groups),
    AtlasVcsOutcomeName(AOutcome), Ord(AResult.Problem)]));
  FView.Busy := False;
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    FNote := TAtlasCommitSplitCells.OutcomeNote(FView.Data.Kind, AOutcome);
  end
  else if AResult.Problem <> TAtlasVcsSplitProblem.None then
  begin
    FNote := TAtlasCommitSplitCells.ApplyNote(FView.Data.Kind, AResult);
    FView.CanUndo := FView.CanUndo or (AResult.Problem in [TAtlasVcsSplitProblem.NotRestored,
      TAtlasVcsSplitProblem.Interrupted]);
  end
  else
  begin
    // Kam unter SVN keine Datei in eine Liste, gibt es nichts zurückzunehmen, und die Aufteilung bleibt.
    if mCreated > 0 then
    begin
      FView.Commits := AResult.Commits;
      FView.CanUndo := True;
    end;
    FNote := TAtlasCommitSplitCells.CreatedNote(FView.Data.Kind, mCreated, AResult);
  end;
  FServices.Changed(FProject);
  Show;
end;

procedure TAtlasCommitSplitSession.Undo;
var
  mOpen: TFunc<string, IAtlasVcsCommitSplit>;
  mFolder: string;
  mOutcome: TAtlasVcsOutcome;
  mResult: TAtlasVcsSplitResult;
begin
  if FView.Busy or not FView.CanUndo then
  begin
    Exit;
  end;
  mOpen := FServices.Open;
  mFolder := ExtractFileDir(FProject);
  mOutcome := TAtlasVcsOutcome.Failed;
  mResult := Default(TAtlasVcsSplitResult);
  Lock(TAtlasCommitSplitTextId.Undoing);
  if not Work(
    procedure
    var
      mSplit: IAtlasVcsCommitSplit;
    begin
      mSplit := mOpen(mFolder);
      if mSplit <> nil then
      begin
        mOutcome := mSplit.Undo(mResult);
      end;
    end,
    procedure
    begin
      Undone(mOutcome, mResult);
    end) then
  begin
    Undone(TAtlasVcsOutcome.Failed, mResult);
  end;
end;

procedure TAtlasCommitSplitSession.Undone(AOutcome: TAtlasVcsOutcome; const AResult: TAtlasVcsSplitResult);
var
  mShown: Boolean;
begin
  TAtlasGuard.Log(Format('Commit split: undone, %s, problem %d', [AtlasVcsOutcomeName(AOutcome),
    Ord(AResult.Problem)]));
  FView.Busy := False;
  if AOutcome <> TAtlasVcsOutcome.Ok then
  begin
    FNote := TAtlasCommitSplitCells.OutcomeNote(FView.Data.Kind, AOutcome);
    Show;
    Exit;
  end;
  FServices.Changed(FProject);
  FNote := TAtlasCommitSplitCells.UndoNote(AResult);
  if AResult.Problem <> TAtlasVcsSplitProblem.None then
  begin
    // Ein neuer oder übertragener Commit verschwindet nicht wieder, Ausgewähltes schon.
    FView.CanUndo := not (AResult.Problem in [TAtlasVcsSplitProblem.NotLatest, TAtlasVcsSplitProblem.Published,
      TAtlasVcsSplitProblem.Nothing]);
    Show;
    Exit;
  end;
  mShown := FView.Commits <> nil;
  FView.Commits := nil;
  FView.CanUndo := False;
  if mShown then
  begin
    Ask(True);
    Show;
  end
  else
  begin
    Reload(FNote);
  end;
end;

end.
