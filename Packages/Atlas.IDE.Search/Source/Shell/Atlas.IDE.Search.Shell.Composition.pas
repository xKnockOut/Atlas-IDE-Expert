/// <summary>Komposition des Moduls Suche: meldet das Modul an und stellt seine Teile über den Scope bereit.</summary>
/// <remarks>
/// Modul Suche (#1455): einzige Unit, die die Atlas-Suche (#877,
/// #878, Ersetzen #893), „Units suchen“ (#777, Unit verwenden und Formulare
/// #786) und das Fenster „Atlas-Abfrage“ (#1351) einbindet. Sie meldet in ihrer
/// Initialisierung das Modul „atlas.search“ (Modulschalter search, #1454) bei
/// der Registry von Base an und stellt über dessen Scope bereit:
/// - die Teile Search, UnitSearch und Query der Feature-Tabelle,
/// - die Suche nach Bedeutung (#2294) als Zusatzquelle der Palette mit „?“ (Atlas.IDE.Search.Shell.Meaning),
/// - den Befehl „Herkunft einer Ausgabe“ (#2613, Atlas.IDE.Search.Shell.OutputSource),
/// - Befehle (Palette), darunter „Treffer als Lesezeichengruppe“ (#2557) über den Vertrag IAtlasBookmarkGroups,
///   den das Modul Lesezeichen bereitstellt (sichtbar nur mit diesem Modul), Einträge im Atlas-Menü und unter
///   Ansicht › Atlas,
/// - die Tasten (Strg+F, Strg+H, F3/Umschalt+F3 samt Austrittspunkten und
///   Markierungssuche von Base, In Methode suchen, Units suchen),
/// - Hörer für Einstellungen und Thema,
/// - die übernommene IDE-Aktion „Units“ (Strg+F12) für die
///   Tastenkürzel-Übersicht (IAtlasTakenActions),
/// - den Eintrag „Suche“ der Aktivitätsleisten (#3055): öffnet bzw. schließt die Suchleiste, Plakette mit den
///   Treffern der letzten Suche über Dateien.
/// Anfragen der Abfrage gehen über TAtlasIdeHost.RunRequestAsync: Antworten
/// erreichen das Modul nur, solange es angemeldet ist (Regel 3).
/// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
/// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
/// Modulklasse, Befehle, Menü und Tasten stehen in Atlas.IDE.Search.Adapters.Module.</remarks>
unit Atlas.IDE.Search.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Shell.Settings,
  Atlas.IDE.Search.Shell.SettingsSection,
  Atlas.IDE.Search.Shell.Texts,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  System.JSON,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.ExitPoints,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Shell.Services,
  Atlas.IDE.Search.Find.Hosting.Commands,
  Atlas.IDE.Search.UnitSearch.Hosting.Commands,
  Atlas.IDE.Search.Shell.Query,
  Atlas.IDE.Search.Shell.BookmarkHits,
  Atlas.IDE.Search.Shell.Activity,
  Atlas.IDE.Search.Adapters.Module,
  Atlas.IDE.Search.Shell.Meaning,
  Atlas.IDE.Search.Shell.OutputSource,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings;

const
  /// <summary>Werte der Suchleiste (#2607): beim Tippen lieber kein Treffer als die IDE aufhalten; der Server
  /// rechnet je Text nur Millisekunden.</summary>
  cValueTimeoutMs = 2000;
  cValueCommand = 'atlas.server.findValue';

var
  GScope: IAtlasModuleScope;
  GSearchStarted: Boolean;
  GUnitSearchStarted: Boolean;
  /// <summary>search.valueSystemColors (#2607), im Hauptthread gelesen: Die Suche über Dateien fragt aus ihrem
  /// eigenen Thread und liest die Einstellungen dort nicht.</summary>
  GValueSystemColors: Boolean;

{ Gemeinsam }

procedure Warn(AText: string);
begin
  TAtlasIdeHost.Warning(AText);
end;

