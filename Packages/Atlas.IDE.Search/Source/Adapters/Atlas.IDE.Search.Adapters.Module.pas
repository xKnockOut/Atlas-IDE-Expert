/// <summary>Modulklasse der Suche: Befehle, Menüs, Tasten, Einstellungen, Thema und Zusatzquelle der Palette.</summary>
/// <remarks>
/// Modulklasse der Suche (#1455): erfüllt IAtlasModule und die Beiträge, die die Composition
/// (Atlas.IDE.Search.Shell.Composition) über den Scope des Moduls bereitstellt: Befehle und Menüeinträge von
/// Units suchen (#777, #786), Atlas-Suche (#877, #878, #893) und Atlas-Abfrage (#1351), ihre Tasten, übernommene
/// Einstellungen, das Thema, die übernommene IDE-Aktion von Strg+F12 und die Zusatzquelle der Palette mit „?“ für die
/// Suche nach Bedeutung (#2294) sowie der Befehl „Herkunft einer Ausgabe“ (#2613).
/// Was die Beiträge tun, reicht die Shell (Atlas.IDE.Search.Shell.Composition) als Methodenreferenzen im Konstruktor
/// (TAtlasSearchModuleParts); die Modulklasse kennt keine Unit der Features.</remarks>
unit Atlas.IDE.Search.Adapters.Module;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Commands.Contract;

