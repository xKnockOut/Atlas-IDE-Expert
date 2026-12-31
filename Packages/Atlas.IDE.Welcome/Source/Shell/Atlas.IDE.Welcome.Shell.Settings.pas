/// <summary>Einstellungen der Willkommensseite (welcomePage.*), die nur dieses Modul liest.</summary>
/// <remarks>
/// Grenzen und Registry-Namen an einer Stelle; die Felder stehen in Atlas.IDE.Welcome.Foundation.Settings, die
/// Vorgaben im Schema. Eine neue Einstellung der Willkommensseite ändert das Schema und diese beiden Units.
/// Adapter lesen die Einstellungen über TAtlasWelcomeSettingsAccess, das die Shell hier füllt (Access).
/// Was auch Base oder ein anderes Modul liest (Hauptschalter, Suchfeld, Testergebnisse, Kacheln des Trackers, Adresse
/// für Fehlerberichte), bleibt in Atlas.Plugin.Settings.Values.Welcome.
/// </remarks>
unit Atlas.IDE.Welcome.Shell.Settings;

interface

uses
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Exchange,
  Atlas.Plugin.Settings.ModuleSettings,
  Atlas.IDE.Welcome.Foundation.Settings;

type
  /// <summary>Zugang zu TAtlasWelcomeValues.</summary>
  TAtlasWelcomeSettings = class(TAtlasModuleSettings<TAtlasWelcomeValues>)
  public
    /// <summary>Hauptschalter der Willkommensseite (welcomePage.enabled); ihn lesen auch andere, deshalb steht er in
    /// TAtlasPluginSettings.</summary>
    class function PageEnabled: Boolean; static;
    /// <summary>Sollen nach ASettings Atlas-Bereiche auf der Willkommensseite der IDE stehen?</summary>
    class function IdePageWanted(const ASettings: TAtlasPluginSettings): Boolean; static;
    /// <summary>Zugang für Adapter: lesen, speichern.</summary>
    class function Access: TAtlasWelcomeSettingsAccess; static;
    /// <summary>Speichert AValue als Layout der Willkommensseite; False, wenn es schon gespeichert ist.</summary>
    class function ChangeLayout(const AValue: string): Boolean; static;
    /// <inheritdoc/>
    class procedure Exchange(var AValues: TAtlasWelcomeValues; const AIo: TAtlasSettingsExchange); override;
    /// <inheritdoc/>
    class procedure Normalize(var AValues: TAtlasWelcomeValues); override;
  end;

implementation

uses
  System.Math,
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Contract.Unsaved,
  Atlas.IDE.Welcome.Page.Contract.Work,
  Atlas.IDE.Welcome.Shell.PageAccess;

const
  /// <summary>Werte von welcomePage.layout.</summary>
  cLayoutOff = 'off';
  cLayoutAtlas = 'atlas';
  /// <summary>welcomePage.widgets.items ohne Kacheln.</summary>
  cNoWidgets = '[]';

/// <summary>AText getrimmt; AEmpty, wenn nichts bleibt.</summary>
function TrimmedOr(const AText, AEmpty: string): string;
begin
  Result := Trim(AText);
  if Result = '' then
  begin
    Result := AEmpty;
  end;
end;

{ TAtlasWelcomeSettings }

class function TAtlasWelcomeSettings.PageEnabled: Boolean;
begin
  Result := TAtlasSettings.Current.WelcomePage;
end;

class function TAtlasWelcomeSettings.IdePageWanted(const ASettings: TAtlasPluginSettings): Boolean;
begin
  Result := ASettings.WelcomePage and From(ASettings).WelcomePageIdePage;
end;

class function TAtlasWelcomeSettings.Access: TAtlasWelcomeSettingsAccess;
begin
  Result := Default(TAtlasWelcomeSettingsAccess);
  Result.Current :=
    function: TAtlasWelcomeValues
    begin
      Result := TAtlasWelcomeSettings.Current;
    end;
  Result.Stored :=
    function: TAtlasWelcomeValues
    begin
      Result := TAtlasWelcomeSettings.Stored;
    end;
  Result.Update :=
    procedure(AValues: TAtlasWelcomeValues)
    begin
      TAtlasWelcomeSettings.Update(AValues);
    end;
