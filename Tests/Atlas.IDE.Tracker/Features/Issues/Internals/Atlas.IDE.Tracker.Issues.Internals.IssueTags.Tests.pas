/// <summary>Tests für die Tags des gezeigten Issues (Atlas.IDE.Tracker.Issues.Internals.IssueTags, #3803).</summary>
/// <remarks>Fenster, Dialog und Netz sind gefälscht; Kontext, Zwischenspeicher und YouTrack-Anbieter sind echt. Die
/// Ergebnisse kommen gleich oder erst auf Abruf, damit sich das Fenster dazwischen ändern kann.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTags.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Contract.Tags,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Contract.Rights,
  Atlas.IDE.Tracker.Issues.Internals.IssueTags,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport;

type
  /// <summary>Tests von TAtlasIdeIssueTags.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueTagsTests = class
  private
    /// <summary>Kontext der Vorschau.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FTags: TAtlasIdeIssueTags;
    /// <summary>Inhalt des gefälschten Fensters.</summary>
    FView: TFakeIssueView;
    /// <summary>Hält FView.</summary>
    FViewRef: IAtlasIssueView;
    /// <summary>Netz; nil = kein Zugang.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Dasselbe Netz für Antworten und Aufrufe.</summary>
    FNet: TFakeMethodTransport;
    /// <summary>Hintergrundarbeit; Ergebnisse gleich oder auf Abruf.</summary>
    FJobs: TFakeJobs;
    /// <summary>Nimmt der Hintergrund keine Arbeit mehr an?</summary>
    FNoWork: Boolean;
    /// <summary>Wie oft das Fenster neu gezeigt wurde.</summary>
    FRedraws: Integer;
    /// <summary>Kennungen der neu geladenen Issues, je mit Semikolon.</summary>
    FReloaded: string;
    /// <summary>Tag, nach dem gefiltert wurde, mit Projekt des Trackers.</summary>
    FFiltered: string;
    /// <summary>Kann „Meine Issues“ den Tracker zeigen?</summary>
    FCanFilter: Boolean;
    /// <summary>Rechte des Benutzers.</summary>
    FRights: TDeniedRights;
    /// <summary>Hält FRights.</summary>
    FRightsRef: IAtlasTrackerRights;
    /// <summary>Einstellungen und Sprache vor dem Test.</summary>
    FSettings: TAtlasSettingsSource;
    FLanguage: TAtlasLanguage;
    /// <summary>Verbindungen auf die Felder dieser Klasse.</summary>
    function Hooks: TAtlasIssueTagHooks;
    /// <summary>Einstellung issues.tags.</summary>
    procedure UseSettings(ATags: Boolean);
    /// <summary>Fenster und Kontext zeigen AKey mit den Tags ATags.</summary>
    procedure ShowIssue(const AKey: string; const ATags: TArray<TAtlasIssueTag>);
    /// <summary>Klick in der Tag-Zeile.</summary>
    procedure Click(AWish: TAtlasIssueTagWish; const ATag: TAtlasIssueTag);
    /// <summary>Namen der Tags von AKey im Zwischenspeicher.</summary>
    function Stored(const AKey: string): string;
  public
    /// <summary>Dialog: Kennung und gesetzte Tags, mit denen er aufging.</summary>
    Asked: string;
    /// <summary>Dialog: Namen der angebotenen Tags bzw. der Grund.</summary>
    Offered: string;
    /// <summary>Dialog: gewähltes Tag; ohne Kennung bricht er ab.</summary>
    Chosen: TAtlasIssueTag;
    /// <summary>Dialog: Was geschieht, solange er offen ist; nil = nichts.</summary>
    WhileOpen: TProc;
    /// <summary>YouTrack-Issue ATL-7 mit dem Tag „Star“, Netz und Rechte vorhanden.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt Fenster, Einstellungen und Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Tag-Zeile mit Knöpfen; nur lesend ohne Zugang, ohne Recht und ohne Fähigkeit des Trackers.</summary>
    [Test]
    procedure RowDependsOnSettingAndRight;
    /// <summary>„×“ entfernt das eine Tag, danach stimmen Zwischenspeicher und Fenster.</summary>
    [Test]
    procedure RemoveWritesAndShowsIt;
    /// <summary>„+“ bietet die Tags des Trackers an und setzt das gewählte.</summary>
    [Test]
    procedure ChooseOffersAndSets;
    /// <summary>Zeigt das Fenster nach dem Dialog ein anderes Issue, wird keins von beiden geändert.</summary>
    [Test]
    procedure ChoiceForAnotherIssueIsDropped;
    /// <summary>Abgebrochener Dialog schreibt nichts; ein Fehler beim Laden steht im Dialog.</summary>
    [Test]
    procedure CancelledChoiceWritesNothing;
    /// <summary>Lehnt der Tracker ab, bleiben die Tags, und der Grund steht im Fenster.</summary>
    [Test]
    procedure RejectionKeepsTheTags;
    /// <summary>Solange geschrieben wird, ruhen weitere Wünsche.</summary>
    [Test]
    procedure OneWriteAtATime;
    /// <summary>Zeigt das Fenster inzwischen ein anderes Issue, bleibt es davon unberührt.</summary>
    [Test]
    procedure AnotherIssueStaysUntouched;
    /// <summary>Das gewählte Issue ließ sich nicht laden, das vorige steht noch da: Sein Ergebnis zeigt sich dort.
    /// </summary>
    [Test]
    procedure ShownIssueFollowsWithoutBeingSelected;
    /// <summary>Kennt der Zwischenspeicher nur Labels (Stand einer älteren Version) oder lädt das Issue gerade, wird es
    /// neu geladen.</summary>
    [Test]
    procedure ReloadsWhenTheCacheCannotTell;
    /// <summary>Endet das Schreiben erst nach dem Abmelden oder beginnt es gar nicht, bleibt das Fenster in Ruhe.
    /// </summary>
    [Test]
    procedure LateOrRefusedWorkIsQuiet;
    /// <summary>Klick auf den Namen filtert „Meine Issues“; geht das nicht, sagt es das Fenster.</summary>
    [Test]
    procedure ClickFiltersMyIssues;
    /// <summary>Ohne Recht und nach dem Abmelden schreibt nichts mehr.</summary>
    [Test]
    procedure NothingWithoutRightAndAfterStop;
  end;

