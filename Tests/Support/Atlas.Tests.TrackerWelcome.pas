/// <summary>Fälschung der Willkommensseite für den Tracker (IAtlasTrackerWelcome).</summary>
/// <remarks>Ein Projekt ist gewählt, offene gibt es keine. Sie merkt sich, welche Kacheln Inhalt und Titel gemeldet
/// haben.</remarks>
unit Atlas.Tests.TrackerWelcome;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Base.Foundation.WelcomeTiles,
  Atlas.IDE.Tracker.Issues.Contract.Welcome;

type
  /// <summary>Willkommensseite mit einem gewählten Projekt.</summary>
  TAtlasTrackerWelcomeFake = class(TInterfacedObject, IAtlasTrackerWelcome)
  strict private
    /// <summary>Das gewählte Projekt.</summary>
    FSelected: string;
    /// <summary>Kacheln mit neuem Titel, je mit „;“ dahinter.</summary>
    FInfos: string;
    /// <summary>Kacheln mit neuem Inhalt, je mit „;“ dahinter.</summary>
    FContents: string;
  public
    /// <summary>Willkommensseite, auf der ASelected gewählt ist.</summary>
    constructor Create(const ASelected: string);
    /// <inheritdoc/>
    function Projects: TArray<TAtlasWelcomeProject>;
    /// <inheritdoc/>
    function Selected: string;
    /// <inheritdoc/>
    function NameOf(const AProject: string): string;
    /// <inheritdoc/>
    procedure Open(const AProject: string);
    /// <inheritdoc/>
    procedure Refresh(const AProject: string);
    /// <inheritdoc/>
    function VcsOf(const AProject: string): TAtlasProjectVcs;
    /// <inheritdoc/>
    function LoadSummary(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean;
    /// <inheritdoc/>
    procedure UpdateSummary(const AProject: string; const AChange: TAtlasTrackerSummaryChange);
    /// <inheritdoc/>
    procedure TileChanged(const AId: string);
    /// <inheritdoc/>
    procedure TileInfoChanged(const AId: string);
    /// <summary>Gemerkte Inhalte vergessen.</summary>
    procedure ForgetContents;
    /// <summary>Kacheln mit neuem Titel, je mit „;“ dahinter.</summary>
    property Infos: string read FInfos;
    /// <summary>Kacheln mit neuem Inhalt, je mit „;“ dahinter.</summary>
    property Contents: string read FContents;
  end;

implementation

{ TAtlasTrackerWelcomeFake }

constructor TAtlasTrackerWelcomeFake.Create(const ASelected: string);
begin
  inherited Create;
  FSelected := ASelected;
end;

function TAtlasTrackerWelcomeFake.Projects: TArray<TAtlasWelcomeProject>;
begin
  Result := nil;
end;

function TAtlasTrackerWelcomeFake.Selected: string;
begin
  Result := FSelected;
end;

function TAtlasTrackerWelcomeFake.NameOf(const AProject: string): string;
begin
  Result := AProject;
end;

procedure TAtlasTrackerWelcomeFake.Open(const AProject: string);
begin
  // Hier ohne Bedeutung.
end;

procedure TAtlasTrackerWelcomeFake.Refresh(const AProject: string);
begin
  // Hier ohne Bedeutung.
end;

function TAtlasTrackerWelcomeFake.VcsOf(const AProject: string): TAtlasProjectVcs;
begin
  Result := Default(TAtlasProjectVcs);
end;

function TAtlasTrackerWelcomeFake.LoadSummary(const AProject: string; out ASummary: TAtlasProjectSummary): Boolean;
begin
  ASummary := Default(TAtlasProjectSummary);
  Result := False;
end;

procedure TAtlasTrackerWelcomeFake.UpdateSummary(const AProject: string; const AChange: TAtlasTrackerSummaryChange);
begin
  // Hier ohne Bedeutung.
end;

procedure TAtlasTrackerWelcomeFake.TileChanged(const AId: string);
begin
  FContents := FContents + AId + ';';
end;

procedure TAtlasTrackerWelcomeFake.TileInfoChanged(const AId: string);
begin
  FInfos := FInfos + AId + ';';
end;

procedure TAtlasTrackerWelcomeFake.ForgetContents;
begin
  FContents := '';
end;

end.
