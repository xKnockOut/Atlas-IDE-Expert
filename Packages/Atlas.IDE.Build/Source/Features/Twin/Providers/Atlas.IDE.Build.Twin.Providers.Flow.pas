/// <summary>Ablauf des Bau-Zwillings ohne VCL, Open Tools API und Prozesse.</summary>
/// <remarks>
/// Ablauf des Bau-Zwillings (#2303), ohne VCL, Open Tools API und Prozesse (alles über Atlas.IDE.Build.Twin.Contract):
/// - Start ruft AtlasServer --build je Ziel (build.twin.targets, Plattform/Konfiguration; ohne Eintrag ein Aufruf mit
///   den im Projekt eingestellten Werten) nacheinander; der Server baut die Gruppe Projekt für Projekt mit MSBuild
///   oder in einer zweiten IDE (build.twin.way) und antwortet mit JSON.
/// - Mit Services.Prepare baut er nicht im Arbeitsordner, sondern in einer Kopie des Arbeitsstands: Die Vorbereitung
///   läuft vor dem ersten Ziel, die Meldungen nennen danach wieder die Dateien des Originals.
/// - Nach jedem Ziel laufen die Testprojekte aus build.twin.tests, die es ohne Fehler gebaut hat, nacheinander; jeder
///   Lauf wird eine eigene Zeile. Ein rotes Testprojekt läuft nicht: Sein altes Programm sagt nichts über den Stand.
/// - Läuft in der eigenen IDE ein Build, wartet der Zwilling vor dem nächsten Ziel auf sein Ende (nie zwei Bauten
///   gleichzeitig beginnen); Tick fragt nach. Beginnt der eigene Build erst während eines Ziels, läuft es weiter.
/// - Die Kopie gehört vom Abgleich bis zum Ende des Laufs diesem Lauf (TAtlasTwinPrepared.Lock). Hat ein anderer Lauf
///   sie, endet ein Start von Hand mit dem Grund; ein selbsttätiger wartet und versucht es alle cRetryTicks Takte.
/// - Cancel beendet den Prozess samt allem, was er gestartet hat; fertige Projekte bleiben stehen, die
///   übrigen Ziele fehlen in der Tabelle.
/// - Den Stand für Statusfeld und Fenster führt Atlas.IDE.Build.Twin.Internals.Status; was der Server während eines
///   Ziels meldet, kommt über TakeProgress dazu.
/// - Endet Prepare, Run oder Test aus Services mit einer Ausnahme, endet auch der Lauf mit ihrer Meldung: Das Ende, auf
///   das er wartet, käme nie, und jeder weitere Start hieße „läuft schon“. Die Ausnahme geht danach weiter an den
///   Aufrufer; Protokoll und Sicherung führt TAtlasGuard.
/// - Wird der Dienst freigegeben, während der Prozess läuft, wird dessen spätere Antwort verworfen.
/// - Retrigger (Auslöser commit/idle, Atlas.IDE.Build.Twin.Internals.Auto) startet einen Lauf; läuft schon einer,
///   wird er abgebrochen und danach vom ersten Ziel an neu begonnen.
/// </remarks>
unit Atlas.IDE.Build.Twin.Providers.Flow;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.MatrixRows.Contract,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.IDE.Build.Twin.Internals.ServerRun,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Internals.Status,
  Atlas.IDE.Build.Twin.Internals.Waiting;

