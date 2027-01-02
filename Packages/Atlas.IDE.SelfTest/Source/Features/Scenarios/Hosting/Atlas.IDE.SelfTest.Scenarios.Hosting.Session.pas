/// <summary>Sitzung des Selbsttests: Sätze und Ergebnisse, Lauf, Fenster, Bericht und Sprung zur Stelle eines
/// Szenarios.</summary>
/// <remarks>
/// Sitzung des Selbsttests (#3638): hält die Sätze und Ergebnisse, startet und beobachtet den Lauf (TAtlasSelfTestRun),
/// hält das Fenster auf dem Stand, schreibt den Bericht und springt zur Stelle eines Szenarios. Das Fenster
/// (IAtlasSelfTestView) kommt und geht mit dem Andockfenster, die Ergebnisse bleiben. Der Zeitgeber gehört der Umgebung
/// (IAtlasSelfTestEnvironment.SetTicking) und ruft Tick auf, solange ein Lauf besteht. Ohne VCL.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Session;

interface

uses
  System.SysUtils,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Run,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Sets;

type
  TAtlasSelfTestSession = class
  private type
    /// <summary>Zeiten des letzten Laufs: Beginn in UTC und Ortszeit, Ende in UTC.</summary>
    TTimes = record
      StartedUtc: TDateTime;
      StartedLocal: TDateTime;
      FinishedUtc: TDateTime;
    end;
  private
    FService: IAtlasScenarioService;
    FHost: IAtlasScenarioHost;
    FEnv: IAtlasSelfTestEnvironment;
    FView: IAtlasSelfTestView;
    FSets: TAtlasSelfTestSets;
    FResults: TArray<TAtlasScenarioResult>;
    FRun: TAtlasSelfTestRun;
    FRunning: Boolean;
    FStopped: Boolean;
    /// <summary>Sätze schon gelesen (Reload).</summary>
    FLoaded: Boolean;
    FTimes: TTimes;
    FOnFinished: TProc;
    /// <summary>Ein leeres Ergebnis je Szenario des gewählten Satzes; Zeiten und „angehalten“ zurücksetzen.</summary>
    procedure ResetResults;
    /// <summary>Ergebnis zur Kennung des Szenarios AIndex aus AResults übernehmen; False ohne.</summary>
    function TakeResult(const AResults: TArray<TAtlasScenarioResult>; AIndex: Integer): Boolean;
    /// <summary>Fenster auf den Stand bringen (Sätze, Szenarien, Lauf, Status); ohne Fenster nichts.</summary>
    procedure Show;
    procedure ShowState;
    /// <summary>Ein Szenario hat sich geändert: Ergebnisse übernehmen und im Fenster zeigen.</summary>
    procedure ScenarioChanged;
    /// <summary>Der Lauf ist zu Ende: Ergebnisse übernehmen, Zeitgeber anhalten, Fenster zeigen und OnFinished
    /// melden.</summary>
    procedure RunFinished;
    /// <summary>Methodenreferenzen der Sitzung für das Fenster (Knöpfe, Satzwahl, Sprünge).</summary>
    function Handlers: TAtlasSelfTestHandlers;
  public
    /// <summary>Sitzung über den Szenarien AService mit dem Zugang AHost zur IDE und der Umgebung AEnv; noch ohne
    /// Sätze.</summary>
    constructor Create(const AService: IAtlasScenarioService; const AHost: IAtlasScenarioHost;
      const AEnv: IAtlasSelfTestEnvironment);
    destructor Destroy; override;
    /// <summary>Fenster anschließen und füllen; das Fenster zeigt den Stand der Sitzung. Das erste liest die Sätze,
    /// wenn es noch niemand getan hat (die IDE stellt es mit dem Desktop wieder her).</summary>
    procedure AttachView(const AView: IAtlasSelfTestView);
    /// <summary>Fenster AView lösen (es wird zerstört); der Lauf geht weiter. Ist ein anderes Fenster angeschlossen,
    /// bleibt es.</summary>
    procedure DetachView(const AView: IAtlasSelfTestView);
    /// <summary>Sätze neu aus dem Ordner lesen; der gewählte Satz bleibt, wenn es ihn noch gibt, ebenso
    /// die Ergebnisse seiner Szenarien (nach Kennung). Während eines Laufs ohne Wirkung.</summary>
    procedure Reload;
    /// <summary>Satz AIndex wählen; die Ergebnisse beginnen neu. Während eines Laufs ohne Wirkung.</summary>
    procedure SelectSet(AIndex: Integer);
    /// <summary>Wählt den Satz mit der Kennung ASetId; False, wenn es ihn nicht gibt oder ein Lauf besteht.</summary>
    function SelectSetById(const ASetId: string): Boolean;
    /// <summary>Alle Szenarien des gewählten Satzes ausführen.</summary>
    procedure RunAll;
    /// <summary>Die fehlgeschlagenen Szenarien des gewählten Satzes noch einmal ausführen.</summary>
    procedure RunFailed;
    /// <summary>Die im Fenster ausgewählten Szenarien ausführen; ohne Fenster nichts.</summary>
    procedure RunSelected;
    /// <summary>Szenarien AIndices des gewählten Satzes ausführen (Indizes in der Liste des Satzes).</summary>
    procedure RunScenarios(const AIndices: TArray<Integer>);
    /// <summary>Den laufenden Lauf anhalten; das laufende Szenario scheitert, die übrigen bleiben ohne Lauf.</summary>
    procedure Stop;
    /// <summary>Den Lauf ein Stück weiterbringen; vom Zeitgeber der Umgebung gerufen.</summary>
    procedure Tick;
    /// <summary>Bericht speichern: nach der Datei fragen und schreiben; ohne gelaufenes Szenario nur ein Hinweis in der
    /// Statuszeile.</summary>
    procedure SaveReport;
    /// <summary>Bericht zum gewählten Satz mit den Ergebnissen bis jetzt.</summary>
    function BuildReport: TSelfTestFile;
    /// <summary>Zur Stelle des Szenarios in seiner Datei (Enter im Fenster).</summary>
    procedure OpenLocation(AIndex: Integer);
    /// <summary>Szenariodatei an der Zeile des Szenarios öffnen (F4).</summary>
    procedure OpenFile(AIndex: Integer);
    /// <summary>Läuft gerade ein Lauf?</summary>
    property Running: Boolean read FRunning;
    /// <summary>Ergebnisse je Szenario des gewählten Satzes (gleicher Index).</summary>
    property Results: TArray<TAtlasScenarioResult> read FResults;
    /// <summary>Die gelesenen Szenariensätze und der gewählte.</summary>
    property Sets: TAtlasSelfTestSets read FSets;
    /// <summary>Der Lauf ist zu Ende (auch nach „Anhalten“).</summary>
    property OnFinished: TProc read FOnFinished write FOnFinished;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Hosting.Details,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Report;

