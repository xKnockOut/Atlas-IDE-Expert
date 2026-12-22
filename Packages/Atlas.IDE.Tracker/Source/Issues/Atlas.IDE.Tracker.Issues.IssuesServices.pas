/// <summary>Dienste von „Meine Issues“: Vorschau, Board, Sprint, Tracker nachführen, Zeiterfassung, Palette,
/// Meldungen.</summary>
/// <remarks>
/// Dienste von „Meine Issues“ (aus Atlas.IDE.Tracker.Issues.IdeMyIssues gelöst, #1455):
/// Vorschau „Atlas-Issue“ (#1264), Board (#1272), Sprint-Kachel (#1277),
/// Tracker nachführen (#1266), Zeiterfassung (#1267), Issues in der
/// Befehlspalette (#1270), Kommentar-Editor (#1278), Meldungen zu meinen Issues
/// (#1271), „An Issue anhängen“ (#1276), wieder geöffnete Issues (#2127), der Zustand im Statusfeld (#2124), die
/// Prüfung beim Beenden (#2053) und die Rechte im Tracker (#2437). Alle mit Anbieter und Transport aus
/// dem Kontext; ihre Hooks halten den Besitzer (TAtlasIssuesLink.Keep), Stop
/// löst den Ring. Die Arbeit am aktuellen Issue (Nachführen, Zeit, Statusfeld,
/// „Prüfen“) liegt in Atlas.IDE.Tracker.Issues.IssuesTracking.</remarks>
unit Atlas.IDE.Tracker.Issues.IssuesServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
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
  Atlas.IDE.Tracker.Issues.IssuesTracking,
  Atlas.IDE.Tracker.Issues.IssuesContext,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  TAtlasIdeIssuesServices = class
  private
    FContext: TAtlasIdeIssuesContext;
    FPreview: TAtlasIdeIssuePreview;
    FBoard: TAtlasIdeBoard;
    FFlowMap: TAtlasIdeFlowMap;
    FSprint: TAtlasIdeSprint;
    FTracking: TAtlasIdeIssuesTracking;
    FSearch: TAtlasIdeIssueSearch;
    FSearchRef: IInterface;
    FComments: TAtlasIdeCommentService;
    FNotify: TAtlasIdeIssueNotify;
    FAttach: TAtlasIdeIssueAttach;
    FReopened: TAtlasIdeIssueReopened;
    FFinish: TAtlasIdeIssueFinish;
    /// <summary>Rechte im Tracker (#2437).</summary>
    FRights: TAtlasIdeIssuesRights;
    // Referenzgezählte Dienste: gehalten bis Stop.
    FRefs: TArray<IInterface>;
    /// <summary>Tracker des aktuellen Projekts (auch aus der .atlas), dann ATargets; leer vor Start.</summary>
    function WithCurrent(const ATargets: TArray<TAtlasTrackerTarget>): TArray<TAtlasTrackerTarget>;
    /// <summary>Rechte gelesen: Sperren in Vorschau, Board, „Meine Issues“ und im offenen Dialog neu berechnen.
    /// </summary>
    procedure RightsChanged;
  public
    /// <summary>Dienste über den Kontext AContext.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext);
    destructor Destroy; override;
    /// <summary>Alle Dienste anlegen und starten.</summary>
    procedure Start;
    /// <summary>Alle Dienste stoppen und lösen (zuerst die Zeiterfassung); danach nil.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen oder anderem Projekt.</summary>
    procedure Refresh;
    /// <summary>Optionen von „Beginnen“ aus den Einstellungen.</summary>
    function Options: TAtlasIssuesOptions;
    /// <summary>Issues mit neuen Änderungen (#1271) bei ATarget.</summary>
    function UnseenOf(const ATarget: TAtlasTrackerTarget): TArray<string>;
    /// <summary>Tracker des aktuellen Projekts, dann die persönlichen Verbindungen.</summary>
    function NotifyTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Tracker für Issue-Kennungen im Text (#2645): der des aktuellen Projekts (auch aus der .atlas),
    /// dann Tracker-Projekte und Verbindungen aus den Einstellungen.</summary>
    function LinkTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Gemeldetes Issue öffnen: Vorschau am ersten neuen Kommentar, sonst Browser.</summary>
    procedure OpenNotified(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime);
    /// <summary>Die zuletzt abgefragte Liste aus „Meine Issues“ als Vorschläge, ohne Netz.</summary>
    function AttachIssues: TArray<string>;
    /// <summary>Aktuelles Issue begonnen oder beendet: Vorschau und Board nachziehen.</summary>
    procedure ActiveChanged;
    /// <summary>Vorschau-Steuerung (nil vor Start bzw. nach Stop).</summary>
    property Preview: TAtlasIdeIssuePreview read FPreview;
    /// <summary>Fenster „Atlas-Board“ (#1272; nil vor Start bzw. nach Stop).</summary>
    property Board: TAtlasIdeBoard read FBoard;
    /// <summary>Steuerung des Fensters „Atlas-Ablauf“.</summary>
    property FlowMap: TAtlasIdeFlowMap read FFlowMap;
    /// <summary>Sprint-Kachel (#1277; nil vor Start bzw. nach Stop).</summary>
    property Sprint: TAtlasIdeSprint read FSprint;
    /// <summary>Tracker nachführen, Zeiterfassung, Statusfeld und „Prüfen“ (#1266, #1267, #2124, #2126).</summary>
    property Tracking: TAtlasIdeIssuesTracking read FTracking;
    /// <summary>Quelle der Befehlspalette für Issues (#1270); nil vor Start bzw. nach Stop.</summary>
    property PaletteSearch: TAtlasIdeIssueSearch read FSearch;
    /// <summary>Meldungen zu meinen Issues (#1271; nil vor Start bzw. nach Stop).</summary>
    property Notify: TAtlasIdeIssueNotify read FNotify;
    /// <summary>„An Issue anhängen“ (#1276; nil vor Start bzw. nach Stop).</summary>
    property Attach: TAtlasIdeIssueAttach read FAttach;
    /// <summary>Wieder geöffnete Issues (#2127; nil vor Start bzw. nach Stop).</summary>
    property Reopened: TAtlasIdeIssueReopened read FReopened;
    /// <summary>Prüfung beim Beenden (#2053; nil vor Start bzw. nach Stop).</summary>
    property Finish: TAtlasIdeIssueFinish read FFinish;
    /// <summary>Rechte im Tracker (#2437): Auskunft, Sperre von „Beginnen“, neu lesen.</summary>
    property Rights: TAtlasIdeIssuesRights read FRights;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.CommentEditor,
  Atlas.IDE.Tracker.Issues.Notify,
  Atlas.IDE.Tracker.Issues.Review,
  Atlas.IDE.Tracker.Issues.IdeWorkflow,
  Atlas.IDE.Tracker.Issues.IssueState,
  Atlas.IDE.Tracker.Issues.MyIssues,
  Atlas.IDE.Tracker.Issues.IssueCache,
  Atlas.IDE.Tracker.Issues.ChecklistTestStore,
  Atlas.IDE.Tracker.Issues.Contract.ChecklistTestLinks,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.WorkingCopies,
  Atlas.IDE.Tracker.Issues.Contract.CommentAssist,
  Atlas.IDE.Tracker.Issues.Views,
  Atlas.Plugin.Commands.Palette;

type
  /// <summary>Was die Hooks der Dienste einfangen: den Besitzer (hält ihn bis Stop), Kontext und Dienste.
  /// </summary>
  TAtlasIssuesLink = record
    Keep: IInterface;
    Context: TAtlasIdeIssuesContext;
    Services: TAtlasIdeIssuesServices;
    class function Create(AServices: TAtlasIdeIssuesServices): TAtlasIssuesLink; static;
    function Provider(const AName: string): IAtlasTrackerProvider;
    function Transport(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget):
      IAtlasCiTransport;
    procedure Report(const AText: string);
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
    procedure Settings;
    function Recent(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>;
    function Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist;
    procedure Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
    function PreviewActive: Boolean;
    /// <summary>Ohne Tracker nachführen: ADone mit „nicht eingerichtet“, Ergebnis True.</summary>
    function NoSync(const ADone: TAtlasTrackerSendDone): Boolean;
    procedure Comment(const ATarget: TAtlasTrackerTarget; const AKey, AText: string;
      const ADone: TAtlasTrackerSendDone);
    procedure AssignMe(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone);
    function CanWrite(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Ist AKey bei ATarget das aktuelle Issue des Projekts mit diesem Tracker?</summary>
    function IsActive(const ATarget: TAtlasTrackerTarget; const AKey: string): Boolean;
    /// <summary>AKey bei ATarget beenden, wenn es das aktuelle Issue ist.</summary>
    procedure EndIssue(const ATarget: TAtlasTrackerTarget; const AKey: string);
    /// <summary>Das aktuelle Issue des aktuellen Projekts beenden.</summary>
    procedure EndCurrent;
    procedure Attach(const ATarget: TAtlasTrackerTarget; const AKey: string);
    function CanAttach: Boolean;
    procedure OpenBoard;
    procedure Updated;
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
  end;

{ TAtlasIssuesLink }

class function TAtlasIssuesLink.Create(AServices: TAtlasIdeIssuesServices): TAtlasIssuesLink;
begin
  Result.Keep := AServices.FContext.Actions;
  Result.Context := AServices.FContext;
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
    Context.Actions.Start(AIssue, Services.Options.Start);
  end;
end;

procedure TAtlasIssuesLink.Review(const ATarget: TAtlasTrackerTarget; const AIssue: TAtlasTrackerIssue);
begin
  if (Keep <> nil) and (Services.FTracking.Review <> nil) and Context.Selection.FocusOn(ATarget) then
  begin
    Services.FTracking.Review.Review(AIssue, Services.Options);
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
  if (Keep <> nil) and (Services.FPreview <> nil) then
  begin
    Result := Services.FPreview.RecentIssues(ATarget);
  end;
end;

function TAtlasIssuesLink.Assist(const ATarget: TAtlasTrackerTarget; const AKey, AField: string):
  IAtlasCommentAssist;
begin
  Result := nil;
  if (Keep <> nil) and (Services.FComments <> nil) then
  begin
    Result := Services.FComments.Assist(ATarget, AKey, AField);
  end;
end;

procedure TAtlasIssuesLink.Show(const ATarget: TAtlasTrackerTarget; const AKey: string);
begin
  if (Keep <> nil) and (Services.FPreview <> nil) then
  begin
    Services.FPreview.Show(ATarget, AKey);
  end;
end;

function TAtlasIssuesLink.PreviewActive: Boolean;
begin
  Result := (Keep <> nil) and (Services.FPreview <> nil) and TAtlasIdeIssuePreview.Active;
end;

function TAtlasIssuesLink.NoSync(const ADone: TAtlasTrackerSendDone): Boolean;
begin
  Result := (Keep = nil) or (Services.FTracking.Sync = nil);
  if Result then
  begin
    ADone(TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.NotConfigured, 0, ''));
  end;
end;

procedure TAtlasIssuesLink.Comment(const ATarget: TAtlasTrackerTarget; const AKey, AText: string;
  const ADone: TAtlasTrackerSendDone);
begin
  if not NoSync(ADone) then
  begin
    Services.FTracking.Sync.SendComment(Context.ProviderOf(ATarget.Provider), ATarget, AKey, AText, ADone);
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
  Services.FTracking.Sync.Apply(Context.ProviderOf(ATarget.Provider), ATarget, AKey, mChange, ADone);
end;

function TAtlasIssuesLink.CanWrite(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (Keep <> nil) and (Services.FTracking.Sync <> nil) and
    Services.FTracking.Sync.Enabled(Context.ProviderOf(ATarget.Provider), ATarget);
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
  if (Keep <> nil) and (Services.FAttach <> nil) then
  begin
    Services.FAttach.Execute(ATarget, AKey);
  end;
end;

function TAtlasIssuesLink.CanAttach: Boolean;
begin
  Result := (Keep <> nil) and (Services.FAttach <> nil) and TAtlasIdeIssueAttach.Active;
end;

procedure TAtlasIssuesLink.OpenBoard;
begin
  if (Keep <> nil) and (Services.FBoard <> nil) then
  begin
    Services.FBoard.Show;
  end;
end;

procedure TAtlasIssuesLink.Updated;
begin
  if Keep = nil then
  begin
    Exit;
  end;
  // Das Board lädt nur, wenn es sichtbar ist; der Sprint lädt sofort neu.
  if Services.FBoard <> nil then
  begin
    Services.FBoard.Refresh;
  end;
  if Services.FSprint <> nil then
  begin
    Services.FSprint.IssuesFetched(True);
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

{ Hooks der Dienste }

function CommentHooks(const ALink: TAtlasIssuesLink): TAtlasCommentAssistHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasCommentAssistHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Recent :=
    function(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>
    begin
      Result := mLink.Recent(ATarget);
    end;
  Result.Folder :=
    function: string
    begin
      // Haupt-Arbeitskopie (#1926), sonst der Ordner des Projekts.
      Result := TAtlasIdeTrackerWorkingCopies.FolderOf(mLink.Project);
    end;
  Result.Adapt :=
    function(AAssist: TAtlasIdeCommentAssist): IAtlasCommentAssist
    begin
      Result := nil;
      if (mLink.Keep <> nil) and Assigned(mLink.Context.Hooks.CommentAssist) then
      begin
        Result := mLink.Context.Hooks.CommentAssist(AAssist);
      end;
    end;
end;

/// <summary>Anbieter, Transport, Feld, Meldungen, „Beenden …“ und Kommentar-Editor für Nachführen, Zeit und
/// Statusfeld (#2124) über den Kontext.</summary>
function TrackingHooks(const ALink: TAtlasIssuesLink): TAtlasIdeIssueStateHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIdeIssueStateHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Rights := ALink.Services.Rights.Link;
  Result.Field := ALink.Context.Hooks.TimeStatus;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
  Result.EndIssue :=
    procedure
    begin
      mLink.EndCurrent;
    end;
  Result.Assist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey, AField: string): IAtlasCommentAssist
    begin
      Result := mLink.Assist(ATarget, AKey, AField);
    end;
  Result.EndNotes :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): TArray<string>
    begin
      Result := nil;
      if (mLink.Keep <> nil) and (mLink.Services.FPreview <> nil) then
      begin
        Result := mLink.Services.FPreview.Tests.EndNotes(ATarget, AKey);
      end;
    end;
end;

/// <summary>Zugriff, Beginnen und Anhängen der Vorschau.</summary>
procedure PreviewAccessHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  AHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  AHooks.Credentials :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := (mLink.Keep <> nil) and mLink.Context.CanEnterCredentials and
        mLink.Context.Hooks.Credentials(AProvider, ATarget);
      if Result then
      begin
        mLink.Services.Rights.Reload(ATarget);
      end;
    end;
  AHooks.Rights := ALink.Services.Rights.Link;
  AHooks.StartLock :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.StartLock(ATarget, AIssue);
    end;
  AHooks.Start :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(ATarget, AIssue);
    end;
  AHooks.CanStart :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanStart(ATarget);
    end;
  AHooks.Settings :=
    procedure
    begin
      mLink.Settings;
    end;
  AHooks.Attach :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      mLink.Attach(ATarget, AKey);
    end;
  AHooks.CanAttach :=
    function: Boolean
    begin
      Result := mLink.CanAttach;
    end;
  AHooks.LinkTargets :=
    function: TArray<TAtlasTrackerTarget>
    begin
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := mLink.Services.LinkTargets;
      end;
    end;
end;

/// <summary>Reiter „Entwicklung“, Beenden und Kommentare der Vorschau.</summary>
procedure PreviewWorkHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  // Reiter „Entwicklung“ (#1269): Branches und Commits aus der Arbeitskopie des Projekts zum Issue.
  AHooks.Project :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := mLink.WorkProject(ATarget);
    end;
  AHooks.CanWrite :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanWrite(ATarget);
    end;
  AHooks.IsActive :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): Boolean
    begin
      Result := mLink.IsActive(ATarget, AKey);
    end;
  AHooks.EndIssue :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      mLink.EndIssue(ATarget, AKey);
    end;
  AHooks.Comment :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey, AText: string; const ADone: TAtlasTrackerSendDone)
    begin
      mLink.Comment(ATarget, AKey, AText, ADone);
    end;
  AHooks.CommentAssist :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string): IAtlasCommentAssist
    begin
      Result := mLink.Assist(ATarget, AKey, TAtlasCommentDrafts.cFieldPreview);
    end;
  AHooks.CommentSent :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      if (mLink.Keep <> nil) and (mLink.Services.FComments <> nil) then
      begin
        mLink.Services.FComments.DeleteDraft(ATarget, AKey, TAtlasCommentDrafts.cFieldPreview);
      end;
    end;