type
  /// <summary>Marke: Der Dienst setzt sie beim Freigeben, eine späte Antwort sieht sie.</summary>
  TAtlasTwinAlive = class(TInterfacedObject)
  private
    /// <summary>Siehe Alive.</summary>
    FAlive: Boolean;
  public
    /// <summary>Lebt der Dienst noch?</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  /// <summary>Ablauf der Läufe: Ziele nacheinander, Warten, Tests, Abbruch und Neubeginn.</summary>
  TAtlasTwinFlow = class(TInterfacedObject, IAtlasTwinFlow)
  private
    /// <summary>Was der Ablauf von außen braucht.</summary>
    FServices: TAtlasTwinServices;
    /// <summary>Marke für späte Antworten.</summary>
    FAlive: TAtlasTwinAlive;
    /// <summary>Hält FAlive am Leben.</summary>
    FAliveRef: IInterface;
    /// <summary>Stand des Laufs; er meldet jede Änderung an Changed.</summary>
    FStatus: TAtlasTwinStatus;
    /// <summary>Ziele des Laufs.</summary>
    FTargets: TArray<TAtlasTwinTarget>;
    /// <summary>Gebaute Testprojekte des laufenden Ziels, deren Tests noch warten; Pfade der Kopie.</summary>
    FToTest: TArray<TAtlasMatrixRow>;
    /// <summary>Gruppe oder Projekt des Originals.</summary>
    FProject: string;
    /// <summary>Einstellung build.twin.way zu Beginn des Laufs.</summary>
    FWay: string;
    /// <summary>Tools\Build-Ide.ps1; '' = nicht gefunden.</summary>
    FScript: string;
    /// <summary>Was der Server seit dem Start des Ziels gemeldet hat.</summary>
    FProgress: TAtlasTwinProgress;
    /// <summary>Der Abbruch des Laufs ist verlangt.</summary>
    FCancelled: Boolean;
    /// <summary>Der Lauf endet mit einem schon gemeldeten Grund.</summary>
    FFailed: Boolean;
    /// <summary>Nach dem Ende beginnt ein neuer Lauf.</summary>
    FRestart: Boolean;
    /// <summary>Kopie, aus der der Lauf baut.</summary>
    FCopy: TAtlasTwinCopyUse;
    /// <summary>Lässt das Ziel an der Reihe auf den eigenen Build warten.</summary>
    FOwnBuild: TAtlasTwinOwnBuild;
    /// <summary>Grund, warum der Zwilling nicht starten kann; '' wenn er kann. Merkt Projekt, Weg und
    /// Skript.</summary>
    function Refusal: string;
    /// <summary>Beginnt einen Lauf über alle Ziele; AAutomatic: durch einen Auslöser. False mit einer Meldung, wenn er
    /// nicht starten kann.</summary>
    function Launch(AAutomatic: Boolean): Boolean;
    /// <summary>Bereitet die Kopie vor bzw. startet ohne Vorbereitung das erste Ziel.</summary>
    procedure Prepare;
    /// <summary>Rückruf für das Ende der Vorbereitung; wirkungslos, wenn der Dienst schon frei ist.</summary>
    function PreparedProc: TAtlasTwinPreparedProc;
    /// <summary>Die Vorbereitung ist fertig: das erste Ziel starten oder den Lauf mit dem Grund beenden.</summary>
    procedure PreparationDone(const APrepared: TAtlasTwinPrepared);
    /// <summary>Meldet AText und beendet den Lauf.</summary>
    procedure Fail(const AText: string);
    /// <summary>Ruft mit ACall einen Dienst auf, dessen Ende später gemeldet wird; eine Ausnahme daraus beendet den
    /// Lauf und geht dann weiter.</summary>
    procedure CallService(const ACall: TProc);
    /// <summary>Startet den nächsten wartenden Testlauf des Ziels AIndex; ohne einen geht es mit dem nächsten Ziel
    /// weiter. Ist keins mehr übrig oder abgebrochen, endet der Lauf.</summary>
    procedure NextTest(AIndex: Integer);
    /// <summary>Rückruf für das Ende eines Testlaufs des Ziels AIndex; wirkungslos, wenn der Dienst schon frei
    /// ist.</summary>
    function TestedProc(AIndex: Integer): TAtlasTwinTested;
    /// <summary>Ein Testlauf des Ziels AIndex ist fertig: Zeile ARow übernehmen, dann weiter.</summary>
    procedure TestDone(AIndex: Integer; const ARow: TAtlasMatrixRow);
    /// <summary>Bricht den Lauf ab und beendet den Prozess.</summary>
    procedure RequestStop;
    /// <summary>Rückruf für das Ende des Ziels AIndex; wirkungslos, wenn der Dienst schon frei ist.</summary>
    function DoneProc(AIndex: Integer): TAtlasTwinDone;
    /// <summary>Startet den Bau für das Ziel AIndex; läuft gerade ein eigener Build, wartet das Ziel.</summary>
    procedure RunTarget(AIndex: Integer);
    /// <summary>Das Ziel AIndex ist fertig: Antwort AOutput auswerten (AError: Fehler des Prozesses), dann
    /// weiter.</summary>
    procedure TargetDone(AIndex: Integer; const AOutput: string; AExitCode: Integer; const AError: string);
    /// <summary>Beendet den Lauf; ein vorgemerkter Neustart startet sofort.</summary>
    procedure Finish;
    /// <summary>Gibt AText an die Meldungen weiter.</summary>
    procedure Say(const AText: string);
  public
    /// <summary>Merkt die Dienste AServices.</summary>
    constructor Create(const AServices: TAtlasTwinServices);
    /// <summary>Beendet einen laufenden Lauf (Services.Stop) und gibt seine Kopie frei.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Start: Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    function State: TAtlasTwinRunState;
    /// <inheritdoc/>
    procedure TakeProgress(const AText: string);
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    procedure Retrigger;
  end;

