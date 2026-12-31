/// <summary>Aufbau und Abbau der Willkommensseite im Modul atlas.welcome.</summary>
/// <remarks>
/// Aufbau der Willkommensseite im Modul atlas.welcome (#1455): erzeugt
/// TAtlasIdeWelcome mit allen eigenen Bereichen (Quellen aus
/// Atlas.IDE.Welcome.Shell.Composition.Sources), verbindet die Schnellaktionen mit anderen Modulen
/// (TAtlasWelcomeNeighbors), hört auf Projektaufgaben, Testläufe und die
/// Befehlsnutzung und zeigt Kacheln anderer Module (TAtlasIdeWelcomeTiles) und
/// die eigenen des Benutzers (#3807, TAtlasIdeOwnTilesHost).
/// Alle Anmeldungen laufen über den Scope des Moduls und werden beim Stoppen
/// rückwärts gelöst (Regel 4). „Testergebnisse“ ist eine Kachel des
/// Moduls Tracker. Den Arbeitsstand je Issue (#2052) bietet die Seite dem
/// Tracker über IAtlasIssueWork an.</remarks>
unit Atlas.IDE.Welcome.Shell.Composition.Startup;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Welcome.Shell.Commands,
  Atlas.IDE.Welcome.Shell.Composition.Areas;

type
  TAtlasIdeWelcomeStartup = class
  public
    /// <summary>Baut die Seite mit allen Bereichen auf und meldet alles über den Scope AScope an.</summary>
    class procedure Start(const AScope: IAtlasModuleScope); static;
    /// <summary>Baut die Seite ab: erst die Kacheln anderer Module, dann die Anmeldungen rückwärts.</summary>
    class procedure Stop; static;
    /// <summary>Die laufende Seite; nil vor Start und nach Stop.</summary>
    class function Current: TAtlasIdeWelcome; static;
    /// <summary>Quellen der Bereiche der laufenden Seite; nil vor Start und nach Stop. Die Seite selbst hat
    /// nur die Sicht Atlas.IDE.Welcome.Shell.Areas.</summary>
    class function Areas: TAtlasIdeWelcomeSources; static;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.Base.Foundation.BuildTools,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Shell.Layouts,
  Atlas.IDE.Welcome.Shell.Composition.IdeLayout,
  Atlas.IDE.Welcome.Shell.Composition.Sources,
  Atlas.IDE.Welcome.Shell.Composition.TileProjects,
  Atlas.IDE.Welcome.Adapters.Arrange,
  Atlas.IDE.Welcome.Shell.OwnTileEditing,
  Atlas.IDE.Welcome.Shell.OwnTiles.Host,
  Atlas.IDE.Welcome.Adapters.Continue.Issues,
  Atlas.IDE.Welcome.Adapters.Projects,
  Atlas.IDE.Welcome.Shell.Tiles,
  Atlas.IDE.Welcome.Adapters.Listener,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.OwnTiles.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Welcome.Shell.PageAccess;

var
  GWelcome: TAtlasIdeWelcome;
  // Quellen der Bereiche; leben länger als die Seite (erst nach ihr frei).
  GAreas: TAtlasIdeWelcomeSources;
  GTiles: TAtlasIdeWelcomeTiles;
  // Eigene Kacheln; melden sich wie die anderer Module an und leben kürzer als GTiles.
  GOwnTiles: TAtlasIdeOwnTilesHost;
  GRegistrations: TArray<IAtlasRegistration>;
  // Dauer der langsamen Schritte beim Start (der Aufbau der Willkommensseite kann 10 s dauern), für atlas.log.
  GSteps: string;

const
  cStepLogMs = 20;

{ Bausteine }

/// <summary>Millisekunden seit AStart (Now); genau genug für die Startzeiten in atlas.log.</summary>
function ElapsedMs(AStart: TDateTime): Int64;
begin
  Result := Round((Now - AStart) * MSecsPerDay);
end;

/// <summary>AProc ausführen; ab cStepLogMs steht der Schritt mit Dauer in GSteps.</summary>
procedure Step(const AName: string; const AProc: TProc);
var
  mStart: TDateTime;
  mMs: Int64;
