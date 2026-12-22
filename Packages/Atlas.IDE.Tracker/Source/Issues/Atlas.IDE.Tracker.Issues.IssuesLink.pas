/// <summary>Verbindung der Dienste von „Meine Issues“ untereinander: was ihre Hooks vom Besitzer brauchen.</summary>
/// <remarks>
/// Aus Atlas.IDE.Tracker.Issues.IssuesServices gelöst (#2437): der Satz der laufenden Dienste und TAtlasIssuesLink,
/// über den die Hooks (Atlas.IDE.Tracker.Issues.IssuesHooks, …IssuesPreviewHooks) sie rufen. Die Verbindung hält den
/// Besitzer, bis Stop die Dienste löst.</remarks>
unit Atlas.IDE.Tracker.Issues.IssuesLink;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Tracker.Issues.IssuePreview,
  Atlas.IDE.Tracker.Issues.IdeAttach,
  Atlas.IDE.Tracker.Issues.IdeNotify,
  Atlas.IDE.Tracker.Issues.IdeBoard,
  Atlas.IDE.Tracker.Issues.IdeFlowMap,
  Atlas.IDE.Tracker.Issues.IdePaletteSearch,
  Atlas.IDE.Tracker.Issues.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.SprintTile,
  Atlas.IDE.Tracker.Issues.IdeReopened,
  Atlas.IDE.Tracker.Issues.IdeFinish,
  Atlas.IDE.Tracker.Issues.IssuesRights,
  Atlas.IDE.Tracker.Issues.IssuesStars,
  Atlas.IDE.Tracker.Issues.IdeCommentGroups,
  Atlas.IDE.Tracker.Issues.IssuesTracking,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Base.Foundation.Tests;

