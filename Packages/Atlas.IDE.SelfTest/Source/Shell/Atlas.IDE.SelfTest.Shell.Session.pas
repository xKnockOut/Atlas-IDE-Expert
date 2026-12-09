unit Atlas.IDE.SelfTest.Shell.Session;

// Sitzung des Selbsttests (#3638): hält die Sätze und Ergebnisse, startet und beobachtet den Ablauf
// (TAtlasScenarioRunner), hält das Fenster auf dem Stand, schreibt den Bericht und springt zur Stelle eines Szenarios.
// Das Fenster (IAtlasSelfTestView) kommt und geht mit dem Andockfenster, die Ergebnisse bleiben. Der Zeitgeber gehört
// der Umgebung (IAtlasSelfTestEnvironment.SetTicking) und ruft Tick auf, solange ein Lauf besteht. Ohne VCL.

interface

uses
  System.SysUtils,
  Atlas.Text.SelfTestFile,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Runner,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View;

type
  TAtlasSelfTestSession = class
  private
    FHost: IAtlasScenarioHost;
    FEnv: IAtlasSelfTestEnvironment;
    FView: IAtlasSelfTestView;
    FSets: TArray<TAtlasScenarioSet>;
    FSetIndex: Integer;
    FResults: TArray<TAtlasScenarioResult>;
    FRunner: TAtlasScenarioRunner;
    /// <summary>Index des Szenarios in der Liste des Satzes zu jedem Szenario des Laufs.</summary>
    FRunMap: TArray<Integer>;
    FRunning: Boolean;
    FStopped: Boolean;
    FStartedUtc: TDateTime;
    FStartedLocal: TDateTime;
    FFinishedUtc: TDateTime;
    FOnFinished: TProc;
    function CurrentScenarios: TArray<TAtlasScenario>;
    function SetCaption(const ASet: TAtlasScenarioSet): string;
    procedure ResetResults;
    procedure Show;
    procedure ShowStatus;
    procedure ShowMessage;
    procedure StartRun(const AIndices: TArray<Integer>);
    procedure SyncResults;
    procedure RunnerStarted(AIndex: Integer);
    procedure RunnerScenarioFinished(AIndex: Integer);
    procedure RunnerFinished;
    function Handlers: TAtlasSelfTestHandlers;
    procedure RunAllClick;
    procedure RunFailedClick;
    procedure RunSelectedClick;
    procedure SetClick(AIndex: Integer);
  public
    constructor Create(const AHost: IAtlasScenarioHost; const AEnv: IAtlasSelfTestEnvironment);
    destructor Destroy; override;
    /// <summary>Fenster anschließen und füllen; das Fenster zeigt den Stand der Sitzung.</summary>
    procedure AttachView(const AView: IAtlasSelfTestView);
    /// <summary>Fenster lösen (es wird zerstört); der Lauf geht weiter.</summary>
    procedure DetachView;
    /// <summary>Sätze neu aus dem Ordner lesen; der gewählte Satz bleibt, wenn es ihn noch gibt. Ergebnisse
    /// gehen verloren. Während eines Laufs ohne Wirkung.</summary>
    procedure Reload;
    procedure SelectSet(AIndex: Integer);
    /// <summary>Wählt den Satz mit der Kennung ASetId; False, wenn es ihn nicht gibt oder ein Lauf besteht.</summary>
    function SelectSetById(const ASetId: string): Boolean;
    procedure RunAll;
    procedure RunFailed;
    procedure RunSelected;
    /// <summary>Szenarien AIndices des gewählten Satzes ausführen (Indizes in der Liste des Satzes).</summary>
    procedure RunScenarios(const AIndices: TArray<Integer>);
    procedure Stop;
    /// <summary>Den Lauf ein Stück weiterbringen; vom Zeitgeber der Umgebung gerufen.</summary>
    procedure Tick;
    procedure SaveReport;
    /// <summary>Bericht zum gewählten Satz mit den Ergebnissen bis jetzt.</summary>
    function BuildReport: TSelfTestFile;
    /// <summary>Zur Stelle des Szenarios in seiner Datei (Enter im Fenster).</summary>
    procedure OpenLocation(AIndex: Integer);
    /// <summary>Szenariodatei an der Zeile des Szenarios öffnen (F4).</summary>
    procedure OpenFile(AIndex: Integer);
    property Running: Boolean read FRunning;
    property Results: TArray<TAtlasScenarioResult> read FResults;
    property Sets: TArray<TAtlasScenarioSet> read FSets;
    property SetIndex: Integer read FSetIndex;
    /// <summary>Der Lauf ist zu Ende (auch nach „Anhalten“).</summary>
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Hosting.Details,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.IDE.SelfTest.Scenarios.Reader,
  Atlas.IDE.SelfTest.Shell.Report;