implementation

uses
  Atlas.IDE.Build.Framework.MatrixRows.Matrix,
  Atlas.IDE.Build.Twin.Internals.TestRows,
  Atlas.IDE.Build.Framework.Projects.Names,
  Atlas.Plugin.Settings.Exchange,
  Atlas.IDE.Build.Twin.Internals.Texts;

/// <summary>Meldung zum Ergebnis des Testlaufs ARow.</summary>
function TestedText(const ARow: TAtlasMatrixRow): string;
var
  mName: string;
begin
  mName := TAtlasBuildProjects.Title(ARow.Combo.Project);
  if ARow.State = TAtlasMatrixState.NotBuilt then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgTestsNoResult, [mName, ARow.Reason]);
  end
  else
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgTested, [ARow.TestsPassed, ARow.TestsTotal, mName]);
  end;
end;

/// <summary>Meldung zum Ende eines Laufs über die Gruppe oder das Projekt AProject: wie viele der Projekte AProjects
/// ohne Fehler gebaut sind; ACancelled = abgebrochen.</summary>
function FinishedText(const AProject: string; const AProjects: TArray<TAtlasMatrixRow>; ACancelled: Boolean): string;
var
  mName: string;
  mSucceeded: Integer;
begin
  mName := TAtlasBuildProjects.Title(AProject);
  mSucceeded := TAtlasBuildMatrix.SucceededCount(AProjects);
  if ACancelled then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgDoneCancelled, [TAtlasBuildMatrix.BuiltCount(AProjects),
      Length(AProjects), mSucceeded, mName]);
  end
  else
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgDone, [mSucceeded, Length(AProjects), mName]);
  end;
end;

/// <summary>Warum ein Ziel ohne Ergebnis endete: Grund des Servers, AError, sonst der Exit-Code AExitCode mit seiner
/// letzten Zeile; nie leer, sonst sähe der Lauf erfolgreich aus.</summary>
function ReasonFor(const AProgress: TAtlasTwinProgress; const AError: string; AExitCode: Integer): string;
begin
  Result := AProgress.Error;
  if Result = '' then
  begin
    Result := AError;
  end;
  if Result = '' then
  begin
    // Die letzte Zeile kann auch ein Hinweis zu den Einstellungen sein; der Exit-Code gehört immer dazu.
    Result := Trim(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.NoReason, [AExitCode]) + ' ' + AProgress.Text);
  end;
end;

/// <summary>Erfolgreich gebaute Zeilen aus ARows, deren Tests nach AServices (build.twin.tests) laufen
/// sollen.</summary>
function RowsToTest(const AServices: TAtlasTwinServices; const ARows: TArray<TAtlasMatrixRow>):
  TArray<TAtlasMatrixRow>;
