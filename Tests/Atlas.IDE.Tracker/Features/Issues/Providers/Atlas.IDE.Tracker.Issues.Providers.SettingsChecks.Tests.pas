/// <summary>Tests der Prüfungen der Seite Issue-Tracker: Ergebnis merken, liefern und aufräumen, ohne Netz.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsChecks.Tests;

interface

uses
  DUnitX.TestFramework,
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
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Providers.SettingsChecks,
  Atlas.IDE.Tracker.Issues.Providers.SettingsPlan;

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

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerSettingsChecksTests);

end.