type
  /// <summary>Schritt in eine Richtung (ABackward: rückwärts); True, wenn er etwas getan hat.</summary>
  TAtlasSearchStepFunc = TFunc<Boolean, Boolean>;

  /// <summary>Texte der Befehle und des Menüs in der Sprache von Base (#1455).</summary>
  TAtlasSearchModuleCaptions = record
    MenuGroupUnits: string;
    UnitSearchIdeDialog: string;
    UseUnitCommand: string;
    UseUnitIdeDialog: string;
    FormsCommand: string;
    FormsIdeDialog: string;
    SearchClearCommand: string;
    QueryCommand: string;
    /// <summary>Trefferliste festhalten und Menü der festgehaltenen Listen (#2292).</summary>
    SearchKeepCommand: string;
    SearchKeptCommand: string;
    BookmarkHitsCommand: string;
    /// <summary>Herkunft einer Ausgabe (#2613).</summary>
    OutputCommand: string;
  end;

  /// <summary>Teile der Features, die die Modulklasse aufruft; setzt die Shell.</summary>
  TAtlasSearchModuleParts = record
    /// <summary>Atlas-Suche (#877, #878, #893): Leiste, in Methode, Ersetzen, weiter, zurück, Markierungen weg.
    /// </summary>
    ShowSearch, ShowInMethod, ShowReplace, FindNext, FindPrevious, ClearHighlights: TProc;
    /// <summary>Trefferliste festhalten und Menü der festgehaltenen Listen (#2292).</summary>
    KeepResults, ShowKeptResults: TProc;
    /// <summary>Alle Treffer als Mehrfachmarken (#2284).</summary>
    SelectAll: TProc;
    /// <summary>F3 bzw. Umschalt+F3 der letzten Atlas-Suche.</summary>
    SearchNext: TAtlasSearchStepFunc;
    /// <summary>F3 bzw. Umschalt+F3 auf den Austrittspunkten (#698) von Base.</summary>
    ExitPointNext: TAtlasSearchStepFunc;
    /// <summary>Units suchen (#777), Unit verwenden und Formulare (#786) samt den Dialogen der IDE.</summary>
    ShowUnitSearch, ShowUnitSearchIde, ShowUseUnit, ShowUseUnitIde, ShowForms, ShowFormsIde: TProc;
    /// <summary>Name der übernommenen IDE-Aktion „Units“ (Strg+F12); '' ohne.</summary>
    HookedActionName: TFunc<string>;
    /// <summary>Fenster „Atlas-Abfrage“ (#1351) und ob query.enabled an ist.</summary>
    ShowQuery: TProc;
    QueryEnabled: TFunc<Boolean>;
    /// <summary>Treffer der letzten Suche über Dateien als Lesezeichengruppe (#2557) und ob das geht (Treffer da,
    /// Modul Lesezeichen angemeldet).</summary>
    BookmarkHits: TProc;
    BookmarkHitsVisible: TFunc<Boolean>;
    /// <summary>Einstellungen übernommen, Thema gewechselt.</summary>
    ApplySettings, ThemeChanged: TProc;
    /// <summary>Texte der Befehle und des Menüs, je Aufruf in der aktuellen Sprache.</summary>
    Captions: TFunc<TAtlasSearchModuleCaptions>;
    /// <summary>Zusatzquelle der Palette (Suche nach Bedeutung, #2294); liefert nil, solange sie aus ist.</summary>
    PaletteSource: TFunc<IAtlasPaletteSource>;
    /// <summary>Herkunft einer Ausgabe (#2613): Dialog und Suche, sichtbar mit search.output.</summary>
    FindOutputSource: TProc;
    FindOutputSourceVisible: TFunc<Boolean>;
  end;

  TAtlasSearchModule = class(TInterfacedObject, IAtlasModule, IAtlasCommandSource, IAtlasMenuSource,
    IAtlasKeySource, IAtlasAppliesSettings, IAtlasFollowsTheme, IAtlasTakenActions, IAtlasPaletteSourceProvider)
  public const
    cModuleId = 'atlas.search';
    cSwitch = 'search';
  private
    FName: string;
    FActive: Boolean;
    FParts: TAtlasSearchModuleParts;
    function SearchStep(ABackward: Boolean): TFunc<Boolean>;
  public
    /// <summary>AName: Name des Moduls in der Sprache der Oberfläche (Seite unter Optionen › Atlas › Module).
    /// </summary>
    constructor Create(const AName: string; const AParts: TAtlasSearchModuleParts);
    /// <inheritdoc/>
    function Info: TAtlasModuleInfo;
    /// <inheritdoc/>
    procedure Start;
    /// <inheritdoc/>
    procedure Stop;
    /// <inheritdoc/>
    function IsActive: Boolean;
    /// <inheritdoc/>
    function Commands: TArray<TAtlasModuleCommand>;
    /// <inheritdoc/>
    function MenuEntries: TArray<TAtlasMenuEntry>;
    /// <inheritdoc/>
    function Keys: TArray<TAtlasModuleKey>;
    /// <inheritdoc/>
    procedure ApplySettings;
    /// <inheritdoc/>
    procedure ThemeChanged;
    /// <inheritdoc/>
    function TakenActions: TArray<TAtlasTakenAction>;
    /// <inheritdoc/>
    function PaletteSource: IAtlasPaletteSource;
  end;

implementation

uses
  Atlas.Text.Product.Version,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Base.Core.ModuleHost,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Foundation.EditorCommands,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Core.Modules.Contributions;

{ Befehle }

function Command(const AId: string; const ACaption: string; const ARun: TProc;
  const AVisible: TFunc<Boolean>): TAtlasModuleCommand;
begin
  Result := TAtlasModuleContributions.NewCommand(AId, ACaption, ARun, AVisible);
end;
function UnitSearchVisible: Boolean;
begin
  Result := TAtlasSettings.Current.UnitSearchEnabled;
end;
function SearchReplaceVisible: Boolean;
begin
  Result := TAtlasSettings.Current.SearchReplace;
end;
/// <summary>Festhalten (#2292): Liste in den Meldungen und search.keptResults &gt; 0.</summary>
function SearchKeepVisible: Boolean;
begin
  Result := TAtlasSettings.Current.SearchResultsInMessages and (TAtlasSettings.Current.SearchKeptResults > 0);
end;
/// <summary>Alle markieren (#2284): search.selectAll.</summary>
function SearchSelectAllVisible: Boolean;
begin
  Result := TAtlasSettings.Current.SearchSelectAll;
