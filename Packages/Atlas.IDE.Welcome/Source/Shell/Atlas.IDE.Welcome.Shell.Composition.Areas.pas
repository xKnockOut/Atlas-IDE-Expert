/// <summary>Die Quellen der Bereiche der Atlas-Willkommensseite, die der Steuerung gehören, mit ihren
/// Ansichten.</summary>
/// <remarks>
/// Die Quellen der Bereiche der Atlas-Willkommensseite (#753), die der
/// Steuerung (Atlas.IDE.Welcome.Shell.Commands) gehören: Setzen meldet die Frames an und startet den Bereich,
/// Refresh führt sie nach den Einstellungen nach, Stop hält sie in der
/// Reihenfolge an, die das Beenden der IDE braucht, Release gibt sie frei.
/// Die Steuerung kennt nur die Sicht Atlas.IDE.Welcome.Shell.Areas; hier hängen die
/// Quellen aus Atlas.IDE.Welcome.Adapters. Je Quelle eine Schnittstelle, weil auch die Frames sie so halten.</remarks>
unit Atlas.IDE.Welcome.Shell.Composition.Areas;

interface

uses
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Shell.Areas,
  Atlas.IDE.Welcome.Adapters.WhatsNew,
  Atlas.IDE.Welcome.Adapters.Projects,
  Atlas.IDE.Welcome.Adapters.QuickActions,
  Atlas.IDE.Welcome.Adapters.Trends,
  Atlas.IDE.Welcome.Adapters.Unsaved,
  Atlas.IDE.Welcome.Adapters.Continue,
  Atlas.IDE.Welcome.Adapters.State,
  Atlas.IDE.Welcome.Adapters.Discover,
  Atlas.IDE.Welcome.Adapters.Help,
  Atlas.IDE.Welcome.Adapters.Setup,
  System.SysUtils;

