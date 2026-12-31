unit Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun.Tests;

// Tests für den Lauf ohne Bedienung des Selbsttests (#3638): Einstellungen aus der Umgebung der IDE, Warten auf IDE und
// Wartezeit, ganzer Lauf mit Bericht und Beenden der IDE, fehlender Satz, Zeitgrenze (im Lauf und vor dem Start),
// Fehler beim Schreiben, nichts mehr nach dem Ende.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestAutoRunTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne ATLAS_SELFTEST ist der Lauf aus; mit Satz gelten die Vorgaben 10 s und 30 min.</summary>
    [Test]
    procedure OptionsDefaults;
    /// <summary>Wartezeit und Zeitgrenze kommen aus der Umgebung; Unsinn und Negatives gelten als nicht angegeben,
    /// eine Zeitgrenze von 0 wird eine Minute.</summary>
    [Test]
    procedure OptionsFromVariables;
    /// <summary>Vor der IDE und der Wartezeit beginnt nichts; danach läuft der Satz.</summary>
    [Test]
    procedure WaitsForIdeAndDelay;
    /// <summary>Ganzer Lauf: Bericht im Berichtsordner, Zählung, IDE beenden, Ereignis genau einmal.</summary>
    [Test]
    procedure FullRunWritesReportAndClosesIde;
    /// <summary>Ein Satz, den es nicht gibt, ergibt einen Bericht mit ungültigem Szenario und beendet die IDE.</summary>
    [Test]
    procedure MissingSetGivesReport;
    /// <summary>Hängt der Lauf, hält die Zeitgrenze ihn an: Der Bericht nennt sie beim abgebrochenen Szenario.
    /// </summary>
    [Test]
    procedure LimitStopsAHangingRun;
    /// <summary>Wird die IDE nicht bereit, schreibt die Zeitgrenze einen Bericht „nicht bereit“ und beendet sie.
    /// </summary>
    [Test]
    procedure LimitWhenIdeNeverReady;
    /// <summary>Scheitert das Schreiben, steht der Grund in Error, die IDE wird trotzdem beendet.</summary>
    [Test]
    procedure WriteFailureIsReported;
    /// <summary>Nach dem Ende tut Tick nichts mehr: kein zweiter Bericht, kein zweites Beenden.</summary>
    [Test]
    procedure NothingAfterDone;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.Tests.TempFolder,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.TestHost,
  Atlas.IDE.SelfTest.Shell.TestEnvironment,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Session,
  Atlas.IDE.SelfTest.Scenarios.Hosting.AutoRun;

const
  cPass = '{"id":"a.one","title":"One","area":"Hover","file":"Main.pas",' +
    '"expect":[{"probe":"hover.text","contains":"TWarenkorb"}]}';
  cFail = '{"id":"a.two","title":"Two","area":"Hover","file":"Main.pas",' +
    '"expect":[{"probe":"hover.text","contains":"missing"}]}';
  cStepMs = 100;
  cMaxTicks = 400;
  cMinuteMs = 60000;

var
  GSavedLanguage: TAtlasLanguage;

type
  /// <summary>Alles, was ein Test des Laufs braucht, an einem Ort.</summary>
  TRig = class
  public
    Host: TAtlasScenarioTestHost;
    Env: TFakeEnvironment;
    Session: TAtlasSelfTestSession;
    Auto: TAtlasSelfTestAutoRun;
    Done: Integer;
    HostRef: IAtlasScenarioHost;
    EnvRef: IAtlasSelfTestEnvironment;
    constructor Create(const AFolder, AScenarios, ASetId: string; ADelayMs, ALimitMs: Int64);
    destructor Destroy; override;
    /// <summary>Beide Uhren um AMs weiterstellen und Tick aufrufen.</summary>
    procedure Step(AMs: Integer);
    /// <summary>Steps, bis der Lauf fertig ist (oder cMaxTicks).</summary>
    procedure RunToEnd;
    /// <summary>Der geschriebene Bericht (der erste und einzige).</summary>
    function Report: TSelfTestFile;
  end;

function Options(const ASetId: string; ADelayMs, ALimitMs: Int64): TAtlasSelfTestAutoRunOptions;
begin
  Result := Default(TAtlasSelfTestAutoRunOptions);
  Result.SetId := ASetId;
  Result.DelayMs := ADelayMs;
  Result.LimitMs := ALimitMs;
