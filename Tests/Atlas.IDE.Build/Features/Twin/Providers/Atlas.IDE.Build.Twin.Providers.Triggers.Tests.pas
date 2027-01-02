unit Atlas.IDE.Build.Twin.Providers.Triggers.Tests;

// Auslöser des Bau-Zwillings (#2303) im Zusammenspiel von Einstellung, Stand der IDE und Ablauf. Die Entscheidung
// selbst prüfen die Tests von Internals.Auto, Branch und Revision die von Internals.Revision.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Twin.Contract,
  Atlas.IDE.Build.Twin.Contract.Triggers;

type
  /// <summary>Ablauf, der nur mitzählt.</summary>
  TFakeTwinFlow = class(TInterfacedObject, IAtlasTwinFlow)
  private
    FStarts: Integer;
    FRetriggers: Integer;
    FRefuses: Boolean;
    /// <summary>Läuft der Lauf noch?</summary>
    FRunning: Boolean;
    /// <summary>Stand, den er meldet.</summary>
    FState: TAtlasTwinRunState;
  public
    /// <inheritdoc/>
    function Start: Boolean;
    /// <inheritdoc/>
    procedure Cancel;
    /// <inheritdoc/>
    procedure Retrigger;
    /// <inheritdoc/>
    procedure Tick;
    /// <inheritdoc/>
    procedure TakeProgress(const AText: string);
    /// <inheritdoc/>
    function Running: Boolean;
    /// <inheritdoc/>
    function State: TAtlasTwinRunState;
  end;

  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasTwinTriggersTests = class
  private
    FFlow: TFakeTwinFlow;
    FFlowRef: IAtlasTwinFlow;
    FTriggers: IAtlasTwinTriggers;
    FTrigger: string;
    FProject: string;
    FBusy: Boolean;
    FIdleMs: Cardinal;
    /// <summary>So oft wurde eine Arbeitskopie geöffnet.</summary>
    FOpened: Integer;
    /// <summary>Dienste der Auslöser mit dem Stand der Felder.</summary>
    function Host: TAtlasTwinTriggersHost;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ManualNeverLooksAtTheProject;
    [Test]
    procedure SavedFileStartsARunWhenTheUserRests;
    [Test]
    procedure BusyIdeWaits;
    [Test]
    procedure RunByHandCountsAsBuilt;
    [Test]
    procedure RefusedRunByHandDoesNotCount;
    [Test]
    procedure ChangedSettingForgetsTheState;
    /// <summary>Ein Start von Hand scheitert an der belegten Kopie (#4353): Der Auslöser holt den Stand nach, aber
    /// nicht, solange der Lauf noch vorbereitet.</summary>
    [Test]
    procedure FailedPreparationByHandIsMadeUpFor;
    /// <summary>Scheitert der Lauf erst nach der Vorbereitung oder bricht der Benutzer ihn ab, gilt der Stand als
    /// gebaut.</summary>
    [Test]
    procedure LaterFailureAndCancelCountAsBuilt;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Providers.Triggers;

{ TFakeTwinFlow }

function TFakeTwinFlow.Start: Boolean;
begin
  Inc(FStarts);
  Result := not FRefuses;
end;

procedure TFakeTwinFlow.Cancel;
begin
end;

procedure TFakeTwinFlow.Retrigger;
begin
  Inc(FRetriggers);
end;

procedure TFakeTwinFlow.Tick;
begin
end;

procedure TFakeTwinFlow.TakeProgress(const AText: string);
begin
end;

function TFakeTwinFlow.Running: Boolean;
begin
  Result := FRunning;
end;

function TFakeTwinFlow.State: TAtlasTwinRunState;
begin
  Result := FState;
end;

{ TAtlasTwinTriggersTests }

procedure TAtlasTwinTriggersTests.SetUp;
begin
  FTrigger := 'idle';
  FProject := 'App' + PathDelim + 'App.dproj';
  FBusy := False;
  FIdleMs := TAtlasTwinTriggers.cQuietMs;
  FOpened := 0;
  FFlow := TFakeTwinFlow.Create;
  FFlowRef := FFlow;
  FTriggers := TAtlasTwinTriggers.Create(Host);
