/// <summary>Steuerung der Atlas-Willkommensseite: Willkommensseite der IDE, Fenster „Atlas-Start“, Layout und
/// Bereiche.</summary>
/// <remarks>
/// Steuerung der Atlas-Willkommensseite (#753):
/// - Zwei Orte, unabhängig abschaltbar (#761):
///   - Willkommensseite der IDE (welcomePage.ideWelcomePage, Vorgabe an): Sync
///     meldet je eingeschaltetem Bereich ein Plugin an (plus Kopf), im
///     Atlas-Layout (welcomePage.layout = atlas) ein einziges Plugin „Atlas“ mit
///     Kopf und allen Bereichen in zwei Spalten.
///   - Andockbares Fenster „Atlas-Start“: öffnet über Ansicht › Atlas-Start,
///     das Atlas-Menü, die Befehlspalette und den Desktop der IDE; mit
///     welcomePage.openOnStart auch beim Start, mit
///     welcomePage.openWhenNoProject (Vorgabe an), sobald das letzte Projekt
///     geschlossen ist (nicht beim Beenden der IDE).
///   welcomePage.enabled aus: keine Plugins, Fenster zu.
/// - ApplyLayout sichert den Registry-Schlüssel WelcomePage der IDE nach
///   %LOCALAPPDATA%\Atlas\welcomepage-layout-backup.json (nur, wenn noch keine
///   Sicherung existiert), setzt „Atlas“ oben über alle Spalten, schiebt die
///   übrigen Bereiche nach unten und setzt welcomePage.layout = atlas.
///   ResetLayout schreibt die Sicherung exakt zurück und setzt layout = off.
/// - Aufräumen (TAtlasWelcomeRetire), solange Atlas nicht auf der
///   Willkommensseite der IDE stehen soll (beim Start und beim Abschalten):
///   Gibt es die Sicherung, schreibt Atlas sie zurück und löscht sie; sonst
///   nimmt es seine Kennungen aus dem Registry-Schlüssel WelcomePage der IDE.
/// - Hält die IDE ihr Layout im Speicher und schreibt es beim Beenden zurück,
///   wiederholt der nächste Start den gewünschten Stand (Marke …-pending:
///   "atlas" oder der Schlüssel als JSON).
/// - Kopf: Grußzeile nach Uhrzeit und Vorname des Windows-Kontos, Version,
///   Kurzstatus aus Server und Index; nach jeder Änderung im Statusfeld neu
///   bestimmt, gezeichnet aber nur, wenn sich daran etwas ändert (das Statusfeld
///   ändert sich oft, der Kopf selten). Füllen der Köpfe und Name des Kontos:
///   Atlas.IDE.Welcome.Shell.Headers.
///   Rechts das Suchfeld (#760, welcomePage.search), angebunden an Search.
/// - Karte „Neu in Atlas“ (#756, WhatsNew): nach einem Update oben in der
///   ersten Spalte; Kontextmenü von Frame „Atlas“ und Kopf mit „Neuigkeiten
///   dieser Version zeigen“ und „Alle Versionen“ (nicht bei
///   welcomePage.whatsNew = off).
/// - Bereich „Weiterarbeiten“ (#755, ContinueWork): Arbeitsstand je Projekt
///   (Reiter, letzte Änderung), eingehende Commits und „Gemerkt“; schreibt
///   beim Schließen und beim Beenden (Stop) und meldet sich selbst an.
/// - Bereich „Projekte“ (#592, Projects): Zustand je zuletzt geöffnetem
///   Projekt aus den Projekt-Zusammenfassungen; meldet sich selbst an.
/// - Schnellaktionen (#764, QuickActions): Knopfleiste in „Projekte“ und
///   „Weiterarbeiten“; die Quelle bekommen beide Bereiche für ihre Frames.
/// - Bereich „Projektverlauf“ (#758, Trends): Linien je Reihe über die
///   letzten Builds des in „Projekte“ gewählten Projekts; meldet sich selbst
///   an.
/// - „Meine Issues“, „Sprint“, „Versionen“ und „Testergebnisse“ (#765, #1277,
///   #763) sind Kacheln des Moduls Tracker (Atlas.IDE.Base.Foundation.WelcomeTiles).
/// - Bereich „Nicht gesichert“ (#762, Unsaved): nicht Committetes, nicht
///   Gepushtes und Stashes je Projekt; meldet sich selbst an.
/// - Zustandskachel „Atlas“ (#754, State): Server, Version, Index,
///   Einrichtung und Diagnosemodus aus den Zeilen des Statusfelds (#591);
///   meldet sich selbst an.
/// - Karte „Atlas entdecken“ (#757, Discover): ein Tipp je Start aus tips.json
///   nach der gemeinsamen Zählung (#600); meldet sich selbst an.
/// - Bereich „Hilfe und Rückmeldung“ (#766, Help): Atlas-Doku, Tastenkürzel
///   (#520) und „Problem melden …“ mit Diagnosepaket; meldet sich selbst an.
/// - Bereich „&lt;Projekt&gt; für Atlas einrichten“ (#759, Setup): atlas.json,
///   Baseline, Suchpfade und Defines je Projekt sowie „Neu mit Atlas“; meldet
///   sich selbst an.
/// - Seite anpassen (#767, Layouts): Bearbeitungsmodus, Anordnung, Breite,
///   Spalten, mehrere Layouts und Ein-/Ausblenden über die Einstellungen der
///   Bereiche; gilt im Atlas-Layout und im Fenster „Atlas-Start“ (dort mit
///   gefalteten Spalten, wenn es schmal ist). Ohne Bereich „Atlas“ auf der
///   Willkommensseite der IDE öffnet der Befehl „Atlas-Start“. Neue Bereiche
///   meldet „Neu in Atlas“.
/// Die Willkommensseite startet keinen Server und liest nur lokale Daten;
/// einzige Ausnahme ist die Abfrage beim Build-Server (#763,
/// welcomePage.tests.ci, Vorgabe aus).
/// Die Quellen der Bereiche legt die Composition an (Sicht: Atlas.IDE.Welcome.Shell.Areas), das Layout der
/// Willkommensseite der IDE Atlas.IDE.Welcome.Shell.IdeLayout, den Beobachter für
/// welcomePage.openWhenNoProject Atlas.IDE.Welcome.Shell.ProjectWatch.</remarks>
unit Atlas.IDE.Welcome.Shell.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Board,
  Atlas.IDE.Base.Platform.Status.Lines,
  Atlas.IDE.Welcome.Page.Hosting.IdePage,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Shell.Layouts,
  Atlas.IDE.Welcome.Shell.Areas,
  Atlas.IDE.Welcome.Shell.Headers,
  Atlas.IDE.Welcome.Shell.IdeLayout,
  Atlas.IDE.Welcome.Shell.ProjectWatch,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sources;