end;

{ TRig }

constructor TRig.Create(const AFolder, AScenarios, ASetId: string; ADelayMs, ALimitMs: Int64);
begin
  inherited Create;
  TDirectory.CreateDirectory(AFolder);
  TFile.WriteAllText(TPath.Combine(AFolder, 'smoke.json'),
    '{"set":"smoke","title":"Smoke tests","timeoutMs":1000,"scenarios":[' + AScenarios + ']}', TEncoding.UTF8);
  Host := TAtlasScenarioTestHost.Create;
  Host.SetProbe('hover.text', TestText('TWarenkorb'));
  Env := TFakeEnvironment.Create(AFolder);
  HostRef := Host;
  EnvRef := Env;
  Session := TAtlasSelfTestSession.Create(TestScenarioService, HostRef, EnvRef);
  Auto := TAtlasSelfTestAutoRun.Create(Session, EnvRef, Options(ASetId, ADelayMs, ALimitMs));
  Auto.OnDone :=
    procedure
    begin
      Inc(Done);
    end;
end;

destructor TRig.Destroy;
begin
  Auto.OnDone := nil;
  Auto.Free;
  Session.Free;
  EnvRef := nil;
  HostRef := nil;
  inherited Destroy;
end;

procedure TRig.Step(AMs: Integer);
begin
  Inc(Host.Clock, AMs);
  Env.UtcNow := IncMilliSecond(Env.UtcNow, AMs);
  Auto.Tick;
end;

procedure TRig.RunToEnd;
var
  mTick: Integer;
begin
  mTick := 0;
  while not Auto.Done and (mTick < cMaxTicks) do
  begin
    Step(cStepMs);
    Inc(mTick);
  end;
end;

function TRig.Report: TSelfTestFile;
var
  mPair: TPair<string, string>;
begin
  Result := Default(TSelfTestFile);
  for mPair in Env.Written do
  begin
    Assert.IsTrue(TSelfTestFiles.Parse(mPair.Value, Result), 'Bericht lesbar');
  end;
end;

{ TAtlasSelfTestAutoRunTests }

procedure TAtlasSelfTestAutoRunTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-AutoRun-' + IntToStr(Random(MaxInt)));
  GSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasSelfTestAutoRunTests.TearDown;
begin
  TAtlasStrings.Language := GSavedLanguage;
  TTestTempFolder.Remove(FFolder);
end;

procedure TAtlasSelfTestAutoRunTests.OptionsDefaults;
var
  mOptions: TAtlasSelfTestAutoRunOptions;
begin
  mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(
    function(AName: string): string
    begin
      Result := '';
    end);
  Assert.IsFalse(mOptions.Enabled, 'ohne Satz aus');
  mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(
    function(AName: string): string
    begin
      Result := '';
      if AName = TAtlasSelfTestAutoRunOptions.cSetVariable then
      begin
        Result := ' smoke ';
      end;
    end);
  Assert.IsTrue(mOptions.Enabled);
  Assert.AreEqual('smoke', mOptions.SetId, 'Leerraum fällt weg');
  Assert.AreEqual(Int64(10000), mOptions.DelayMs);
  Assert.AreEqual(Int64(30 * cMinuteMs), mOptions.LimitMs);
end;

procedure TAtlasSelfTestAutoRunTests.OptionsFromVariables;
var
  mValues: TDictionary<string, string>;
  mGet: TFunc<string, string>;
  mOptions: TAtlasSelfTestAutoRunOptions;
