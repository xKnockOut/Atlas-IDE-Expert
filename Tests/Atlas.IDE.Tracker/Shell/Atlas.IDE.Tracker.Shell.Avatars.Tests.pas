/// <summary>Tests der Verdrahtung der Bilder von Personen (#2455): folgt issues.avatars, lädt über den Zugang des
/// Moduls und hört beim Anhalten auf.</summary>
unit Atlas.IDE.Tracker.Shell.Avatars.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.AvatarLoad.TestSupport;

type
  /// <summary>Tests von TAtlasTrackerShellAvatars mit nachgestelltem Netz und ohne Ordner.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerShellAvatarsTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Netz im Test.</summary>
    FNet: TFakeAvatarNet;
    /// <summary>Hält FNet.</summary>
    FNetRef: IInterface;
    /// <summary>Eingetragene Tracker.</summary>
    FTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Eingetragene Tracker, wie sie Shell.Parts liefert.</summary>
    function Targets: TArray<TAtlasTrackerTarget>;
    /// <summary>issues.avatars auf AEnabled stellen, ohne es zu melden.</summary>
    procedure UseSetting(AEnabled: Boolean);
    /// <summary>issues.avatars auf AEnabled stellen und melden.</summary>
    procedure Switch(AEnabled: Boolean);
    /// <summary>Anfrage nach cAnna, die der Server mit 401 ablehnt; danach antwortet er richtig, die Adresse ruht.
    /// </summary>
    procedure RejectOnce;
  public
    /// <summary>Einstellung an, ein Tracker mit Token, Teil gestartet.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Teil anhalten, Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Einstellung beim Start aus: keine Bilder, der Teil läuft trotzdem.</summary>
    [Test]
    procedure OffAtStartMeansNoSource;
    /// <summary>Aus- und wieder einschalten wirkt sofort; ohne Änderung bleibt der Speicher derselbe.</summary>
    [Test]
    procedure FollowsSetting;
    /// <summary>Das Bild kommt über den Zugang des Moduls in den Zeichner.</summary>
    [Test]
    procedure LoadsThroughAccess;
    /// <summary>Nach dem Anhalten: keine Bilder, keine Anfrage, und geänderte Einstellungen starten nichts.</summary>
    [Test]
    procedure StoppedStaysSilent;
    /// <summary>Ausgeschaltet geht auch über einen festgehaltenen Speicher nichts mehr ins Netz.</summary>
    [Test]
    procedure SwitchedOffLoadsNothing;
    /// <summary>Nach geänderten Einstellungen gilt ein gelöschter Tracker nicht weiter.</summary>
    [Test]
    procedure RemovedTrackerIsForgotten;
    /// <summary>Neues Token: Was ohne gültiges Token scheiterte, lädt gleich, nicht erst nach einer Stunde.
    /// </summary>
    [Test]
    procedure NewTokenLoadsAgain;
    /// <summary>Geänderte Einstellungen: Vergeblich Versuchtes lädt gleich wieder.</summary>
    [Test]
    procedure ChangedSettingsLoadAgain;
    /// <summary>Ein neues Token bei angehaltenem Teil bzw. ausgeschalteten Bildern: nichts.</summary>
    [Test]
    procedure NewTokenWithoutServiceIsHarmless;
    /// <summary>Themenwechsel: der Teil hört nur, solange Bilder an sind.</summary>
    [Test]
    procedure ThemeChangeIsHarmless;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Diagnostics,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Vcl.Theme.Service,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Avatars,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars,
  Atlas.IDE.Tracker.Shell.Avatars,
  Atlas.IDE.Tracker.Shell.Environment;

const
  cServer = 'https://firma.youtrack.cloud';
  cAnna = 'https://firma.youtrack.cloud/hub/anna.png';
  cBen = 'https://firma.youtrack.cloud/hub/ben.png';
  /// <summary>So lange darf der Hintergrund brauchen.</summary>
  cWaitMs = 5000;
  /// <summary>So lange wartet ein Test, in dem nichts kommen darf.</summary>
  cQuietMs = 50;

/// <summary>Fragt ASource nach AUrl, bis das Bild da ist; False nach AWaitMs.</summary>
function Arrives(const ASource: IAtlasAvatars; const AUrl: string; AWaitMs: Integer): Boolean;
var
  mWatch: TStopwatch;
  mData: TBytes;
begin
  mWatch := TStopwatch.StartNew;
  Result := ASource.TryGet(AUrl, mData);
  while not Result and (mWatch.ElapsedMilliseconds < AWaitMs) do
  begin
    CheckSynchronize(10);
    Result := ASource.TryGet(AUrl, mData);
  end;
end;

{ TAtlasTrackerShellAvatarsTests }

function TAtlasTrackerShellAvatarsTests.Targets: TArray<TAtlasTrackerTarget>;
begin
  Result := FTargets;
end;

procedure TAtlasTrackerShellAvatarsTests.UseSetting(AEnabled: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesAvatars', AEnabled);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasTrackerShellAvatarsTests.Switch(AEnabled: Boolean);
begin
  UseSetting(AEnabled);
  TAtlasTrackerShellAvatars.ApplySettings;
end;

procedure TAtlasTrackerShellAvatarsTests.Setup;
begin
  FSettings := TAtlasSettings.Source;
  UseSetting(True);
  FNet := TFakeAvatarNet.Create(TArray<string>.Create(cServer), TFakeAvatarNet.Png);
  FNetRef := FNet as IInterface;
  FTargets := TArray<TAtlasTrackerTarget>.Create(
    TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, 'ATL', ''));
  // Wie die Composition: erst die Umgebung, aus der der Speicher seinen Dateizugriff nimmt.
  TAtlasTrackerShellEnvironment.Install;
  TAtlasTrackerShellAvatars.UseAccess(TFakeAvatarNet.AccessTo(FNet));
  TAtlasTrackerShellAvatars.Start(Targets, '');
