/// <summary>Quelle für „Seite anpassen“: verbindet die Tafel mit den gespeicherten Plugin-Einstellungen.</summary>
/// <remarks>
/// Quelle für „Seite anpassen“ (#767): verbindet die Tafel (Willkommensseite
/// und „Atlas-Start“) mit den gespeicherten Plugin-Einstellungen.
/// - Anordnung, Breite, Spalten und Layouts landen über
///   TAtlasWelcomeCustomizing in welcomePage.layouts/.activeLayout/.columns.
/// - Ein- und Ausblenden setzt die Einstellung des Bereichs (Auge direkt,
///   Rechtsklick über den Weg von #628 mit „Rückgängig“); ein Schnellschalter
///   „an für diese Sitzung“ wird dabei aufgehoben, sonst hielte er den
///   Bereich sichtbar.
/// - Neue Bereiche einer späteren Version kommen ans Ende der Spalte mit dem
///   meisten Platz; ist schon ein eigenes Layout gespeichert, wird das
///   gespeichert und in „Neu in Atlas“ (#756) gemeldet (OnAnnounce). Eigene
///   Kacheln (#3807) bekommen ihren Platz ebenso, werden aber nicht gemeldet:
///   Wer sie angelegt hat, kennt sie.
/// - Eigene Kacheln stehen hinter den eingebauten Bereichen im Katalog; sie
///   haben keine Einstellung je Kachel, ihr Schalter steht in den Kacheln
///   selbst (TAtlasOwnTileSettings). Ob eine zu sehen ist, sagt ihr
///   angemeldeter Bereich: Der kennt auch die Höchstzahl. Ist sie erreicht,
///   blendet „Bereich hinzufügen“ keine weitere ein und meldet es (OnNotice).
/// - Der Bearbeitungsmodus gilt für alle Tafeln zugleich und lebt nur in der
///   Sitzung.
/// Rechtsklick „Ausblenden“ und „Einstellungen dazu …“ kommen als Hooks aus
/// der Komposition (TAtlasIdeHide), damit Welcome nicht vom Editor abhängt.
/// Den Tafeln gibt Atlas.IDE.Welcome.Shell.Layouts.Arrange das als IAtlasWelcomeArrangeSource weiter.</remarks>
unit Atlas.IDE.Welcome.Shell.Layouts;

interface

uses
  System.SysUtils,
  System.Types,
  Atlas.Plugin.Settings.Values,
  Atlas.IDE.Welcome.Page.Contract.OwnTileStates,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Adapters.Module,
  Atlas.IDE.Welcome.Page.Contract;