function ActiveSession: TLspSession;
begin
  Result := TAtlasIdeHost.ActiveSession;
end;

{ Atlas-Suche (#877, #878) }

function SearchNext(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeSearch.TryNext(ABackward);
end;

function ExitPointNext(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeExitPoints.TryJump(ABackward);
end;

/// <summary>atlas.server.findValue (#2607) am laufenden Server (startet keinen); '' ohne Server oder Antwort. Aus
/// jedem Thread: Die Suche über Dateien fragt aus ihrem eigenen.</summary>
function ValueAnswer(const AValue, AText: string; AWithText: Boolean): string;
var
  mSession: TLspSession;
  mArgument: TJSONObject;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  Result := '';
  if TThread.CurrentThread.ThreadID = MainThreadID then
  begin
    GValueSystemColors := TAtlasSearchShellSettings.Current.SearchValueSystemColors;
  end;
  mSession := TAtlasIdeHost.RunningSession;
  if (mSession = nil) or not mSession.Initialized then
  begin
    Exit;
  end;
  mArgument := TJSONObject.Create;
  mArgument.AddPair('value', AValue);
  mArgument.AddPair('systemColors', TJSONBool.Create(GValueSystemColors));
  if AWithText then
  begin
    mArgument.AddPair('text', AText);
  end;
  mArguments := TJSONArray.Create;
  mArguments.AddElement(mArgument);
  mAnswer := mSession.ExecuteCommand(cValueCommand, mArguments, cValueTimeoutMs);
  try
    if mAnswer <> nil then
    begin
      Result := mAnswer.ToJSON([]);
    end;
  finally
    mAnswer.Free;
  end;
end;

/// <summary>Befehl der Suchleiste im Hintergrund, nebenläufig zu anderen Befehlen (Suche im Verlauf, #2289); startet
/// den Server bei Bedarf. Die Antwort nur, solange das Modul angemeldet ist.</summary>
function FindCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := (ActiveSession <> nil) and TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.Search, ACommand,
    AArgumentsJson, ATimeoutMs, ADone);
end;

function FindServices: TAtlasFindServices;
begin
  Result := SearchFindServices(ValueAnswer, FindCommand);
end;

procedure StartSearch;
begin
  UseFindServices(FindServices);
  TAtlasIdeSearch.Install(Warn);
  GSearchStarted := True;
end;

/// <summary>Zusatzquelle der Palette mit „?“ (#2294); nil, solange die Suche nicht läuft.</summary>
function MeaningPaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if GSearchStarted then
  begin
    Result := TAtlasSearchMeaning.PaletteSource(GScope);
  end;
end;

/// <summary>Herkunft einer Ausgabe (#2613); nur, solange die Suche läuft.</summary>
procedure FindOutputSource;
begin
  if GSearchStarted then
  begin
    TAtlasSearchOutput.Run(GScope);
  end;
end;

procedure StopSearch;
begin
  GSearchStarted := False;
  TAtlasSearchMeaning.Release;
  TAtlasSearchOutput.Release;
  TAtlasIdeSearch.Uninstall;
  UseFindServices(Default(TAtlasFindServices));
end;

function SearchStarted: Boolean;
begin
  Result := GSearchStarted;
end;

{ Units suchen (#777) }

/// <summary>Befehl der Unit-Suche im Hintergrund, nebenläufig zu anderen Befehlen (atlas.server.units braucht bei
/// großen Gruppen Sekunden); startet keinen Server. Die Antwort nur, solange das Modul angemeldet ist.</summary>
function UnitSearchCommand(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
  const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunServerCommandAsync(GScope, TAtlasFeature.UnitSearch, ACommand, AArgumentsJson,
    ATimeoutMs, ADone);
end;

function UnitSearchServices: TAtlasUnitSearchServices;
begin
  Result := SearchUnitServices(ActiveSession, Warn, UnitSearchCommand);
end;

procedure StartUnitSearch;
begin
  // Übernimmt Strg+F12, solange die Einstellungen es wollen.
  TAtlasIdeUnitSearch.Install(UnitSearchServices);
  GUnitSearchStarted := True;
end;

procedure StopUnitSearch;
begin
  GUnitSearchStarted := False;
  TAtlasIdeUnitSearch.Uninstall;
end;

function UnitSearchStarted: Boolean;
begin
  Result := GUnitSearchStarted;
end;

// Show ist überladen: eigene Routinen statt Methodenzeiger.
procedure ShowUnitSearch;
begin
  TAtlasIdeUnitSearch.Show;
end;

procedure ShowUnitSearchIde;
begin
  TAtlasIdeUnitSearch.ShowIdeDialog;
end;

procedure ShowUseUnit;
begin
  TAtlasIdeUnitSearch.ShowUseUnit;
end;

procedure ShowUseUnitIde;
begin
  TAtlasIdeUnitSearch.ShowUseUnitIdeDialog;
end;

procedure ShowForms;
begin
  TAtlasIdeUnitSearch.ShowForms;
end;

procedure ShowFormsIde;
begin
  TAtlasIdeUnitSearch.ShowFormsIdeDialog;
end;

function HookedActionName: string;
var
  mAction: TBasicAction;
begin
  Result := '';
  mAction := TAtlasIdeUnitSearch.HookedAction;
  if mAction <> nil then
  begin
    Result := mAction.Name;
  end;
end;

{ Atlas-Abfrage (#1351) }

procedure StartQuery;
begin
  TAtlasSearchQuery.Start(GScope);
end;

{ Modulklasse }

procedure ApplySettings;
begin
  TAtlasIdeSearch.ApplySettings;
  TAtlasSearchQuery.ApplySettings;
end;

procedure ThemeChanged;
begin
  TAtlasSearchQuery.ThemeChanged;
  TAtlasIdeSearch.ThemeChanged;
end;

/// <summary>Was die Modulklasse von den Features aufruft.</summary>
function ModuleCaptions: TAtlasSearchModuleCaptions;
begin
  Result := Default(TAtlasSearchModuleCaptions);
  Result.MenuGroupUnits := TAtlasSearchStrings.Text(TAtlasSearchTextId.MenuGroupUnits);
  Result.UnitSearchIdeDialog := TAtlasSearchStrings.Text(TAtlasSearchTextId.UnitSearchIdeDialog);
  Result.UseUnitCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.UseUnitCommand);
  Result.UseUnitIdeDialog := TAtlasSearchStrings.Text(TAtlasSearchTextId.UseUnitIdeDialog);
  Result.FormsCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.FormsCommand);
  Result.FormsIdeDialog := TAtlasSearchStrings.Text(TAtlasSearchTextId.FormsIdeDialog);
  Result.SearchClearCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.SearchClearCommand);
  Result.SearchKeepCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.SearchKeepCommand);
  Result.SearchKeptCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.SearchKeptCommand);
  Result.QueryCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.QueryCommand);
  Result.BookmarkHitsCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.BookmarkHitsCommand);
  Result.OutputCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.OutputCommand);
