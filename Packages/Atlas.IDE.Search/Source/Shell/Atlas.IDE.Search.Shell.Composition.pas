unit Atlas.IDE.Search.Shell.Composition;

// Modul Suche (#1455): einzige Unit, die die Atlas-Suche (#877,
// #878, Ersetzen #893), „Units suchen“ (#777, Unit verwenden und Formulare
// #786) und das Fenster „Atlas-Abfrage“ (#1351) einbindet. Sie meldet in ihrer
// Initialisierung das Modul „atlas.search“ (Modulschalter search, #1454) bei
// der Registry von Base an und stellt über dessen Scope bereit:
// - die Teile Search, UnitSearch und Query der Feature-Tabelle,
// - Befehle (Palette), darunter „Treffer als Lesezeichengruppe“ (#2557) über den Vertrag IAtlasBookmarkGroups,
//   den das Modul Lesezeichen bereitstellt (sichtbar nur mit diesem Modul), Einträge im Atlas-Menü und unter
//   Ansicht › Atlas,
// - die Tasten (Strg+F, Strg+H, F3/Umschalt+F3 samt Austrittspunkten und
//   Markierungssuche von Base, In Methode suchen, Units suchen),
// - Hörer für Einstellungen und Thema,
// - die übernommene IDE-Aktion „Units“ (Strg+F12) für die
//   Tastenkürzel-Übersicht (IAtlasTakenActions).
// Anfragen der Abfrage gehen über TAtlasIdeHost.RunRequestAsync: Antworten
// erreichen das Modul nur, solange es angemeldet ist (Regel 3).
// Abmelden in der Finalisierung, solange Base läuft (Regel 5); passt die
// Vertragsversion von Base nicht, meldet sich das Modul nicht an (Regel 7).
// Modulklasse, Befehle, Menü und Tasten stehen in Atlas.IDE.Search.Adapters.Module.

interface

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Search.Shell.SettingsSection,
  Atlas.IDE.Search.Shell.Texts,
  Atlas.Text.Product.Version,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.FeatureParts,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Session,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  System.JSON,
  Atlas.IDE.Search.Query.Contract,
  Atlas.IDE.Search.Query.Model,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Base.Platform.ExitPoints,
  Atlas.IDE.Search.UnitSearch.Hosting.Actions,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Shell.Services,
  Atlas.IDE.Search.Find.Hosting.Commands,
  Atlas.IDE.Search.UnitSearch.Hosting.Commands,
  Atlas.IDE.Search.Query.Hosting.Service,
  Atlas.IDE.Base.Foundation.BookmarkGroups,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Search.Find.Contract,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.BookmarkPlaces,
  Atlas.IDE.Search.Adapters.Module;

const
  /// <summary>Symbolnamen beim Tippen im Fenster „Atlas-Abfrage“: lieber keine Vorschläge als die IDE aufhalten.
  /// </summary>
  cQuerySymbolTimeoutMs = 1500;

var
  GScope: IAtlasModuleScope;
  GSearchStarted: Boolean;
  GUnitSearchStarted: Boolean;
  GQueryStarted: Boolean;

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

function FindServices: TAtlasFindServices;
begin
  Result := SearchFindServices;
end;

procedure StartSearch;
begin
  UseFindServices(FindServices);
  TAtlasIdeSearch.Install(Warn);
  GSearchStarted := True;
end;

procedure StopSearch;
begin
  GSearchStarted := False;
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

/// <summary>Abbrechbare Anfrage an den laufenden Server (startet keinen); die Antwort nur, solange das Modul
/// angemeldet ist.</summary>
function QueryRequest(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal; const ACancelled: TFunc<Boolean>;
  const ADone: TProc<string>): Boolean;
begin
  Result := TAtlasIdeHost.RunRequestAsync(GScope, TAtlasFeature.Query,
    TAtlasServerRequest.Create(AMethod, AParamsJson, ATimeoutMs, ACancelled), ADone);
end;

/// <summary>Symbolnamen hinter APredicate für die Vervollständigung der Abfrage; nur mit laufendem Server.</summary>
function QuerySymbols(const APredicate, APrefix: string): TArray<string>;
var
  mSession: TLspSession;
  mSymbols: TArray<TAtlasSymbol>;
begin
  mSession := TAtlasIdeHost.RunningSession;
  if mSession = nil then
  begin
    Exit(nil);
  end;
  try
    mSymbols := mSession.WorkspaceSymbols(APrefix, cQuerySymbolTimeoutMs);
  except
    on ELspClientError do
      mSymbols := nil;
  end;
  Result := TAtlasQueryCompletion.SymbolNames(APredicate, mSymbols);
end;

/// <summary>Bisherige Liste queries der atlas.json des Projekts als JSON; '' ohne.</summary>
function ExistingQueriesJson: string;
var
  mProject: TJSONObject;
  mExisting: TJSONValue;
