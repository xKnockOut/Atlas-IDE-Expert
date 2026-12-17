/// <summary>Hauptmenü „Atlas“ hinter „Tools“ (#227) mit Schnellschaltern, Projekt-Einstellungen und
/// „Optionen…“.</summary>
/// <remarks>
/// Hauptmenü „Atlas“ hinter „Tools“ (#227): Schnellschalter für die häufigsten
/// Funktionen, darunter die Projekt-Einstellungen (atlas.json) und „Optionen…“,
/// das die Seite Atlas unter Tools &gt; Optionen öffnet. Die Schalter ändern die
/// Plugin-Einstellungen wie die Optionsseite (Speichern, Strukturhervorhebung
/// und Help Insight der IDE abgleichen); ihre Häkchen werden beim Öffnen des
/// Menüs aus den aktuellen Einstellungen gesetzt. Seit #604 gehen sie über die
/// Schnellschalter: gleicher Zustand wie im Fenster (Sitzung, Projekt) und bei
/// Werten aus atlas.json dieselbe Nachfrage.
/// Index des Servers (#492): Der Titel zeigt eine laufende Indizierung
/// ("Atlas – Index 45 %"), wenn IndexProgressPlace sie nicht ins Statusfeld legt; „Index-Status“ schreibt die
/// Kennzahlen in die
/// Meldungsansicht, „Index neu aufbauen“ liest alles ohne Cache neu ein.
/// „Diagnoselog exportieren…“ (#647) packt das anonymisierte Log in eine ZIP.
/// „Prozesse am Projekt…“ (#62) zeigt Index-Cache, Sperre und die LSP- und
/// MCP-Prozesse am Projekt; sichtbar nach diagnostics.processes. „Atlas-Server:
/// Speicher und Laufzeiten“ (#1356) sichtbar nach server.statusWindow.
/// „Symbol umbenennen…“ (#397) ruft OnRename auf.
/// „Einrichtung prüfen…“ (#625) ruft OnSetup auf.
/// „Tastenkürzel-Übersicht…“ (#520) ruft OnKeyMap auf; sichtbar nach
/// keys.overview (UpdateKeyMap).
/// Referenzen, Implementierungen, Symbolsuche und Hierarchien öffnen das
/// Ergebnisfenster (#400).
/// Code-Aktionen, Auswahl erweitern/verkleinern, Typdefinition und
/// qualifizierter Name (#399) gehen an TAtlasIdeEditorCommands.
/// Letzte Atlas-Änderung zurücknehmen bzw. wiederherstellen und die Liste
/// „Atlas-Änderungen“ (#721) gehen an TAtlasIdeUndo.
/// Einträge der Module (#1455, etwa Notizen und Lesezeichen) baut
/// TAtlasMenuModuleItems (Atlas.IDE.Base.Commands.Hosting.MenuModules) bei jedem Öffnen aus
/// IAtlasMenuSource; Untermenüs nach Section, Trennlinien aus „-“, ein Untermenü
/// ohne sichtbaren Eintrag fehlt. Einträge der Module unter Ansicht › Atlas
/// (TAtlasMenuPlace.ViewMenu, etwa „Atlas-Abfrage“ der Suche) baut es beim Öffnen
/// dort. Was die übrigen Einträge ausführen, steht in TAtlasMenuActions
/// (Atlas.IDE.Base.Shell.MenuActions); die Editorbefehle führt IAtlasEditorMenu
/// aus der Registry aus (Atlas.IDE.Base.Foundation.EditorMenu, #2935).
/// „Gliederung …“ (#537) öffnet das Gliederungsfenster über IAtlasEditorMenu;
/// sichtbar nur bei outline.enabled.
/// Das Atlas-Symbol (#751) steht am Menü und an den Einträgen für Einstellungen
/// und Optionen; UpdateImage wählt nach einem Themenwechsel die passende Variante.
/// Die Einträge der Willkommensseite (#753, „Atlas-Start“ auch unter Ansicht ›
/// Atlas) stellt das Modul atlas.welcome über IAtlasMenuSource (#1455).
/// Befehle mit einer Kennung der Befehlspalette melden sich bei den
/// Tastenkürzel-Tipps (#600) als Aufruf per Menü (TAtlasIdeShortcutTips.Invoked).
/// „Atlas-Prüfung“ (#909) öffnet das Fenster der Befunde, auch unter Ansicht ›
/// Atlas › Prüfung; sichtbar nur bei problems.window.
/// Ansicht › Atlas (commands.viewMenu.windows) sammelt alle andockbaren
/// Atlas-Fenster: von Base Prüfung, Ergebnisse, Gliederung und Atlas-Server,
/// dazu die Fenster der Module (TAtlasMenuPlace.ViewMenu), in Untermenüs nach
/// ihrer Section (etwa Debuggen, Designer).
/// „Architekturübersicht“ (#1118) öffnet das Fenster „Atlas-Architektur“, auch
/// unter Ansicht › Atlas › Architektur; sichtbar nur bei architecture.enabled.
/// Unter Navigation die Abschnittssprünge, der Rücksprung und „Methode suchen“
/// der Editorleiste (#1101); sie arbeiten auch ohne die Leiste.
/// Einträge der Module (#1455): Jedes Modul nennt sie über IAtlasMenuSource
/// (Befehl oder eigener Eintrag, Untermenü; etwa „Compiler-Schalter“ und das
/// Untermenü „Aufgaben“ des Moduls Build); RootClick baut sie bei jedem Öffnen neu auf, so
/// kommen und gehen sie mit ihrem Modul.
/// Aufbau: häufige Befehle direkt (Umbenennen, Code-Aktionen, Formatieren,
/// Symbolsuche, Atlas-Prüfung), dann das Untermenü Code (Erzeugen,
/// Methodenreihenfolge), dann die Untermenüs der Module nach ihrer Section
/// (etwa Debuggen, Haltepunkte, Designer, Tests; Debuggen und Haltepunkte nur
/// mit offenem Projekt, commands.atlasMenu.contextual), dann die Untermenüs von
/// Base (Navigation, Suchen, Kopieren, Änderungen, Anzeige mit den Schaltern,
/// Index, Hilfe und Diagnose), am Ende Einstellungen und Optionen.</remarks>
unit Atlas.IDE.Base.Shell.MainMenu;

