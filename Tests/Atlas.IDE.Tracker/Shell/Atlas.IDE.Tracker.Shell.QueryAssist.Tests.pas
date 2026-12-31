/// <summary>Tests der Abfrage-Hilfe des Moduls Tracker (#2438): Einstellung und Zugang, ohne Netz.</summary>
unit Atlas.IDE.Tracker.Shell.QueryAssist.Tests;

interface

uses
  DUnitX.TestFramework,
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

  /// <summary>Wann es die Hilfe gibt.</summary>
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
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport,
  Atlas.IDE.Tracker.Shell.QueryAssist;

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
  UseQueryAssist(True);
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

procedure TAtlasTrackerShellQueryAssistTests.SettingTurnsItOff;
var
  mAssist: IAtlasQueryAssist;
begin
  mAssist := TAtlasTrackerShellQueryAssist.Current;
  Assert.IsNotNull(mAssist);
  UseQueryAssist(False);
  Assert.IsNull(TAtlasTrackerShellQueryAssist.Current);
  UseQueryAssist(True);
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
  mTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'a/b', 'Status: Of');
  mAssist.Ask(mTarget, 'Status: Of', 2, mDone);
  Assert.AreEqual('github;', FAccess.Names, 'fragt über den Zugang');
  TAtlasTrackerShellQueryAssist.UseAccess(nil);
  Assert.IsNull(TAtlasTrackerShellQueryAssist.Current);
  mAssist.Ask(mTarget, 'Status: Off', 2, mDone);
  Assert.AreEqual('github;', FAccess.Names, 'nach dem Abmelden still');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasTrackerShellQueryAssistTests);

end.