type
  TAtlasIdeWelcomeLayouts = class(TInterfacedObject)
  public const
    /// <summary>Befehl der Befehlspalette: Bearbeitungsmodus an/aus.</summary>
    cCommandId = TAtlasWelcomeModule.cCustomizeId;
  private
    FEditing: Boolean;
    FRefresh: TProc;
    FOnAnnounce: TProc<TArray<string>>;
    FOnHideSetting: TFunc<string, TPoint, Boolean>;
    FOnShowSetting: TProc<string>;
    FOnNotice: TProc<string>;
    FOwnTiles: IAtlasOwnTileMenu;
    FAdopting: Boolean;
    /// <summary>Speichert ASettings; die Komposition füllt die Tafeln daraufhin neu.</summary>
    procedure Save(const ASettings: TAtlasPluginSettings);
    /// <summary>Hebt einen Schnellschalter dieser Sitzung für den Bereich AId auf.</summary>
    procedure DropSession(const AId: string);
    /// <summary>Lässt sich der Bereich AId hier ein- und ausblenden: aus dem Katalog oder eine eigene Kachel?</summary>
    class function CanSwitch(const AId: string): Boolean; static;
    /// <summary>ALayout nach dem laufenden Füllen speichern und die Bereiche AAdded melden.</summary>
    procedure AdoptLater(const ALayout: TAtlasWelcomeLayout; const AAdded: TArray<string>);
    /// <summary>Kennungen aller angemeldeten Bereiche, auch ausgeschalteter.</summary>
    function Registered: TArray<string>;
  public
    /// <summary>ARefresh: Tafeln neu füllen (TAtlasIdeWelcome.Sync).</summary>
    constructor Create(const ARefresh: TProc);
    /// <summary>Layout für die Tafeln: mit welcomePage.customLayout das aktive (neue Bereiche ans Ende der
    /// Spalte mit dem meisten Platz, AWeight = Höhe), sonst das feste Atlas-Layout (#753).</summary>
    function BoardLayout(const AWeight: TAtlasWelcomeWeight): TAtlasWelcomeLayout;
    /// <summary>Kurze Beschreibung eines Bereichs für „Bereich hinzufügen“.</summary>
    class function Description(const AId: string): string; static;
    /// <summary>Eintrag „Neuer Bereich“ für die Karte „Neu in Atlas“ (#767).</summary>
    class function NewsItemOf(const ASection: TAtlasWelcomeSection): TAtlasWhatsNewItem; static;
    { Für „Seite anpassen“; die Tafeln erreichen sie über Atlas.IDE.Welcome.Shell.Layouts.Arrange }
    /// <summary>Willkommensseite an und eigenes Layout erlaubt?</summary>
    function CanCustomize: Boolean;
    /// <summary>Bearbeitungsmodus an?</summary>
    function Editing: Boolean;
    /// <summary>Schaltet den Bearbeitungsmodus ein oder aus und lässt die Tafeln neu füllen.</summary>
    procedure SetEditing(AOn: Boolean);
    /// <summary>Namen aller gespeicherten Layouts.</summary>
    function LayoutNames: TArray<string>;
    /// <summary>Name des aktiven Layouts.</summary>
    function ActiveLayout: string;
    /// <summary>Angemeldete Bereiche des Katalogs und eigene Kacheln mit Titel, Beschreibung und Einstellung.</summary>
    function Catalog: TArray<TAtlasWelcomeCatalogEntry>;
    /// <summary>Speichert Plätze, Breiten oder Spalten des aktiven Layouts, wenn sie sich geändert haben.</summary>
    procedure Arrange(const ALayout: TAtlasWelcomeLayout);
    /// <summary>Schaltet den Bereich AId ein und setzt ihn in Spalte AColumn vor ABefore. Eine eigene Kachel über der
    /// Höchstzahl bleibt aus, OnNotice sagt es.</summary>
    procedure ShowSection(const AId: string; AColumn: Integer; const ABefore: string);
    /// <summary>Schaltet den Bereich AId aus.</summary>
    procedure HideSection(const AId: string);
    /// <summary>Blendet AId wie am Element aus (mit „Rückgängig“ an APoint), sonst und bei eigenen Kacheln wie das
    /// Auge.</summary>
    procedure HideSectionAt(const AId: string; const APoint: TPoint);
    /// <summary>Öffnet die Optionsseite mit der Einstellung des Bereichs AId, bei eigenen Kacheln mit deren Liste.
    /// </summary>
    procedure ShowSectionSettings(const AId: string);
    /// <summary>Macht das Layout AName zum aktiven.</summary>
    procedure SwitchLayout(const AName: string);
    /// <summary>Legt eine Kopie des aktiven Layouts unter AName an; False bei leerem oder vergebenem Namen.</summary>
    function AddLayout(const AName: string): Boolean;
    /// <summary>Benennt das aktive Layout in AName um; False bei leerem oder vergebenem Namen.</summary>
    function RenameLayout(const AName: string): Boolean;
    /// <summary>Löscht das aktive Layout; False beim letzten.</summary>
    function DeleteLayout: Boolean;
    /// <summary>Setzt die Layouts auf die Vorgabe zurück.</summary>
    procedure ResetLayout;
    /// <summary>Neue Bereiche (Kennungen), nachdem sie in das gespeicherte Layout aufgenommen wurden.</summary>
    property OnAnnounce: TProc<TArray<string>> read FOnAnnounce write FOnAnnounce;
    /// <summary>Einstellung (Registry-Name) mit „Rückgängig“ an der Bildschirmstelle ausschalten.</summary>
    property OnHideSetting: TFunc<string, TPoint, Boolean> read FOnHideSetting write FOnHideSetting;
    /// <summary>Optionsseite mit der Einstellung (Registry-Name).</summary>
    property OnShowSetting: TProc<string> read FOnShowSetting write FOnShowSetting;
    /// <summary>Hinweis an den Benutzer zeigen (Höchstzahl eigener Kacheln erreicht).</summary>
    property OnNotice: TProc<string> read FOnNotice write FOnNotice;
    /// <summary>„Bearbeiten …“ und „Aktualisieren“ eigener Kacheln (#3807); nil, solange es keine Verwaltung gibt.
    /// </summary>
    property OwnTiles: IAtlasOwnTileMenu read FOwnTiles write FOwnTiles;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Welcome.Page.Hosting.OwnTileTexts,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.Plugin.OwnTiles.Store,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Contract.Layouts,
  Atlas.IDE.Welcome.Shell.LayoutSettings,
  Atlas.IDE.Welcome.Shell.PageAccess;

