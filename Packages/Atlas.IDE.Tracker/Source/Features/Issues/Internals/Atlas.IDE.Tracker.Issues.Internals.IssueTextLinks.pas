/// <summary>Issue-Kennungen im Fenster „Atlas-Issue“ verlinken, ihre Zustände nachladen und Links auflösen.
/// </summary>
/// <remarks>
/// Issue-Kennungen in Beschreibung und Kommentaren des Fensters „Atlas-Issue“ (#2645, issues.preview.issueLinks):
/// verbindet die Erkennung (Atlas.IDE.Tracker.Issues.Internals.TextLinks) und das Nachladen der Zustände
/// (Atlas.IDE.Tracker.Issues.Internals.TextStates) mit dem gezeigten Issue. Der Schalter und die Tracker gelten ab
/// Select, also ab dem nächsten Issue bzw. „Aktualisieren“. Nachgeladen wird erst nach dem frischen Stand des Issues
/// selbst.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssueTextLinks;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Preview,
  Atlas.Plugin.Markdown.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssueContext,
  Atlas.IDE.Tracker.Issues.Internals.IssueLookups,
  Atlas.IDE.Tracker.Issues.Internals.TextLinks,
  Atlas.IDE.Tracker.Issues.Internals.TextStates,
  Atlas.IDE.Tracker.Issues.Contract.Environment;

