/// <summary>Abschnitt „Willkommensseite“ des Moduls im Optionsdialog: Schalter, Zahlen, Texte und Layouts
/// (#1456).</summary>
/// <remarks>
/// Die Seite von Base baut ihn über IAtlasSettingsSectionHost in den Bereich „welcome“; der Modulschalter
/// (welcomePage.enabled) steht zuerst. Schalter, Zahlen, Texte und Auswahlen hängen an ihrem Schlüssel; die Seite lädt
/// und speichert sie selbst. Eigene Zeilen liest und schreibt der Abschnitt in Load und Save:
/// - Layout der IDE („atlas“/„off“ als Häkchen), die drei Tasten als Text wie
///   im Menü, Reihen des Projektverlaufs und Knöpfe der Schnellaktionen als
///   Häkchen je Eintrag, Programm der Konsole bereinigt.
/// - Benannte Layouts (#767): TAtlasWelcomeSettingsLayouts.
/// - Eigene Kacheln (#3807): TAtlasWelcomeSettingsOwnTiles.
/// - Knöpfe ohne Schlüssel: „Einstellungen …“ an den Kacheln anderer Module, „Zählung
///   zurücksetzen“ und „Gesperrte Tipps wieder zeigen“ (#757, über Hooks; ohne
///   Haken nichts), Ordnerauswahl der Hilfe.
/// Close gibt eigene Steuerelemente und Haken frei; danach erreicht den Abschnitt nichts mehr (Regel 3). Regeln und
/// Haken reicht die Shell herein (Atlas.IDE.Welcome.Shell.SettingsSection.Build).</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.SettingsSection;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Settings.Contract.Store,
  Atlas.Plugin.Settings.Contract.SectionHost,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.Vcl.Options.Section,
  Atlas.Plugin.Projects.Summary,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection.Layouts,
  Atlas.IDE.Welcome.Page.Hosting.SettingsSection.OwnTiles,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.SettingsPage,
  Atlas.IDE.Welcome.Page.Hosting.SettingsTexts;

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
    /// <summary>Schalter des Moduls (welcomePage.enabled).</summary>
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

  /// <summary>Abschnitt „Willkommensseite“.</summary>
  TAtlasWelcomeSettingsSection = class(TAtlasOptionsSection)
  private
    FRules: TAtlasWelcomeSettingsRules;
    FOwner: TComponent;
    FHooks: TAtlasWelcomeSettingsHooks;
    FLayouts: TAtlasWelcomeSettingsLayouts;
    FOwnTiles: TAtlasWelcomeSettingsOwnTiles;
    FStart: TAtlasWelcomeStartView;
    FTiles: TAtlasWelcomeTilesView;
    FMore: TAtlasWelcomeMoreView;
    FFieldLeft: Integer;
    /// <summary>Schalter für die Einstellung AKey mit dem Text AText.</summary>
    function Check(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TCheckBox;
    /// <summary>Zahlenfeld für die Einstellung AKey mit dem Text AText.</summary>
    function NumberField(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TEdit;
    /// <summary>Textfeld für die Einstellung AKey mit dem Text AText.</summary>
    function TextField(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TEdit;
    /// <summary>Eigener Schalter in einer Zeile für AKey, den der Abschnitt selbst liest und schreibt.</summary>
    function CheckRow(const AKey, ACaption: string): TCheckBox;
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
  protected
    /// <inheritdoc/>
    procedure BuildRows; override;
  public
    /// <summary>Legt Haken, Layouts und eigene Kacheln des Abschnitts an; ARules sind die Regeln dieser
    /// Optionsseite.</summary>
    constructor Create(const ARules: TAtlasWelcomeSettingsRules); reintroduce;
    destructor Destroy; override;
    { TAtlasOptionsSection }
    /// <inheritdoc/>
    function AreaId: string; override;
    /// <inheritdoc/>
    procedure Load(const AValues: IAtlasSettingsValues); override;
    /// <inheritdoc/>
    procedure Save(const AValues: IAtlasSettingsValues); override;
    /// <summary>„Einstellungen …“ einer Kachel nur, wenn es die Einstellung im Dialog gibt; Liste der eigenen Kacheln
    /// füllen.</summary>
    procedure WindowReady; override;
    /// <inheritdoc/>
    procedure Close; override;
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
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Welcome.Page.Contract.PageRules,
  Atlas.IDE.Welcome.Page.Hosting.QuickActions.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Trends,
  Atlas.Vcl.Options.RowButton;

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

constructor TAtlasWelcomeSettingsSection.Create(const ARules: TAtlasWelcomeSettingsRules);
begin
  inherited Create;
  FRules := ARules;
  FHooks := TAtlasWelcomeSettingsHooks.Create;
  FLayouts := TAtlasWelcomeSettingsLayouts.Create(ARules);
  FOwnTiles := TAtlasWelcomeSettingsOwnTiles.Create(ARules.OwnTiles);
  FLayouts.TileHooks := TileHooksOf(FOwnTiles);
end;

destructor TAtlasWelcomeSettingsSection.Destroy;
begin
  Close;
  FreeAndNil(FOwnTiles);
  FreeAndNil(FLayouts);
  inherited Destroy;
end;

function TAtlasWelcomeSettingsSection.AreaId: string;
begin
  Result := 'welcome';
end;

function TAtlasWelcomeSettingsSection.Check(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TCheckBox;
begin
  Result := Host.AddSwitch(AKey, TAtlasWelcomeSettingsTexts.Text(AText)) as TCheckBox;
end;

function TAtlasWelcomeSettingsSection.NumberField(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TEdit;
begin
  Result := Host.AddNumber(AKey, TAtlasWelcomeSettingsTexts.Text(AText)) as TEdit;
end;

function TAtlasWelcomeSettingsSection.TextField(const AKey: string; AText: TAtlasWelcomeSettingsTextId): TEdit;
begin
  Result := Host.AddText(AKey, TAtlasWelcomeSettingsTexts.Text(AText)) as TEdit;
end;

function TAtlasWelcomeSettingsSection.CheckRow(const AKey, ACaption: string): TCheckBox;
var
  mRow: TWinControl;
begin
  mRow := Host.AddRow(cRowHeight, TArray<string>.Create(AKey)) as TWinControl;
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
  mRow := Host.AddRow(cRowHeight, TArray<string>.Create(AKey)) as TWinControl;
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
  Result := TAtlasSettingsRowButton.New(FOwner, AParent, ALeft, AWidth, ACaption, AClick);
end;

procedure TAtlasWelcomeSettingsSection.BuildStart;
begin
  // Willkommensseite der IDE und Fenster „Atlas-Start“ unabhängig (#761); Atlas-Layout der IDE (#753).
  FStart.Enabled := Host.AddModuleSwitch('welcomePage.enabled') as TCheckBox;
  FStart.IdePage := Check('welcomePage.ideWelcomePage', TAtlasWelcomeSettingsTextId.IdePage);
  FStart.Layout := CheckRow(cLayoutKey, TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.Layout));
  FStart.OpenOnStart := Check('welcomePage.openOnStart', TAtlasWelcomeSettingsTextId.OpenOnStart);
  FStart.OpenWhenNoProject := Check('welcomePage.openWhenNoProject',
    TAtlasWelcomeSettingsTextId.OpenWhenNoProject);
  // Freies Layout (#767): Bearbeitungsmodus „Seite anpassen“, Spalten, benannte Layouts.
  FStart.CustomLayout := Check('welcomePage.customLayout', TAtlasWelcomeSettingsTextId.CustomLayout);
  FStart.Columns := NumberField(TAtlasWelcomeSettingsLayouts.cColumnsKey, TAtlasWelcomeSettingsTextId.Columns);
  FFieldLeft := FStart.Columns.Left;
  FLayouts.Build(Host, FOwner, FStart.Columns, FFieldLeft);
  FStart.Header := Check('welcomePage.header', TAtlasWelcomeSettingsTextId.Header);
  FStart.Greeting := Check('welcomePage.greeting', TAtlasWelcomeSettingsTextId.Greeting);
  FStart.Search := Check('welcomePage.search', TAtlasWelcomeSettingsTextId.Search);
  FStart.SearchSymbols := Check('welcomePage.search.symbols', TAtlasWelcomeSettingsTextId.SearchSymbols);
  FStart.SearchKey := KeyEdit(cSearchKey, TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeSearchKey));
  // Karte „Neu in Atlas“ (#756); Reihenfolge wie TAtlasWhatsNewMode: off, afterUpdate, always.
  FStart.WhatsNew := Host.AddChoice('welcomePage.whatsNew',
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.WhatsNew),
    TArray<string>.Create(TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.WhatsNewOff),
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.WhatsNewAfterUpdate),
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.WhatsNewAlways)),
    TArray<string>.Create('off', 'afterUpdate', 'always')) as TAtlasChoiceBox;