begin
  mValues := TDictionary<string, string>.Create;
  try
    mGet :=
      function(AName: string): string
      begin
        if not mValues.TryGetValue(AName, Result) then
        begin
          Result := '';
        end;
      end;
    mValues.Add(TAtlasSelfTestAutoRunOptions.cSetVariable, 'smoke');
    mValues.Add(TAtlasSelfTestAutoRunOptions.cDelayVariable, '3');
    mValues.Add(TAtlasSelfTestAutoRunOptions.cLimitVariable, '5');
    mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(mGet);
    Assert.AreEqual(Int64(3000), mOptions.DelayMs);
    Assert.AreEqual(Int64(5 * cMinuteMs), mOptions.LimitMs);
    mValues.AddOrSetValue(TAtlasSelfTestAutoRunOptions.cDelayVariable, 'abc');
    mValues.AddOrSetValue(TAtlasSelfTestAutoRunOptions.cLimitVariable, '-5');
    mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(mGet);
    Assert.AreEqual(Int64(10000), mOptions.DelayMs, 'keine Zahl: Vorgabe');
    Assert.AreEqual(Int64(30 * cMinuteMs), mOptions.LimitMs, 'negativ: Vorgabe');
    mValues.AddOrSetValue(TAtlasSelfTestAutoRunOptions.cDelayVariable, '0');
    mValues.AddOrSetValue(TAtlasSelfTestAutoRunOptions.cLimitVariable, '0');
    mOptions := TAtlasSelfTestAutoRunOptions.FromEnvironment(mGet);
    Assert.AreEqual(Int64(0), mOptions.DelayMs, '0 s Wartezeit ist erlaubt');
    Assert.AreEqual(Int64(cMinuteMs), mOptions.LimitMs, 'Zeitgrenze mindestens eine Minute');
  finally
    mValues.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.WaitsForIdeAndDelay;
var
  mRig: TRig;
begin
  mRig := TRig.Create(FFolder, cPass, 'smoke', 5000, 30 * cMinuteMs);
  try
    mRig.Host.ReadyAtMs := MaxInt;
    mRig.Host.ReadyReason := 'server is starting';
    mRig.Env.Ready := False;
    mRig.Auto.Start;
    Assert.IsTrue(mRig.Env.Ticking, 'der Zeitgeber läuft ab Start');
    mRig.Step(6000);
    mRig.Step(cStepMs);
    Assert.IsFalse(mRig.Session.Running, 'die IDE ist noch nicht bereit');
    mRig.Env.Ready := True;
    mRig.Step(cStepMs);
    Assert.IsTrue(mRig.Session.Running, 'IDE bereit und Wartezeit vorbei: der Lauf beginnt');
    Assert.IsFalse(mRig.Auto.Done, 'Atlas ist noch nicht bereit, der Lauf wartet darauf');
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.FullRunWritesReportAndClosesIde;
var
  mRig: TRig;
  mFile: TSelfTestFile;
  mName: string;
begin
  mRig := TRig.Create(FFolder, cPass + ',' + cFail, 'smoke', 0, 30 * cMinuteMs);
  try
    mRig.Auto.Start;
    mRig.RunToEnd;
    Assert.IsTrue(mRig.Auto.Done);
    Assert.AreEqual(1, mRig.Env.Closed, 'IDE einmal beenden');
    Assert.AreEqual(1, mRig.Done, 'Ereignis einmal');
    Assert.AreEqual(1, Integer(mRig.Env.Written.Count), 'ein Bericht');
    Assert.IsFalse(mRig.Env.Ticking, 'Zeitgeber aus');
    Assert.AreEqual('1 passed, 1 failed, 0 invalid, 0 manual, 0 not run', mRig.Auto.Summary);
    Assert.AreEqual('', mRig.Auto.Error);
    mName := mRig.Auto.ReportFile;
    Assert.IsTrue(mName.StartsWith('reports' + PathDelim + '20261208-'), mName);
    Assert.IsTrue(mName.EndsWith('.json'), mName);
    mFile := mRig.Report;
    Assert.AreEqual('smoke', mFile.SetId);
    Assert.AreEqual(2, mFile.Total);
    Assert.AreEqual(1, mFile.Count(TSelfTestFiles.cOutcomePassed));
    Assert.AreEqual(1, mFile.Count(TSelfTestFiles.cOutcomeFailed));
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.MissingSetGivesReport;
var
  mRig: TRig;
  mFile: TSelfTestFile;
begin
  mRig := TRig.Create(FFolder, cPass, 'nope', 0, 30 * cMinuteMs);
  try
    mRig.Auto.Start;
    mRig.RunToEnd;
    Assert.IsTrue(mRig.Auto.Done);
    Assert.AreEqual(1, mRig.Env.Closed);
    mFile := mRig.Report;
    Assert.AreEqual('nope', mFile.SetId);
    Assert.AreEqual(1, mFile.Total);
    Assert.AreEqual(TSelfTestFiles.cOutcomeInvalid, mFile.Cases[0].Outcome);
    Assert.IsTrue(Pos('"nope" is missing', mFile.Cases[0].Failure.Message) > 0, mFile.Cases[0].Failure.Message);
    Assert.AreEqual('0 passed, 0 failed, 1 invalid, 0 manual, 0 not run', mRig.Auto.Summary);
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.LimitStopsAHangingRun;
var
  mRig: TRig;
  mFile: TSelfTestFile;
