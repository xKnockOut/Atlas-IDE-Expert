unit Atlas.IDE.SelfTest.Scenarios.Hosting.Session.Tests;

// Tests für die Sitzung des Selbsttests (#3638) mit einer Attrappe der IDE, der Umgebung und des Fensters: Sätze
// lesen und zeigen, Lauf über alle, fehlgeschlagene und gewählte Szenarien, Anhalten, Bericht speichern, zur Stelle
// springen, Wechsel des Satzes.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasSelfTestSessionTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Sätze aus dem Ordner lesen und dem Fenster zeigen: Beschriftung mit Anzahl, noch nichts gelaufen.
    /// </summary>
    [Test]
    procedure LoadsSetsAndShowsThem;
    /// <summary>Alle ausführen: die Ergebnisse stehen im Fenster, der Zeitgeber läuft nur während des Laufs.</summary>
    [Test]
    procedure DetachingAnotherViewKeepsTheAttachedOne;
    [Test]
    procedure RunAllShowsResultsAndStopsTicking;
    /// <summary>Fehlgeschlagene ausführen lässt bestandene unberührt.</summary>
    [Test]
    procedure RunFailedKeepsPassedResults;
    /// <summary>Neu lesen (Fenster wieder geöffnet) behält die Ergebnisse der Szenarien, die es noch gibt.</summary>
    [Test]
    procedure ReloadKeepsResultsById;
    /// <summary>Ausgewählte ausführen nimmt die Auswahl des Fensters.</summary>
    [Test]
    procedure RunSelectedUsesTheViewSelection;
    /// <summary>Wartet Atlas noch, zeigt das Fenster die Meldung; Anhalten beendet den Lauf mit „Angehalten“.</summary>
    [Test]
    procedure StopWhileWaitingForAtlas;
    /// <summary>Bericht speichern: Datei mit allen Szenarien; ohne Ergebnis eine Meldung statt einer Datei.</summary>
    [Test]
    procedure SaveReportWritesFileOrSaysNothingToSave;
    /// <summary>Enter geht zur Stelle (Datei und Zeile des Szenarios), F4 zur Szenariodatei.</summary>
    [Test]
    procedure OpenLocationAndFile;
    /// <summary>Ein anderer Satz setzt die Ergebnisse zurück; während eines Laufs wechselt nichts.</summary>
    [Test]
    procedure SelectSetResetsResults;
    /// <summary>Ein Lauf endet mit dem Ereignis OnFinished; ein zweiter Start während des Laufs wird übergangen.
    /// </summary>
    [Test]
    procedure FinishedEventAndNoSecondStart;
    /// <summary>Ein Fenster, das die IDE mit dem Desktop wiederherstellt, kommt ohne Reload: Die Sätze liest dann
    /// das Anschließen. Ein zweites Fenster liest nicht noch einmal.</summary>
    [Test]
    procedure FirstViewLoadsTheSets;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Tests.TempFolder,
  Atlas.Text.SelfTest.ResultFile,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.SelfTest.Scenarios.Contract,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View,
  Atlas.IDE.SelfTest.Scenarios.TestHost,
  Atlas.IDE.SelfTest.Shell.TestEnvironment,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Session;

const
  cPass = '{"id":"a.one","title":"One","area":"Hover","file":"Main.pas",' +
    '"expect":[{"probe":"hover.text","contains":"TWarenkorb"}]}';
  cFail = '{"id":"a.two","title":"Two","area":"Hover","file":"Main.pas",' +
    '"expect":[{"probe":"hover.text","contains":"missing"}]}';
  cStepMs = 50;

type
  TFakeView = class(TInterfacedObject, IAtlasSelfTestView)
  public
    Handlers: TAtlasSelfTestHandlers;
    Captions: TArray<string>;
    SetIndex: Integer;
    Scenarios: TArray<TAtlasScenario>;
    Results: TArray<TAtlasScenarioResult>;
    Status: string;
    Message: string;
    Running: Boolean;
    Selected: TArray<Integer>;
    procedure SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
    procedure SetSets(const ACaptions: TArray<string>; AIndex: Integer);
    procedure SetScenarios(const AScenarios: TArray<TAtlasScenario>; const AResults: TArray<TAtlasScenarioResult>);
    procedure SetStatus(const AStatus: string);
    procedure SetMessage(const AText: string);
    procedure SetRunning(ABusy: Boolean);
    function SelectedScenarios: TArray<Integer>;
    function FocusedScenario: Integer;
  end;