var
  mSetting: string;
  mRow: TAtlasMatrixRow;
begin
  Result := nil;
  if not Assigned(AServices.Tests) or not Assigned(AServices.Test) then
  begin
    Exit;
  end;
  mSetting := AServices.Tests();
  for mRow in ARows do
  begin
    if (mRow.State = TAtlasMatrixState.Succeeded) and TAtlasTwinTestRun.Selected(mSetting, mRow.Combo.Project) then
    begin
      Result := Result + [mRow];
    end;
  end;
end;

{ TAtlasTwinFlow }

constructor TAtlasTwinFlow.Create(const AServices: TAtlasTwinServices);
begin
  inherited Create;
  FServices := AServices;
  FAlive := TAtlasTwinAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
  FStatus := TAtlasTwinStatus.Create(AServices.Clock, AServices.Changed);
  FOwnBuild := TAtlasTwinOwnBuild.Create(AServices.Busy);
  FCopy := TAtlasTwinCopyUse.Create;
end;

destructor TAtlasTwinFlow.Destroy;
begin
  FAlive.Alive := False;
  if Running and Assigned(FServices.Stop) then
  begin
    FServices.Stop();
  end;
  FCopy.Free;
  FOwnBuild.Free;
  FStatus.Free;
  inherited Destroy;
end;

function TAtlasTwinFlow.Running: Boolean;
begin
  Result := FStatus.Running;
end;

function TAtlasTwinFlow.State: TAtlasTwinRunState;
begin
  Result := FStatus.State;
end;

procedure TAtlasTwinFlow.TakeProgress(const AText: string);
var
  mTarget: Integer;
begin
  mTarget := FStatus.State.Target - 1;
  if Running and not FCancelled and (mTarget >= 0) then
  begin
    FProgress := TAtlasBuildTwin.ParseProgress(AText, FTargets[mTarget]);
    FStatus.TakeWay(FProgress.Way);
    FStatus.TakeProgress(FProgress.Rows);
  end;
end;

procedure TAtlasTwinFlow.Tick;
begin
  if FCopy.Due then
  begin
    Prepare;
  end
  else if FOwnBuild.Rested then
  begin
    RunTarget(FStatus.State.Target - 1);
  end;
end;

procedure TAtlasTwinFlow.Say(const AText: string);
var
  mSink: TProc<string>;
begin
  mSink := FServices.Message;
  if (AText = '') or not Assigned(mSink) then
  begin
    Exit;
  end;
  mSink(AText);
end;

/// <summary>Wert von ASetting; '' ohne.</summary>
function ValueOf(const ASetting: TFunc<string>): string;
begin
  Result := '';
  if Assigned(ASetting) then
  begin
    Result := ASetting();
  end;
end;

function TAtlasTwinFlow.Refusal: string;
begin
  Result := '';
  if Running then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgRunning);
    Exit;
  end;
  FProject := ValueOf(FServices.Project);
  FWay := ValueOf(FServices.Way);
  FScript := ValueOf(FServices.Script);
  if FProject = '' then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgNoProject);
  end
  // Sonst entscheidet der Server, ob es ohne Skript geht.
  else if (FScript = '') and SameText(FWay, cBuildTwinWayNames[High(cBuildTwinWayNames)]) then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgNoScript);
  end;
end;

procedure TAtlasTwinFlow.Retrigger;
begin
  if not Running then
  begin
    Launch(True);
    Exit;
  end;
  Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgRestart));
  // Zuerst vormerken: Ein wartender Lauf endet noch in RequestStop.
  FRestart := True;
  RequestStop;
end;

function TAtlasTwinFlow.Start: Boolean;
begin
  Result := Launch(False);
end;

function TAtlasTwinFlow.Launch(AAutomatic: Boolean): Boolean;
var
  mReason: string;