interface

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Vcl.Menus,
  Vcl.ExtCtrls,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Commands.Hosting.MenuModules;

type
{$SCOPEDENUMS ON}
  TAtlasToggle = (Enabled, HoverTooltip, PairColors, PairGuides, PairOwners, Problems, InactiveDim, InlayHints);
  /// <summary>Feste Einträge unter Ansicht › Atlas.</summary>
  TAtlasViewItem = (Problems, Outline, Server, Counterpart);
{$SCOPEDENUMS OFF}

  /// <summary>Aufbau des Atlas-Menüs: die Einträge, deren Sichtbarkeit von Einstellungen abhängt, und die Rückrufe
  /// der Komposition. Die Klicks behandelt TAtlasMainMenu.</summary>
  TAtlasMainMenuItems = class
  private
    FRoot: TMenuItem;
    /// <summary>Ziel von AddItem: das Atlas-Menü oder das zuletzt angelegte Untermenü.</summary>
    FParent: TMenuItem;
    FToggles: array[TAtlasToggle] of TMenuItem;
    FEnableAll: TMenuItem;
    FImageItems: TArray<TMenuItem>;
    FOnRename: TProc;
    FOnBugReport: TProc;
    FOnSetup: TProc;
    FOnKeyMap: TProc;
    FOnServerStatus: TProc;
    FKeyMapItem: TMenuItem;
    /// <summary>„Prozesse am Projekt…“ (#62), sichtbar nach diagnostics.processes.</summary>
    FProcessesItem: TMenuItem;
    FPackageLoadsItem: TMenuItem;
    /// <summary>„Atlas-Server: Speicher und Laufzeiten“ (#1356), sichtbar nach server.statusWindow.</summary>
    FServerStatusItem: TMenuItem;
    FCallDiagramItem: TMenuItem;
    /// <summary>„Erzeugen…“ (#719), sichtbar nach keys.generateMenu.</summary>
    FGenerateItem: TMenuItem;
    /// <summary>„Formatieren“ (#43), nur mit editor.format.</summary>
    FFormatItem: TMenuItem;
    /// <summary>„implementation wie Klasse ordnen“ (#660), nur mit editor.methodPlacement.</summary>
    FMethodOrderItem: TMenuItem;
    /// <summary>Untermenü Code mit Erzeugen und Methodenreihenfolge; fehlt, wenn beide aus sind.</summary>
    FCodeGroup: TMenuItem;
    /// <summary>„Alle Regionen zu-/aufklappen“ (#1814), nur mit editor.regionFolds nicht off; dahinter „Block
    /// einklappen“, „Große Blöcke einklappen“, „Blöcke aufklappen“ (#2795), nur mit editor.blockFolds.</summary>
    FRegionItems: TArray<TMenuItem>;
    /// <summary>„Gliederung …“ (#537), sichtbar nach outline.enabled.</summary>
    FOutlineItem: TMenuItem;
    /// <summary>„Atlas-Prüfung“ (#909) im Atlas-Menü und unter Ansicht › Atlas.</summary>
    FProblemsItem: TMenuItem;
    /// <summary>Einträge der Module (#1455, IAtlasMenuSource) im Atlas-Menü und unter Ansicht › Atlas.</summary>
    FModules: TAtlasMenuModuleItems;
    /// <summary>„Woher/Wohin kommt der Wert?“ (#690), sichtbar nach navigation.dataFlow.</summary>
    FDataFlowItems: TArray<TMenuItem>;
    /// <summary>Ansicht › Atlas mit den andockbaren Fenstern: „Prüfung“ (#909), Ergebnisse, Gliederung,
    /// Atlas-Server und die Fenster der Module; nur mit commands.viewMenu.windows.</summary>
    FViewAtlas: TMenuItem;
    /// <summary>Feste Einträge unter Ansicht › Atlas; „Gegenstück neben dem Editor“ (#2564) sichtbar nach
    /// peek.enabled, Haken nach dem vordersten Editorfenster.</summary>
    FViews: array[TAtlasViewItem] of TMenuItem;
    /// <summary>„Auswirkungen anzeigen“ (#1120), sichtbar nach navigation.impact.</summary>
    FImpactItem: TMenuItem;
  protected
    /// <summary>Eintrag mit dem Text zu AText unter dem aktuellen Ziel (Atlas-Menü oder letztes Untermenü)
    /// anlegen.</summary>
    function AddItem(AText: TAtlasTextId; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem; overload;
    /// <summary>Eintrag ACaption unter dem aktuellen Ziel anlegen; scheitert der Klick, steht das sofort in der
    /// Meldungsansicht.</summary>
    function AddItem(const ACaption: string; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem; overload;
    /// <summary>Untermenü im Atlas-Menü; folgende AddItem landen darin.</summary>
    function AddGroup(AText: TAtlasTextId): TMenuItem; overload;
    /// <summary>Untermenü ACaption im Atlas-Menü anlegen; folgende AddItem landen darin.</summary>
    function AddGroup(const ACaption: string): TMenuItem; overload;
    /// <summary>„Alle Regionen zu-/aufklappen“ (#1814), Blöcke falten (#2795), Methodenreihenfolge (#660) und
    /// Gliederung (#537) nach den Editorbefehlen ein- oder ausblenden.</summary>
    procedure UpdateRegionItems;
  public
    /// <summary>„Symbol umbenennen…“ (#397).</summary>
    property OnRename: TProc read FOnRename write FOnRename;
    /// <summary>„Fehlerbericht erstellen…“ (#108).</summary>
    property OnBugReport: TProc read FOnBugReport write FOnBugReport;
    /// <summary>Fenster „Atlas-Server“ (#1356).</summary>
    property OnServerStatus: TProc read FOnServerStatus write FOnServerStatus;
    /// <summary>„Einrichtung prüfen…“ (#625).</summary>
    property OnSetup: TProc read FOnSetup write FOnSetup;
    /// <summary>„Tastenkürzel-Übersicht…“ (#520).</summary>
    property OnKeyMap: TProc read FOnKeyMap write FOnKeyMap;
    /// <summary>Eintrag „Tastenkürzel-Übersicht…“ nach keys.overview ein- oder ausblenden.</summary>
    procedure UpdateKeyMap;
    /// <summary>Atlas-Symbol (#751) für das aktive Thema an Menü und Einstellungseinträgen.</summary>
    procedure UpdateImage;
  end;

  TAtlasMainMenu = class(TAtlasMainMenuItems)
  private
    FTimer: TTimer;
    FProgress: TFunc<string>;
    FCommand: TProc<string, TProc<TJSONValue>>;
    FMessage: TProc<string>;
    FShownProgress: string;
    /// <summary>Häufige Befehle direkt im Atlas-Menü.</summary>
    procedure AddTopItems;
    /// <summary>Untermenü Navigation mit den Editorbefehlen, Gliederung und den Einträgen zum Falten anlegen.</summary>
    procedure AddNavigationGroup;
    /// <summary>Untermenüs Suchen, Kopieren und Änderungen.</summary>
    procedure AddSearchGroups;
    /// <summary>Untermenüs Anzeige (Schalter), Index sowie Hilfe und Diagnose.</summary>
    procedure AddSettingsGroups;
    /// <summary>Projekt-Einstellungen, Optionen und „Alles wieder einschalten“ am Ende des Menüs.</summary>
    procedure AddSettingsItems;
    /// <summary>Atlas-Menü hinter „Tools“ einhängen, Ansicht › Atlas unter „Ansicht“.</summary>
    procedure InsertIntoIde(AMainMenu: TMainMenu);
    /// <summary>Ansicht › Atlas mit den Fenstern von Base unter AViews anlegen.</summary>
    procedure AddViewMenu(AViews: TMenuItem);
    /// <summary>Eintrag unter Ansicht › Atlas.</summary>
    function AddViewItem(const ACaption: string; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem;
    /// <summary>„Symbol umbenennen…“ (#397): zählt für die Tastenkürzel-Tipps und ruft OnRename gesichert
    /// auf.</summary>
    procedure RenameClick(Sender: TObject);
    /// <summary>Eintrag des Ergebnisfensters (#400) nach dem Tag ausführen.</summary>
    procedure ResultsClick(Sender: TObject);
    /// <summary>Editorbefehl nach dem Tag über das Modul mit IAtlasEditorMenu ausführen; bei jedem Klick neu gesucht
    /// (#2935).</summary>
    procedure EditorClick(Sender: TObject);
    /// <summary>Eintrag der Atlas-Änderungen (#721) nach dem Tag ausführen.</summary>
    procedure UndoClick(Sender: TObject);
    /// <summary>Fenster „Atlas-Prüfung“ (#909) zeigen; zählt für die Tastenkürzel-Tipps.</summary>
    procedure ProblemsClick(Sender: TObject);
    /// <summary>Beim Öffnen von Ansicht › Atlas die Sichtbarkeit der Einträge von Base und der Module
    /// abgleichen.</summary>
    procedure ViewAtlasClick(Sender: TObject);
    /// <summary>Alle abgeschalteten Features wieder einschalten; bewusst nicht über die Sicherung des Menüs.</summary>
    procedure EnableAllClick(Sender: TObject);
    /// <summary>Fortschritt des Servers im Titel des Atlas-Menüs zeigen; ohne laufenden Vorgang seltener
    /// nachsehen.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Stand des Index (atlas.server.status) im Hintergrund abfragen und in die Meldungsansicht schreiben
    /// (#874).</summary>
    procedure IndexStatusClick(Sender: TObject);
    /// <summary>Index neu aufbauen lassen (atlas.server.rebuildIndex) und das Ergebnis melden.</summary>
    procedure IndexRebuildClick(Sender: TObject);
    /// <summary>Diagnosedaten exportieren; Meldungen gehen in die Meldungsansicht.</summary>
    procedure DiagnosticExportClick(Sender: TObject);
    /// <summary>„Prozesse am Projekt…“ (#62) zeigen.</summary>
    procedure ProcessesClick(Sender: TObject);
    /// <summary>„Ladezeit der Packages…“ (#516) mit den Werten des letzten Starts zeigen.</summary>
    procedure PackageLoadsClick(Sender: TObject);
    /// <summary>„Fehlerbericht erstellen…“ (#108): zählt für die Tastenkürzel-Tipps und ruft OnBugReport gesichert
    /// auf.</summary>
    procedure BugReportClick(Sender: TObject);
    /// <summary>Fenster „Atlas-Server“ (#1356) über OnServerStatus zeigen; nichts ohne Rückruf.</summary>
    procedure ServerStatusClick(Sender: TObject);
    /// <summary>Gegenstück neben dem Editor (#2564) ein- oder ausschalten; zählt für die Tastenkürzel-Tipps.</summary>
    procedure CounterpartClick(Sender: TObject);
    /// <summary>„Einrichtung prüfen…“ (#625): zählt für die Tastenkürzel-Tipps und ruft OnSetup gesichert
    /// auf.</summary>
    procedure SetupClick(Sender: TObject);
    /// <summary>„Tastenkürzel-Übersicht…“ (#520): zählt für die Tastenkürzel-Tipps und ruft OnKeyMap gesichert
    /// auf.</summary>
    procedure KeyMapClick(Sender: TObject);
    /// <summary>Beim Öffnen des Atlas-Menüs Symbol, Einträge der Module, Haken der Schnellschalter und „Alles wieder
    /// einschalten“ abgleichen.</summary>
    procedure RootClick(Sender: TObject);
    /// <summary>Schnellschalter (#604) nach dem Tag umschalten; speichert wie die Optionsseite und zeichnet
    /// neu.</summary>
    procedure ToggleClick(Sender: TObject);
    /// <summary>Projekt-Einstellungen (atlas.json) öffnen.</summary>
    procedure ProjectClick(Sender: TObject);
    /// <summary>Seite Atlas unter Tools › Optionen öffnen.</summary>
    procedure OptionsClick(Sender: TObject);
  public
    /// <summary>AProgress: Fortschritt des Servers; ACommand: Serverbefehl im Hintergrund ausführen, das Ergebnis
    /// (nil ohne Server oder bei Fehler) kommt im Hauptthread (#874); AMessage: Zeile in die Meldungsansicht.</summary>
    constructor Create(const AProgress: TFunc<string>; const ACommand: TProc<string, TProc<TJSONValue>>;
      const AMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Name der Einstellung eines Schalters (Schlüssel im Katalog der Schnellschalter, #604).</summary>
    class function ToggleKey(AToggle: TAtlasToggle): string; static;
  end;

implementation

uses
  Atlas.IDE.Base.Commands.Hosting.Texts,
  Atlas.Vcl.Controls.Menus,
  Atlas.Plugin.Diagnostics.Guard,
  ToolsAPI,
  Atlas.IDE.Base.Settings.Hosting.Project,
  Atlas.Plugin.Settings.QuickToggles,
  Atlas.IDE.Base.Settings.Hosting.QuickToggles,
  Atlas.IDE.Base.Platform.Diagnostics.Export,
  Atlas.IDE.Base.Platform.Results.Impact,
  Atlas.IDE.Base.Platform.Problems.Service,
  Atlas.IDE.Base.Peek.Hosting.CounterpartBars,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.EditorMenu,
  Atlas.IDE.Base.Commands.Hosting.KeyMap,
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Shell.MenuActions,
  Atlas.ToolsApi.Theme.Symbol,
  Atlas.IDE.Base.Core.Settings,
  Atlas.Plugin.Setup.Checklist,
  Atlas.Plugin.Lsp.Progress;

const
  /// <summary>Takt des Fortschritts im Menütitel, solange ein Vorgang läuft.</summary>
  cProgressMs = 500;
  /// <summary>Takt ohne laufenden Vorgang (Willkommensseite, Server ruht).</summary>
  cIdleProgressMs = 2000;
  // Name des Menüs „Tools“ in der IDE; Atlas steht dahinter, sonst am Ende.
  cToolsMenu = 'ToolsMenu';
  // Menü „Ansicht“ der IDE; dort steht das Untermenü „Atlas“ (#909, #1455).
  cViewsMenu = 'ViewsMenu';
  /// <summary>Befehl „Ergebnisfenster“ in TAtlasMenuActions.RunResults.</summary>
  cResultsWindowTag = 7;
  cToggleTexts: array[TAtlasToggle] of TAtlasTextId = (TAtlasTextId.MenuToggleEnabled, TAtlasTextId.MenuToggleHover,
    TAtlasTextId.MenuTogglePairs, TAtlasTextId.MenuToggleGuides, TAtlasTextId.MenuToggleOwners,
    TAtlasTextId.MenuToggleProblems, TAtlasTextId.MenuToggleInactive, TAtlasTextId.MenuToggleInlayHints);
  cToggleKeys: array[TAtlasToggle] of string = ('Enabled', 'HoverTooltip', 'PairColors', 'PairGuides', 'PairOwners',
    'Problems', 'InactiveDim', 'InlayHints');

/// <summary>Namen der von der Sicherung abgeschalteten Funktionen und Quellen (#493), mit Komma getrennt.</summary>
function DisabledNames: string;
var
  mFeature: TAtlasFeature;
  mName: string;
  mNames: TArray<string>;
begin
  mNames := nil;
  for mFeature in TAtlasGuard.DisabledSet do
  begin
    mNames := mNames + [TAtlasGuard.FeatureName(mFeature)];
  end;
  // Auch einzeln abgeschaltete Quellen (#493).
  for mName in TAtlasGuard.DisabledProviders do
  begin
    mNames := mNames + [mName];
  end;
  Result := string.Join(', ', mNames);
end;

/// <summary>AItem zeigen oder verbergen; ohne Eintrag (nil) nichts.</summary>
procedure ShowItem(AItem: TMenuItem; AVisible: Boolean);
begin
  if AItem <> nil then
  begin
    AItem.Visible := AVisible;
  end;
end;

{ TAtlasMainMenuItems }

function TAtlasMainMenuItems.AddItem(AText: TAtlasTextId; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := AddItem(TAtlasStrings.Text(AText), ATag, AOnClick);
end;

function TAtlasMainMenuItems.AddItem(const ACaption: string; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem;
begin
  // Als Befehl des Benutzers: Scheitert er, steht das sofort in der Meldungsansicht.
  Result := TAtlasMenus.Add(FRoot, FParent, ACaption, ATag, AOnClick);
end;

function TAtlasMainMenuItems.AddGroup(AText: TAtlasTextId): TMenuItem;
begin
  Result := AddGroup(TAtlasStrings.Text(AText));
end;

function TAtlasMainMenuItems.AddGroup(const ACaption: string): TMenuItem;
begin
  Result := TMenuItem.Create(FRoot);
  Result.Caption := ACaption;
  FRoot.Add(Result);
  FParent := Result;
end;

procedure TAtlasMainMenuItems.UpdateRegionItems;
var
  mItem: TMenuItem;
  mMenu: IAtlasEditorMenu;
  mKnown: Boolean;
begin
  // Regionen zu-/aufklappen (#1814) nach editor.regionFolds, große Blöcke ein-/aufklappen (#2795) nach
  // editor.blockFolds; Text und Schalter gehören den Editorbefehlen (#2935), ohne sie fehlen die Einträge.
  mKnown := TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorMenu, mMenu);
  for mItem in FRegionItems do
  begin
    mItem.Visible := mKnown and mMenu.Shown(TAtlasEditorMenuCommand(mItem.Tag));
    if mItem.Visible then
    begin
      mItem.Caption := mMenu.Caption(TAtlasEditorMenuCommand(mItem.Tag));
    end;
  end;
  ShowItem(FMethodOrderItem, mKnown and mMenu.Shown(TAtlasEditorMenuCommand.MethodOrder));
  // Gliederung (#537) nach outline.enabled; das Fenster gehört den Editorbefehlen.
  ShowItem(FOutlineItem, mKnown and mMenu.Shown(TAtlasEditorMenuCommand.Outline));
  ShowItem(FViews[TAtlasViewItem.Outline], mKnown and mMenu.Shown(TAtlasEditorMenuCommand.Outline));
end;

procedure TAtlasMainMenuItems.UpdateKeyMap;
var
  mItem: TMenuItem;
begin
  ShowItem(FKeyMapItem, TAtlasIdeSettings.Current.KeyOverview);
  // Prozesse am Projekt (#62) nach diagnostics.processes.
  ShowItem(FProcessesItem, TAtlasIdeSettings.Current.DiagnosticsProcesses);
  // Ladezeit der Packages (#516) nach diagnostics.packageLoadTimes.
  ShowItem(FPackageLoadsItem, TAtlasIdeSettings.Current.DiagnosticsPackageLoadTimes);
  // Fenster „Atlas-Server“ (#1356) nach server.statusWindow.
  ShowItem(FServerStatusItem, TAtlasIdeSettings.Current.ServerStatusWindow and Assigned(FOnServerStatus));
  // Aufrufdiagramm (#1122) nach callHierarchy.diagram.
  ShowItem(FCallDiagramItem, TAtlasIdeSettings.Current.CallHierarchyDiagram);
  // Erzeugen-Menü (#719) nach keys.generateMenu.
  ShowItem(FGenerateItem, TAtlasIdeSettings.Current.GenerateMenu);
  // Formatieren (#43) nach editor.format.
  ShowItem(FFormatItem, TAtlasIdeSettings.Current.FormatCode);
  // Methodenreihenfolge (#660) nach editor.methodPlacement.
  UpdateRegionItems;
  if (FCodeGroup <> nil) and (FGenerateItem <> nil) and (FMethodOrderItem <> nil) then
  begin
    FCodeGroup.Visible := FGenerateItem.Visible or FMethodOrderItem.Visible;
  end;
  // Atlas-Prüfung (#909) nach problems.window.
  ShowItem(FProblemsItem, TAtlasIdeProblems.Enabled);
  ShowItem(FViews[TAtlasViewItem.Problems], TAtlasIdeProblems.Enabled);
  ShowItem(FViews[TAtlasViewItem.Server], TAtlasIdeSettings.Current.ServerStatusWindow and Assigned(FOnServerStatus));
  // Gegenstück (#2564) nach peek.enabled; der Haken zeigt das vorderste Editorfenster.
  ShowItem(FViews[TAtlasViewItem.Counterpart], TAtlasIdeSettings.Current.Peek);
  if FViews[TAtlasViewItem.Counterpart] <> nil then
  begin
    FViews[TAtlasViewItem.Counterpart].Checked := TAtlasIdeCounterpart.Shown;
  end;
  // Ansicht › Atlas (commands.viewMenu.windows); die Ergebnisse stehen immer darin.
  ShowItem(FViewAtlas, TAtlasIdeSettings.Current.AtlasViewMenu);
  // Auswirkungen anzeigen (#1120) nach navigation.impact.
  ShowItem(FImpactItem, TAtlasIdeImpact.Enabled);
  // Datenfluss (#690) nach navigation.dataFlow.
  for mItem in FDataFlowItems do
  begin
    mItem.Visible := TAtlasIdeSettings.Current.DataFlow;
  end;
end;

procedure TAtlasMainMenuItems.UpdateImage;
var
  mItem: TMenuItem;
  mImage: Integer;
begin
  mImage := TAtlasIdeSymbol.MenuImage;
  for mItem in FImageItems do
  begin
    mItem.ImageIndex := mImage;
  end;
end;

{ TAtlasMainMenu }

constructor TAtlasMainMenu.Create(const AProgress: TFunc<string>; const ACommand: TProc<string, TProc<TJSONValue>>;
  const AMessage: TProc<string>);
var
  mServices: INTAServices;
begin
  inherited Create;
  FProgress := AProgress;
  FCommand := ACommand;
  FMessage := AMessage;
  if not Supports(BorlandIDEServices, INTAServices, mServices) or (mServices.MainMenu = nil) then
  begin
    Exit;
  end;
  FRoot := TMenuItem.Create(nil);
  FRoot.Name := 'AtlasMainMenu';
  FRoot.Caption := TAtlasStrings.Text(TAtlasTextId.MenuAtlas);
  FRoot.OnClick := RootClick;
  // Häufige Befehle direkt, der Rest in Untermenüs (sonst scrollt das Menü).
  FParent := FRoot;
  AddTopItems;
  AddNavigationGroup;
  AddSearchGroups;
  AddSettingsGroups;
  AddSettingsItems;
  InsertIntoIde(mServices.MainMenu);
  UpdateKeyMap;
  UpdateImage;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cProgressMs;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasMainMenu.Destroy;
begin
  FreeAndNil(FTimer);
  FImageItems := nil;
  FreeAndNil(FModules);
  // Freigeben nimmt den Eintrag auch aus dem Hauptmenü.
  FreeAndNil(FRoot);
  inherited;
end;

procedure TAtlasMainMenu.AddTopItems;
var
  mAnchor: TMenuItem;
begin
  AddItem(TAtlasTextId.RenameMenu, 0, RenameClick);
  // Editorbefehle (#399) und Ergebnisfenster (#400); Tag wählt den Befehl in EditorClick bzw. ResultsClick.
  AddItem(TAtlasTextId.EditorActions, Ord(TAtlasEditorMenuCommand.CodeActions), EditorClick);
  // Formatieren (#43).
  FFormatItem := AddItem(TAtlasTextId.FormatCodeCommand, Ord(TAtlasEditorMenuCommand.Format), EditorClick);
  AddItem(TAtlasTextId.MenuSymbolSearch, TAtlasMenuActions.cResultsSymbolSearch, ResultsClick);
  FProblemsItem := AddItem(TAtlasTextId.ProblemsWindowCaption, 0, ProblemsClick);
  // Untermenü Code: Erzeugen-Menü (#719), Methodenrümpfe wie die Klasse ordnen (#660).
  FCodeGroup := AddGroup(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.MenuGroupCode));
  FGenerateItem := AddItem(TAtlasTextId.GenerateMenuCommand, Ord(TAtlasEditorMenuCommand.Generate), EditorClick);
  FMethodOrderItem := AddItem(TAtlasTextId.MethodOrderCommand, Ord(TAtlasEditorMenuCommand.MethodOrder), EditorClick);
  FParent := FRoot;
  // Einträge der Module (#1455) in ihren Untermenüs (Section), z. B. Debuggen, Haltepunkte, Designer, Tests.
  mAnchor := AddItem('', 0, nil);
  mAnchor.Visible := False;
  FModules := TAtlasMenuModuleItems.Create(FRoot, mAnchor);
  FRoot.Add(NewLine);
end;

procedure TAtlasMainMenu.AddNavigationGroup;
var
  mCommand: TAtlasEditorMenuCommand;
begin
  AddGroup(TAtlasTextId.MenuGroupNavigation);
  AddItem(TAtlasTextId.EditorTypeDefinition, Ord(TAtlasEditorMenuCommand.TypeDefinition), EditorClick);
  AddItem(TAtlasTextId.EditorMethodToggle, Ord(TAtlasEditorMenuCommand.MethodToggle), EditorClick);
  AddItem(TAtlasTextId.EditorTestUnit, Ord(TAtlasEditorMenuCommand.TestUnit), EditorClick);
  AddItem(TAtlasTextId.GotoInterfaceCommand, Ord(TAtlasEditorMenuCommand.GotoInterface), EditorClick);
  AddItem(TAtlasTextId.GotoImplementationCommand, Ord(TAtlasEditorMenuCommand.GotoImplementation), EditorClick);
  AddItem(TAtlasTextId.GotoUsesCommand, Ord(TAtlasEditorMenuCommand.GotoUses), EditorClick);
  AddItem(TAtlasTextId.GotoInitializationCommand, Ord(TAtlasEditorMenuCommand.GotoInitialization), EditorClick);
  AddItem(TAtlasTextId.ReturnFromSectionCommand, Ord(TAtlasEditorMenuCommand.ReturnFromSection), EditorClick);
  AddItem(TAtlasTextId.FindMethodCommand, Ord(TAtlasEditorMenuCommand.FindMethod), EditorClick);
  AddItem(TAtlasTextId.EditorExpand, Ord(TAtlasEditorMenuCommand.ExpandSelection), EditorClick);
  AddItem(TAtlasTextId.EditorShrink, Ord(TAtlasEditorMenuCommand.ShrinkSelection), EditorClick);
  FOutlineItem := AddItem(TAtlasTextId.OutlineCommand, Ord(TAtlasEditorMenuCommand.Outline), EditorClick);
  // Regionen zu-/aufklappen (#1814), große Blöcke ein-/aufklappen (#2795); die Texte nennen die Editorbefehle
  // (UpdateRegionItems).
  FRegionItems := nil;
  for mCommand := TAtlasEditorMenuCommand.CollapseRegions to TAtlasEditorMenuCommand.UnfoldBlocks do
  begin
    FRegionItems := FRegionItems + [AddItem('', Ord(mCommand), EditorClick)];
  end;
end;

procedure TAtlasMainMenu.AddSearchGroups;
begin
  AddGroup(TAtlasTextId.MenuGroupSearch);
  AddItem(TAtlasTextId.MenuReferences, TAtlasMenuActions.cResultsReferences, ResultsClick);
  AddItem(TAtlasTextId.MenuImplementations, TAtlasMenuActions.cResultsImplementations, ResultsClick);
  AddItem(TAtlasTextId.MenuIncoming, TAtlasMenuActions.cResultsIncoming, ResultsClick);
  AddItem(TAtlasTextId.MenuOutgoing, TAtlasMenuActions.cResultsOutgoing, ResultsClick);
  // Aufrufdiagramm (#1122) nach callHierarchy.diagram.
  FCallDiagramItem := AddItem(TAtlasTextId.CallDiagramCommand, TAtlasMenuActions.cResultsCallDiagram, ResultsClick);
  AddItem(TAtlasTextId.MenuSupertypes, TAtlasMenuActions.cResultsSupertypes, ResultsClick);
  AddItem(TAtlasTextId.MenuSubtypes, TAtlasMenuActions.cResultsSubtypes, ResultsClick);
  FImpactItem := AddItem(TAtlasTextId.ImpactCommand, TAtlasMenuActions.cResultsImpact, ResultsClick);
  // Datenfluss (#690).
  FDataFlowItems := [AddItem(TAtlasTextId.MenuDataFlowSources, TAtlasMenuActions.cResultsDataFlowSources, ResultsClick),
    AddItem(TAtlasTextId.MenuDataFlowTargets, TAtlasMenuActions.cResultsDataFlowTargets, ResultsClick)];
  FParent.Add(NewLine);
  AddItem(TAtlasTextId.MenuResultsWindow, cResultsWindowTag, ResultsClick);
  AddGroup(TAtlasTextId.MenuGroupCopy);
  AddItem(TAtlasTextId.EditorCopyQualified, Ord(TAtlasEditorMenuCommand.CopyQualified), EditorClick);
  AddItem(TAtlasTextId.EditorCopyQualifiedParams, Ord(TAtlasEditorMenuCommand.CopyQualifiedParams), EditorClick);
  // Atlas-Änderungen über mehrere Dateien (#721); Tag wählt den Befehl in UndoClick.
  AddGroup(TAtlasTextId.MenuGroupChanges);
  AddItem(TAtlasTextId.UndoMenu, 0, UndoClick);
  AddItem(TAtlasTextId.RedoMenu, 1, UndoClick);
  AddItem(TAtlasTextId.UndoListMenu, 2, UndoClick);
end;

procedure TAtlasMainMenu.AddSettingsGroups;
var
  mToggle: TAtlasToggle;
begin
  // Schalter; Tag wählt den Befehl in ToggleClick.
  AddGroup(TAtlasTextId.MenuGroupView);
  for mToggle := Low(TAtlasToggle) to High(TAtlasToggle) do
  begin
    FToggles[mToggle] := AddItem(cToggleTexts[mToggle], Ord(mToggle), ToggleClick);
  end;
  AddGroup(TAtlasTextId.MenuGroupIndex);
  AddItem(TAtlasTextId.MenuIndexStatus, 0, IndexStatusClick);
  AddItem(TAtlasTextId.MenuIndexRebuild, 0, IndexRebuildClick);
  AddGroup(TAtlasTextId.MenuGroupHelp);
  FKeyMapItem := AddItem(TAtlasTextId.KeyMapMenu, 0, KeyMapClick);
  AddItem(TAtlasTextId.SetupMenu, 0, SetupClick);
  AddItem(TAtlasTextId.DiagExportMenu, 0, DiagnosticExportClick);
  FProcessesItem := AddItem(TAtlasTextId.ProcessesMenu, 0, ProcessesClick);
  FPackageLoadsItem := AddItem(TAtlasTextId.PackageLoadsMenu, 0, PackageLoadsClick);
  FServerStatusItem := AddItem(TAtlasTextId.ServerWindowCommand, 0, ServerStatusClick);
  AddItem(TAtlasTextId.BugReportMenu, 0, BugReportClick);
end;

procedure TAtlasMainMenu.AddSettingsItems;
var
  mItem: TMenuItem;
begin
  FRoot.Add(NewLine);
  mItem := TAtlasMenus.Add(FRoot, FRoot, TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ProjectSettingsMenu), 0,
    ProjectClick);
  FImageItems := [FRoot, mItem];
  // Globale Einstellungen stehen nur unter Tools › Optionen › Atlas, kein eigener Menüpunkt mehr.
  mItem := TAtlasMenus.Add(FRoot, FRoot, TAtlasCommandsStrings.Text(TAtlasCommandsTextId.MenuOptions), 0,
    OptionsClick);
  FImageItems := FImageItems + [mItem];
  // Nur sichtbar, wenn die Sicherung etwas abgeschaltet hat (#493).
  FEnableAll := TMenuItem.Create(FRoot);
  FEnableAll.OnClick := EnableAllClick;
  FEnableAll.Visible := False;
  FRoot.Add(FEnableAll);
end;

procedure TAtlasMainMenu.InsertIntoIde(AMainMenu: TMainMenu);
var
  mIndex, mPosition: Integer;
begin
  mPosition := AMainMenu.Items.Count;
  for mIndex := 0 to AMainMenu.Items.Count - 1 do
  begin
    if SameText(AMainMenu.Items[mIndex].Name, cToolsMenu) then
    begin
      mPosition := mIndex + 1;
    end;
  end;
  AMainMenu.Items.Insert(mPosition, FRoot);
  for mIndex := 0 to AMainMenu.Items.Count - 1 do
  begin
    if SameText(AMainMenu.Items[mIndex].Name, cViewsMenu) then
    begin
      AddViewMenu(AMainMenu.Items[mIndex]);
      Break;
    end;
  end;
end;

function TAtlasMainMenu.AddViewItem(const ACaption: string; ATag: Integer; AOnClick: TNotifyEvent): TMenuItem;
begin
  Result := TAtlasMenus.Add(FViewAtlas, FViewAtlas, ACaption, ATag, AOnClick);
end;

procedure TAtlasMainMenu.AddViewMenu(AViews: TMenuItem);
begin
  // Gehört dem Atlas-Menü, damit es mit ihm freigegeben wird; Freigeben nimmt es aus „Ansicht“.
  FViewAtlas := TMenuItem.Create(FRoot);
  FViewAtlas.Caption := TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ProblemsViewMenuAtlas);
  // Fenster von Base: Prüfung (#909), Ergebnisse (#400), Gliederung (#537), Atlas-Server (#1356).
  FViews[TAtlasViewItem.Problems] := AddViewItem(
    TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ProblemsViewMenuWindow), 0,
    ProblemsClick);
  AddViewItem(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ViewMenuResults), cResultsWindowTag, ResultsClick);
  FViews[TAtlasViewItem.Outline] := AddViewItem(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ViewMenuOutline),
    Ord(TAtlasEditorMenuCommand.Outline), EditorClick);
  FViews[TAtlasViewItem.Server] := AddViewItem(TAtlasCommandsStrings.Text(TAtlasCommandsTextId.ViewMenuServer), 0,
    ServerStatusClick);
  // Gegenstück neben dem Editor (#2564): Schalter für das vorderste Editorfenster.
  FViews[TAtlasViewItem.Counterpart] := AddViewItem(TAtlasStrings.Text(TAtlasTextId.CounterpartViewCommand), 0,
    CounterpartClick);
  // Fenster der Module (#1455) kommen beim Öffnen dazu, in ihren Untermenüs (etwa Debuggen, Designer).
  FViewAtlas.OnClick := ViewAtlasClick;
  FModules.ViewAtlas := FViewAtlas;
  AViews.Add(FViewAtlas);