var
  GSavedLanguage: TAtlasLanguage;

{ TFakeView }

procedure TFakeView.SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
begin
  Handlers := AHandlers;
end;

procedure TFakeView.SetSets(const ACaptions: TArray<string>; AIndex: Integer);
begin
  Captions := ACaptions;
  SetIndex := AIndex;
end;

procedure TFakeView.SetScenarios(const AScenarios: TArray<TAtlasScenario>;
  const AResults: TArray<TAtlasScenarioResult>);
begin
  Scenarios := AScenarios;
  Results := Copy(AResults);
end;

procedure TFakeView.SetStatus(const AStatus: string);
begin
  Status := AStatus;
end;

procedure TFakeView.SetMessage(const AText: string);
begin
  Message := AText;
end;

procedure TFakeView.SetRunning(ABusy: Boolean);
begin
  Running := ABusy;
end;

function TFakeView.SelectedScenarios: TArray<Integer>;
begin
  Result := Selected;
end;

function TFakeView.FocusedScenario: Integer;
begin
  Result := -1;
end;

/// <summary>Sitzung mit Attrappen und einem Satz „smoke“ aus den Szenarien AScenarios im Ordner AFolder; die IDE
/// kennt den Prüfpunkt hover.text mit Wert AHover.</summary>
procedure Prepare(const AFolder, AScenarios, AHover: string; out AHost: TAtlasScenarioTestHost;
  out AEnv: TFakeEnvironment; out AView: TFakeView; out ASession: TAtlasSelfTestSession);
var
  mHost: IAtlasScenarioHost;
  mEnv: IAtlasSelfTestEnvironment;
begin
  TDirectory.CreateDirectory(AFolder);
  TFile.WriteAllText(TPath.Combine(AFolder, 'smoke.json'),
    '{"set":"smoke","title":"Smoke tests","timeoutMs":1000,"scenarios":[' + AScenarios + ']}', TEncoding.UTF8);
  AHost := TAtlasScenarioTestHost.Create;
  AHost.SetProbe('hover.text', TestText(AHover));
  AEnv := TFakeEnvironment.Create(AFolder);
  AView := TFakeView.Create;
  mHost := AHost;
  mEnv := AEnv;
  ASession := TAtlasSelfTestSession.Create(TestScenarioService, mHost, mEnv);
end;

/// <summary>Zeitgeber der Umgebung nachbilden: Tick, bis der Lauf zu Ende ist (oder AMaxTicks).</summary>
procedure Pump(ASession: TAtlasSelfTestSession; AHost: TAtlasScenarioTestHost; AMaxTicks: Integer);
var
  mTick: Integer;
begin
  mTick := 0;
  while ASession.Running and (mTick < AMaxTicks) do
  begin
    Inc(AHost.Clock, cStepMs);
    ASession.Tick;
    Inc(mTick);
  end;
end;

{ TAtlasSelfTestSessionTests }

procedure TAtlasSelfTestSessionTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'Atlas-Session-' + IntToStr(Random(MaxInt)));
  GSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasSelfTestSessionTests.TearDown;
begin
  TAtlasStrings.Language := GSavedLanguage;
  TTestTempFolder.Remove(FFolder);
end;