end;

/// <summary>„Prüfen …“ in der Vorschau (#2126): Issue im Prüfzustand, nicht das aktuelle.</summary>
procedure PreviewReviewHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.CanReview :=
    function(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue): Boolean
    begin
      Result := (mLink.Keep <> nil) and (mLink.Services.FTracking.Review <> nil) and
        (mLink.Context.Selection.ProjectOf(ATarget) <> '') and not mLink.IsActive(ATarget, AIssue.Key) and
        TAtlasTrackerReview.Offered(AIssue.State, TAtlasIdeTrackerSync.Options(ATarget).ReviewStates);
    end;
  AHooks.Review :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Review(ATarget, AIssue);
    end;
end;

procedure TAtlasIssuesLink.Describe(const ATarget: TAtlasTrackerTarget; const AKey: string;
  const ADone: TProc<Boolean, string>);
var
  mDone: TProc<Boolean, string>;
begin
  if (Keep = nil) or (Services.FPreview = nil) then
  begin
    ADone(False, '');
    Exit;
  end;
  mDone := ADone;
  Services.FPreview.Lookups.Lookup(ATarget, AKey,
    procedure(ASucceeded: Boolean; const ADetails: TAtlasTrackerDetails; AError: TAtlasCiFetchError)
    begin
      mDone(ASucceeded, ADetails.Description);
    end);