type
  /// <summary>Was die Composition der Seite mitgibt: Teile, die die Steuerung nur über ihre Verträge kennt.
  /// </summary>
  TAtlasIdeWelcomeParts = record
    /// <summary>Quellen der Bereiche; gehören der Composition und leben länger als die Seite.</summary>
    Areas: TAtlasIdeWelcomeAreas;
    /// <summary>Zugriff auf die Registry für das Layout der Willkommensseite der IDE.</summary>
    Registry: IAtlasRegistryAccess;
    /// <summary>Quelle für „Seite anpassen“ zu den Layouts der Seite.</summary>
    Arrange: TFunc<TAtlasIdeWelcomeLayouts, IAtlasWelcomeArrangeSource>;
  end;

  TAtlasIdeWelcome = class
  private type
    /// <summary>Kennungen der Beobachter bei den Bereichen und beim Statusfeld.</summary>
    TListeners = record
      Sections: Integer;
      Status: Integer;
    end;

    /// <summary>Geänderte Bereiche, die der eingereihte Flush zeichnet.</summary>
    TDirty = record
      Ids: TArray<string>;
      Queued: Boolean;
    end;

    /// <summary>Stand des letzten Sync.</summary>
    TSyncState = record
      /// <summary>Erster Sync gelaufen (welcomePage.openOnStart wirkt nur beim Start).</summary>
      Started: Boolean;
      /// <summary>Plugins auf der Willkommensseite der IDE beim letzten Sync gewollt.</summary>
      ShownIde: Boolean;
      /// <summary>Zuletzt gesehenes welcomePage.layout; '' vor dem ersten Sync.</summary>
      LastLayout: string;
    end;
  private
    // Abbau läuft: Was jetzt noch eingereiht würde, liefe nach dem Entladen des Moduls.
    FStopping: Boolean;
    // Köpfe: Gruß, Kurzstatus, Suchfeld, Menü „Neu in Atlas“.
    FHeaders: TAtlasIdeWelcomeHeaders;
    FListeners: TListeners;
    FDirty: TDirty;
    FSync: TSyncState;
    FIdeLayout: TAtlasIdeWelcomeIdeLayout;
    FProjectWatch: TAtlasIdeWelcomeProjectWatch;
    FSearch: TAtlasIdeWelcomeSearch;
    FAreas: TAtlasIdeWelcomeAreas;
    FLayouts: TAtlasIdeWelcomeLayouts;
    // Hält die Layouts am Leben; die Quelle für „Seite anpassen“ hält sie ebenfalls.
    FLayoutsRef: IInterface;
    // Quelle für „Seite anpassen“ der Tafeln.
    FArrange: IAtlasWelcomeArrangeSource;
    /// <summary>Meldet die Bereiche AIds der Karte „Neu in Atlas“ als neu.</summary>
    procedure Announce(const AIds: TArray<string>);
    /// <summary>Ein Bereich hat sich geändert: Kennung sammeln und im Hauptthread einmal zeichnen.</summary>
    procedure SectionChanged(const AId: string);
    /// <summary>Zeichnet die gesammelten Bereiche neu; bei neuen oder weggefallenen Bereichen erst Sync.</summary>
    procedure Flush;
    /// <summary>Inhalt für das Plugin APluginId: Kopf, Tafel „Atlas“ oder der Frame des Bereichs.</summary>
    function CreateClient(const APluginId: string; AOwner: TComponent): TAtlasWelcomeFrame;
    /// <summary>Fabrik für den Inhalt des Plugins APluginId; ohne laufende Seite nil.</summary>
    class function FactoryOf(const APluginId: string): TAtlasWelcomeClientFactory; static;
    procedure RefreshClient(AClient: TAtlasWelcomeFrame);
    /// <summary>Tafel füllen; AFold: Fenster „Atlas-Start“ (Spalten falten, wenn es schmal ist).</summary>
    procedure FillBoard(ABoard: TAtlasWelcomeBoardFrame; AFold: Boolean);
    /// <summary>Setzt welcomePage.layout auf AValue; bei gleichem Wert nur Sync.</summary>
    procedure SetLayout(const AValue: string);
    /// <summary>Köpfe mit Kurzstatus aus AStatus anlegen (nach FAreas).</summary>
    procedure CreateHeaders(const AStatus: TAtlasIdeWelcomeStatusHooks);
  public
    /// <summary>Vor dem Abbau: Kacheln melden beim Freigeben Änderungen, die niemand mehr zeichnet.</summary>
    procedure BeginStop;
    /// <summary>AServerInfo: Phase und Version des Servers; AIndexing(Prozent): läuft die Indizierung;
    /// AUnits: Units im Index (-1 unbekannt); AMessage: Zeile in die Meldungsansicht; AParts: Teile aus der
    /// Composition.</summary>
    constructor Create(const AServerInfo: TFunc<TAtlasServerInfo>; const AIndexing: TAtlasIndexingFunc;
      const AUnits: TFunc<Integer>; const AMessage: TProc<string>; const AParts: TAtlasIdeWelcomeParts);
    destructor Destroy; override;
    /// <summary>Einstellungen anwenden (beim Laden und nach jeder Änderung).</summary>
    procedure Sync;
    /// <summary>Menü Ansicht › Atlas-Start.</summary>
    procedure ShowStart;
    /// <summary>Befehle „Neuigkeiten dieser Version zeigen“ und „Alle Versionen“ (#756); im Fenster
    /// „Atlas-Start“ öffnet es dieses.</summary>
    procedure ShowWhatsNew(AView: TAtlasWhatsNewView);
    /// <summary>Befehl „Atlas-Layout anwenden“: Bereich „Atlas“ oben auf die Willkommensseite der IDE.</summary>
    procedure ApplyLayout;
    /// <summary>Befehl „Atlas-Layout zurücksetzen“: gesichertes Layout der IDE zurück.</summary>
    procedure ResetLayout;
    /// <summary>Befehl „Willkommensseite anpassen“ (#767): Bearbeitungsmodus an/aus; ohne Tafel auf der
    /// Willkommensseite im Fenster „Atlas-Start“ (öffnet es beim Einschalten).</summary>
    procedure Customize;
    /// <summary>Übernimmt das IDE-Thema in Seite, Fenster und Suchfelder.</summary>
    procedure ThemeChanged;
    /// <summary>Suchfeld (#760); gehört danach der Steuerung. nil = ohne Suchfeld.</summary>
    property Search: TAtlasIdeWelcomeSearch read FSearch write FSearch;
    /// <summary>Quelle für „Seite anpassen“ (#767); gehört der Steuerung.</summary>
    property Layouts: TAtlasIdeWelcomeLayouts read FLayouts;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Welcome.Page.Sections,
  Atlas.IDE.Welcome.Page.Layout,
  Atlas.IDE.Welcome.Page.Layouts,
  Atlas.IDE.Welcome.Page.HostLayout,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Page.Settings,
  Atlas.IDE.Welcome.Shell.Texts,
  Atlas.IDE.Welcome.Page.Hosting.Header,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Page.Hosting.Window;

