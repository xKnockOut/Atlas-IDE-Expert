/// <summary>Abschnitt „Willkommensseite“ des Moduls im Optionsdialog: Schalter, Zahlen, Texte und Layouts.</summary>
/// <remarks>
/// Abschnitt „Willkommensseite“ des Moduls im Optionsdialog (#1456). Die Seite von Base
/// baut ihn über IAtlasSettingsSectionHost in den Bereich „welcome“, unter den
/// Modulschalter, der bei Base bleibt. Schalter, Zahlen, Texte und Auswahlen
/// hängen an ihrem Schlüssel und lädt und speichert die Seite selbst. Eigene
/// Zeilen liest und schreibt der Abschnitt in Load und Save:
/// - Layout der IDE („atlas“/„off“ als Häkchen), die drei Tasten als Text wie
///   im Menü, Reihen des Projektverlaufs und Knöpfe der Schnellaktionen als
///   Häkchen je Eintrag, Programm der Konsole bereinigt.
/// - Benannte Layouts (#767): TAtlasWelcomeSettingsLayouts.
/// - Eigene Kacheln (#3807): TAtlasWelcomeSettingsOwnTiles.
/// - Knöpfe ohne Schlüssel: Weg zur Seite Issue-Tracker, „Zählung
///   zurücksetzen“ und „Gesperrte Tipps wieder zeigen“ (#757, über Hooks; ohne
///   Haken nichts), Ordnerauswahl der Hilfe.
/// Close gibt eigene Steuerelemente und Haken frei; danach erreicht den
/// Abschnitt nichts mehr (Regel 3). Für die Seite von Base hüllt ihn
/// Atlas.IDE.Welcome.Shell.SettingsSection.Wrapper in IAtlasSettingsSection.</remarks>
unit Atlas.IDE.Welcome.Shell.SettingsSection;

interface

uses
  Atlas.IDE.Welcome.Shell.Texts,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.IDE.Base.Foundation.SettingsSections,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Welcome.Page.QuickActions,
  Atlas.IDE.Welcome.Shell.SettingsSection.Layouts,
  Atlas.IDE.Welcome.Shell.SettingsSection.OwnTiles;