end;

procedure TAtlasWelcomeSettingsSection.BuildContinue;
var
  mSeries: TAtlasTrendSeries;
begin
  // Bereich „Weiterarbeiten“ (#755) mit Reiter „Gemerkt“.
  FTiles.Continue := Check('welcomePage.continue', TAtlasWelcomeSettingsTextId.Continue);
  FTiles.ContinueCount := NumberField('welcomePage.continue.count', TAtlasWelcomeSettingsTextId.ContinueCount);
  FTiles.ContinueIncoming := Check('welcomePage.continue.incoming',
    TAtlasWelcomeSettingsTextId.ContinueIncoming);
  FTiles.ContinueFetch := Check('welcomePage.continue.fetch', TAtlasWelcomeSettingsTextId.ContinueFetch);
  FTiles.ContinueIssues := Check('welcomePage.continue.issues', TAtlasWelcomeSettingsTextId.ContinueIssues);
  FTiles.ContinueIssuesCount := NumberField('welcomePage.continue.issues.count',
    TAtlasWelcomeSettingsTextId.ContinueIssuesCount);
  FTiles.Saved := Check('welcomePage.saved', TAtlasWelcomeSettingsTextId.Saved);
  // Bereich „Projekte“ (#592).
  FTiles.Projects := Check('welcomePage.projectStatus', TAtlasWelcomeSettingsTextId.Projects);
  FTiles.MaxProjects := NumberField('welcomePage.maxProjects', TAtlasWelcomeSettingsTextId.MaxProjects);
  FTiles.RefreshVcs := Check('welcomePage.refreshVcs', TAtlasWelcomeSettingsTextId.RefreshVcs);
  // Bereich „Projektverlauf“ (#758): Schalter, Anzahl der Builds und je Reihe ein Häkchen.
  FTiles.Trends := Check('welcomePage.trends', TAtlasWelcomeSettingsTextId.Trends);
  FTiles.TrendsPoints := NumberField('welcomePage.trends.points', TAtlasWelcomeSettingsTextId.TrendsPoints);
  for mSeries := Low(TAtlasTrendSeries) to High(TAtlasTrendSeries) do
  begin
    FTiles.TrendsSeries[mSeries] := CheckRow(cSeriesKey,
      Format(TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.TrendsSeries),
      [TAtlasWelcomeTrendsFrame.SeriesTitle(mSeries)]));
  end;