type
{$SCOPEDENUMS ON}
  /// <summary>Schritte des Abgleichs, deren Dauer TAtlasIdeWelcome.Sync misst.</summary>
  TWelcomeSyncStep = (Areas, Plugins, Window, IdeLayout, Headers);
{$SCOPEDENUMS OFF}

var
  // Lebt die Steuerung noch? Für Arbeit, die über die Nachrichtenschleife kommt.
  Instance: TAtlasIdeWelcome;

function Settings: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

{ Hilfen }

function BoardId: string;
begin
  Result := TAtlasWelcomeIds.PluginId(TAtlasWelcomeIds.cBoard);
end;

function CaptionOf(const APluginId: string): string;
var
  mId: string;
  mSection: TAtlasWelcomeSection;
begin
  mId := TAtlasWelcomeIds.SectionOf(APluginId);
  if SameText(mId, TAtlasWelcomeIds.cHeader) then
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHeaderTitle);
  end
  else if SameText(mId, TAtlasWelcomeIds.cBoard) then
  begin
    Result := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeBoardTitle);
  end
  else if TAtlasWelcomeSections.Default.Find(mId, mSection) then
  begin
    Result := mSection.PluginTitle;
  end
  else
  begin
    Result := APluginId;
  end;
end;

procedure UpdateSection(const AId: string);
var
  mClient: TAtlasWelcomeFrame;
  mBoard: TAtlasWelcomeBoardFrame;