type
  TId = TAtlasSelfTestHostingTextId;

{ TAtlasSelfTestSession }

constructor TAtlasSelfTestSession.Create(const AService: IAtlasScenarioService; const AHost: IAtlasScenarioHost;
  const AEnv: IAtlasSelfTestEnvironment);
begin
  inherited Create;
  FService := AService;
  FHost := AHost;
  FEnv := AEnv;
  FSets := TAtlasSelfTestSets.Create(FService);
end;

destructor TAtlasSelfTestSession.Destroy;
begin
  FView := nil;
  if FRunning and (FRun <> nil) then
  begin
    FRun.OnFinished := nil;
    FRun.Stop;
    FEnv.SetTicking(False);
  end;
  FreeAndNil(FRun);
  FreeAndNil(FSets);
  inherited Destroy;
end;

procedure TAtlasSelfTestSession.ResetResults;
var
  mIndex: Integer;
begin
  FResults := nil;
  SetLength(FResults, Length(FSets.Scenarios));
  for mIndex := 0 to High(FResults) do
  begin
    FResults[mIndex] := Default(TAtlasScenarioResult);
    FResults[mIndex].Id := FSets.Scenarios[mIndex].Id;
  end;
  FStopped := False;
  FTimes.StartedLocal := 0;
end;

procedure TAtlasSelfTestSession.Show;
begin
  if FView = nil then
  begin
    Exit;
  end;
  FView.SetSets(FSets.Captions, FSets.Index);
  FView.SetScenarios(FSets.Scenarios, FResults);
  FView.SetRunning(FRunning);
  ShowState;
