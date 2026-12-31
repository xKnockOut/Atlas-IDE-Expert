/// <summary>Modul Willkommensseite: meldet das Modul atlas.welcome an und erzeugt die Willkommensseite.</summary>
/// <remarks>
/// Modul Willkommensseite (#1455): einzige Unit, die die
/// Willkommensseite (#753) erzeugt. Sie meldet in ihrer Initialisierung das
/// Modul „atlas.welcome“ (Modulschalter welcome) bei der Registry von Base an
/// und stellt über dessen Scope bereit:
/// - den Teil Welcome der Feature-Tabelle (Aufbau in
///   TAtlasIdeWelcomeStartup); er läuft auch im abgesicherten Start, sobald
///   die Zeilen des Statusfelds laufen, die die Zustandskachel (#754) zeigt,
/// - die Befehle der Seite (Palette und Atlas-Menü): Atlas-Start, Layout
///   anwenden und zurücksetzen, Seite anpassen (#767), „Neu in Atlas“ (#756),
///   Projekt einrichten (#759) und Weiterarbeiten (#755); der Zugang zum
///   Build-Server (#763) gehört mit der Kachel „Testergebnisse“
///   zum Modul Tracker,
/// - die Einträge im Atlas-Menü und unter Ansicht › Atlas,
/// - Einstellungen und Thema an die laufende Seite,
/// - den Abschnitt der Optionsseite (Atlas.IDE.Welcome.Shell.SettingsSection.Build).
/// Modulklasse, Befehle und Menüeinträge stehen in Atlas.IDE.Welcome.Adapters.Module.
/// Andere Module erreicht die Seite nur über Verträge (TAtlasWelcomeNeighbors,
/// Kacheln über Atlas.IDE.Base.Foundation.WelcomeTiles). Abmelden in der
/// Finalisierung, solange Base läuft (Regel 5); passt die Vertragsversion von
/// Base nicht, meldet sich das Modul nicht an (Regel 7).</remarks>
unit Atlas.IDE.Welcome.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Shell.SettingsSection.Build,
  Atlas.IDE.Welcome.Adapters.SettingsSection,
  Atlas.IDE.Welcome.Adapters.Discover,
  Atlas.IDE.Welcome.Shell.Composition.Startup,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.IDE.Welcome.Page.Providers.Rules,
  Atlas.IDE.Welcome.Page.Hosting.Rules,
  Atlas.IDE.Welcome.Adapters.Module,
  Atlas.IDE.Welcome.Foundation.Settings,
  Atlas.IDE.Welcome.Shell.DiscoverUsage;

var
  GScope: IAtlasModuleScope;

{ Teil Welcome }

procedure StartPage;
begin
  TAtlasIdeWelcomeStartup.Start(GScope);
end;

procedure StopPage;
begin
  TAtlasIdeWelcomeStartup.Stop;
end;

function PageStarted: Boolean;
begin
  Result := TAtlasIdeWelcomeStartup.Current <> nil;
end;

{ Zugriff der Modulklasse auf die laufende Seite }

function HasPage: Boolean;
begin
  Result := TAtlasIdeWelcomeStartup.Current <> nil;
end;

function CanCustomize: Boolean;
begin
  Result := HasPage and TAtlasIdeWelcomeStartup.Current.Layouts.CanCustomize;
end;

function IdePageWith(AAtlas: Boolean): Boolean;
var
  mWelcome: TAtlasWelcomeValues;
begin
  mWelcome := TAtlasWelcomeSettings.Current;
  Result := TAtlasWelcomeSettings.PageEnabled and mWelcome.WelcomePageIdePage and
    (SameText(mWelcome.WelcomePageLayout, 'atlas') = AAtlas);
end;

procedure ShowStart;
begin
  TAtlasIdeWelcomeStartup.Current.ShowStart;
end;

procedure ApplyLayout;
begin
  TAtlasIdeWelcomeStartup.Current.ApplyLayout;
end;

procedure ResetLayout;
begin
  TAtlasIdeWelcomeStartup.Current.ResetLayout;
end;

procedure Customize;
begin
  TAtlasIdeWelcomeStartup.Current.Customize;
end;

procedure ShowNews(AView: TAtlasWhatsNewView);
begin
  TAtlasIdeWelcomeStartup.Current.ShowWhatsNew(AView);
end;

procedure Sync;
begin
  TAtlasIdeWelcomeStartup.Current.Sync;
end;

procedure ThemeChanged;
begin
  TAtlasIdeWelcomeStartup.Current.ThemeChanged;
end;

function HasNews: Boolean;
begin
  Result := (TAtlasIdeWelcomeStartup.Areas <> nil) and (TAtlasIdeWelcomeStartup.Areas.WhatsNew <> nil);
end;