const
  /// <summary>Einstellung „Eigene Kacheln“ (Registry-Name); auf ihrer Seite steht die Liste der Kacheln.</summary>
  cWidgetsSetting = 'WelcomePageWidgets';

{ TAtlasIdeWelcomeLayouts }

constructor TAtlasIdeWelcomeLayouts.Create(const ARefresh: TProc);
begin
  inherited Create;
  FRefresh := ARefresh;
end;

/// <summary>Beschreibung, die der Bereich selbst mitbringt (Kacheln anderer Module, #1455); '' ohne.</summary>
function DescriptionOfSection(const AId: string): string;
var
  mSection: TAtlasWelcomeSection;
begin
  Result := '';
  if TAtlasWelcomeSections.Default.Find(AId, mSection) then
  begin
    Result := mSection.Description;
  end;
end;

/// <summary>Hat die Seite Platz für die eigene Kachel AId? Es zählen die anderen, die sie gerade zeigt.</summary>
function HasRoomFor(const AId: string): Boolean;
var
  mShown: Integer;
  mId: string;
begin
  mShown := 0;
  for mId in TAtlasWelcomeSections.Default.VisibleIds do
  begin
    if TAtlasOwnTiles.IsTileId(mId) and (not SameText(mId, AId)) then
    begin
      Inc(mShown);
    end;
  end;
  Result := mShown < TAtlasOwnTiles.cMaxTiles;
end;

procedure TAtlasIdeWelcomeLayouts.Save(const ASettings: TAtlasPluginSettings);
begin
  // Update meldet die Änderung; die Komposition füllt daraufhin die Tafeln neu (Sync).
  TAtlasSettings.Update(ASettings);
end;

procedure TAtlasIdeWelcomeLayouts.DropSession(const AId: string);
var
  mKey: string;
  mValue: Boolean;
begin
  // Ein Schnellschalter für diese Sitzung überdeckt die gespeicherte Einstellung; Auge und Leiste meinen sie.
  mKey := TAtlasWelcomeCustomizing.SettingOf(AId);
  if (mKey = '') or not TAtlasSettings.SessionValue(mKey, mValue) then
  begin
    Exit;
  end;
  TAtlasSettings.DropSessionValue(mKey);
end;

class function TAtlasIdeWelcomeLayouts.CanSwitch(const AId: string): Boolean;
begin
  Result := TAtlasWelcomeCustomizing.InCatalog(AId) or TAtlasOwnTiles.IsTileId(AId);
end;

function TAtlasIdeWelcomeLayouts.Registered: TArray<string>;
var
  mSection: TAtlasWelcomeSection;
begin
  // Auch ausgeschaltete Bereiche: Sie sind angemeldet, ihr Schalter ist nur aus.
  Result := nil;
  for mSection in TAtlasWelcomeSections.Default.All do
  begin
    Result := Result + [mSection.Id];
  end;
end;

function TAtlasIdeWelcomeLayouts.BoardLayout(const AWeight: TAtlasWelcomeWeight): TAtlasWelcomeLayout;
var
  mCurrent: TAtlasPluginSettings;
  mPlaced, mAdded: TArray<string>;
