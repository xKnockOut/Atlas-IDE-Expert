/// <summary>Teil „ActivityBar“ der Kompositionswurzel: Aktivitätsleisten (#3055) mit den Beiträgen von Base anlegen und
/// abbauen.</summary>
/// <remarks>
/// Aktivitätsleisten (#3055) als Teil „ActivityBar“ der Feature-Tabelle, auch abgesichert (die Leisten sind ohne
/// ui.activityBar.enabled aus und lesen dann nichts):
/// - legt die Leisten an (TAtlasActivityBars) mit den Beiträgen der Registry, dem Atlas-Server aus dem Statusfeld und
///   den Atlas-Optionen,
/// - stellt die Fenster der IDE (Objektinspektor, Struktur, Projekte, Tool-Palette) und „Atlas-Prüfung“ als Einträge
///   bereit, wie ein Modul seine,
/// - meldet Befehl „Toggle Activity Bars“, Eintrag unter Ansicht › Atlas, Einstellungen und Thema über die Registry
///   an (TAtlasActivityBarSources).
/// Abbau rückwärts: erst alle Beiträge zurückziehen, dann die Leisten freigeben.</remarks>
unit Atlas.IDE.Base.Shell.Composition.ActivityBar;

interface

/// <summary>Aktivitätsleisten anlegen und die Fenster von Base als Einträge anmelden; nichts, wenn sie schon
/// laufen.</summary>
procedure StartActivityBars;
/// <summary>Anmeldungen der Leisten in umgekehrter Reihenfolge zurücknehmen und die Leisten freigeben.</summary>
procedure StopActivityBars;
/// <summary>Laufen die Aktivitätsleisten (zwischen StartActivityBars und StopActivityBars)?</summary>
function ActivityBarsStarted: Boolean;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.ActivityBar,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.ActivityItem,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Platform.Problems.Window,
  Atlas.IDE.Base.ActivityBar.Hosting.Items,
  Atlas.IDE.Base.ActivityBar.Hosting.Service,
  Atlas.IDE.Base.ActivityBar.Hosting.Texts,
  Atlas.IDE.Base.Shell.Composition.Status,
  Atlas.IDE.Base.Shell.Composition.Services;

const
  cProblemsId = 'atlas.problems';
  /// <summary>Codepunkt „Fehler“ in Segoe Fluent Icons / MDL2 Assets.</summary>
  cProblemsGlyph = $E783;
  /// <summary>Unter Struktur in der linken Leiste.</summary>
  cProblemsOrder = 60;

var
  GBars: TAtlasActivityBars;
  /// <summary>Beiträge an die Registry in Reihenfolge der Anmeldung.</summary>
  GRegistrations: TArray<IAtlasRegistration>;

function CurrentBars: TAtlasActivityBars;
begin
  Result := GBars;
end;

/// <summary>Fenster „Atlas-Prüfung“ (#909) als Eintrag.</summary>
function ProblemsItem: IAtlasActivityItem;
var
  mParts: TAtlasActivityItemParts;
begin
  mParts := Default(TAtlasActivityItemParts);
  mParts.Info.Id := cProblemsId;
  mParts.Info.Caption := TAtlasActivityBarStrings.Text(TAtlasActivityBarTextId.ItemProblems);
  mParts.Info.Glyph := cProblemsGlyph;
  mParts.Info.DefaultSide := TAtlasActivitySide.Left;
  mParts.Info.Order := cProblemsOrder;
  mParts.IsShown :=
    function: Boolean
    begin
      Result := TAtlasIdeProblemsWindow.Visible;
    end;
  mParts.Show :=
    procedure
    begin
      TAtlasIdeProblems.ShowWindow;
    end;
  mParts.Hide :=
    procedure
    begin
      TAtlasIdeProblemsWindow.Hide;
    end;
  mParts.DockTo :=
    procedure(ASide: TAtlasActivitySide)
    begin
      TAtlasIdeProblemsWindow.DockTo(ASide);
    end;
  Result := TAtlasActivityItem.Create(mParts);
end;

function BarHooks: TAtlasActivityBarHooks;
begin
  Result := Default(TAtlasActivityBarHooks);
  Result.Items :=
    function: TArray<IInterface>
    begin
      Result := TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasActivityItem);
    end;
  Result.Subscribe :=
    function(const AListener: IAtlasRegistryListener): IAtlasRegistration
    begin
      Result := AtlasModuleRegistry.Subscribe(AListener);
    end;
  Result.ServerState :=
    function: TAtlasStatusState
    begin
      Result := TAtlasStatusState.Neutral;
      if StatusField <> nil then
      begin
        Result := StatusField.State;
      end;
    end;
  Result.ServerHint :=
    function: string
    begin
      Result := '';
      if StatusField <> nil then
      begin
        Result := StatusField.Text;
      end;
    end;
  Result.ShowServer := ShowServerWindow;
  Result.AtlasOptions := OpenAtlasOptions;
end;

procedure Provide(const AIID: TGUID; const AObject: IInterface);
begin
  GRegistrations := GRegistrations + [AtlasModuleRegistry.Provide(AIID, AObject)];
end;

procedure StartActivityBars;
var
  mItem: IAtlasActivityItem;
  mSources: TAtlasActivityBarSources;
  mSourcesRef: IAtlasCommandSource;
begin
  if GBars <> nil then
  begin
    Exit;
  end;
  GBars := TAtlasActivityBars.Create(BarHooks);
  for mItem in TAtlasIdeWindowItem.All do
  begin
    Provide(IAtlasActivityItem, mItem);
  end;
  Provide(IAtlasActivityItem, ProblemsItem);
  mSources := TAtlasActivityBarSources.Create(CurrentBars);
  // Erst in eine Interface-Variable, damit das Objekt gezählt lebt, bevor die Registry es hält.
  mSourcesRef := mSources;
  Provide(IAtlasCommandSource, mSourcesRef);
  Provide(IAtlasMenuSource, mSources as IAtlasMenuSource);
  Provide(IAtlasAppliesSettings, mSources as IAtlasAppliesSettings);
  Provide(IAtlasFollowsTheme, mSources as IAtlasFollowsTheme);
end;

procedure StopActivityBars;
var
  mIndex: Integer;
begin
  for mIndex := High(GRegistrations) downto 0 do
  begin
    if GRegistrations[mIndex] <> nil then
    begin
      GRegistrations[mIndex].Revoke;
    end;
  end;
  GRegistrations := nil;
  FreeAndNil(GBars);
end;

function ActivityBarsStarted: Boolean;
begin
  Result := GBars <> nil;
end;

end.