begin
  mRig := TRig.Create(FFolder, cPass + ',' + cFail, 'smoke', 0, cMinuteMs);
  try
    mRig.Host.ReadyAtMs := MaxInt;
    mRig.Host.ReadyReason := 'server is starting';
    mRig.Auto.Start;
    mRig.Step(cStepMs);
    mRig.Step(cStepMs);
    Assert.IsTrue(mRig.Session.Running);
    Assert.IsFalse(mRig.Auto.Done);
    mRig.Step(cMinuteMs);
    Assert.IsTrue(mRig.Auto.Done, 'die Zeitgrenze beendet den Lauf');
    Assert.AreEqual(1, mRig.Env.Closed);
    mFile := mRig.Report;
    Assert.AreEqual(2, mFile.Total);
    Assert.AreEqual(1, mFile.Count(TSelfTestFiles.cOutcomeFailed), 'das laufende Szenario ist abgebrochen');
    Assert.AreEqual(1, mFile.Count(TSelfTestFiles.cOutcomeNotRun), 'das zweite lief nie');
    Assert.IsTrue(Pos('time limit of the run (1 min)', mFile.Cases[0].Failure.Message) > 0,
      mFile.Cases[0].Failure.Message);
    Assert.IsTrue(Pos('time limit', mRig.Auto.Error) > 0, mRig.Auto.Error);
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.LimitWhenIdeNeverReady;
var
  mRig: TRig;
  mFile: TSelfTestFile;
begin
  mRig := TRig.Create(FFolder, cPass, 'smoke', 0, cMinuteMs);
  try
    mRig.Env.Ready := False;
    mRig.Auto.Start;
    mRig.Step(cStepMs);
    Assert.IsFalse(mRig.Auto.Done);
    mRig.Step(cMinuteMs);
    Assert.IsTrue(mRig.Auto.Done);
    Assert.AreEqual(1, mRig.Env.Closed);
    mFile := mRig.Report;
    Assert.AreEqual('smoke', mFile.SetId);
    Assert.AreEqual(TSelfTestFiles.cOutcomeInvalid, mFile.Cases[0].Outcome);
    Assert.IsTrue(Pos('not ready after 1 min', mFile.Cases[0].Failure.Message) > 0, mFile.Cases[0].Failure.Message);
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.WriteFailureIsReported;
var
  mRig: TRig;
begin
  mRig := TRig.Create(FFolder, cPass, 'smoke', 0, 30 * cMinuteMs);
  try
    mRig.Env.WriteFails := True;
    mRig.Auto.Start;
    mRig.RunToEnd;
    Assert.IsTrue(mRig.Auto.Done);
    Assert.AreEqual('', mRig.Auto.ReportFile);
    Assert.IsTrue(Pos('disk full', mRig.Auto.Error) > 0, mRig.Auto.Error);
    Assert.AreEqual(1, mRig.Env.Closed, 'die IDE wird trotzdem beendet');
    Assert.AreEqual(1, mRig.Done);
  finally
    mRig.Free;
  end;
end;

procedure TAtlasSelfTestAutoRunTests.NothingAfterDone;
var
  mRig: TRig;
begin
  mRig := TRig.Create(FFolder, cPass, 'smoke', 0, 30 * cMinuteMs);
  try
    mRig.Auto.Start;
    mRig.RunToEnd;
    Assert.IsTrue(mRig.Auto.Done);
    mRig.Step(cMinuteMs * 40);
    mRig.Step(cStepMs);
    Assert.AreEqual(1, Integer(mRig.Env.Written.Count), 'kein zweiter Bericht');
    Assert.AreEqual(1, mRig.Env.Closed, 'nicht noch einmal beenden');
    Assert.AreEqual(1, mRig.Done);
  finally
    mRig.Free;
  end;
end;

end.