end;

/// <summary>Beschreibung für die Prüfung beim Beenden (#2053) über ALink.</summary>
function FinishDescribe(const ALink: TAtlasIssuesLink): TAtlasFinishDescribe;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TProc<Boolean, string>)
    begin
      mLink.Describe(ATarget, AKey, ADone);
    end;
end;

/// <summary>Tests zu den Punkten der Checkliste (#2644).</summary>
procedure PreviewTestHooks(const ALink: TAtlasIssuesLink; var AHooks: TAtlasIssuePreviewHooks);
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  AHooks.Tests.Catalog :=
    function: IAtlasTestCatalog
    begin
      Result := mLink.TestCatalog;
    end;
  AHooks.Tests.Links :=
    function(ATarget: TAtlasTrackerTarget; AKey: string): TArray<TAtlasChecklistTestLink>
    begin
      Result := mLink.TestLinks(ATarget, AKey);
    end;
  AHooks.Tests.Save :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string; ALinks: TArray<TAtlasChecklistTestLink>)
    begin
      mLink.SaveTestLinks(ATarget, AKey, ALinks);
    end;
end;

function PreviewHooks(const ALink: TAtlasIssuesLink): TAtlasIssuePreviewHooks;
begin
  Result := Default(TAtlasIssuePreviewHooks);
  PreviewAccessHooks(ALink, Result);
  PreviewWorkHooks(ALink, Result);
  PreviewReviewHooks(ALink, Result);
  PreviewTestHooks(ALink, Result);