begin
  mClient := TAtlasIdeWelcomePage.Client(TAtlasWelcomeIds.PluginId(AId));
  if mClient <> nil then
  begin
    mClient.UpdateContent;
  end;
  mClient := TAtlasIdeWelcomePage.Client(BoardId);
  if mClient is TAtlasWelcomeBoardFrame then
  begin
    TAtlasWelcomeBoardFrame(mClient).UpdateSection(AId);
  end;
  mBoard := TAtlasIdeWelcomeWindow.ExistingBoard;
  if mBoard <> nil then
  begin
    mBoard.UpdateSection(AId);
  end;
end;

/// <summary>Gewünschte Plugins auf der Willkommensseite der IDE: im Atlas-Layout nur die Tafel, sonst Kopf und
/// je sichtbarem Bereich eins.</summary>
function WantedPlugins(const ACurrent: TAtlasPluginSettings; AIdePage: Boolean): TArray<string>;
var
  mWelcome: TAtlasWelcomeValues;
  mSection: TAtlasWelcomeSection;
  mSections: TArray<string>;
begin
  mWelcome := TAtlasWelcomeSettings.From(ACurrent);
  mSections := nil;
  for mSection in TAtlasWelcomeSections.Default.Visible do
  begin
    if TAtlasWelcomeViews.Exists(mSection.Id) then
    begin
      mSections := mSections + [mSection.Id];
    end;
  end;
  Result := TAtlasWelcomePlugins.Wanted(AIdePage, mWelcome.WelcomePageLayout = 'atlas',
    mWelcome.WelcomePageHeader, mSections);
end;

/// <summary>Plugins der Willkommensseite der IDE auf AWanted bringen; gebliebene neu füllen, umbenannte eigene
/// Kacheln neu anmelden (die IDE liest den Titel nur dabei).</summary>
procedure SyncPlugins(ASelf: TAtlasIdeWelcome; const AWanted: TArray<string>);
var
  mRegistered: TArray<string>;
  mId, mPlugin, mCaption: string;
begin
  mRegistered := TAtlasIdeWelcomePage.Registered;
  for mPlugin in TAtlasWelcomePlugins.Stale(mRegistered, AWanted) do
  begin
    TAtlasIdeWelcomePage.Unregister(mPlugin);
  end;
  for mId in AWanted do
  begin
    mCaption := CaptionOf(mId);
    if TAtlasWelcomePlugins.Contains(mRegistered, mId) and
      not TAtlasWelcomePlugins.NeedsNewTitle(mId, TAtlasIdeWelcomePage.CaptionOf(mId), mCaption) then
    begin
      ASelf.RefreshClient(TAtlasIdeWelcomePage.Client(mId));
    end
    else
    begin
      // Fabrik je Kennung über FactoryOf: Eine Closure hier sähe nur die letzte Schleifenvariable.
      TAtlasIdeWelcomePage.Register(mId, mCaption, ASelf.FactoryOf(mId));
    end;
  end;
end;