implementation

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.TagDialog,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Gezeigtes Issue.</summary>
  cKey = 'ATL-7';
  /// <summary>Auswahl des Servers.</summary>
  cChoices = '[{"id":"6-5","name":"Star"},{"id":"6-9","name":"zu klären"}]';

type
  /// <summary>Gefälschter Dialog: notiert, was er zeigen soll, und liefert das vorgegebene Tag.</summary>
  TFakeTagDialogs = class(TInterfacedObject, IAtlasTagDialogs, IAtlasTagDialog)
  private
    /// <summary>Vorgabe und Notizen.</summary>
    FTests: TAtlasIdeIssueTagsTests;
  public
    /// <summary>Dialog für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueTagsTests);
    /// <inheritdoc/>
    function Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
    /// <inheritdoc/>
    procedure ShowTags(const ATags: TArray<TAtlasIssueTag>);
    /// <inheritdoc/>
    procedure ShowError(const AText: string);
  end;

/// <summary>Tag „Star“.</summary>
function Star: TAtlasIssueTag;
begin
  Result := TAtlasIssueTag.Create('6-5', 'Star', '', '');
end;

/// <summary>Namen der Tags, mit Komma getrennt.</summary>
function NamesOf(const ATags: TArray<TAtlasIssueTag>): string;
begin
  Result := string.Join(',', TAtlasIssueTag.Names(ATags));
end;

{ TFakeTagDialogs }

