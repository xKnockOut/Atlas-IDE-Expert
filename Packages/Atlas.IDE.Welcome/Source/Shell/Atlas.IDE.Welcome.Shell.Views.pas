/// <summary>Meldet die Frames der eingebauten Bereiche der Willkommensseite an und verbindet sie mit ihren
/// Quellen.</summary>
/// <remarks>
/// Je Bereich eine Fabrik bei IAtlasWelcomeViews: Willkommensseite und Fenster „Atlas-Start“ bekommen je einen Frame,
/// alle halten dieselbe Quelle. Angemeldet wird vor dem Start der Quelle, abgemeldet vor ihrem Ende
/// (Atlas.IDE.Welcome.Shell.Composition.Areas).</remarks>
unit Atlas.IDE.Welcome.Shell.Views;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Hosting.Frame;

type
  /// <summary>Fabriken der eingebauten Bereiche; angemeldet bei AViews.</summary>
  TAtlasWelcomeAreaViews = class
  public
    /// <summary>Frames für „Neu in Atlas“ (#756).</summary>
    class procedure News(const AViews: IAtlasWelcomeViews; const ASource: IAtlasWhatsNewSource); static;
    /// <summary>Frames für „Projekte“ (#592); AActions liefert die Schnellaktionen (#764), wenn ein Frame
    /// entsteht.</summary>
    class procedure Projects(const AViews: IAtlasWelcomeViews; const ASource: IAtlasProjectsSource;
      const AActions: TFunc<IAtlasQuickActionsSource>); static;
    /// <summary>Frames für „Projektverlauf“ (#758).</summary>
    class procedure Trends(const AViews: IAtlasWelcomeViews; const ASource: IAtlasTrendsSource); static;
    /// <summary>Frames für „Nicht gesichert“ (#762).</summary>
    class procedure Unsaved(const AViews: IAtlasWelcomeViews; const ASource: IAtlasUnsavedSource); static;
    /// <summary>Frames für „Weiterarbeiten“ (#755); AActions und AIssues liefern die Schnellaktionen (#764) und den
    /// Reiter „Issues“ (#2052), wenn ein Frame entsteht.</summary>
    class procedure ContinueWork(const AViews: IAtlasWelcomeViews; const ASource: IAtlasContinueSource;
      const AActions: TFunc<IAtlasQuickActionsSource>;
      const AIssues: TFunc<IAtlasContinueIssuesSource>); static;
    /// <summary>Frames für Zustand (#754).</summary>
    class procedure State(const AViews: IAtlasWelcomeViews; const ASource: IAtlasStateSource); static;
    /// <summary>Frames für „Atlas entdecken“ (#757).</summary>
    class procedure Discover(const AViews: IAtlasWelcomeViews; const ASource: IAtlasDiscoverSource); static;
    /// <summary>Frames für „Hilfe und Rückmeldung“ (#766).</summary>
    class procedure Help(const AViews: IAtlasWelcomeViews; const ASource: IAtlasHelpSource); static;
    /// <summary>Frames für „Projekt für Atlas einrichten“ (#759).</summary>
    class procedure Setup(const AViews: IAtlasWelcomeViews; const ASource: IAtlasSetupSource); static;
    /// <summary>Ansicht der eigenen Kachel ASource (#3807); AOnHeightChanged meldet der Seite eine neue Höhe.</summary>
    class function OwnTile(const ASource: IAtlasOwnTileSource;
      const AOnHeightChanged: TProc): IAtlasOwnTileContent; static;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Hosting.Continue,
  Atlas.IDE.Welcome.Page.Hosting.Discover,
  Atlas.IDE.Welcome.Page.Hosting.Help,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.View,
  Atlas.IDE.Welcome.Page.Hosting.Projects,
  Atlas.IDE.Welcome.Page.Hosting.Setup,
  Atlas.IDE.Welcome.Page.Hosting.State,
  Atlas.IDE.Welcome.Page.Hosting.Trends,
  Atlas.IDE.Welcome.Page.Hosting.Unsaved,
  Atlas.IDE.Welcome.Page.Hosting.WhatsNew,
  Atlas.IDE.Welcome.Shell.PageAccess;

{ TAtlasWelcomeAreaViews }

