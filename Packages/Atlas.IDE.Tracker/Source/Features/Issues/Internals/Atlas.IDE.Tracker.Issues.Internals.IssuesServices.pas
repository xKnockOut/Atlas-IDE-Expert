/// <summary>Dienste von „Meine Issues“: Vorschau, Board, Sprint, Tracker nachführen, Zeiterfassung, Palette,
/// Meldungen.</summary>
/// <remarks>
/// Dienste von „Meine Issues“ (aus Atlas.IDE.Tracker.Issues.Internals.IdeMyIssues gelöst, #1455):
/// Vorschau „Atlas-Issue“ (#1264), Board (#1272), Ablauf (#2125), Kacheln (Sprint, #1277, und Versionen, auch die im
/// Board), Tracker nachführen (#1266), Zeiterfassung (#1267), Issues in der
/// Befehlspalette (#1270), Kommentar-Editor (#1278), Meldungen zu meinen Issues
/// (#1271), „An Issue anhängen“ (#1276), wieder geöffnete Issues (#2127), der Zustand im Statusfeld (#2124), die
/// Prüfung beim Beenden (#2053), die Rechte im Tracker (#2437), das Beobachten (#2435) und die Gruppen für die
/// Sichtbarkeit von Kommentaren (#2436). Alle mit Anbieter und Transport aus
/// dem Kontext; ihre Hooks halten den Besitzer (TAtlasIssuesLink.Keep), Stop
/// löst den Ring. Die Arbeit am aktuellen Issue (Nachführen, Zeit, Statusfeld,
/// „Prüfen“) liegt in Atlas.IDE.Tracker.Issues.Internals.IssuesTracking, die Kacheln in
/// Atlas.IDE.Tracker.Issues.Internals.IssuesTiles.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.IssuesServices;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Internals.IssuePreview,
  Atlas.IDE.Tracker.Issues.Internals.IdeAttach,
  Atlas.IDE.Tracker.Issues.Internals.IdeNotify,
  Atlas.IDE.Tracker.Issues.Internals.IdeBoard,
  Atlas.IDE.Tracker.Issues.Internals.IdeFlowMap,
  Atlas.IDE.Tracker.Issues.Internals.IdePaletteSearch,
  Atlas.IDE.Tracker.Issues.Internals.IssuesTiles,
  Atlas.IDE.Tracker.Issues.Internals.IdeReopened,
  Atlas.IDE.Tracker.Issues.Internals.IdeFinish,
  Atlas.IDE.Tracker.Issues.Internals.IssuesRights,
  Atlas.IDE.Tracker.Issues.Internals.IssuesStars,
  Atlas.IDE.Tracker.Issues.Internals.IssuesTracking,
  Atlas.IDE.Tracker.Issues.Internals.IssuesContext,
  Atlas.IDE.Tracker.Issues.Internals.IssuesLink,
  Atlas.IDE.Tracker.Issues.Internals.SearchRun,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues;

