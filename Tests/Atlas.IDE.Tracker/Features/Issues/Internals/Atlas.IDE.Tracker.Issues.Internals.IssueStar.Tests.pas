/// <summary>Tests des Sterns im Fenster „Atlas-Issue“ (Atlas.IDE.Tracker.Issues.Internals.IssueStar).</summary>
/// <remarks>Fenster und Dienst sind Ersatz im Speicher; der Kontext ist echt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueStar.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Stars,
  Atlas.IDE.Tracker.Issues.Internals.IdeStars,
  Atlas.IDE.Tracker.Issues.Internals.IssueStar,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Tests von TAtlasIdeIssueStar.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueStarTests = class
  private
    /// <summary>Besitzer der Teile; die Antworten halten ihn.</summary>
    FOwner: TInterfacedObject;
    /// <summary>Hält FOwner.</summary>
    FOwnerRef: IInterface;
    /// <summary>Einstellungen vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    /// <summary>Stand, den der Dienst nennt.</summary>
    FState: TAtlasTrackerStarState;
    /// <summary>Letzte Frage an den Dienst.</summary>
    FAsked: TAtlasTrackerStarAsk;
    /// <summary>Kennungen, die umgeschaltet werden sollten, mit „|“ getrennt.</summary>
    FToggled: string;
    /// <summary>Antwort des laufenden Umschaltens.</summary>
    FDone: TAtlasTrackerSendDone;
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FStar: TAtlasIdeIssueStar;
    /// <summary>Inhalt des Fensters.</summary>
    FView: TFakeIssueView;
    /// <summary>Hält FView.</summary>
    FKeep: IAtlasIssueView;
    /// <summary>Zeigt AKey bei YouTrack, geladen um AFetched, wie nach dem Laden.</summary>
    procedure ShowIssue(const AKey: string; AFetched: TDateTime);
    /// <summary>Zeigt ADetails wie nach dem Laden.</summary>
    procedure ShowDetails(const ADetails: TAtlasTrackerDetails);
  public
    /// <summary>Offenes Fenster, der Tracker kennt den Stern.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Beim Zeigen fragt es den Dienst nach dem Issue mit Stern und Stand und gibt die Antwort
    /// weiter.</summary>
    [Test]
    procedure ShowsTheStateOfTheIssue;
    /// <summary>Nach einer eigenen Änderung am Issue fragt es weiter mit dem Alter des Sterns.</summary>
    [Test]
    procedure AsksWithTheAgeOfTheStar;
    /// <summary>Nach dem Umschalten (auch aus der Liste) zeigt Update den neuen Stand; ohne Issue geschieht nichts.
    /// </summary>
    [Test]
    procedure UpdateFollowsTheService;
    /// <summary>Der Knopf schaltet das gezeigte Issue um, auch wenn schon ein anderes lädt.</summary>
    [Test]
    procedure TogglesTheShownIssue;
    /// <summary>Scheitert das Umschalten, steht der Grund über dem Inhalt; gelingt es, sagt es der Knopf.</summary>
    [Test]
    procedure ErrorsAreShown;
    /// <summary>Nach dem Abmelden kommt keine Antwort mehr an, und der Knopf tut nichts.</summary>
    [Test]
    procedure SilentAfterStop;
    /// <summary>Ohne Dienst fehlt der Knopf.</summary>
    [Test]
    procedure WithoutServiceNoButton;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

/// <summary>Zugänge zum Dienst, den ATests spielt; eigene Routine, damit nur ATests gefangen wird.</summary>
function HooksOf(ATests: TAtlasIdeIssueStarTests): TAtlasIssueStarHooks;
begin
  Result.State :=
    function(AAsk: TAtlasTrackerStarAsk): TAtlasTrackerStarState
    begin
      ATests.FAsked := AAsk;
      Result := ATests.FState;
    end;
  Result.Toggle :=
    procedure(AAsk: TAtlasTrackerStarAsk; ADone: TAtlasTrackerSendDone)
    begin
      ATests.FToggled := ATests.FToggled + AAsk.Key + '|';
      ATests.FDone := ADone;
    end;
end;

{ TAtlasIdeIssueStarTests }