end;

/// <summary>Statuszeile und Meldungszeile: während des Laufs der Stand des Szenarios (oder das Warten auf Atlas),
/// sonst die Zusammenfassung.</summary>
procedure TAtlasSelfTestSession.ShowState;
var
  mStatus: string;
  mMessage: string;
begin
  if FView = nil then
  begin
    Exit;
  end;
  mMessage := '';
  if FRunning and (FRun <> nil) and FRun.Waiting then
  begin
    mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.StatusWaiting, [FRun.WaitReason]);
    mMessage := TAtlasSelfTestHostingTexts.Fmt(TId.NotReady, [FRun.WaitReason]);
  end
  else if FRunning and (FRun <> nil) then
  begin
    mStatus := TAtlasSelfTestDetails.RunningStatus(FRun.Position + 1, FRun.Count, FRun.Current);
  end
  else
  begin
    mStatus := TAtlasSelfTestDetails.Status(TAtlasSelfTestTree.Summarize(FSets.Scenarios, FResults),
      FTimes.StartedLocal, FEnv.Now, FEnv.AtlasVersion);
    if FStopped then
    begin
      mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.StatusStopped, [mStatus]);
    end;
  end;
  FView.SetStatus(mStatus);
  FView.SetMessage(mMessage);
end;

function TAtlasSelfTestSession.Handlers: TAtlasSelfTestHandlers;
begin
  Result := Default(TAtlasSelfTestHandlers);
  Result.OnRunAll := RunAll;
  Result.OnRunFailed := RunFailed;
  Result.OnRunSelected := RunSelected;
  Result.OnSaveReport := SaveReport;
  Result.OnStop := Stop;
  Result.OnSet := SelectSet;
  Result.OnOpenLocation := OpenLocation;
  Result.OnOpenFile := OpenFile;
end;

procedure TAtlasSelfTestSession.AttachView(const AView: IAtlasSelfTestView);
begin
  FView := AView;
  if FView <> nil then
  begin
    FView.SetHandlers(Handlers);
  end;
  if FLoaded then
  begin
    Show;
  end
  else
  begin
    Reload;
  end;
end;

procedure TAtlasSelfTestSession.DetachView(const AView: IAtlasSelfTestView);
begin
  if FView = AView then
  begin
    FView := nil;
  end;
end;

function TAtlasSelfTestSession.TakeResult(const AResults: TArray<TAtlasScenarioResult>; AIndex: Integer): Boolean;
var
  mResult: TAtlasScenarioResult;
begin
  for mResult in AResults do
  begin
    if mResult.Id = FResults[AIndex].Id then
    begin
      FResults[AIndex] := mResult;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasSelfTestSession.Reload;
var
  mSet: string;
  mResults: TArray<TAtlasScenarioResult>;
  mTimes: TTimes;
  mStopped, mKept: Boolean;
  mIndex: Integer;
begin
  if FRunning then
  begin
    Exit;
  end;
  mSet := FSets.Current.Id;
  mResults := FResults;
  mTimes := FTimes;
  mStopped := FStopped;
  FLoaded := True;
  FSets.Load(FEnv.ScenarioFolder, FHost.Disruption.Modules);
  ResetResults;
  // Anderer Satz (der gewählte ist weg): Gleiche Kennungen gehören dort zu anderen Szenarien.
  mKept := False;
  if FSets.Current.Id = mSet then
  begin
    for mIndex := 0 to High(FResults) do
    begin
      mKept := TakeResult(mResults, mIndex) or mKept;
    end;
  end;
  if mKept then
  begin
    FTimes := mTimes;
    FStopped := mStopped;
  end;
  Show;
end;

procedure TAtlasSelfTestSession.SelectSet(AIndex: Integer);
begin
  if not FRunning and FSets.Select(AIndex) then
  begin
    ResetResults;
    Show;
  end;
end;

