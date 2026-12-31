/// <summary>Prüfungen der Seite Issue-Tracker im Hintergrund, mit dem Ergebnis je Server.</summary>
/// <remarks>
/// Setzt IAtlasTrackerSettingsChecks um (#1260, #1263, #1266). Je Klick ein Thread; er liest Token und Transport über
/// IAtlasTrackerAccess ohne Dialog und fragt über IAtlasTrackerSettingsPlan. Das Ergebnis kommt über TAtlasMainThread
/// zurück, solange der Thread noch zu den laufenden gehört. Das Protokoll nennt nur Anbieter, Zustand und Anzahl, nie
/// Adresse, Abfrage oder Token.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsChecks;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.SettingsChecks,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet;

type
  /// <summary>Arbeit eines Hintergrundthreads; AThread ist der Thread selbst.</summary>
  TAtlasTrackerWork = reference to procedure(AThread: TThread);

  /// <summary>Setzt IAtlasTrackerSettingsChecks um.</summary>
  TAtlasTrackerSettingsChecks = class(TInterfacedObject, IAtlasTrackerSettingsChecks)
  private
    FPlan: IAtlasTrackerSettingsPlan;
    FStates: TDictionary<string, TAtlasTrackerTokenStatus>;
    FThreads: TList<TThread>;
    /// <summary>AWork in einem eigenen Thread starten und ihn zu den laufenden nehmen.</summary>
    procedure Launch(const AWork: TAtlasTrackerWork);
    /// <summary>Im Hauptthread: AThread aufräumen und ADone rufen, wenn er noch zu den laufenden gehört.</summary>
    procedure Deliver(AThread: TThread; const ADone: TProc);
    /// <summary>Verbindung prüfen (im Hintergrund); eine Ausnahme gilt als nicht erreichbar.</summary>
    function CheckStatus(const AAccess: IAtlasTrackerAccess; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): TAtlasTrackerTokenStatus;
    /// <summary>Werte laden (im Hintergrund); eine Ausnahme gilt als Netzfehler.</summary>
    function ValuesOf(const AAccess: IAtlasTrackerAccess; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget; const AStateField, AProject: string): TAtlasTrackerValueSet;
    /// <summary>Abfrage testen (im Hintergrund); eine Ausnahme gilt als nicht erreichbar.</summary>
    function QueryResult(const AAccess: IAtlasTrackerAccess; const AProvider: IAtlasTrackerProvider;
      const ATarget: TAtlasTrackerTarget): TAtlasTrackerQueryTestResult;
    /// <summary>Ergebnis für den Server AKey merken und anonym protokollieren.</summary>
    procedure Checked(const AKey: string; const AStatus: TAtlasTrackerTokenStatus);
    /// <summary>Checked und danach ADone.</summary>
    function CheckedDone(const AKey: string; const AStatus: TAtlasTrackerTokenStatus; const ADone: TProc): TProc;
    /// <summary>Protokollzeile und danach ADone mit Werten und Fehlertext.</summary>
    function ValuesDelivered(const AValues: TAtlasTrackerValueSet;
      const ADone: TProc<TAtlasTrackerValueSet, string>): TProc;
    /// <summary>Protokollzeile und danach ADone mit dem Ergebnis des Tests.</summary>
    function QueryDelivered(const AProviderName: string; const AResult: TAtlasTrackerQueryTestResult;
      const ADone: TAtlasQueryTestDone): TProc;
  public
    /// <summary>Prüfungen nach den Regeln APlan.</summary>
    constructor Create(const APlan: IAtlasTrackerSettingsPlan);
    /// <summary>Wie Release.</summary>
    destructor Destroy; override;
    { IAtlasTrackerSettingsChecks }
    /// <inheritdoc/>
    function State(const AAccess: IAtlasTrackerAccess;
      const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus;
    /// <inheritdoc/>
    procedure Forget(const AConnection: TAtlasTrackerConnection);
    /// <inheritdoc/>
    procedure Check(const AAccess: IAtlasTrackerAccess; const AConnection: TAtlasTrackerConnection;
      const ADone: TProc);
    /// <inheritdoc/>
    procedure TestQuery(const AAccess: IAtlasTrackerAccess; const AConnection: TAtlasTrackerConnection;
      const ATarget: TAtlasTrackerTarget; const ADone: TAtlasQueryTestDone);
    /// <inheritdoc/>
    procedure LoadValues(const AAccess: IAtlasTrackerAccess; const AProviderName: string;
      const ATarget: TAtlasTrackerTarget; const AStateField, AProject: string;
      const ADone: TProc<TAtlasTrackerValueSet, string>);
    /// <inheritdoc/>
    procedure Release;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Shutdown,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

const
  // Protokoll: anonym, nur Anbieter, Zustand und Anzahl.
  cLogCheckAborted = 'Issue-Tracker: Prüfung mit %s abgebrochen';
  cLogValuesAborted = 'Issue-Tracker: Werte mit %s abgebrochen';
  cLogQueryAborted = 'Issue-Tracker: Test der Abfrage mit %s abgebrochen';

{ TAtlasTrackerSettingsChecks }

constructor TAtlasTrackerSettingsChecks.Create(const APlan: IAtlasTrackerSettingsPlan);
begin
  inherited Create;
  FPlan := APlan;
end;

destructor TAtlasTrackerSettingsChecks.Destroy;
begin
  Release;
  inherited;
end;

procedure TAtlasTrackerSettingsChecks.Launch(const AWork: TAtlasTrackerWork);
var
  mKeep: IInterface;
  mWork: TAtlasTrackerWork;
  mThread: TThread;
begin
  mKeep := Self;
  mWork := AWork;
  if FThreads = nil then
  begin
    FThreads := TList<TThread>.Create;
  end;
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      // Der Thread hält die Prüfungen, bis Deliver oder Release ihn freigibt.
      if mKeep <> nil then
      begin
        mWork(mThread);
      end;
    end);
  mThread.FreeOnTerminate := False;
  FThreads.Add(mThread);
  mThread.Start;
