/// <summary>Tests der Prüfungen der Seite Issue-Tracker: Ergebnis merken, liefern und aufräumen, ohne Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsChecks.Tests;

interface

uses
  System.SyncObjs,
  DUnitX.TestFramework,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.SettingsChecks;

type
  /// <summary>Zugang mit Token, aber ohne Anbieter: Jede Abfrage scheitert ohne Netz.</summary>
  TNoProviderAccess = class(TInterfacedObject, IAtlasTrackerAccess)
  public
    { IAtlasTrackerAccess }
    /// <inheritdoc/>
    function Providers: TArray<IAtlasTrackerProvider>;
    /// <inheritdoc/>
    function Provider(const AName: string): IAtlasTrackerProvider;
    /// <inheritdoc/>
    function HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function EnterToken(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  end;

  /// <summary>Transport, dessen Anfrage erst mit Cancel endet, spätestens nach cMaxWaitMs.</summary>
  TStuckTransport = class(TInterfacedObject, IAtlasCiTransport, IAtlasCiCancel)
  public const
    /// <summary>So lange hängt eine Anfrage, die niemand abbricht.</summary>
    cMaxWaitMs = 4000;
  private
    /// <summary>Gesetzt, sobald abgebrochen ist.</summary>
    FCancelled: TEvent;
  public
    /// <summary>Transport ohne Abbruch.</summary>
    constructor Create;
    /// <summary>Gibt das Ereignis frei.</summary>
    destructor Destroy; override;
    { IAtlasCiTransport }
    /// <inheritdoc/>
    function Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
      out AError: TAtlasCiFetchError): Boolean;
    { IAtlasCiCancel }
    /// <inheritdoc/>
    procedure Cancel;
  end;

  /// <summary>Zugang zu YouTrack, dessen Anfragen hängen.</summary>
  TStuckAccess = class(TNoProviderAccess, IAtlasTrackerAccess)
  public
    /// <summary>Der Hintergrund hat nach dem Transport gefragt.</summary>
    Asked: Boolean;
    /// <summary>So lange braucht der Anmeldespeicher.</summary>
    DelayMs: Cardinal;
    { IAtlasTrackerAccess }
    /// <inheritdoc/>
    function Provider(const AName: string): IAtlasTrackerProvider;
    /// <inheritdoc/>
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
  end;

  /// <summary>Prüfungen über den Vertrag, wie die Seite sie nutzt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerSettingsChecksTests = class
  private
    /// <summary>Geprüfte Umsetzung.</summary>
    FChecks: IAtlasTrackerSettingsChecks;
    /// <summary>Zugang des Tests.</summary>
    FAccess: IAtlasTrackerAccess;
    /// <summary>Zahl der gelieferten Ergebnisse.</summary>
    FDone: Integer;
    /// <summary>Warten, bis ein Ergebnis da ist (höchstens zehn Sekunden).</summary>
    procedure WaitForDone;
    /// <summary>Zustand der geprüften Verbindung.</summary>
    function StateNow: TAtlasTrackerTokenState;
    /// <summary>„Verbindung prüfen“ starten.</summary>
    procedure StartCheck;
    /// <summary>Prüfung mit hängender Anfrage starten, der Anmeldespeicher braucht ADelayMs; Release muss sie abbrechen,
    /// statt auf die Zeitgrenze zu warten.</summary>
    procedure ReleaseStuckCheck(ADelayMs: Cardinal);
  public
    /// <summary>Neue Prüfungen mit Zugang.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfungen und Zugang freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Vor der Prüfung „gespeichert“, danach das Ergebnis, nach Forget wieder „gespeichert“.</summary>
    [Test]
    procedure CheckIsRememberedUntilForget;
    /// <summary>Werte ohne Anbieter: eine Antwort mit dem Grund.</summary>
    [Test]
    procedure ValuesWithoutProviderFail;
    /// <summary>Test einer Abfrage ohne Anbieter: eine Antwort.</summary>
    [Test]
    procedure QueryTestAnswers;
    /// <summary>Release verwirft die gemerkten Ergebnisse; danach geht eine neue Prüfung.</summary>
    [Test]
    procedure ReleaseForgetsResults;
    /// <summary>Fertige, noch nicht gelieferte Prüfung: Release räumt sie einmal auf, das Ergebnis kommt nicht mehr
    /// (#4518).</summary>
    [Test]
    procedure ReleaseDropsUndeliveredResult;
    /// <summary>Laufende Anfrage: Release bricht sie ab (#4518).</summary>
    [Test]
    procedure ReleaseCancelsRunningRequest;
    /// <summary>Der Transport entsteht erst nach Release: Er wird gleich abgebrochen (#4518).</summary>
    [Test]
    procedure ReleaseCancelsLateTransport;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Providers.SettingsChecks,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack;

