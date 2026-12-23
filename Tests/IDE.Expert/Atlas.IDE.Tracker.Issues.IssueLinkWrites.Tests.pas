/// <summary>Tests zum Anlegen und Verknüpfen aus dem Fenster „Atlas-Issue“ (Atlas.IDE.Tracker.Issues.IssueLinkWrites).
/// </summary>
/// <remarks>Fenster und Dialoge sind Ersatz im Speicher; Kontext und Anbieter sind echt. Jeder Auftrag fragt nach dem
/// Transport seines Trackers und endet ohne ihn sofort, wie ohne Token.</remarks>
unit Atlas.IDE.Tracker.Issues.IssueLinkWrites.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.IssueContext,
  Atlas.IDE.Tracker.Issues.IssueLinkWrites,
  Atlas.IDE.Tracker.Issues.Contract.IssueView;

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
    /// <summary>Gefragte Dialoge und danach der Tracker des Auftrags, mit „|“ getrennt.</summary>
    FLog: string;
    /// <summary>Einträge seit dem letzten Aufruf.</summary>
    function TakeLog: string;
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
  end;

implementation

uses
  System.SysUtils,
  Atlas.Core.Tracker.TestSupport,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract.Links,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.IDE.Tracker.Issues.IssueView.TestSupport,
  Atlas.IDE.Tracker.Issues.Providers.GitHub,
  Atlas.IDE.Tracker.Issues.Views;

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
    function LinkIssue(const AKey, AProvider: string; out AKind: TAtlasTrackerLinkKind;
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

function TFakeLinkDialogs.LinkIssue(const AKey, AProvider: string; out AKind: TAtlasTrackerLinkKind;
  out AOtherKey: string): Boolean;
begin
  FTests.FLog := FTests.FLog + 'Verknüpfen ' + AKey + ' bei ' + AProvider + '|';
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
  FView := TFakeIssueView.Create;
  mWindows := Default(TAtlasTrackerWindows);
  mWindows.Issue := TFakeIssueWindow.Create(FView);
  mWindows.Links := TFakeLinkDialogs.Create(Self);
  TAtlasTrackerViews.Use(mWindows);
  FContext := TAtlasIdeIssueContext.Create(nil,
    function(const AProvider: string): IAtlasTrackerProvider
    begin
      Result := TAtlasGitHubTracker.Create;
    end,
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      FLog := FLog + ATarget.Project + '|';
      Result := nil;
    end, '');
  FContext.Start;
  FWrites := TAtlasIdeIssueLinkWrites.Create(FContext, nil);
end;

procedure TAtlasIdeIssueLinkWritesTests.TearDown;
begin
  FreeAndNil(FWrites);
  FreeAndNil(FContext);
  FView := nil;
  FLog := '';
  TAtlasTrackerViews.Use(Default(TAtlasTrackerWindows));
end;

function TAtlasIdeIssueLinkWritesTests.TakeLog: string;
begin
  Result := FLog;
  FLog := '';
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
  Assert.AreEqual('Verknüpfen #42 bei github|beispiel/atlas|', TakeLog);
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

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdeIssueLinkWritesTests);

end.