end;

procedure TAtlasMainMenu.RenameClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked('Atlas.Rename');
  if Assigned(FOnRename) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Menu,
      procedure
      begin
        FOnRename();
      end);
  end;
end;

procedure TAtlasMainMenu.ResultsClick(Sender: TObject);
begin
  TAtlasMenuActions.RunResults(TMenuItem(Sender).Tag);
end;

procedure TAtlasMainMenu.EditorClick(Sender: TObject);
var
  mMenu: IAtlasEditorMenu;
begin
  // Bei jedem Klick neu gesucht: Ein abgemeldetes Modul erreicht der Eintrag nicht mehr (#2935).
  if TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasEditorMenu, mMenu) then
  begin
    mMenu.Run(TAtlasEditorMenuCommand(TMenuItem(Sender).Tag));
  end;
end;

procedure TAtlasMainMenu.UndoClick(Sender: TObject);
begin
  TAtlasMenuActions.RunUndo(TMenuItem(Sender).Tag);
end;

procedure TAtlasMainMenu.ProblemsClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked('Atlas.ProblemsWindow');
  TAtlasGuard.Run(TAtlasFeature.Problems,
    procedure
    begin
      TAtlasIdeProblems.ShowWindow;
    end);
end;

procedure TAtlasMainMenu.ViewAtlasClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      // Sichtbarkeit der Fenster von Base nach den aktuellen Einstellungen, dann die der Module.
      UpdateKeyMap;
      FModules.UpdateView;
    end);
