/// <summary>Modul Designer: meldet das Modul an und erzeugt die Designer-Leiste über dem Formular-Designer.</summary>
/// <remarks>
/// Modul Designer (#1455): einzige Unit, die die Designer-Leiste
/// (#1442) über dem Formular-Designer erzeugt. Sie meldet in ihrer
/// Initialisierung das Modul „atlas.designer“ (Modulschalter designer, #1454)
/// bei der Registry von Base an und stellt über dessen Scope den Teil
/// DesignerBar der Feature-Tabelle und Hörer für Einstellungen und Thema
/// bereit, dazu Befehl, Menüeinträge und Taste „Im Designer zeigen“ (#511,
/// designer.showInDesigner) und „Eigenschaften suchen …“ im Atlas-Menü (#524,
/// designer.propertySearch) sowie „Verwendungen im Code“ im Atlas-Menü (#750,
/// designer.usages) und das eigene Desktop-Layout im Designer mit dem Befehl
/// „Aktuelles Layout als Designer-Layout speichern …“ (#2079, designer.layout).
/// Die andockbaren Fenster der Leiste, Atlas-Struktur (designer.structure) und
/// Ereignis-Karte (designer.eventMap), öffnen auch die Befehle
/// Atlas.DesignerStructure und Atlas.DesignerEventMap: im Untermenü Designer
/// des Atlas-Menüs und unter Ansicht › Atlas › Designer, sichtbar nur bei
/// laufender Leiste (editor.designerBar) und eingeschalteter Funktion.
/// Die Benachrichtigungen des Designers (#722, Teil Forms) bleiben in
/// Base. Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
/// Modulklasse, Befehle, Menü und Taste stehen in Atlas.IDE.Designer.Adapters.Module; was die Befehle tun, reicht die
/// Composition als Methodenreferenzen hinein. Logik des Features, Dienste von Base und Surfaces stecken im
/// TAtlasDesignerContext: Die Composition legt ihn beim Anmelden an, reicht ihn Leiste und Befehlen im Konstruktor und
/// gibt ihn beim Abmelden zuletzt frei (#3093).</remarks>
unit Atlas.IDE.Designer.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.FormLocate,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.SettingsSection,
  Atlas.Vcl.Options.Section,
  Atlas.IDE.Base.Core.SettingsSection,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.IDE.Base.Core.Host,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.ViewTexts,
  Atlas.IDE.Designer.Forms.Hosting.ShowComponent,
  Atlas.IDE.Designer.Forms.Hosting.PropertySearch,
  Atlas.IDE.Designer.Forms.Hosting.Usages,
  Atlas.IDE.Designer.Forms.Hosting.Structure,
  Atlas.IDE.Designer.Forms.Hosting.EventMap,
  Atlas.IDE.Designer.Forms.Hosting.Bar,
  Atlas.IDE.Designer.Forms.Hosting.DesktopLayout,
  Atlas.IDE.Designer.Forms.Hosting.FormHits,
  Atlas.IDE.Designer.Shell.Services,
  Atlas.IDE.Designer.Shell.Activity,
  Atlas.IDE.Designer.Shell.Texts,
  Atlas.IDE.Designer.Shell.Throttles,
  Atlas.IDE.Designer.Forms.Contract.Throttles,
  Atlas.IDE.Designer.Forms.Hosting.Commands,
  Atlas.IDE.Designer.Adapters.FormLocate,
  Atlas.IDE.Designer.Adapters.Module;

var
  GScope: IAtlasModuleScope;
  // Logik, Dienste und Surfaces für alles Folgende; vom Anmelden bis zum Ende des Abmeldens.
  GContext: TAtlasDesignerContext;
  // Suche und Verwendungen: von der Anmeldung bis nach dem Abmelden, weil Leiste und Menü beide benutzen und das Modul
  // vor der Leiste stoppt.
  GSearch: TAtlasIdePropertySearch;
  GUsages: TAtlasIdeDesignerUsages;
  // Vom Start bis zum Stopp des Moduls.
  GShow: TAtlasIdeShowComponent;
  GLayout: TAtlasIdeDesktopLayout;
  // Designer-Leiste; nil, solange sie nicht läuft.
  GBar: TAtlasIdeDesignerBar;
  // Takte der Leiste und ihrer Fenster (#4009); gelten bis zum Abmelden.
  GThrottles: TAtlasDesignerThrottles;

procedure ShowMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

/// <summary>Geltender Takt der Leiste.</summary>
function DesignerBarTickMs: Integer;
begin
  Result := GThrottles.Bar.TickMs;
end;

/// <summary>Werkzeuge und Fenster der Leiste mit ihren Takten.</summary>
function NewDesignerCommands(AOnMessage: TProc<string>): TAtlasIdeDesignerCommands;
begin
  Result := TAtlasIdeDesignerCommands.Create(GContext, AOnMessage, GThrottles, GSearch, GUsages);
end;

procedure StartDesignerBar;
var
  mHooks: TAtlasIdeDesignerBar.THooks;