type
  /// <summary>Schalter einer Kachel eines anderen Moduls (#1903): aus dem Kachel-Vertrag, den die IDE-Schicht liest.
  /// Key: x-key des Schalters; Setting: sein Name in den Plugin-Einstellungen (für „Seite anpassen“); SettingsKey:
  /// Ziel von „Einstellungen …“, '' = kein Knopf.</summary>
  TAtlasWelcomeTileSwitch = record
    Key: string;
    Setting: string;
    SettingsKey: string;
  end;

  /// <summary>Haken des Abschnitts zur IDE und die Knöpfe, die sie auslösen; nil = Knopf ohne Wirkung bzw. Dialog
  /// von Windows.</summary>
  TAtlasWelcomeSettingsHooks = class
  private
    FOnResetUsage: TProc;
    FOnUnblockTips: TProc;
    FHost: IAtlasSettingsSectionHost;
    FFolder: TEdit;
    FTileSwitches: TArray<TAtlasWelcomeTileSwitch>;
    /// <summary>Ordnerauswahl ab AFolder; leer bei Abbruch.</summary>
    function BrowseFolder(const AFolder: string): string;
  public
    /// <summary>Seite und Ordnerfeld der Hilfe für die Knöpfe; Detach beim Schließen.</summary>
    procedure Attach(const AHost: IAtlasSettingsSectionHost; AFolder: TEdit);
    /// <summary>Löst die Verweise auf Seite und Ordnerfeld.</summary>
    procedure Detach;
    /// <summary>„Einstellungen …“ einer Kachel (Tag = Index in TileSwitches): zeigt deren SettingsKey.</summary>
    procedure TileLinkClick(Sender: TObject);
    /// <summary>Ruft OnResetUsage bzw. OnUnblockTips; danach ist der Knopf bis zum nächsten Öffnen gesperrt.
    /// </summary>
    procedure ResetUsageClick(Sender: TObject);
    /// <summary>„Tipps wieder zeigen“: gesperrte Tipps freigeben und den Knopf sperren.</summary>
    procedure UnblockTipsClick(Sender: TObject);
    /// <summary>„…“ neben dem Ordner der ZIP: Ordner wählen.</summary>
    procedure HelpFolderBrowseClick(Sender: TObject);
    /// <summary>„Zählung zurücksetzen“ (#757).</summary>
    property OnResetUsage: TProc read FOnResetUsage write FOnResetUsage;
    /// <summary>„Gesperrte Tipps wieder zeigen“ (#757).</summary>
    property OnUnblockTips: TProc read FOnUnblockTips write FOnUnblockTips;
    /// <summary>Schalter der Kacheln anderer Module, vor Build gesetzt (#1903).</summary>
    property TileSwitches: TArray<TAtlasWelcomeTileSwitch> read FTileSwitches write FTileSwitches;
  end;

  /// <summary>Start, Layout, Kopf, Suche und „Neu in Atlas“.</summary>
  TAtlasWelcomeStartView = record
    /// <summary>Schalter des Moduls (welcomePage.enabled); früher in Base (#1456).</summary>
    Enabled: TCheckBox;
    IdePage: TCheckBox;
    Layout: TCheckBox;
    OpenOnStart: TCheckBox;
    OpenWhenNoProject: TCheckBox;
    CustomLayout: TCheckBox;
    Columns: TEdit;
    Header: TCheckBox;
    Greeting: TCheckBox;
    Search: TCheckBox;
    SearchSymbols: TCheckBox;
    SearchKey: TEdit;
    WhatsNew: TAtlasChoiceBox;
  end;

  /// <summary>Bereiche Weiterarbeiten, Projekte, Projektverlauf, Testergebnisse, Meine Issues, Sprint und Versionen.
  /// </summary>
  TAtlasWelcomeTilesView = record
    Continue: TCheckBox;
    ContinueCount: TEdit;
    ContinueIncoming: TCheckBox;
    ContinueFetch: TCheckBox;
    ContinueIssues: TCheckBox;
    ContinueIssuesCount: TEdit;
    Saved: TCheckBox;
    Projects: TCheckBox;
    MaxProjects: TEdit;
    RefreshVcs: TCheckBox;
    Trends: TCheckBox;
    TrendsPoints: TEdit;
    TrendsSeries: array[TAtlasTrendSeries] of TCheckBox;
    Tests: TCheckBox;
    TestsMaxFailures: TEdit;
    TestsCi: TCheckBox;
    TestsCiProvider: TAtlasChoiceBox;
    TestsCiInterval: TEdit;
    TestsCiNotify: TCheckBox;
    CiLogin: TCheckBox;
    /// <summary>Schalter der Kacheln anderer Module und ihr Knopf „Einstellungen …“ (nil ohne), Index wie
    /// Hooks.TileSwitches.</summary>
    ModuleTiles: TArray<TCheckBox>;
    ModuleTileLinks: TArray<TButton>;
  end;

  /// <summary>Schnellaktionen, Nicht gesichert, Zustand, Atlas entdecken, Hilfe und Einrichten.</summary>
  TAtlasWelcomeMoreView = record
    QuickActions: TCheckBox;
    QuickActionsItems: array[TAtlasQuickAction] of TCheckBox;
    QuickActionsConsole: TEdit;
    QuickActionsBuildKey: TEdit;
    QuickActionsTestKey: TEdit;
    Unsaved: TCheckBox;
    UnsavedMinAge: TEdit;
    UnsavedWarn: TEdit;
    UnsavedAlert: TEdit;
    UnsavedHideClean: TCheckBox;
    StatusTile: TCheckBox;
    StatusTileOnlyProblems: TCheckBox;
    Discover: TCheckBox;
    TipsUsageTracking: TCheckBox;
    ResetUsage: TButton;
    UnblockTips: TButton;
    Help: TCheckBox;
    HelpReportUrl: TEdit;
    HelpReportFolder: TEdit;
    HelpFolderBrowse: TButton;
    ProjectSetup: TCheckBox;
    NewFromTemplate: TCheckBox;
  end;

  /// <summary>Gehört dem, der ihn anlegt; die Methoden wie in IAtlasSettingsSection.</summary>
  TAtlasWelcomeSettingsSection = class
  public const
    cOwnerId = 'atlas.welcome';
    cAreaId = 'welcome';
  private
    FHost: IAtlasSettingsSectionHost;
    FOwner: TComponent;
    FHooks: TAtlasWelcomeSettingsHooks;
    FLayouts: TAtlasWelcomeSettingsLayouts;
    FOwnTiles: TAtlasWelcomeSettingsOwnTiles;
    FStart: TAtlasWelcomeStartView;
    FTiles: TAtlasWelcomeTilesView;
    FMore: TAtlasWelcomeMoreView;
    FFieldLeft: Integer;
    FClosed: Boolean;
    /// <summary>Schalter für die Einstellung AKey mit dem Text AText.</summary>
    function Check(const AKey: string; AText: TAtlasWelcomeShellTextId): TCheckBox;
    /// <summary>Zahlenfeld für die Einstellung AKey mit dem Text AText.</summary>
    function Number(const AKey: string; AText: TAtlasWelcomeShellTextId): TEdit;
    /// <summary>Textfeld für die Einstellung AKey mit dem Text AText.</summary>
    function Line(const AKey: string; AText: TAtlasWelcomeShellTextId): TEdit;
    /// <summary>Eigener Schalter in einer Zeile für AKey, den der Abschnitt selbst liest und schreibt.</summary>
    function OwnCheck(const AKey, ACaption: string): TCheckBox;
    /// <summary>Eigenes Feld für eine Taste (Text wie im Menü) in einer Zeile für AKey.</summary>
    function KeyEdit(const AKey, ACaption: string): TEdit;
    /// <summary>Knopf in AParent; ALeft und AWidth in logischen Pixeln (96 dpi).</summary>
    function AddButton(AParent: TWinControl; ALeft, AWidth: Integer; const ACaption: string;
      AClick: TNotifyEvent): TButton;
    /// <summary>Baut Schalter für Willkommensseite, Fenster „Atlas-Start“, Atlas-Layout und Suchfeld.</summary>
    procedure BuildStart;
    /// <summary>Baut die Einstellungen von „Weiterarbeiten“.</summary>
    procedure BuildContinue;
    /// <summary>Baut die Einstellungen von „Testergebnisse“.</summary>
    procedure BuildTests;
    /// <summary>Baut die Einstellungen der Schnellaktionen.</summary>
    procedure BuildQuickActions;
    /// <summary>Baut die Einstellungen von „Nicht gesichert“ und weiteren Bereichen.</summary>
    procedure BuildMore;
    /// <summary>Baut die Einstellungen von „Atlas entdecken“ und der Nutzungszählung.</summary>
    procedure BuildDiscover;
    /// <summary>Baut die Einstellungen von „Hilfe und Rückmeldung“.</summary>
    procedure BuildHelp;
    /// <summary>Baut die Schalter der Kacheln anderer Module.</summary>
    procedure BuildModuleTiles;
    /// <summary>Verbindet die Schalter der Bereiche mit den Layouts.</summary>
    procedure TrackLayouts;
  public
    /// <summary>Legt Haken, Layouts und eigene Kacheln des Abschnitts an.</summary>
    constructor Create;
    destructor Destroy; override;
    { wie IAtlasSettingsSection }
    /// <summary>Baut den Abschnitt einmal über AHost.</summary>
    procedure Build(const AHost: IAtlasSettingsSectionHost);
    /// <summary>Liest die eigenen Felder aus AValues.</summary>
    procedure Load(const AValues: IAtlasSettingsValues);
    /// <summary>Schreibt die eigenen Felder nach AValues.</summary>
    procedure Save(const AValues: IAtlasSettingsValues);
    /// <summary>Alle Abschnitte gebaut und Fenster da: „Einstellungen …“ einer Kachel nur, wenn es die Einstellung
    /// im Dialog gibt; Liste der eigenen Kacheln füllen.</summary>
    procedure WindowReady;
    /// <summary>Schließt den Abschnitt und gibt seine Steuerelemente frei.</summary>
    procedure Close;
    /// <summary>Abschnitt geschlossen?</summary>
    property Closed: Boolean read FClosed;
    /// <summary>Haken für Klicks und Dialoge.</summary>
    property Hooks: TAtlasWelcomeSettingsHooks read FHooks;
    /// <summary>Benannte Layouts.</summary>
    property Layouts: TAtlasWelcomeSettingsLayouts read FLayouts;
    /// <summary>Eigene Kacheln.</summary>
    property OwnTiles: TAtlasWelcomeSettingsOwnTiles read FOwnTiles;
    /// <summary>Felder für Start, Layout und Suchfeld.</summary>
    property Start: TAtlasWelcomeStartView read FStart;
    /// <summary>Felder der Bereiche.</summary>
    property Tiles: TAtlasWelcomeTilesView read FTiles;
    /// <summary>Felder für Schnellaktionen und weitere Bereiche.</summary>
    property More: TAtlasWelcomeMoreView read FMore;
  end;