begin
  Result := '';
  mProject := TAtlasProjectSettings.ReadProject;
  try
    if mProject <> nil then
    begin
      mExisting := mProject.GetValue('queries');
      if mExisting is TJSONArray then
      begin
        Result := mExisting.ToJSON([]);
      end;
    end;
  finally
    mProject.Free;
  end;
end;

function QuerySettingsFile: string;
begin
  Result := TAtlasProjectSettings.SettingsFile;
end;

function WriteQueryValue(APath, AJson: string): Boolean;
begin
  Result := TAtlasProjectSettings.WriteValue(APath, AJson);
end;

/// <summary>atlas.json des Projekts für „Als Regel speichern …“.</summary>
function QueryProjectFile: TAtlasQueryProjectFile;
begin
  Result.SettingsFile := QuerySettingsFile;
  Result.ExistingQueries := ExistingQueriesJson;
  Result.WriteValue := WriteQueryValue;
end;

procedure StartQuery;
var
  mModel: IAtlasQueryModel;
begin
  mModel := TAtlasQueryModel.Create;
  TAtlasIdeCodeQuery.Install(QueryRequest, QuerySymbols, mModel, QueryProjectFile);
  GQueryStarted := True;
end;

procedure StopQuery;
begin
  GQueryStarted := False;
  TAtlasIdeCodeQuery.Uninstall;
end;

function QueryStarted: Boolean;
begin
  Result := GQueryStarted;
end;

procedure ShowQuery;
begin
  TAtlasIdeCodeQuery.ShowWindow;
end;

function QueryEnabled: Boolean;
begin
  Result := TAtlasIdeCodeQuery.Enabled;
end;

{ Treffer als Lesezeichengruppe (#2557) }

/// <summary>Lesezeichengruppen eines anderen Moduls (Vertrag aus Base.Foundation); False ohne Modul oder wenn es
/// gerade keine anlegen kann.</summary>
function BookmarkGroups(out AGroups: IAtlasBookmarkGroups): Boolean;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasBookmarkGroups, AGroups) and
    AGroups.Available;
end;

/// <summary>Treffer der letzten Suche über Dateien, solange sie zur Suche passen; nil ohne.</summary>
function FileResults: TArray<TAtlasFileHits>;
begin
  Result := nil;
  if TAtlasIdeSearchSession.FilesCurrent then
  begin
    Result := TAtlasIdeSearchSession.Files.List.Results;
  end;
end;

function BookmarkHitsVisible: Boolean;
var
  mGroups: IAtlasBookmarkGroups;
begin
  Result := (Length(FileResults) > 0) and BookmarkGroups(mGroups);
end;

procedure BookmarkHits;
var
  mGroups: IAtlasBookmarkGroups;
  mPlaces: TArray<TAtlasBookmarkGroupPlace>;
begin
  mPlaces := TAtlasSearchBookmarkPlaces.Places(FileResults);
  if (Length(mPlaces) = 0) or not BookmarkGroups(mGroups) then
  begin
    Exit;
  end;
  mGroups.AddGroup(TAtlasIdeSearchSession.Last.Text,
    TAtlasSearchBookmarkPlaces.SearchText(TAtlasIdeSearchSession.Last), mPlaces);
end;

{ Modulklasse }

procedure ApplySettings;
begin
  TAtlasIdeSearch.ApplySettings;
  TAtlasIdeCodeQuery.ApplySettings;
end;

procedure ThemeChanged;
begin
  TAtlasIdeCodeQuery.ThemeChanged;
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
  Result.QueryCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.QueryCommand);
  Result.BookmarkHitsCommand := TAtlasSearchStrings.Text(TAtlasSearchTextId.BookmarkHitsCommand);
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
  Result.QueryEnabled := QueryEnabled;
  Result.BookmarkHits := BookmarkHits;
  Result.BookmarkHitsVisible := BookmarkHitsVisible;
  Result.ApplySettings := ApplySettings;
  Result.ThemeChanged := ThemeChanged;
  Result.Captions := ModuleCaptions;
end;

function Parts: TArray<IAtlasFeaturePart>;
begin
  // Wie bisher mit den Editorbefehlen ab dem abgesicherten Start; ihre Einstellungen prüfen die Teile selbst.
  Result := [
    TAtlasFeaturePart.AtLevel('Search', TAtlasSafeLevel.Safe, SearchStarted, StartSearch, StopSearch),
    TAtlasFeaturePart.AtLevel('UnitSearch', TAtlasSafeLevel.Safe, UnitSearchStarted, StartUnitSearch,
      StopUnitSearch),
    TAtlasFeaturePart.AtLevel('Query', TAtlasSafeLevel.Safe, QueryStarted, StartQuery, StopQuery)];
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
  mModule := TAtlasSearchModule.Create(ModuleParts);
  mRef := mModule as IAtlasModule;
  GScope := mRegistry.RegisterModule(mModule);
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
  ProvideSettingsSections;
  Result := True;
end;

procedure UnregisterModule;
begin
  TAtlasModuleHost.Unregister(GScope, TAtlasSearchModule.cModuleId, HInstance, nil);
end;

initialization
  RegisterModule;

finalization
  UnregisterModule;

end.