class procedure TAtlasWelcomeAreaViews.News(const AViews: IAtlasWelcomeViews; const ASource: IAtlasWhatsNewSource);
var
  mKeep: IAtlasWhatsNewSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cNews,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeWhatsNewFrame;
    begin
      mFrame := TAtlasWelcomeWhatsNewFrame.Create(AOwner, TAtlasPageRules.Views.Status);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Projects(const AViews: IAtlasWelcomeViews;
  const ASource: IAtlasProjectsSource;
  const AActions: TFunc<IAtlasQuickActionsSource>);
var
  mKeep: IAtlasProjectsSource;
  mActions: TFunc<IAtlasQuickActionsSource>;
begin
  mKeep := ASource;
  mActions := AActions;
  AViews.Register(TAtlasWelcomeIds.cProjects,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeProjectsFrame;
    begin
      mFrame := TAtlasWelcomeProjectsFrame.Create(AOwner, TAtlasPageRules.Views.Projects,
        TAtlasPageRules.Views.QuickActions);
      mFrame.Source := mKeep;
      mFrame.QuickActions := mActions();
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Trends(const AViews: IAtlasWelcomeViews; const ASource: IAtlasTrendsSource);
var
  mKeep: IAtlasTrendsSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cHistory,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeTrendsFrame;
    begin
      mFrame := TAtlasWelcomeTrendsFrame.Create(AOwner, TAtlasPageRules.Views.Status);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Unsaved(const AViews: IAtlasWelcomeViews; const ASource: IAtlasUnsavedSource);
var
  mKeep: IAtlasUnsavedSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cUnsaved,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeUnsavedFrame;
    begin
      mFrame := TAtlasWelcomeUnsavedFrame.Create(AOwner, TAtlasPageRules.Views.Status);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.ContinueWork(const AViews: IAtlasWelcomeViews;
  const ASource: IAtlasContinueSource;
  const AActions: TFunc<IAtlasQuickActionsSource>;
  const AIssues: TFunc<IAtlasContinueIssuesSource>);
var
  mKeep: IAtlasContinueSource;
  mActions: TFunc<IAtlasQuickActionsSource>;
  mIssues: TFunc<IAtlasContinueIssuesSource>;
begin
  mKeep := ASource;
  mActions := AActions;
  mIssues := AIssues;
  AViews.Register(TAtlasWelcomeIds.cContinue,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeContinueFrame;
    begin
      mFrame := TAtlasWelcomeContinueFrame.Create(AOwner, TAtlasPageRules.Views.Work,
        TAtlasPageRules.Views.QuickActions);
      mFrame.Source := mKeep;
      mFrame.QuickActions := mActions();
      mFrame.IssuesSource := mIssues();
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.State(const AViews: IAtlasWelcomeViews; const ASource: IAtlasStateSource);
var
  mKeep: IAtlasStateSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cState,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeStateFrame;
    begin
      mFrame := TAtlasWelcomeStateFrame.Create(AOwner, TAtlasPageRules.Views.Status);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Discover(const AViews: IAtlasWelcomeViews; const ASource: IAtlasDiscoverSource);
var
  mKeep: IAtlasDiscoverSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cDiscover,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeDiscoverFrame;
    begin
      mFrame := TAtlasWelcomeDiscoverFrame.Create(AOwner, TAtlasPageRules.Views.Header);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Help(const AViews: IAtlasWelcomeViews; const ASource: IAtlasHelpSource);
var
  mKeep: IAtlasHelpSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cHelp,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeHelpFrame;
    begin
      mFrame := TAtlasWelcomeHelpFrame.Create(AOwner, TAtlasPageRules.Views.Header);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class procedure TAtlasWelcomeAreaViews.Setup(const AViews: IAtlasWelcomeViews; const ASource: IAtlasSetupSource);
var
  mKeep: IAtlasSetupSource;
begin
  mKeep := ASource;
  AViews.Register(TAtlasWelcomeIds.cSetup,
    function(AOwner: TComponent): TAtlasWelcomeSectionFrame
    var
      mFrame: TAtlasWelcomeSetupFrame;
    begin
      mFrame := TAtlasWelcomeSetupFrame.Create(AOwner, TAtlasPageRules.Views.Setup);
      mFrame.Source := mKeep;
      Result := mFrame;
    end);
end;

class function TAtlasWelcomeAreaViews.OwnTile(const ASource: IAtlasOwnTileSource;
  const AOnHeightChanged: TProc): IAtlasOwnTileContent;
begin
  Result := TAtlasOwnTileContent.Create(ASource, TAtlasPageRules.Views.Work, AOnHeightChanged);
end;

end.