implementation

uses
  System.Generics.Collections,
  Vcl.Menus,
  Vcl.Dialogs,
  Atlas.IDE.Welcome.Page.Trends,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Welcome.Page.Hosting.QuickActions.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Trends,
  Atlas.IDE.Base.Settings.Hosting.Page.Sheets;

const
  cRowHeight = 26;
  cButtonRow = 32;
  cLabelTop = 5;
  cControlTop = 1;
  cButtonTop = 3;
  cKeyWidth = 140;
  cCheckWidth = 400;
  cBrowseWidth = 30;
  cBrowseGap = 6;
  /// <summary>Knöpfe „Nutzung zurücksetzen“ und „Tipps wieder zeigen“ nebeneinander, Knopf zu den Einstellungen
  /// einer Modul-Kachel.</summary>
  cResetUsageWidth = 180;
  cUnblockTipsWidth = 200;
  cTileLinkWidth = 200;
  cRowButtonGap = 10;
  cLayoutKey = 'welcomePage.layout';
  cSearchKey = 'welcomePage.search.key';
  cSeriesKey = 'welcomePage.trends.series';
  cItemsKey = 'welcomePage.quickActions.items';
  cConsoleKey = 'welcomePage.quickActions.console';
  cBuildKey = 'welcomePage.quickActions.buildKey';
  cTestKey = 'welcomePage.quickActions.testKey';

{ TAtlasWelcomeSettingsHooks }

function TAtlasWelcomeSettingsHooks.BrowseFolder(const AFolder: string): string;
var
  mDialog: TFileOpenDialog;
begin
  Result := '';
  mDialog := TFileOpenDialog.Create(nil);
  try
    mDialog.Options := mDialog.Options + [fdoPickFolders, fdoPathMustExist];
    if AFolder <> '' then
    begin
      mDialog.DefaultFolder := AFolder;
    end;
    if mDialog.Execute then
    begin
      Result := mDialog.FileName;
    end;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasWelcomeSettingsHooks.Attach(const AHost: IAtlasSettingsSectionHost; AFolder: TEdit);
begin
  FHost := AHost;
  FFolder := AFolder;
end;

procedure TAtlasWelcomeSettingsHooks.Detach;
begin
  FHost := nil;
  FFolder := nil;
end;