/// <summary>Verbindung „Firma“ (YouTrack).</summary>
function Connection: TAtlasTrackerConnection;
begin
  Result := Default(TAtlasTrackerConnection);
  Result.Name := 'Firma';
  Result.Provider := TAtlasTrackerTarget.cYouTrack;
  Result.Url := 'https://firma.youtrack.cloud';
end;

{ TNoProviderAccess }

function TNoProviderAccess.Providers: TArray<IAtlasTrackerProvider>;
begin
  Result := nil;
end;

function TNoProviderAccess.Provider(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
end;

function TNoProviderAccess.HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := True;
end;

function TNoProviderAccess.EnterToken(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := False;
end;

function TNoProviderAccess.RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := False;
end;

function TNoProviderAccess.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
end;

{ TStuckTransport }

constructor TStuckTransport.Create;
begin
  inherited Create;
  FCancelled := TEvent.Create(nil, True, False, '');
end;

destructor TStuckTransport.Destroy;
begin
  FCancelled.Free;
  inherited;
end;

function TStuckTransport.Get(const AUrl: string; ATimeoutMs: Integer; out AStatus: Integer; out AText: string;
  out AError: TAtlasCiFetchError): Boolean;
begin
  Result := False;
  AStatus := 0;
  AText := '';
  AError := TAtlasCiFetchError.Timeout;
  if FCancelled.WaitFor(cMaxWaitMs) = wrSignaled then
  begin
    AError := TAtlasCiFetchError.Cancelled;
  end;
end;

procedure TStuckTransport.Cancel;
begin
  FCancelled.SetEvent;
end;

{ TStuckAccess }

function TStuckAccess.Provider(const AName: string): IAtlasTrackerProvider;
begin
  Result := TAtlasYouTrackTracker.Create;
end;

function TStuckAccess.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Asked := True;
  TThread.Sleep(DelayMs);
  Result := TStuckTransport.Create;
end;

{ TAtlasTrackerSettingsChecksTests }

procedure TAtlasTrackerSettingsChecksTests.Setup;
begin
  FDone := 0;
  FAccess := TNoProviderAccess.Create;
  FChecks := TAtlasTrackerSettingsChecks.Create(TAtlasTrackerSettingsPlan.Create);
end;

procedure TAtlasTrackerSettingsChecksTests.TearDown;
begin
  FChecks.Release;
  FChecks := nil;
  FAccess := nil;
  CheckSynchronize(0);
end;

procedure TAtlasTrackerSettingsChecksTests.WaitForDone;
var
  mWatch: TStopwatch;
begin
  mWatch := TStopwatch.StartNew;
  while (FDone = 0) and (mWatch.ElapsedMilliseconds < 10000) do
  begin
    CheckSynchronize(10);
  end;
  Assert.AreEqual(1, FDone, 'Ergebnis geliefert');
end;

function TAtlasTrackerSettingsChecksTests.StateNow: TAtlasTrackerTokenState;
begin
  Result := FChecks.State(FAccess, Connection).State;
end;

procedure TAtlasTrackerSettingsChecksTests.StartCheck;
begin
  FChecks.Check(FAccess, Connection,
    procedure
    begin
      Inc(FDone);
    end);
end;

procedure TAtlasTrackerSettingsChecksTests.CheckIsRememberedUntilForget;
begin
  Assert.IsTrue(StateNow = TAtlasTrackerTokenState.Saved, 'vor der Prüfung');
  StartCheck;
  WaitForDone;
  Assert.IsFalse(StateNow = TAtlasTrackerTokenState.Saved, 'nach der Prüfung');
  FChecks.Forget(Connection);
  Assert.IsTrue(StateNow = TAtlasTrackerTokenState.Saved, 'nach Forget');
end;

procedure TAtlasTrackerSettingsChecksTests.ValuesWithoutProviderFail;
var
  mError: string;
begin
  mError := '';
  FChecks.LoadValues(FAccess, 'unbekannt', Connection.Target, '', '',
    procedure(AValues: TAtlasTrackerValueSet; AError: string)
    begin
      mError := AError;
      Inc(FDone);
    end);
  WaitForDone;
  Assert.AreNotEqual('', mError);
end;

procedure TAtlasTrackerSettingsChecksTests.QueryTestAnswers;
var
  mFound: Boolean;
begin
  mFound := True;
  FChecks.TestQuery(FAccess, Connection, Connection.Target,
    procedure(const AResult: TAtlasTrackerQueryTestResult)
    begin
      mFound := AResult.Outcome = TAtlasTrackerQueryOutcome.Found;
      Inc(FDone);
    end);
  WaitForDone;
  Assert.IsFalse(mFound);
end;

procedure TAtlasTrackerSettingsChecksTests.ReleaseForgetsResults;
begin
  StartCheck;
  WaitForDone;
  FChecks.Release;
  Assert.IsTrue(StateNow = TAtlasTrackerTokenState.Saved);
  FDone := 0;
  StartCheck;
  WaitForDone;
end;

procedure TAtlasTrackerSettingsChecksTests.ReleaseDropsUndeliveredResult;
const
  // Reicht dem Hintergrund, die Prüfung ohne Netz zu beenden und das Ergebnis einzureihen.
  cFinishMs = 200;
begin
  StartCheck;
  StartCheck;
  TThread.Sleep(cFinishMs);
  FChecks.Release;
  CheckSynchronize(0);
  Assert.AreEqual(0, FDone, 'nach Release kommt nichts mehr an');
  StartCheck;
  WaitForDone;
end;

procedure TAtlasTrackerSettingsChecksTests.ReleaseStuckCheck(ADelayMs: Cardinal);
const
  // Zeit, bis die Anfrage nach dem Transport sicher läuft.
  cRequestMs = 100;
var
  mAccess: TStuckAccess;
  mWatch: TStopwatch;
begin
  mAccess := TStuckAccess.Create;
  FAccess := mAccess;
  mAccess.DelayMs := ADelayMs;
  StartCheck;
  Assert.IsTrue(TTestWait.Reached(
    function: Boolean
    begin
      Result := mAccess.Asked;
    end, 3000), 'Hintergrund läuft');
  if ADelayMs = 0 then
  begin
    TThread.Sleep(cRequestMs);
  end;
  mWatch := TStopwatch.StartNew;
  FChecks.Release;
  Assert.IsTrue(mWatch.ElapsedMilliseconds < TStuckTransport.cMaxWaitMs div 2, 'abgebrochen statt abgewartet');
  Assert.AreEqual(0, FDone);
end;

procedure TAtlasTrackerSettingsChecksTests.ReleaseCancelsRunningRequest;
begin
  ReleaseStuckCheck(0);
end;

procedure TAtlasTrackerSettingsChecksTests.ReleaseCancelsLateTransport;
begin
  ReleaseStuckCheck(300);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsChecksTests);

end.
