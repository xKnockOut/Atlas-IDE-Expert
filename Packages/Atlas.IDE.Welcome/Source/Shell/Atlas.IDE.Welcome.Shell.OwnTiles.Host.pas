/// <summary>Eigene Kacheln in der IDE: verbindet ihre Verwaltung mit Einstellungen, Projekt und Seite.</summary>
/// <remarks>
/// Anbindung der eigenen Kacheln (#3807) an die IDE; was daran zu entscheiden ist, steht in
/// Atlas.IDE.Welcome.Shell.OwnTiles, was nicht jedes Mal neu gelesen wird, in Atlas.IDE.Welcome.Shell.OwnTiles.Sources,
/// die einzelnen Fragen an die IDE in Atlas.IDE.Welcome.Shell.OwnTiles.Services.
/// Anlässe für einen Abgleich bzw. eine Meldung:
/// - Einstellungen: Der Aufbau der Seite ruft Sync bei jeder Änderung.
/// - Aktives Projekt: TAtlasIdeSetupProjectEvents.
/// - .atlas des Projekts: Base liest sie selbst alle zwei Sekunden und zählt seine Stände, meldet sie aber nicht. Der
///   Zeitgeber hier vergleicht nur diese Zahl; er läuft nicht ohne eigene Kacheln und nicht ohne offenes Projekt.
/// - Tracker: bereitgestellte IAtlasIssueQueries. Tests und TODOs: IAtlasProjectSummaryListener. Befunde: beim Takt
///   über den Stand der Problemliste.
/// - Alle 30 Sekunden, solange eine Kachel zu sehen ist, die sich von selbst ändert: Fälligkeit und Alter.
/// Alles im Hauptthread; nach Destroy erreicht nichts mehr diese Unit (Regel 3).</remarks>
unit Atlas.IDE.Welcome.Shell.OwnTiles.Host;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Projects,
  Atlas.IDE.Welcome.Page.Contract.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Shell.OwnTiles,
  Atlas.IDE.Welcome.Shell.OwnTiles.Sources,
  Atlas.IDE.Welcome.Shell.Setup.ProjectEvents,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Eigene Kacheln der laufenden Willkommensseite.</summary>
  TAtlasIdeOwnTilesHost = class
  private type
    /// <summary>Was andere von den Kacheln halten: Kontextmenü und Meldungen der Zusammenfassungen. Nach Cut
    /// wirkungslos.</summary>
    TLink = class(TInterfacedObject, IAtlasOwnTileMenu, IAtlasProjectSummaryListener)
    private
      FTiles: TAtlasIdeOwnTiles;
    public
      /// <summary>Verbindung zu ATiles.</summary>
      constructor Create(ATiles: TAtlasIdeOwnTiles);
      /// <summary>Verwaltung vergessen.</summary>
      procedure Cut;
      { IAtlasOwnTileMenu }
      /// <inheritdoc/>
      function ActionsOf(const AId: string): TAtlasOwnTileActions;
      /// <inheritdoc/>
      procedure EditTile(const AId: string);
      /// <inheritdoc/>
      procedure RefreshTile(const AId: string);
      { IAtlasProjectSummaryListener }
      /// <inheritdoc/>
      procedure SummaryChanged(const AProject: string);
    end;
  private
    FScope: IAtlasModuleScope;
    FTestProject: TFunc<string, string>;
    FTiles: TAtlasIdeOwnTiles;
    FCaptions: TAtlasOwnTileCommandCaptions;
    FTeam: TAtlasOwnTileTeamText;
    FLink: TLink;
    FMenu: IAtlasOwnTileMenu;
    FTracker: TAtlasProvidedWatch;
    FEvents: TAtlasIdeSetupProjectEvents;
    FListening: IAtlasRegistration;
    FTimer: TTimer;
    FTicking: Boolean;
    FBeats: Integer;
    /// <summary>Alle Zugänge der Verwaltung.</summary>
    function Access: TAtlasOwnTilesAccess;
    /// <summary>Zugänge zum Lesen: Einstellungen, Projekt, .atlas, Tracker, Zahlen, Befehle.</summary>
    procedure FillReading(var AAccess: TAtlasOwnTilesAccess);
    /// <summary>Zugänge zum Handeln: anmelden, melden, speichern, ausführen, öffnen.</summary>
    procedure FillActing(var AAccess: TAtlasOwnTilesAccess);
    /// <summary>Auf Projekt, Tracker und Zusammenfassungen hören.</summary>
    procedure Listen;
    /// <summary>Die Verwaltung braucht den Takt (AOn) bzw. nicht mehr.</summary>
    procedure SetTicking(AOn: Boolean);
    /// <summary>Zeitgeber nur laufen lassen, wenn es etwas zu prüfen gibt.</summary>
    procedure UpdateTimer;
    /// <summary>Alle zwei Sekunden: neue .atlas abgleichen, jedes 15. Mal die Verwaltung fragen.</summary>
    procedure Beat(Sender: TObject);
  public
    /// <summary>Meldet über den Scope AScope des Moduls an; ATestProject: Testprojekt zu einem Projekt, '' ohne.
    /// Die Kacheln kommen mit Sync.</summary>
    constructor Create(const AScope: IAtlasModuleScope; const ATestProject: TFunc<string, string>);
    /// <summary>Meldet alles ab.</summary>
    destructor Destroy; override;
    /// <summary>Kacheln mit Einstellungen, .atlas und aktivem Projekt abgleichen; Fehler gehen ins Protokoll.
    /// </summary>
    procedure Sync;
    /// <summary>Dialog „Kachel bearbeiten“; nil: Es gibt kein „Bearbeiten …“. Vor dem ersten Sync rufen.</summary>
    procedure UseEditor(const AEditor: TAtlasOwnTileEdit);
    /// <summary>„Bearbeiten …“ und „Aktualisieren“ für das Kontextmenü der Tafel.</summary>
    property Menu: IAtlasOwnTileMenu read FMenu;
  end;