begin
  mReason := Refusal;
  Result := mReason = '';
  if not Result then
  begin
    Say(mReason);
    if not Running then
    begin
      FStatus.Refuse(mReason);
    end;
    Exit;
  end;
  FTargets := TAtlasBuildTwin.ParseTargets(FServices.Targets());
  if Length(FTargets) = 0 then
  begin
    SetLength(FTargets, 1);
    FTargets[0] := Default(TAtlasTwinTarget);
  end;
  FToTest := nil;
  FCancelled := False;
  FFailed := False;
  FCopy.MayWait := AAutomatic;
  Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStarted, [TAtlasBuildProjects.Title(FProject), Length(FTargets)]));
  FStatus.BeginRun(FProject, Length(FTargets));
  Prepare;
end;

procedure TAtlasTwinFlow.Prepare;
var
  mPrepared: TAtlasTwinPrepared;
begin
  if Assigned(FServices.Prepare) then
  begin
    CallService(
      procedure
      begin
        FServices.Prepare(FProject, PreparedProc());
      end);
    Exit;
  end;
  mPrepared := Default(TAtlasTwinPrepared);
  mPrepared.Project := FProject;
  PreparationDone(mPrepared);
end;

function TAtlasTwinFlow.PreparedProc: TAtlasTwinPreparedProc;
var
  mAlive: TAtlasTwinAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result :=
    procedure(const APrepared: TAtlasTwinPrepared)
    begin
      // Wie in DoneProc: Der Dienst kann inzwischen frei sein.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        PreparationDone(APrepared);
      end;
    end;
end;

procedure TAtlasTwinFlow.PreparationDone(const APrepared: TAtlasTwinPrepared);
begin
  if not Running then
  begin
    Exit;
  end;
  FCopy.Take(APrepared.Lock);
  if FCancelled then
  begin
    Finish;
    Exit;
  end;
  if APrepared.Error <> '' then
  begin
    if not APrepared.CopyInUse or not FCopy.MayWait then
    begin
      Fail(APrepared.Error);
      Exit;
    end;
    // Einmal sagen, nicht bei jedem Versuch.
    if FStatus.WaitForCopy then
    begin
      Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgCopyWaits));
    end;
    FCopy.Wait;
    Exit;
  end;
  FStatus.TakePrepared(APrepared);
  Say(APrepared.Note);
  RunTarget(0);
end;

procedure TAtlasTwinFlow.Fail(const AText: string);
begin
  Say(AText);
  FStatus.TakeFailure(AText);
  FFailed := True;
  FCancelled := True;
  Finish;
end;

procedure TAtlasTwinFlow.CallService(const ACall: TProc);
begin
  try
    ACall();
  except
    on E: Exception do
    begin
      // Meldet ein Dienst sein Ende sofort, läuft der nächste innerhalb dieses Aufrufs und hat den Lauf schon beendet.
      if Running then
      begin
        Fail(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgException, [E.Message]));
      end;
      raise;
    end;
  end;
end;

procedure TAtlasTwinFlow.Cancel;
begin
  FRestart := False;
  if Running then
  begin
    Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgCancelRequested));
    // Auch wenn der Abbruch schon verlangt ist: Er kann beim ersten Mal gescheitert sein.
    RequestStop;
  end;
end;

procedure TAtlasTwinFlow.RequestStop;
begin
  FCancelled := True;
  if FOwnBuild.Waiting or FCopy.Waiting then
  begin
    // Es läuft nichts, dessen Ende noch käme.
    Finish;
    Exit;
  end;
  if Assigned(FServices.Stop) then
  begin
    FServices.Stop();
  end;
end;

function TAtlasTwinFlow.DoneProc(AIndex: Integer): TAtlasTwinDone;
var
  mAlive: TAtlasTwinAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result :=
    procedure(const AOutput: string; AExitCode: Integer; const AError: string)
    begin
      // Der Dienst ist weg (Modul entladen): die späte Antwort gilt nichts mehr.
      if (mKeep = nil) or not mAlive.Alive then
      begin
        Exit;
      end;
      TargetDone(AIndex, AOutput, AExitCode, AError);
    end;
