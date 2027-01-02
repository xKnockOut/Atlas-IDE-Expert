/// <summary>Hänger-Sicherung (#4009) mit gefälschter Uhr und gefälschtem Wächter: Zählung, Zeitfenster, Stufen und
/// Rückkehr.</summary>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuard.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Hangs,
  Atlas.Plugin.Localization.Language,
  Atlas.IDE.Base.Foundation.Throttle,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict,
  Atlas.IDE.Base.Core.Diagnostics.HangGuard;

type
  [TestFixture]
  TAtlasHangGuardTests = class
  private
    FFolder: string;
    FOldFolder: string;
    FLanguage: TAtlasLanguage;
    FGuard: TAtlasHangGuard;
    FThrottle: IAtlasThrottle;
    FVerdicts: TArray<TAtlasHangVerdict>;
    FEnabled: Boolean;
    FNow: TDateTime;
    /// <summary>Zugang der Sicherung: Einstellungen aus den Feldern, Bremse nur für die Designer-Leiste.</summary>
    function Host: TAtlasHangGuardHost;
    /// <summary>Hänger des Wächters zur Zeit FNow in AFeature mit ADurationMs.</summary>
    function Sample(AFeature: TAtlasFeature; ADurationMs: Int64): TAtlasHang;
    /// <summary>Der Wächter meldet einen Hänger in AFeature; danach vergeht eine Minute.</summary>
    procedure Hang(AFeature: TAtlasFeature; ADurationMs: Int64);
    /// <summary>Letztes Urteil; es muss eines geben.</summary>
    function Last: TAtlasHangVerdict;
    /// <summary>AMinutes vergehen.</summary>
    procedure Pass(AMinutes: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure FirstAndSecondHangBrake;
    [Test]
    procedure ThirdHangSwitchesOff;
    /// <summary>Nach dem Abschalten läuft die Funktion, wieder eingeschaltet, im normalen Takt.</summary>
    [Test]
    procedure SwitchingOffEndsTheBrake;
    [Test]
    procedure WithoutThrottleOnlyTheThirdHangActs;
    [Test]
    procedure HangsBelowTheThresholdDoNotCount;
    [Test]
    procedure HangsOlderThanTenMinutesDoNotCount;
    /// <summary>Genau zehn Minuten alt zählt nicht mehr, eine Sekunde weniger schon.</summary>
    [Test]
    procedure WindowEndsAfterExactlyTenMinutes;
    [Test]
    procedure EachFeatureCountsForItself;
    /// <summary>Ohne laufende Funktion (Arbeit der IDE, modaler Dialog, fremder Code) geschieht nichts, auch wenn
    /// eine Aktion oder ein Atlas-Rahmen im Stapel steht.</summary>
    [Test]
    procedure HangsWithoutFeatureNeverCount;
    /// <summary>Gegen die Schwelle zählt der Anteil der Funktion, nicht die Dauer des ganzen Hängers.</summary>
    [Test]
    procedure OnlyTheShareOfTheFeatureCounts;
    [Test]
    procedure SwitchedOffSettingCountsNothing;
    [Test]
    procedure ReleaseRestoresThePaceAndTheCount;
    [Test]
    procedure ReleaseAllRestoresEveryFeature;
    /// <summary>Über das Menü statt über die Benachrichtigung wieder eingeschaltet: Die Zählung beginnt neu.</summary>
    [Test]
    procedure EnabledElsewhereStartsOver;
    /// <summary>Die Bremse bleibt nach Ablauf des Zeitfensters; ein neuer erster Hänger lockert sie nicht.</summary>
    [Test]
    procedure LateHangDoesNotLoosenTheBrake;
    /// <summary>Braked nennt nur Funktionen mit verlängertem Takt, keine bloß gezählten oder abgeschalteten.</summary>
    [Test]
    procedure BrakedNamesSlowedFeaturesOnly;
    /// <summary>Langsame Befehle des Benutzers schalten ihre Sammelfunktion nicht ab und zählen auch nicht mit, wenn
    /// sie danach ohne Befehl hängt (#4345).</summary>
    [Test]
    procedure CommandHangsHaveNoConsequence;
    /// <summary>Ein neu angemeldetes Modul bringt eine frische Bremse mit: Die gemerkte Stufe gilt auch für sie.
    /// </summary>
    [Test]
    procedure NewThrottleTakesTheLevel;
    [Test]
    procedure VerdictCarriesDurationsPaceAndStacks;
    [Test]
    procedure LogHasOneLinePerHang;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Diagnostics.Throttle;

const
  cTickMs = 200;
  cThresholdMs = 500;
  cHangMs = 640;
  cWindowMinutes = 10;

{ TAtlasHangGuardTests }

procedure TAtlasHangGuardTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasHangGuard' + TGUID.NewGuid.ToString);
  FOldFolder := TAtlasGuard.RotatingLog.Folder;
  TAtlasGuard.RotatingLog.Folder := FFolder;
  TAtlasGuard.EnableAll;
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FThrottle := TAtlasTickThrottle.Create(TAtlasFeature.DesignerBar, cTickMs);
  FVerdicts := nil;
  FEnabled := True;
  FNow := EncodeDate(2026, 12, 22) + EncodeTime(14, 0, 0, 0);
  FGuard := TAtlasHangGuard.Create(Host);
end;

procedure TAtlasHangGuardTests.TearDown;
begin
  FreeAndNil(FGuard);
  FThrottle := nil;
  FVerdicts := nil;
  TAtlasTextLanguage.Current := FLanguage;
  TAtlasGuard.EnableAll;
  TAtlasGuard.RotatingLog.Folder := FOldFolder;
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FOldFolder := '';
end;

function TAtlasHangGuardTests.Host: TAtlasHangGuardHost;
begin
  Result := Default(TAtlasHangGuardHost);
  Result.Enabled :=
    function: Boolean
    begin
      Result := FEnabled;
    end;
  Result.ThresholdMs :=
    function: Integer
    begin
      Result := cThresholdMs;
    end;
  Result.Throttle :=
    function(AFeature: TAtlasFeature): IAtlasThrottle
    begin
      Result := nil;
      if (FThrottle <> nil) and (FThrottle.Feature = AFeature) then
      begin
        Result := FThrottle;
      end;
    end;
  Result.Judged :=
    procedure(const AVerdict: TAtlasHangVerdict)
    begin
      SetLength(FVerdicts, Length(FVerdicts) + 1);
      FVerdicts[High(FVerdicts)] := AVerdict;
    end;
end;

function TAtlasHangGuardTests.Sample(AFeature: TAtlasFeature; ADurationMs: Int64): TAtlasHang;
begin
  Result := Default(TAtlasHang);
  Result.DurationMs := ADurationMs;
  Result.At := FNow;
  Result.HasFeature := True;
  Result.Feature := AFeature;
  Result.FeatureMs := ADurationMs;
end;

procedure TAtlasHangGuardTests.Pass(AMinutes: Integer);
begin
  FNow := IncMinute(FNow, AMinutes);
end;

procedure TAtlasHangGuardTests.Hang(AFeature: TAtlasFeature; ADurationMs: Int64);
begin
  FGuard.Hang(Sample(AFeature, ADurationMs), 'Stapel ' + IntToStr(ADurationMs));
  Pass(1);
end;

function TAtlasHangGuardTests.Last: TAtlasHangVerdict;
begin
  Assert.IsTrue(FVerdicts <> nil, 'kein Urteil');
  Result := FVerdicts[High(FVerdicts)];
end;

procedure TAtlasHangGuardTests.FirstAndSecondHangBrake;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Braked, Last.Stage);
  Assert.AreEqual(400, FThrottle.Stretched(cTickMs));
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Braked, Last.Stage);
  Assert.AreEqual(800, FThrottle.Stretched(cTickMs));
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar));
end;

