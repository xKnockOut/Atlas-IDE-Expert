/// <summary>Tests zum Anlegen und Verknüpfen aus dem Fenster „Atlas-Issue“
/// (Atlas.IDE.Tracker.Issues.Internals.IssueLinkWrites).
/// </summary>
/// <remarks>Fenster und Dialoge sind Ersatz im Speicher; Kontext und Anbieter sind echt. Jeder Auftrag fragt nach dem
/// Transport seines Trackers und endet ohne ihn sofort, wie ohne Token.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueLinkWrites.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueLinkWrites,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Tracker.Issues.ScriptedTracker.TestSupport;

type
  /// <summary>Tests von TAtlasIdeIssueLinkWrites.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueLinkWritesTests = class
  private
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FWrites: TAtlasIdeIssueLinkWrites;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Besitzer der Vorschau; hält sie in Rückrufen.</summary>
    FOwner: IInterface;
    /// <summary>Anbieter der Vorschau.</summary>
    FProvider: IAtlasTrackerProvider;
    /// <summary>Anmeldung am Tracker; nil = kein Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
    /// <summary>Kennung aus CheckBlocked; '-' = ohne Stand, '' = noch keine Antwort.</summary>
    FBlocked: string;
    /// <summary>Gefragte Dialoge und danach der Tracker des Auftrags, mit „|“ getrennt.</summary>
    FLog: string;
    /// <summary>Einträge seit dem letzten Aufruf.</summary>
    function TakeLog: string;
    /// <summary>YouTrack mit festen Antworten und Token; ATL-1 ist zu sehen.</summary>
    function UseTracker: TScriptedTracker;
    /// <summary>Wartet, bis neu geladen wurde oder das Fenster nach „Wird … gesendet“ den Grund zeigt; liefert
    /// die letzte Meldung.</summary>
    function AwaitNotice: string;
    /// <summary>CheckBlocked zu ATL-1; liefert FBlocked.</summary>
    function Blocked: string;
  public
    /// <summary>Offenes Fenster ohne Issue, die Dialoge bestätigen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt das Fenster zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Lädt schon ein Issue aus einem anderen Repository, gilt der Auftrag weiter dem gezeigten: Kennung und
    /// Repository gehören zusammen.</summary>
    [Test]
    procedure WritesAtTheShownIssue;
    /// <summary>Ohne gezeigtes Issue kein Dialog.</summary>
    [Test]
    procedure NothingWithoutAnIssue;
    /// <summary>Unteraufgabe angelegt: neu laden, die Meldung steht einmal bereit.</summary>
    [Test]
    procedure CreatedSubtaskReloads;
    /// <summary>Angelegt, aber nicht verknüpft; gar nicht angelegt; Ausnahme: jeweils der Grund.</summary>
    [Test]
    procedure FailedSubtaskNamesTheReason;
    /// <summary>Verknüpft bzw. nicht verknüpft.</summary>
    [Test]
    procedure LinkReportsTheResult;
    /// <summary>Endet die Vorschau vor der Antwort, geschieht nichts mehr.</summary>
    [Test]
    procedure StoppedPreviewIgnoresTheAnswer;
    /// <summary>Vor „Beginnen“: frischer Stand, sonst der letzte, sonst keiner.</summary>
    [Test]
    procedure BlockedUsesFreshThenCached;
    /// <summary>#4630: Wird inzwischen ein anderes Issue gezeigt, entfällt die Meldung.</summary>
    [Test]
    procedure NoticeBelongsToItsIssue;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.Tests.Wait,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

type
  /// <summary>Dialoge, die immer bestätigen und notieren, wonach sie gefragt wurden.</summary>
  TFakeLinkDialogs = class(TInterfacedObject, IAtlasLinkDialogs)
  private
    /// <summary>Test, der die Fragen notiert.</summary>
    FTests: TAtlasIdeIssueLinkWritesTests;
  public
    /// <summary>Dialoge für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueLinkWritesTests);
    /// <inheritdoc/>
    function Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
    /// <inheritdoc/>
    function LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm; out AKind: TAtlasTrackerLinkKind;
      out AOtherKey: string): Boolean;
    /// <inheritdoc/>
    function AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
    /// <inheritdoc/>
    function AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
      out ADontAsk: Boolean): TAtlasSprintAnswer;
  end;

{ TFakeLinkDialogs }