end;

{ Tasten }

function Key(const AId: string; const ACaption: string; AKey: Integer;
  APriority: TAtlasKeyPriority): TAtlasModuleKey;
begin
  Result := Default(TAtlasModuleKey);
  Result.Id := AId;
  Result.Caption := ACaption;
  Result.Key := AKey;
  Result.Priority := APriority;
end;
/// <summary>Nächste (ABackward: vorige) Fundstelle der Auswahl über die Editor-Funktionen; False ohne sie.</summary>
function TryFindSelection(ABackward: Boolean): Boolean;
var
  mCommands: IAtlasEditorCommands;
begin
  Result := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorCommands, mCommands) and
    mCommands.TryFindSelection(ABackward);
end;

constructor TAtlasSearchModule.Create(const AName: string; const AParts: TAtlasSearchModuleParts);
begin
  inherited Create;
  FName := AName;
  FParts := AParts;
end;
/// <summary>F3 bzw. Umschalt+F3: Austrittspunkte (#698), dann die letzte Atlas-Suche, dann Markierung suchen; ohne
/// Treffer an die IDE („Erneut suchen“).</summary>
function TAtlasSearchModule.SearchStep(ABackward: Boolean): TFunc<Boolean>;
var
  mParts: TAtlasSearchModuleParts;
begin
  mParts := FParts;
  Result :=
    function: Boolean
    begin
      Result := mParts.ExitPointNext(ABackward) or mParts.SearchNext(ABackward) or TryFindSelection(ABackward);
    end;
end;
function TAtlasSearchModule.Info: TAtlasModuleInfo;
begin
  // Lief mit den Editorbefehlen schon im abgesicherten Start.
  Result := TAtlasModuleHost.Info(cModuleId, FName, TAtlasVersion.cVersion, HInstance,
    TAtlasSafeLevel.Safe, cSwitch);
end;
procedure TAtlasSearchModule.Start;
begin
  FActive := True;
end;
procedure TAtlasSearchModule.Stop;
begin
  FActive := False;
end;
function TAtlasSearchModule.IsActive: Boolean;
begin
  Result := FActive;
end;
function MenuEntry(const ACommandId: string; APlace: TAtlasMenuPlace): TAtlasMenuEntry;
begin
  Result := Default(TAtlasMenuEntry);
  Result.CommandId := ACommandId;
  Result.Place := APlace;
end;
/// <summary>Eintrag im eigenen Untermenü des Atlas-Menüs („-“ = Trennlinie).</summary>
function AtlasEntry(const ACommandId, ASection: string): TAtlasMenuEntry;
begin
  Result := MenuEntry(ACommandId, TAtlasMenuPlace.AtlasMenu);
  Result.Section := ASection;
end;
function TAtlasSearchModule.Commands: TArray<TAtlasModuleCommand>;
var
  mCaptions: TAtlasSearchModuleCaptions;