begin
  mCurrent := TAtlasSettings.Current;
  if not TAtlasWelcomeSettings.From(mCurrent).WelcomePageCustomLayout then
  begin
    Exit(TAtlasWelcomeLayout.Atlas);
  end;
  Result := TAtlasWelcomeCustomizing.Placed(TAtlasWelcomeCustomizing.Load(mCurrent).Current, Registered, AWeight,
    mPlaced, mAdded);
  // Ein eigenes Layout ist gespeichert: neue Bereiche dort aufnehmen und melden.
  if ((mPlaced <> nil) or (mAdded <> nil)) and (Trim(TAtlasWelcomeSettings.Stored.WelcomePageLayouts) <> '') then
  begin
    AdoptLater(Result, mAdded);
  end;
end;

procedure TAtlasIdeWelcomeLayouts.AdoptLater(const ALayout: TAtlasWelcomeLayout; const AAdded: TArray<string>);
var
  mAdopted: TAtlasWelcomeLayout;
  mAdded: TArray<string>;
  // Nur Lebensdauer: Die Klasse erfüllt den Vertrag seit #1443 über einen Adapter, nicht selbst (E2010).
  mKeep: IInterface;
begin
  if FAdopting then
  begin
    Exit;
  end;
  // Nicht mitten im Füllen der Tafel speichern, das füllte sie gleich noch einmal.
  FAdopting := True;
  mAdopted := ALayout;
  mAdded := AAdded;
  // Hält die Quelle bis zum Eintrag in der Warteschlange am Leben.
  mKeep := Self;
  // Den Platz von eben speichern (die Gewichte kennen nur die Tafeln, die bis dahin weg sein können).
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    var
      Stored: TAtlasPluginSettings;
    begin
      FAdopting := False;
      if mKeep = nil then
      begin
        Exit;
      end;
      Stored := TAtlasSettings.Stored;
      Save(TAtlasWelcomeCustomizing.Stored(Stored, TAtlasWelcomeCustomizing.Load(Stored).WithCurrent(mAdopted)));
      if (mAdded <> nil) and Assigned(FOnAnnounce) then
      begin
        FOnAnnounce(mAdded);
      end;
    end);
end;

class function TAtlasIdeWelcomeLayouts.Description(const AId: string): string;
begin
  if SameText(AId, TAtlasWelcomeIds.cContinue) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescContinue);
  end
  else if SameText(AId, TAtlasWelcomeIds.cProjects) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescProjects);
  end
  else if SameText(AId, TAtlasWelcomeIds.cHistory) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescHistory);
  end
  else if SameText(AId, TAtlasWelcomeIds.cTests) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescTests);
  end
  else if SameText(AId, TAtlasWelcomeIds.cState) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescState);
  end
  else if SameText(AId, TAtlasWelcomeIds.cUnsaved) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescUnsaved);
  end
  else if SameText(AId, TAtlasWelcomeIds.cNews) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescNews);
  end
  else if SameText(AId, TAtlasWelcomeIds.cDiscover) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescDiscover);
  end
  else if SameText(AId, TAtlasWelcomeIds.cSetup) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescSetup);
  end
  else if SameText(AId, TAtlasWelcomeIds.cIssues) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescIssues);
  end
  else if SameText(AId, TAtlasWelcomeIds.cSprint) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescSprint);
  end
  else if SameText(AId, TAtlasWelcomeIds.cVersions) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescVersions);
  end
  else if SameText(AId, TAtlasWelcomeIds.cHelp) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeDescHelp);
  end
  else
  begin
    Result := DescriptionOfSection(AId);
  end;
end;

class function TAtlasIdeWelcomeLayouts.NewsItemOf(const ASection: TAtlasWelcomeSection): TAtlasWhatsNewItem;
begin
  Result := Default(TAtlasWhatsNewItem);
  Result.Title := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeArrangeNewSection, [ASection.Title]);
  Result.Text := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeNewSectionText);
  Result.Setting := TAtlasWelcomeCustomizing.SettingOf(ASection.Id);
  Result.Command := cCommandId;
end;

function TAtlasIdeWelcomeLayouts.CanCustomize: Boolean;
var
  mCurrent: TAtlasPluginSettings;