end;

procedure TAtlasTwinFlow.RunTarget(AIndex: Integer);
var
  mStarted: Boolean;
  mReason: string;
begin
  if FOwnBuild.Wait then
  begin
    FStatus.WaitForTarget(AIndex, FTargets[AIndex].Name);
    Say(TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgBusy));
    Exit;
  end;
  FProgress := Default(TAtlasTwinProgress);
  FStatus.BeginTarget(AIndex, FTargets[AIndex].Name);
  mStarted := False;
  mReason := '';
  CallService(
    procedure
    begin
      mStarted := FServices.Run(TAtlasBuildTwin.Arguments(FStatus.Prepared.Project, FTargets[AIndex], FWay, FScript),
        DoneProc(AIndex), mReason);
    end);
  if not mStarted then
  begin
    Fail(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgStartFailed, [mReason]));
  end;
end;

procedure TAtlasTwinFlow.TargetDone(AIndex: Integer; const AOutput: string; AExitCode: Integer;
  const AError: string);
var
  mRows: TArray<TAtlasMatrixRow>;
  mError: string;
begin
  if not Running then
  begin
    Exit;
  end;
  if FCancelled then
  begin
    Finish;
    Exit;
  end;
  mError := AError;
  if (mError <> '') or not TAtlasBuildTwin.ParseResult(AOutput, FTargets[AIndex], mRows, mError) then
  begin
    mError := ReasonFor(FProgress, mError, AExitCode);
    Say(TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgBadResult, [mError]));
    FStatus.TakeFailure(mError);
  end
  else
  begin
    FToTest := RowsToTest(FServices, mRows);
    FStatus.TakeTarget(mRows);
  end;
  NextTest(AIndex);
end;

procedure TAtlasTwinFlow.NextTest(AIndex: Integer);
var
  mRow: TAtlasMatrixRow;
begin
  if FCancelled or ((Length(FToTest) = 0) and (AIndex >= High(FTargets))) then
  begin
    Finish;
    Exit;
  end;
  if Length(FToTest) = 0 then
  begin
    RunTarget(AIndex + 1);
    Exit;
  end;
  mRow := FToTest[0];
  FToTest := Copy(FToTest, 1, MaxInt);
  FStatus.BeginTests(mRow);
  CallService(
    procedure
    begin
      FServices.Test(mRow, TestedProc(AIndex));
    end);
end;

function TAtlasTwinFlow.TestedProc(AIndex: Integer): TAtlasTwinTested;
var
  mAlive: TAtlasTwinAlive;
  mKeep: IInterface;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  Result :=
    procedure(const ARow: TAtlasMatrixRow)
    begin
      // Wie in DoneProc: Der Dienst kann inzwischen frei sein.
      if (mKeep <> nil) and mAlive.Alive then
      begin
        TestDone(AIndex, ARow);
      end;
    end;
end;

procedure TAtlasTwinFlow.TestDone(AIndex: Integer; const ARow: TAtlasMatrixRow);
begin
  if not Running then
  begin
    Exit;
  end;
  if not FCancelled then
  begin
    FStatus.TakeTests(ARow);
    Say(TestedText(ARow));
  end;
  NextTest(AIndex);
end;

procedure TAtlasTwinFlow.Finish;
var
  mCancelled: Boolean;
begin
  FToTest := nil;
  FOwnBuild.Stop;
  // Vor einem Neustart: Der nächste Lauf nimmt dieselbe Kopie.
  FCopy.Release;
  mCancelled := FCancelled;
  FCancelled := False;
  FStatus.Finish(mCancelled and not FFailed);
  if FRestart then
  begin
    // Neuer Stand während des Laufs: dessen Teilergebnis gilt nicht, der neue Lauf beginnt vom ersten Ziel an.
    FRestart := False;
    Launch(True);
    Exit;
  end;
  if not FFailed then
  begin
    Say(FinishedText(FProject, FStatus.ProjectRows, mCancelled));
  end;
end;

end.