type
  TId = TAtlasSelfTestHostingTextId;

{ TAtlasSelfTestSession }

constructor TAtlasSelfTestSession.Create(const AHost: IAtlasScenarioHost; const AEnv: IAtlasSelfTestEnvironment);
begin
  inherited Create;
  FHost := AHost;
  FEnv := AEnv;
  FSetIndex := -1;
end;

destructor TAtlasSelfTestSession.Destroy;
begin
  FView := nil;
  if FRunning and (FRunner <> nil) then
  begin
    FRunner.OnFinished := nil;
    FRunner.Stop;
    FEnv.SetTicking(False);
  end;
  FreeAndNil(FRunner);
  inherited Destroy;
end;

function TAtlasSelfTestSession.CurrentScenarios: TArray<TAtlasScenario>;
begin
  Result := nil;
  if (FSetIndex >= 0) and (FSetIndex <= High(FSets)) then
  begin
    Result := FSets[FSetIndex].Scenarios;
  end;
end;

function TAtlasSelfTestSession.SetCaption(const ASet: TAtlasScenarioSet): string;
begin
  Result := TAtlasSelfTestHostingTexts.Fmt(TId.SetEntry, [ASet.Title, Length(ASet.Scenarios)]);
end;

procedure TAtlasSelfTestSession.ResetResults;
var
  mIndex: Integer;
begin
  FResults := nil;
  SetLength(FResults, Length(CurrentScenarios));
  for mIndex := 0 to High(FResults) do
  begin
    FResults[mIndex] := Default(TAtlasScenarioResult);
    FResults[mIndex].Id := CurrentScenarios[mIndex].Id;
  end;
  FStopped := False;
  FStartedLocal := 0;
end;

procedure TAtlasSelfTestSession.Show;
var
  mCaptions: TArray<string>;
  mSet: TAtlasScenarioSet;
begin
  if FView = nil then
  begin
    Exit;
  end;
  mCaptions := nil;
  for mSet in FSets do
  begin
    mCaptions := mCaptions + [SetCaption(mSet)];
  end;
  FView.SetSets(mCaptions, FSetIndex);
  FView.SetScenarios(CurrentScenarios, FResults);
  FView.SetRunning(FRunning);
  ShowStatus;
  ShowMessage;
end;

procedure TAtlasSelfTestSession.ShowStatus;
var
  mStatus: string;
  mIndex: Integer;
begin
  if FView = nil then
  begin
    Exit;
  end;
  if FRunning and (FRunner <> nil) then
  begin
    mIndex := FRunner.Index;
    if (mIndex < 0) or (mIndex > High(FRunMap)) then
    begin
      mIndex := 0;
    end;
    if FRunner.Waiting then
    begin
      mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.StatusWaiting, [FRunner.WaitReason]);
    end
    else
    begin
      mStatus := TAtlasSelfTestDetails.RunningStatus(mIndex + 1, Length(FRunMap),
        CurrentScenarios[FRunMap[mIndex]]);
    end;
  end
  else
  begin
    mStatus := TAtlasSelfTestDetails.Status(TAtlasSelfTestTree.Summarize(CurrentScenarios, FResults),
      FStartedLocal, FEnv.Now, FEnv.AtlasVersion);
    if FStopped then
    begin
      mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.StatusStopped, [mStatus]);
    end;
  end;
  FView.SetStatus(mStatus);
end;

procedure TAtlasSelfTestSession.ShowMessage;
begin
  if FView = nil then
  begin
    Exit;
  end;
  if FRunning and (FRunner <> nil) and FRunner.Waiting then
  begin
    FView.SetMessage(TAtlasSelfTestHostingTexts.Fmt(TId.NotReady, [FRunner.WaitReason]));
  end
  else
  begin
    FView.SetMessage('');
  end;
end;

function TAtlasSelfTestSession.Handlers: TAtlasSelfTestHandlers;
begin
  Result := Default(TAtlasSelfTestHandlers);
  Result.OnRunAll := RunAllClick;
  Result.OnRunFailed := RunFailedClick;
  Result.OnRunSelected := RunSelectedClick;
  Result.OnSaveReport := SaveReport;
  Result.OnStop := Stop;
  Result.OnSet := SetClick;
  Result.OnOpenLocation := OpenLocation;
  Result.OnOpenFile := OpenFile;