begin
  mCaptions := Default(TAtlasSearchModuleCaptions);
  if Assigned(FParts.Captions) then
  begin
    mCaptions := FParts.Captions();
  end;
  Result := [
    // Units suchen (#777), Unit verwenden und Formulare (#786), mit den Dialogen der IDE als Ausweg.
    Command('Atlas.UnitSearch', TAtlasStrings.Text(TAtlasTextId.UnitSearchTitle), FParts.ShowUnitSearch,
      UnitSearchVisible),
    Command('Atlas.UnitSearchIde', mCaptions.UnitSearchIdeDialog,
      FParts.ShowUnitSearchIde, nil),
    Command('Atlas.UseUnit', mCaptions.UseUnitCommand, FParts.ShowUseUnit,
      UnitSearchVisible),
    Command('Atlas.UseUnitIde', mCaptions.UseUnitIdeDialog, FParts.ShowUseUnitIde,
      nil),
    Command('Atlas.Forms', mCaptions.FormsCommand, FParts.ShowForms,
      UnitSearchVisible),
    Command('Atlas.FormsIde', mCaptions.FormsIdeDialog, FParts.ShowFormsIde, nil),
    // Atlas-Suche (#877, #878); Ersetzen (#893) nur mit search.replace.
    Command('Atlas.Search', TAtlasStrings.Text(TAtlasTextId.SearchCommand), FParts.ShowSearch, nil),
    Command('Atlas.SearchInMethod', TAtlasStrings.Text(TAtlasTextId.SearchInMethodCommand),
      FParts.ShowInMethod, nil),
    Command('Atlas.SearchReplace', TAtlasStrings.Text(TAtlasTextId.SearchReplaceCommand), FParts.ShowReplace,
      SearchReplaceVisible),
    Command('Atlas.SearchNext', TAtlasStrings.Text(TAtlasTextId.SearchNextCommand), FParts.FindNext, nil),
    Command('Atlas.SearchPrevious', TAtlasStrings.Text(TAtlasTextId.SearchPreviousCommand),
      FParts.FindPrevious, nil),
    Command('Atlas.SearchClear', mCaptions.SearchClearCommand,
      FParts.ClearHighlights, nil),
    // Trefferlisten festhalten (#2292); nur mit search.resultsInMessages und search.keptResults > 0.
    Command('Atlas.SearchKeepResults', mCaptions.SearchKeepCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.KeepResults), SearchKeepVisible),
    Command('Atlas.SearchKeptResults', mCaptions.SearchKeptCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.ShowKeptResults), SearchKeepVisible),
    // Alle Treffer als Mehrfachmarken (#2284); nur mit search.selectAll.
    Command('Atlas.SearchSelectAll', TAtlasStrings.Text(TAtlasTextId.SearchSelectAllCommand),
      TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.SelectAll), SearchSelectAllVisible),
    // Treffer als Lesezeichengruppe (#2557); nur mit Treffern über Dateien und dem Modul Lesezeichen.
    Command('Atlas.SearchBookmarkHits', mCaptions.BookmarkHitsCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.BookmarkHits), FParts.BookmarkHitsVisible),
    // Herkunft einer Ausgabe (#2613); nur mit search.output.
    Command('Atlas.SearchOutputSource', mCaptions.OutputCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.FindOutputSource), FParts.FindOutputSourceVisible),
    // Code-Abfragen (#1351); nur sichtbar, solange query.enabled an ist.
    Command('Atlas.Query', mCaptions.QueryCommand,
      TAtlasGuard.Wrap(TAtlasFeature.Query, FParts.ShowQuery), FParts.QueryEnabled)];
end;
function TAtlasSearchModule.MenuEntries: TArray<TAtlasMenuEntry>;
var
  mCaptions: TAtlasSearchModuleCaptions;
begin
  mCaptions := Default(TAtlasSearchModuleCaptions);
  if Assigned(FParts.Captions) then
  begin
    mCaptions := FParts.Captions();
  end;
  Result := [
    AtlasEntry('Atlas.UnitSearch', mCaptions.MenuGroupUnits),
    // Der IDE-Dialog, falls Atlas Strg+F12 übernimmt.
    AtlasEntry('Atlas.UnitSearchIde', mCaptions.MenuGroupUnits),
    AtlasEntry('Atlas.Query', mCaptions.MenuGroupUnits),
    MenuEntry('Atlas.Query', TAtlasMenuPlace.ViewMenu),
    // Fenster „Atlas-Suche: Ersetzen“ auch unter Ansicht › Atlas.
    MenuEntry('Atlas.SearchReplace', TAtlasMenuPlace.ViewMenu),
    // Festgehaltene Trefferlisten (#2292) unter Ansicht › Atlas.
    MenuEntry('Atlas.SearchKeptResults', TAtlasMenuPlace.ViewMenu)];