end;

procedure TAtlasWelcomeSettingsSection.BuildTests;
begin
  // Bereich „Testergebnisse“ (#763): lokal und vom Build-Server; Anbieter mit ihren Produktnamen (#1435).
  FTiles.Tests := Check('welcomePage.tests', TAtlasWelcomeSettingsTextId.Tests);
  FTiles.TestsMaxFailures := NumberField('welcomePage.tests.maxFailures',
    TAtlasWelcomeSettingsTextId.TestsMaxFailures);
  FTiles.TestsCi := Check('welcomePage.tests.ci', TAtlasWelcomeSettingsTextId.TestsCi);
  FTiles.TestsCiProvider := Host.AddChoice('welcomePage.tests.ci.provider',
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.TestsCiProvider),
    TAtlasCiJob.ProviderCaptions, TAtlasCiJob.Providers) as TAtlasChoiceBox;
  FTiles.TestsCiInterval := NumberField('welcomePage.tests.ci.intervalMinutes',
    TAtlasWelcomeSettingsTextId.TestsCiInterval);
  FTiles.TestsCiNotify := Check('welcomePage.tests.ci.notify', TAtlasWelcomeSettingsTextId.TestsCiNotify);
  FTiles.CiLogin := Check('welcomePage.tests.ci.login', TAtlasWelcomeSettingsTextId.CiLogin);
  BuildModuleTiles;
end;

procedure TAtlasWelcomeSettingsSection.BuildQuickActions;
var
  mAction: TAtlasQuickAction;
