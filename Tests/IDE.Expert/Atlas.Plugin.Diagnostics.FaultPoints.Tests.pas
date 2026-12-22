unit Atlas.Plugin.Diagnostics.FaultPoints.Tests;

// Einhängepunkte der Störungen (#4013): Ohne Quelle geschieht nichts; mit Quelle wirft oder wartet genau die genannte
// Funktion oder Datenquelle, und die Sicherung in TAtlasGuard sieht den Fehler wie einen echten.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract.Faults;

type
  [TestFixture]
  TAtlasFaultPointsTests = class
  private
    /// <summary>Was die Quelle dieses Tests liefert; Count zählt herunter.</summary>
    FFault: TAtlasFault;
    /// <summary>Anfragen an die Quelle als „Art Name“.</summary>
    FAsked: TArray<string>;
    FRuns: Integer;
    /// <summary>Meldet eine Quelle an, die FFault liefert, solange Count reicht.</summary>
    procedure Inject(AKind: TAtlasFaultKind; const AName: string; AMs, ACount: Integer);
    /// <summary>Arbeit, die FRuns erhöht.</summary>
    function Work: TProc;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure WithoutSourceNothingHappens;
    [Test]
    procedure RemovedSourceIsNotAskedAgain;
    /// <summary>Was während der Störungen geschah und erst danach gemeldet wird, gehört noch zu ihnen.</summary>
    [Test]
    procedure LateReportBelongsToTheEndedFaults;
    [Test]
    procedure NamesAreThoseOfTheEnumeration;
    /// <summary>Der Fehler läuft über die Sicherung: Der Aufruf gilt als gescheitert, die Arbeit läuft nicht.</summary>
    [Test]
    procedure FeatureThrowsOnce;
    [Test]
    procedure OtherFeatureIsUntouched;
    /// <summary>Nur die genannte Datenquelle wirft, und nur so oft wie verlangt.</summary>
    [Test]
    procedure ProviderThrowsAsOftenAsAsked;
    /// <summary>Das Abbrechen einer Anfrage (RunProvider) ist keine Anfrage und verbraucht nichts.</summary>
    [Test]
    procedure CancelDoesNotTakeTheFault;
    [Test]
    procedure FeatureStallsBeforeItsWork;
    /// <summary>Ein Arbeiter hält den Hauptthread nicht auf; seine Aufrufe verbrauchen die Störung nicht.</summary>
    [Test]
    procedure WorkerDoesNotTakeTheStall;
  end;

implementation

uses
  System.Classes,
  System.Diagnostics,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.FaultPoints,
  Atlas.Plugin.Diagnostics.Guard;

const
  /// <summary>Datenquelle dieses Tests.</summary>
  cProvider = 'FaultPointsTest';

{ TAtlasFaultPointsTests }

procedure TAtlasFaultPointsTests.Setup;
begin
  FFault := Default(TAtlasFault);
  FAsked := nil;
  FRuns := 0;
end;

procedure TAtlasFaultPointsTests.TearDown;
begin
  TAtlasFaultPoints.Use(nil);
  TAtlasGuard.EnableProvider(cProvider);
  TAtlasGuard.Enable(TAtlasFeature.DesignerBar);
  FFault := Default(TAtlasFault);
  FAsked := nil;
end;

procedure TAtlasFaultPointsTests.Inject(AKind: TAtlasFaultKind; const AName: string; AMs, ACount: Integer);
begin
  FFault.Kind := AKind;
  FFault.Name := AName;
  FFault.Ms := AMs;
  FFault.Count := ACount;
  TAtlasFaultPoints.Use(
    function(AAsked: TAtlasFaultKind; const AWanted: string; out AFault: TAtlasFault): Boolean
    begin
      SetLength(FAsked, Length(FAsked) + 1);
      FAsked[High(FAsked)] := AWanted;
      AFault := FFault;
      Result := (AAsked = FFault.Kind) and (AWanted = FFault.Name) and (FFault.Count > 0);
      if Result then
      begin
        Dec(FFault.Count);
      end;
    end);
end;

function TAtlasFaultPointsTests.Work: TProc;
begin
  Result :=
    procedure
    begin
      Inc(FRuns);
    end;
end;

procedure TAtlasFaultPointsTests.WithoutSourceNothingHappens;
var
  mFault: TAtlasFault;
begin
  Assert.IsFalse(TAtlasFaultPoints.Active);
  Assert.IsFalse(TAtlasFaultPoints.Take(TAtlasFaultKind.ServerStall, '', mFault));
  TAtlasFaultPoints.BeforeFeature(TAtlasFeature.DesignerBar);
  TAtlasFaultPoints.BeforeProvider(cProvider);
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Work()));
  Assert.AreEqual(1, FRuns);
end;

procedure TAtlasFaultPointsTests.RemovedSourceIsNotAskedAgain;
var
  mFault: TAtlasFault;