procedure TAtlasWelcomeSettingsHooks.TileLinkClick(Sender: TObject);
var
  mIndex: Integer;
begin
  // Einstellungen des Moduls der Kachel; fehlen sie im Dialog, ist der Knopf verborgen.
  if (FHost = nil) or not (Sender is TComponent) then
  begin
    Exit;
  end;
  mIndex := TComponent(Sender).Tag;
  if (mIndex >= 0) and (mIndex <= High(FTileSwitches)) then
  begin
    FHost.Reveal(FTileSwitches[mIndex].SettingsKey);
  end;
end;

procedure TAtlasWelcomeSettingsHooks.ResetUsageClick(Sender: TObject);
begin
  if Assigned(FOnResetUsage) then
  begin
    FOnResetUsage();
  end;
  if (FHost <> nil) and (Sender is TControl) then
  begin
    FHost.Allow(TControl(Sender), False);
  end;
end;

procedure TAtlasWelcomeSettingsHooks.UnblockTipsClick(Sender: TObject);
begin
  if Assigned(FOnUnblockTips) then
  begin
    FOnUnblockTips();
  end;
  if (FHost <> nil) and (Sender is TControl) then
  begin
    FHost.Allow(TControl(Sender), False);
  end;
end;

procedure TAtlasWelcomeSettingsHooks.HelpFolderBrowseClick(Sender: TObject);
var
  mFolder: string;
begin
  if FFolder = nil then
  begin
    Exit;
  end;
  mFolder := BrowseFolder(FFolder.Text);
  if mFolder <> '' then
  begin
    FFolder.Text := mFolder;
  end;
end;

/// <summary>Haken der Layouts zur Liste ATiles: Eigene Kacheln schalten mit dem Layout.</summary>
function TileHooksOf(ATiles: TAtlasWelcomeSettingsOwnTiles): TAtlasWelcomeOwnTileHooks;
begin
  Result.IsOn :=
    function(AId: string): Boolean
    begin
      Result := ATiles.IsTileOn(AId);
    end;
  Result.Switch :=
    procedure(AId: string; AOn: Boolean)
    begin
      ATiles.SwitchTile(AId, AOn);
    end;
end;

{ TAtlasWelcomeSettingsSection }

constructor TAtlasWelcomeSettingsSection.Create;
begin
  inherited Create;
  FHooks := TAtlasWelcomeSettingsHooks.Create;
  FLayouts := TAtlasWelcomeSettingsLayouts.Create;
  FOwnTiles := TAtlasWelcomeSettingsOwnTiles.Create;
  FLayouts.TileHooks := TileHooksOf(FOwnTiles);
end;

destructor TAtlasWelcomeSettingsSection.Destroy;
begin
  Close;
  FreeAndNil(FOwnTiles);
  FreeAndNil(FLayouts);
  inherited Destroy;
end;

function TAtlasWelcomeSettingsSection.Check(const AKey: string; AText: TAtlasWelcomeShellTextId): TCheckBox;
begin
  Result := FHost.AddSwitch(AKey, TAtlasWelcomeShellStrings.Text(AText)) as TCheckBox;
end;

function TAtlasWelcomeSettingsSection.Number(const AKey: string; AText: TAtlasWelcomeShellTextId): TEdit;
begin
  Result := FHost.AddNumber(AKey, TAtlasWelcomeShellStrings.Text(AText)) as TEdit;
end;

function TAtlasWelcomeSettingsSection.Line(const AKey: string; AText: TAtlasWelcomeShellTextId): TEdit;
begin
  Result := FHost.AddText(AKey, TAtlasWelcomeShellStrings.Text(AText)) as TEdit;
end;

function TAtlasWelcomeSettingsSection.OwnCheck(const AKey, ACaption: string): TCheckBox;
var
  mRow: TWinControl;
begin
  mRow := FHost.AddRow(cRowHeight, TArray<string>.Create(AKey)) as TWinControl;
  Result := TCheckBox.Create(FOwner);
  Result.Parent := mRow;
  Result.Caption := ACaption;
  Result.Left := 0;
  Result.Top := Result.ScaleValue(cButtonTop);
  Result.Width := Result.ScaleValue(cCheckWidth);
  Result.Anchors := [akLeft, akTop, akRight];
end;

function TAtlasWelcomeSettingsSection.KeyEdit(const AKey, ACaption: string): TEdit;
var
  mRow: TWinControl;
  mCaption: TLabel;
begin
  // Als Text wie im Menü („Strg+Umschalt+P“); leer = keine Taste.
  mRow := FHost.AddRow(cRowHeight, TArray<string>.Create(AKey)) as TWinControl;
  mCaption := TLabel.Create(FOwner);
  mCaption.Parent := mRow;
  mCaption.Caption := StringReplace(ACaption, '…', '', []);
  mCaption.Left := 0;
  mCaption.Top := mCaption.ScaleValue(cLabelTop);
  Result := TEdit.Create(FOwner);
  Result.Parent := mRow;
  Result.Left := FFieldLeft;
  Result.Top := cControlTop;
  Result.Width := Result.ScaleValue(cKeyWidth);
end;

