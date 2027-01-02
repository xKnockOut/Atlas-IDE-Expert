/// <summary>Tests der Checkliste des gezeigten Issues (Atlas.IDE.Tracker.Issues.Internals.IssueChecklists).</summary>
/// <remarks>Fenster und Rückfrage sind Ersatz im Speicher; Kontext und Anbieter sind echt. Jedes Schreiben fragt nach
/// dem Transport und endet ohne ihn sofort, wie ohne Token; UseTransport antwortet aus dem Speicher.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueChecklists.Tests;

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueChecklists,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

type
  /// <summary>Tests von TAtlasIdeIssueChecklists.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdeIssueChecklistsTests = class
  private
    /// <summary>Gezeigtes und gewähltes Issue.</summary>
    FContext: TAtlasIdeIssueContext;
    /// <summary>Prüfling.</summary>
    FChecklists: TAtlasIdeIssueChecklists;
    /// <summary>Inhalt des Fensters.</summary>
    FView: IAtlasIssueView;
    /// <summary>Projekte, in die geschrieben werden sollte, mit „|“ getrennt.</summary>
    FWrites: string;
    /// <summary>Gestellte Rückfragen.</summary>
    FAsked: Integer;
    /// <summary>Was geschieht, während der Dialog offen ist; nil = nichts.</summary>
    FWhileAsking: TProc;
    /// <summary>Besitzer der Teile; ohne ihn verfallen die Antworten aus dem Hintergrund.</summary>
    FOwner: IInterface;
    /// <summary>Netz für das Schreiben; nil = ohne Token.</summary>
    FTransport: IAtlasCiTransport;
    /// <summary>Meldungen von OnWriteEnded, je mit Semikolon.</summary>
    FEnded: string;
    /// <summary>Neu geladene Issues, je mit Semikolon.</summary>
    FReloaded: string;
    /// <summary>Netz, das die Beschreibung von „#812“ liest und beim Schreiben mit AStatus antwortet.</summary>
    function UseTransport(AStatus: Integer): TFakeMethodTransport;
    /// <summary>Netz, in dem das Feld „Akzeptanzkriterien“ von „ATL-7“ den Text AText hat (JSON) und das Schreiben mit
    /// AStatus antwortet.</summary>
    function UseFieldTransport(const AText: string; AStatus: Integer): TFakeMethodTransport;
    /// <summary>Zeigt „ATL-7“ mit dem Feld „Akzeptanzkriterien“, wie nach dem Laden.</summary>
    procedure ShowFieldIssue(const ATarget: TAtlasTrackerTarget);
    /// <summary>Wartet, bis ein Schreiben zu Ende gemeldet ist; liefert die Meldung.</summary>
    function WaitForEnd: string;
    /// <summary>Wählt AKey und zeigt es im Fenster, wie nach dem Laden.</summary>
    procedure ShowIssue(const AKey: string);
    /// <summary>Projekte seit dem letzten Aufruf; die Liste ist danach wieder schreibbar.</summary>
    function TakeWrites: string;
  public
    /// <summary>Offenes Fenster, der Dialog antwortet mit einem Text.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Nimmt das Fenster zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Lädt schon ein anderes Issue (oder scheitert sein Laden), steht das vorige noch im Fenster: nichts
    /// schreiben, sonst träfe es das andere.</summary>
    [Test]
    procedure WritesOnlyTheShownIssue;
    /// <summary>Wechselt das Fenster, während „Punkt hinzufügen …“ fragt, landet der Punkt nicht im neuen Issue;
    /// wird es dabei gesperrt, schreibt Atlas nichts.</summary>
    [Test]
    procedure NewItemStaysWithItsIssue;
    /// <summary>Jedes Schreiben meldet sein Ende, auch wenn inzwischen ein anderes Issue gezeigt wird: Darauf warten
    /// die Tests zur Checkliste. Gescheitert am gezeigten Issue: False.</summary>
    [Test]
    procedure EveryWriteReportsItsEnd;
    /// <summary>Kästchen eines Textfelds (#3640): geschrieben wird genau dieses Feld, die Beschreibung bleibt.
    /// </summary>
    [Test]
    procedure FieldItemIsWritten;
    /// <summary>„Punkt hinzufügen …“ unter einem Textfeld hängt dort an.</summary>
    [Test]
    procedure FieldGetsNewItem;
    /// <summary>Wurde das Feld inzwischen geändert, schreibt Atlas nichts und lädt neu.</summary>
    [Test]
    procedure ChangedFieldIsNotOverwritten;
    /// <summary>Ohne Schreibrecht wird die Liste nur lesend; ein Anbieter ohne Textfelder schreibt nichts.</summary>
    [Test]
    procedure FieldWithoutRight;
    /// <summary>Abhaken durch Tests (#2644): alle belegten Punkte mit einem einzigen Schreiben (#4310).</summary>
    [Test]
    procedure CoveredItemsAreWrittenOnce;
    /// <summary>Wurde die Beschreibung inzwischen geändert, hakt Atlas keinen der belegten Punkte ab und lädt neu
    /// (#4310).</summary>
    [Test]
    procedure ChangedDescriptionIsNotOverwritten;
    /// <summary>Hinweis beim Beenden: nur offene Akzeptanzkriterien, nur mit Stand und nicht abgeschaltet.</summary>
    [Test]
    procedure OpenAcceptanceText;
  end;