end;

procedure TAtlasMainMenu.EnableAllClick(Sender: TObject);
begin
  // Nicht über Run(Menu): Auch ein abgeschaltetes Menü-Feature soll sich wieder einschalten lassen.
  try
    TAtlasGuard.EnableAll;
  except
    on E: Exception do
      TAtlasGuard.Log('Enable all features: ' + TAtlasGuard.ErrorText(E));
  end;
end;

procedure TAtlasMainMenu.TimerTick(Sender: TObject);
var
  mText: string;
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      mText := '';
      if Assigned(FProgress) then
      begin
        mText := FProgress();
      end;
      // Ohne laufenden Vorgang seltener nachsehen: Der Fortschritt kommt aus dem Server ohne Meldung im
      // Hauptthread; 2 s Verzug beim Erscheinen genügen für den Menütitel, solange er läuft, wieder 500 ms.
      if mText = '' then
      begin
        FTimer.Interval := cIdleProgressMs;
      end
      else
      begin
        FTimer.Interval := cProgressMs;
      end;
      if mText = FShownProgress then
      begin
        Exit;
      end;
      FShownProgress := mText;
      // Nur bei Änderung: Der Titel im Hauptmenü zeichnet die ganze Leiste neu.
      if mText = '' then
      begin
        FRoot.Caption := TAtlasStrings.Text(TAtlasTextId.MenuAtlas);
      end
      else
      begin
        FRoot.Caption := TAtlasStrings.Text(TAtlasTextId.MenuAtlas) + ' – ' + mText;
      end;
    end);
