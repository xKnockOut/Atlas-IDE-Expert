/// <summary>Bereich „Projektverlauf“ in der IDE: Quelle des Bereichs und Bereich atlas.history.</summary>
/// <remarks>
/// Bereich „Projektverlauf“ in der IDE (#758): Quelle des Bereichs
/// (IAtlasTrendsSource) und Bereich atlas.history der Willkommensseite.
/// - Projekt: das im Bereich „Projekte“ (#592) gewählte, ohne Auswahl das
///   oberste der Liste. Die Liste und die Zusammenfassungen kommen von
///   TAtlasIdeProjects (dieselben Dateien, schon geladen); der Bereich
///   „Projekte“ meldet Änderungen und Auswahl auch an diesen Bereich.
/// - Messpunkte schreibt TAtlasIdeProjects nach jedem Build
///   (TAtlasProjectTrendLog); hier wird nur gelesen und nichts gerechnet.
/// - welcomePage.trends aus: kein Bereich (und keine neuen Messpunkte);
///   welcomePage.trends.series wählt die Kacheln, welcomePage.trends.points
///   begrenzt die gezeigten Builds.</remarks>
unit Atlas.IDE.Welcome.Adapters.Trends;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Access;

type
  TAtlasIdeTrends = class(TInterfacedObject, IAtlasTrendsSource)
  public const
    /// <summary>Reihenfolge außerhalb des Atlas-Layouts: gleich nach „Projekte“.</summary>
    cOrder = 22;
  private
    // Regeln, Bereiche und Einstellungen; reicht die Shell herein.
    FPage: TAtlasPageAccess;
    FTitleText: TFunc<string>;
    FProjects: IAtlasProjectsSource;
    FStarted: Boolean;
    FTitle: string;
    FActive: Boolean;
  public
    /// <summary>APage: Regeln, Bereiche und Einstellungen; AProjects: Bereich „Projekte“ mit Liste,
    /// Zusammenfassungen und Auswahl; ATitleText: Titel des Bereichs.</summary>
    constructor Create(const APage: TAtlasPageAccess; const AProjects: IAtlasProjectsSource;
      const ATitleText: TFunc<string>);
    /// <summary>Bereich und Fabrik anmelden.</summary>
    procedure Start;
    /// <summary>Bereich und Fabrik abmelden (beim Entladen).</summary>
    procedure Stop;
    /// <summary>Nach geänderten Einstellungen: Sichtbarkeit, Reihen und Anzahl der Punkte neu.</summary>
    procedure Refresh;
    /// <summary>Anmeldung des Bereichs „Projektverlauf“ mit Titel, Spalte und Schalter.</summary>
    function Section: TAtlasWelcomeSection;
    /// <summary>welcomePage.trends an?</summary>
    class function Active: Boolean; static;
    { IAtlasTrendsSource }
    /// <inheritdoc/>
    function View: TAtlasTrendView;
  end;

implementation

uses
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract.PageRules;

{ TAtlasIdeTrends }

constructor TAtlasIdeTrends.Create(const APage: TAtlasPageAccess; const AProjects: IAtlasProjectsSource;
  const ATitleText: TFunc<string>);
begin
  inherited Create;
  FPage := APage;
  FTitleText := ATitleText;
  FProjects := AProjects;
end;

procedure TAtlasIdeTrends.Start;
begin
  FStarted := True;
  FTitle := '';
  Refresh;
end;

procedure TAtlasIdeTrends.Stop;
begin
  if not FStarted then
  begin
    Exit;
  end;
  FStarted := False;
  FPage.Sections.Remove(TAtlasWelcomeIds.cHistory);
  FProjects := nil;
end;

procedure TAtlasIdeTrends.Refresh;
var
  mNext: TAtlasWelcomeSection;
begin
  if not FStarted then
  begin
    Exit;
  end;
  mNext := Section;
  // Nur beim ersten Mal (oder nach einem Sprachwechsel) anmelden: Add meldet allen Beobachtern.
  if mNext.Title <> FTitle then
  begin
    FTitle := mNext.Title;
    FActive := Active;
    FPage.Sections.Add(mNext);
    Exit;
  end;
  // welcomePage.trends umgeschaltet: Auswahl der Bereiche neu; sonst nur Reihen und Punkte.
  if FActive <> Active then
  begin
    FActive := Active;
    FPage.Sections.Changed;
  end;
  FPage.Sections.Changed(TAtlasWelcomeIds.cHistory);
end;

function TAtlasIdeTrends.Section: TAtlasWelcomeSection;
begin
  Result := TAtlasWelcomeSection.Create(TAtlasWelcomeIds.cHistory, FTitleText(), cOrder,
    TAtlasWelcomeColumn.Left,
    function: Boolean
    begin
      Result := Active;
    end);
end;

class function TAtlasIdeTrends.Active: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePageTrends;
end;

function TAtlasIdeTrends.View: TAtlasTrendView;
var
  mEntries: TAtlasProjectEntries;
  mPaths: TArray<string>;
  mChosen: string;
  mIndex: Integer;
  mSeries: TAtlasTrendSeriesList;
begin
  Result := Default(TAtlasTrendView);
  if not FStarted or (FProjects = nil) or not Active then
  begin
    Exit;
  end;
  mEntries := FProjects.Entries;
  mPaths := nil;
  for mIndex := 0 to High(mEntries) do
  begin
    mPaths := mPaths + [mEntries[mIndex].Project];
  end;
  mChosen := FPage.Trends.Choose(mPaths, FProjects.Selected);
  for mIndex := 0 to High(mEntries) do
  begin
    if mEntries[mIndex].Project = mChosen then
    begin
      mSeries := FPage.Trends.ParseSeries(FPage.Settings.Current().WelcomePageTrendsSeries);
      Exit(FPage.Trends.View(mEntries[mIndex].Summary, mSeries,
        TAtlasSettings.Current.WelcomePageTrendsPoints));
    end;
  end;
end;

end.