constructor TFakeLinkDialogs.Create(ATests: TAtlasIdeIssueLinkWritesTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakeLinkDialogs.Subtask(const AParentKey, AProject: string; out ATitle, ADescription: string): Boolean;
begin
  FTests.FLog := FTests.FLog + 'Unteraufgabe ' + AParentKey + ' in ' + AProject + '|';
  ATitle := 'Neu';
  ADescription := '';
  Result := True;
end;

function TFakeLinkDialogs.LinkIssue(const AKey: string; const AForm: TAtlasLinkKeyForm;
  out AKind: TAtlasTrackerLinkKind; out AOtherKey: string): Boolean;
begin
  FTests.FLog := FTests.FLog + 'Verknüpfen ' + AKey + ' wie ' + AForm.Example + '|';
  AKind := TAtlasTrackerLinkKind.DependsOn;
  AOtherKey := '#9';
  Result := True;
end;

function TFakeLinkDialogs.AskBlocked(const ABlockers: TArray<TAtlasTrackerLink>): TAtlasBlockedChoice;
begin
  Result := TAtlasBlockedChoice.Cancel;
end;

function TFakeLinkDialogs.AskSprint(const AKey, ATitle: string; const ASprint: TAtlasTrackerSprintRef;
  out ADontAsk: Boolean): TAtlasSprintAnswer;
begin
  ADontAsk := False;
  Result := TAtlasSprintAnswer.Cancel;
end;

{ TAtlasIdeIssueLinkWritesTests }

procedure TAtlasIdeIssueLinkWritesTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FLog := '';
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FOwner := TInterfacedObject.Create;
  FProvider := TAtlasGitHubTracker.Create;
  FTransport := nil;
  FView := TFakeIssueView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FView);
  mWindows.Links := TFakeLinkDialogs.Create(Self);
  TTrackerTestEnvironment.Use(mWindows);
  FContext := TAtlasIdeIssueContext.Create(FOwner as TInterfacedObject,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := FProvider;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      FLog := FLog + ATarget.Project + '|';
      Result := FTransport;
    end, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FWrites := TAtlasIdeIssueLinkWrites.Create(FContext,
    procedure
    begin
      FLog := FLog + 'neu geladen|';
    end);
end;

procedure TAtlasIdeIssueLinkWritesTests.TearDown;
begin
  FreeAndNil(FWrites);
  FreeAndNil(FContext);
  FView := nil;
  FOwner := nil;
  FProvider := nil;
  FTransport := nil;
  FLog := '';
  FBlocked := '';
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasStrings.Language := FLanguage;
end;

function TAtlasIdeIssueLinkWritesTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
end;

function TAtlasIdeIssueLinkWritesTests.UseTracker: TScriptedTracker;
var
  mDetails: TAtlasTrackerDetails;
begin
  Result := TScriptedTracker.Create;
  FProvider := Result;
  Result.NewKey := 'ATL-9';
  FTransport := TNotFoundTransport.Create;
  FContext.Select(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'ATL-1'));
  FContext.Shown := FContext.Current;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-1';
  FView.ShowDetails(mDetails, 0, '', False);
end;

function TAtlasIdeIssueLinkWritesTests.AwaitNotice: string;
var
  mView: TFakeIssueView;
begin
  mView := FView as TFakeIssueView;
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FLog.EndsWith('neu geladen|') or (Length(mView.Notices) = 2);
    end), 'Antwort des Trackers');
  Assert.AreEqual('Wird an den Tracker gesendet …', mView.Notices[0]);
  Result := mView.Notices[High(mView.Notices)];
  mView.Notices := nil;
end;

function TAtlasIdeIssueLinkWritesTests.Blocked: string;
begin
  FBlocked := '';
  FWrites.CheckBlocked(YouTrackTarget, 'ATL-1',
    procedure(AKnown: Boolean; const ADetails: TAtlasTrackerDetails)
    begin
      FBlocked := '-';
      if AKnown then
      begin
        FBlocked := ADetails.Title;
      end;
    end);
  Assert.IsTrue(TTestWait.Synchronized(
    function: Boolean
    begin
      Result := FBlocked <> '';
    end), 'Antwort vor „Beginnen“');
  Result := FBlocked;
end;

procedure TAtlasIdeIssueLinkWritesTests.WritesAtTheShownIssue;
var
  mOther: TAtlasTrackerTarget;
  mDetails: TAtlasTrackerDetails;
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#42'));
  FContext.Shown := FContext.Current;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := '#42';
  FView.ShowDetails(mDetails, 0, '', False);
  // Klick auf „beispiel/anderes#7“ im Text: Das Laden läuft noch oder ist gescheitert.
  mOther := GitHubTarget;
  mOther.Project := 'beispiel/anderes';
  FContext.Select(TAtlasIssueHistoryEntry.Create(mOther, '#7'));
  FWrites.CreateSubtask;
  Assert.AreEqual('Unteraufgabe #42 in beispiel/atlas|beispiel/atlas|', TakeLog);
  FWrites.AddLink;
  Assert.AreEqual('Verknüpfen #42 wie #753|beispiel/atlas|', TakeLog);