end;

procedure TAtlasMainMenu.IndexStatusClick(Sender: TObject);
begin
  // Im Hintergrund: Ein Server, der gerade indexiert, antwortet erst danach (#874).
  TAtlasGuard.Run(TAtlasFeature.Server,
    procedure
    begin
      if not Assigned(FCommand) then
      begin
        Exit;
      end;
      FCommand('atlas.server.status',
        procedure(AStatus: TJSONValue)
        var
          Line: string;
        begin
          if AStatus = nil then
          begin
            FMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
          end
          else
          begin
            for Line in TLspIndexStatus.Lines(AStatus) do
            begin
              FMessage(Line);
            end;
          end;
        end);
    end);
end;

procedure TAtlasMainMenu.IndexRebuildClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Server,
    procedure
    begin
      if not Assigned(FCommand) then
      begin
        Exit;
      end;
      FCommand('atlas.server.rebuildIndex',
        procedure(AAnswer: TJSONValue)
        begin
          if AAnswer = nil then
          begin
            FMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexNoServer));
          end
          else
          begin
            FMessage(TAtlasStrings.Text(TAtlasTextId.MenuIndexRebuilding));
          end;
        end);
    end);
end;

procedure TAtlasMainMenu.DiagnosticExportClick(Sender: TObject);
begin
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      TAtlasIdeDiagnosticExport.Execute(FMessage);
    end);