/// <summary>„Atlas-Start“, unabhängig von der Willkommensseite der IDE: beim ersten Sync nach Wunsch öffnen,
/// danach nur nachführen; aus = schließen.</summary>
procedure SyncWindow(ASelf: TAtlasIdeWelcome; const ACurrent: TAtlasPluginSettings);
begin
  if not ACurrent.WelcomePage then
  begin
    TAtlasIdeWelcomeWindow.Hide;
    Exit;
  end;
  if not ASelf.FSync.Started and TAtlasWelcomeSettings.From(ACurrent).WelcomePageOpenOnStart then
  begin
    TAtlasIdeWelcomeWindow.Show;
  end;
  ASelf.FillBoard(TAtlasIdeWelcomeWindow.ExistingBoard, True);
end;

/// <summary>Umschalten in den Optionen: wie die Menübefehle, aber ohne Meldung. Beim Start gilt, was die IDE aus
/// der Registry liest (CheckPending und Aufräumen im Konstruktor).</summary>
procedure SyncIdeLayout(ASelf: TAtlasIdeWelcome; const ACurrent: TAtlasPluginSettings; AIdePage: Boolean);
var
  mStep: TAtlasIdePageStep;
begin
  for mStep in TAtlasIdePageSteps.After(ASelf.FSync.Started, ASelf.FSync.ShownIde, AIdePage, ASelf.FSync.LastLayout,
    TAtlasWelcomeSettings.From(ACurrent).WelcomePageLayout) do
  begin
    case mStep of
      TAtlasIdePageStep.Retire:
        ASelf.FIdeLayout.Retire;
      TAtlasIdePageStep.ClearPending:
        ASelf.FIdeLayout.ClearPending;
      TAtlasIdePageStep.PlaceBoard:
        ASelf.FIdeLayout.Place(False);
      TAtlasIdePageStep.Unplace:
        ASelf.FIdeLayout.Unplace(False);
      TAtlasIdePageStep.None: ;
    end;
  end;
end;

/// <summary>Kennung AId vormerken und einmal Flush einreihen (nur im Hauptthread).</summary>
procedure MarkDirty(const AId: string);
var
  mFlush: TThreadProcedure;
begin
  if (Instance = nil) or not TAtlasWelcomePlugins.Mark(Instance.FDirty.Ids, AId) or Instance.FDirty.Queued then
  begin
    Exit;
  end;
  Instance.FDirty.Queued := True;
  mFlush :=
    procedure
    begin
      if Instance <> nil then
      begin
        Instance.Flush;
      end;
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomeUpdates, mFlush);
end;

/// <summary>Höhe des Bereichs AId auf der Tafel ABoard; sonst die Vorgabe.</summary>
function ViewHeight(ABoard: TAtlasWelcomeBoardFrame; const AId: string): Integer;
var
  mView: TAtlasWelcomeSectionFrame;
begin
  mView := ABoard.View(AId);
  Result := TAtlasWelcomeSectionFrame.cDefaultBodyHeight;
  if mView <> nil then
  begin
    Result := mView.Height;
  end;
end;

function StatusHooks(const AServerInfo: TFunc<TAtlasServerInfo>; const AIndexing: TAtlasIndexingFunc;
  const AUnits: TFunc<Integer>): TAtlasIdeWelcomeStatusHooks;
begin
  Result := Default(TAtlasIdeWelcomeStatusHooks);
  Result.ServerInfo := AServerInfo;
  Result.Indexing := AIndexing;
  Result.Units := AUnits;
end;

{ TAtlasIdeWelcome }

constructor TAtlasIdeWelcome.Create(const AServerInfo: TFunc<TAtlasServerInfo>;
  const AIndexing: TAtlasIndexingFunc; const AUnits: TFunc<Integer>; const AMessage: TProc<string>;
  const AParts: TAtlasIdeWelcomeParts);
begin
  inherited Create;
  Instance := Self;
  FAreas := AParts.Areas;
  CreateHeaders(StatusHooks(AServerInfo, AIndexing, AUnits));
  FIdeLayout := TAtlasIdeWelcomeIdeLayout.Create(AParts.Registry, AMessage);
  FLayouts := TAtlasIdeWelcomeLayouts.Create(
    procedure
    begin
      if Instance <> nil then
      begin
        Instance.Sync;
      end;
    end);
  FLayoutsRef := FLayouts;
  FArrange := AParts.Arrange(FLayouts);
  FLayouts.OnAnnounce :=
    procedure(AIds: TArray<string>)
    begin
      if Instance <> nil then
      begin
        Instance.Announce(AIds);
      end;
    end;
  FListeners.Sections := TAtlasWelcomeSections.Default.AddListener(
    procedure(AId: string)
    begin
      SectionChanged(AId);
    end);
  FListeners.Status := TAtlasStatusRegistry.Default.AddListener(
    procedure
    begin
      SectionChanged(TAtlasWelcomeIds.cHeader);
    end);
  TAtlasIdeWelcomeWindow.OnFrame :=
    procedure(ABoard: TAtlasWelcomeBoardFrame)
    begin
      FillBoard(ABoard, True);
    end;
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  TAtlasIdeWelcomeWindow.Prepare;
  FIdeLayout.CheckPending;
  if not TAtlasIdeWelcomeIdeLayout.Wanted(Settings) then
  begin
    FIdeLayout.Retire;
  end;
  FProjectWatch := TAtlasIdeWelcomeProjectWatch.Create(
    procedure
    begin
      if Instance <> nil then
      begin
        Instance.ShowStart;
      end;
    end);