function TAtlasWelcomeSettingsSection.AddButton(AParent: TWinControl; ALeft, AWidth: Integer;
  const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TAtlasSettingsPageSheets.NewRowButton(FOwner, AParent, ALeft, AWidth, ACaption, AClick);
end;

procedure TAtlasWelcomeSettingsSection.BuildStart;
begin
  // Willkommensseite der IDE und Fenster „Atlas-Start“ unabhängig (#761); Atlas-Layout der IDE (#753).
  FStart.Enabled := FHost.AddModuleSwitch('welcomePage.enabled') as TCheckBox;
  FStart.IdePage := Check('welcomePage.ideWelcomePage', TAtlasWelcomeShellTextId.SettingsWelcomeIdePage);
  FStart.Layout := OwnCheck(cLayoutKey, TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeLayout));
  FStart.OpenOnStart := Check('welcomePage.openOnStart', TAtlasWelcomeShellTextId.SettingsWelcomeOpenOnStart);
  FStart.OpenWhenNoProject := Check('welcomePage.openWhenNoProject',
    TAtlasWelcomeShellTextId.SettingsWelcomeOpenWhenNoProject);
  // Freies Layout (#767): Bearbeitungsmodus „Seite anpassen“, Spalten, benannte Layouts.
  FStart.CustomLayout := Check('welcomePage.customLayout', TAtlasWelcomeShellTextId.SettingsWelcomeCustomLayout);
  FStart.Columns := Number(TAtlasWelcomeSettingsLayouts.cColumnsKey, TAtlasWelcomeShellTextId.SettingsWelcomeColumns);
  FFieldLeft := FStart.Columns.Left;
  FLayouts.Build(FHost, FOwner, FStart.Columns, FFieldLeft);
  FStart.Header := Check('welcomePage.header', TAtlasWelcomeShellTextId.SettingsWelcomeHeader);
  FStart.Greeting := Check('welcomePage.greeting', TAtlasWelcomeShellTextId.SettingsWelcomeGreeting);
  FStart.Search := Check('welcomePage.search', TAtlasWelcomeShellTextId.SettingsWelcomeSearch);
  FStart.SearchSymbols := Check('welcomePage.search.symbols', TAtlasWelcomeShellTextId.SettingsWelcomeSearchSymbols);
  FStart.SearchKey := KeyEdit(cSearchKey, TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeSearchKey));
  // Karte „Neu in Atlas“ (#756); Reihenfolge wie TAtlasWhatsNewMode: off, afterUpdate, always.
  FStart.WhatsNew := FHost.AddChoice('welcomePage.whatsNew',
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeWhatsNew),
    TArray<string>.Create(TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeWhatsNewOff),
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeWhatsNewAfterUpdate),
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeWhatsNewAlways)),
    TArray<string>.Create('off', 'afterUpdate', 'always')) as TAtlasChoiceBox;
end;

procedure TAtlasWelcomeSettingsSection.BuildContinue;
var
  mSeries: TAtlasTrendSeries;
begin
  // Bereich „Weiterarbeiten“ (#755) mit Reiter „Gemerkt“.
  FTiles.Continue := Check('welcomePage.continue', TAtlasWelcomeShellTextId.SettingsWelcomeContinue);
  FTiles.ContinueCount := Number('welcomePage.continue.count', TAtlasWelcomeShellTextId.SettingsWelcomeContinueCount);
  FTiles.ContinueIncoming := Check('welcomePage.continue.incoming',
    TAtlasWelcomeShellTextId.SettingsWelcomeContinueIncoming);
  FTiles.ContinueFetch := Check('welcomePage.continue.fetch', TAtlasWelcomeShellTextId.SettingsWelcomeContinueFetch);
  FTiles.ContinueIssues := Check('welcomePage.continue.issues', TAtlasWelcomeShellTextId.SettingsWelcomeContinueIssues);
  FTiles.ContinueIssuesCount := Number('welcomePage.continue.issues.count',
    TAtlasWelcomeShellTextId.SettingsWelcomeContinueIssuesCount);
  FTiles.Saved := Check('welcomePage.saved', TAtlasWelcomeShellTextId.SettingsWelcomeSaved);
  // Bereich „Projekte“ (#592).
  FTiles.Projects := Check('welcomePage.projectStatus', TAtlasWelcomeShellTextId.SettingsWelcomeProjects);
  FTiles.MaxProjects := Number('welcomePage.maxProjects', TAtlasWelcomeShellTextId.SettingsWelcomeMaxProjects);
  FTiles.RefreshVcs := Check('welcomePage.refreshVcs', TAtlasWelcomeShellTextId.SettingsWelcomeRefreshVcs);
  // Bereich „Projektverlauf“ (#758): Schalter, Anzahl der Builds und je Reihe ein Häkchen.
  FTiles.Trends := Check('welcomePage.trends', TAtlasWelcomeShellTextId.SettingsWelcomeTrends);
  FTiles.TrendsPoints := Number('welcomePage.trends.points', TAtlasWelcomeShellTextId.SettingsWelcomeTrendsPoints);
  for mSeries := Low(TAtlasTrendSeries) to High(TAtlasTrendSeries) do
  begin
    FTiles.TrendsSeries[mSeries] := OwnCheck(cSeriesKey,
      TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.SettingsWelcomeTrendsSeries,
      [TAtlasWelcomeTrendsFrame.SeriesTitle(mSeries)]));
  end;
