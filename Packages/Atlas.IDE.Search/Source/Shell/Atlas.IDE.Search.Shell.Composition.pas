/// <summary>Komposition des Moduls Suche: meldet das Modul an und stellt seine Teile über den Scope bereit.</summary>
/// <remarks>
/// Modul Suche (#1455): setzt die Atlas-Suche (#877,
/// #878, Ersetzen #893), „Units suchen“ (#777, Unit verwenden und Formulare
/// #786) und das Fenster „Atlas-Abfrage“ (#1351) zusammen (Teile in Atlas.IDE.Search.Shell.*). Sie meldet in ihrer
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
/// Die Objekte der Teile (TAtlasIdeSearch, TAtlasIdeUnitSearch, TAtlasIdeCodeQuery) gehören dieser Unit: Der Start
/// legt sie an, der Stopp gibt sie frei; Befehle ohne laufenden Teil tun nichts.
/// Modulklasse, Befehle, Menü und Tasten stehen in Atlas.IDE.Search.Adapters.Module.</remarks>
unit Atlas.IDE.Search.Shell.Composition;

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Search.Find.Hosting.Settings,
  Atlas.IDE.Search.Shell.SettingsSections,
  Atlas.IDE.Search.Shell.Texts,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Session,
  System.JSON,
  Atlas.IDE.Base.Core.Host,
  Atlas.ToolsApi.Editor.ExitPoints,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Shell.Services,
  Atlas.IDE.Search.Find.Hosting.Commands,
  Atlas.IDE.Search.UnitSearch.Hosting.Commands,
  Atlas.IDE.Search.Query.Hosting.Service,
  Atlas.IDE.Search.OutputSource.Hosting.Service,
  Atlas.IDE.Search.Shell.Query,
  Atlas.IDE.Search.Shell.BookmarkHits,
  Atlas.IDE.Search.Shell.Activity,
  Atlas.IDE.Search.Adapters.Module,
  Atlas.IDE.Search.Shell.Meaning,
  Atlas.IDE.Search.Shell.OutputSource,
  Atlas.IDE.Search.UnitSearch.Hosting.Settings;

var
  GScope: IAtlasModuleScope;
  // Die Teile der Feature-Tabelle; nil, solange sie nicht laufen.
  GSearch: TAtlasIdeSearch;
  GUnitSearch: TAtlasIdeUnitSearch;
  GQuery: TAtlasIdeCodeQuery;
  // Herkunft einer Ausgabe; lebt von der An- bis zur Abmeldung, damit der letzte Text einen Stopp übersteht.
  GOutput: TAtlasOutputSearch;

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
  Result := (GSearch <> nil) and GSearch.TryNext(ABackward);
end;

function ExitPointNext(ABackward: Boolean): Boolean;
begin
  Result := TAtlasIdeExitPoints.TryJump(ABackward);
end;

/// <summary>Befehl für die Suche nach Werten (#2607) am laufenden Server (startet keinen); '' ohne Server oder
/// Antwort. Aus jedem Thread: Die Suche über Dateien fragt aus ihrem eigenen.</summary>
function ValueAnswer(const ACommand: string; AArguments: TJSONArray; ATimeoutMs: Cardinal): string;
var
  mSession: TLspSession;
  mAnswer: TJSONValue;
begin
  Result := '';
  mSession := TAtlasIdeHost.RunningSession;
  if (mSession = nil) or not mSession.Initialized then
  begin
    AArguments.Free;
    Exit;
  end;
  mAnswer := mSession.ExecuteCommand(ACommand, AArguments, ATimeoutMs);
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
  Result.Message := Warn;
end;

procedure StartSearch;
begin
  UseFindServices(FindServices);
  GSearch := TAtlasIdeSearch.Create;
end;

/// <summary>Zusatzquelle der Palette mit „?“ (#2294); nil, solange die Suche nicht läuft.</summary>
function MeaningPaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if GSearch <> nil then
  begin
    Result := TAtlasSearchMeaning.PaletteSource(GScope);
  end;
end;

/// <summary>Herkunft einer Ausgabe (#2613); nur, solange die Suche läuft.</summary>
procedure FindOutputSource;
begin
  if GSearch <> nil then
  begin
    GOutput.Run;
  end;
end;

procedure StopSearch;
begin
  TAtlasSearchMeaning.Release;
  TAtlasSearchOutput.Release;
  FreeAndNil(GSearch);
  UseFindServices(Default(TAtlasFindServices));
end;

function SearchStarted: Boolean;
begin
  Result := GSearch <> nil;
end;

function RunningSearch: TAtlasIdeSearch;
begin
  Result := GSearch;
end;

// Befehle der Suche: nichts, solange sie nicht läuft.
procedure ShowSearch;
begin
  if GSearch <> nil then
  begin
    GSearch.Show;
  end;
end;

procedure ShowInMethod;
begin
  if GSearch <> nil then
  begin
    GSearch.ShowInMethod;
  end;
end;

procedure ShowReplace;
begin
  if GSearch <> nil then
  begin
    GSearch.ShowReplace;
  end;
end;

procedure FindNext;
begin
  if GSearch <> nil then
  begin
    GSearch.FindNext;
  end;
end;

procedure FindPrevious;
begin
  if GSearch <> nil then
  begin
    GSearch.FindPrevious;
  end;
end;

procedure ClearHighlights;
begin
  if GSearch <> nil then
  begin
    GSearch.ClearHighlights;
  end;
end;

procedure KeepResults;
begin
  if GSearch <> nil then
  begin
    GSearch.KeepResults;
  end;
end;