begin
  mCurrent := TAtlasSettings.Current;
  Result := mCurrent.WelcomePage and TAtlasWelcomeSettings.From(mCurrent).WelcomePageCustomLayout;
end;

function TAtlasIdeWelcomeLayouts.Editing: Boolean;
begin
  Result := FEditing and CanCustomize;
end;

procedure TAtlasIdeWelcomeLayouts.SetEditing(AOn: Boolean);
begin
  if FEditing = AOn then
  begin
    Exit;
  end;
  FEditing := AOn;
  if Assigned(FRefresh) then
  begin
    FRefresh();
  end;
end;

function TAtlasIdeWelcomeLayouts.LayoutNames: TArray<string>;
begin
  Result := TAtlasWelcomeCustomizing.Load(TAtlasSettings.Stored).Names;
end;

function TAtlasIdeWelcomeLayouts.ActiveLayout: string;
begin
  Result := TAtlasWelcomeCustomizing.Load(TAtlasSettings.Stored).ActiveName;
end;

function TAtlasIdeWelcomeLayouts.Catalog: TArray<TAtlasWelcomeCatalogEntry>;
var
  mItem: TAtlasWelcomeCatalogItem;
  mSection: TAtlasWelcomeSection;
  mCurrent: TAtlasPluginSettings;
begin
  Result := nil;
  mCurrent := TAtlasSettings.Current;
  for mItem in TAtlasWelcomeCustomizing.Catalog do
  begin
    // Nur angemeldete Bereiche; dazu gehören auch die, die noch nie gezeigt wurden (Schalter aus).
    if TAtlasWelcomeSections.Default.Find(mItem.Id, mSection) then
    begin
      Result := Result + [TAtlasWelcomeCatalogEntry.Create(mItem.Id, mSection.Title, Description(mItem.Id),
        TAtlasWelcomeCustomizing.IsOn(mCurrent, mItem.Id))];
    end;
  end;
  for mSection in TAtlasWelcomeSections.Default.All do
  begin
    if TAtlasOwnTiles.IsTileId(mSection.Id) then
    begin
      Result := Result + [TAtlasWelcomeCatalogEntry.Create(mSection.Id, mSection.Title, mSection.Description,
        mSection.IsEnabled)];
    end;
  end;
end;

procedure TAtlasIdeWelcomeLayouts.Arrange(const ALayout: TAtlasWelcomeLayout);
var
  mBefore, mAfter: TAtlasWelcomeValues;
  mStored, mNext: TAtlasPluginSettings;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mStored := TAtlasSettings.Stored;
  mLayouts := TAtlasWelcomeCustomizing.Load(mStored);
  mNext := TAtlasWelcomeCustomizing.Stored(mStored, mLayouts.WithCurrent(ALayout));
  mBefore := TAtlasWelcomeSettings.From(mStored);
  mAfter := TAtlasWelcomeSettings.From(mNext);
  if (mAfter.WelcomePageLayouts <> mBefore.WelcomePageLayouts) or
    (mAfter.WelcomePageColumns <> mBefore.WelcomePageColumns) or
    (mAfter.WelcomePageActiveLayout <> mBefore.WelcomePageActiveLayout) then
  begin
    Save(mNext);
  end;
end;

procedure TAtlasIdeWelcomeLayouts.ShowSection(const AId: string; AColumn: Integer; const ABefore: string);
var
  mStored: TAtlasPluginSettings;
  mLayouts: TAtlasWelcomeLayouts;
begin
  if not CanSwitch(AId) then
  begin
    Exit;
  end;
  if TAtlasOwnTiles.IsTileId(AId) and (not HasRoomFor(AId)) then
  begin
    if Assigned(FOnNotice) then
    begin
      FOnNotice(TAtlasOwnTileEditTexts.NoRoom);
    end;
    Exit;
  end;
  mStored := TAtlasSettings.Stored;
  mLayouts := TAtlasWelcomeCustomizing.Load(mStored);
  // Erst an die Einfügelinie, dann sichtbar: Stored nimmt die Sichtbarkeit aus den Einstellungen.
  mLayouts := mLayouts.WithCurrent(TAtlasPageRules.Board.MovedTo(mLayouts.Current, AId, AColumn, ABefore));
  mStored := TAtlasWelcomeCustomizing.WithSection(mStored, AId, True);
  DropSession(AId);
  Save(TAtlasWelcomeCustomizing.Stored(mStored, mLayouts));