implementation

uses
  System.Classes,
  Atlas.Plugin.Diagnostics.Deadline,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Settings.TestSupport,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  Atlas.Tests.FixedSettings,
  Atlas.Plugin.Markdown.Checklist,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.Contract.Prompts,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Environment.TestSupport;

const
  /// <summary>Beschreibung jedes Issues, wie aus derselben Vorlage.</summary>
  cDescription = '- [ ] a' + #10 + '- [ ] b';

type
  /// <summary>Beantwortet AskText mit einem festen Text; ruft vorher FWhileAsking.</summary>
  TFakePrompts = class(TInterfacedObject, IAtlasTrackerPrompts)
  private
    /// <summary>Test, der die Rückfragen zählt.</summary>
    FTests: TAtlasIdeIssueChecklistsTests;
  public
    /// <summary>Rückfragen für ATests.</summary>
    constructor Create(ATests: TAtlasIdeIssueChecklistsTests);
    /// <inheritdoc/>
    function Confirm(const AText: string): Boolean;
    /// <inheritdoc/>
    function ConfirmRisk(const AText: string): Boolean;
    /// <inheritdoc/>
    procedure Inform(const AText: string);
    /// <inheritdoc/>
    procedure Warn(const AText: string);
    /// <inheritdoc/>
    function AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
    /// <inheritdoc/>
    function AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
    /// <inheritdoc/>
    function AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
    /// <inheritdoc/>
    function CopyText(const AText: string): Boolean;
  end;

{ TFakePrompts }

constructor TFakePrompts.Create(ATests: TAtlasIdeIssueChecklistsTests);
begin
  inherited Create;
  FTests := ATests;
end;