end;

function BoardHooks(const ALink: TAtlasIssuesLink): TAtlasBoardHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasBoardHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := mLink.ActiveTarget;
    end;
  Result.Preview :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      if mLink.PreviewActive then
      begin
        mLink.Show(ATarget, AKey);
      end;
    end;
  Result.Start :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(mLink.ActiveTarget, AIssue);
    end;
  Result.Review :=
    procedure(AIssue: TAtlasTrackerIssue)
    begin
      mLink.Review(mLink.ActiveTarget, AIssue);
    end;
  Result.CanStart :=
    function: Boolean
    begin
      Result := mLink.CanStart(mLink.ActiveTarget);
    end;
  Result.Rights := ALink.Services.Rights.Link;
  Result.StartLock :=
    function(AIssue: TAtlasTrackerIssue): string
    begin
      Result := mLink.StartLock(mLink.ActiveTarget, AIssue);
    end;
  Result.ActiveKey :=
    function: string
    begin
      Result := mLink.ActiveKey;
    end;
  Result.Assign :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; const ADone: TAtlasTrackerSendDone)
    begin
      mLink.AssignMe(ATarget, AKey, ADone);
    end;
  Result.Message :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
end;

function FlowMapHooks(const ALink: TAtlasIssuesLink): TAtlasFlowMapHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasFlowMapHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Target :=
    function: TAtlasTrackerTarget
    begin
      Result := mLink.ActiveTarget;
    end;
  Result.StateField :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := TAtlasIdeTrackerSync.Options(ATarget).StateField;
    end;
  Result.Preview :=
    procedure(ATarget: TAtlasTrackerTarget; AKey: string)
    begin
      if mLink.PreviewActive then
      begin
        mLink.Show(ATarget, AKey);
      end;
    end;
