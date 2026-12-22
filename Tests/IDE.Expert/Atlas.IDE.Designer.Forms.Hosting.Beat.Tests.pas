/// <summary>Durchgang des Takts eines Designer-Fensters (#4009): laufende, abgeschaltete und wieder eingeschaltete
/// Funktion.</summary>
unit Atlas.IDE.Designer.Forms.Hosting.Beat.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Tests.ThrottleBench,
  Atlas.IDE.Designer.Forms.Hosting.Beat;

type
  /// <summary>Takt der Atlas-Struktur mit der echten Hänger-Sicherung.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Designer')]
  TAtlasDesignerBeatTests = class
  private
    FBench: TThrottleBench;
    FBeat: TAtlasDesignerBeat;
    /// <summary>Durchgänge der laufenden Funktion.</summary>
    FTicks: Integer;
    /// <summary>Durchgänge der abgeschalteten Funktion.</summary>
    FRests: Integer;
    /// <summary>Drei Hänger der Atlas-Struktur: abgeschaltet.</summary>
    procedure SwitchOff;
    /// <summary>OnSwitchedOff zählt und scheitert.</summary>
    procedure FailingRest;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure RunningFeatureTicks;
    /// <summary>Abgeschaltet räumt das Fenster auf (ausgeblendete Symbole zurückgeben), statt still zu stehen.</summary>
    [Test]
    procedure SwitchedOffFeatureRests;
    [Test]
    procedure TicksAgainAfterSwitchingOn;
    /// <summary>Ein Fehler beim Aufräumen erreicht den Zeitgeber nicht.</summary>
    [Test]
    procedure ErrorWhileRestingStaysInside;
    [Test]
    procedure WithoutHandlersNothingHappens;
    [Test]
    procedure ErrorInTheTickStaysInside;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Designer.Shell.Throttles;

{ TAtlasDesignerBeatTests }

procedure TAtlasDesignerBeatTests.Setup;
begin
  FTicks := 0;
  FRests := 0;
  FBench := TThrottleBench.Create;
  FBeat := TAtlasDesignerBeat.Create(ProvideDesignerThrottles(FBench.Scope).Structure);
  FBeat.OnTick :=
    procedure
    begin
      Inc(FTicks);
    end;
  FBeat.OnSwitchedOff :=
    procedure
    begin
      Inc(FRests);
    end;
end;

procedure TAtlasDesignerBeatTests.TearDown;
begin
  FreeAndNil(FBeat);
  FreeAndNil(FBench);
end;

procedure TAtlasDesignerBeatTests.SwitchOff;
var
  mIndex: Integer;
begin
  for mIndex := 1 to 3 do
  begin
    FBench.Hang(TAtlasFeature.FormStructure);
  end;
  Assert.IsTrue(TAtlasGuard.Disabled(TAtlasFeature.FormStructure), 'abgeschaltet');
end;

procedure TAtlasDesignerBeatTests.FailingRest;
begin
  Inc(FRests);
  raise EInvalidOpException.Create('kein Designer');
end;

procedure TAtlasDesignerBeatTests.RunningFeatureTicks;
begin
  FBeat.Tick;
  FBeat.Tick;
  Assert.AreEqual(2, FTicks);
  Assert.AreEqual(0, FRests);
end;

procedure TAtlasDesignerBeatTests.SwitchedOffFeatureRests;
begin
  SwitchOff;
  FBeat.Tick;
  Assert.AreEqual(0, FTicks);
  Assert.AreEqual(1, FRests);
end;

procedure TAtlasDesignerBeatTests.TicksAgainAfterSwitchingOn;
begin
  SwitchOff;
  FBeat.Tick;
  TAtlasGuard.Enable(TAtlasFeature.FormStructure);
  FBeat.Tick;
  Assert.AreEqual(1, FTicks);
  Assert.AreEqual(1, FRests);
end;

procedure TAtlasDesignerBeatTests.ErrorWhileRestingStaysInside;
begin
  FBeat.OnSwitchedOff :=
    procedure
    begin
      FailingRest;
    end;
  SwitchOff;
  FBeat.Tick;
  FBeat.Tick;
  Assert.AreEqual(2, FRests);
end;

procedure TAtlasDesignerBeatTests.WithoutHandlersNothingHappens;
begin
  FBeat.OnTick := nil;
  FBeat.OnSwitchedOff := nil;
  FBeat.Tick;
  SwitchOff;
  FBeat.Tick;
  Assert.AreEqual(0, FTicks + FRests);
end;

procedure TAtlasDesignerBeatTests.ErrorInTheTickStaysInside;
begin
  FBeat.OnTick :=
    procedure
    begin
      Inc(FTicks);
      raise EInvalidOpException.Create('kein Formular');
    end;
  FBeat.Tick;
  FBeat.Tick;
  Assert.AreEqual(2, FTicks);
  Assert.AreEqual(0, FRests);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasDesignerBeatTests);

end.