begin
  mStart := Now;
  AProc();
  mMs := ElapsedMs(mStart);
  if mMs >= cStepLogMs then
  begin
    if GSteps <> '' then
    begin
      GSteps := GSteps + ', ';
    end;
    GSteps := GSteps + Format('%s %d ms', [AName, mMs]);
  end;
end;

function Arrange(ALayouts: TAtlasIdeWelcomeLayouts): IAtlasWelcomeArrangeSource;
begin
  Result := TAtlasIdeWelcomeArrange.Create(ALayouts);
end;

/// <summary>Quellen mit einer neuen Liste der Bereiche und einem neuen Verzeichnis ihrer Frames.</summary>
function CreateAreas: TAtlasIdeWelcomeSources;
var
  mViews: IAtlasWelcomeViews;
begin
  mViews := TAtlasWelcomeViews.Create;
  Result := TAtlasIdeWelcomeSources.Create(TAtlasPageRules.NewSections, mViews);
end;

function CreatePage: TAtlasIdeWelcome;
var
  mParts: TAtlasIdeWelcomeParts;
begin
  mParts := Default(TAtlasIdeWelcomeParts);
  mParts.Areas := GAreas;
  mParts.IdeLayout := TAtlasIdeLayoutParts.Host(TAtlasWelcomeSourcesBuild.Warn);
  mParts.Arrange := Arrange;
  Result := TAtlasIdeWelcome.Create(
    function: TAtlasServerInfo
    begin
      Result := TAtlasIdeHost.ServerInfo;
    end,
    function(out APercent: Integer): Boolean
    begin
      Result := TAtlasIdeHost.ServerIndexing(APercent);
    end,
    function: Integer
    begin
      Result := TAtlasIdeHost.IndexedUnits;
    end, mParts);
end;

function HideSetting(AKey: string; APoint: TPoint): Boolean;
begin
  Result := TAtlasIdeHost.HideSetting(AKey, APoint);
end;

procedure ShowSetting(AKey: string);
begin
  TAtlasGuard.Run(TAtlasFeature.Settings,
    procedure
    begin
      TAtlasBaseServices.SettingsPages.ShowSetting(AKey, '');
    end);
end;

/// <summary>Hinweis AText zu eigenen Kacheln, wenn die Tafel keine weitere einblendet.</summary>
procedure ShowNotice(AText: string);
begin
  TAtlasIdeOwnTileEditing.ShowNotice(AText);
end;

function ScopeProvide(const AScope: IAtlasModuleScope): TAtlasWelcomeProvide;
var
  mScope: IAtlasModuleScope;
begin
  mScope := AScope;
  Result :=
    function(const AIID: TGUID; const AObject: IInterface): IAtlasRegistration
    begin
      Result := mScope.Provide(AIID, AObject);
    end;
end;

{ Aufbau }

function CurrentAreas: TAtlasIdeWelcomeSources;
begin
  Result := GAreas;
end;

function CurrentIssues: TAtlasIdeContinueIssues;
begin
  Result := TAtlasWelcomeSourcesBuild.Issues(GAreas);
end;

function CurrentProjects: TAtlasIdeProjects;
begin
  Result := nil;
  if GAreas <> nil then
  begin
    Result := GAreas.Projects;
  end;
end;

/// <summary>Testprojekt zum Projekt AProject, wie es die Schnellaktion „Tests“ findet; '' ohne oder bei mehreren
/// gleichwertigen.</summary>
function TestProjectOf(AProject: string): string;
var
  mFound: TArray<string>;
begin
  Result := '';
  if (GAreas = nil) or (GAreas.QuickActions = nil) then
  begin
    Exit;
  end;
  mFound := GAreas.QuickActions.TestProjects(AProject);
  if Length(mFound) = 1 then
  begin
    Result := mFound[0];
  end;
end;

/// <summary>„Bearbeiten …“ im Menü einer eigenen Kachel: ATile im selben Dialog wie auf der Optionsseite.</summary>
function EditOwnTile(var ATile: TAtlasOwnTile): Boolean;
begin
  Result := TAtlasIdeOwnTileEditing.Edit(ATile);
end;