type
  /// <summary>Die laufenden Dienste; nil vor Start bzw. nach Stop. Rights und Tracking leben so lange wie der Besitzer.
  /// </summary>
  TAtlasIssuesServiceSet = record
    /// <summary>Vorschau „Atlas-Issue“ (#1264).</summary>
    Preview: TAtlasIdeIssuePreview;
    /// <summary>Fenster „Atlas-Board“ (#1272).</summary>
    Board: TAtlasIdeBoard;
    /// <summary>Fenster „Atlas-Ablauf“ (#2125).</summary>
    FlowMap: TAtlasIdeFlowMap;
    /// <summary>Sprint-Kachel (#1277).</summary>
    Sprint: TAtlasIdeSprint;
    /// <summary>Tracker nachführen, Zeiterfassung, Statusfeld und „Prüfen“.</summary>
    Tracking: TAtlasIdeIssuesTracking;
    /// <summary>Issues in der Befehlspalette (#1270).</summary>
    Search: TAtlasIdeIssueSearch;
    /// <summary>Hilfe und Entwürfe der Kommentarfelder (#1278).</summary>
    Comments: TAtlasIdeCommentService;
    /// <summary>Meldungen zu meinen Issues (#1271).</summary>
    Notify: TAtlasIdeIssueNotify;
    /// <summary>„An Issue anhängen“ (#1276).</summary>
    Attach: TAtlasIdeIssueAttach;
    /// <summary>Wieder geöffnete Issues (#2127).</summary>
    Reopened: TAtlasIdeIssueReopened;
    /// <summary>Prüfung beim Beenden (#2053).</summary>
    Finish: TAtlasIdeIssueFinish;
    /// <summary>Rechte im Tracker (#2437).</summary>
    Rights: TAtlasIdeIssuesRights;
    /// <summary>Beobachten (#2435); lebt so lange wie der Besitzer.</summary>
    Stars: TAtlasIdeIssuesStars;
    /// <summary>Gruppen für die Sichtbarkeit von Kommentaren (#2436).</summary>
    Groups: TAtlasIdeCommentGroups;
  end;

  /// <summary>Verweis auf den Satz im Besitzer: Die Hooks sehen so jeden später angelegten Dienst.</summary>
  PAtlasIssuesServiceSet = ^TAtlasIssuesServiceSet;

  /// <summary>Was die Hooks der Dienste einfangen: den Besitzer (hält ihn bis Stop), Kontext und Dienste. Services
  /// zeigt auf den Satz im Besitzer.</summary>
  TAtlasIssuesLink = record
    Keep: IInterface;
    Context: TAtlasIdeIssuesContext;
    Services: PAtlasIssuesServiceSet;
    /// <summary>Verbindung zu AServices; hält den Besitzer der Dienste.</summary>
    class function Create(AContext: TAtlasIdeIssuesContext;
      AServices: PAtlasIssuesServiceSet): TAtlasIssuesLink; static;
    /// <summary>Anbieter zum Namen AName; nil nach Stop.</summary>
    function Provider(const AName: string): IAtlasTrackerProvider;
    /// <summary>Transport des Anbieters AProvider für ATarget; nil nach Stop.</summary>
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    /// <summary>AText melden.</summary>
    procedure Report(const AText: string);
    /// <summary>Gewähltes Projekt in „Meine Issues“.</summary>
    function Project: string;
    /// <summary>Projekt der Sprint-Kachel: bei „Alle Tracker-Projekte“ (#1928) '', die Kachel kennt nur ein Board.
    /// </summary>
    function BoardProject: string;
    /// <summary>Projekt, dessen Arbeitskopie Branches und Commits zu Issues von ATarget nennt: das mit diesem
    /// Tracker, sonst das aktuelle; bei GitHub nur das erste, denn „#42“ gilt nur im eigenen Repository.</summary>
    function WorkProject(const ATarget: TAtlasTrackerTarget): string;
    /// <summary>„Beginnen“ für AIssue im Projekt mit dem Tracker ATarget; ohne ein solches nichts.</summary>
    procedure Start(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
    /// <summary>„Prüfen …“ (#2126) für AIssue im Projekt mit dem Tracker ATarget; ohne ein solches nichts.
    /// </summary>
    procedure Review(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
    /// <summary>„Beginnen“ möglich, und ein gezeigtes Projekt hat den Tracker ATarget.</summary>
    function CanStart(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Einstellungen des Trackers öffnen.</summary>
    procedure Settings;
    /// <summary>Zuletzt gezeigte Issues von ATarget (#1270).</summary>
    function Recent(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
    /// <summary>Hilfe für das Kommentarfeld AField zu AKey (#1278).</summary>
    function Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist;
    /// <summary>AKey in der Vorschau zeigen.</summary>
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Gibt es die Vorschau, und ist issues.preview an?</summary>
    function PreviewActive: Boolean;
    /// <summary>Ohne Tracker nachführen: ADone mit „nicht eingerichtet“, Ergebnis True.</summary>
    function NoSync(const ADone: TAtlasTrackerSendDone): Boolean;
    /// <summary>Kommentar AComment (Text und Sichtbarkeit) an AKey senden.</summary>
    procedure Comment(const ATarget: TAtlasTrackerTarget; const AKey: string; const AComment: TAtlasTrackerWrite;
      const ADone: TAtlasTrackerSendDone);
    /// <summary>Neue Auswahl, wer einen Kommentar an AKey sieht (#2436); nil ohne Sichtbarkeit beim Tracker.</summary>
    function Audience(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
    /// <summary>Audience als Hook für ein Kommentarfeld.</summary>
    function AudienceHook: TAtlasAudienceHook;
    /// <summary>AKey mir zuweisen.</summary>
    procedure AssignMe(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone);
    /// <summary>issues.syncState an und ATarget beschreibbar?</summary>
    function CanWrite(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Ist AKey bei ATarget das aktuelle Issue des Projekts mit diesem Tracker?</summary>
    function IsActive(const ATarget: TAtlasTrackerTarget; const AKey: string): Boolean;
    /// <summary>AKey bei ATarget beenden, wenn es das aktuelle Issue ist.</summary>
    procedure EndIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Das aktuelle Issue des aktuellen Projekts beenden.</summary>
    procedure EndCurrent;
    /// <summary>„An Issue anhängen“ mit AKey öffnen.</summary>
    procedure Attach(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>issues.attach an?</summary>
    function CanAttach: Boolean;
    /// <summary>Fenster „Atlas-Board“ zeigen.</summary>
    procedure OpenBoard;
    /// <summary>Issues haben sich geändert: Board und Sprint neu laden.</summary>
    procedure Updated;
    /// <summary>Tracker des aktiven Projekts der IDE, sonst der des Bereichs.</summary>
    function ActiveTarget: TAtlasTrackerTarget;
    /// <summary>Aktuelles Issue des Projekts mit dem Tracker aus ActiveTarget; '' ohne.</summary>
    function ActiveKey: string;
    /// <summary>Tests der Projektgruppe (#2644); nil ohne Modul Tests oder ohne Projekt, in dessen Zusammenfassung
    /// die Verknüpfungen stehen.</summary>
    function TestCatalog: IAtlasTestCatalog;
    /// <summary>Projekt, bei dem die Verknüpfungen von AKey mit Tests stehen: eines, das schon welche hat, sonst das
    /// mit dem Tracker ATarget, sonst das aktuelle. So hängen sie nicht am gerade aktiven Projekt.</summary>
    function TestProject(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
    /// <summary>Gemerkte Verknüpfungen von AKey mit Tests (#2644).</summary>
    function TestLinks(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<TAtlasChecklistTestLink>;
    /// <summary>Verknüpfungen von AKey mit Tests beim aktuellen Projekt merken (#2644).</summary>
    procedure SaveTestLinks(const ATarget: TAtlasTrackerTarget; const AKey: string;
      const ALinks: TArray<TAtlasChecklistTestLink>);
    /// <summary>Beschreibung von AKey für die Prüfung beim Beenden (#2053); ohne Vorschau gleich „gibt es nicht“.
    /// </summary>
    procedure Describe(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TProc<Boolean, string>);
    /// <summary>Grund, warum „Beginnen“ für AIssue bei ATarget gesperrt ist (#2437); '' = frei.</summary>
    function StartLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
    /// <summary>Grund, warum „Prüfen …“ für AIssue bei ATarget gesperrt ist (#2437); '' = frei.</summary>
    function ReviewLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
    /// <summary>Optionen von „Beginnen“ aus den Einstellungen.</summary>
    function Options: TAtlasIssuesOptions;
    /// <summary>Tracker des aktuellen Projekts (auch aus der .atlas), dann ATargets; leer vor Start.</summary>
    function WithCurrent(const ATargets: TArray<TAtlasTrackerTarget>): TArray<TAtlasTrackerTarget>;
    /// <summary>Tracker des aktuellen Projekts, dann die persönlichen Verbindungen; je Server zählt die erste.
    /// </summary>
    function NotifyTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Tracker für Issue-Kennungen im Text (#2645): der des aktuellen Projekts (auch aus der .atlas),
    /// dann Tracker-Projekte und Verbindungen aus den Einstellungen.</summary>
    function LinkTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Gemeldetes Issue öffnen: Vorschau am ersten neuen Kommentar, sonst Browser.</summary>
    procedure OpenNotified(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime);
    /// <summary>Die zuletzt abgefragte Liste aus „Meine Issues“ als Vorschläge, ohne Netz.</summary>
    function AttachIssues: TArray<string>;
  end;

implementation

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.IDE.Tracker.Issues.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.IssueCache,
  Atlas.IDE.Tracker.Issues.ChecklistTestStore;

{ TAtlasIssuesLink }

class function TAtlasIssuesLink.Create(AContext: TAtlasIdeIssuesContext;
  AServices: PAtlasIssuesServiceSet): TAtlasIssuesLink;
begin
  Result.Keep := AContext.Actions;
  Result.Context := AContext;
  Result.Services := AServices;
end;

function TAtlasIssuesLink.Provider(const AName: string): IAtlasTrackerProvider;
begin
  Result := nil;
  if Keep <> nil then
  begin
    Result := Context.ProviderOf(AName);
  end;
end;

function TAtlasIssuesLink.Transport(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget): IAtlasCiTransport;
begin
  Result := nil;
  if Keep <> nil then
  begin
    Result := Context.TransportOf(AProvider, ATarget);
  end;
end;

procedure TAtlasIssuesLink.Report(const AText: string);
begin
  if Keep <> nil then
  begin
    Context.Messages.Say(AText);
  end;
end;

function TAtlasIssuesLink.Project: string;
begin
  Result := '';
  if Keep <> nil then
  begin
    Result := Context.Selection.CurrentProject;
  end;
end;

function TAtlasIssuesLink.BoardProject: string;
begin
  Result := '';
  if (Keep <> nil) and not Context.Selection.AllMode then
  begin
    Result := Context.Selection.CurrentProject;
  end;
end;

function TAtlasIssuesLink.WorkProject(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := '';
  if Keep = nil then
  begin
    Exit;
  end;
  Result := Context.Selection.ProjectOf(ATarget);
  if (Result = '') and not SameText(ATarget.Provider, TAtlasTrackerTarget.cGitHub) then
  begin
    Result := Context.Selection.CurrentProject;
  end;
end;

procedure TAtlasIssuesLink.Start(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
begin
  // Issue aus einem anderen Tracker-Projekt (#2645): nie in der Arbeitskopie des gerade gewählten beginnen.
  if (Keep <> nil) and (Context.Actions <> nil) and Context.Selection.FocusOn(ATarget) then
  begin
    Context.Actions.Start(AIssue, Options.Start);
  end;
end;

procedure TAtlasIssuesLink.Review(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
begin
  if (Keep <> nil) and (Services.Tracking.Review <> nil) and Context.Selection.FocusOn(ATarget) then
  begin
    Services.Tracking.Review.Review(AIssue, Options);
  end;
end;

function TAtlasIssuesLink.CanStart(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (Keep <> nil) and Context.CanStart and (Context.Selection.ProjectOf(ATarget) <> '');
end;

procedure TAtlasIssuesLink.Settings;
var
  mSettings: TProc;
begin
  mSettings := nil;
  if Keep <> nil then
  begin
    mSettings := Context.Hooks.Settings;
  end;
  if Assigned(mSettings) then
  begin
    mSettings();
  end;
end;

function TAtlasIssuesLink.Recent(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
begin
  Result := nil;
  if (Keep <> nil) and (Services.Preview <> nil) then
  begin
    Result := Services.Preview.RecentIssues(ATarget);
  end;
end;

function TAtlasIssuesLink.Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string):
  IAtlasCommentAssist;
begin
  Result := nil;
  if (Keep <> nil) and (Services.Comments <> nil) then
  begin
    Result := Services.Comments.Assist(ATarget, AKey, AField);
  end;
end;

procedure TAtlasIssuesLink.Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if (Keep <> nil) and (Services.Preview <> nil) then
  begin
    Services.Preview.Show(ATarget, AKey);
  end;
end;

function TAtlasIssuesLink.PreviewActive: Boolean;
begin
  Result := (Keep <> nil) and (Services.Preview <> nil) and TAtlasIdeIssuePreview.Active;
end;

function TAtlasIssuesLink.NoSync(const ADone: TAtlasTrackerSendDone): Boolean;
begin
  Result := (Keep = nil) or (Services.Tracking.Sync = nil);
  if Result then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
end;

function TAtlasIssuesLink.Audience(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasAudienceChoice;
begin
  Result := nil;
  if (Keep <> nil) and (Services.Groups <> nil) then
  begin
    Result := Services.Groups.Choice(ATarget, AKey);
  end;
end;

function TAtlasIssuesLink.AudienceHook: TAtlasAudienceHook;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := Self;
  Result :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): IAtlasAudienceChoice
    begin
      Result := mLink.Audience(ATarget, AKey);
    end;
end;

procedure TAtlasIssuesLink.Comment(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const AComment: TAtlasTrackerWrite; const ADone: TAtlasTrackerSendDone);
begin
  if not NoSync(ADone) then
  begin
    Services.Tracking.Sync.SendComment(Context.ProviderOf(ATarget.Provider), ATarget, AKey, AComment, ADone);
  end;
end;

procedure TAtlasIssuesLink.AssignMe(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TAtlasTrackerSendDone);
var
  mChange: TAtlasTrackerWrite;
begin
  if NoSync(ADone) then
  begin
    Exit;
  end;
  // Derselbe Schreibweg wie „Beginnen“ (#1266), mit dem Benutzerfeld der Verbindung.
  mChange := TAtlasTrackerWrite.Empty;
  mChange.AssigneeField := TAtlasIdeTrackerSync.Options(ATarget).AssigneeField;
  mChange.Assign := TAtlasTrackerAssign.Me;
  Services.Tracking.Sync.Apply(Context.ProviderOf(ATarget.Provider), ATarget, AKey, mChange, ADone);
end;

function TAtlasIssuesLink.CanWrite(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (Keep <> nil) and (Services.Tracking.Sync <> nil) and
    Services.Tracking.Sync.Enabled(Context.ProviderOf(ATarget.Provider), ATarget);
end;

function TAtlasIssuesLink.IsActive(const ATarget: TAtlasTrackerTarget; const AKey: string): Boolean;
begin
  Result := (Keep <> nil) and (AKey <> '') and
    SameText(Context.Selection.ActiveKeyOf(Context.Selection.ProjectOf(ATarget)), AKey);
end;

procedure TAtlasIssuesLink.EndIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if IsActive(ATarget, AKey) and (Context.Actions <> nil) and Context.Selection.FocusOn(ATarget) then
  begin
    Context.Actions.EndActive;
  end;
end;

procedure TAtlasIssuesLink.EndCurrent;
begin
  if (Keep <> nil) and (Context.Actions <> nil) and (Context.ActiveKey <> '') then
  begin
    Context.Actions.EndActive;
  end;
end;

procedure TAtlasIssuesLink.Attach(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if (Keep <> nil) and (Services.Attach <> nil) then
  begin
    Services.Attach.Execute(ATarget, AKey);
  end;
end;

function TAtlasIssuesLink.CanAttach: Boolean;
begin
  Result := (Keep <> nil) and (Services.Attach <> nil) and TAtlasIdeIssueAttach.Active;
end;

procedure TAtlasIssuesLink.OpenBoard;
begin
  if (Keep <> nil) and (Services.Board <> nil) then
  begin
    Services.Board.Show;
  end;
end;

procedure TAtlasIssuesLink.Updated;
begin
  if Keep = nil then
  begin
    Exit;
  end;
  // Das Board lädt nur, wenn es sichtbar ist; der Sprint lädt sofort neu.
  if Services.Board <> nil then
  begin
    Services.Board.Refresh;
  end;
  if Services.Sprint <> nil then
  begin
    Services.Sprint.IssuesFetched(True);
  end;
end;

function TAtlasIssuesLink.ActiveTarget: TAtlasTrackerTarget;
begin
  // Tracker wie „Issue anzeigen …“: aktives Projekt der IDE, sonst das des Bereichs.
  Result := Default(TAtlasTrackerTarget);
  if Keep <> nil then
  begin
    Context.ActiveTarget(Result);
  end;
end;

function TAtlasIssuesLink.ActiveKey: string;
begin
  Result := '';
  if Keep <> nil then
  begin
    Result := Context.Selection.ActiveKeyOf(Context.Selection.ProjectOf(ActiveTarget));
  end;
end;

function TAtlasIssuesLink.TestCatalog: IAtlasTestCatalog;
begin
  Result := nil;
  if (Keep <> nil) and (Context.Selection.CurrentProject <> '') and Assigned(Context.Hooks.TestCatalog) then
  begin
    Result := Context.Hooks.TestCatalog();
  end;
end;

function TAtlasIssuesLink.TestProject(const ATarget: TAtlasTrackerTarget; const AKey: string): string;
var
  mContext: TAtlasIdeIssuesContext;
begin
  Result := '';
  if Keep = nil then
  begin
    Exit;
  end;
  mContext := Context;
  Result := TAtlasChecklistTestStore.HomeOf(mContext.Selection.Known,
    function(const AProject: string): TArray<TAtlasIssueTestLinks>
    begin
      Result := mContext.StateOf(AProject).Tests;
    end, TAtlasTrackerIssueCache.TrackerId(ATarget), AKey);
  if Result = '' then
  begin
    Result := WorkProject(ATarget);
  end;
  if Result = '' then
  begin
    Result := mContext.Selection.CurrentProject;
  end;
end;

function TAtlasIssuesLink.TestLinks(const ATarget: TAtlasTrackerTarget; const AKey: string):
  TArray<TAtlasChecklistTestLink>;
var
  mProject: string;
begin
  Result := nil;
  mProject := TestProject(ATarget, AKey);
  if mProject <> '' then
  begin
    Result := TAtlasChecklistTestStore.LinksOf(Context.StateOf(mProject).Tests,
      TAtlasTrackerIssueCache.TrackerId(ATarget), AKey);
  end;
end;

procedure TAtlasIssuesLink.SaveTestLinks(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ALinks: TArray<TAtlasChecklistTestLink>);
var
  mProject: string;
  mState: TAtlasIssuesState;
begin
  mProject := TestProject(ATarget, AKey);
  if mProject <> '' then
  begin
    mState := Context.StateOf(mProject);
    TAtlasChecklistTestStore.Put(mState.Tests, TAtlasTrackerIssueCache.TrackerId(ATarget), AKey, ALinks);
    Context.SaveState(mProject, mState);
  end;
end;

function TAtlasIssuesLink.StartLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
begin
  Result := '';
  if Keep <> nil then
  begin
    Result := Services.Rights.StartLock(ATarget, AIssue);
  end;
end;

function TAtlasIssuesLink.ReviewLock(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue): string;
begin
  Result := '';
  if Keep <> nil then
  begin
    Result := Services.Rights.ReviewLock(ATarget, AIssue);
  end;
end;

procedure TAtlasIssuesLink.Describe(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TProc<Boolean, string>);
var
  mDone: TProc<Boolean, string>;
begin
  if (Keep = nil) or (Services.Preview = nil) then
  begin
    ADone(False, '');
    Exit;
  end;
  mDone := ADone;
  Services.Preview.Parts.Lookups.Lookup(ATarget, AKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    begin
      mDone(ASucceeded, ADetails.Description);
    end);
end;

function TAtlasIssuesLink.Options: TAtlasIssuesOptions;
begin
  Result := TAtlasIdeIssuesTargets.IssuesOptions((Keep <> nil) and (Services.Preview <> nil));
end;

function TAtlasIssuesLink.WithCurrent(const ATargets: TArray<TAtlasTrackerTarget>):
  TArray<TAtlasTrackerTarget>;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := nil;
  if (Keep = nil) or not Context.Started then
  begin
    Exit;
  end;
  mTarget := Context.TargetOf(Context.Selection.CurrentProject);
  if mTarget.Server <> '' then
  begin
    Result := Result + [mTarget];
  end;
  Result := Result + ATargets;
end;

function TAtlasIssuesLink.NotifyTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := WithCurrent(TAtlasIdeIssuesTargets.ConnectionTargets);
end;

function TAtlasIssuesLink.LinkTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := WithCurrent(TAtlasIdeIssuesTargets.LinkTargets);
end;

procedure TAtlasIssuesLink.OpenNotified(const ATarget: TAtlasTrackerTarget; const AKey: string;
  AAnchor: TDateTime);
var
  mProvider: IAtlasTrackerProvider;
begin
  if (Keep = nil) or not Context.Started then
  begin
    Exit;
  end;
  // Mit issues.preview in „Atlas-Issue“ am ersten neuen Kommentar, sonst im Browser.
  if (Services.Preview <> nil) and TAtlasIdeIssuePreview.Active then
  begin
    Services.Preview.Show(ATarget, AKey, AAnchor);
    Exit;
  end;
  mProvider := Context.ProviderOf(ATarget.Provider);
  if mProvider <> nil then
  begin
    TAtlasIdeIssuesTargets.OpenPage(mProvider.IssuePage(ATarget, AKey));
  end;
end;

function TAtlasIssuesLink.AttachIssues: TArray<string>;
var
  mData: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
begin
  Result := nil;
  if (Keep = nil) or not Context.Started or (Context.Actions = nil) then
  begin
    Exit;
  end;
  mData := Context.Actions.ViewOf(Context.Selection.CurrentProject);
  for mIssue in mData.Items do
  begin
    Result := Result + [Trim(mIssue.Key + ' ' + mIssue.Title)];
  end;
end;

end.