implementation

uses
  System.IOUtils,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.IssueQueries,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.ToolsApi.Projects.TeamFile,
  Atlas.IDE.Welcome.Page.Hosting.OwnTiles.View,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Shell.Discover,
  Atlas.IDE.Welcome.Shell.OwnTiles.Services,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.Text.AppData,
  Atlas.ToolsApi.Files.Service;

const
  /// <summary>Takt des Zeitgebers, so oft wie Base die .atlas prüft.</summary>
  cBeatMs = 2000;
  /// <summary>So viele Takte liegen zwischen zwei Fragen nach Fälligkeit und Alter (30 Sekunden).</summary>
  cBeatsPerTick = 15;

{ TAtlasIdeOwnTilesHost.TLink }

constructor TAtlasIdeOwnTilesHost.TLink.Create(ATiles: TAtlasIdeOwnTiles);
begin
  inherited Create;
  FTiles := ATiles;
end;

procedure TAtlasIdeOwnTilesHost.TLink.Cut;
begin
  FTiles := nil;
end;

function TAtlasIdeOwnTilesHost.TLink.ActionsOf(const AId: string): TAtlasOwnTileActions;
begin
  Result := [];
  if FTiles <> nil then
  begin
    Result := FTiles.ActionsOf(AId);
  end;
end;

procedure TAtlasIdeOwnTilesHost.TLink.EditTile(const AId: string);
begin
  if FTiles <> nil then
  begin
    FTiles.EditTile(AId);
  end;
end;

procedure TAtlasIdeOwnTilesHost.TLink.RefreshTile(const AId: string);
begin
  if FTiles <> nil then
  begin
    FTiles.RefreshTile(AId);
  end;
end;