end;

destructor TAtlasIdeWelcome.Destroy;
begin
  Instance := nil;
  // Zuerst: wartet eine laufende Abfrage des Namens ab; ihr Abschluss erreicht danach nichts mehr.
  if FHeaders <> nil then
  begin
    FHeaders.Stop;
  end;
  FreeAndNil(FProjectWatch);
  // Vor den Frames: löst die Suchfelder, die noch leben.
  FreeAndNil(FSearch);
  TAtlasWelcomeSections.Default.RemoveListener(FListeners.Sections);
  TAtlasStatusRegistry.Default.RemoveListener(FListeners.Status);
  FAreas.Stop;
  // Beim Beenden der IDE: Hat die IDE ihr Layout aus dem Speicher zurückgeschrieben, gilt die Marke weiter.
  TAtlasIdeWelcomePage.RemoveAll;
  TAtlasIdeWelcomeWindow.Release;
  // Nach den Frames: Sie halten die Quellen ebenfalls.
  FAreas.Release;
  FAreas := nil;
  FArrange := nil;
  FLayouts := nil;
  FLayoutsRef := nil;
  FreeAndNil(FIdeLayout);
  FreeAndNil(FHeaders);
  inherited;
end;

procedure TAtlasIdeWelcome.CreateHeaders(const AStatus: TAtlasIdeWelcomeStatusHooks);
begin
  FHeaders := TAtlasIdeWelcomeHeaders.Create(AStatus, FAreas,
    function: TAtlasIdeWelcomeSearch
    begin
      Result := FSearch;
    end,
    procedure
    begin
      // Der Name ist da: Kopf neu zeichnen, solange die Steuerung lebt.
      if Instance <> nil then
      begin
        Instance.SectionChanged(TAtlasWelcomeIds.cHeader);
      end;
    end);
end;

procedure TAtlasIdeWelcome.Announce(const AIds: TArray<string>);
var
  mItems: TArray<TAtlasWhatsNewItem>;
  mItem: TAtlasWhatsNewItem;
  mSection: TAtlasWelcomeSection;
  mId: string;
begin
  if FAreas.News = nil then
  begin
    Exit;
  end;
  mItems := nil;
  for mId in AIds do
  begin
    if not TAtlasWelcomeSections.Default.Find(mId, mSection) then
    begin
      Continue;
    end;
    mItem := Default(TAtlasWhatsNewItem);
    mItem.Title := TAtlasWelcomeShellStrings.Fmt(TAtlasWelcomeShellTextId.WelcomeArrangeNewSection, [mSection.Title]);
    mItem.Text := TAtlasWelcomeShellStrings.Text(TAtlasWelcomeShellTextId.WelcomeArrangeNewSectionText);
    mItem.Setting := TAtlasWelcomeCustomizing.SettingOf(mId);
    mItem.Command := TAtlasIdeWelcomeLayouts.cCommandId;
    mItems := mItems + [mItem];
  end;
  FAreas.AnnounceNews(mItems);
end;

procedure TAtlasIdeWelcome.SectionChanged(const AId: string);
var
  mId: string;
  mCollect: TThreadProcedure;
begin
  if FStopping then
  begin
    Exit;
  end;
  mId := AId;
  // Beobachter melden auch aus Hintergrund-Threads; gesammelt und gezeichnet wird im Hauptthread.
  mCollect :=
    procedure
    begin
      MarkDirty(mId);
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomeUpdates, mCollect);
end;

procedure TAtlasIdeWelcome.Flush;
var
  mIds: TArray<string>;
begin
  FDirty.Queued := False;
  mIds := FDirty.Ids;
  FDirty.Ids := nil;
  // Bereiche kamen hinzu, fielen weg oder wurden ein- oder ausgeschaltet.
  if TAtlasWelcomePlugins.NeedsSync(mIds) then
  begin
    Sync;
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomeUpdates,
    procedure
    var
      Item: string;
    begin
      for Item in mIds do
      begin
        if SameText(Item, TAtlasWelcomeIds.cHeader) then
        begin
          // Statusfeld oder Kontoname: nur Gruß und Kurzstatus, und nur, wenn sich daran etwas ändert.
          FHeaders.UpdateInfos;
        end
        else
        begin
          UpdateSection(Item);
        end;
      end;
    end);