type
  TAtlasIdeIssuesServices = class
  private
    FContext: TAtlasIdeIssuesContext;
    /// <summary>Die laufenden Dienste; ihre Hooks sehen denselben Satz.</summary>
    FSet: TAtlasIssuesServiceSet;
    /// <summary>Hält die Palettensuche bis Stop.</summary>
    FSearchRef: IInterface;
    // Referenzgezählte Dienste: gehalten bis Stop.
    FRefs: TArray<IInterface>;
    /// <summary>Wert von OnRightsRead.</summary>
    FOnRightsRead: TProc;
    /// <summary>Suchlimit von GitHub für alle Zählungen.</summary>
    FCounting: TAtlasCountBudget;
    /// <summary>Wert von AccessNumber.</summary>
    FAccessNumber: Integer;
    /// <summary>Rechte gelesen: Sperren in Vorschau, Board, „Meine Issues“ und im offenen Dialog neu berechnen.
    /// </summary>
    procedure RightsChanged;
    /// <summary>Stern umgeschaltet: Vorschau und „Meine Issues“ nachziehen.</summary>
    procedure StarsChanged;
  public
    /// <summary>Dienste über den Kontext AContext.</summary>
    constructor Create(AContext: TAtlasIdeIssuesContext);
    destructor Destroy; override;
    /// <summary>Alle Dienste anlegen und starten.</summary>
    procedure Start;
    /// <summary>Alle Dienste stoppen und lösen (zuerst die Prüfung beim Beenden, dann die Arbeit am aktuellen Issue,
    /// danach die Ansichten); danach nil.</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen oder anderem Projekt.</summary>
    procedure Refresh;
    /// <summary>Optionen von „Beginnen“ aus den Einstellungen.</summary>
    function Options: TAtlasIssuesOptions;
    /// <summary>Issues mit neuen Änderungen (#1271) bei ATarget.</summary>
    function UnseenOf(const ATarget: TAtlasTrackerTarget): TArray<string>;
    /// <summary>Aktuelles Issue begonnen oder beendet: Vorschau und Board nachziehen.</summary>
    procedure ActiveChanged;
    /// <summary>Kommentar aus „Atlas-Issue“ an ATarget möglich (issues.preview, issues.syncState, Anbieter)?</summary>
    function CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
    /// <summary>Tracker für Issue-Kennungen im Text (#2645): der des aktuellen Projekts (auch aus der .atlas),
    /// dann Tracker-Projekte und Verbindungen aus den Einstellungen. Leer, solange „Meine Issues“ nicht
    /// läuft.</summary>
    function LinkTargets: TArray<TAtlasTrackerTarget>;
    /// <summary>Token eingetragen oder entfernt: Rechte, Sterne und Gruppen, die mit dem alten gelesen wurden, gelten
    /// nicht mehr.</summary>
    procedure AccessChanged;
    /// <summary>Vorschau-Steuerung (nil vor Start bzw. nach Stop).</summary>
    property Preview: TAtlasIdeIssuePreview read FSet.Preview;
    /// <summary>Fenster „Atlas-Board“ (#1272; nil vor Start bzw. nach Stop).</summary>
    property Board: TAtlasIdeBoard read FSet.Board;
    /// <summary>Steuerung des Fensters „Atlas-Ablauf“.</summary>
    property FlowMap: TAtlasIdeFlowMap read FSet.FlowMap;
    /// <summary>Kacheln neben „Meine Issues“ (Sprint, #1277, und Versionen).</summary>
    property Tiles: TAtlasIdeIssuesTiles read FSet.Tiles;
    /// <summary>Tracker nachführen, Zeiterfassung, Statusfeld und „Prüfen“ (#1266, #1267, #2124, #2126).</summary>
    property Tracking: TAtlasIdeIssuesTracking read FSet.Tracking;
    /// <summary>Quelle der Befehlspalette für Issues (#1270); nil vor Start bzw. nach Stop.</summary>
    property PaletteSearch: TAtlasIdeIssueSearch read FSet.Search;
    /// <summary>Meldungen zu meinen Issues (#1271; nil vor Start bzw. nach Stop).</summary>
    property Notify: TAtlasIdeIssueNotify read FSet.Notify;
    /// <summary>„An Issue anhängen“ (#1276; nil vor Start bzw. nach Stop).</summary>
    property Attach: TAtlasIdeIssueAttach read FSet.Attach;
    /// <summary>Wieder geöffnete Issues (#2127; nil vor Start bzw. nach Stop).</summary>
    property Reopened: TAtlasIdeIssueReopened read FSet.Reopened;
    /// <summary>Prüfung beim Beenden (#2053; nil vor Start bzw. nach Stop).</summary>
    property Finish: TAtlasIdeIssueFinish read FSet.Finish;
    /// <summary>Rechte im Tracker (#2437): Auskunft, Sperre von „Beginnen“, neu lesen.</summary>
    property Rights: TAtlasIdeIssuesRights read FSet.Rights;
    /// <summary>Beobachten von Issues (#2435).</summary>
    property Stars: TAtlasIdeIssuesStars read FSet.Stars;
    /// <summary>Nach jedem Lesen der Rechte (#2437): Der offene Dialog „Issue anlegen“ prüft „Anlegen“ neu.</summary>
    property OnRightsRead: TProc read FOnRightsRead write FOnRightsRead;
    /// <summary>Suchlimit von GitHub für Trefferzahlen und Hinweise zur Unit (#4343).</summary>
    property Counting: TAtlasCountBudget read FCounting;
    /// <summary>Änderungsnummer der Zugänge: wächst, wenn ein Token gespeichert oder entfernt ist.</summary>
    property AccessNumber: Integer read FAccessNumber;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Contract.Environment,
  Atlas.IDE.Tracker.Issues.Internals.IdeCommentAssist,
  Atlas.IDE.Tracker.Issues.Internals.IdeCommentGroups,
  Atlas.IDE.Tracker.Issues.Internals.IssuesHooks,
  Atlas.IDE.Tracker.Issues.Internals.IssuesPreviewHooks;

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