procedure TAtlasIdeOwnTilesHost.TLink.SummaryChanged(const AProject: string);
begin
  // Ohne Vergleich mit AProject: Auch die Gruppe und das Testprojekt zählen mit, gezählt wird erst bei Bedarf.
  if FTiles <> nil then
  begin
    FTiles.NumbersChanged;
  end;
end;

{ TAtlasIdeOwnTilesHost }

constructor TAtlasIdeOwnTilesHost.Create(const AScope: IAtlasModuleScope; const ATestProject: TFunc<string, string>);
begin
  inherited Create;
  FScope := AScope;
  FTestProject := ATestProject;
  FCaptions := TAtlasOwnTileCommandCaptions.Create(
    function: TArray<TAtlasCommand>
    begin
      Result := TAtlasIdeHost.PaletteCommands;
    end,
    function: TDateTime
    begin
      Result := TAtlasIdeOwnTileServices.UtcNow;
    end);
  FTeam := TAtlasOwnTileTeamText.Create(
    function: Integer
    begin
      Result := TAtlasIdeTeamFile.Version;
    end,
    function(AProject: string): string
    begin
      Result := TAtlasIdeTeamFile.ForProject(AProject).WelcomeTiles;
    end);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cBeatMs;
  FTimer.OnTimer := Beat;
  FTiles := TAtlasIdeOwnTiles.Create(Access);
  FLink := TLink.Create(FTiles);
  FMenu := FLink;
  Listen;
end;

destructor TAtlasIdeOwnTilesHost.Destroy;
begin
  // Erst alles abmelden, was noch melden könnte, dann die Kacheln: Ihr Abmelden baut ihre Ansichten ab.
  FreeAndNil(FEvents);
  FreeAndNil(FTracker);
  if FListening <> nil then
  begin
    FListening.Revoke;
    FListening := nil;
  end;
  if FLink <> nil then
  begin
    FLink.Cut;
    FLink := nil;
  end;
  FMenu := nil;
  FreeAndNil(FTiles);
  FreeAndNil(FTimer);
  FreeAndNil(FTeam);
  FreeAndNil(FCaptions);
  inherited Destroy;
end;

procedure TAtlasIdeOwnTilesHost.Listen;
begin
  FTracker := TAtlasProvidedWatch.Create(AtlasModuleRegistry, IAtlasIssueQueries);
  FTracker.OnChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.WelcomePage,
        procedure
        begin
          FTiles.TrackerChanged;
        end);
    end;
  FListening := FScope.Provide(IAtlasProjectSummaryListener, FMenu as IAtlasProjectSummaryListener);
  FEvents := TAtlasIdeSetupProjectEvents.Create(
    procedure
    begin
      Sync;
    end);
end;

function TAtlasIdeOwnTilesHost.Access: TAtlasOwnTilesAccess;
begin
  Result := Default(TAtlasOwnTilesAccess);
  Result.Folder := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), 'welcome');
  FillReading(Result);
  FillActing(Result);
end;

procedure TAtlasIdeOwnTilesHost.FillReading(var AAccess: TAtlasOwnTilesAccess);
begin
  AAccess.Settings :=
    function: TAtlasPluginSettings
    begin
      Result := TAtlasSettings.Current;
    end;
  AAccess.Project :=
    function: string
    begin
      Result := TAtlasIdeFiles.ActiveProjectFile;
    end;
  AAccess.Team :=
    function: string
    begin
      Result := '';
      // Ausgeschaltet wird auch die .atlas nicht gelesen.
      if TAtlasWelcomeSettings.Current.WelcomePageWidgets then
      begin
        Result := FTeam.TextOf(TAtlasIdeFiles.ActiveProjectFile);
      end;
    end;
  AAccess.Tracker :=
    function: IAtlasIssueQueries
    begin
      Result := TAtlasIdeOwnTileServices.Tracker;
    end;
  AAccess.NowUtc :=
    function: TDateTime
    begin
      Result := TAtlasIdeOwnTileServices.UtcNow;
    end;
  AAccess.Numbers :=
    function(AProject: string): TAtlasOwnTileNumbers
    begin
      if Assigned(FTestProject) then
      begin
        Result := TAtlasIdeOwnTileServices.NumbersOf(AProject, FTestProject(AProject));
      end
      else
      begin
        Result := TAtlasIdeOwnTileServices.NumbersOf(AProject, '');
      end;
    end;
  AAccess.NumbersVersion :=
    function: Integer
    begin
      Result := TAtlasIdeOwnTileServices.FindingsVersion;
    end;
  AAccess.CommandCaption :=
    function(AId: string): string
    begin
      Result := FCaptions.CaptionOf(AId);
    end;