begin
  mHooks := Default(TAtlasIdeDesignerBar.THooks);
  mHooks.Message := ShowMessage;
  mHooks.TickMs := DesignerBarTickMs;
  mHooks.NewCommands := NewDesignerCommands;
  FreeAndNil(GBar);
  GBar := TAtlasIdeDesignerBar.Create(GContext, mHooks);
end;

procedure StopDesignerBar;
begin
  FreeAndNil(GBar);
end;

function DesignerBarStarted: Boolean;
begin
  Result := GBar <> nil;
end;

/// <summary>Laufende Leiste; nil, solange sie nicht läuft.</summary>
function RunningBar: TAtlasIdeDesignerBar;
begin
  Result := GBar;
end;

function ModuleScope: IAtlasModuleScope;
begin
  Result := GScope;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  // Designer-Leiste (#1442): ab abgesichertem Start und solange editor.designerBar an ist.
  Result := [
    TAtlasFeaturePart.When('DesignerBar',
      function(ALevel: TAtlasSafeLevel): Boolean
      begin
        Result := (ALevel <> TAtlasSafeLevel.Minimal) and TAtlasSettings.Current.EditorDesignerBar;
      end, DesignerBarStarted, StartDesignerBar, StopDesignerBar)];
end;

/// <summary>Layouts der IDE für die Auswahlliste „Layout für den Designer“ (#2079).</summary>
function DesktopLayoutNames: TFunc<TArray<string>>;
begin
  Result :=
    function: TArray<string>
    begin
      Result := nil;
      if GContext <> nil then
      begin
        Result := TAtlasIdeDesktopLayout.Names(GContext);
      end;
    end;
end;

/// <summary>Anzeige der Suchtreffer in Formulardateien für den Adapter (eigene Routine: kein gemeinsamer Rahmen).
/// </summary>
function FormHitShow: TAtlasFormHitShow;
begin
  Result :=
    function(const AFormFile, AComponentPath, APropertyPath: string): Boolean
    begin
      Result := TAtlasIdeFormHits.Show(AFormFile, AComponentPath, APropertyPath, ShowMessage);
    end;
end;

/// <summary>Neuer Abschnitt „Editor“ für eine Optionsseite.</summary>
function NewSettings: TAtlasOptionsSection;
begin
  Result := TAtlasDesignerSettingsSection.Create(GContext.State.DesktopLayouts, DesktopLayoutNames());
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasSettingsSectionAdapter.ProvideFrom(GScope, NewSettings);
end;

/// <summary>„Im Designer zeigen“ (#511), abgesichert.</summary>
procedure ShowInDesigner;
begin
  if GShow <> nil then
  begin
    TAtlasGuard.Run(TAtlasFeature.DesignerBar, GShow.Run);
  end;
end;

function ShowInDesignerVisible: Boolean;
begin
  Result := TAtlasSettings.Current.DesignerShowInDesigner;
end;

function ShowInDesignerKey: Integer;
begin
  Result := TAtlasSettings.Current.DesignerShowInDesignerKey;
end;

/// <summary>„Eigenschaften suchen …“ (#524), abgesichert.</summary>
procedure SearchProperties;
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      GSearch.Run(False);
    end);
end;

function SearchPropertiesVisible: Boolean;
begin
  Result := TAtlasIdePropertySearch.Available(TAtlasSettings.Current);
end;

/// <summary>„Verwendungen im Code“ (#750), abgesichert.</summary>
procedure ShowUsages;
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, GUsages.Run);
end;

function UsagesVisible: Boolean;
begin
  Result := TAtlasIdeDesignerUsages.Available(TAtlasSettings.Current);
end;

/// <summary>„Aktuelles Layout als Designer-Layout speichern …“ (#2079), abgesichert.</summary>
procedure SaveDesignerLayout;
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar, TAtlasIdeDesktopLayout.SaveCurrent);
end;

function SaveDesignerLayoutVisible: Boolean;
begin
  Result := TAtlasIdeDesktopLayout.Enabled;
end;

/// <summary>Andockbares Fenster AId der Designer-Leiste öffnen oder nach vorn holen, abgesichert.</summary>
procedure PresentView(const AId: string);
begin
  TAtlasGuard.Run(TAtlasFeature.DesignerBar,
    procedure
    begin
      if GBar <> nil then
      begin
        GBar.Present(AId);
      end;
    end);
end;

procedure ShowStructure;
begin
  PresentView(TAtlasIdeStructure.cId);
end;

/// <summary>Atlas-Struktur (#609): nur mit laufender Leiste und designer.structure.</summary>
function StructureVisible: Boolean;
begin
  Result := DesignerBarStarted and TAtlasDesignerSettings.Current.DesignerStructure;
end;

procedure ShowEventMap;
begin
  PresentView(TAtlasIdeEventMap.cId);
end;

/// <summary>Ereignis-Karte (#612): nur mit laufender Leiste und designer.eventMap.</summary>
function EventMapVisible: Boolean;
begin
  Result := DesignerBarStarted and TAtlasDesignerSettings.Current.DesignerEventMap;