begin
  // Schnellaktionen je Projekt (#764): Schalter, je Knopf ein Häkchen, Programm für „Konsole“, zwei Tasten.
  FMore.QuickActions := Check('welcomePage.quickActions', TAtlasWelcomeSettingsTextId.QuickActions);
  for mAction := Low(TAtlasQuickAction) to High(TAtlasQuickAction) do
  begin
    FMore.QuickActionsItems[mAction] := CheckRow(cItemsKey,
      Format(TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.QuickActionsItem),
      [QuickActionTitle(mAction)]));
  end;
  FMore.QuickActionsConsole := TextField(cConsoleKey, TAtlasWelcomeSettingsTextId.QuickActionsConsole);
  FMore.QuickActionsBuildKey := KeyEdit(cBuildKey,
    TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeQuickActionsBuildKey));
  FMore.QuickActionsTestKey := KeyEdit(cTestKey,
    TAtlasStrings.Text(TAtlasTextId.SettingsWelcomeQuickActionsTestKey));
end;

procedure TAtlasWelcomeSettingsSection.BuildMore;
begin
  // Bereich „Nicht gesichert“ (#762).
  FMore.Unsaved := Check('welcomePage.unsaved', TAtlasWelcomeSettingsTextId.Unsaved);
  FMore.UnsavedMinAge := NumberField('welcomePage.unsaved.minAgeHours',
    TAtlasWelcomeSettingsTextId.UnsavedMinAge);
  FMore.UnsavedWarn := NumberField('welcomePage.unsaved.warnHours', TAtlasWelcomeSettingsTextId.UnsavedWarn);
  FMore.UnsavedAlert := NumberField('welcomePage.unsaved.alertHours', TAtlasWelcomeSettingsTextId.UnsavedAlert);
  FMore.UnsavedHideClean := Check('welcomePage.unsaved.hideWhenClean',
    TAtlasWelcomeSettingsTextId.UnsavedHideClean);
  // Zustandskachel „Atlas“ (#754).
  FMore.StatusTile := Check('welcomePage.statusTile', TAtlasWelcomeSettingsTextId.StatusTile);
  FMore.StatusTileOnlyProblems := Check('welcomePage.statusTile.onlyProblems',
    TAtlasWelcomeSettingsTextId.StatusTileOnlyProblems);
  BuildDiscover;
  BuildHelp;
  // Karte „Projekt für Atlas einrichten“ und Knöpfe „Neu mit Atlas“ (#759).
  FMore.ProjectSetup := Check('welcomePage.projectSetup', TAtlasWelcomeSettingsTextId.ProjectSetup);
  FMore.NewFromTemplate := Check('welcomePage.newFromTemplate',
    TAtlasWelcomeSettingsTextId.NewFromTemplate);
end;

procedure TAtlasWelcomeSettingsSection.BuildDiscover;
var
  mRow: TWinControl;
begin
  // Karte „Atlas entdecken“ und Nutzungszählung (#757); die Knöpfe sind nur mit dem Schalter frei (#890).
  FMore.Discover := Check('welcomePage.discover', TAtlasWelcomeSettingsTextId.Discover);
  FMore.TipsUsageTracking := Check('tips.usageTracking', TAtlasWelcomeSettingsTextId.TipsUsageTracking);
  mRow := Host.AddRow(cButtonRow, nil) as TWinControl;
  FMore.ResetUsage := AddButton(mRow, 0, cResetUsageWidth,
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.ResetUsage), FHooks.ResetUsageClick);
  FMore.UnblockTips := AddButton(mRow, cResetUsageWidth + cRowButtonGap, cUnblockTipsWidth,
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.UnblockTips), FHooks.UnblockTipsClick);
  Host.Attach(mRow, FMore.Discover);
end;