end;

class function TAtlasWelcomeSettings.ChangeLayout(const AValue: string): Boolean;
var
  mValues: TAtlasWelcomeValues;
begin
  mValues := TAtlasWelcomeSettings.Stored;
  Result := not SameText(mValues.WelcomePageLayout, AValue);
  if Result then
  begin
    mValues.WelcomePageLayout := AValue;
    TAtlasWelcomeSettings.Update(mValues);
  end;
end;

class procedure TAtlasWelcomeSettings.Exchange(var AValues: TAtlasWelcomeValues; const AIo: TAtlasSettingsExchange);
begin
  AIo.Flag('WelcomePageIdePage', AValues.WelcomePageIdePage);
  AIo.Text('WelcomePageLayout', AValues.WelcomePageLayout);
  AIo.Flag('WelcomePageOpenOnStart', AValues.WelcomePageOpenOnStart);
  AIo.Flag('WelcomePageOpenWhenNoProject', AValues.WelcomePageOpenWhenNoProject);
  AIo.Flag('WelcomePageHeader', AValues.WelcomePageHeader);
  AIo.Flag('WelcomePageGreeting', AValues.WelcomePageGreeting);
  AIo.Text('WelcomePageWhatsNew', AValues.WelcomePageWhatsNew);
  AIo.Text('WhatsNewSeen', AValues.WhatsNewSeen);
  AIo.Flag('WelcomePageCustomLayout', AValues.WelcomePageCustomLayout);
  AIo.Number('WelcomePageColumns', AValues.WelcomePageColumns);
  AIo.Text('WelcomePageLayouts', AValues.WelcomePageLayouts);
  AIo.Text('WelcomePageActiveLayout', AValues.WelcomePageActiveLayout);
  AIo.Flag('WelcomePageSearchSymbols', AValues.WelcomePageSearchSymbols);
  AIo.Flag('WelcomePageProjectStatus', AValues.WelcomePageProjectStatus);
  AIo.Number('WelcomePageMaxProjects', AValues.WelcomePageMaxProjects);
  AIo.Flag('WelcomePageUnsaved', AValues.WelcomePageUnsaved);
  AIo.Number('WelcomePageUnsavedMinAgeHours', AValues.WelcomePageUnsavedMinAgeHours);
  AIo.Number('WelcomePageUnsavedWarnHours', AValues.WelcomePageUnsavedWarnHours);
  AIo.Number('WelcomePageUnsavedAlertHours', AValues.WelcomePageUnsavedAlertHours);
  AIo.Flag('WelcomePageUnsavedHideWhenClean', AValues.WelcomePageUnsavedHideWhenClean);
  AIo.Flag('WelcomePageStatusTile', AValues.WelcomePageStatusTile);
  AIo.Flag('WelcomePageStatusTileOnlyProblems', AValues.WelcomePageStatusTileOnlyProblems);
  AIo.Flag('WelcomePageHelp', AValues.WelcomePageHelp);
  AIo.Text('WelcomePageHelpReportFolder', AValues.WelcomePageHelpReportFolder);
  AIo.Flag('WelcomePageProjectSetup', AValues.WelcomePageProjectSetup);
  AIo.Flag('WelcomePageNewFromTemplate', AValues.WelcomePageNewFromTemplate);
  AIo.Flag('WelcomePageContinue', AValues.WelcomePageContinue);
  AIo.Number('WelcomePageContinueCount', AValues.WelcomePageContinueCount);
  AIo.Flag('WelcomePageContinueIncoming', AValues.WelcomePageContinueIncoming);
  AIo.Flag('WelcomePageContinueFetch', AValues.WelcomePageContinueFetch);
  AIo.Flag('WelcomePageContinueIssues', AValues.WelcomePageContinueIssues);
  AIo.Number('WelcomePageContinueIssuesCount', AValues.WelcomePageContinueIssuesCount);
  AIo.Flag('WelcomePageSaved', AValues.WelcomePageSaved);
  AIo.Text('WelcomePageTrendsSeries', AValues.WelcomePageTrendsSeries);
  AIo.Text('WelcomePageQuickActionsItems', AValues.WelcomePageQuickActionsItems);
  AIo.Text('WelcomePageQuickActionsConsole', AValues.WelcomePageQuickActionsConsole);
  AIo.Flag('WelcomePageWidgets', AValues.WelcomePageWidgets);
  AIo.Text('WelcomePageWidgetsItems', AValues.WelcomePageWidgetsItems);
  AIo.Text('WelcomePageWidgetsHidden', AValues.WelcomePageWidgetsHidden);