function TFakePrompts.Confirm(const AText: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.ConfirmRisk(const AText: string): Boolean;
begin
  Result := False;
end;

procedure TFakePrompts.Inform(const AText: string);
begin
  // Die Checkliste meldet über dem Inhalt.
end;

procedure TFakePrompts.Warn(const AText: string);
begin
  // Die Checkliste meldet über dem Inhalt.
end;

function TFakePrompts.AskText(const ACaption, APrompt: string; var AValue: string): Boolean;
begin
  Inc(FTests.FAsked);
  if Assigned(FTests.FWhileAsking) then
  begin
    FTests.FWhileAsking();
  end;
  AValue := 'neu';
  Result := True;
end;

function TFakePrompts.AskCiLogin(const AServer: string; AUserOptional: Boolean; var AUser, AToken: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.AskToken(const ATitle, ALabel: string; var AToken: string): Boolean;
begin
  Result := False;
end;

function TFakePrompts.CopyText(const AText: string): Boolean;
begin
  Result := False;
end;

{ TAtlasIdeIssueChecklistsTests }

procedure TAtlasIdeIssueChecklistsTests.Setup;
var
  mWindows: TAtlasTrackerWindows;
  mOwner: TInterfacedObject;
begin
  FWrites := '';
  FEnded := '';
  FReloaded := '';
  FAsked := 0;
  FView := TFakeIssueView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FView);
  mWindows.Prompts := TFakePrompts.Create(Self);
  TTrackerTestEnvironment.Use(mWindows);
  mOwner := TInterfacedObject.Create;
  FOwner := mOwner;
  FContext := TAtlasIdeIssueContext.Create(mOwner,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      if AProvider = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := TAtlasYouTrackTracker.Create;
      end
      else
      begin
        Result := TAtlasGitHubTracker.Create;
      end;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      FWrites := FWrites + ATarget.Project + '|';
      Result := FTransport;
    end, '', TTrackerTestEnvironment.Current);
  FContext.Start;
  FChecklists := TAtlasIdeIssueChecklists.Create(FContext,
    procedure(AEntry: TAtlasIssueHistoryEntry)
    begin
      FReloaded := FReloaded + AEntry.Key + ';';
    end);
  FChecklists.OnWriteEnded :=
    procedure(ARetry: Boolean)
    begin
      FEnded := FEnded + BoolToStr(ARetry, True) + ';';
    end;
end;

procedure TAtlasIdeIssueChecklistsTests.TearDown;
begin
  FWhileAsking := nil;
  FreeAndNil(FChecklists);
  FreeAndNil(FContext);
  FView := nil;
  FTransport := nil;
  FOwner := nil;
  FEnded := '';
  FReloaded := '';
  FWrites := '';
  TTrackerTestEnvironment.Use(Default(TAtlasTrackerWindows));
end;

procedure TAtlasIdeIssueChecklistsTests.ShowIssue(const AKey: string);
var
  mDetails: TAtlasTrackerDetails;
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, AKey));
  FContext.Shown := FContext.Current;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := AKey;
  mDetails.Description := cDescription;
  FView.ShowDetails(mDetails, 0, '', False);
end;

function TAtlasIdeIssueChecklistsTests.TakeWrites: string;
begin
  Result := FWrites;
  FWrites := '';
  FView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
end;

procedure TAtlasIdeIssueChecklistsTests.WritesOnlyTheShownIssue;
var
  mItem: TAtlasChecklistItem;
begin
  Assert.IsTrue(TAtlasChecklist.Find(cDescription, 0, mItem));
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('beispiel/atlas|', TakeWrites, 'gezeigt und gewählt');
  FContext.Select(TAtlasIssueHistoryEntry.Create(GitHubTarget, '#813'));
  FChecklists.Toggle(0);
  Assert.AreEqual('', TakeWrites, 'Kästchen');
  FChecklists.CheckItems(TArray<TAtlasChecklistItem>.Create(mItem));
  Assert.AreEqual('', TakeWrites, 'belegte Punkte');
  FChecklists.AddTask;
  Assert.AreEqual('', TakeWrites, 'neuer Punkt');
  Assert.AreEqual(0, FAsked, 'gar nicht erst fragen');
  ShowIssue('#813');
  FChecklists.CheckItems(TArray<TAtlasChecklistItem>.Create(mItem));
  Assert.AreEqual('beispiel/atlas|', TakeWrites, 'sobald es gezeigt wird');
end;