end;

procedure TAtlasMainMenu.ProcessesClick(Sender: TObject);
begin
  TAtlasMenuActions.ShowProcesses(FCommand);
end;

procedure TAtlasMainMenu.PackageLoadsClick(Sender: TObject);
begin
  TAtlasMenuActions.ShowPackageLoads;
end;

procedure TAtlasMainMenu.BugReportClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked('Atlas.BugReport');
  if Assigned(FOnBugReport) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Menu,
      procedure
      begin
        FOnBugReport();
      end);
  end;
end;

procedure TAtlasMainMenu.ServerStatusClick(Sender: TObject);
begin
  if not Assigned(FOnServerStatus) then
  begin
    Exit;
  end;
  TAtlasIdeShortcutTips.Invoked('Atlas.ServerStatus');
  TAtlasGuard.Run(TAtlasFeature.Menu,
    procedure
    begin
      FOnServerStatus();
    end);
end;

procedure TAtlasMainMenu.CounterpartClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked('Atlas.CounterpartView');
  TAtlasGuard.Run(TAtlasFeature.Peek,
    procedure
    begin
      TAtlasIdeCounterpart.Toggle;
    end);
end;

procedure TAtlasMainMenu.SetupClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked(TAtlasSetupChecklist.cCommandId);
  if Assigned(FOnSetup) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Menu,
      procedure
      begin
        FOnSetup();
      end);
  end;