end;

procedure TAtlasIdeIssueLinkWritesTests.NothingWithoutAnIssue;
begin
  FWrites.CreateSubtask;
  FWrites.AddLink;
  Assert.AreEqual('', TakeLog, 'nichts gewählt');
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#42'));
  FWrites.CreateSubtask;
  FWrites.AddLink;
  Assert.AreEqual('', TakeLog, 'noch nichts zu sehen');
end;

procedure TAtlasIdeIssueLinkWritesTests.CreatedSubtaskReloads;
var
  mTracker: TScriptedTracker;
begin
  mTracker := UseTracker;
  FWrites.CreateSubtask;
  AwaitNotice;
  Assert.AreEqual('Unteraufgabe ATL-1 Neu|', mTracker.TakeLog);
  Assert.AreEqual('Unteraufgabe ATL-9 angelegt.', FWrites.TakeNotice(FContext.Shown));
  Assert.AreEqual('', FWrites.TakeNotice(FContext.Shown), 'nur einmal');
end;

procedure TAtlasIdeIssueLinkWritesTests.FailedSubtaskNamesTheReason;
var
  mTracker: TScriptedTracker;
begin
  mTracker := UseTracker;
  mTracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Unauthorized, 403, '');
  FWrites.CreateSubtask;
  Assert.AreEqual('ATL-9 angelegt, aber nicht als Unteraufgabe verknüpft: Kein Zugang zum Tracker oder Token ' +
    'abgelehnt.', AwaitNotice);
  mTracker.NewKey := '';
  FWrites.CreateSubtask;
  Assert.AreEqual('Unteraufgabe nicht angelegt: Kein Zugang zum Tracker oder Token abgelehnt.', AwaitNotice);
  mTracker.Crashes := True;
  FWrites.CreateSubtask;
  Assert.AreEqual('Unteraufgabe nicht angelegt: Tracker nicht erreichbar.', AwaitNotice);
  Assert.AreEqual('', FWrites.TakeNotice(FContext.Shown));
end;

procedure TAtlasIdeIssueLinkWritesTests.LinkReportsTheResult;
var
  mTracker: TScriptedTracker;
begin
  mTracker := UseTracker;
  FWrites.AddLink;
  AwaitNotice;
  Assert.AreEqual('Verknüpfung ATL-1 #9|', mTracker.TakeLog);
  Assert.AreEqual('ATL-1 mit #9 verknüpft.', FWrites.TakeNotice(FContext.Shown));
  TakeLog;
  mTracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FWrites.AddLink;
  Assert.AreEqual('Nicht verknüpft: Tracker nicht erreichbar.', AwaitNotice);
end;

procedure TAtlasIdeIssueLinkWritesTests.StoppedPreviewIgnoresTheAnswer;
var
  mTracker: TScriptedTracker;
begin
  mTracker := UseTracker;
  FWrites.AddLink;
  mTracker.Outcome := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
  FWrites.CreateSubtask;
  FContext.Stop;
  FContext.ReleaseThreads(True);
  CheckSynchronize(50);
  Assert.AreEqual('', FWrites.TakeNotice(FContext.Shown));
  Assert.IsFalse(FLog.Contains('neu geladen'), FLog);
end;

procedure TAtlasIdeIssueLinkWritesTests.BlockedUsesFreshThenCached;
var
  mTracker: TScriptedTracker;
  mCached: TAtlasTrackerDetails;
begin
  mTracker := UseTracker;
  mTracker.Issue := TAtlasTrackerDetails.Empty;
  mTracker.Issue.Key := 'ATL-1';
  mTracker.Issue.Title := 'frisch';
  Assert.AreEqual('frisch', Blocked);
  mTracker.Crashes := True;
  Assert.AreEqual('-', Blocked, 'Ausnahme, kein Stand');
  mCached := mTracker.Issue;
  mCached.Title := 'gemerkt';
  FContext.Cache.Put(YouTrackTarget, mCached);
  Assert.AreEqual('gemerkt', Blocked, 'Ausnahme');
  FTransport := nil;
  Assert.AreEqual('gemerkt', Blocked, 'ohne Token');
end;

procedure TAtlasIdeIssueLinkWritesTests.NoticeBelongsToItsIssue;
begin
  UseTracker;
  FWrites.CreateSubtask;
  AwaitNotice;
  Assert.AreEqual('', FWrites.TakeNotice(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'ATL-2')), 'anderes Issue');
  Assert.AreEqual('', FWrites.TakeNotice(FContext.Shown), 'danach leer');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueLinkWritesTests);

end.