end;

procedure TAtlasTrackerShellAvatarsTests.TearDown;
begin
  TAtlasTrackerShellAvatars.Stop;
  TAtlasTrackerShellAvatars.UseAccess(nil);
  TAtlasTrackerShellEnvironment.Uninstall;
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  FNet := nil;
  FNetRef := nil;
  FTargets := nil;
end;

procedure TAtlasTrackerShellAvatarsTests.OffAtStartMeansNoSource;
begin
  TAtlasTrackerShellAvatars.Stop;
  UseSetting(False);
  TAtlasTrackerShellAvatars.Start(Targets, '');
  Assert.IsTrue(TAtlasTrackerShellAvatars.Started, 'der Teil wartet auf die Einstellung');
  Assert.IsTrue(TAtlasAvatarPainter.Source = nil, 'keine Bilder');
  Assert.IsFalse(TAtlasAvatarPainter.Enabled);
end;

procedure TAtlasTrackerShellAvatarsTests.FollowsSetting;
var
  mFirst: IAtlasAvatars;
begin
  mFirst := TAtlasAvatarPainter.Source;
  Assert.IsTrue(mFirst <> nil, 'an');
  Switch(True);
  Assert.AreSame(mFirst, TAtlasAvatarPainter.Source, 'derselbe Speicher');
  Switch(False);
  Assert.IsTrue(TAtlasAvatarPainter.Source = nil, 'aus');
  Assert.IsTrue(TAtlasTrackerShellAvatars.Started);
  Switch(True);
  Assert.IsTrue(TAtlasAvatarPainter.Source <> nil, 'wieder an');
end;

procedure TAtlasTrackerShellAvatarsTests.LoadsThroughAccess;
begin
  Assert.IsTrue(Arrives(TAtlasAvatarPainter.Source, cAnna, cWaitMs));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log);
end;

procedure TAtlasTrackerShellAvatarsTests.StoppedStaysSilent;
var
  mOld: IAtlasAvatars;
begin
  mOld := TAtlasAvatarPainter.Source;
  Assert.IsTrue(Arrives(mOld, cAnna, cWaitMs));
  TAtlasTrackerShellAvatars.Stop;
  Assert.IsFalse(TAtlasTrackerShellAvatars.Started);
  Assert.IsTrue(TAtlasAvatarPainter.Source = nil);
  Assert.IsFalse(Arrives(mOld, cBen, cQuietMs));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log, 'keine Anfrage nach dem Anhalten');
  Switch(True);
  Assert.IsTrue(TAtlasAvatarPainter.Source = nil, 'angehalten bleibt angehalten');
end;

procedure TAtlasTrackerShellAvatarsTests.SwitchedOffLoadsNothing;
var
  mOld: IAtlasAvatars;
begin
  mOld := TAtlasAvatarPainter.Source;
  Switch(False);
  Assert.IsFalse(Arrives(mOld, cAnna, cQuietMs));
  Assert.AreEqual('', FNet.Log);
end;

procedure TAtlasTrackerShellAvatarsTests.RemovedTrackerIsForgotten;
begin
  Assert.IsTrue(Arrives(TAtlasAvatarPainter.Source, cAnna, cWaitMs));
  FTargets := nil;
  Switch(True);
  Assert.IsFalse(Arrives(TAtlasAvatarPainter.Source, cBen, cQuietMs));
  Assert.AreEqual(TFakeAvatarNet.cSigned + cAnna, FNet.Log);
end;

procedure TAtlasTrackerShellAvatarsTests.RejectOnce;
const
  cRejected = 401;
begin
  FNet.Status := cRejected;
  Assert.IsFalse(Arrives(TAtlasAvatarPainter.Source, cAnna, cQuietMs));
  FNet.Status := TAtlasHttpStatus.cOk;
  Assert.IsFalse(Arrives(TAtlasAvatarPainter.Source, cAnna, cQuietMs), 'ruht');
end;

procedure TAtlasTrackerShellAvatarsTests.NewTokenLoadsAgain;
begin
  RejectOnce;
  TAtlasTrackerShellAvatars.TokenChanged;
  Assert.IsTrue(Arrives(TAtlasAvatarPainter.Source, cAnna, cWaitMs));
end;

procedure TAtlasTrackerShellAvatarsTests.ChangedSettingsLoadAgain;
begin
  RejectOnce;
  Switch(True);
  Assert.IsTrue(Arrives(TAtlasAvatarPainter.Source, cAnna, cWaitMs));
end;

procedure TAtlasTrackerShellAvatarsTests.NewTokenWithoutServiceIsHarmless;
begin
  Switch(False);
  TAtlasTrackerShellAvatars.TokenChanged;
  TAtlasTrackerShellAvatars.Stop;
  TAtlasTrackerShellAvatars.TokenChanged;
  Assert.IsTrue(TAtlasAvatarPainter.Source = nil);
end;

procedure TAtlasTrackerShellAvatarsTests.ThemeChangeIsHarmless;
begin
  TAtlasUiTheme.Changed;
  Assert.IsTrue(TAtlasAvatarPainter.Enabled, 'die Bilder bleiben an');
  TAtlasTrackerShellAvatars.Stop;
  TAtlasUiTheme.Changed;
  Assert.IsFalse(TAtlasAvatarPainter.Enabled);
end;

end.
