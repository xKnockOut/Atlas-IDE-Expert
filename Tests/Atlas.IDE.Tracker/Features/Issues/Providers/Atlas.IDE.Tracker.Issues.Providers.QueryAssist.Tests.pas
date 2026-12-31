/// <summary>Tests der gemeinsamen Hilfe für Abfragen (#2438): Einstellung und Ende.</summary>
unit Atlas.IDE.Tracker.Issues.Providers.QueryAssist.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>TAtlasQueryAssistSource ohne Netz: Ein Anbieter wird nur gezählt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryAssistSourceTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>So oft wurde nach einem Anbieter gefragt.</summary>
    FAsked: Integer;
    /// <summary>issues.queryAssist auf AValue setzen.</summary>
    procedure Use(AValue: Boolean);
    /// <summary>Prüfling, der Fragen nach dem Anbieter zählt.</summary>
    function NewSource: IAtlasQueryAssistSource;
  public
    /// <summary>Einstellungen merken.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Alle Felder bekommen dieselbe Hilfe.</summary>
    [Test]
    procedure OffersOneAssist;
    /// <summary>Mit issues.queryAssist aus gibt es keine; nach dem Einschalten wieder dieselbe.</summary>
    [Test]
    procedure FollowsTheSetting;
    /// <summary>Nach Stop fragt die Hilfe niemanden mehr, auch wenn ein Feld sie noch hält.</summary>
    [Test]
    procedure StoppedAssistAsksNobody;
  end;

implementation

uses
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Providers.QueryAssist;

{ TAtlasQueryAssistSourceTests }

procedure TAtlasQueryAssistSourceTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  FAsked := 0;
end;

procedure TAtlasQueryAssistSourceTests.TearDown;
begin
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasQueryAssistSourceTests.Use(AValue: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  PutSetting(mSettings, 'IssuesQueryAssist', AValue);
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasQueryAssistSourceTests.NewSource: IAtlasQueryAssistSource;
var
  mHooks: TAtlasQueryAssistHooks;
begin
  mHooks := Default(TAtlasQueryAssistHooks);
  mHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Inc(FAsked);
      Result := nil;
    end;
  Result := TAtlasQueryAssistSource.Create(mHooks);
end;

procedure TAtlasQueryAssistSourceTests.OffersOneAssist;
var
  mSource: IAtlasQueryAssistSource;
begin
  Use(True);
  mSource := NewSource;
  Assert.IsTrue(mSource.Offered <> nil);
  Assert.IsTrue(mSource.Offered = mSource.Offered);
end;

procedure TAtlasQueryAssistSourceTests.FollowsTheSetting;
var
  mSource: IAtlasQueryAssistSource;
  mAssist: IAtlasQueryAssist;
begin
  Use(True);
  mSource := NewSource;
  mAssist := mSource.Offered;
  Use(False);
  Assert.IsTrue(mSource.Offered = nil);
  Use(True);
  Assert.IsTrue(mSource.Offered = mAssist);
end;

procedure TAtlasQueryAssistSourceTests.StoppedAssistAsksNobody;
var
  mSource: IAtlasQueryAssistSource;
  mAssist: IAtlasQueryAssist;
  mTarget: TAtlasTrackerTarget;
  mDone: TAtlasQueryAnswerProc;
begin
  mDone :=
    procedure(const AAnswer: TAtlasQueryAnswer)
    begin
    end;
  Use(True);
  mSource := NewSource;
  mAssist := mSource.Offered;
  mTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cGitHub, 'https://github.com', 'firma/kasse', '');
  mAssist.Ask(mTarget, 'is:', 3, mDone);
  Assert.AreEqual(1, FAsked, 'vor Stop');
  mSource.Stop;
  mAssist.Ask(mTarget, 'is:open', 7, mDone);
  Assert.AreEqual(1, FAsked, 'nach Stop');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryAssistSourceTests);

end.