procedure TAtlasIdeIssueStarTests.Setup;
begin
  FSettings := TAtlasSettings.Source;
  TAtlasSettings.Use(TTestSettings.Fixed(TAtlasPluginSettings.Defaults));
  FState := Default(TAtlasTrackerStarState);
  FState.Available := True;
  FAsked := Default(TAtlasTrackerStarAsk);
  FToggled := '';
  FView := TFakeIssueView.Create;
  FKeep := FView;
  UseIssueView(FKeep);
  FOwner := TInterfacedObject.Create;
  FOwnerRef := FOwner;
  FContext := TAtlasIdeIssueContext.Create(FOwner,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end, nil, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FStar := TAtlasIdeIssueStar.Create(FContext, HooksOf(Self));
end;

procedure TAtlasIdeIssueStarTests.TearDown;
begin
  FDone := nil;
  FreeAndNil(FStar);
  FreeAndNil(FContext);
  FOwner := nil;
  FOwnerRef := nil;
  FView := nil;
  FKeep := nil;
  FToggled := '';
  FState := Default(TAtlasTrackerStarState);
  FAsked := Default(TAtlasTrackerStarAsk);
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeIssueStarTests.ShowIssue(const AKey: string; AFetched: TDateTime);
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := AKey;
  mDetails.Author := 'anna';
  mDetails.Star := TAtlasTrackerStar.Starred;
  mDetails.Fetched := AFetched;
  ShowDetails(mDetails);
end;

procedure TAtlasIdeIssueStarTests.ShowDetails(const ADetails: TAtlasTrackerDetails);
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  mEntry := TAtlasIssueHistoryEntry.Create(YouTrackTarget, ADetails.Key);
  FContext.Select(mEntry);
  FContext.Shown := mEntry;
  FStar.Apply(FKeep, ADetails);
  FKeep.ShowDetails(ADetails, 0, '', False);
end;

procedure TAtlasIdeIssueStarTests.ShowsTheStateOfTheIssue;
begin
  FState.Starred := True;
  FState.Lock := 'Kein Recht';
  ShowIssue('ATL-12', 45000);
  Assert.AreEqual('ATL-12', FAsked.Key);
  Assert.AreEqual('anna', FAsked.Author);
  Assert.AreEqual(YouTrackTarget.Key, FAsked.Target.Key);
  Assert.IsTrue(FAsked.Star = TAtlasTrackerStar.Starred, 'Stern aus der Antwort');
  Assert.AreEqual(Double(45000), Double(FAsked.Fetched), 0.0001);
  Assert.IsTrue(FKeep.State.Star.Available and FKeep.State.Star.Starred);
  Assert.AreEqual('Kein Recht', FKeep.State.Star.Lock);
end;

procedure TAtlasIdeIssueStarTests.AsksWithTheAgeOfTheStar;
var
  mDetails: TAtlasTrackerDetails;
begin
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-12';
  mDetails.Fetched := 45000;
  mDetails.Edited(45001);
  ShowDetails(mDetails);
  Assert.AreEqual(Double(45000), Double(FAsked.Fetched), 0.0001);
end;

procedure TAtlasIdeIssueStarTests.UpdateFollowsTheService;
begin
  FStar.Update;
  Assert.AreEqual('', FAsked.Key, 'ohne Issue nichts zu fragen');
  ShowIssue('ATL-12', 45000);
  Assert.IsFalse(FKeep.State.Star.Starred);
  FState.Starred := True;
  FState.Busy := True;
  FStar.Update;
  Assert.IsTrue(FKeep.State.Star.Starred and FKeep.State.Star.Busy);
  Assert.AreEqual(Double(45000), Double(FAsked.Fetched), 0.0001);
end;

procedure TAtlasIdeIssueStarTests.TogglesTheShownIssue;
begin
  FStar.Toggle;
  Assert.AreEqual('', FToggled, 'ohne Issue');
  ShowIssue('ATL-12', 45000);
  FContext.Select(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'ATL-13'));
  FStar.Toggle;
  Assert.AreEqual('ATL-12|', FToggled);
end;

procedure TAtlasIdeIssueStarTests.ErrorsAreShown;
begin
  ShowIssue('ATL-12', 45000);
  FStar.Toggle;
  FDone(TAtlasTrackerWriteResult.Ok);
  Assert.AreEqual('', string.Join('|', FView.Notices), 'gelungen');
  FStar.Toggle;
  FDone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotFound, 404, ''));
  Assert.Contains(string.Join('|', FView.Notices), 'ATL-12');
end;

procedure TAtlasIdeIssueStarTests.SilentAfterStop;
begin
  ShowIssue('ATL-12', 45000);
  FStar.Toggle;
  FContext.Stop;
  FStar.Stop;
  FDone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, ''));
  Assert.AreEqual('', string.Join('|', FView.Notices));
  FToggled := '';
  FStar.Toggle;
  Assert.AreEqual('', FToggled);
end;

procedure TAtlasIdeIssueStarTests.WithoutServiceNoButton;
var
  mStar: TAtlasIdeIssueStar;
begin
  ShowIssue('ATL-12', 45000);
  Assert.IsTrue(FKeep.State.Star.Available);
  mStar := TAtlasIdeIssueStar.Create(FContext, Default(TAtlasIssueStarHooks));
  try
    mStar.Update;
    mStar.Toggle;
  finally
    mStar.Free;
  end;
  Assert.IsFalse(FKeep.State.Star.Available);
  Assert.AreEqual('', FToggled);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueStarTests);

end.