/// <summary>Vorschau, Board und Kacheln anhalten (ihre Hooks halten den Besitzer).</summary>
procedure StopViews(AServices: TAtlasIdeIssuesServices);
begin
  if AServices.FSet.Preview <> nil then
  begin
    AServices.FSet.Preview.Stop;
    DropRef(AServices, AServices.FSet.Preview);
  end;
  AServices.FSet.Preview := nil;
  if AServices.FSet.Board <> nil then
  begin
    AServices.FSet.Board.Stop;
    DropRef(AServices, AServices.FSet.Board);
  end;
  AServices.FSet.Board := nil;
  if AServices.FSet.FlowMap <> nil then
  begin
    AServices.FSet.FlowMap.Stop;
    DropRef(AServices, AServices.FSet.FlowMap);
  end;
  AServices.FSet.FlowMap := nil;
  AServices.FSet.Tiles.Stop;
  AServices.FSet.Tracking.Release;
end;

/// <summary>Palettensuche, Kommentare (nach der Vorschau: deren Feld hat den Entwurf gesichert), Meldungen und
/// Anhängen anhalten.</summary>
procedure StopOthers(AServices: TAtlasIdeIssuesServices);
begin
  if AServices.FSet.Search <> nil then
  begin
    AServices.FSet.Search.Stop;
  end;
  AServices.FSet.Search := nil;
  AServices.FSearchRef := nil;
  if AServices.FSet.Comments <> nil then
  begin
    AServices.FSet.Comments.Stop;
    DropRef(AServices, AServices.FSet.Comments);
  end;
  AServices.FSet.Comments := nil;
  if AServices.FSet.Notify <> nil then
  begin
    AServices.FSet.Notify.Stop;
    DropRef(AServices, AServices.FSet.Notify);
  end;
  AServices.FSet.Notify := nil;
  if AServices.FSet.Attach <> nil then
  begin
    AServices.FSet.Attach.Stop;
    DropRef(AServices, AServices.FSet.Attach);
  end;
  AServices.FSet.Attach := nil;
  FreeAndNil(AServices.FSet.Reopened);
end;

{ TAtlasIdeIssuesServices }

constructor TAtlasIdeIssuesServices.Create(AContext: TAtlasIdeIssuesContext);
begin
  inherited Create;
  FContext := AContext;
  FCounting := TAtlasCountBudget.Create;
  FSet.Tracking := TAtlasIdeIssuesTracking.Create(AContext);
  FSet.Rights := TAtlasIdeIssuesRights.Create(AContext, FSet.Tracking);
  FSet.Stars := TAtlasIdeIssuesStars.Create(AContext, FSet.Rights);
  FSet.Tiles := TAtlasIdeIssuesTiles.Create(AContext, FSet.Rights);
end;

destructor TAtlasIdeIssuesServices.Destroy;
begin
  FSet.Stars.Free;
  FSet.Tiles.Free;
  FSet.Rights.Free;
  FSet.Tracking.Free;
  FCounting.Free;
  inherited;
end;

/// <summary>AService in ARefs halten (bis Stop die Liste leert).</summary>
procedure KeepRef(var ARefs: TArray<IInterface>; const AService: IInterface);
begin
  ARefs := ARefs + [AService];
end;

/// <summary>Sperren in Vorschau, Board, Versionen, Statusfeld und Leiste des Debuggers neu berechnen: Rechte gelesen
/// oder issues.rights umgestellt.</summary>
procedure UpdateLocks(const AViews: IAtlasTrackerViews; const ASet: TAtlasIssuesServiceSet);
begin
  if ASet.Preview <> nil then
  begin
    ASet.Preview.UpdateWrite;
  end;
  if ASet.Board <> nil then
  begin
    ASet.Board.UpdateRights;
  end;
  ASet.Tiles.RightsChanged;
  ASet.Tracking.UpdateRights;
  // Leiste des Debuggers: „Als Kommentar anhängen“ (#2460).
  AViews.KnownErrorsChanged;