/// <summary>Das Fenster, das zerstört wird, löst sich ab; ein anderes bleibt angeschlossen.</summary>
procedure TAtlasSelfTestSessionTests.DetachingAnotherViewKeepsTheAttachedOne;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
  mOtherRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  mOtherRef := TFakeView.Create;
  try
    mSession.AttachView(mViewRef);
    mView.Status := 'x';
    mSession.DetachView(mOtherRef);
    mSession.Reload;
    Assert.AreEqual('Nothing run yet', mView.Status, 'das angeschlossene Fenster wird weiter bedient');
    mSession.DetachView(mViewRef);
    mView.Status := 'y';
    mSession.Reload;
    Assert.AreEqual('y', mView.Status, 'das gelöste Fenster wird nicht mehr bedient');
  finally
    mOtherRef := nil;
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.LoadsSetsAndShowsThem;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    Assert.AreEqual(1, Integer(Length(mView.Captions)));
    Assert.AreEqual('Smoke tests (2)', mView.Captions[0]);
    Assert.AreEqual(0, mView.SetIndex);
    Assert.AreEqual(2, Integer(Length(mView.Scenarios)));
    Assert.AreEqual('Nothing run yet', mView.Status);
    Assert.IsFalse(mView.Running);
    Assert.IsTrue(Assigned(mView.Handlers.OnRunAll), 'Ereignisse sind gesetzt');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.RunAllShowsResultsAndStopsTicking;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.RunAll;
    Assert.IsTrue(mSession.Running);
    Assert.IsTrue(mEnv.Ticking, 'Zeitgeber läuft');
    Assert.IsTrue(mView.Running, 'Fenster sperrt die Knöpfe');
    Pump(mSession, mHost, 500);
    Assert.IsFalse(mSession.Running);
    Assert.IsFalse(mEnv.Ticking, 'Zeitgeber aus');
    Assert.IsFalse(mView.Running);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mView.Results[0].Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mView.Results[1].Outcome));
    Assert.IsTrue(Pos('1 passed', mView.Status) > 0, mView.Status);
    Assert.IsTrue(Pos('1 failed', mView.Status) > 0, mView.Status);
    Assert.AreEqual('', mView.Message);
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.RunFailedKeepsPassedResults;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.RunAll;
    Pump(mSession, mHost, 500);
    // Das zweite Szenario besteht jetzt, das erste würde an seiner Probe scheitern, wenn es noch liefe.
    mHost.SetProbe('hover.text', TestText('missing'));
    mHost.Opened.Clear;
    mSession.RunFailed;
    Pump(mSession, mHost, 500);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mSession.Results[0].Outcome), 'bestanden bleibt');
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mSession.Results[1].Outcome), 'zweiter Lauf besteht');
    Assert.AreEqual(1, Integer(mHost.Opened.Count), 'nur ein weiteres Szenario hat die Datei geöffnet');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.RunSelectedUsesTheViewSelection;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mView.Selected := TArray<Integer>.Create(1);
    mSession.RunSelected;
    Pump(mSession, mHost, 500);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(mSession.Results[0].Outcome), 'nicht gewählt');
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mSession.Results[1].Outcome));
    mView.Selected := nil;
    mSession.RunSelected;
    Assert.IsFalse(mSession.Running, 'ohne Auswahl läuft nichts');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.StopWhileWaitingForAtlas;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mHost.ReadyAtMs := 100000;
    mHost.ReadyReason := 'server is indexing (62 %)';
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.RunAll;
    Pump(mSession, mHost, 3);
    Assert.IsTrue(mSession.Running);
    Assert.IsTrue(Pos('server is indexing', mView.Message) > 0, mView.Message);
    Assert.IsTrue(Pos('Waiting for Atlas', mView.Status) > 0, mView.Status);
    mSession.Stop;
    Assert.IsFalse(mSession.Running);
    Assert.AreEqual('', mView.Message, 'Meldung verschwindet');
    Assert.IsTrue(Pos('Stopped', mView.Status) > 0, mView.Status);
    Assert.IsFalse(mEnv.Ticking);
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.SaveReportWritesFileOrSaysNothingToSave;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
  mReport: TSelfTestFile;
  mText: string;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mEnv.ReportFile := 'C:\Reports\r.json';
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.SaveReport;
    Assert.AreEqual(0, Integer(mEnv.Written.Count), 'nichts gelaufen, nichts zu speichern');
    Assert.AreEqual('There is no result to save yet.', mView.Status);
    mSession.RunAll;
    Pump(mSession, mHost, 500);
    mSession.SaveReport;
    Assert.AreEqual(1, Integer(mEnv.Written.Count));
    Assert.IsTrue(mEnv.Written.TryGetValue('C:\Reports\r.json', mText));
    Assert.IsTrue(TSelfTestFiles.Parse(mText, mReport));
    Assert.AreEqual('smoke', mReport.SetId);
    Assert.AreEqual('2.5.0', mReport.AtlasVersion);
    Assert.AreEqual(2, mReport.Total);
    Assert.AreEqual(1, mReport.Count('passed'));
    Assert.AreEqual(1, mReport.Count('failed'));
    Assert.AreEqual('mismatch', mReport.Cases[1].Failure.Kind);
    Assert.AreEqual('hover.text', mReport.Cases[1].Failure.Probe);
    Assert.IsTrue(Pos('Report saved', mView.Status) > 0, mView.Status);
    mEnv.ReportFile := '';
    mEnv.Written.Clear;
    mSession.SaveReport;
    Assert.AreEqual(0, Integer(mEnv.Written.Count), 'Abbruch im Dialog schreibt nichts');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.OpenLocationAndFile;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.OpenLocation(1);
    mSession.OpenFile(1);
    mSession.OpenLocation(9);
    Assert.AreEqual(2, Integer(mEnv.Opened.Count), 'ein ungültiger Index öffnet nichts');
    Assert.AreEqual(TPath.Combine(FFolder, 'Main.pas') + '|0', mEnv.Opened[0], 'Datei des Szenarios');
    Assert.AreEqual(TPath.Combine(FFolder, 'smoke.json') + '|1', mEnv.Opened[1],
      'Szenariodatei an der Zeile der Kennung');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.ReloadKeepsResultsById;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass + ',' + cFail, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.RunAll;
    Pump(mSession, mHost, 500);
    // Dieselben Szenarien in anderer Reihenfolge: Die Zuordnung geht nach der Kennung.
    TFile.WriteAllText(TPath.Combine(FFolder, 'smoke.json'), '{"set":"smoke","title":"Smoke","scenarios":[' + cFail +
      ',' + cPass + ']}', TEncoding.UTF8);
    mSession.Reload;
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Failed), Ord(mSession.Results[0].Outcome));
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mSession.Results[1].Outcome));
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.SelectSetResetsResults;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    TFile.WriteAllText(TPath.Combine(FFolder, 'other.json'), '{"set":"other","title":"Other","scenarios":[' + cPass +
      ']}', TEncoding.UTF8);
    mSession.Reload;
    mSession.AttachView(mViewRef);
    Assert.AreEqual(2, Integer(Length(mView.Captions)));
    // Die Sätze stehen nach Dateinamen: other, smoke.
    Assert.IsTrue(mSession.SelectSetById('smoke'));
    Assert.AreEqual(1, mSession.Sets.Index);
    mHost.ReadyAtMs := 1000;
    mSession.RunAll;
    mSession.SelectSet(0);
    Assert.AreEqual(1, mSession.Sets.Index, 'während des Laufs wechselt nichts');
    Pump(mSession, mHost, 500);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.Passed), Ord(mSession.Results[0].Outcome));
    mSession.SelectSet(0);
    Assert.AreEqual(0, mView.SetIndex);
    Assert.AreEqual(Ord(TAtlasScenarioOutcome.NotRun), Ord(mSession.Results[0].Outcome), 'neuer Satz, neue Ergebnisse');
    Assert.IsFalse(mSession.SelectSetById('nope'));
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.FinishedEventAndNoSecondStart;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
  mFinished: Integer;