end;
function TAtlasSearchModule.Keys: TArray<TAtlasModuleKey>;
var
  mSettings: TAtlasPluginSettings;
  mKey: TAtlasModuleKey;
begin
  Result := nil;
  mSettings := TAtlasSettings.Current;
  // Atlas-Suche (#878): bewusst übernommen wie Strg+F12 bei „Units suchen“; mit dem Schalter aus belegt Atlas sie
  // nicht. Die Leiste öffnet erst nach der Tastenverarbeitung (sie nimmt den Fokus).
  if mSettings.SearchReplaceIde then
  begin
    mKey := Key('Atlas.Search', TAtlasStrings.Text(TAtlasTextId.SearchCommand), mSettings.SearchKey,
      TAtlasKeyPriority.Take);
    mKey.Run := TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.ShowSearch);
    Result := Result + [mKey];
    // Strg+H (#893): nur mit search.replace, sonst gehört die Taste der IDE.
    if mSettings.SearchReplace then
    begin
      mKey := Key('Atlas.SearchReplace', TAtlasStrings.Text(TAtlasTextId.SearchReplaceCommand),
        mSettings.SearchReplaceKey,
        TAtlasKeyPriority.Take);
      mKey.Run := TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.ShowReplace);
      Result := Result + [mKey];
    end;
    mKey := Key('Atlas.SearchNext', TAtlasStrings.Text(TAtlasTextId.SearchNextCommand), mSettings.SearchNextKey,
      TAtlasKeyPriority.Take);
    mKey.Attempt := SearchStep(False);
    Result := Result + [mKey];
    mKey := Key('Atlas.SearchPrevious', TAtlasStrings.Text(TAtlasTextId.SearchPreviousCommand),
      mSettings.SearchPreviousKey,
      TAtlasKeyPriority.Take);
    mKey.Attempt := SearchStep(True);
    Result := Result + [mKey];
  end;
  // In Methode suchen (#877): gewöhnlicher Editorbefehl.
  mKey := Key('Atlas.SearchInMethod', TAtlasStrings.Text(TAtlasTextId.SearchInMethodCommand), mSettings.SearchMethodKey,
    TAtlasKeyPriority.Shared);
  mKey.Run := TAtlasGuard.Wrap(TAtlasFeature.Search, FParts.ShowInMethod);
  Result := Result + [mKey];
  // Units suchen (#777): aus = keine eigene Taste (die IDE behält Strg+F12 für ihren Dialog).
  if mSettings.UnitSearchEnabled then
  begin
    mKey := Key('Atlas.UnitSearch', TAtlasStrings.Text(TAtlasTextId.UnitSearchTitle), mSettings.UnitSearchKey,
      TAtlasKeyPriority.Shared);
    mKey.Run := TAtlasGuard.Wrap(TAtlasFeature.UnitSearch, FParts.ShowUnitSearch);
    Result := Result + [mKey];
  end;
end;
procedure TAtlasSearchModule.ApplySettings;
begin
  // search.resultsInMessages (#878), query.enabled (#1351) und Co.
  FParts.ApplySettings();
end;
procedure TAtlasSearchModule.ThemeChanged;
begin
  FParts.ThemeChanged();
end;
function TAtlasSearchModule.TakenActions: TArray<TAtlasTakenAction>;
var
  mName: string;
  mTaken: TAtlasTakenAction;
begin
  Result := nil;
  mName := FParts.HookedActionName();
  if mName = '' then
  begin
    Exit;
  end;
  mTaken := Default(TAtlasTakenAction);
  mTaken.Func := TAtlasKeyFunction.UnitSearchIde;
  mTaken.ActionName := mName;
  Result := [mTaken];
end;

function TAtlasSearchModule.PaletteSource: IAtlasPaletteSource;
begin
  Result := nil;
  if FActive and Assigned(FParts.PaletteSource) then
  begin
    Result := FParts.PaletteSource();
  end;
end;

end.