end;

procedure TAtlasSelfTestSession.RunAllClick;
begin
  RunAll;
end;

procedure TAtlasSelfTestSession.RunFailedClick;
begin
  RunFailed;
end;

procedure TAtlasSelfTestSession.RunSelectedClick;
begin
  RunSelected;
end;

procedure TAtlasSelfTestSession.SetClick(AIndex: Integer);
begin
  SelectSet(AIndex);
end;

procedure TAtlasSelfTestSession.AttachView(const AView: IAtlasSelfTestView);
begin
  FView := AView;
  if FView <> nil then
  begin
    FView.SetHandlers(Handlers);
  end;
  Show;
end;

procedure TAtlasSelfTestSession.DetachView;
begin
  FView := nil;
end;

procedure TAtlasSelfTestSession.Reload;
var
  mOldId: string;
  mIndex: Integer;
begin
  if FRunning then
  begin
    Exit;
  end;
  mOldId := '';
  if (FSetIndex >= 0) and (FSetIndex <= High(FSets)) then
  begin
    mOldId := FSets[FSetIndex].Id;
  end;
  FSets := TAtlasScenarioReader.ReadFolder(FEnv.ScenarioFolder);
  FSetIndex := -1;
  if Length(FSets) > 0 then
  begin
    FSetIndex := 0;
  end;
  for mIndex := 0 to High(FSets) do
  begin
    if (mOldId <> '') and (FSets[mIndex].Id = mOldId) then
    begin
      FSetIndex := mIndex;
    end;
  end;
  ResetResults;
  Show;
end;

procedure TAtlasSelfTestSession.SelectSet(AIndex: Integer);
begin
  if FRunning or (AIndex < 0) or (AIndex > High(FSets)) or (AIndex = FSetIndex) then
  begin
    Exit;
  end;
  FSetIndex := AIndex;
  ResetResults;
  Show;
end;

function TAtlasSelfTestSession.SelectSetById(const ASetId: string): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  if FRunning then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FSets) do
  begin
    if SameText(FSets[mIndex].Id, ASetId) then
    begin
      Result := True;
      SelectSet(mIndex);
      Exit;
    end;
  end;
end;

procedure TAtlasSelfTestSession.RunAll;
var
  mIndices: TArray<Integer>;
  mIndex: Integer;
begin
  mIndices := nil;
  for mIndex := 0 to High(CurrentScenarios) do
  begin
    mIndices := mIndices + [mIndex];
  end;
  StartRun(mIndices);
end;

procedure TAtlasSelfTestSession.RunFailed;
begin
  StartRun(TAtlasSelfTestTree.FailedOf(FResults));
end;

procedure TAtlasSelfTestSession.RunSelected;
begin
  if FView <> nil then
  begin
    StartRun(FView.SelectedScenarios);
  end;
end;

procedure TAtlasSelfTestSession.RunScenarios(const AIndices: TArray<Integer>);
begin
  StartRun(AIndices);
end;

procedure TAtlasSelfTestSession.StartRun(const AIndices: TArray<Integer>);
var
  mList: TArray<TAtlasScenario>;
  mIndex: Integer;
begin
  if FRunning or (Length(AIndices) = 0) then
  begin
    Exit;
  end;
  mList := nil;
  FRunMap := nil;
  for mIndex in AIndices do
  begin
    if (mIndex >= 0) and (mIndex <= High(CurrentScenarios)) then
    begin
      mList := mList + [CurrentScenarios[mIndex]];
      FRunMap := FRunMap + [mIndex];
      FResults[mIndex] := Default(TAtlasScenarioResult);
      FResults[mIndex].Id := CurrentScenarios[mIndex].Id;
    end;
  end;
  if Length(mList) = 0 then
  begin
    Exit;
  end;
  FreeAndNil(FRunner);
  FRunner := TAtlasScenarioRunner.Create(FHost, mList);
  FRunner.OnScenarioStarted := RunnerStarted;
  FRunner.OnScenarioFinished := RunnerScenarioFinished;
  FRunner.OnFinished := RunnerFinished;
  FRunning := True;
  FStopped := False;
  FStartedUtc := FEnv.NowUtc;
  FStartedLocal := FEnv.Now;
  FEnv.SetTicking(True);
  FRunner.Start;
  Show;
  Tick;