end;

class procedure TAtlasWelcomeSettings.Normalize(var AValues: TAtlasWelcomeValues);
begin
  if SameText(Trim(AValues.WelcomePageLayout), cLayoutAtlas) then
  begin
    AValues.WelcomePageLayout := cLayoutAtlas;
  end
  else
  begin
    AValues.WelcomePageLayout := cLayoutOff;
  end;
  AValues.WelcomePageWhatsNew := TAtlasPageRules.News.ModeName(
    TAtlasPageRules.News.ModeOf(AValues.WelcomePageWhatsNew));
  AValues.WhatsNewSeen := Trim(AValues.WhatsNewSeen);
  AValues.WelcomePageColumns := EnsureRange(AValues.WelcomePageColumns, TAtlasWelcomeLayout.cMinColumns,
    TAtlasWelcomeLayout.cMaxColumns);
  AValues.WelcomePageLayouts := Trim(AValues.WelcomePageLayouts);
  AValues.WelcomePageActiveLayout := TrimmedOr(AValues.WelcomePageActiveLayout, TAtlasWelcomeLayout.cDefaultName);
  AValues.WelcomePageMaxProjects := EnsureRange(AValues.WelcomePageMaxProjects, cAtlasProjectsMinCount,
    cAtlasProjectsMaxCount);
  AValues.WelcomePageUnsavedMinAgeHours := EnsureRange(AValues.WelcomePageUnsavedMinAgeHours, 0,
    cAtlasUnsavedMaxHours);
  AValues.WelcomePageUnsavedWarnHours := EnsureRange(AValues.WelcomePageUnsavedWarnHours, 0,
    cAtlasUnsavedMaxHours);
  // Rot nie vor gelb.
  AValues.WelcomePageUnsavedAlertHours := EnsureRange(AValues.WelcomePageUnsavedAlertHours,
    AValues.WelcomePageUnsavedWarnHours,
    cAtlasUnsavedMaxHours);
  AValues.WelcomePageContinueCount := EnsureRange(AValues.WelcomePageContinueCount, cAtlasContinueMinCount,
    cAtlasContinueMaxCount);
  AValues.WelcomePageContinueIssuesCount := EnsureRange(AValues.WelcomePageContinueIssuesCount,
    cAtlasIssueWorkMinCount,
    cAtlasIssueWorkMaxCount);
  AValues.WelcomePageTrendsSeries := TAtlasPageRules.Trends.NormalizeSeries(AValues.WelcomePageTrendsSeries);
  AValues.WelcomePageQuickActionsItems := TAtlasPageRules.QuickActions.NormalizedItems(
    AValues.WelcomePageQuickActionsItems);
  AValues.WelcomePageQuickActionsConsole := TAtlasPageRules.QuickActions.NormalizedConsole(
    AValues.WelcomePageQuickActionsConsole);
  AValues.WelcomePageHelpReportFolder := Trim(AValues.WelcomePageHelpReportFolder);
  AValues.WelcomePageWidgetsItems := TrimmedOr(AValues.WelcomePageWidgetsItems, cNoWidgets);
  AValues.WelcomePageWidgetsHidden := Trim(AValues.WelcomePageWidgetsHidden);
end;

end.