procedure TAtlasHangGuardTests.ThirdHangSwitchesOff;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.SwitchedOff, Last.Stage);
  Assert.IsTrue(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar));
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.FormStructure), 'nur diese Funktion');
  // Ein Hänger, der noch in der abgeschalteten Funktion begann, ändert nichts mehr.
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(3, Integer(Length(FVerdicts)));
end;

procedure TAtlasHangGuardTests.SwitchingOffEndsTheBrake;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs));
end;

procedure TAtlasHangGuardTests.WithoutThrottleOnlyTheThirdHangActs;
begin
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Counted, Last.Stage);
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Counted, Last.Stage);
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.Outline));
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.SwitchedOff, Last.Stage);
  Assert.IsTrue(TAtlasGuard.Disabled(TAtlasFeature.Outline));
end;

procedure TAtlasHangGuardTests.BrakedNamesSlowedFeaturesOnly;
begin
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.IsTrue(FGuard.Braked = [], 'nur gezählt');
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.IsTrue(FGuard.Braked = [TAtlasFeature.DesignerBar]);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.IsTrue(FGuard.Braked = [], 'abgeschaltet');
end;

procedure TAtlasHangGuardTests.HangsBelowTheThresholdDoNotCount;
begin
  Hang(TAtlasFeature.DesignerBar, cThresholdMs - 1);
  Assert.IsTrue(FVerdicts = nil);
  Hang(TAtlasFeature.DesignerBar, cThresholdMs);
  Assert.AreEqual(1, Last.Count);