procedure ShowKeptResults;
begin
  if GSearch <> nil then
  begin
    GSearch.ShowKeptResults;
  end;
end;

procedure SelectAllHits;
begin
  if GSearch <> nil then
  begin
    GSearch.SelectAll;
  end;
end;

procedure BookmarkHits;
begin
  TAtlasSearchBookmarkHits.Run(GSearch);
end;

function BookmarkHitsVisible: Boolean;
begin
  Result := TAtlasSearchBookmarkHits.Visible(GSearch);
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
  GUnitSearch := TAtlasIdeUnitSearch.Create(UnitSearchServices);
end;

procedure StopUnitSearch;
begin
  FreeAndNil(GUnitSearch);
end;

function UnitSearchStarted: Boolean;
begin
  Result := GUnitSearch <> nil;
end;

// Befehle von „Units suchen“: nichts, solange der Teil nicht läuft.
procedure ShowUnitSearch;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.Show;
  end;
end;

procedure ShowUnitSearchIde;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.ShowIdeDialog;
  end;
end;

procedure ShowUseUnit;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.ShowUseUnit;
  end;
end;

procedure ShowUseUnitIde;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.ShowUseUnitIdeDialog;
  end;
end;

procedure ShowForms;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.ShowForms;
  end;
end;

procedure ShowFormsIde;
begin
  if GUnitSearch <> nil then
  begin
    GUnitSearch.ShowFormsIdeDialog;
  end;
end;

function HookedActionName: string;
var
  mAction: TBasicAction;
begin
  Result := '';
  mAction := nil;
  if GUnitSearch <> nil then
  begin
    mAction := GUnitSearch.HookedAction;
  end;
  if mAction <> nil then
  begin
    Result := mAction.Name;
  end;
end;

{ Atlas-Abfrage (#1351) }

procedure StartQuery;
begin
  GQuery := NewCodeQuery(GScope);
end;

procedure StopQuery;
begin
  FreeAndNil(GQuery);
end;

function QueryStarted: Boolean;
begin
  Result := GQuery <> nil;
end;

procedure ShowQuery;
begin
  if GQuery <> nil then
  begin
    GQuery.ShowWindow;
  end;
end;

{ Modulklasse }

procedure ApplySettings;
begin
  if GSearch <> nil then
  begin
    GSearch.ApplySettings;
  end;
  if GQuery <> nil then
  begin
    GQuery.ApplySettings;
  end;
end;

procedure ThemeChanged;
begin
  if GQuery <> nil then
  begin
    GQuery.ThemeChanged;
  end;
  if GSearch <> nil then
  begin
    GSearch.ThemeChanged;
  end;
end;

/// <summary>Beschriftungen der Befehle und Menüs für die Modulklasse.</summary>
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

/// <summary>Was die Modulklasse von den Features aufruft.</summary>
function ModuleParts: TAtlasSearchModuleParts;
begin
  Result := Default(TAtlasSearchModuleParts);
  Result.ShowSearch := ShowSearch;
  Result.ShowInMethod := ShowInMethod;
  Result.ShowReplace := ShowReplace;
  Result.FindNext := FindNext;
  Result.FindPrevious := FindPrevious;
  Result.ClearHighlights := ClearHighlights;
  Result.KeepResults := KeepResults;
  Result.ShowKeptResults := ShowKeptResults;
  Result.SelectAll := SelectAllHits;
  Result.SearchNext := SearchNext;
  Result.ExitPointNext := ExitPointNext;
  Result.ShowUnitSearch := ShowUnitSearch;
  Result.ShowUnitSearchIde := ShowUnitSearchIde;
  Result.ShowUseUnit := ShowUseUnit;
  Result.ShowUseUnitIde := ShowUseUnitIde;
  Result.ShowForms := ShowForms;
  Result.ShowFormsIde := ShowFormsIde;
  Result.HookedActionName := HookedActionName;
  Result.ShowQuery := ShowQuery;
  Result.QueryEnabled := TAtlasIdeCodeQuery.Enabled;
  Result.BookmarkHits := BookmarkHits;
  Result.BookmarkHitsVisible := BookmarkHitsVisible;
  Result.ApplySettings := ApplySettings;
  Result.ThemeChanged := ThemeChanged;
  Result.Captions := ModuleCaptions;
  Result.PaletteSource := MeaningPaletteSource;
  Result.FindOutputSource := FindOutputSource;
  Result.FindOutputSourceVisible := TAtlasSearchOutput.Visible;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  // Mit den Editorbefehlen ab dem abgesicherten Start; ihre Einstellungen prüfen die Teile selbst.
  Result := [
    TAtlasFeaturePart.AtLevel('Search', TAtlasSafeLevel.Safe, SearchStarted, StartSearch, StopSearch),
    TAtlasFeaturePart.AtLevel('UnitSearch', TAtlasSafeLevel.Safe, UnitSearchStarted, StartUnitSearch,
      StopUnitSearch),
    TAtlasFeaturePart.AtLevel('Query', TAtlasSafeLevel.Safe, QueryStarted, StartQuery, StopQuery)];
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
  GOutput := TAtlasSearchOutput.NewSearch(GScope);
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
  ProvideSearchActivity(GScope, RunningSearch);
  ProvideSettingsSections(GScope);
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasSearchModule.cModuleId, HInstance, nil);
  FreeAndNil(GOutput);
end;

initialization
  TAtlasModuleHost.Load(TAtlasSearchModule.cModuleId, RegisterModule, UnregisterModule);

finalization
  TAtlasModuleHost.Unload(TAtlasSearchModule.cModuleId, HInstance, UnregisterModule);

end.