begin
  Prepare(FFolder, cPass, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mFinished := 0;
    mSession.OnFinished :=
      procedure
      begin
        Inc(mFinished);
      end;
    mHost.ReadyAtMs := 1000;
    mSession.Reload;
    mSession.AttachView(mViewRef);
    mSession.RunAll;
    mSession.RunAll;
    Assert.AreEqual(1, mEnv.TickChanges, 'ein zweiter Start während des Laufs wird übergangen');
    Pump(mSession, mHost, 500);
    Assert.AreEqual(1, mFinished);
    Assert.AreEqual(2, mEnv.TickChanges, 'Zeitgeber an und wieder aus');
  finally
    mSession.OnFinished := nil;
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

procedure TAtlasSelfTestSessionTests.FirstViewLoadsTheSets;
var
  mHost: TAtlasScenarioTestHost;
  mEnv: TFakeEnvironment;
  mView: TFakeView;
  mSession: TAtlasSelfTestSession;
  mViewRef: IAtlasSelfTestView;
begin
  Prepare(FFolder, cPass, 'TWarenkorb', mHost, mEnv, mView, mSession);
  mViewRef := mView;
  try
    mSession.AttachView(mViewRef);
    Assert.AreEqual(1, Integer(Length(mView.Captions)));
    Assert.AreEqual('Nothing run yet', mView.Status);
    mSession.DetachView(mViewRef);
    TFile.Delete(TPath.Combine(FFolder, 'smoke.json'));
    mSession.AttachView(mViewRef);
    Assert.AreEqual(1, Integer(Length(mView.Captions)), 'gelesen wird nur beim ersten Mal');
  finally
    mSession.DetachView(mViewRef);
    mViewRef := nil;
    mSession.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSelfTestSessionTests);

end.