end;

procedure TAtlasHangGuardTests.HangsOlderThanTenMinutesDoNotCount;
begin
  Hang(TAtlasFeature.Outline, cHangMs);
  Hang(TAtlasFeature.Outline, cHangMs);
  Pass(cWindowMinutes);
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual(1, Last.Count);
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.Outline));
end;

procedure TAtlasHangGuardTests.WindowEndsAfterExactlyTenMinutes;
var
  mStart: TDateTime;
begin
  mStart := FNow;
  Hang(TAtlasFeature.Outline, cHangMs);
  FNow := IncSecond(mStart, cWindowMinutes * SecsPerMin - 1);
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual(2, Last.Count);
  FNow := IncMinute(mStart, cWindowMinutes);
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual(2, Last.Count, 'der erste ist gerade aus dem Fenster gefallen');
end;

procedure TAtlasHangGuardTests.EachFeatureCountsForItself;
begin
  Hang(TAtlasFeature.Outline, cHangMs);
  Hang(TAtlasFeature.Outline, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(1, Last.Count);
  Assert.AreEqual(400, FThrottle.Stretched(cTickMs));
end;

procedure TAtlasHangGuardTests.OnlyTheShareOfTheFeatureCounts;
var
  mHang: TAtlasHang;
begin
  mHang := Sample(TAtlasFeature.DesignerBar, 8 * cHangMs);
  mHang.FeatureMs := 20;
  FGuard.Hang(mHang, '');
  Assert.IsTrue(FVerdicts = nil);
  mHang.FeatureMs := cHangMs;
  FGuard.Hang(mHang, '');
  Assert.AreEqual(1, Last.Count);
  Assert.AreEqual(Int64(cHangMs), Last.Durations[0]);
end;

procedure TAtlasHangGuardTests.HangsWithoutFeatureNeverCount;
var
  mHang: TAtlasHang;
  mIndex: Integer;
begin
  mHang := Sample(TAtlasFeature.DesignerBar, cHangMs);
  mHang.HasFeature := False;
  mHang.Activity := TAtlasGuard.FeatureName(TAtlasFeature.DesignerBar);
  mHang.AtlasFrame := 'Atlas.IDE.Designer370.bpl+1000';
  for mIndex := 1 to 5 do
  begin
    FGuard.Hang(mHang, '');
  end;
  Assert.IsTrue(FVerdicts = nil);
  Assert.IsTrue(TAtlasGuard.DisabledSet = []);
end;

procedure TAtlasHangGuardTests.SwitchedOffSettingCountsNothing;
begin
  FEnabled := False;
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.IsTrue(FVerdicts = nil);
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs));
end;

procedure TAtlasHangGuardTests.ReleaseRestoresThePaceAndTheCount;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  FGuard.Release(TAtlasFeature.DesignerBar);
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs));
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(1, Last.Count);
  Assert.AreEqual(400, FThrottle.Stretched(cTickMs));
end;

procedure TAtlasHangGuardTests.ReleaseAllRestoresEveryFeature;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.Outline, cHangMs);
  FGuard.ReleaseAll;
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs));
  Hang(TAtlasFeature.Outline, cHangMs);
  Assert.AreEqual(1, Last.Count);