procedure TAtlasWelcomeSettingsSection.BuildHelp;
begin
  // Bereich „Hilfe und Rückmeldung“ (#766): Schalter, Ziel der Issue-Seite, Ordner der ZIP (leer = Desktop).
  FMore.Help := Check('welcomePage.help', TAtlasWelcomeSettingsTextId.Help);
  FMore.HelpReportUrl := TextField('welcomePage.help.reportUrl', TAtlasWelcomeSettingsTextId.HelpReportUrl);
  FMore.HelpReportFolder := TextField('welcomePage.help.reportFolder',
    TAtlasWelcomeSettingsTextId.HelpReportFolder);
  FMore.HelpReportFolder.TextHint :=
    TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.HelpDesktop);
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
    mCheck := Host.AddModuleSwitch(FHooks.TileSwitches[mIndex].Key) as TCheckBox;
    FTiles.ModuleTiles[mIndex] := mCheck;
    mLink := nil;
    if FHooks.TileSwitches[mIndex].SettingsKey <> '' then
    begin
      mRow := Host.AddRow(cButtonRow, nil) as TWinControl;
      mLink := AddButton(mRow, 0, cTileLinkWidth,
        TAtlasWelcomeSettingsTexts.Text(TAtlasWelcomeSettingsTextId.IssuesLink), FHooks.TileLinkClick);
      mLink.Tag := mIndex;
      Host.Attach(mRow, mCheck);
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

procedure TAtlasWelcomeSettingsSection.BuildRows;
begin
  if FOwner <> nil then
  begin
    Exit;
  end;
  FOwner := TComponent.Create(nil);
  BuildStart;
  BuildContinue;
  BuildTests;
  BuildQuickActions;
  BuildMore;
  FOwnTiles.Build(Host, FOwner);
  FHooks.Attach(Host, FMore.HelpReportFolder);
  TrackLayouts;
end;

procedure TAtlasWelcomeSettingsSection.Load(const AValues: IAtlasSettingsValues);
var
  mSeries: TAtlasTrendSeries;
  mShown: TAtlasTrendSeriesList;
  mItems: TAtlasQuickActions;
  mAction: TAtlasQuickAction;
begin
  if Closed or (FOwner = nil) then
  begin
    Exit;
  end;
  FStart.Layout.Checked := AValues.ReadString(cLayoutKey) = 'atlas';
  FStart.SearchKey.Text := ShortCutToText(TShortCut(AValues.ReadInteger(cSearchKey)));
  mShown := FRules.Trends.ParseSeries(AValues.ReadString(cSeriesKey));
  for mSeries := Low(TAtlasTrendSeries) to High(TAtlasTrendSeries) do
  begin
    FTiles.TrendsSeries[mSeries].Checked := TArray.IndexOf<TAtlasTrendSeries>(mShown, mSeries) >= 0;
  end;
  mItems := FRules.QuickActions.ParseItems(AValues.ReadString(cItemsKey));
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
  if Closed or (FOwner = nil) then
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
  AValues.WriteString(cSeriesKey, FRules.Trends.SeriesText(mShown));
  mItems := [];
  for mAction := Low(TAtlasQuickAction) to High(TAtlasQuickAction) do
  begin
    if FMore.QuickActionsItems[mAction].Checked then
    begin
      Include(mItems, mAction);
    end;
  end;
  AValues.WriteString(cItemsKey, FRules.QuickActions.ItemsText(mItems));
  AValues.WriteString(cConsoleKey, FRules.QuickActions.NormalizedConsole(FMore.QuickActionsConsole.Text));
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
  if Closed or (Host = nil) then
  begin
    Exit;
  end;
  for mIndex := 0 to High(FTiles.ModuleTileLinks) do
  begin
    if FTiles.ModuleTileLinks[mIndex] <> nil then
    begin
      FTiles.ModuleTileLinks[mIndex].Visible := Host.Shows(FHooks.TileSwitches[mIndex].SettingsKey);
    end;
  end;
  FOwnTiles.WindowReady;
end;

procedure TAtlasWelcomeSettingsSection.Close;
begin
  if Closed then
  begin
    Exit;
  end;
  inherited Close;
  if FLayouts <> nil then
  begin
    FLayouts.Close;
  end;
  if FOwnTiles <> nil then
  begin
    FOwnTiles.Close;
  end;
  FHooks.Detach;
  // Die Zeilen und gebundenen Felder gehören der Seite; die eigenen Elemente darin dem Abschnitt.
  FreeAndNil(FOwner);
  FStart := Default(TAtlasWelcomeStartView);
  FTiles := Default(TAtlasWelcomeTilesView);
  FMore := Default(TAtlasWelcomeMoreView);
  FreeAndNil(FHooks);
end;

end.