end;

procedure TAtlasIdeIssuesServices.RightsChanged;
begin
  UpdateLocks(FContext.Environment.Views, FSet);
  if FContext.Started then
  begin
    FContext.Changed;
  end;
  // Die Rechte kommen auch an, während ein Dialog offen ist.
  if FSet.Tracking.Time <> nil then
  begin
    FSet.Tracking.Time.RightsChanged;
  end;
  if FSet.Attach <> nil then
  begin
    FSet.Attach.RightsChanged;
  end;
  if Assigned(FOnRightsRead) then
  begin
    FOnRightsRead();
  end;
end;

procedure TAtlasIdeIssuesServices.StarsChanged;
begin
  if FSet.Preview <> nil then
  begin
    FSet.Preview.UpdateStar;
  end;
  if FContext.Started then
  begin
    FContext.Changed;
  end;
end;

procedure TAtlasIdeIssuesServices.AccessChanged;
begin
  // Eigene Kacheln der Willkommensseite, die ohne Zugang scheiterten, fragen wieder.
  Inc(FAccessNumber);
  // Sterne, Gruppen und Anmeldename des alten Benutzers gelten nicht mehr.
  if FSet.Notify <> nil then
  begin
    FSet.Notify.AccessChanged;
  end;
  if FSet.Stars.Service <> nil then
  begin
    FSet.Stars.Service.AccessChanged;
  end;
  if FSet.Groups <> nil then
  begin
    FSet.Groups.AccessChanged;
  end;
  if FSet.Preview <> nil then
  begin
    FSet.Preview.AccessChanged;
  end;
  // Zuletzt: meldet die Änderung, dann zeigen alle den neuen Stand.
  FSet.Rights.AccessChanged;
end;

procedure TAtlasIdeIssuesServices.Start;
var
  mLink: TAtlasIssuesLink;
  mFolder: string;
begin
  mLink := TAtlasIssuesLink.Create(FContext, @FSet);
  // Vor den anderen: deren Hooks fragen die Rechte (#2437).
  FSet.Rights.Start(RightsChanged);
  FSet.Stars.Start(StarsChanged);
  FSet.Groups := TAtlasIdeCommentGroups.Create(FSet.Rights.Access(nil));
  KeepRef(FRefs, FSet.Groups);
  mFolder := TAtlasIdeIssuesTargets.IssuesFolder;
  FreeAndNil(FSet.Comments);
  FSet.Comments := TAtlasIdeCommentService.Create(TAtlasIssuesHooks.Comments(mLink), mFolder, FContext.Environment);
  KeepRef(FRefs, FSet.Comments);
  FSet.Tracking.Start(TAtlasIssuesHooks.Tracking(mLink));
  // Anhängen vor der Vorschau: deren Knopf „Anhängen …“ ruft es.
  FreeAndNil(FSet.Attach);
  FSet.Attach := TAtlasIdeIssueAttach.Create(TAtlasIssuesHooks.Attach(mLink), FContext.Environment);
  KeepRef(FRefs, FSet.Attach);
  FSet.Attach.Start;
  FreeAndNil(FSet.Preview);
  FSet.Preview := TAtlasIdeIssuePreview.Create(TAtlasIssuesPreviewHooks.Build(mLink), mFolder, FContext.Environment);
  KeepRef(FRefs, FSet.Preview);
  FSet.Preview.Start;
  // Vor dem Board: Es fragt beim Verdrahten seines Fensters nach der Quelle der Versionen.
  FSet.Tiles.Start(mFolder, TAtlasIssuesHooks.OpenBoard(mLink), TAtlasIssuesHooks.Reload(mLink));
  FreeAndNil(FSet.Board);
  FSet.Board := TAtlasIdeBoard.Create(TAtlasIssuesHooks.Board(mLink), mFolder, FContext.Environment);
  KeepRef(FRefs, FSet.Board);
  FSet.Board.Start;
  FreeAndNil(FSet.FlowMap);
  FSet.FlowMap := TAtlasIdeFlowMap.Create(TAtlasIssuesHooks.FlowMap(mLink), mFolder, FContext.Environment);
  KeepRef(FRefs, FSet.FlowMap);
  FSet.FlowMap.Start;
  FreeAndNil(FSet.Search);
  FSet.Search := TAtlasIdeIssueSearch.Create(TAtlasIssuesHooks.Search(mLink), FContext.Environment);
  FSearchRef := FSet.Search;
  // Vor den Meldungen: deren Hook fragt die Erkennung.
  FreeAndNil(FSet.Reopened);
  FSet.Reopened := TAtlasIdeIssueReopened.Create(FContext, TAtlasIssuesHooks.Reopened(mLink));
  FreeAndNil(FSet.Finish);
  FSet.Finish := TAtlasIdeIssueFinish.Create(FContext, TAtlasIssuesHooks.Describe(mLink));
  FreeAndNil(FSet.Notify);
  FSet.Notify := TAtlasIdeIssueNotify.Create(TAtlasIssuesHooks.Notify(mLink), mFolder, FContext.Environment);
  KeepRef(FRefs, FSet.Notify);
  FSet.Notify.Start;