end;

procedure TAtlasHangGuardTests.EnabledElsewhereStartsOver;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  TAtlasGuard.Enable(TAtlasFeature.DesignerBar);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(1, Last.Count);
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Braked, Last.Stage);
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar));
end;

procedure TAtlasHangGuardTests.LateHangDoesNotLoosenTheBrake;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Pass(cWindowMinutes);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(1, Last.Count);
  Assert.AreEqual(800, FThrottle.Stretched(cTickMs));
end;

procedure TAtlasHangGuardTests.VerdictCarriesDurationsPaceAndStacks;
var
  mAt: TDateTime;
begin
  Hang(TAtlasFeature.DesignerBar, 1400);
  mAt := FNow;
  Hang(TAtlasFeature.DesignerBar, 2100);
  Assert.AreEqual<TAtlasFeature>(TAtlasFeature.DesignerBar, Last.Feature);
  Assert.AreEqual(2, Integer(Length(Last.Durations)));
  Assert.AreEqual<Int64>(1400, Last.Durations[0]);
  Assert.AreEqual<Int64>(2100, Last.Durations[1]);
  Assert.IsTrue(SameDateTime(mAt, Last.At));
  Assert.AreEqual(200, Last.NormalMs);
  Assert.AreEqual(800, Last.SlowMs);
  Assert.AreEqual('Stapel 1400' + sLineBreak + sLineBreak + 'Stapel 2100', Last.Stacks);
end;

procedure TAtlasHangGuardTests.LogHasOneLinePerHang;
var
  mLines: TArray<string>;
begin
  Hang(TAtlasFeature.DesignerBar, 640);
  Hang(TAtlasFeature.DesignerBar, 1400);
  Hang(TAtlasFeature.DesignerBar, 2100);
  mLines := TFile.ReadAllLines(TAtlasGuard.RotatingLog.FileName, TEncoding.UTF8);
  Assert.AreEqual(3, Integer(Length(mLines)));
  Assert.EndsWith('Hänger-Sicherung: Designer-Leiste 1/3 (640 ms in 10 min) → gebremst, Takt 200 → 400 ms', mLines[0]);
  Assert.EndsWith('Hänger-Sicherung: Designer-Leiste 3/3 (640 ms, 1,4 s, 2,1 s in 10 min) → abgeschaltet', mLines[2]);
end;

procedure TAtlasHangGuardTests.CommandHangsHaveNoConsequence;
var
  mHang: TAtlasHang;
  mIndex: Integer;
  mLog: string;
begin
  mHang := Sample(TAtlasFeature.DesignerBar, cHangMs);
  mHang.Command := True;
  for mIndex := 1 to TAtlasHangVerdict.cLimit do
  begin
    FGuard.Hang(mHang, 'Stapel');
  end;
  Assert.AreEqual(3, Integer(Length(FVerdicts)));
  Assert.AreEqual<TAtlasHangStage>(TAtlasHangStage.Counted, Last.Stage);
  Assert.IsFalse(TAtlasGuard.Disabled(TAtlasFeature.DesignerBar));
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs), 'auch nicht gebremst');
  mLog := TFile.ReadAllLines(TAtlasGuard.RotatingLog.FileName, TEncoding.UTF8)[0];
  Assert.EndsWith('Hänger-Sicherung: Designer-Leiste (640 ms) in einem Befehl des Benutzers → nur gezählt', mLog);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Assert.AreEqual(1, Last.Count);
end;

procedure TAtlasHangGuardTests.NewThrottleTakesTheLevel;
begin
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  Hang(TAtlasFeature.DesignerBar, cHangMs);
  FThrottle := TAtlasTickThrottle.Create(TAtlasFeature.DesignerBar, cTickMs);
  FGuard.Reapply;
  Assert.AreEqual(800, FThrottle.Stretched(cTickMs));
  FGuard.Release(TAtlasFeature.DesignerBar);
  FThrottle := TAtlasTickThrottle.Create(TAtlasFeature.DesignerBar, cTickMs);
  FGuard.Reapply;
  Assert.AreEqual(cTickMs, FThrottle.Stretched(cTickMs), 'ohne Bremse der normale Takt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangGuardTests);

end.