end;

procedure TAtlasTwinTriggersTests.TearDown;
begin
  FTriggers := nil;
  FFlowRef := nil;
  FTrigger := '';
  FProject := '';
end;

function TAtlasTwinTriggersTests.Host: TAtlasTwinTriggersHost;
begin
  Result := Default(TAtlasTwinTriggersHost);
  Result.Trigger := function: string begin Result := FTrigger; end;
  Result.Project := function: string begin Result := FProject; end;
  Result.Busy := function: Boolean begin Result := FBusy; end;
  Result.IdleMs := function: Cardinal begin Result := FIdleMs; end;
  Result.OpenCopy :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Inc(FOpened);
      Result := nil;
    end;
  Result.Background :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := False;
    end;
end;

procedure TAtlasTwinTriggersTests.ManualNeverLooksAtTheProject;
begin
  FTrigger := 'manual';
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers);
  Assert.AreEqual(0, FOpened);
end;

procedure TAtlasTwinTriggersTests.SavedFileStartsARunWhenTheUserRests;
begin
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'der erste Takt merkt nur den Stand');
  FTriggers.FileSaved;
  FIdleMs := TAtlasTwinTriggers.cQuietMs - 1;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'der Benutzer schreibt noch');
  FIdleMs := TAtlasTwinTriggers.cQuietMs;
  FTriggers.Poll(FFlowRef);
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(1, FFlow.FRetriggers, 'jeder Stand höchstens einmal');
  Assert.AreEqual(1, FOpened, 'ein Ordner, eine Arbeitskopie');
end;

procedure TAtlasTwinTriggersTests.BusyIdeWaits;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  FBusy := True;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers);
  FBusy := False;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(1, FFlow.FRetriggers);
end;

procedure TAtlasTwinTriggersTests.RunByHandCountsAsBuilt;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  Assert.IsTrue(FTriggers.Start(FFlowRef));
  Assert.AreEqual(1, FFlow.FStarts);
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers);
end;

procedure TAtlasTwinTriggersTests.RefusedRunByHandDoesNotCount;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  FFlow.FRefuses := True;
  Assert.IsFalse(FTriggers.Start(FFlowRef));
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(1, FFlow.FRetriggers);
end;

procedure TAtlasTwinTriggersTests.ChangedSettingForgetsTheState;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  FTrigger := 'commit';
  FTriggers.Poll(FFlowRef);
  FTrigger := 'idle';
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'der erste Takt nach dem Wechsel merkt nur den Stand');
end;

procedure TAtlasTwinTriggersTests.FailedPreparationByHandIsMadeUpFor;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  Assert.IsTrue(FTriggers.Start(FFlowRef));
  FFlow.FRunning := True;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'derselbe Stand wird gerade vorbereitet');
  FFlow.FRunning := False;
  FFlow.FState.Error := 'Kopie belegt';
  FTriggers.Poll(FFlowRef);
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(1, FFlow.FRetriggers);
end;

procedure TAtlasTwinTriggersTests.LaterFailureAndCancelCountAsBuilt;
begin
  FTriggers.Poll(FFlowRef);
  FTriggers.FileSaved;
  Assert.IsTrue(FTriggers.Start(FFlowRef));
  FFlow.FState.Error := 'kein Ergebnis';
  FFlow.FState.Target := 1;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'die Vorbereitung gelang');
  FTriggers.FileSaved;
  Assert.IsTrue(FTriggers.Start(FFlowRef));
  FFlow.FState := Default(TAtlasTwinRunState);
  FFlow.FState.Cancelled := True;
  FTriggers.Poll(FFlowRef);
  Assert.AreEqual(0, FFlow.FRetriggers, 'abgebrochen heißt: nicht von selbst neu');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTwinTriggersTests);

end.