end;

procedure TAtlasIdeIssuesServices.Stop;
begin
  // Zuerst: Der offene Dialog könnte noch beenden.
  FreeAndNil(FSet.Finish);
  FSet.Tracking.Stop;
  StopViews(Self);
  StopOthers(Self);
  FSet.Stars.Stop;
  if FSet.Groups <> nil then
  begin
    FSet.Groups.Stop;
    FSet.Groups := nil;
  end;
  FSet.Rights.Stop;
  FRefs := nil;
end;

procedure TAtlasIdeIssuesServices.Refresh;
begin
  // issues.checklistTests: Marken der Punkte.
  if FSet.Preview <> nil then
  begin
    FSet.Preview.Parts.Tests.Refresh;
  end;
  // issues.board aus: Fenster „Atlas-Board“ zu.
  if FSet.Board <> nil then
  begin
    FSet.Board.UpdateSettings;
  end;
  // issues.syncState, issues.rights: Kommentarfeld, „Beenden …“, Ziehen, Statusfeld.
  UpdateLocks(FContext.Environment.Views, FSet);
  // issues.flowMap aus: Fenster „Atlas-Ablauf“ zu.
  if FSet.FlowMap <> nil then
  begin
    FSet.FlowMap.UpdateSettings;
  end;
  // welcomePage.sprint, welcomePage.versions, issues.sprint.*, issues.projects, anderes Projekt.
  FSet.Tiles.Refresh;
  // issues.notify umgeschaltet, Abstand oder Umfang geändert.
  if FSet.Notify <> nil then
  begin
    FSet.Notify.Refresh;
  end;
end;

function TAtlasIdeIssuesServices.Options: TAtlasIssuesOptions;
begin
  Result := TAtlasIdeIssuesTargets.IssuesOptions(FSet.Preview <> nil);
end;

function TAtlasIdeIssuesServices.UnseenOf(const ATarget: TAtlasTrackerTarget): TArray<string>;
begin
  Result := nil;
  if FSet.Notify <> nil then
  begin
    Result := FSet.Notify.Unseen(ATarget);
  end;
end;

procedure TAtlasIdeIssuesServices.ActiveChanged;
begin
  if FSet.Preview <> nil then
  begin
    FSet.Preview.UpdateWrite;
  end;
  if FSet.Board <> nil then
  begin
    FSet.Board.UpdateActive;
  end;
end;

function TAtlasIdeIssuesServices.LinkTargets: TArray<TAtlasTrackerTarget>;
begin
  Result := TAtlasIssuesLink.Create(FContext, @FSet).LinkTargets;
end;

function TAtlasIdeIssuesServices.CanComment(const ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := (FSet.Preview <> nil) and TAtlasIdeIssuePreview.Active and (FSet.Tracking.Sync <> nil) and
    FSet.Tracking.Sync.Enabled(FContext.ProviderOf(ATarget.Provider), ATarget);
end;

end.