end;

function ModuleParts: TAtlasSearchModuleParts;
begin
  Result := Default(TAtlasSearchModuleParts);
  Result.ShowSearch := TAtlasIdeSearch.Show;
  Result.ShowInMethod := TAtlasIdeSearch.ShowInMethod;
  Result.ShowReplace := TAtlasIdeSearch.ShowReplace;
  Result.FindNext := TAtlasIdeSearch.FindNext;
  Result.FindPrevious := TAtlasIdeSearch.FindPrevious;
  Result.ClearHighlights := TAtlasIdeSearch.ClearHighlights;
  Result.KeepResults := TAtlasIdeSearch.KeepResults;
  Result.ShowKeptResults := TAtlasIdeSearch.ShowKeptResults;
  Result.SelectAll := TAtlasIdeSearch.SelectAll;
  Result.SearchNext := SearchNext;
  Result.ExitPointNext := ExitPointNext;
  Result.ShowUnitSearch := ShowUnitSearch;
  Result.ShowUnitSearchIde := ShowUnitSearchIde;
  Result.ShowUseUnit := ShowUseUnit;
  Result.ShowUseUnitIde := ShowUseUnitIde;
  Result.ShowForms := ShowForms;
  Result.ShowFormsIde := ShowFormsIde;
  Result.HookedActionName := HookedActionName;
  Result.ShowQuery := TAtlasSearchQuery.Show;
  Result.QueryEnabled := TAtlasSearchQuery.Enabled;
  Result.BookmarkHits := TAtlasSearchBookmarkHits.Run;
  Result.BookmarkHitsVisible := TAtlasSearchBookmarkHits.Visible;
  Result.ApplySettings := ApplySettings;
  Result.ThemeChanged := ThemeChanged;
  Result.Captions := ModuleCaptions;
  Result.PaletteSource := MeaningPaletteSource;
  Result.FindOutputSource := FindOutputSource;
  Result.FindOutputSourceVisible := TAtlasSearchOutput.Visible;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  // Wie bisher mit den Editorbefehlen ab dem abgesicherten Start; ihre Einstellungen prüfen die Teile selbst.
  Result := [
    TAtlasFeaturePart.AtLevel('Search', TAtlasSafeLevel.Safe, SearchStarted, StartSearch, StopSearch),
    TAtlasFeaturePart.AtLevel('UnitSearch', TAtlasSafeLevel.Safe, UnitSearchStarted, StartUnitSearch,
      StopUnitSearch),
    TAtlasFeaturePart.AtLevel('Query', TAtlasSafeLevel.Safe, TAtlasSearchQuery.Started, StartQuery,
      TAtlasSearchQuery.Stop)];