type
  TAtlasIdeWelcomeSources = class(TAtlasIdeWelcomeAreas)
  private type
    TArea = (WhatsNew, Projects, QuickActions, Trends, Unsaved, ContinueWork, State, Discover, Help, Setup);
  private
    // Hält die Quellen am Leben; die Frames halten sie ebenfalls als Schnittstelle.
    FRefs: array[TArea] of IInterface;
    FWhatsNew: TAtlasIdeWhatsNew;
    FProjects: TAtlasIdeProjects;
    FQuickActions: TAtlasIdeQuickActions;
    FTrends: TAtlasIdeTrends;
    FUnsaved: TAtlasIdeUnsaved;
    FContinue: TAtlasIdeContinue;
    FState: TAtlasIdeWelcomeState;
    FDiscover: TAtlasIdeDiscover;
    FHelp: TAtlasIdeHelp;
    FSetup: TAtlasIdeSetup;
    /// <summary>Quelle der Schnellaktionen für einen neuen Frame; sie kommt erst nach „Projekte“ dazu.</summary>
    function ActionsOf: TFunc<IAtlasQuickActionsSource>;
    /// <summary>Setzt die Quelle von „Neu in Atlas“ und startet sie.</summary>
    procedure SetWhatsNew(AValue: TAtlasIdeWhatsNew);
    /// <summary>Setzt die Quelle von „Projekte“ und startet sie.</summary>
    procedure SetProjects(AValue: TAtlasIdeProjects);
    /// <summary>Setzt die Quelle der Schnellaktionen und startet sie; „Projekte“ und „Weiterarbeiten“ zeigen
    /// sie.</summary>
    procedure SetQuickActions(AValue: TAtlasIdeQuickActions);
    /// <summary>Setzt die Quelle von „Projektverlauf“ und startet sie.</summary>
    procedure SetTrends(AValue: TAtlasIdeTrends);
    /// <summary>Setzt die Quelle von „Nicht gesichert“ und startet sie.</summary>
    procedure SetUnsaved(AValue: TAtlasIdeUnsaved);
    /// <summary>Setzt die Quelle von „Weiterarbeiten“ und startet sie.</summary>
    procedure SetContinue(AValue: TAtlasIdeContinue);
    /// <summary>Setzt die Quelle der Zustandskachel und startet sie.</summary>
    procedure SetState(AValue: TAtlasIdeWelcomeState);
    /// <summary>Setzt die Quelle von „Atlas entdecken“ und startet sie.</summary>
    procedure SetDiscover(AValue: TAtlasIdeDiscover);
    /// <summary>Setzt die Quelle von „Hilfe und Rückmeldung“ und startet sie.</summary>
    procedure SetHelp(AValue: TAtlasIdeHelp);
    /// <summary>Setzt die Quelle von „Projekt einrichten“ und startet sie.</summary>
    procedure SetSetup(AValue: TAtlasIdeSetup);
  public
    /// <inheritdoc/>
    procedure Refresh; override;
    /// <inheritdoc/>
    procedure Stop; override;
    /// <inheritdoc/>
    procedure Release; override;
    function News: IAtlasWhatsNewSource; override;
    function NewsActive: Boolean; override;
    function NewsOnTop: Boolean; override;
    procedure AnnounceNews(const AItems: TArray<TAtlasWhatsNewItem>); override;
    procedure ShowNews(AView: TAtlasWhatsNewView); override;
    /// <summary>Karte „Neu in Atlas“ (#756); gehört danach der Steuerung (Start beim Setzen). nil = ohne.</summary>
    property WhatsNew: TAtlasIdeWhatsNew read FWhatsNew write SetWhatsNew;
    /// <summary>Bereich „Projekte“ (#592); gehört danach der Steuerung (Start beim Setzen). nil = ohne.</summary>
    property Projects: TAtlasIdeProjects read FProjects write SetProjects;
    /// <summary>Schnellaktionen (#764); nach Projects und vor dem ersten Sync setzen.</summary>
    property QuickActions: TAtlasIdeQuickActions read FQuickActions write SetQuickActions;
    /// <summary>Bereich „Projektverlauf“ (#758); gehört danach der Steuerung (Start beim Setzen). nil = ohne.
    /// </summary>
    property Trends: TAtlasIdeTrends read FTrends write SetTrends;
    /// <summary>Bereich „Nicht gesichert“ (#762); gehört danach der Steuerung (Start beim Setzen). nil = ohne.
    /// </summary>
    property Unsaved: TAtlasIdeUnsaved read FUnsaved write SetUnsaved;
    /// <summary>Bereich „Weiterarbeiten“ (#755); gehört danach der Steuerung (Start beim Setzen). nil = ohne.
    /// Nicht „Continue“: Das verdeckte in den Methoden die Prozedur System.Continue.</summary>
    property ContinueWork: TAtlasIdeContinue read FContinue write SetContinue;
    /// <summary>Zustandskachel „Atlas“ (#754); gehört danach der Steuerung (Start beim Setzen). nil = ohne.</summary>
    property State: TAtlasIdeWelcomeState read FState write SetState;
    /// <summary>Karte „Atlas entdecken“ (#757); gehört danach der Steuerung (Start beim Setzen). nil = ohne.
    /// </summary>
    property Discover: TAtlasIdeDiscover read FDiscover write SetDiscover;
    /// <summary>Bereich „Hilfe und Rückmeldung“ (#766); gehört danach der Steuerung (Start beim Setzen). nil =
    /// ohne.</summary>
    property Help: TAtlasIdeHelp read FHelp write SetHelp;
    /// <summary>Bereich „Projekt für Atlas einrichten“ (#759); gehört danach der Steuerung (Start beim Setzen).
    /// nil = ohne.</summary>
    property Setup: TAtlasIdeSetup read FSetup write SetSetup;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Shell.Views;

{ TAtlasIdeWelcomeSources }

function TAtlasIdeWelcomeSources.ActionsOf: TFunc<IAtlasQuickActionsSource>;
begin
  Result :=
    function: IAtlasQuickActionsSource
    begin
      Result := FQuickActions;
    end;
end;