end;

procedure TAtlasWelcomeSettingsSection.BuildTests;
begin
  // Bereich „Testergebnisse“ (#763): lokal und vom Build-Server; Anbieter mit ihren Produktnamen (#1435).
  FTiles.Tests := Check('welcomePage.tests', TAtlasWelcomeShellTextId.SettingsWelcomeTests);
  FTiles.TestsMaxFailures := Number('welcomePage.tests.maxFailures',
    TAtlasWelcomeShellTextId.SettingsWelcomeTestsMaxFailures);
  FTiles.TestsCi := Check('welcomePage.tests.ci', TAtlasWelcomeShellTextId.SettingsWelcomeTestsCi);
  FTiles.TestsCiProvider := FHost.AddChoice('welcomePage.tests.ci.provider',
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeTestsCiProvider),
    TAtlasCiJob.ProviderCaptions, TAtlasCiJob.Providers) as TAtlasChoiceBox;
  FTiles.TestsCiInterval := Number('welcomePage.tests.ci.intervalMinutes',
    TAtlasWelcomeShellTextId.SettingsWelcomeTestsCiInterval);
  FTiles.TestsCiNotify := Check('welcomePage.tests.ci.notify', TAtlasWelcomeShellTextId.SettingsWelcomeTestsCiNotify);
  FTiles.CiLogin := Check('welcomePage.tests.ci.login', TAtlasWelcomeShellTextId.SettingsCiLogin);
  BuildModuleTiles;
end;

procedure TAtlasWelcomeSettingsSection.BuildQuickActions;
var
  mAction: TAtlasQuickAction;
begin
  // Schnellaktionen je Projekt (#764): Schalter, je Knopf ein Häkchen, Programm für „Konsole“, zwei Tasten.
  FMore.QuickActions := Check('welcomePage.quickActions', TAtlasWelcomeShellTextId.SettingsWelcomeQuickActions);
  for mAction := Low(TAtlasQuickAction) to High(TAtlasQuickAction) do
  begin
    FMore.QuickActionsItems[mAction] := OwnCheck(cItemsKey,
      TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.SettingsWelcomeQuickActionsItem,
        [QuickActionTitle(mAction)]));
  end;
  FMore.QuickActionsConsole := Line(cConsoleKey, TAtlasWelcomeShellTextId.SettingsWelcomeQuickActionsConsole);
  FMore.QuickActionsBuildKey := KeyEdit(cBuildKey,
    TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeQuickActionsBuildKey));
  FMore.QuickActionsTestKey := KeyEdit(cTestKey,
    TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeQuickActionsTestKey));
end;

procedure TAtlasWelcomeSettingsSection.BuildMore;
begin
  // Bereich „Nicht gesichert“ (#762).
  FMore.Unsaved := Check('welcomePage.unsaved', TAtlasWelcomeShellTextId.SettingsWelcomeUnsaved);
  FMore.UnsavedMinAge := Number('welcomePage.unsaved.minAgeHours',
    TAtlasWelcomeShellTextId.SettingsWelcomeUnsavedMinAge);
  FMore.UnsavedWarn := Number('welcomePage.unsaved.warnHours', TAtlasWelcomeShellTextId.SettingsWelcomeUnsavedWarn);
  FMore.UnsavedAlert := Number('welcomePage.unsaved.alertHours', TAtlasWelcomeShellTextId.SettingsWelcomeUnsavedAlert);
  FMore.UnsavedHideClean := Check('welcomePage.unsaved.hideWhenClean',
    TAtlasWelcomeShellTextId.SettingsWelcomeUnsavedHideClean);
  // Zustandskachel „Atlas“ (#754).
  FMore.StatusTile := Check('welcomePage.statusTile', TAtlasWelcomeShellTextId.SettingsWelcomeStatusTile);
  FMore.StatusTileOnlyProblems := Check('welcomePage.statusTile.onlyProblems',
    TAtlasWelcomeShellTextId.SettingsWelcomeStatusTileOnlyProblems);
  BuildDiscover;
  BuildHelp;
  // Karte „Projekt für Atlas einrichten“ und Knöpfe „Neu mit Atlas“ (#759).
  FMore.ProjectSetup := Check('welcomePage.projectSetup', TAtlasWelcomeShellTextId.SettingsWelcomeProjectSetup);
  FMore.NewFromTemplate := Check('welcomePage.newFromTemplate',
    TAtlasWelcomeShellTextId.SettingsWelcomeNewFromTemplate);
end;

procedure TAtlasWelcomeSettingsSection.BuildDiscover;
var
  mRow: TWinControl;
begin
  // Karte „Atlas entdecken“ und Nutzungszählung (#757); die Knöpfe sind nur mit dem Schalter frei (#890).
  FMore.Discover := Check('welcomePage.discover', TAtlasWelcomeShellTextId.SettingsWelcomeDiscover);
  FMore.TipsUsageTracking := Check('tips.usageTracking', TAtlasWelcomeShellTextId.SettingsTipsUsageTracking);
  mRow := FHost.AddRow(cButtonRow, nil) as TWinControl;
  FMore.ResetUsage := AddButton(mRow, 0, cResetUsageWidth,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsResetUsage), FHooks.ResetUsageClick);
  FMore.UnblockTips := AddButton(mRow, cResetUsageWidth + cRowButtonGap, cUnblockTipsWidth,
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsUnblockTips), FHooks.UnblockTipsClick);
  FHost.Attach(mRow, FMore.Discover);