end;

/// <summary>Abschnitte des Moduls im Optionsdialog (#1456): ab der Anmeldung, damit sich das Modul auch
/// ausgeschaltet einstellen lässt.</summary>
procedure ProvideSettingsSections;
begin
  TAtlasSearchUnitSearchSection.ProvideIn(GScope);
  TAtlasSearchQuerySection.ProvideIn(GScope);
end;

/// <summary>Modul anmelden und seine Beiträge bereitstellen; False, wenn Base fehlt oder die Vertragsversion
/// nicht passt.</summary>
function RegisterModule: Boolean;
var
  mRegistry: IAtlasModuleRegistry;
  mModule: TAtlasSearchModule;
  mRef: IInterface;
  mPart: IAtlasFeaturePart;
begin
  Result := False;
  // Regel 7: zuerst die Vertragsversion von Base, gegen die dieses Modul übersetzt ist.
  if not TAtlasModuleHost.Admit(TAtlasSearchModule.cModuleId, cAtlasCoreContractVersion, TAtlasVersion.cVersion,
    GScope, mRegistry) then
  begin
    Exit;
  end;
  mModule := TAtlasSearchModule.Create(TAtlasSearchStrings.Text(TAtlasSearchTextId.ModuleName), ModuleParts);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
  GScope.Own(TAtlasUnitSearchSettings.AddRule);
  GScope.Own(TAtlasFindSettings.AddRule);
  for mPart in Parts do
  begin
    GScope.Provide(IAtlasFeaturePart, mPart);
  end;
  GScope.Provide(IAtlasCommandSource, mRef);
  GScope.Provide(IAtlasMenuSource, mRef);
  GScope.Provide(IAtlasKeySource, mRef);
  GScope.Provide(IAtlasAppliesSettings, mRef);
  GScope.Provide(IAtlasFollowsTheme, mRef);
  GScope.Provide(IAtlasTakenActions, mRef);
  GScope.Provide(IAtlasPaletteSourceProvider, mRef);
  ProvideSearchActivity(GScope);
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasSearchModule.cModuleId, HInstance, nil);
end;

initialization
  TAtlasModuleHost.Load(TAtlasSearchModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasSearchModule.cModuleId, HInstance, UnregisterModule);

end.