begin
  Inject(TAtlasFaultKind.ServerStall, '', 100, 5);
  Assert.IsTrue(TAtlasFaultPoints.Active);
  Assert.IsTrue(TAtlasFaultPoints.Take(TAtlasFaultKind.ServerStall, '', mFault));
  Assert.AreEqual(100, mFault.Ms);
  TAtlasFaultPoints.Use(nil);
  Assert.IsFalse(TAtlasFaultPoints.Active);
  Assert.IsFalse(TAtlasFaultPoints.Take(TAtlasFaultKind.ServerStall, '', mFault));
  Assert.AreEqual(1, Integer(Length(FAsked)));
end;

procedure TAtlasFaultPointsTests.LateReportBelongsToTheEndedFaults;
var
  mDuring: TDateTime;
begin
  // Morgen, weil ein früherer Test eben erst Störungen beendet hat.
  Assert.IsFalse(TAtlasFaultPoints.BelongsToEndedFaults(Now + 1), 'ohne Störung');
  Inject(TAtlasFaultKind.TimerStall, 'DesignerBar', 0, 1);
  mDuring := Now;
  Assert.IsFalse(TAtlasFaultPoints.BelongsToEndedFaults(mDuring), 'noch nicht vorbei');
  TAtlasFaultPoints.Use(nil);
  TAtlasFaultPoints.Use(nil);
  Assert.IsTrue(TAtlasFaultPoints.BelongsToEndedFaults(mDuring), 'danach gemeldet');
  Assert.IsFalse(TAtlasFaultPoints.BelongsToEndedFaults(mDuring - 1), 'vorher geschehen');
  Assert.IsFalse(TAtlasFaultPoints.BelongsToEndedFaults(mDuring + 1), 'danach geschehen');
end;

procedure TAtlasFaultPointsTests.NamesAreThoseOfTheEnumeration;
var
  mFeature: TAtlasFeature;
begin
  Assert.AreEqual('DesignerBar', TAtlasFaultPoints.NameOf(TAtlasFeature.DesignerBar));
  Assert.AreEqual('Completion', TAtlasFaultPoints.NameOf(TAtlasFeature.Completion));
  Assert.IsTrue(TAtlasFaultPoints.FindFeature('designerbar', mFeature));
  Assert.IsTrue(mFeature = TAtlasFeature.DesignerBar);
  Assert.IsFalse(TAtlasFaultPoints.FindFeature('Designer-Leiste', mFeature), 'nur Namen des Quelltexts');
  Assert.IsFalse(TAtlasFaultPoints.FindFeature('', mFeature));
end;

procedure TAtlasFaultPointsTests.FeatureThrowsOnce;
begin
  Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0, 1);
  Assert.IsFalse(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Work()));
  Assert.AreEqual(0, FRuns, 'die Arbeit läuft nicht');
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Work()));
  Assert.AreEqual(1, FRuns, 'danach wieder');
end;

procedure TAtlasFaultPointsTests.OtherFeatureIsUntouched;
begin
  Inject(TAtlasFaultKind.TimerThrow, 'DesignerBar', 0, 1);
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.Completion, Work()));
  Assert.AreEqual(1, FFault.Count, 'nicht verbraucht');
end;

procedure TAtlasFaultPointsTests.ProviderThrowsAsOftenAsAsked;
var
  mCall: Integer;
begin
  Inject(TAtlasFaultKind.ProviderThrow, cProvider, 0, 2);
  TAtlasFaultPoints.BeforeProvider('andere');
  for mCall := 1 to 2 do
  begin
    Assert.WillRaise(
      procedure
      begin
        TAtlasFaultPoints.BeforeProvider(cProvider);
      end, EAtlasInjectedFault);
  end;
  TAtlasFaultPoints.BeforeProvider(cProvider);
  Assert.AreEqual(0, FFault.Count);
end;

procedure TAtlasFaultPointsTests.CancelDoesNotTakeTheFault;
begin
  Inject(TAtlasFaultKind.ProviderThrow, cProvider, 0, 1);
  Assert.IsTrue(TAtlasGuard.RunProvider(cProvider, Work()));
  Assert.AreEqual(1, FRuns);
  Assert.AreEqual(1, FFault.Count, 'nicht verbraucht');
end;

procedure TAtlasFaultPointsTests.FeatureStallsBeforeItsWork;
var
  mWatch: TStopwatch;
begin
  Inject(TAtlasFaultKind.TimerStall, 'DesignerBar', 60, 1);
  mWatch := TStopwatch.StartNew;
  Assert.IsTrue(TAtlasGuard.Run(TAtlasFeature.DesignerBar, Work()));
  Assert.IsTrue(mWatch.ElapsedMilliseconds >= 50, 'gewartet');
  Assert.AreEqual(1, FRuns, 'danach läuft die Arbeit');
end;

procedure TAtlasFaultPointsTests.WorkerDoesNotTakeTheStall;
var
  mThread: TThread;
begin
  Inject(TAtlasFaultKind.TimerStall, 'DesignerBar', 60000, 1);
  mThread := TThread.CreateAnonymousThread(
    procedure
    begin
      TAtlasFaultPoints.BeforeFeature(TAtlasFeature.DesignerBar);
    end);
  mThread.FreeOnTerminate := False;
  try
    mThread.Start;
    mThread.WaitFor;
    Assert.AreEqual(1, FFault.Count, 'nicht verbraucht');
  finally
    mThread.Free;
  end;
end;

end.