end;

procedure TAtlasTrackerSettingsChecks.Deliver(AThread: TThread; const ADone: TProc);
var
  mKeep: IInterface;
  mDone: TProc;
begin
  // Beim Beenden der IDE kommt nichts mehr an (Release wartet auf den Thread).
  if TAtlasShutdown.Signalled then
  begin
    Exit;
  end;
  mKeep := Self;
  mDone := ADone;
  TAtlasMainThread.Queue(TAtlasFeature.Settings,
    procedure
    begin
      if (mKeep = nil) or (FThreads = nil) or not FThreads.Contains(AThread) then
      begin
        Exit;
      end;
      FThreads.Remove(AThread);
      AThread.WaitFor;
      AThread.Free;
      mDone();
    end);
end;

function TAtlasTrackerSettingsChecks.CheckStatus(const AAccess: IAtlasTrackerAccess;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): TAtlasTrackerTokenStatus;
begin
  try
    // Token aus dem Anmeldespeicher ohne Dialog; ohne Token kein Netz („fehlt“).
    Result := FPlan.CheckConnection(AProvider, ATarget, AAccess.Transport(AProvider, ATarget), Now);
  except
    on E: Exception do
    begin
      Result := TAtlasTrackerTokenStatus.Create(TAtlasTrackerTokenState.Unreachable, Now, 0);
      TAtlasGuard.Log(Format(cLogCheckAborted, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
end;

function TAtlasTrackerSettingsChecks.ValuesOf(const AAccess: IAtlasTrackerAccess;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
  const AStateField, AProject: string): TAtlasTrackerValueSet;
var
  mWriter: IAtlasTrackerWriter;
  mTransport: IAtlasCiTransport;
begin
  Result := Default(TAtlasTrackerValueSet);
  if (AProvider = nil) or not Supports(AProvider, IAtlasTrackerWriter, mWriter) then
  begin
    Result.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.UnknownProvider, 0, '');
    Exit;
  end;
  // Token aus dem Anmeldespeicher ohne Dialog; ohne Token kein Netz.
  mTransport := AAccess.Transport(AProvider, ATarget);
  if mTransport = nil then
  begin
    Result.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, '');
    Exit;
  end;
  try
    Result := FPlan.LoadValues(mWriter, ATarget, mTransport, AStateField, AProject);
  except
    on E: Exception do
    begin
      Result := Default(TAtlasTrackerValueSet);
      Result.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
      TAtlasGuard.Log(Format(cLogValuesAborted, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
end;

function TAtlasTrackerSettingsChecks.QueryResult(const AAccess: IAtlasTrackerAccess;
  const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): TAtlasTrackerQueryTestResult;
begin
  try
    // Token aus dem Anmeldespeicher ohne Dialog; ohne Token „kein Token“ und kein Netz.
    Result := FPlan.TestQuery(AProvider, ATarget, AAccess.Transport(AProvider, ATarget));
  except
    on E: Exception do
    begin
      Result := TAtlasTrackerQueryTestResult.Create(TAtlasTrackerQueryOutcome.Unreachable, '');
      TAtlasGuard.Log(Format(cLogQueryAborted, [E.ClassName], TFormatSettings.Invariant));
    end;
  end;
end;

procedure TAtlasTrackerSettingsChecks.Checked(const AKey: string; const AStatus: TAtlasTrackerTokenStatus);
begin
  if FStates = nil then
  begin
    FStates := TDictionary<string, TAtlasTrackerTokenStatus>.Create;
  end;
  FStates.AddOrSetValue(AKey, AStatus);
  TAtlasGuard.Log(FPlan.CheckedLog(AStatus.State));
end;

function TAtlasTrackerSettingsChecks.CheckedDone(const AKey: string; const AStatus: TAtlasTrackerTokenStatus;
  const ADone: TProc): TProc;
var
  mKey: string;
  mStatus: TAtlasTrackerTokenStatus;
  mDone: TProc;
begin
  mKey := AKey;
  mStatus := AStatus;
  mDone := ADone;
  Result :=
    procedure
    begin
      Checked(mKey, mStatus);
      mDone();
    end;
end;

function TAtlasTrackerSettingsChecks.ValuesDelivered(const AValues: TAtlasTrackerValueSet;
  const ADone: TProc<TAtlasTrackerValueSet, string>): TProc;
var
  mValues: TAtlasTrackerValueSet;
  mDone: TProc<TAtlasTrackerValueSet, string>;
begin
  mValues := AValues;
  mDone := ADone;
  Result :=
    procedure
    begin
      TAtlasGuard.Log(FPlan.ValuesLog(mValues.Outcome.Error, Length(mValues.States)));
      mDone(mValues, FPlan.ErrorText(mValues.Outcome));
    end;
end;

function TAtlasTrackerSettingsChecks.QueryDelivered(const AProviderName: string;
  const AResult: TAtlasTrackerQueryTestResult; const ADone: TAtlasQueryTestDone): TProc;
var
  mProviderName: string;
  mResult: TAtlasTrackerQueryTestResult;
  mDone: TAtlasQueryTestDone;
begin
  mProviderName := AProviderName;
  mResult := AResult;
  mDone := ADone;
  Result :=
    procedure
    begin
      TAtlasGuard.Log(FPlan.QueryLog(mProviderName, mResult.Outcome));
      mDone(mResult);
    end;
end;

function TAtlasTrackerSettingsChecks.State(const AAccess: IAtlasTrackerAccess;
  const AConnection: TAtlasTrackerConnection): TAtlasTrackerTokenStatus;
var
  mTarget: TAtlasTrackerTarget;
  mHasToken, mKnown: Boolean;
  mKnownStatus: TAtlasTrackerTokenStatus;
begin
  mTarget := AConnection.Target;
  mHasToken := (AAccess <> nil) and AAccess.HasToken(mTarget);
  mKnownStatus := Default(TAtlasTrackerTokenStatus);
  mKnown := mHasToken and (FStates <> nil) and FStates.TryGetValue(FPlan.StateKey(mTarget),
    mKnownStatus);
  Result := FPlan.StateOf(mHasToken, mKnown, mKnownStatus);
end;

procedure TAtlasTrackerSettingsChecks.Forget(const AConnection: TAtlasTrackerConnection);
begin
  if FStates <> nil then
  begin
    FStates.Remove(FPlan.StateKey(AConnection.Target));
  end;
end;

procedure TAtlasTrackerSettingsChecks.Check(const AAccess: IAtlasTrackerAccess;
  const AConnection: TAtlasTrackerConnection; const ADone: TProc);
var
  mAccess: IAtlasTrackerAccess;
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
  mKey: string;
  mDone: TProc;
begin
  mAccess := AAccess;
  mTarget := AConnection.Target;
  mProvider := AAccess.Provider(AConnection.Provider);
  mKey := FPlan.StateKey(mTarget);
  mDone := ADone;
  Launch(
    procedure(AThread: TThread)
    begin
      Deliver(AThread, CheckedDone(mKey, CheckStatus(mAccess, mProvider, mTarget), mDone));
    end);
end;

procedure TAtlasTrackerSettingsChecks.TestQuery(const AAccess: IAtlasTrackerAccess;
  const AConnection: TAtlasTrackerConnection; const ATarget: TAtlasTrackerTarget; const ADone: TAtlasQueryTestDone);
var
  mAccess: IAtlasTrackerAccess;
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
  mDone: TAtlasQueryTestDone;
begin
  mAccess := AAccess;
  mTarget := ATarget;
  mProvider := AAccess.Provider(AConnection.Provider);
  mDone := ADone;
  Launch(
    procedure(AThread: TThread)
    begin
      Deliver(AThread, QueryDelivered(mTarget.Provider, QueryResult(mAccess, mProvider, mTarget), mDone));
    end);
end;

procedure TAtlasTrackerSettingsChecks.LoadValues(const AAccess: IAtlasTrackerAccess; const AProviderName: string;
  const ATarget: TAtlasTrackerTarget; const AStateField, AProject: string;
  const ADone: TProc<TAtlasTrackerValueSet, string>);
var
  mAccess: IAtlasTrackerAccess;
  mTarget: TAtlasTrackerTarget;
  mProvider: IAtlasTrackerProvider;
  mField, mProject: string;
  mDone: TProc<TAtlasTrackerValueSet, string>;
begin
  mAccess := AAccess;
  mTarget := ATarget;
  mProvider := AAccess.Provider(AProviderName);
  mField := AStateField;
  mProject := AProject;
  mDone := ADone;
  Launch(
    procedure(AThread: TThread)
    begin
      Deliver(AThread, ValuesDelivered(ValuesOf(mAccess, mProvider, mTarget, mField, mProject), mDone));
    end);
end;

procedure TAtlasTrackerSettingsChecks.Release;
var
  mThread: TThread;
begin
  if FThreads <> nil then
  begin
    // Höchstens die Zeitgrenzen einer Prüfung (5 s) bzw. der Werte (sechsmal 10 s); danach kommt kein Ergebnis mehr an.
    for mThread in FThreads do
    begin
      mThread.WaitFor;
      mThread.Free;
    end;
    FreeAndNil(FThreads);
  end;
  FreeAndNil(FStates);
end;

end.