end;

function SprintHooks(const ALink: TAtlasIssuesLink): TAtlasSprintHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasSprintHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Project :=
    function: string
    begin
      Result := mLink.BoardProject;
    end;
  Result.Target :=
    function(AProject: string): TAtlasTrackerTarget
    begin
      Result := TAtlasTrackerTarget.Create('', '', '', '');
      if mLink.Keep <> nil then
      begin
        Result := mLink.Context.TargetOf(AProject);
      end;
    end;
  Result.OpenBoard :=
    procedure
    begin
      mLink.OpenBoard;
    end;
  Result.Filter :=
    procedure(const ACaption: string; const AIssues: TArray<TAtlasTrackerIssue>)
    begin
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.SetFilter(ACaption, AIssues);
      end;
    end;
  Result.CanAssign :=
    function: Boolean
    begin
      Result := (mLink.Keep <> nil) and mLink.Context.CanAssign;
    end;
  Result.Assign :=
    procedure
    begin
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.AssignProject;
      end;
    end;
  Result.Welcome := ALink.Context.Welcome;
end;

/// <summary>AHooks mit den Übergängen des aktuellen Issues (#2124) für die Palette.</summary>
function StateSearchHooks(const ALink: TAtlasIssuesLink; const AHooks: TAtlasIssueSearchHooks):
  TAtlasIssueSearchHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := AHooks;
  Result.States :=
    function(const APattern: string): TArray<TAtlasCommand>
    begin
      Result := nil;
      if (mLink.Keep <> nil) and (mLink.Services.FTracking.IssueState <> nil) then
      begin
        Result := mLink.Services.FTracking.IssueState.PaletteRows(APattern);
      end;
    end;
  Result.StateRun :=
    function(AId: string): Boolean
    begin
      Result := (mLink.Keep <> nil) and (mLink.Services.FTracking.IssueState <> nil) and
        mLink.Services.FTracking.IssueState.PaletteRun(AId);
    end;
end;