end;

/// <summary>Befehle beim Start des Moduls einrichten.</summary>
procedure StartCommands;
begin
  FreeAndNil(GShow);
  FreeAndNil(GLayout);
  GShow := TAtlasIdeShowComponent.Create(GContext, ShowMessage);
  GLayout := TAtlasIdeDesktopLayout.Create(GContext, ShowMessage);
end;

/// <summary>Räumt ab, was die Befehle zeigen: Menü, Treffer, Taste, Zähler und der Takt des Desktop-Layouts.</summary>
procedure StopCommands;
begin
  FreeAndNil(GShow);
  GSearch.Release;
  GUsages.Release;
  FreeAndNil(GLayout);
end;

procedure ApplyBarSettings;
begin
  if GBar <> nil then
  begin
    GBar.ApplySettings;
  end;
end;

procedure BarThemeChanged;
begin
  if GBar <> nil then
  begin
    GBar.ThemeChanged;
  end;
end;

function MenuGroup: string;
begin
  Result := TAtlasDesignerStrings.Text(TAtlasDesignerTextId.MenuGroupDesigner);
end;

function ShowInDesignerCaption: string;
begin
  Result := TAtlasDesignerShellTexts.Text(TAtlasDesignerShellTextId.DesignerShowCommand);
end;

function PropertySearchCaption: string;
begin
  Result := TAtlasDesignerShellTexts.Text(TAtlasDesignerShellTextId.PropertySearchCommand);
end;

function UsagesCaption: string;
begin
  Result := TAtlasDesignerShellTexts.Text(TAtlasDesignerShellTextId.UsagesCommand);
end;

function SaveLayoutCaption: string;
begin
  Result := TAtlasDesignerShellTexts.Text(TAtlasDesignerShellTextId.DesktopSaveCommand);
end;

function StructureCaption: string;
begin
  Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.StCaption);
end;

function EventMapCaption: string;
begin
  Result := TAtlasDesignerViewStrings.Text(TAtlasDesignerViewTextId.EmCaption);
end;

function CommandHooks(const ACaption: TFunc<string>; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasDesignerCommandHooks;
begin
  Result.Caption := ACaption;
  Result.Run := ARun;
  Result.Visible := AVisible;
end;

/// <summary>Was die Modulklasse tut, als Methodenreferenzen.</summary>
function ModuleHooks: TAtlasDesignerModuleHooks;
begin
  Result := Default(TAtlasDesignerModuleHooks);
  Result.Start := StartCommands;
  Result.Stop := StopCommands;
  Result.ApplySettings := ApplyBarSettings;
  Result.ThemeChanged := BarThemeChanged;
  Result.MenuGroup := MenuGroup;
  Result.ShowInDesigner := CommandHooks(ShowInDesignerCaption, ShowInDesigner, ShowInDesignerVisible);
  Result.ShowInDesignerKey := ShowInDesignerKey;
  Result.PropertySearch := CommandHooks(PropertySearchCaption, SearchProperties, SearchPropertiesVisible);
  Result.Usages := CommandHooks(UsagesCaption, ShowUsages, UsagesVisible);
  Result.SaveLayout := CommandHooks(SaveLayoutCaption, SaveDesignerLayout, SaveDesignerLayoutVisible);
  Result.Structure := CommandHooks(StructureCaption, ShowStructure, StructureVisible);
  Result.EventMap := CommandHooks(EventMapCaption, ShowEventMap, EventMapVisible);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasDesignerModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasDesignerModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  // Logik und Dienste zuerst: Leiste und Befehle rechnen ab dem Start über sie.
  GContext := TAtlasDesignerShellServices.NewContext;
  GSearch := TAtlasIdePropertySearch.Create(GContext, ShowMessage);
  GUsages := TAtlasIdeDesignerUsages.Create(GContext, ModuleScope, ShowMessage);
  mModule := TAtlasDesignerModule.Create(ModuleHooks);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasDesignerSettings.AddRule);
  // Vor den Teilen: Die Leiste nimmt die Takte beim Start.
  GThrottles := ProvideDesignerThrottles(GScope);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  // Suchtreffer in Formulardateien (#2291): die Suche fragt den Vertrag, ohne das Modul zu kennen.
  GScope.Provide(IAtlasFormLocate, TAtlasDesignerFormLocate.Create(FormHitShow()) as IAtlasFormLocate);
  ProvideSettingsSections;
  // Atlas-Struktur und Ereignis-Karte in den Aktivitätsleisten (#3055).
  ProvideDesignerActivities(GScope, RunningBar);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasDesignerModule.cModuleId, HInstance, nil);
  GThrottles := Default(TAtlasDesignerThrottles);
  FreeAndNil(GUsages);
  FreeAndNil(GSearch);
  // Regel 3: nach dem Abmelden erreicht nichts mehr Logik und Dienste des Moduls.
  FreeAndNil(GContext);
end;

initialization
  TAtlasModuleHost.Load(TAtlasDesignerModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasDesignerModule.cModuleId, HInstance, UnregisterModule);

end.