procedure TAtlasIdeIssueChecklistsTests.NewItemStaysWithItsIssue;
begin
  ShowIssue('#812');
  FChecklists.AddTask;
  Assert.AreEqual('beispiel/atlas|', TakeWrites);
  FWhileAsking :=
    procedure
    begin
      ShowIssue('#813');
    end;
  FChecklists.AddTask;
  Assert.AreEqual(2, FAsked);
  Assert.AreEqual('', TakeWrites, 'gemeint war #812');
  FWhileAsking :=
    procedure
    var
      mLocks: TAtlasIssueLocks;
    begin
      mLocks := TAtlasIssueLocks.None;
      mLocks.Edit := 'Kein Recht';
      FView.SetLocks(mLocks);
    end;
  FChecklists.AddTask;
  Assert.AreEqual(3, FAsked);
  Assert.AreEqual('', TakeWrites, 'inzwischen gesperrt');
end;

function TAtlasIdeIssueChecklistsTests.UseTransport(AStatus: Integer): TFakeMethodTransport;
const
  cIssue = 'https://api.github.com/repos/beispiel/atlas/issues/812';
begin
  Result := TFakeMethodTransport.Create;
  FTransport := Result;
  Result.Answer('GET', cIssue, 200, '{"number":812,"title":"a","body":"- [ ] a\n- [ ] b"}');
  Result.Answer('PATCH', cIssue, AStatus, '{}');
end;

function TAtlasIdeIssueChecklistsTests.WaitForEnd: string;
var
  mDeadline: TAtlasDeadline;
begin
  mDeadline := TAtlasDeadline.After(5000);
  while (FEnded = '') and not mDeadline.Reached do
  begin
    CheckSynchronize(10);
  end;
  Result := FEnded;
  FEnded := '';
end;

procedure TAtlasIdeIssueChecklistsTests.EveryWriteReportsItsEnd;
begin
  UseTransport(200);
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('True;', WaitForEnd, 'geschrieben');
  FChecklists.Toggle(1);
  ShowIssue('#813');
  Assert.AreEqual('True;', WaitForEnd, 'inzwischen wird ein anderes Issue gezeigt');
  UseTransport(500);
  ShowIssue('#812');
  FChecklists.Toggle(0);
  Assert.AreEqual('False;', WaitForEnd, 'gescheitert');
  UseTransport(500);
  FChecklists.Toggle(0);
  ShowIssue('#813');
  Assert.AreEqual('True;', WaitForEnd, 'gescheitert an einem anderen Issue: hier ist die Liste frei');
end;

/// <summary>Beide Punkte von cDescription, wie sie das Fenster zeigt.</summary>
function BothItems: TArray<TAtlasChecklistItem>;
begin
  SetLength(Result, 2);
  Assert.IsTrue(TAtlasChecklist.Find(cDescription, 0, Result[0]) and TAtlasChecklist.Find(cDescription, 1, Result[1]));
end;

procedure TAtlasIdeIssueChecklistsTests.CoveredItemsAreWrittenOnce;
var
  mTransport: TFakeMethodTransport;