type
  /// <summary>Kennungen im Text des gezeigten Issues.</summary>
  TAtlasIdeIssueTextLinks = class
  private
    FTargets: TFunc<TArray<TAtlasTrackerTarget>>;
    FStates: TAtlasIssueTextStates;
    /// <summary>Tracker zum gezeigten Issue.</summary>
    FScope: TAtlasIssueTextScope;
    /// <summary>issues.preview.issueLinks beim letzten Select.</summary>
    FEnabled: Boolean;
    /// <summary>Seit Select kam noch kein Load: Das Issue selbst lädt noch.</summary>
    FAwaited: Boolean;
    /// <summary>Cancel traf, solange das Issue selbst noch lud; CatchUp fragt die Zustände ab.</summary>
    FMissed: Boolean;
    /// <summary>Kennungen in Beschreibung und Kommentaren von ADetails.</summary>
    function LinksOf(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueTextLink>;
  public
    /// <summary>Zustände über ALookups; ATargets: Tracker-Projekte und Verbindungen aus den Einstellungen. AViews:
    /// Fenster der IDE.</summary>
    constructor Create(ALookups: TAtlasIdeIssueLookups; const ATargets: TFunc<TArray<TAtlasTrackerTarget>>;
      const AViews: IAtlasTrackerViews);
    destructor Destroy; override;
    /// <summary>Der Text zu AEntry wird gezeigt: Schalter und Tracker lesen, Wartendes des vorigen verwerfen.
    /// </summary>
    procedure Select(const AEntry: TAtlasIssueHistoryEntry);
    /// <summary>ASegments mit Links und Zuständen; aus: unverändert.</summary>
    function Linked(const ASegments: TArray<TAtlasMarkdownSegment>): TArray<TAtlasMarkdownSegment>;
    /// <summary>Fehlende Zustände zu Beschreibung und Kommentaren von ADetails im Hintergrund nachladen.</summary>
    procedure Load(const ADetails: TAtlasTrackerDetails);
    /// <summary>Fenster wieder zu sehen: das mit Cancel abgebrochene Nachladen zu ADetails nachholen, auch wenn Cancel
    /// schon das Laden des Issues traf; sonst nichts.</summary>
    procedure CatchUp(const ADetails: TAtlasTrackerDetails);
    /// <summary>Tracker und Kennung zum Ziel AUrl eines Links; False bei anderen Adressen.</summary>
    function Resolve(const AUrl: string; out ALink: TAtlasIssueTextLink): Boolean;
    /// <summary>Tracker des Issues, das in AHome lag und nach einem Projektwechsel (#2434) AKey heißt.</summary>
    function MovedTo(const AHome: TAtlasTrackerTarget; const AKey: string): TAtlasTrackerTarget;
    /// <summary>Was ein Klick auf den Link AUrl öffnet: bei anderen Adressen die Seite selbst, bei einer Kennung
    /// (ALink) die Vorschau, wenn AContext dort laden kann, sonst ihre Seite im Browser. Nach dem Abmelden und ohne
    /// Tracker zur Kennung nichts.</summary>
    function OpenOf(const AUrl: string; AContext: TAtlasIdeIssueContext; out ALink: TAtlasIssueTextLink):
      TAtlasIssueLinkOpen;
    /// <summary>Nachladen beenden: anderes Issue gewählt, „Abbrechen“ oder Fenster geschlossen.</summary>
    procedure Cancel;
    /// <summary>Nachladen beenden und den Hook lösen (Anhalten).</summary>
    procedure Stop;
  end;

implementation

uses
  Atlas.Plugin.Markdown.Doc,
  Atlas.IDE.Tracker.Issues.Contract.CodeLinks,
  Atlas.IDE.Tracker.Issues.Contract.IssueView,
  Atlas.IDE.Tracker.Issues.Internals.Settings;

/// <summary>Das in AViews gezeigte Issue mit den neuen Zuständen setzen; der Bildlauf bleibt.</summary>
procedure ShowStates(const AViews: IAtlasTrackerViews);
var
  mView: IAtlasIssueView;
begin
  mView := AViews.IssueView;
  if (mView <> nil) and mView.State.HasDetails then
  begin
    mView.ReplaceText('', mView.State.Details.Description);
  end;
end;

{ TAtlasIdeIssueTextLinks }

constructor TAtlasIdeIssueTextLinks.Create(ALookups: TAtlasIdeIssueLookups;
  const ATargets: TFunc<TArray<TAtlasTrackerTarget>>; const AViews: IAtlasTrackerViews);
var
  mLookups: IAtlasIssueLookups;
begin
  inherited Create;
  FTargets := ATargets;
  mLookups := TAtlasIssueLookupsAccess.Create(ALookups);
  FStates := TAtlasIssueTextStates.Create(mLookups,
    procedure
    begin
      ShowStates(AViews);
    end);
end;

destructor TAtlasIdeIssueTextLinks.Destroy;
begin
  FStates.Free;
  inherited Destroy;
end;

procedure TAtlasIdeIssueTextLinks.Select(const AEntry: TAtlasIssueHistoryEntry);
var
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  FStates.Reset;
  FAwaited := True;
  FMissed := False;
  FEnabled := TAtlasTrackerIssuesSettings.Current.IssuesPreviewIssueLinks;
  mTargets := nil;
  if FEnabled and Assigned(FTargets) then
  begin
    mTargets := FTargets();
  end;
  FScope := TAtlasIssueTextScope.Create(AEntry.Target, AEntry.Key, mTargets);
end;

function TAtlasIdeIssueTextLinks.Linked(const ASegments: TArray<TAtlasMarkdownSegment>):
  TArray<TAtlasMarkdownSegment>;
begin
  Result := ASegments;
  if FEnabled then
  begin
    Result := TAtlasIssueTextLinks.Linked(ASegments, FScope,
      function(const ALink: TAtlasIssueTextLink): string
      begin
        Result := FStates.StateOf(ALink);
      end);
  end;
end;

function TAtlasIdeIssueTextLinks.LinksOf(const ADetails: TAtlasTrackerDetails): TArray<TAtlasIssueTextLink>;
var
  mSegments: TArray<TAtlasMarkdownSegment>;
  mComment: TAtlasTrackerComment;
begin
  mSegments := TAtlasMarkdown.Segments(ADetails.Description);
  for mComment in ADetails.Comments do
  begin
    mSegments := mSegments + TAtlasMarkdown.Segments(mComment.Text);
  end;
  Result := TAtlasIssueTextLinks.LinksIn(TAtlasIssueTextLinks.Linked(mSegments, FScope, nil), FScope);
end;

procedure TAtlasIdeIssueTextLinks.Load(const ADetails: TAtlasTrackerDetails);
begin
  FAwaited := False;
  FMissed := False;
  if FEnabled then
  begin
    FStates.Load(LinksOf(ADetails));
  end;
end;

procedure TAtlasIdeIssueTextLinks.CatchUp(const ADetails: TAtlasTrackerDetails);
begin
  if FMissed then
  begin
    Load(ADetails);
  end
  else if FStates.Missed then
  begin
    FStates.CatchUp(LinksOf(ADetails));
  end;
end;

function TAtlasIdeIssueTextLinks.Resolve(const AUrl: string; out ALink: TAtlasIssueTextLink): Boolean;
begin
  Result := TAtlasIssueTextLinks.Resolve(AUrl, FScope, ALink);
end;

function TAtlasIdeIssueTextLinks.MovedTo(const AHome: TAtlasTrackerTarget; const AKey: string): TAtlasTrackerTarget;
var
  mTargets: TArray<TAtlasTrackerTarget>;
begin
  mTargets := nil;
  if Assigned(FTargets) then
  begin
    mTargets := FTargets();
  end;
  Result := TAtlasIssueTextLinks.MovedTo(AHome, AKey, mTargets);
end;

function TAtlasIdeIssueTextLinks.OpenOf(const AUrl: string; AContext: TAtlasIdeIssueContext;
  out ALink: TAtlasIssueTextLink): TAtlasIssueLinkOpen;
begin
  ALink := Default(TAtlasIssueTextLink);
  Result := TAtlasIssueLinkOpen.Page;
  if TAtlasIssueTextLinks.IsIssue(AUrl) then
  begin
    Result := TAtlasIssueLinkOpen.None;
    if AContext.Started and Resolve(AUrl, ALink) then
    begin
      Result := TAtlasIssueLinkOpen.IssuePage;
      if AContext.TransportOf(AContext.ProviderOf(ALink.Target), ALink.Target) <> nil then
      begin
        Result := TAtlasIssueLinkOpen.Preview;
      end;
    end;
  end;
end;

procedure TAtlasIdeIssueTextLinks.Cancel;
begin
  FMissed := FMissed or FAwaited;
  FStates.Cancel;
end;

procedure TAtlasIdeIssueTextLinks.Stop;
begin
  FStates.Reset;
  FTargets := nil;
end;

end.