procedure TAtlasIdeWelcomeSources.SetWhatsNew(AValue: TAtlasIdeWhatsNew);
begin
  FWhatsNew := AValue;
  FRefs[TArea.WhatsNew] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.News(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetProjects(AValue: TAtlasIdeProjects);
begin
  FProjects := AValue;
  FRefs[TArea.Projects] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Projects(AValue, ActionsOf());
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetQuickActions(AValue: TAtlasIdeQuickActions);
begin
  FQuickActions := AValue;
  FRefs[TArea.QuickActions] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetTrends(AValue: TAtlasIdeTrends);
begin
  FTrends := AValue;
  FRefs[TArea.Trends] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Trends(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetUnsaved(AValue: TAtlasIdeUnsaved);
begin
  FUnsaved := AValue;
  FRefs[TArea.Unsaved] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Unsaved(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetContinue(AValue: TAtlasIdeContinue);
begin
  FContinue := AValue;
  FRefs[TArea.ContinueWork] := AValue;
  if AValue = nil then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasWelcomeAreaViews.ContinueWork(AValue, ActionsOf(),
        function: IAtlasContinueIssuesSource
        begin
          Result := AValue.Issues.Source;
        end);
      AValue.Start;
    end);
end;

procedure TAtlasIdeWelcomeSources.SetState(AValue: TAtlasIdeWelcomeState);
begin
  FState := AValue;
  FRefs[TArea.State] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.State(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetDiscover(AValue: TAtlasIdeDiscover);
begin
  FDiscover := AValue;
  FRefs[TArea.Discover] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Discover(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetHelp(AValue: TAtlasIdeHelp);
begin
  FHelp := AValue;
  FRefs[TArea.Help] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Help(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.SetSetup(AValue: TAtlasIdeSetup);
begin
  FSetup := AValue;
  FRefs[TArea.Setup] := AValue;
  if AValue <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.WelcomePage,
      procedure
      begin
        TAtlasWelcomeAreaViews.Setup(AValue);
        AValue.Start;
      end);
  end;
end;

procedure TAtlasIdeWelcomeSources.Refresh;
begin
  // Titel und Reihenfolge der Karte „Neu in Atlas“ nach den Einstellungen (welcomePage.whatsNew).
  if FWhatsNew <> nil then
  begin
    FWhatsNew.Refresh;
  end;
  // Karte „Atlas entdecken“: eingeschaltete Funktionen und welcomePage.discover (#757).
  if FDiscover <> nil then
  begin
    FDiscover.Refresh;
  end;
  // Bereich „Hilfe und Rückmeldung“: welcomePage.help und keys.overview (#766).
  if FHelp <> nil then
  begin
    FHelp.Refresh;
  end;
  // Bereich „Projekt für Atlas einrichten“: welcomePage.projectSetup und .newFromTemplate (#759).
  if FSetup <> nil then
  begin
    FSetup.Refresh;
  end;
  // Bereich „Projektverlauf“: welcomePage.trends, .series und .points (#758).
  if FTrends <> nil then
  begin
    FTrends.Refresh;
  end;
  // Schnellaktionen: welcomePage.quickActions, .items, .console und Tasten (#764).
  if FQuickActions <> nil then
  begin
    FQuickActions.Refresh;
  end;
  inherited Refresh;
end;

procedure TAtlasIdeWelcomeSources.Stop;
begin
  // Vor „Projekte“: Die Schnellaktionen fragen dort nach dem Stand der Versionsverwaltung.
  if FQuickActions <> nil then
  begin
    FQuickActions.Stop;
  end;
  if FWhatsNew <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cNews);
    FWhatsNew.Stop;
  end;
  if FTrends <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cHistory);
    FTrends.Stop;
  end;
  if FProjects <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cProjects);
    FProjects.Stop;
  end;
  if FUnsaved <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cUnsaved);
    FUnsaved.Stop;
  end;
  // Schreibt den Arbeitsstand des noch offenen Projekts (Beenden der IDE).
  if FContinue <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cContinue);
    FContinue.Stop;
  end;
  if FState <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cState);
    FState.Stop;
  end;
  if FDiscover <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cDiscover);
    FDiscover.Stop;
  end;
  if FHelp <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cHelp);
    FHelp.Stop;
  end;
  if FSetup <> nil then
  begin
    TAtlasWelcomeAreaViews.Remove(TAtlasWelcomeIds.cSetup);
    FSetup.Stop;
  end;
end;

function TAtlasIdeWelcomeSources.News: IAtlasWhatsNewSource;
begin
  Result := FWhatsNew;
end;

function TAtlasIdeWelcomeSources.NewsActive: Boolean;
begin
  Result := (FWhatsNew <> nil) and FWhatsNew.Active;
end;

function TAtlasIdeWelcomeSources.NewsOnTop: Boolean;
begin
  Result := (FWhatsNew <> nil) and FWhatsNew.OnTop;
end;

procedure TAtlasIdeWelcomeSources.AnnounceNews(const AItems: TArray<TAtlasWhatsNewItem>);
begin
  if FWhatsNew <> nil then
  begin
    FWhatsNew.Announce(AItems);
  end;
end;

procedure TAtlasIdeWelcomeSources.ShowNews(AView: TAtlasWhatsNewView);
begin
  if FWhatsNew <> nil then
  begin
    FWhatsNew.Show(AView);
  end;
end;

procedure TAtlasIdeWelcomeSources.Release;
var
  mArea: TArea;
begin
  FWhatsNew := nil;
  FProjects := nil;
  FQuickActions := nil;
  FTrends := nil;
  FUnsaved := nil;
  FContinue := nil;
  FState := nil;
  FDiscover := nil;
  FHelp := nil;
  FSetup := nil;
  for mArea := Low(TArea) to High(TArea) do
  begin
    FRefs[mArea] := nil;
  end;
end;

end.
