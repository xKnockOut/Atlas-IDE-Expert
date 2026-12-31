/// <summary>Füllt den Zugang, den die Quellen der Willkommensseite im Konstruktor bekommen.</summary>
/// <remarks>
/// Regeln aus Atlas.IDE.Welcome.Shell.PageAccess, Einstellungen aus Atlas.IDE.Welcome.Shell.Settings, Projektlisten
/// aus Atlas.IDE.Welcome.Shell.Search. Der Zugang hält die Liste der Bereiche fest: je Start der Seite einen neuen
/// holen.</remarks>
unit Atlas.IDE.Welcome.Shell.AdapterAccess;

interface

uses
  Atlas.IDE.Welcome.Page.Contract.Access,
  Atlas.IDE.Welcome.Page.Contract.Sections;

type
  /// <summary>Zugang für die Quellen (Host-Adapters).</summary>
  TAtlasWelcomeAdapterAccess = class
  public
    /// <summary>Neuer Zugang mit allen Feldern; ASections: Liste der Bereiche dieser Seite.</summary>
    class function All(const ASections: IAtlasWelcomeSections): TAtlasPageAccess; static;
  end;

implementation

uses
  Atlas.IDE.Welcome.Page.Contract.QuickActions,
  Atlas.IDE.Welcome.Shell.PageAccess,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Shell.Settings,
  System.SysUtils,
  Atlas.Plugin.Completion.Favorites,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.IDE.Welcome.Page.Providers.WorkRules,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.Plugin.Diagnostics.Guard;

/// <summary>Angeheftete Favoriten (#458) aus einer eigenen Instanz, damit die der Vervollständigung unberührt
/// bleibt.</summary>
function LoadFavorites: TArray<TAtlasFavorite>;
var
  mFavorites: TAtlasFavorites;
begin
  Result := nil;
  mFavorites := TAtlasFavorites.Create;
  try
    try
      if FileExists(TAtlasIdeFavorites.FileName) then
      begin
        mFavorites.LoadFromFile(TAtlasIdeFavorites.FileName);
      end;
      Result := mFavorites.Items;
    except
      on E: Exception do
      begin
        TAtlasGuard.Report(TAtlasFeature.WelcomePage, E);
      end;
    end;
  finally
    mFavorites.Free;
  end;
end;

{ TAtlasWelcomeAdapterAccess }

class function TAtlasWelcomeAdapterAccess.All(const ASections: IAtlasWelcomeSections): TAtlasPageAccess;
begin
  Result := Default(TAtlasPageAccess);
  Result.Steps := TAtlasPageRules.Steps;
  Result.Issues := TAtlasPageRules.Issues;
  Result.Saved := TAtlasPageRules.Saved;
  Result.Unsaved := TAtlasPageRules.Unsaved;
  Result.QuickActions := TAtlasPageRules.QuickActions;
  Result.News := TAtlasPageRules.News;
  Result.Trends := TAtlasPageRules.Trends;
  Result.Hits := TAtlasPageRules.Hits;
  Result.Cards := TAtlasPageRules.Cards;
  Result.Sections := ASections;
  Result.Settings := TAtlasWelcomeSettings.Access;
  Result.NewRuns :=
    function(const AKeyOf: TAtlasQuickActionKeyOf): IAtlasQuickActionRuns
    begin
      Result := TAtlasPageRules.NewQuickActionRuns(AKeyOf);
    end;
  Result.NewSavedList :=
    function: IAtlasSavedList
    begin
      Result := TAtlasSavedList.Create(
        function: TArray<TAtlasFavorite>
        begin
          Result := LoadFavorites;
        end);
    end;
  Result.Projects.Closed :=
    function: TArray<string>
    begin
      Result := TAtlasIdeWelcomeSearch.ClosedProjects;
    end;
  Result.Projects.Recent :=
    function: TArray<string>
    begin
      Result := TAtlasIdeWelcomeSearch.RecentProjects;
    end;
end;

end.