end;

procedure TAtlasSelfTestSession.SyncResults;
var
  mIndex: Integer;
begin
  if FRunner = nil then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FRunMap) do
  begin
    if mIndex <= High(FRunner.Results) then
    begin
      FResults[FRunMap[mIndex]] := FRunner.Results[mIndex];
    end;
  end;
end;

procedure TAtlasSelfTestSession.RunnerStarted(AIndex: Integer);
begin
  SyncResults;
  if FView <> nil then
  begin
    FView.SetScenarios(CurrentScenarios, FResults);
  end;
end;

procedure TAtlasSelfTestSession.RunnerScenarioFinished(AIndex: Integer);
begin
  SyncResults;
  if FView <> nil then
  begin
    FView.SetScenarios(CurrentScenarios, FResults);
  end;
end;

procedure TAtlasSelfTestSession.RunnerFinished;
begin
  SyncResults;
  FRunning := False;
  FFinishedUtc := FEnv.NowUtc;
  FEnv.SetTicking(False);
  Show;
  if Assigned(FOnFinished) then
  begin
    FOnFinished();
  end;
end;

procedure TAtlasSelfTestSession.Stop;
begin
  if FRunning and (FRunner <> nil) then
  begin
    FStopped := True;
    FRunner.Stop;
  end;
end;

procedure TAtlasSelfTestSession.Tick;
begin
  if (not FRunning) or (FRunner = nil) then
  begin
    Exit;
  end;
  FRunner.Advance;
  if FRunning then
  begin
    SyncResults;
    ShowStatus;
    ShowMessage;
  end;
end;

function TAtlasSelfTestSession.BuildReport: TSelfTestFile;
var
  mEnd: TDateTime;
begin
  mEnd := FFinishedUtc;
  if FRunning or (mEnd < FStartedUtc) then
  begin
    mEnd := FEnv.NowUtc;
  end;
  Result := Default(TSelfTestFile);
  if (FSetIndex >= 0) and (FSetIndex <= High(FSets)) then
  begin
    Result := TAtlasSelfTestReport.Build(FSets[FSetIndex], FResults, FEnv.AtlasVersion, FStartedUtc, mEnd);
  end;
end;

procedure TAtlasSelfTestSession.SaveReport;
var
  mReport: TSelfTestFile;
  mFile, mError: string;
begin
  mReport := BuildReport;
  if (FView <> nil) and ((mReport.Total = 0) or (mReport.Count(TSelfTestFiles.cOutcomeNotRun) = mReport.Total)) then
  begin
    FView.SetStatus(TAtlasSelfTestHostingTexts.Text(TId.ReportNothing));
    Exit;
  end;
  if not FEnv.ChooseReportFile(TSelfTestFiles.FileName(mReport.FinishedAtUtc), mFile) then
  begin
    Exit;
  end;
  if FEnv.WriteReport(mFile, TSelfTestFiles.ToJson(mReport), mError) then
  begin
    if FView <> nil then
    begin
      FView.SetStatus(TAtlasSelfTestHostingTexts.Fmt(TId.ReportSaved, [mFile]));
    end;
  end
  else if FView <> nil then
  begin
    FView.SetStatus(TAtlasSelfTestHostingTexts.Fmt(TId.ReportFailed, [mError]));
  end;
end;

procedure TAtlasSelfTestSession.OpenLocation(AIndex: Integer);
var
  mScenario: TAtlasScenario;
  mLine: Integer;
begin
  if (AIndex < 0) or (AIndex > High(CurrentScenarios)) then
  begin
    Exit;
  end;
  mScenario := CurrentScenarios[AIndex];
  if mScenario.FileName = '' then
  begin
    OpenFile(AIndex);
    Exit;
  end;
  mLine := 0;
  if mScenario.Place.Kind = TAtlasScenarioPlaceKind.Position then
  begin
    mLine := mScenario.Place.Line;
  end;
  FEnv.OpenAt(TAtlasScenarioRunner.FilePath(mScenario), mLine);
end;

procedure TAtlasSelfTestSession.OpenFile(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(CurrentScenarios)) and (CurrentScenarios[AIndex].SourceFile <> '') then
  begin
    FEnv.OpenAt(CurrentScenarios[AIndex].SourceFile, CurrentScenarios[AIndex].SourceLine);
  end;
end;

end.