function SearchHooks(const ALink: TAtlasIssuesLink): TAtlasIssueSearchHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueSearchHooks);
  Result.Target :=
    function(out ATarget: TAtlasTrackerTarget): IAtlasTrackerProvider
    begin
      ATarget := TAtlasTrackerTarget.Create('', '', '', '');
      Result := nil;
      if (mLink.Keep <> nil) and mLink.Context.Started then
      begin
        Result := mLink.Context.ActiveTarget(ATarget);
      end;
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Show :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string)
    begin
      mLink.Show(ATarget, AKey);
    end;
  Result.PreviewActive :=
    function: Boolean
    begin
      Result := mLink.PreviewActive;
    end;
  Result.Recent :=
    function(const ATarget: TAtlasTrackerTarget): TArray<TAtlasTrackerIssue>
    begin
      Result := mLink.Recent(ATarget);
    end;
  Result.Start :=
    procedure(ATarget: TAtlasTrackerTarget; AIssue: TAtlasTrackerIssue)
    begin
      mLink.Start(ATarget, AIssue);
    end;
  Result.CanStart :=
    function(ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := mLink.CanStart(ATarget);
    end;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
end;

/// <summary>Wieder geöffnet (#2127): Erkennung an der Benachrichtigung über Services.Reopened.</summary>
function NotifyReopenedHook(const ALink: TAtlasIssuesLink): TAtlasIssueNotifyReopenedHook;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result :=
    function(const ATarget: TAtlasTrackerTarget; const ANotice: TAtlasTrackerNotice;
      out AReopen: TAtlasTrackerReopen): Boolean
    begin
      AReopen := Default(TAtlasTrackerReopen);
      Result := (mLink.Keep <> nil) and (mLink.Services.FReopened <> nil) and
        mLink.Services.FReopened.FromNotice(ATarget, ANotice, AReopen);
    end;
end;

function NotifyHooks(const ALink: TAtlasIssuesLink): TAtlasIssueNotifyHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueNotifyHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Targets :=
    function: TArray<TAtlasTrackerTarget>
    begin
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := mLink.Services.NotifyTargets;
      end;
    end;
  Result.Open :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime)
    begin
      if mLink.Keep <> nil then
      begin
        mLink.Services.OpenNotified(ATarget, AKey, AAnchor);
      end;
    end;
  Result.Settings :=
    procedure
    begin
      mLink.Settings;
    end;
  Result.Changed :=
    procedure
    begin
      if (mLink.Keep <> nil) and (mLink.Context.Actions <> nil) then
      begin
        mLink.Context.Actions.UpdateTileInfo;
        mLink.Context.Changed;
      end;
    end;
  Result.Updated :=
    procedure
    begin
      mLink.Updated;
    end;
  Result.Reopened := NotifyReopenedHook(ALink);
end;

function ReopenedHooks(const ALink: TAtlasIssuesLink): TAtlasIssueReopenedHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueReopenedHooks);
  Result.Peek :=
    function(const ATarget: TAtlasTrackerTarget; const AKey: string; out ADetails: TAtlasTrackerDetails): Boolean
    begin
      ADetails := Default(TAtlasTrackerDetails);
      Result := (mLink.Keep <> nil) and (mLink.Services.FPreview <> nil) and
        mLink.Services.FPreview.Lookups.Peek(ATarget, AKey, ADetails);
    end;
  Result.Me :=
    function(const ATarget: TAtlasTrackerTarget): string
    begin
      Result := '';
      if (mLink.Keep <> nil) and (mLink.Services.FNotify <> nil) then
      begin
        Result := mLink.Services.FNotify.LoginOf(ATarget);
      end;
    end;
  Result.Open :=
    procedure(const ATarget: TAtlasTrackerTarget; const AKey: string; AAnchor: TDateTime)
    begin
      if mLink.Keep <> nil then
      begin
        mLink.Services.OpenNotified(ATarget, AKey, AAnchor);
      end;
    end;
end;

function AttachHooks(const ALink: TAtlasIssuesLink): TAtlasIssueAttachHooks;
var
  mLink: TAtlasIssuesLink;
begin
  mLink := ALink;
  Result := Default(TAtlasIssueAttachHooks);
  Result.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := mLink.Provider(AName);
    end;
  Result.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := mLink.Transport(AProvider, ATarget);
    end;
  Result.Issues :=
    function: TArray<string>
    begin
      Result := nil;
      if mLink.Keep <> nil then
      begin
        Result := mLink.Services.AttachIssues;
      end;
    end;
  Result.Rights := ALink.Services.Rights.Link;
  Result.Project :=
    function: string
    begin
      Result := mLink.Project;
    end;
  Result.Report :=
    procedure(AText: string)
    begin
      mLink.Report(AText);
    end;
end;

/// <summary>Die Referenz auf AService lösen (gibt ihn frei, wenn sonst niemand ihn hält).</summary>
procedure DropRef(AServices: TAtlasIdeIssuesServices; AService: TObject);
var
  mIndex: Integer;
begin
  for mIndex := High(AServices.FRefs) downto 0 do
  begin
    if (AServices.FRefs[mIndex] as TObject) = AService then
    begin
      Delete(AServices.FRefs, mIndex, 1);
    end;
  end;
end;

/// <summary>Vorschau, Board und Sprint anhalten (ihre Hooks halten den Besitzer).</summary>
procedure StopViews(AServices: TAtlasIdeIssuesServices);
begin
  if AServices.FPreview <> nil then
  begin
    AServices.FPreview.Stop;
    DropRef(AServices, AServices.FPreview);
  end;
  AServices.FPreview := nil;
  if AServices.FBoard <> nil then
  begin
    AServices.FBoard.Stop;
    DropRef(AServices, AServices.FBoard);
  end;
  AServices.FBoard := nil;
  if AServices.FFlowMap <> nil then
  begin
    AServices.FFlowMap.Stop;
    DropRef(AServices, AServices.FFlowMap);
  end;
  AServices.FFlowMap := nil;
  if AServices.FSprint <> nil then
  begin
    AServices.FSprint.Stop;
    DropRef(AServices, AServices.FSprint);
  end;
  AServices.FSprint := nil;
  AServices.FTracking.Release;