function TAtlasSelfTestSession.SelectSetById(const ASetId: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := FSets.IndexOf(ASetId);
  Result := not FRunning and (mIndex >= 0);
  if Result then
  begin
    SelectSet(mIndex);
  end;
end;

procedure TAtlasSelfTestSession.RunAll;
var
  mIndices: TArray<Integer>;
  mIndex: Integer;
begin
  mIndices := nil;
  SetLength(mIndices, Length(FSets.Scenarios));
  for mIndex := 0 to High(mIndices) do
  begin
    mIndices[mIndex] := mIndex;
  end;
  RunScenarios(mIndices);
end;

procedure TAtlasSelfTestSession.RunFailed;
begin
  RunScenarios(TAtlasSelfTestTree.FailedOf(FResults));
end;

procedure TAtlasSelfTestSession.RunSelected;
begin
  if FView <> nil then
  begin
    RunScenarios(FView.SelectedScenarios);
  end;
end;

procedure TAtlasSelfTestSession.RunScenarios(const AIndices: TArray<Integer>);
begin
  if FRunning or (Length(AIndices) = 0) then
  begin
    Exit;
  end;
  FreeAndNil(FRun);
  FRun := TAtlasSelfTestRun.Create(FService, FHost, FSets.Scenarios, AIndices);
  if FRun.Count = 0 then
  begin
    FreeAndNil(FRun);
    Exit;
  end;
  FRun.Reset(FResults);
  FRun.OnChanged := ScenarioChanged;
  FRun.OnFinished := RunFinished;
  FRunning := True;
  FStopped := False;
  FTimes.StartedUtc := FEnv.NowUtc;
  FTimes.StartedLocal := FEnv.Now;
  FEnv.SetTicking(True);
  FRun.Start;
  Show;
  Tick;
end;

procedure TAtlasSelfTestSession.ScenarioChanged;
begin
  FRun.CopyResults(FResults);
  if FView <> nil then
  begin
    FView.SetScenarios(FSets.Scenarios, FResults);
  end;
end;

procedure TAtlasSelfTestSession.RunFinished;
begin
  FRun.CopyResults(FResults);
  FRunning := False;
  FTimes.FinishedUtc := FEnv.NowUtc;
  FEnv.SetTicking(False);
  Show;
  if Assigned(FOnFinished) then
  begin
    FOnFinished();
  end;
end;

procedure TAtlasSelfTestSession.Stop;
begin
  if FRunning and (FRun <> nil) then
  begin
    FStopped := True;
    FRun.Stop;
  end;
end;

procedure TAtlasSelfTestSession.Tick;
begin
  if FRunning and (FRun <> nil) then
  begin
    FRun.Advance;
    if FRunning then
    begin
      FRun.CopyResults(FResults);
      ShowState;
    end;
  end;
end;

function TAtlasSelfTestSession.BuildReport: TSelfTestFile;
var
  mEnd: TDateTime;
begin
  mEnd := FTimes.FinishedUtc;
  if FRunning or (mEnd < FTimes.StartedUtc) then
  begin
    mEnd := FEnv.NowUtc;
  end;
  Result := Default(TSelfTestFile);
  if FSets.HasCurrent then
  begin
    Result := TAtlasSelfTestReport.Build(FSets.Current, FResults, FEnv.AtlasVersion, FTimes.StartedUtc, mEnd);
  end;
end;

procedure TAtlasSelfTestSession.SaveReport;
var
  mReport: TSelfTestFile;
  mFile, mError, mStatus: string;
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
    mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.ReportSaved, [mFile]);
  end
  else
  begin
    mStatus := TAtlasSelfTestHostingTexts.Fmt(TId.ReportFailed, [mError]);
  end;
  if FView <> nil then
  begin
    FView.SetStatus(mStatus);
  end;
end;

procedure TAtlasSelfTestSession.OpenLocation(AIndex: Integer);
var
  mScenario: TAtlasScenario;
  mLine: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FSets.Scenarios)) then
  begin
    Exit;
  end;
  mScenario := FSets.Scenarios[AIndex];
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
  FEnv.OpenAt(FService.FilePath(mScenario), mLine);
end;

procedure TAtlasSelfTestSession.OpenFile(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex <= High(FSets.Scenarios)) and (FSets.Scenarios[AIndex].SourceFile <> '') then
  begin
    FEnv.OpenAt(FSets.Scenarios[AIndex].SourceFile, FSets.Scenarios[AIndex].SourceLine);
  end;
end;

end.
