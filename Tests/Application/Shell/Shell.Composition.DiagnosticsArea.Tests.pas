unit Shell.Composition.DiagnosticsArea.Tests;

// Teilwurzel Diagnosen ohne Kern und Index: Die Teile bestehen ab dem Anlegen, die Pull-Diagnosen sind am
// Verteiler, und diagnosticProvider kommt nur für Clients, die Pull-Diagnosen können.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.JsonRpc.Dispatcher,
  Adapters.Checks.ProjectFindings,
  Shell.Composition.DiagnosticsArea,
  Shell.Composition.TestSupport;

type
  [TestFixture]
  TShellDiagnosticsAreaTests = class
  private
    FDispatcher: TJsonRpcDispatcher;
    FArea: TShellDiagnosticsArea;
    /// <summary>Befund-Cache der Projektprüfung; nil = ohne.</summary>
    FFindings: IProjectFindingsCache;
    /// <summary>Kurztext der Einstellungen; '' = unbekannt.</summary>
    FSettingsKey: string;
    /// <summary>Neuprüfungen von FArea; nil, bis ein Test sie zählt.</summary>
    FRefreshes: TRefreshCounter;
    function CapabilitiesFor(const AInitializeParams: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Syntaxprüfung und Pull-Diagnosen bestehen ab dem Anlegen.</summary>
    [Test]
    procedure PartsExist;
    /// <summary>textDocument/diagnostic ist am Verteiler angemeldet.</summary>
    [Test]
    procedure PullAttached;
    /// <summary>diagnosticProvider nur mit capabilities.textDocument.diagnostic.</summary>
    [Test]
    procedure ProviderOnlyForPullClients;
    /// <summary>#2952: Die Einstellung checkThreads gilt für die Projektprüfung.</summary>
    [Test]
    procedure SettingsSetTheCheckThreads;
    /// <summary>Neue Einstellungen prüfen geöffnete Dateien und Projekt neu, auch wenn kein Text sich ändert.</summary>
    [Test]
    procedure SettingsRefreshTheChecks;
    /// <summary>Dieselben Einstellungen noch einmal, etwa nach dem Schließen von atlas.json, prüfen nichts neu.
    /// </summary>
    [Test]
    procedure SameSettingsCheckNothing;
    /// <summary>„Neu prüfen“, geänderte Dateien und ein Lauf gehen auch ohne Kern, also ohne Befund-Cache.</summary>
    [Test]
    procedure ChecksWorkWithoutCore;
    /// <summary>Lauf, „Neu prüfen“, geänderte Dateien und Beenden erreichen den Befund-Cache.</summary>
    [Test]
    procedure ChecksReachTheFindingsCache;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Checks.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.Providers.DocumentStore,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Logging.Providers.Logger,
  Lsp.Adapters.PullDiagnostics,
  Lsp.Providers.SyntaxDiagnostics;

type
  /// <summary>Schreibt mit, was der Befund-Cache gemeldet bekommt.</summary>
  TRecordedFindings = class(TInterfacedObject, IProjectFindingsCache)
  public
    class var
      /// <summary>Aufrufe mit Leerzeichen getrennt.</summary>
      Calls: string;
    function Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
    procedure BeginRun(ARun: Integer);
    procedure Invalidate;
    procedure Prepare;
    procedure EndRun(ARun: Integer);
    procedure Forget;
    procedure Cancel;
    procedure Close;
  end;

function TRecordedFindings.Obtain(const AFileName, AText: string; const ARun: TFindingsRun): TArray<TRuleFinding>;
begin
  Result := ARun(TFindingsCacheHit.None);
end;

procedure TRecordedFindings.BeginRun(ARun: Integer);
begin
  Calls := Calls + ' Begin' + IntToStr(ARun);
end;

procedure TRecordedFindings.Invalidate;
begin
  Calls := Calls + ' Invalidate';
end;

procedure TRecordedFindings.Prepare;
begin
  Calls := Calls + ' Prepare';
end;

procedure TRecordedFindings.EndRun(ARun: Integer);
begin
  Calls := Calls + ' End' + IntToStr(ARun);
end;

procedure TRecordedFindings.Forget;
begin
  Calls := Calls + ' Forget';
end;

procedure TRecordedFindings.Cancel;
begin
  Calls := Calls + ' Cancel';
end;

procedure TRecordedFindings.Close;
begin
  Calls := Calls + ' Close';
end;

function NoTimeout: Cardinal;
begin
  Result := 0;
end;

function PlainLabel(const AFileName: string): string;
begin
  Result := 'unit';
end;

{ TShellDiagnosticsAreaTests }

function TShellDiagnosticsAreaTests.CapabilitiesFor(const AInitializeParams: string): string;
var
  mParams: TJSONObject;
  mCapabilities: TJSONObject;
begin
  mParams := TJSONObject.ParseJSONValue(AInitializeParams) as TJSONObject;
  mCapabilities := TJSONObject.Create;
  try
    FArea.ApplyClientCapabilities(mParams, mCapabilities);
    Result := mCapabilities.ToJSON;
  finally
    mCapabilities.Free;
    mParams.Free;
  end;
end;

procedure TShellDiagnosticsAreaTests.Setup;
var
  mServices: TShellDiagnosticsAreaServices;
begin
  FDispatcher := TJsonRpcDispatcher.Create;
  mServices := Default(TShellDiagnosticsAreaServices);
  mServices.Logger := TLogger.Create;
  mServices.Dispatcher := FDispatcher;
  mServices.Documents := TDocumentStore.Create;
  mServices.FileLabel := PlainLabel;
  mServices.RequestTimeout := NoTimeout;
  mServices.Findings :=
    function: IProjectFindingsCache
    begin
      Result := FFindings;
    end;
  mServices.SettingsKey :=
    function: string
    begin
      Result := FSettingsKey;
    end;
  FArea := TShellDiagnosticsArea.Create(mServices);
end;

procedure TShellDiagnosticsAreaTests.TearDown;
begin
  FArea.FreeChecks;
  FreeAndNil(FArea);
  FreeAndNil(FRefreshes);
  FreeAndNil(FDispatcher);
  FFindings := nil;
  FSettingsKey := '';
  TRecordedFindings.Calls := '';
end;

procedure TShellDiagnosticsAreaTests.PartsExist;
begin
  Assert.IsNotNull(FArea.Syntax);
  Assert.IsNotNull(FArea.Pull);
end;

procedure TShellDiagnosticsAreaTests.PullAttached;
var
  mMethod: string;
  mFound: Boolean;
begin
  mFound := False;
  for mMethod in FDispatcher.Methods do
  begin
    if mMethod = TLspPullDiagnostics.cDocumentMethod then
    begin
      mFound := True;
    end;
  end;
  Assert.IsTrue(mFound, TLspPullDiagnostics.cDocumentMethod);
end;

procedure TShellDiagnosticsAreaTests.ProviderOnlyForPullClients;
begin
  Assert.IsTrue(Pos('diagnosticProvider', CapabilitiesFor('{"capabilities":{"textDocument":{"diagnostic":{}}}}')) > 0);
  Assert.IsTrue(FArea.Syntax.PullMode);
  Assert.AreEqual('{}', CapabilitiesFor('{"capabilities":{}}'));
end;

procedure TShellDiagnosticsAreaTests.SettingsSetTheCheckThreads;
var
  mSettings: TServerSettings;
begin
  mSettings := TServerSettings.Default;
  Assert.AreEqual(1, FArea.Pull.Check.Threads, 'ein Thread ohne Einstellung');
  mSettings.CheckThreads := 3;
  FArea.ApplySettings(mSettings);
  Assert.AreEqual(3, FArea.Pull.Check.Threads);
  mSettings.CheckThreads := 500;
  FArea.ApplySettings(mSettings);
  Assert.AreEqual(Integer(cMaxCheckThreads), FArea.Pull.Check.Threads, 'gekappt');
  // Nach dem Beenden der Prüfungen gibt es nichts mehr zu setzen.
  FArea.FreeChecks;
  FArea.ApplySettings(mSettings);
  Assert.IsNull(FArea.Pull);
end;

procedure TShellDiagnosticsAreaTests.SettingsRefreshTheChecks;
begin
  FRefreshes := TRefreshCounter.Create(FArea.Syntax);
  FArea.ApplySettings(TServerSettings.Default);
  Assert.IsTrue(FRefreshes.Reached(1), 'gebündelt neu geprüft');
  FArea.ApplySettings(TServerSettings.Default);
  Assert.IsTrue(FRefreshes.Reached(2), 'ohne Kern weiß niemand, ob sie gleich sind');
end;

procedure TShellDiagnosticsAreaTests.SameSettingsCheckNothing;
begin
  FRefreshes := TRefreshCounter.Create(FArea.Syntax);
  FSettingsKey := 'a';
  FArea.ApplySettings(TServerSettings.Default);
  Assert.IsTrue(FRefreshes.Reached(1));
  FArea.ApplySettings(TServerSettings.Default);
  // lsp-ignore: dunitx-fixed-sleep -- prüft, dass keine zweite Neuprüfung folgt
  Sleep(TLspSyntaxDiagnostics.cRefreshDelayMs + 300);
  Assert.AreEqual(1, FRefreshes.Count, 'gleich');
  FSettingsKey := 'b';
  FArea.ApplySettings(TServerSettings.Default);
  Assert.IsTrue(FRefreshes.Reached(2), 'geändert');
end;

procedure TShellDiagnosticsAreaTests.ChecksWorkWithoutCore;
var
  mGeneration: Integer;
begin
  FArea.Syntax.PullMode := True;
  mGeneration := FArea.Pull.Generation;
  FArea.Recheck;
  Assert.AreEqual(mGeneration + 1, FArea.Pull.Generation, 'Neu prüfen');
  FArea.Affected(TArray<string>.Create('A.pas'));
  FArea.Syntax.OnRefresh();
  FArea.Pull.Check.RunStarted(1);
  FArea.Pull.Check.BeforeFile();
  FArea.Pull.Check.RunFinished(1);
  FArea.FreeChecks;
  FArea.Recheck;
  FArea.Affected(TArray<string>.Create('A.pas'));
  Assert.IsNull(FArea.Pull, 'nach dem Beenden ohne Wirkung');
end;

procedure TShellDiagnosticsAreaTests.ChecksReachTheFindingsCache;
begin
  FFindings := TRecordedFindings.Create;
  FArea.Pull.Check.RunStarted(3);
  FArea.Pull.Check.BeforeFile();
  FArea.Pull.Check.RunFinished(3);
  FArea.Recheck;
  FArea.Affected(TArray<string>.Create('A.pas'));
  FArea.FreeChecks;
  Assert.AreEqual(' Begin3 Prepare End3 Forget Invalidate Cancel Close', TRecordedFindings.Calls);
end;

initialization
  TDUnitX.RegisterTestFixture(TShellDiagnosticsAreaTests);

end.