end;

/// <summary>Palettensuche, Kommentare (nach der Vorschau: deren Feld hat den Entwurf gesichert), Meldungen und
/// Anhängen anhalten.</summary>
procedure StopOthers(AServices: TAtlasIdeIssuesServices);
begin
  if AServices.FSearch <> nil then
  begin
    AServices.FSearch.Stop;
  end;
  AServices.FSearch := nil;
  AServices.FSearchRef := nil;
  if AServices.FComments <> nil then
  begin
    AServices.FComments.Stop;
    DropRef(AServices, AServices.FComments);
  end;
  AServices.FComments := nil;
  if AServices.FNotify <> nil then
  begin
    AServices.FNotify.Stop;
    DropRef(AServices, AServices.FNotify);
  end;
  AServices.FNotify := nil;
  if AServices.FAttach <> nil then
  begin
    AServices.FAttach.Stop;
    DropRef(AServices, AServices.FAttach);
  end;
  AServices.FAttach := nil;
  FreeAndNil(AServices.FReopened);
end;

{ TAtlasIdeIssuesServices }

constructor TAtlasIdeIssuesServices.Create(AContext: TAtlasIdeIssuesContext);
begin
  inherited Create;
  FContext := AContext;
  FTracking := TAtlasIdeIssuesTracking.Create(AContext);
  FRights := TAtlasIdeIssuesRights.Create(AContext, FTracking);
end;

destructor TAtlasIdeIssuesServices.Destroy;
begin
  FRights.Free;
  FTracking.Free;
  inherited;
end;

/// <summary>AService in ARefs halten (bis Stop die Liste leert).</summary>
procedure KeepRef(var ARefs: TArray<IInterface>; const AService: IInterface);
begin
  ARefs := ARefs + [AService];
end;

procedure TAtlasIdeIssuesServices.RightsChanged;
begin
  if FPreview <> nil then
  begin
    FPreview.UpdateWrite;
  end;
  if FBoard <> nil then
  begin
    FBoard.UpdateRights;
  end;
  FTracking.UpdateRights;
  // Leiste des Debuggers: „Als Kommentar anhängen“ (#2460).
  TAtlasTrackerViews.KnownErrorsChanged;
  if FContext.Started then
  begin
    FContext.Changed;
  end;
  // Die Rechte kommen auch an, während ein Dialog offen ist.
  if FTracking.Time <> nil then
  begin
    FTracking.Time.RightsChanged;
  end;
  if FAttach <> nil then
  begin
    FAttach.RightsChanged;
  end;
  if Assigned(FContext.Hooks.RightsRead) then
  begin
    FContext.Hooks.RightsRead();
  end;
end;

procedure TAtlasIdeIssuesServices.Start;
var
  mLink: TAtlasIssuesLink;
  mFolder: string;
begin
  mLink := TAtlasIssuesLink.Create(Self);
  // Vor den anderen: deren Hooks fragen die Rechte (#2437).
  FRights.Start(RightsChanged);
  mFolder := TAtlasIdeIssuesTargets.IssuesFolder;
  FreeAndNil(FComments);
  FComments := TAtlasIdeCommentService.Create(CommentHooks(mLink), mFolder);
  KeepRef(FRefs, FComments);
  FTracking.Start(TrackingHooks(mLink));
  // Anhängen vor der Vorschau: deren Knopf „Anhängen …“ ruft es.
  FreeAndNil(FAttach);
  FAttach := TAtlasIdeIssueAttach.Create(AttachHooks(mLink));
  KeepRef(FRefs, FAttach);
  FAttach.Start;
  FreeAndNil(FPreview);
  FPreview := TAtlasIdeIssuePreview.Create(PreviewHooks(mLink), mFolder);
  KeepRef(FRefs, FPreview);
  FPreview.Start;
  FreeAndNil(FBoard);
  FBoard := TAtlasIdeBoard.Create(BoardHooks(mLink), mFolder);
  KeepRef(FRefs, FBoard);
  FBoard.Start;
  FreeAndNil(FFlowMap);
  FFlowMap := TAtlasIdeFlowMap.Create(FlowMapHooks(mLink), mFolder);
  KeepRef(FRefs, FFlowMap);
  FFlowMap.Start;
  FreeAndNil(FSprint);
  FSprint := TAtlasIdeSprint.Create(SprintHooks(mLink), mFolder);
  KeepRef(FRefs, FSprint);
  FSprint.Start;
  FreeAndNil(FSearch);
  FSearch := TAtlasIdeIssueSearch.Create(StateSearchHooks(mLink, SearchHooks(mLink)));
  FSearchRef := FSearch;
  // Vor den Meldungen: deren Hook fragt die Erkennung.
  FreeAndNil(FReopened);
  FReopened := TAtlasIdeIssueReopened.Create(FContext, ReopenedHooks(mLink));
  FreeAndNil(FFinish);
  FFinish := TAtlasIdeIssueFinish.Create(FContext, FinishDescribe(mLink));
  FreeAndNil(FNotify);
  FNotify := TAtlasIdeIssueNotify.Create(NotifyHooks(mLink), mFolder);
  KeepRef(FRefs, FNotify);
  FNotify.Start;