end;

procedure TAtlasWelcomeSettingsSection.BuildHelp;
begin
  // Bereich „Hilfe und Rückmeldung“ (#766): Schalter, Ziel der Issue-Seite, Ordner der ZIP (leer = Desktop).
  FMore.Help := Check('welcomePage.help', TAtlasWelcomeShellTextId.SettingsWelcomeHelp);
  FMore.HelpReportUrl := Line('welcomePage.help.reportUrl', TAtlasWelcomeShellTextId.SettingsWelcomeHelpReportUrl);
  FMore.HelpReportFolder := Line('welcomePage.help.reportFolder',
    TAtlasWelcomeShellTextId.SettingsWelcomeHelpReportFolder);
  FMore.HelpReportFolder.TextHint :=
    TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeHelpDesktop);
  FMore.HelpReportFolder.Width := FMore.HelpReportFolder.Width -
    FMore.HelpReportFolder.ScaleValue(cBrowseWidth + cBrowseGap);
  FMore.HelpFolderBrowse := AddButton(FMore.HelpReportFolder.Parent, 0, cBrowseWidth, '…',
    FHooks.HelpFolderBrowseClick);
  // Neben dem Feld: dessen Lage ist schon in Gerätepixeln.
  FMore.HelpFolderBrowse.Left := FMore.HelpReportFolder.Left + FMore.HelpReportFolder.Width +
    FMore.HelpFolderBrowse.ScaleValue(cBrowseGap);
  FMore.HelpFolderBrowse.Top := 0;
  FMore.HelpFolderBrowse.Anchors := [akTop, akRight];
end;

procedure TAtlasWelcomeSettingsSection.BuildModuleTiles;
var
  mIndex: Integer;
  mCheck: TCheckBox;
  mLink: TButton;
  mRow: TWinControl;
begin
  // Kacheln anderer Module (#1903, z. B. Meine Issues und Sprint des Trackers): Schalter mit der Beschriftung
  // aus dem Katalog, Unterpunkt nach x-node; die Seite kennt die Schlüssel nicht.
  SetLength(FTiles.ModuleTiles, Length(FHooks.TileSwitches));
  SetLength(FTiles.ModuleTileLinks, Length(FHooks.TileSwitches));
  for mIndex := 0 to High(FHooks.TileSwitches) do
  begin
    mCheck := FHost.AddModuleSwitch(FHooks.TileSwitches[mIndex].Key) as TCheckBox;
    FTiles.ModuleTiles[mIndex] := mCheck;
    mLink := nil;
    if FHooks.TileSwitches[mIndex].SettingsKey <> '' then
    begin
      mRow := FHost.AddRow(cButtonRow, nil) as TWinControl;
      mLink := AddButton(mRow, 0, cTileLinkWidth,
        TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.SettingsWelcomeIssuesLink), FHooks.TileLinkClick);
      mLink.Tag := mIndex;
      FHost.Attach(mRow, mCheck);
    end;
    FTiles.ModuleTileLinks[mIndex] := mLink;
  end;
end;

procedure TAtlasWelcomeSettingsSection.TrackLayouts;
var
  mSwitches: TArray<TAtlasWelcomeSwitch>;
  mIndex: Integer;

  procedure Add(const ASetting: string; ACheck: TCheckBox);
  var
    mSwitch: TAtlasWelcomeSwitch;
  begin
    mSwitch.Setting := ASetting;
    mSwitch.Check := ACheck;
    mSwitches := mSwitches + [mSwitch];
  end;

begin
  // Namen wie im Katalog von TAtlasWelcomeCustomizing.
  mSwitches := nil;
  Add('WelcomePageContinue', FTiles.Continue);
  Add('WelcomePageProjectStatus', FTiles.Projects);
  Add('WelcomePageTrends', FTiles.Trends);
  Add('WelcomePageTests', FTiles.Tests);
  Add('WelcomePageStatusTile', FMore.StatusTile);
  Add('WelcomePageUnsaved', FMore.Unsaved);
  Add('WelcomePageDiscover', FMore.Discover);
  Add('WelcomePageProjectSetup', FMore.ProjectSetup);
  for mIndex := 0 to High(FTiles.ModuleTiles) do
  begin
    if FHooks.TileSwitches[mIndex].Setting <> '' then
    begin
      Add(FHooks.TileSwitches[mIndex].Setting, FTiles.ModuleTiles[mIndex]);
    end;
  end;
  Add('WelcomePageHelp', FMore.Help);
  FLayouts.Track(mSwitches, FStart.WhatsNew);
end;

procedure TAtlasWelcomeSettingsSection.Build(const AHost: IAtlasSettingsSectionHost);
begin
  if FClosed or (FOwner <> nil) then
  begin
    Exit;
  end;
  FHost := AHost;
  FOwner := TComponent.Create(nil);
  BuildStart;
  BuildContinue;
  BuildTests;
  BuildQuickActions;
  BuildMore;
  FOwnTiles.Build(FHost, FOwner);
  FHooks.Attach(AHost, FMore.HelpReportFolder);
  TrackLayouts;