end;

function TAtlasIdeWelcome.CreateClient(const APluginId: string; AOwner: TComponent): TAtlasWelcomeFrame;
var
  mId: string;
  mHeader: TAtlasWelcomeHeaderFrame;
  mBoard: TAtlasWelcomeBoardFrame;
  mView: TAtlasWelcomeSectionFrame;
begin
  mId := TAtlasWelcomeIds.SectionOf(APluginId);
  if SameText(mId, TAtlasWelcomeIds.cHeader) then
  begin
    mHeader := TAtlasWelcomeHeaderFrame.Create(AOwner);
    FHeaders.Fill(mHeader);
    Result := mHeader;
  end
  else if SameText(mId, TAtlasWelcomeIds.cBoard) then
  begin
    mBoard := TAtlasWelcomeBoardFrame.Create(AOwner);
    FillBoard(mBoard, False);
    Result := mBoard;
  end
  else
  begin
    // Die IDE zeigt den Titel im Rahmen; der Bereich selbst ohne Titelzeile.
    mView := TAtlasWelcomeViews.CreateView(mId, AOwner);
    if mView <> nil then
    begin
      mView.ShowTitle := False;
    end;
    Result := mView;
  end;
end;

class function TAtlasIdeWelcome.FactoryOf(const APluginId: string): TAtlasWelcomeClientFactory;
begin
  Result :=
    function(AOwner: TComponent): TAtlasWelcomeFrame
    begin
      Result := nil;
      if Instance <> nil then
      begin
        Result := Instance.CreateClient(APluginId, AOwner);
      end;
    end;
end;

/// <summary>Millisekunden seit AStart (Now); genau genug für die Startzeiten in atlas.log.</summary>
function ElapsedMs(AStart: TDateTime): Int64;
begin
  Result := Round((Now - AStart) * MSecsPerDay);
end;

/// <summary>Gezeigten Inhalt nach Einstellungen und Bereichen neu füllen.</summary>
procedure TAtlasIdeWelcome.RefreshClient(AClient: TAtlasWelcomeFrame);
begin
  if AClient is TAtlasWelcomeBoardFrame then
  begin
    FillBoard(TAtlasWelcomeBoardFrame(AClient), False);
  end
  else if AClient is TAtlasWelcomeHeaderFrame then
  begin
    FHeaders.Fill(TAtlasWelcomeHeaderFrame(AClient));
  end
  else if AClient <> nil then
  begin
    AClient.UpdateContent;
  end;
end;

procedure TAtlasIdeWelcome.FillBoard(ABoard: TAtlasWelcomeBoardFrame; AFold: Boolean);
var
  mLayout: TAtlasWelcomeLayout;
  mBoard: TAtlasWelcomeBoardFrame;
begin
  if ABoard = nil then
  begin
    Exit;
  end;
  mBoard := ABoard;
  // Eigenes Layout (#767) bzw. das feste Atlas-Layout (#753); neue Bereiche nach Höhe in die Spalte mit dem
  // meisten Platz.
  mLayout := FLayouts.BoardLayout(
    function(const AId: string): Integer
    begin
      Result := ViewHeight(mBoard, AId);
    end);
  // Nach einem Update steht „Neu in Atlas“ oben in der ersten Spalte (#756); beim Anpassen der echte Platz.
  if FAreas.NewsOnTop and not FLayouts.Editing then
  begin
    mLayout := mLayout.MovedToTop(TAtlasWelcomeIds.cNews);
  end;
  ABoard.Header.Visible := TAtlasWelcomeSettings.Current.WelcomePageHeader;
  FHeaders.Fill(ABoard.Header);
  FHeaders.AttachMenu(ABoard);
  ABoard.AutoFold := AFold;
  ABoard.Source := FArrange;
  ABoard.Rebuild(TAtlasWelcomeSections.Default.Visible, mLayout, mLayout.Columns);
end;

procedure TAtlasIdeWelcome.SetLayout(const AValue: string);
var
  mWelcome: TAtlasWelcomeValues;
  mNext: TAtlasPluginSettings;
begin
  mNext := TAtlasSettings.Stored;
  mWelcome := TAtlasWelcomeSettings.From(mNext);
  if SameText(mWelcome.WelcomePageLayout, AValue) then
  begin
    Sync;
    Exit;
  end;
  mWelcome.WelcomePageLayout := AValue;
  TAtlasWelcomeSettings.StoreIn(mWelcome, mNext);
  // Update meldet OnChanged; die Komposition ruft daraufhin Sync.
  TAtlasSettings.Update(mNext);
end;