end;

procedure TAtlasIdeIssuesServices.Stop;
begin
  // Zuerst: Der offene Dialog könnte noch beenden.
  FreeAndNil(FFinish);
  FTracking.Stop;
  StopViews(Self);
  StopOthers(Self);
  FRights.Stop;
  FRefs := nil;
end;

procedure TAtlasIdeIssuesServices.Refresh;
begin
  // issues.syncState: Kommentarfeld und „Beenden …“ der Vorschau; issues.checklistTests: Marken der Punkte.
  if FPreview <> nil then
  begin
    FPreview.UpdateWrite;
    FPreview.Tests.Refresh;
  end;
  // issues.board aus: Fenster „Atlas-Board“ zu; issues.rights: Ziehen sperren bzw. freigeben.
  if FBoard <> nil then
  begin
    FBoard.UpdateSettings;
    FBoard.UpdateRights;
  end;
  FTracking.UpdateRights;
  // issues.flowMap aus: Fenster „Atlas-Ablauf“ zu.
  if FFlowMap <> nil then
  begin
    FFlowMap.UpdateSettings;
  end;
  // welcomePage.sprint, issues.sprint.*, anderes Projekt.
  if FSprint <> nil then
  begin
    FSprint.Refresh;
  end;
  // issues.notify umgeschaltet, Abstand oder Umfang geändert.
  if FNotify <> nil then
  begin
    FNotify.Refresh;
  end;
end;

function TAtlasIdeIssuesServices.Options: TAtlasIssuesOptions;
begin
  Result := TAtlasIdeIssuesTargets.IssuesOptions(FPreview <> nil);
end;

function TAtlasIdeIssuesServices.UnseenOf(const ATarget: TAtlasTrackerTarget): TArray<string>;
begin
  Result := nil;
  if FNotify <> nil then
  begin
    Result := FNotify.Unseen(ATarget);
  end;
end;

function TAtlasIdeIssuesServices.WithCurrent(const ATargets: TArray<TAtlasTrackerTarget>):
  TArray<TAtlasTrackerTarget>;
var
  mTarget: TAtlasTrackerTarget;
begin
  Result := nil;
  if not FContext.Started then
  begin
    Exit;
  end;
  mTarget := FContext.TargetOf(FContext.Selection.CurrentProject);
  if mTarget.Server <> '' then
  begin
    Result := Result + [mTarget];
  end;
  Result := Result + ATargets;
end;

function TAtlasIdeIssuesServices.NotifyTargets: TArray<TAtlasTrackerTarget>;
begin
  // Je Server zählt die erste.
  Result := WithCurrent(TAtlasIdeIssuesTargets.ConnectionTargets);
end;

function TAtlasIdeIssuesServices.LinkTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := WithCurrent(TAtlasIdeIssuesTargets.LinkTargets);
end;

procedure TAtlasIdeIssuesServices.OpenNotified(const ATarget: TAtlasTrackerTarget; const AKey: string;
  AAnchor: TDateTime);
var
  mProvider: IAtlasTrackerProvider;
begin
  if not FContext.Started then
  begin
    Exit;
  end;
  // Mit issues.preview in „Atlas-Issue“ am ersten neuen Kommentar, sonst im Browser.
  if (FPreview <> nil) and TAtlasIdeIssuePreview.Active then
  begin
    FPreview.Show(ATarget, AKey, AAnchor);
    Exit;
  end;
  mProvider := FContext.ProviderOf(ATarget.Provider);
  if mProvider <> nil then
  begin
    TAtlasIdeIssuesTargets.OpenPage(mProvider.IssuePage(ATarget, AKey));
  end;
end;

function TAtlasIdeIssuesServices.AttachIssues: TArray<string>;
var
  mData: TAtlasIssuesView;
  mIssue: TAtlasTrackerIssue;
begin
  // Die zuletzt abgefragte Liste aus „Meine Issues“, ohne Netz.
  Result := nil;
  if not FContext.Started or (FContext.Actions = nil) then
  begin
    Exit;
  end;
  mData := FContext.Actions.ViewOf(FContext.Selection.CurrentProject);
  for mIssue in mData.Items do
  begin
    Result := Result + [Trim(mIssue.Key + ' ' + mIssue.Title)];
  end;
end;

procedure TAtlasIdeIssuesServices.ActiveChanged;
begin
  if FPreview <> nil then
  begin
    FPreview.UpdateWrite;
  end;
  if FBoard <> nil then
  begin
    FBoard.UpdateActive;
  end;
end;

end.