function SetupActive: Boolean;
begin
  Result := TAtlasWelcomeSettings.PageEnabled and TAtlasWelcomeSettings.Current.WelcomePageProjectSetup;
end;

function AskSetup: Boolean;
begin
  Result := (TAtlasIdeWelcomeStartup.Areas <> nil) and (TAtlasIdeWelcomeStartup.Areas.Setup <> nil);
  if Result then
  begin
    TAtlasIdeWelcomeStartup.Areas.Setup.Ask;
  end;
end;

procedure ResumeLatest;
begin
  if (TAtlasIdeWelcomeStartup.Areas <> nil) and (TAtlasIdeWelcomeStartup.Areas.ContinueWork <> nil) then
  begin
    TAtlasIdeWelcomeStartup.Areas.ContinueWork.ResumeLatest;
  end;
end;

/// <summary>Text des Befehls AId (Kennungen aus TAtlasWelcomeModule); sonst der Name der Gruppe im Menü.</summary>
function Caption(AId: string): string;
begin
  if AId = TAtlasWelcomeModule.cStartId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.MenuWelcomeStart);
  end
  else if AId = TAtlasWelcomeModule.cApplyId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.MenuWelcomeApply);
  end
  else if AId = TAtlasWelcomeModule.cResetId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.MenuWelcomeReset);
  end
  else if AId = TAtlasWelcomeModule.cCustomizeId then
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.CommandWelcomeCustomize);
  end
  else if AId = TAtlasWelcomeModule.cNewsId then
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeNewsShowCurrent);
  end
  else if AId = TAtlasWelcomeModule.cAllNewsId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeNewsShowAllCommand);
  end
  else if AId = TAtlasWelcomeModule.cSetupId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeSetupCommand);
  end
  else if AId = TAtlasWelcomeModule.cContinueId then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeContinueCommand);
  end
  else
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.MenuGroupWelcome);
  end;
end;

function ModuleHooks: TAtlasWelcomeModuleHooks;
begin
  Result := Default(TAtlasWelcomeModuleHooks);
  Result.HasPage := HasPage;
  Result.CanCustomize := CanCustomize;
  Result.IdePageWith := IdePageWith;
  Result.ShowStart := ShowStart;
  Result.ApplyLayout := ApplyLayout;
  Result.ResetLayout := ResetLayout;
  Result.Customize := Customize;
  Result.ShowNews := ShowNews;
  Result.Sync := Sync;
  Result.ThemeChanged := ThemeChanged;
  Result.HasNews := HasNews;
  Result.SetupActive := SetupActive;
  Result.AskSetup := AskSetup;
  Result.ResumeLatest := ResumeLatest;
  Result.Caption := Caption;
end;

{ Optionsdialog }

/// <summary>„Gesperrte Tipps wieder zeigen“ (#757).</summary>
procedure UnblockTips;
var
  mDiscover: TAtlasIdeDiscover;
begin
  mDiscover := nil;
  if TAtlasIdeWelcomeStartup.Areas <> nil then
  begin
    mDiscover := TAtlasIdeWelcomeStartup.Areas.Discover;
  end;
  TAtlasWelcomeDiscoverUsage.UnblockAll(mDiscover);
end;

/// <summary>Neuer Abschnitt „Willkommensseite“ für eine Optionsseite.</summary>
function NewSettings: TAtlasWelcomeSettingsBody;
begin
  Result := TAtlasWelcomeSettingsBuild.NewSection(UnblockTips);
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  Result := [
    // Abbau vor dem Statusfeld, dessen Zeilen die Zustandskachel beobachtet.
    TAtlasFeaturePart.When('Welcome',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasIdeHost.StatusLinesReady;
      end, PageStarted, StartPage, StopPage)];
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasWelcomeModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasWelcomeModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  // Die Ansichten entscheiden und formatieren nach den Regeln des Features; beim Abmelden zurück (ReleaseRules).
  TAtlasWelcomeRules.Use(TAtlasWelcomeRuleProviders.All);
  mModule := TAtlasWelcomeModule.Create(TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.ModuleName),
    ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasWelcomeSettings.AddRule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  // Ab der Anmeldung: Die Seite lässt sich auch bei ausgeschaltetem Modul einstellen.
  GScope.Provide(IAtlasSettingsSectionProvider, TAtlasIdeWelcomeSettings.Create(NewSettings) as
    IAtlasSettingsSectionProvider);
  Result := True;
end;

procedure ReleaseRules;
begin
  TAtlasWelcomeRules.Release;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasWelcomeModule.cModuleId, HInstance, ReleaseRules);
end;

initialization
  TAtlasModuleHost.Load(TAtlasWelcomeModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasWelcomeModule.cModuleId, HInstance, UnregisterModule);

end.