begin
  mTransport := UseTransport(200);
  ShowIssue('#812');
  Assert.IsTrue(FChecklists.CheckItems(BothItems));
  Assert.AreEqual('True;', WaitForEnd);
  Assert.AreEqual('{"body":"- [x] a\n- [x] b"}', string.Join('|', mTransport.Bodies));
  Assert.AreEqual('- [x] a'#10'- [x] b', FView.State.Details.Description, 'im Fenster');
  Assert.AreEqual('', FReloaded);
end;

procedure TAtlasIdeIssueChecklistsTests.ChangedDescriptionIsNotOverwritten;
var
  mTransport: TFakeMethodTransport;
begin
  mTransport := TFakeMethodTransport.Create;
  FTransport := mTransport;
  mTransport.Answer('GET', 'https://api.github.com/repos/beispiel/atlas/issues/812', 200,
    '{"number":812,"title":"a","body":"- [ ] a\n- [ ] anders"}');
  ShowIssue('#812');
  Assert.IsTrue(FChecklists.CheckItems(BothItems));
  Assert.AreEqual('False;', WaitForEnd);
  Assert.AreEqual(0, Integer(Length(mTransport.Bodies)), 'auch der unveränderte Punkt bleibt offen');
  Assert.AreEqual('#812;', FReloaded);
  Assert.AreEqual(cDescription, FView.State.Details.Description);
end;

function TAtlasIdeIssueChecklistsTests.UseFieldTransport(const AText: string; AStatus: Integer):
  TFakeMethodTransport;
const
  cIssue = 'https://beispiel.youtrack.cloud/api/issues/ATL-7';
  cBody = '{"idReadable":"ATL-7","customFields":[{"$type":"TextIssueCustomField","name":"Akzeptanzkriterien",' +
    '"value":{"text":"%s"}}]}';
begin
  Result := TFakeMethodTransport.Create;
  FTransport := Result;
  Result.Answer('GET', cIssue, 200, Format(cBody, [AText]));
  Result.Answer('POST', cIssue, AStatus, '{}');
end;

procedure TAtlasIdeIssueChecklistsTests.ShowFieldIssue(const ATarget: TAtlasTrackerTarget);
var
  mDetails: TAtlasTrackerDetails;
begin
  FContext.Select(TAtlasIssueHistoryEntry.Create(ATarget, 'ATL-7'));
  FContext.Shown := FContext.Current;
  mDetails := TAtlasTrackerDetails.Empty;
  mDetails.Key := 'ATL-7';
  mDetails.Description := cDescription;
  mDetails.TextFields := TArray<TAtlasTrackerTextField>.Create(
    TAtlasTrackerTextField.Create('Akzeptanzkriterien', cDescription));
  FContext.Cache.Put(ATarget, mDetails);
  FView.ShowDetails(mDetails, 0, '', False);
end;

procedure TAtlasIdeIssueChecklistsTests.FieldItemIsWritten;
var
  mTransport: TFakeMethodTransport;
  mDetails: TAtlasTrackerDetails;
begin
  mTransport := UseFieldTransport('- [ ] a\n- [ ] b', 200);
  ShowFieldIssue(YouTrackTarget);
  FChecklists.ToggleField('Akzeptanzkriterien', 1);
  Assert.AreEqual('True;', WaitForEnd);
  Assert.AreEqual('{"customFields":[{"name":"Akzeptanzkriterien","$type":"TextIssueCustomField",' +
    '"value":{"text":"- [ ] a\n- [x] b"}}]}', string.Join('|', mTransport.Bodies));
  Assert.AreEqual('- [ ] a'#10'- [x] b', FView.State.Details.TextFields[0].Text, 'im Fenster');
  Assert.AreEqual(cDescription, FView.State.Details.Description, 'die Beschreibung bleibt');
  Assert.IsTrue(FContext.Cache.Get(YouTrackTarget, 'ATL-7', TAtlasIdeIssueContext.NowUtc, mDetails));
  Assert.AreEqual('- [ ] a'#10'- [x] b', mDetails.TextFields[0].Text, 'im Zwischenspeicher');
  Assert.AreEqual(cDescription, mDetails.Description);
  FChecklists.ToggleField('Fremd', 0);
  FChecklists.ToggleField('Akzeptanzkriterien', 2);
  Assert.AreEqual(1, Integer(Length(mTransport.Bodies)), 'unbekanntes Feld, unbekannter Punkt');
end;

procedure TAtlasIdeIssueChecklistsTests.FieldGetsNewItem;
var
  mTransport: TFakeMethodTransport;
begin
  mTransport := UseFieldTransport('- [ ] a\n- [ ] b', 200);
  ShowFieldIssue(YouTrackTarget);
  FChecklists.AddFieldTask('Akzeptanzkriterien');
  Assert.AreEqual('True;', WaitForEnd);
  Assert.AreEqual(1, FAsked);
  Assert.AreEqual(1, Integer(Length(mTransport.Bodies)));
  Assert.AreEqual('- [ ] a'#10'- [ ] b'#10'- [ ] neu', FView.State.Details.TextFields[0].Text);
end;

procedure TAtlasIdeIssueChecklistsTests.ChangedFieldIsNotOverwritten;
var
  mTransport: TFakeMethodTransport;
begin
  mTransport := UseFieldTransport('- [ ] anders', 200);
  ShowFieldIssue(YouTrackTarget);
  FChecklists.ToggleField('Akzeptanzkriterien', 0);
  Assert.AreEqual('False;', WaitForEnd);
  Assert.AreEqual(0, Integer(Length(mTransport.Bodies)));
  Assert.AreEqual('ATL-7;', FReloaded);
  Assert.AreNotEqual('', FChecklists.TakeNotice);
end;

procedure TAtlasIdeIssueChecklistsTests.FieldWithoutRight;
begin
  UseFieldTransport('- [ ] a\n- [ ] b', 403);
  ShowFieldIssue(YouTrackTarget);
  FChecklists.ToggleField('Akzeptanzkriterien', 0);
  Assert.AreEqual('False;', WaitForEnd);
  Assert.IsTrue(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags);
  Assert.AreEqual(cDescription, FView.State.Details.TextFields[0].Text);
  FView.SetFlag(TAtlasIssueFlag.ChecklistReadOnly, False);
  ShowFieldIssue(GitHubTarget);
  FWrites := '';
  FChecklists.ToggleField('Akzeptanzkriterien', 0);
  Assert.AreEqual('', FWrites, 'GitHub kennt keine Textfelder');
  Assert.IsTrue(TAtlasIssueFlag.ChecklistReadOnly in FView.Flags);
end;

procedure TAtlasIdeIssueChecklistsTests.OpenAcceptanceText;
var
  mDetails: TAtlasTrackerDetails;
  mSource: TAtlasSettingsSource;
  mSettings: TAtlasPluginSettings;
  mLanguage: TAtlasLanguage;

  function TextOf(const AText: string): string;
  begin
    mDetails.TextFields := TArray<TAtlasTrackerTextField>.Create(
      TAtlasTrackerTextField.Create('Testanleitung', '- [ ] offen'),
      TAtlasTrackerTextField.Create('Akzeptanzkriterien', AText));
    FContext.Cache.Put(YouTrackTarget, mDetails);
    Result := FChecklists.OpenAcceptance(YouTrackTarget, 'ATL-7');
  end;

begin
  mSource := TAtlasSettings.Source;
  mSettings := TAtlasPluginSettings.Defaults;
  mLanguage := TAtlasStrings.Language;
  try
    TAtlasStrings.Language := TAtlasLanguage.German;
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    Assert.AreEqual('', FChecklists.OpenAcceptance(YouTrackTarget, 'ATL-7'), 'nie geladen');
    mDetails := TAtlasTrackerDetails.Empty;
    mDetails.Key := 'ATL-7';
    mDetails.Description := cDescription;
    Assert.AreEqual('2 von 3 Akzeptanzkriterien sind noch offen.', TextOf('- [x] a'#10'- [ ] b'#10'- [ ] c'));
    Assert.AreEqual('1 von 2 Akzeptanzkriterien ist noch offen.', TextOf('- [x] a'#10'- [ ] b'));
    Assert.AreEqual('', TextOf('- [x] a'), 'alles erledigt');
    Assert.AreEqual('', TextOf('Nur Text'), 'keine Punkte');
    PutSetting(mSettings, 'IssuesPreviewChecklists', False);
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    Assert.AreEqual('', TextOf('- [ ] a'), 'Checklisten aus');
    PutSetting(mSettings, 'IssuesPreviewChecklists', True);
    PutSetting(mSettings, 'IssuesPreviewTextFields', False);
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    Assert.AreEqual('', TextOf('- [ ] a'), 'Textfelder aus');
  finally
    TAtlasStrings.Language := mLanguage;
    TAtlasSettings.Use(mSource);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueChecklistsTests);

end.