end;

procedure TAtlasMainMenu.KeyMapClick(Sender: TObject);
begin
  TAtlasIdeShortcutTips.Invoked(TAtlasIdeKeyMap.cCommandId);
  if Assigned(FOnKeyMap) then
  begin
    TAtlasGuard.Run(TAtlasFeature.Menu,
      procedure
      begin
        FOnKeyMap();
      end);
  end;
end;

procedure TAtlasMainMenu.RootClick(Sender: TObject);
var
  mToggle: TAtlasToggle;
  mNames: string;
  mItems: TArray<TAtlasQuickToggleItem>;
begin
  try
    // Falls der Themenwechsel nicht gemeldet wurde.
    UpdateImage;
    UpdateKeyMap;
    FModules.Update;
    // Zustände einmal ermitteln, nicht je Menüeintrag (jedes Mal alle Einstellungen und atlas.json).
    mItems := TAtlasIdeQuickToggles.Items;
    for mToggle := Low(TAtlasToggle) to High(TAtlasToggle) do
    begin
      FToggles[mToggle].Checked := TAtlasIdeQuickToggles.Checked(mItems, ToggleKey(mToggle));
    end;
    // Anweisungen mitfärben wirkt nur mit der Paarfärbung (#653).
    FToggles[TAtlasToggle.PairOwners].Enabled := TAtlasIdeQuickToggles.Checked(mItems, 'PairColors');
    mNames := DisabledNames;
    FEnableAll.Visible := mNames <> '';
    FEnableAll.Caption := TAtlasCommandsStrings.Fmt(TAtlasCommandsTextId.MenuEnableAll, [mNames]);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Menu, E);
  end;
end;

procedure TAtlasMainMenu.ToggleClick(Sender: TObject);
var
  mToggle: TAtlasToggle;
begin
  try
    mToggle := TAtlasToggle(TMenuItem(Sender).Tag);
    // Speichert wie die Optionsseite, gleicht die Strukturhervorhebung ab und zeichnet neu (#604).
    TAtlasIdeQuickToggles.Switch(ToggleKey(mToggle));
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Menu, E);
  end;
end;

procedure TAtlasMainMenu.ProjectClick(Sender: TObject);
begin
  try
    TAtlasProjectSettings.Execute;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

procedure TAtlasMainMenu.OptionsClick(Sender: TObject);
var
  mOptions: IOTAEnvironmentOptions140;
  mServices: IOTAServices;
begin
  try
    if Supports(BorlandIDEServices, IOTAServices, mServices) and
      Supports(mServices.GetEnvironmentOptions, IOTAEnvironmentOptions140, mOptions) then
    begin
      mOptions.EditOptions('', 'Atlas');
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Settings, E);
  end;
end;

class function TAtlasMainMenu.ToggleKey(AToggle: TAtlasToggle): string;
begin
  Result := cToggleKeys[AToggle];
end;

end.