end;

procedure TAtlasWelcomeSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mSeries: TAtlasTrendSeries;
  mShown: TAtlasTrendSeriesList;
  mItems: TAtlasQuickActions;
  mAction: TAtlasQuickAction;
begin
  if FClosed or (FOwner = nil) then
  begin
    Exit;
  end;
  FStart.Layout.Checked := AValues.ReadString(cLayoutKey) = 'atlas';
  FStart.SearchKey.Text := ShortCutToText(TShortCut(AValues.ReadInteger(cSearchKey)));
  mShown := TAtlasWelcomeTrends.ParseSeries(AValues.ReadString(cSeriesKey));
  for mSeries := Low(TAtlasTrendSeries) to High(TAtlasTrendSeries) do
  begin
    FTiles.TrendsSeries[mSeries].Checked := TArray.IndexOf<TAtlasTrendSeries>(mShown, mSeries) >= 0;
  end;
  mItems := TAtlasWelcomeQuickActions.ParseItems(AValues.ReadString(cItemsKey));
  for mAction := Low(TAtlasQuickAction) to High(TAtlasQuickAction) do
  begin
    FMore.QuickActionsItems[mAction].Checked := mAction in mItems;
  end;
  FMore.QuickActionsBuildKey.Text := ShortCutToText(TShortCut(AValues.ReadInteger(cBuildKey)));
  FMore.QuickActionsTestKey.Text := ShortCutToText(TShortCut(AValues.ReadInteger(cTestKey)));
  // Das aktive Layout nimmt die Sichtbarkeit der eigenen Kacheln aus ihrer Liste.
  FOwnTiles.Load(AValues);
  FLayouts.Load(AValues);
end;

procedure TAtlasWelcomeSettingsSection.Save(const AValues: IAtlasSettingsValues);
var
  mSeries: TAtlasTrendSeries;
  mShown: TAtlasTrendSeriesList;
  mItems: TAtlasQuickActions;
  mAction: TAtlasQuickAction;
begin
  if FClosed or (FOwner = nil) then
  begin
    Exit;
  end;
  if FStart.Layout.Checked then
  begin
    AValues.WriteString(cLayoutKey, 'atlas');
  end
  else
  begin
    AValues.WriteString(cLayoutKey, 'off');
  end;
  AValues.WriteInteger(cSearchKey, Integer(TextToShortCut(Trim(FStart.SearchKey.Text))));
  mShown := nil;
  for mSeries := Low(TAtlasTrendSeries) to High(TAtlasTrendSeries) do
  begin
    if FTiles.TrendsSeries[mSeries].Checked then
    begin
      mShown := mShown + [mSeries];
    end;
  end;
  AValues.WriteString(cSeriesKey, TAtlasWelcomeTrends.SeriesText(mShown));
  mItems := [];
  for mAction := Low(TAtlasQuickAction) to High(TAtlasQuickAction) do
  begin
    if FMore.QuickActionsItems[mAction].Checked then
    begin
      Include(mItems, mAction);
    end;
  end;
  AValues.WriteString(cItemsKey, TAtlasWelcomeQuickActions.ItemsText(mItems));
  AValues.WriteString(cConsoleKey, TAtlasWelcomeQuickActions.NormalizedConsole(FMore.QuickActionsConsole.Text));
  AValues.WriteInteger(cBuildKey, Integer(TextToShortCut(Trim(FMore.QuickActionsBuildKey.Text))));
  AValues.WriteInteger(cTestKey, Integer(TextToShortCut(Trim(FMore.QuickActionsTestKey.Text))));
  FLayouts.Save(AValues);
  FOwnTiles.Save(AValues);
end;

procedure TAtlasWelcomeSettingsSection.WindowReady;
var
  mIndex: Integer;
begin
  // Jetzt sind alle Abschnitte gebaut: „Einstellungen …“ einer Kachel nur, wenn es die Einstellung im Dialog gibt
  // (#1456, #1903).
  if FClosed or (FHost = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FTiles.ModuleTileLinks) do
  begin
    if FTiles.ModuleTileLinks[mIndex] <> nil then
    begin
      FTiles.ModuleTileLinks[mIndex].Visible := FHost.Shows(FHooks.TileSwitches[mIndex].SettingsKey);
    end;
  end;
  FOwnTiles.WindowReady;
end;

procedure TAtlasWelcomeSettingsSection.Close;
begin
  if FClosed then
  begin
    Exit;
  end;
  FClosed := True;
  if FLayouts <> nil then
  begin
    FLayouts.Close;
  end;
  if FOwnTiles <> nil then
  begin
    FOwnTiles.Close;
  end;
  FHost := nil;
  FHooks.Detach;
  // Die Zeilen und gebundenen Felder gehören der Seite; die eigenen Elemente darin dem Abschnitt.
  FreeAndNil(FOwner);
  FStart := Default(TAtlasWelcomeStartView);
  FTiles := Default(TAtlasWelcomeTilesView);
  FMore := Default(TAtlasWelcomeMoreView);
  FreeAndNil(FHooks);
end;

end.