/// <summary>Eigene Kacheln (#3807) an Seite und Einstellungen hängen; der erste Abgleich der Seite meldet sie an.
/// </summary>
procedure StartOwnTiles(const AScope: IAtlasModuleScope);
begin
  GOwnTiles := TAtlasIdeOwnTilesHost.Create(AScope, TestProjectOf);
  GOwnTiles.UseEditor(EditOwnTile);
  GWelcome.Layouts.OwnTiles := GOwnTiles.Menu;
  GAreas.OnRefresh :=
    procedure
    begin
      GOwnTiles.Sync;
    end;
end;

/// <summary>Eigene Kacheln abmelden, solange Seite und Brücke noch stehen.</summary>
procedure StopOwnTiles;
begin
  GAreas.OnRefresh := nil;
  GWelcome.Layouts.OwnTiles := nil;
  FreeAndNil(GOwnTiles);
end;

procedure Provide(const AScope: IAtlasModuleScope);
var
  mListener: IInterface;
begin
  mListener := TAtlasWelcomeListener.Create(TAtlasWelcomeSourcesBuild.ListenerHooks(CurrentAreas)) as
    IAtlasTaskListener;
  GRegistrations := [AScope.Provide(IAtlasTaskListener, mListener), AScope.Provide(IAtlasTestsListener, mListener),
    AScope.Provide(IAtlasCommandUsageListener, mListener),
    TAtlasWelcomeIssueWork.Provide(AScope, CurrentIssues)];
end;

{ TAtlasIdeWelcomeStartup }

class procedure TAtlasIdeWelcomeStartup.Start(const AScope: IAtlasModuleScope);
var
  mStart: TDateTime;
  mScope: IAtlasModuleScope;
begin
  if GWelcome <> nil then
  begin
    Exit;
  end;
  GSteps := '';
  mStart := Now;
  mScope := AScope;
  Step('Page',
    procedure
    begin
      GAreas := CreateAreas;
      GWelcome := CreatePage;
    end);
  Step('Search',
    procedure
    begin
      GWelcome.Search := TAtlasIdeWelcomeSearch.Create(TAtlasWelcomeSourcesBuild.PaletteCommands,
        TAtlasWelcomeSourcesBuild.Execute);
    end);
  TAtlasWelcomeSourcesBuild.StartProjectSections(GAreas, Step);
  TAtlasWelcomeSourcesBuild.StartWorkSections(GAreas, Step);
  GWelcome.Layouts.OnHideSetting := HideSetting;
  GWelcome.Layouts.OnShowSetting := ShowSetting;
  GWelcome.Layouts.OnNotice := ShowNotice;
  Step('Provide',
    procedure
    begin
      Provide(mScope);
    end);
  Step('Tiles',
    procedure
    begin
      GTiles := TAtlasIdeWelcomeTiles.Create(AtlasModuleRegistry, ScopeProvide(mScope), GAreas.Sections,
        GAreas.Views);
      GTiles.Start(TAtlasWelcomeTileProjects.Access(CurrentProjects));
    end);
  Step('OwnTiles',
    procedure
    begin
      // Ein Fehler hier kostet nur die eigenen Kacheln, nicht die Seite.
      TAtlasGuard.Run(TAtlasFeature.WelcomePage,
        procedure
        begin
          StartOwnTiles(mScope);
        end);
    end);
  Step('Sync',
    procedure
    begin
      GWelcome.Sync;
    end);
  TAtlasGuard.Log(Format('Welcome start %d ms: %s', [ElapsedMs(mStart), GSteps]));
  GSteps := '';
end;

class procedure TAtlasIdeWelcomeStartup.Stop;
var
  mIndex: Integer;
begin
  if GWelcome = nil then
  begin
    Exit;
  end;
  GWelcome.BeginStop;
  // Zuerst die eigenen Kacheln und die anderer Module: Ihre Steuerelemente gehen, solange die Seite noch steht.
  StopOwnTiles;
  FreeAndNil(GTiles);
  for mIndex := High(GRegistrations) downto 0 do
  begin
    GRegistrations[mIndex].Revoke;
  end;
  GRegistrations := nil;
  FreeAndNil(GWelcome);
  FreeAndNil(GAreas);
end;

class function TAtlasIdeWelcomeStartup.Current: TAtlasIdeWelcome;
begin
  Result := GWelcome;
end;

class function TAtlasIdeWelcomeStartup.Areas: TAtlasIdeWelcomeSources;
begin
  Result := CurrentAreas;
end;

end.