end;

procedure TAtlasIdeOwnTilesHost.FillActing(var AAccess: TAtlasOwnTilesAccess);
begin
  AAccess.Provide :=
    function(const ATile: IAtlasWelcomeTile): IAtlasRegistration
    begin
      Result := FScope.Provide(IAtlasWelcomeTile, ATile);
    end;
  AAccess.Change :=
    procedure(AChange: TAtlasOwnTilesChange)
    begin
      TAtlasSettings.Update(AChange(TAtlasSettings.Stored));
    end;
  AAccess.RunCommand :=
    procedure(AId: string)
    begin
      TAtlasIdeDiscover.TryCommand(AId);
    end;
  AAccess.OpenWeb :=
    procedure(AUrl: string)
    begin
      TAtlasIdeOwnTileServices.OpenWeb(AUrl);
    end;
  AAccess.TileChanged :=
    procedure(AId: string)
    var
      mBoard: IAtlasWelcomeBoard;
    begin
      mBoard := TAtlasIdeOwnTileServices.Board;
      if mBoard <> nil then
      begin
        mBoard.TileChanged(AId);
      end;
    end;
  AAccess.InfoChanged :=
    procedure(AId: string)
    var
      mBoard: IAtlasWelcomeBoard;
    begin
      mBoard := TAtlasIdeOwnTileServices.Board;
      if mBoard <> nil then
      begin
        mBoard.TileInfoChanged(AId);
      end;
    end;
  AAccess.Later :=
    procedure(AAction: TProc)
    begin
      TAtlasIdeOwnTileServices.Later(AAction);
    end;
  AAccess.Ticking :=
    procedure(AOn: Boolean)
    begin
      SetTicking(AOn);
    end;
  AAccess.NewView :=
    function(ASource: IAtlasOwnTileSource; AHost: IAtlasWelcomeTileHost): IAtlasWelcomeTileView
    begin
      Result := TAtlasOwnTileViewLink.Create(ASource, AHost);
    end;
end;

procedure TAtlasIdeOwnTilesHost.SetTicking(AOn: Boolean);
begin
  FTicking := AOn;
  FBeats := 0;
  UpdateTimer;
end;

procedure TAtlasIdeOwnTilesHost.UpdateTimer;
begin
  FTimer.Enabled := FTicking or
    (TAtlasWelcomeSettings.Current.WelcomePageWidgets and (TAtlasIdeFiles.ActiveProjectFile <> ''));
end;

procedure TAtlasIdeOwnTilesHost.Beat(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if FTeam.Changed then
      begin
        FTiles.Sync;
      end;
      if not FTicking then
      begin
        Exit;
      end;
      Inc(FBeats);
      if FBeats >= cBeatsPerTick then
      begin
        FBeats := 0;
        FTiles.Tick;
      end;
    end);
end;

procedure TAtlasIdeOwnTilesHost.UseEditor(const AEditor: TAtlasOwnTileEdit);
begin
  FTiles.OnEdit := AEditor;
end;

procedure TAtlasIdeOwnTilesHost.Sync;
begin
  // Die Seite kann noch abgleichen, während die Kacheln schon abgemeldet werden.
  if FTiles = nil then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      FTiles.Sync;
      UpdateTimer;
    end);
end;

end.