end;

procedure TAtlasIdeWelcomeLayouts.HideSection(const AId: string);
var
  mStored: TAtlasPluginSettings;
begin
  if not CanSwitch(AId) then
  begin
    Exit;
  end;
  mStored := TAtlasWelcomeCustomizing.WithSection(TAtlasSettings.Stored, AId, False);
  DropSession(AId);
  // Das aktive Layout merkt sich die Sichtbarkeit mit (mehrere Layouts).
  Save(TAtlasWelcomeCustomizing.Stored(mStored, TAtlasWelcomeCustomizing.Load(mStored)));
end;

procedure TAtlasIdeWelcomeLayouts.HideSectionAt(const AId: string; const APoint: TPoint);
var
  mKey: string;
begin
  // Eigene Kacheln haben keine Einstellung, die der Weg von #628 umschalten könnte.
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    HideSection(AId);
    Exit;
  end;
  mKey := TAtlasWelcomeCustomizing.SettingOf(AId);
  if mKey = '' then
  begin
    Exit;
  end;
  // Ohne den Weg von #628 (Funktion nicht gestartet) wie das Auge.
  if not (Assigned(FOnHideSetting) and FOnHideSetting(mKey, APoint)) then
  begin
    HideSection(AId);
  end;
end;

procedure TAtlasIdeWelcomeLayouts.ShowSectionSettings(const AId: string);
var
  mKey: string;
begin
  mKey := TAtlasWelcomeCustomizing.SettingOf(AId);
  if TAtlasOwnTiles.IsTileId(AId) then
  begin
    mKey := cWidgetsSetting;
  end;
  if (mKey <> '') and Assigned(FOnShowSetting) then
  begin
    FOnShowSetting(mKey);
  end;
end;

procedure TAtlasIdeWelcomeLayouts.SwitchLayout(const AName: string);
var
  mStored, mNext: TAtlasPluginSettings;
begin
  mStored := TAtlasSettings.Stored;
  mNext := TAtlasWelcomeCustomizing.Switched(mStored, AName);
  if TAtlasWelcomeSettings.From(mNext).WelcomePageActiveLayout <>
    TAtlasWelcomeSettings.From(mStored).WelcomePageActiveLayout then
  begin
    Save(mNext);
  end;
end;

function TAtlasIdeWelcomeLayouts.AddLayout(const AName: string): Boolean;
var
  mStored: TAtlasPluginSettings;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mStored := TAtlasSettings.Stored;
  Result := TAtlasWelcomeCustomizing.Load(mStored).Added(AName, mLayouts);
  if Result then
  begin
    Save(TAtlasWelcomeCustomizing.Stored(mStored, mLayouts));
  end;
end;

function TAtlasIdeWelcomeLayouts.RenameLayout(const AName: string): Boolean;
var
  mStored: TAtlasPluginSettings;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mStored := TAtlasSettings.Stored;
  Result := TAtlasWelcomeCustomizing.Load(mStored).Renamed(AName, mLayouts);
  if Result then
  begin
    Save(TAtlasWelcomeCustomizing.Stored(mStored, mLayouts));
  end;
end;

function TAtlasIdeWelcomeLayouts.DeleteLayout: Boolean;
var
  mStored: TAtlasPluginSettings;
  mLayouts: TAtlasWelcomeLayouts;
begin
  mStored := TAtlasSettings.Stored;
  Result := TAtlasWelcomeCustomizing.Load(mStored).Deleted(mLayouts);
  // Das Layout danach bringt seine Sichtbarkeit mit.
  if Result then
  begin
    Save(TAtlasWelcomeCustomizing.Applied(mStored, mLayouts));
  end;
end;

procedure TAtlasIdeWelcomeLayouts.ResetLayout;
begin
  Save(TAtlasWelcomeCustomizing.Reset(TAtlasSettings.Stored));
end;

end.
