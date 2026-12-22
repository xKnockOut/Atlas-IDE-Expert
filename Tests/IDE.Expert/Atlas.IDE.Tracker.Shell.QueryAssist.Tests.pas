/// <summary>Tests der Abfrage-Hilfe des Moduls Tracker (#2438): Einstellung, Zugang und Ziel, ohne Netz.</summary>
unit Atlas.IDE.Tracker.Shell.QueryAssist.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Connections,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.Settings.Access;

type
  /// <summary>Zugang ohne Anbieter; merkt sich, wonach gefragt wurde.</summary>
  TNamedAccess = class(TInterfacedObject, IAtlasTrackerAccess)
  public
    /// <summary>Gefragte Anbieter, je mit Semikolon.</summary>
    Names: string;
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

  /// <summary>Wann es die Hilfe gibt und bei welchem Tracker sie fragt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasTrackerShellQueryAssistTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Zugang des Tests.</summary>
    FAccess: TNamedAccess;
    /// <summary>Hält FAccess.</summary>
    FAccessRef: IAtlasTrackerAccess;
    /// <summary>issues.queryAssist auf AOn setzen.</summary>
    procedure UseSetting(AOn: Boolean);
    /// <summary>Verbindungen „Firma“ (YouTrack, deutsch) und „GitHub“.</summary>
    function TwoConnections: TArray<TAtlasTrackerConnection>;
  public
    /// <summary>Hilfe eingeschaltet, Zugang gesetzt.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Zugang und Einstellungen zurücknehmen.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ausgeschaltet gibt es keine Hilfe, wieder eingeschaltet dieselbe.</summary>
    [Test]
    procedure SettingTurnsItOff;
    /// <summary>Ohne Zugang (Modul abgemeldet) gibt es keine; die alte fragt niemanden mehr.</summary>
    [Test]
    procedure WithoutAccessThereIsNone;
    /// <summary>Gefragt wird beim Tracker der gewählten Verbindung in deren Sprache.</summary>
    [Test]
    procedure TargetFollowsTheConnection;
    /// <summary>„(alle)“ nimmt die erste Verbindung; ohne Verbindung oder bei einer fehlenden gibt es kein Ziel.
    /// </summary>
    [Test]
    procedure TargetNeedsAConnection;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Shell.QueryAssist,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Tests.FixedSettings;

{ TNamedAccess }

function TNamedAccess.Providers: TArray<IAtlasTrackerProvider>;
begin
  Result := nil;
end;

function TNamedAccess.Provider(const AName: string): IAtlasTrackerProvider;
begin
  Names := Names + AName + ';';
  Result := nil;
end;

function TNamedAccess.HasToken(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := False;
end;

function TNamedAccess.EnterToken(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := False;
end;

function TNamedAccess.RemoveToken(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := False;
end;

function TNamedAccess.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
end;

{ TAtlasTrackerShellQueryAssistTests }

procedure TAtlasTrackerShellQueryAssistTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  UseSetting(True);
  FAccess := TNamedAccess.Create;
  FAccessRef := FAccess;
  TAtlasTrackerShellQueryAssist.UseAccess(FAccessRef);
end;

procedure TAtlasTrackerShellQueryAssistTests.TearDown;
begin
  TAtlasTrackerShellQueryAssist.UseAccess(nil);
  FAccess := nil;
  FAccessRef := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasTrackerShellQueryAssistTests.UseSetting(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesQueryAssist := AOn;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasTrackerShellQueryAssistTests.TwoConnections: TArray<TAtlasTrackerConnection>;
begin
  Result := [TAtlasTrackerConnection.Create('Firma', TAtlasTrackerTarget.cYouTrack, 'https://yt.local'),
    TAtlasTrackerConnection.Create('GitHub', TAtlasTrackerTarget.cGitHub, 'https://github.com')];
  Result[0].Language := 'de';
end;

procedure TAtlasTrackerShellQueryAssistTests.SettingTurnsItOff;
var
  mAssist: IAtlasQueryAssist;
begin
  mAssist := TAtlasTrackerShellQueryAssist.Current;
  Assert.IsNotNull(mAssist);
  UseSetting(False);
  Assert.IsNull(TAtlasTrackerShellQueryAssist.Current);
  UseSetting(True);
  Assert.AreSame(mAssist, TAtlasTrackerShellQueryAssist.Current, 'eine Hilfe für alle Felder');
end;

procedure TAtlasTrackerShellQueryAssistTests.WithoutAccessThereIsNone;
var
  mAssist: IAtlasQueryAssist;
  mTarget: TAtlasTrackerTarget;
  mDone: TAtlasQueryAnswerProc;
begin
  mDone :=
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
      FAccess.Names := FAccess.Names + 'Antwort;';
    end;
  mAssist := TAtlasTrackerShellQueryAssist.Current;
  Assert.IsTrue(TAtlasTrackerShellQueryAssist.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'Status: Of', 'GitHub', 'a/b'), mTarget));
  mAssist.Ask(mTarget, 'Status: Of', 2, mDone);
  Assert.AreEqual('github;', FAccess.Names, 'fragt über den Zugang');
  TAtlasTrackerShellQueryAssist.UseAccess(nil);
  Assert.IsNull(TAtlasTrackerShellQueryAssist.Current);
  mAssist.Ask(mTarget, 'Status: Off', 2, mDone);
  Assert.AreEqual('github;', FAccess.Names, 'nach dem Abmelden still');
end;

procedure TAtlasTrackerShellQueryAssistTests.TargetFollowsTheConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasTrackerShellQueryAssist.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'firma', 'ATL'), mTarget));
  Assert.AreEqual(TAtlasTrackerTarget.cYouTrack, mTarget.Provider);
  Assert.AreEqual('https://yt.local', mTarget.Url);
  Assert.AreEqual('ATL', mTarget.Project);
  Assert.AreEqual('de', mTarget.Language);
  Assert.IsTrue(TAtlasTrackerShellQueryAssist.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'GitHub', 'a/b'), mTarget));
  Assert.AreEqual(TAtlasTrackerTarget.cGitHub, mTarget.Provider);
end;

procedure TAtlasTrackerShellQueryAssistTests.TargetNeedsAConnection;
var
  mTarget: TAtlasTrackerTarget;
begin
  Assert.IsTrue(TAtlasTrackerShellQueryAssist.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', '', ''), mTarget));
  Assert.AreEqual('https://yt.local', mTarget.Url, '„(alle)“');
  Assert.IsFalse(TAtlasTrackerShellQueryAssist.TargetOf(TwoConnections,
    TAtlasTrackerQuery.Create('A', 'x', 'Alt', ''), mTarget), 'gibt es nicht mehr');
  Assert.IsFalse(TAtlasTrackerShellQueryAssist.TargetOf(nil,
    TAtlasTrackerQuery.Create('A', 'x', '', ''), mTarget), 'keine Verbindung');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerShellQueryAssistTests);

end.