constructor TFakeTagDialogs.Create(ATests: TAtlasIdeIssueTagsTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakeTagDialogs.Choose(const AAsk: TAtlasTagAsk; out ATag: TAtlasIssueTag): Boolean;
begin
  FTests.Asked := AAsk.Key + ':' + NamesOf(AAsk.Present);
  AAsk.Load(Self);
  if Assigned(FTests.WhileOpen) then
  begin
    FTests.WhileOpen();
  end;
  ATag := FTests.Chosen;
  Result := ATag.Id <> '';
end;

procedure TFakeTagDialogs.ShowTags(const ATags: TArray<TAtlasIssueTag>);
begin
  FTests.Offered := NamesOf(ATags);
end;

procedure TFakeTagDialogs.ShowError(const AText: string);
begin
  FTests.Offered := AText;
end;

{ TAtlasIdeIssueTagsTests }

function TAtlasIdeIssueTagsTests.Hooks: TAtlasIssueTagHooks;
begin
  Result := Default(TAtlasIssueTagHooks);
  Result.Run :=
    function(const AWork, ADone: TProc): Boolean
    begin
      Result := not FNoWork and FJobs.Run(AWork, ADone);
    end;
  Result.Redraw :=
    procedure
    begin
      Inc(FRedraws);
    end;
  Result.Reload :=
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      FReloaded := FReloaded + AEntry.Key + ';';
    end;
  Result.Filter :=
    function(ATarget: TAtlasTrackerTarget; ATag: TAtlasIssueTag): Boolean
    begin
      Result := FCanFilter;
      FFiltered := ATarget.Project + ':' + ATag.Name;
    end;
  Result.Rights := FRightsRef;
end;

procedure TAtlasIdeIssueTagsTests.UseSettings(ATags: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesTags := ATags;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

procedure TAtlasIdeIssueTagsTests.ShowIssue(const AKey: string; const ATags: TArray<TAtlasIssueTag>);
var
  mEntry: TAtlasIssueHistoryEntry;
begin
  mEntry := TAtlasIssueHistoryEntry.Create(YouTrackTarget, AKey);
  FContext.Select(mEntry);
  FContext.Shown := mEntry;
  FView.State.Details := TAtlasTrackerDetails.Empty;
  FView.State.Details.Key := AKey;
  FView.State.Details.Tags := ATags;
  FView.State.Details.Labels := TAtlasIssueTag.Names(ATags);
  FView.State.Details.Fetched := TAtlasIdeIssueContext.NowUtc;
  FView.State.HasDetails := True;
  FContext.Cache.Put(YouTrackTarget, FView.State.Details);
  FTags.Prepare(FViewRef, mEntry);
end;

procedure TAtlasIdeIssueTagsTests.Click(AWish: TAtlasIssueTagWish; const ATag: TAtlasIssueTag);
var
  mEvents: TAtlasIssueViewEvents;
  mKeep: IInterface;
begin
  mEvents := Default(TAtlasIssueViewEvents);
  mKeep := TInterfacedObject.Create;
  FTags.AddEvents(mKeep, mEvents);
  mEvents.Tag(TAtlasIssueTagRequest.Create(AWish, ATag));
end;

function TAtlasIdeIssueTagsTests.Stored(const AKey: string): string;
var
  mDetails: TAtlasTrackerDetails;
begin
  Assert.IsTrue(FContext.Cache.Get(YouTrackTarget, AKey, TAtlasIdeIssueContext.NowUtc, mDetails));
  Result := NamesOf(mDetails.Tags) + '/' + string.Join(',', mDetails.Labels);
end;

procedure TAtlasIdeIssueTagsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
begin
  FSettings := TAtlasSettings.Source;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  UseSettings(True);
  FNet := TFakeMethodTransport.Create;
  FTransport := FNet;
  FNet.Answer('DELETE', YouTrackTarget.Url + '/api/issues/ATL-7/tags/6-5', 200, '');
  FNet.Answer('POST', YouTrackTarget.Url + '/api/issues/ATL-7/tags', 200, '{"id":"6-9"}');
  FNet.Answer('GET', YouTrackTarget.Url + '/api/tags', 200, cChoices);
  FJobs := TFakeJobs.Create;
  FNoWork := False;
  FRedraws := 0;
  FReloaded := '';
  FFiltered := '';
  FCanFilter := True;
  FRights := TDeniedRights.Create(nil);
  FRightsRef := FRights;
  Asked := '';
  Offered := '';
  Chosen := Default(TAtlasIssueTag);
  FView := TFakeIssueView.Create;
  FViewRef := FView;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FViewRef);
  mWindows.Tags := TFakeTagDialogs.Create(Self);
  TTrackerTestEnvironment.Use(mWindows);
  FContext := TAtlasIdeIssueContext.Create(nil,
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := FTransport;
    end, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FTags := TAtlasIdeIssueTags.Create(FContext, Hooks);
  ShowIssue(cKey, TArray<TAtlasIssueTag>.Create(Star));
end;

procedure TAtlasIdeIssueTagsTests.TearDown;
begin
  FreeAndNil(FTags);
  FreeAndNil(FContext);
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
  TAtlasSettings.Use(FSettings);
  FSettings := Default(TAtlasSettingsSource);
  TAtlasStrings.Language := FLanguage;
  FreeAndNil(FJobs);
  WhileOpen := nil;
  FReloaded := '';
  FFiltered := '';
  Asked := '';
  Offered := '';
  Chosen := Default(TAtlasIssueTag);
  FView := nil;
  FViewRef := nil;
  FRights := nil;
  FRightsRef := nil;
  FNet := nil;
  FTransport := nil;
end;

procedure TAtlasIdeIssueTagsTests.RowDependsOnSettingAndRight;
begin
  Assert.IsTrue(TAtlasIssueFlag.Tags in FViewRef.Flags);
  Assert.IsFalse(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'Zugang und Recht vorhanden');
  FRights.Denied := TArray<TAtlasTrackerRight>.Create(TAtlasTrackerRight.UpdateIssue);
  FTags.Update;
  Assert.IsFalse(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'Tags brauchen „Issue bearbeiten“ nicht');
  // Die Rechte kommen erst nach dem Issue an.
  FRights.Denied := TArray<TAtlasTrackerRight>.Create(TAtlasTrackerRight.SetTag);
  FTags.Update;
  Assert.IsTrue(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'ohne Recht');
  FRights.Denied := nil;
  FTags.Update;
  Assert.IsFalse(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'Recht wieder da');
  FTransport := nil;
  FTags.Prepare(FViewRef, FContext.Current);
  Assert.IsTrue(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'ohne Zugang');
  UseSettings(False);
  FTags.Prepare(FViewRef, FContext.Current);
  Assert.IsFalse(TAtlasIssueFlag.Tags in FViewRef.Flags, 'issues.tags aus');
end;

procedure TAtlasIdeIssueTagsTests.RemoveWritesAndShowsIt;
begin
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.AreEqual(1, Integer(Length(FNet.Calls)));
  Assert.IsTrue(FNet.Calls[0].StartsWith('DELETE '), FNet.Calls[0]);
  Assert.AreEqual('/', Stored(cKey));
  Assert.AreEqual(1, FRedraws);
  Assert.IsFalse(TAtlasIssueFlag.TagsBusy in FViewRef.Flags);
  Assert.AreEqual(0, Integer(Length(FView.Notices)));
end;

procedure TAtlasIdeIssueTagsTests.ChooseOffersAndSets;
begin
  Chosen := TAtlasIssueTag.Create('6-9', 'zu klären', '', '');
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual('ATL-7:Star', Asked);
  Assert.AreEqual('Star,zu klären', Offered);
  Assert.AreEqual('{"id":"6-9"}', FNet.Bodies[High(FNet.Bodies)]);
  Assert.AreEqual('Star,zu klären/Star,zu klären', Stored(cKey));
  Assert.AreEqual(1, FRedraws);
end;

procedure TAtlasIdeIssueTagsTests.ChoiceForAnotherIssueIsDropped;
begin
  Chosen := TAtlasIssueTag.Create('6-9', 'zu klären', '', '');
  WhileOpen :=
    procedure
    begin
      ShowIssue('ATL-8', nil);
    end;
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.IsFalse(string.Join(' ', FNet.Calls).Contains('POST'), 'nichts geschrieben');
  Assert.AreEqual('Star/Star', Stored(cKey));
  Assert.AreEqual('/', Stored('ATL-8'));
end;

procedure TAtlasIdeIssueTagsTests.CancelledChoiceWritesNothing;
begin
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual(0, FRedraws);
  Assert.AreEqual('Star/Star', Stored(cKey));
  FNet := TFakeMethodTransport.Create;
  FTransport := FNet;
  FNet.Answer('GET', YouTrackTarget.Url, 401, '');
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual(TAtlasIssueMessages.FetchError(TAtlasCiFetchError.Unauthorized, cKey), Offered);
end;

procedure TAtlasIdeIssueTagsTests.RejectionKeepsTheTags;
begin
  FNet := TFakeMethodTransport.Create;
  FTransport := FNet;
  FNet.Answer('DELETE', YouTrackTarget.Url, 403, '{"error":"Forbidden","error_description":"Nicht dein Tag"}');
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.AreEqual('Star/Star', Stored(cKey));
  Assert.AreEqual(1, Integer(Length(FView.Notices)));
  Assert.IsTrue(FView.Notices[0].StartsWith('Tag „Star“ nicht entfernt: '), FView.Notices[0]);
  Assert.IsTrue(FView.Notices[0].EndsWith('Nicht dein Tag'), FView.Notices[0]);
  Assert.IsFalse(TAtlasIssueFlag.TagsBusy in FViewRef.Flags);
  Assert.IsFalse(TAtlasIssueFlag.TagsReadOnly in FViewRef.Flags, 'Ein anderes Tag darf er vielleicht');
end;

procedure TAtlasIdeIssueTagsTests.OneWriteAtATime;
begin
  FJobs.Delayed := True;
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.IsTrue(TAtlasIssueFlag.TagsBusy in FViewRef.Flags);
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual('', Asked, 'kein Dialog, solange geschrieben wird');
  FJobs.Deliver(0);
  Assert.AreEqual(1, Integer(Length(FNet.Calls)));
  Assert.IsFalse(TAtlasIssueFlag.TagsBusy in FViewRef.Flags);
end;

procedure TAtlasIdeIssueTagsTests.AnotherIssueStaysUntouched;
begin
  FJobs.Delayed := True;
  Click(TAtlasIssueTagWish.Remove, Star);
  ShowIssue('ATL-8', TArray<TAtlasIssueTag>.Create(Star));
  Assert.IsTrue(TAtlasIssueFlag.TagsBusy in FViewRef.Flags, 'ein Schreiben zur Zeit, auch dort');
  FJobs.Deliver(0);
  Assert.AreEqual(0, FRedraws);
  Assert.AreEqual('/', Stored(cKey));
  Assert.AreEqual('Star/Star', Stored('ATL-8'));
  Assert.IsFalse(TAtlasIssueFlag.TagsBusy in FViewRef.Flags);
end;

procedure TAtlasIdeIssueTagsTests.ShownIssueFollowsWithoutBeingSelected;
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(YouTrackTarget, 'ATL-8'));
  FView.State.Stale := 'Stand vom 28.10.2026 10:00';
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.AreEqual('/', Stored(cKey));
  Assert.AreEqual('Stand vom 28.10.2026 10:00', FView.State.Stale, 'der alte Stand bleibt als solcher benannt');
  Assert.AreEqual('', NamesOf(FView.State.Details.Tags), 'Chip verschwindet');
  Assert.AreEqual(0, FRedraws, 'ATL-8 hat nichts zu zeigen');
  Assert.AreEqual('', FReloaded, 'die Auswahl bleibt');
  FNet := TFakeMethodTransport.Create;
  FTransport := FNet;
  FNet.Answer('DELETE', YouTrackTarget.Url, 403, '');
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.AreEqual(1, Integer(Length(FView.Notices)), 'Ablehnung steht im Fenster');
end;

procedure TAtlasIdeIssueTagsTests.ReloadsWhenTheCacheCannotTell;
begin
  FView.State.Details.Tags := nil;
  FContext.Cache.Put(YouTrackTarget, FView.State.Details);
  Chosen := TAtlasIssueTag.Create('6-9', 'zu klären', '', '');
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual('/Star', Stored(cKey), 'das Label bleibt bis dahin');
  Assert.AreEqual('ATL-7;', FReloaded);
  Assert.AreEqual(0, FRedraws);
  ShowIssue(cKey, TArray<TAtlasIssueTag>.Create(Star));
  FView.SetFlag(TAtlasIssueFlag.Loading, True);
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.AreEqual('ATL-7;ATL-7;', FReloaded, 'die laufende Antwort kennt das Entfernen vielleicht nicht');
end;

procedure TAtlasIdeIssueTagsTests.LateOrRefusedWorkIsQuiet;
begin
  FNoWork := True;
  Click(TAtlasIssueTagWish.Remove, Star);
  Assert.IsFalse(TAtlasIssueFlag.TagsBusy in FViewRef.Flags, 'nichts läuft');
  FNoWork := False;
  FJobs.Delayed := True;
  Click(TAtlasIssueTagWish.Remove, Star);
  FTags.Stop;
  FJobs.Deliver(0);
  Assert.AreEqual(0, FRedraws);
  Assert.AreEqual('Star/Star', Stored(cKey), 'nach dem Abmelden bleibt auch der Zwischenspeicher');
end;

procedure TAtlasIdeIssueTagsTests.ClickFiltersMyIssues;
begin
  Click(TAtlasIssueTagWish.Filter, Star);
  Assert.AreEqual(YouTrackTarget.Project + ':Star', FFiltered);
  Assert.AreEqual(0, Integer(Length(FView.Notices)));
  FCanFilter := False;
  Click(TAtlasIssueTagWish.Filter, Star);
  Assert.AreEqual('„Meine Issues“ zeigt diesen Tracker nicht.', FView.Notices[0]);
  Assert.AreEqual(0, Integer(Length(FNet.Calls)));
end;

procedure TAtlasIdeIssueTagsTests.NothingWithoutRightAndAfterStop;
begin
  FRights.Denied := TArray<TAtlasTrackerRight>.Create(TAtlasTrackerRight.SetTag);
  FTags.Update;
  Click(TAtlasIssueTagWish.Remove, Star);
  Click(TAtlasIssueTagWish.Choose, Default(TAtlasIssueTag));
  Assert.AreEqual(0, Integer(Length(FNet.Calls)));
  Assert.AreEqual('', Asked);
  FRights.Denied := nil;
  FTags.Update;
  FTags.Stop;
  Click(TAtlasIssueTagWish.Remove, Star);
  Click(TAtlasIssueTagWish.Filter, Star);
  Assert.AreEqual(0, Integer(Length(FNet.Calls)));
  Assert.AreEqual('', FFiltered);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueTagsTests);

end.