procedure TAtlasIdeWelcome.BeginStop;
begin
  FStopping := True;
end;

procedure TAtlasIdeWelcome.Sync;
const
  // Langsamer Abgleich mit Dauer je Schritt nach atlas.log, damit ein langsamer Start erklärbar ist.
  cSlowSyncMs = 200;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      mCurrent: TAtlasPluginSettings;
      mIdePage: Boolean;
      mStart: TDateTime;
      mLaps: array[TWelcomeSyncStep] of Int64;
    begin
      mStart := Now;
      mCurrent := Settings;
      FAreas.Refresh;
      mLaps[TWelcomeSyncStep.Areas] := ElapsedMs(mStart);
      mIdePage := TAtlasIdeWelcomeIdeLayout.Wanted(mCurrent) and TAtlasIdeWelcomePage.Available;
      SyncPlugins(Self, WantedPlugins(mCurrent, mIdePage));
      mLaps[TWelcomeSyncStep.Plugins] := ElapsedMs(mStart);
      SyncWindow(Self, mCurrent);
      mLaps[TWelcomeSyncStep.Window] := ElapsedMs(mStart);
      SyncIdeLayout(Self, mCurrent, mIdePage);
      mLaps[TWelcomeSyncStep.IdeLayout] := ElapsedMs(mStart);
      FSync.ShownIde := mIdePage;
      FSync.LastLayout := TAtlasWelcomeSettings.From(mCurrent).WelcomePageLayout;
      FSync.Started := True;
      FHeaders.UpdateAll;
      mLaps[TWelcomeSyncStep.Headers] := ElapsedMs(mStart);
      if mLaps[TWelcomeSyncStep.Headers] >= cSlowSyncMs then
      begin
        TAtlasGuard.Log(Format('Welcome sync %d ms: areas %d, plugins %d, window %d, ide layout %d, headers %d ms',
          [mLaps[TWelcomeSyncStep.Headers], mLaps[TWelcomeSyncStep.Areas],
          mLaps[TWelcomeSyncStep.Plugins] - mLaps[TWelcomeSyncStep.Areas],
          mLaps[TWelcomeSyncStep.Window] - mLaps[TWelcomeSyncStep.Plugins],
          mLaps[TWelcomeSyncStep.IdeLayout] - mLaps[TWelcomeSyncStep.Window],
          mLaps[TWelcomeSyncStep.Headers] - mLaps[TWelcomeSyncStep.IdeLayout]]));
      end;
    end);
end;

procedure TAtlasIdeWelcome.ShowStart;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      FillBoard(TAtlasIdeWelcomeWindow.Show, True);
    end);
end;

procedure TAtlasIdeWelcome.ShowWhatsNew(AView: TAtlasWhatsNewView);
begin
  if FAreas.News = nil then
  begin
    Exit;
  end;
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      FAreas.ShowNews(AView);
      // Auf der Willkommensseite der IDE zeigt die Karte sich dort; sonst im Fenster.
      if not FSync.ShownIde then
      begin
        ShowStart;
      end;
    end);
end;

procedure TAtlasIdeWelcome.ApplyLayout;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      // Nur auf der Willkommensseite der IDE; ist sie für Atlas aus, gibt es dort nichts anzuordnen.
      if not TAtlasIdeWelcomeIdeLayout.Wanted(Settings) or not FIdeLayout.Place(True) then
      begin
        Exit;
      end;
      // Sync soll nicht ein zweites Mal platzieren.
      FSync.LastLayout := 'atlas';
      SetLayout('atlas');
    end);
end;

procedure TAtlasIdeWelcome.ResetLayout;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      if not FIdeLayout.Unplace(True) then
      begin
        Exit;
      end;
      FSync.LastLayout := 'off';
      SetLayout('off');
    end);
end;

procedure TAtlasIdeWelcome.Customize;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    var
      Client: TAtlasWelcomeFrame;
    begin
      if not FLayouts.CanCustomize then
      begin
        Exit;
      end;
      // Ohne Tafel auf der Willkommensseite der IDE (welcomePage.layout = off oder dort aus) im Fenster.
      Client := TAtlasIdeWelcomePage.Client(BoardId);
      if not FLayouts.Editing and not (Client is TAtlasWelcomeBoardFrame) then
      begin
        ShowStart;
      end;
      FLayouts.SetEditing(not FLayouts.Editing);
    end);
end;

procedure TAtlasIdeWelcome.ThemeChanged;
begin
  TAtlasGuard.Run(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasIdeWelcomePage.ApplyTheme;
      TAtlasIdeWelcomeWindow.ApplyTheme;
      // Farben der Ergebnisliste des Suchfelds (#760).
      FHeaders.UpdateAll;
    end);
end;

end.
