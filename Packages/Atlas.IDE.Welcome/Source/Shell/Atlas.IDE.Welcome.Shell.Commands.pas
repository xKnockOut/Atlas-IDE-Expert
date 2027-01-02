/// <summary>Steuerung der Atlas-Willkommensseite: Willkommensseite der IDE, Fenster „Atlas-Start“, Layout und
/// Bereiche.</summary>
/// <remarks>
/// Steuerung der Atlas-Willkommensseite (#753) mit zwei Orten, unabhängig abschaltbar (#761); welcomePage.enabled aus:
/// keine Plugins, Fenster zu.
/// - Willkommensseite der IDE (welcomePage.ideWelcomePage, Vorgabe an): Sync meldet je eingeschaltetem Bereich ein
///   Plugin an (plus Kopf), im Atlas-Layout (welcomePage.layout = atlas) ein einziges Plugin „Atlas“ mit Kopf und
///   allen Bereichen. ApplyLayout und ResetLayout schalten es um.
/// - Andockbares Fenster „Atlas-Start“: über Ansicht › Atlas-Start, das Atlas-Menü, die Befehlspalette und den Desktop
///   der IDE; mit welcomePage.openOnStart auch beim Start, mit welcomePage.openWhenNoProject (Vorgabe an), sobald das
///   letzte Projekt geschlossen ist (nicht beim Beenden der IDE).
/// Änderungen an Bereichen, Statusfeld und Einstellungen sammelt die Steuerung und arbeitet sie in Flush einmal ab;
/// der Kopf wird nur gezeichnet, wenn sich an ihm etwas ändert. Kamen oder gingen Bereiche, läuft der ganze Abgleich
/// erst im Leerlauf der IDE, damit er nicht in ihr Beenden fällt (#4720).
/// Die Teile stehen je für sich: Quellen der Bereiche (Sicht Atlas.IDE.Welcome.Shell.Areas, angelegt von der
/// Composition), Köpfe und Suchfeld (Atlas.IDE.Welcome.Shell.Headers), „Seite anpassen“
/// (Atlas.IDE.Welcome.Shell.Layouts), Layout der IDE samt Sicherung und Aufräumen
/// (Atlas.IDE.Welcome.Core.IdeLayout) und der Beobachter für welcomePage.openWhenNoProject
/// (Atlas.IDE.Welcome.Shell.ProjectWatch).
/// Die Willkommensseite startet keinen Server und liest nur lokale Daten; einzige Ausnahme ist die Abfrage beim
/// Build-Server (#763, welcomePage.tests.ci, Vorgabe aus).</remarks>
unit Atlas.IDE.Welcome.Shell.Commands;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Status.Lines,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Board,
  Atlas.IDE.Welcome.Page.Hosting.Window,
  Atlas.ToolsApi.Status.Lines,
  Atlas.IDE.Welcome.Page.Hosting.IdePage,
  Atlas.IDE.Welcome.Shell.Search,
  Atlas.IDE.Welcome.Shell.Layouts,
  Atlas.IDE.Welcome.Shell.Areas,
  Atlas.IDE.Welcome.Shell.Headers,
  Atlas.IDE.Welcome.Shell.IdleWork,
  Atlas.IDE.Welcome.Core.IdeLayout,
  Atlas.IDE.Welcome.Shell.ProjectWatch,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sources;

type
  /// <summary>Was die Composition der Seite mitgibt: Teile, die die Steuerung nur über ihre Verträge kennt.
  /// </summary>
  TAtlasIdeWelcomeParts = record
    /// <summary>Quellen der Bereiche mit deren Liste und dem Verzeichnis ihrer Frames;
    /// gehören der Composition und leben länger als die Seite.</summary>
    Areas: TAtlasIdeWelcomeAreas;
    /// <summary>Umgebung für das Layout der Willkommensseite der IDE.</summary>
    IdeLayout: TAtlasIdeLayoutHost;
    /// <summary>Quelle für „Seite anpassen“ zu den Layouts der Seite.</summary>
    Arrange: TFunc<TAtlasIdeWelcomeLayouts, IAtlasWelcomeArrangeSource>;
  end;

  TAtlasIdeWelcome = class;

  /// <summary>Verbindung zur Steuerung für Arbeit, die über die Nachrichtenschleife oder von der IDE kommt.</summary>
  IAtlasWelcomePageLink = interface
    ['{C3A5D0E4-7B52-4C8F-A0E1-94B6D27F3E10}']
    /// <summary>Die Steuerung; nil nach Cut.</summary>
    function Page: TAtlasIdeWelcome;
    /// <summary>Steuerung vergessen; am Anfang ihres Abbaus.</summary>
    procedure Cut;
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
      /// <summary>Abbau läuft: Was jetzt noch eingereiht würde, liefe nach dem Entladen des Moduls.</summary>
      Stopping: Boolean;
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
    // Fenster „Atlas-Start“; nil, solange der Konstruktor es noch nicht angelegt hat.
    FWindow: TAtlasIdeWelcomeWindow;
    // Lebt die Steuerung noch? Methodenreferenzen, die sie überleben können, halten nur diese Verbindung.
    FLink: IAtlasWelcomePageLink;
    // Köpfe: Gruß, Kurzstatus, Suchfeld, Menü „Neu in Atlas“.
    FHeaders: TAtlasIdeWelcomeHeaders;
    FListeners: TListeners;
    FDirty: TDirty;
    FSync: TSyncState;
    FIdeLayout: TAtlasIdeWelcomeIdeLayout;
    // Ganzer Abgleich und „Atlas-Start“ nach dem letzten Projekt: erst im Leerlauf, also nicht beim Beenden.
    FIdleWork: TAtlasIdeWelcomeIdleWork;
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
    /// <summary>Zeichnet die gesammelten Bereiche neu; bei neuen oder weggefallenen Bereichen stattdessen
    /// Sync im Leerlauf.</summary>
    procedure Flush;
    /// <summary>Inhalt für das Plugin APluginId: Kopf, Tafel „Atlas“ oder der Frame des Bereichs.</summary>
    function CreateClient(const APluginId: string; AOwner: TComponent): TAtlasWelcomeFrame;
    /// <summary>Fabrik für den Inhalt des Plugins APluginId; ohne laufende Seite nil.</summary>
    function FactoryOf(const APluginId: string): TAtlasWelcomeClientFactory;
    /// <summary>Tafel im Fenster „Atlas-Start“; nil ohne.</summary>
    function WindowBoard: TAtlasWelcomeBoardFrame;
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
    /// AUnits: Units im Index (-1 unbekannt); AParts: Teile aus der
    /// Composition.</summary>
    constructor Create(const AServerInfo: TFunc<TAtlasServerInfo>; const AIndexing: TAtlasIndexingFunc;
      const AUnits: TFunc<Integer>; const AParts: TAtlasIdeWelcomeParts);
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
  Atlas.Plugin.Status.Registry,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Shell.Settings,
  Atlas.IDE.Welcome.Page.Hosting.Header,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Shell.PageAccess;

type
{$SCOPEDENUMS ON}
  /// <summary>Schritte des Abgleichs, deren Dauer TAtlasIdeWelcome.Sync misst.</summary>
  TWelcomeSyncStep = (Areas, Plugins, Window, IdeLayout, Headers);
{$SCOPEDENUMS OFF}

  TPageLink = class(TInterfacedObject, IAtlasWelcomePageLink)
  private
    FPage: TAtlasIdeWelcome;
  public
    constructor Create(APage: TAtlasIdeWelcome);
    /// <inheritdoc/>
    function Page: TAtlasIdeWelcome;
    /// <inheritdoc/>
    procedure Cut;
  end;

{ TPageLink }

constructor TPageLink.Create(APage: TAtlasIdeWelcome);
begin
  inherited Create;
  FPage := APage;
end;

function TPageLink.Page: TAtlasIdeWelcome;
begin
  Result := FPage;
end;

procedure TPageLink.Cut;
begin
  FPage := nil;
end;

function Settings: TAtlasPluginSettings;
begin
  Result := TAtlasSettings.Current;
end;

{ Hilfen }

function BoardId: string;
begin
  Result := TAtlasWelcomePlugins.PluginId(TAtlasWelcomeIds.cBoard);
end;

/// <summary>Plugins der Willkommensseite der IDE auf AWanted bringen; gebliebene neu füllen, umbenannte eigene
/// Kacheln neu anmelden (die IDE liest den Titel nur dabei). An- und Abmeldungen stehen danach in atlas.log.
/// </summary>
procedure SyncPlugins(ASelf: TAtlasIdeWelcome; const AWanted: TArray<string>);
var
  mRegistered, mRemoved, mAdded: TArray<string>;
  mId, mPlugin, mCaption, mChange: string;
begin
  mAdded := nil;
  mRegistered := TAtlasIdeWelcomePage.Registered;
  mRemoved := TAtlasWelcomePlugins.Stale(mRegistered, AWanted);
  for mPlugin in mRemoved do
  begin
    TAtlasIdeWelcomePage.Unregister(mPlugin);
  end;
  for mId in AWanted do
  begin
    mCaption := ASelf.FAreas.CaptionOf(mId);
    if TAtlasWelcomePlugins.Contains(mRegistered, mId) and
      not TAtlasWelcomePlugins.NeedsNewTitle(mId, TAtlasIdeWelcomePage.CaptionOf(mId), mCaption) then
    begin
      ASelf.RefreshClient(TAtlasIdeWelcomePage.Client(mId));
    end
    else
    begin
      // Fabrik je Kennung über FactoryOf: Eine Closure hier sähe nur die letzte Schleifenvariable.
      TAtlasIdeWelcomePage.Register(mId, mCaption, ASelf.FactoryOf(mId));
      mAdded := mAdded + [mId];
    end;
  end;
  mChange := TAtlasWelcomePlugins.ChangeText(mRemoved, mAdded);
  if mChange <> '' then
  begin
    TAtlasGuard.Log('Welcome sync: ' + mChange);
  end;
end;

/// <summary>„Atlas-Start“, unabhängig von der Willkommensseite der IDE: beim ersten Sync nach Wunsch öffnen,
/// danach nur nachführen; aus = schließen.</summary>
procedure SyncWindow(ASelf: TAtlasIdeWelcome; const ACurrent: TAtlasPluginSettings);
begin
  if not ACurrent.WelcomePage then
  begin
    ASelf.FWindow.Hide;
    Exit;
  end;
  if not ASelf.FSync.Started and TAtlasWelcomeSettings.From(ACurrent).WelcomePageOpenOnStart then
  begin
    ASelf.FWindow.Show;
  end;
  ASelf.FillBoard(ASelf.WindowBoard, True);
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

/// <summary>Kennung AId bei der Steuerung hinter ALink vormerken und einmal Flush einreihen (nur im Hauptthread).
/// </summary>
procedure MarkDirty(const ALink: IAtlasWelcomePageLink; const AId: string);
var
  mLink: IAtlasWelcomePageLink;
  mPage: TAtlasIdeWelcome;
  mFlush: TThreadProcedure;
begin
  mLink := ALink;
  mPage := mLink.Page;
  if (mPage = nil) or not TAtlasWelcomePlugins.Mark(mPage.FDirty.Ids, AId) or mPage.FDirty.Queued then
  begin
    Exit;
  end;
  mPage.FDirty.Queued := True;
  mFlush :=
    procedure
    begin
      if mLink.Page <> nil then
      begin
        mLink.Page.Flush;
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

/// <summary>Zeichnet den Bereich AId überall neu, wo er gerade steht; AWindowBoard: Tafel in „Atlas-Start“, nil
/// ohne.</summary>
procedure UpdateSection(AWindowBoard: TAtlasWelcomeBoardFrame; const AId: string);
var
  mClient: TAtlasWelcomeFrame;
begin
  mClient := TAtlasIdeWelcomePage.Client(TAtlasWelcomePlugins.PluginId(AId));
  if mClient <> nil then
  begin
    mClient.UpdateContent;
  end;
  mClient := TAtlasIdeWelcomePage.Client(BoardId);
  if mClient is TAtlasWelcomeBoardFrame then
  begin
    TAtlasWelcomeBoardFrame(mClient).UpdateSection(AId);
  end;
  if AWindowBoard <> nil then
  begin
    AWindowBoard.UpdateSection(AId);
  end;
end;

/// <summary>Sync der Steuerung hinter ALink; nach ihrem Abbau nichts.</summary>
function SyncCall(const ALink: IAtlasWelcomePageLink): TProc;
var
  mLink: IAtlasWelcomePageLink;
begin
  mLink := ALink;
  Result :=
    procedure
    begin
      if mLink.Page <> nil then
      begin
        mLink.Page.Sync;
      end;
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
  const AIndexing: TAtlasIndexingFunc; const AUnits: TFunc<Integer>;
  const AParts: TAtlasIdeWelcomeParts);
var
  mLink: IAtlasWelcomePageLink;
begin
  inherited Create;
  mLink := TPageLink.Create(Self);
  FLink := mLink;
  FAreas := AParts.Areas;
  CreateHeaders(StatusHooks(AServerInfo, AIndexing, AUnits));
  FIdeLayout := TAtlasIdeWelcomeIdeLayout.Create(AParts.IdeLayout);
  FLayouts := TAtlasIdeWelcomeLayouts.Create(FAreas.Sections, SyncCall(mLink));
  FLayoutsRef := FLayouts;
  FArrange := AParts.Arrange(FLayouts);
  FLayouts.OnAnnounce :=
    procedure(AIds: TArray<string>)
    begin
      if mLink.Page <> nil then
      begin
        mLink.Page.Announce(AIds);
      end;
    end;
  FListeners.Sections := FAreas.Sections.AddListener(
    procedure(AId: string)
    begin
      SectionChanged(AId);
    end);
  FListeners.Status := TAtlasStatusRegistry.Default.AddListener(
    procedure
    begin
      SectionChanged(TAtlasWelcomeIds.cHeader);
    end);
  // Früh anmelden: Die IDE speichert das Fenster im Desktop und legt es beim Laden selbst an (#879).
  FWindow := TAtlasIdeWelcomeWindow.Create(
    procedure(ABoard: TAtlasWelcomeBoardFrame)
    begin
      ABoard.UseRules(TAtlasPageRules.Views);
      FillBoard(ABoard, True);
    end);
  FIdeLayout.CheckPending;
  if not TAtlasWelcomeSettings.IdePageWanted(Settings) then
  begin
    FIdeLayout.Retire;
  end;
  FIdleWork := TAtlasIdeWelcomeIdleWork.Create;
  FProjectWatch := TAtlasIdeWelcomeProjectWatch.Create(FIdleWork,
    procedure
    begin
      if mLink.Page <> nil then
      begin
        mLink.Page.ShowStart;
      end;
    end,
    function: Boolean
    begin
      Result := (FWindow <> nil) and FWindow.Visible;
    end);
end;

destructor TAtlasIdeWelcome.Destroy;
begin
  if FLink <> nil then
  begin
    FLink.Cut;
  end;
  // Zuerst: wartet eine laufende Abfrage des Namens ab; ihr Abschluss erreicht danach nichts mehr.
  if FHeaders <> nil then
  begin
    FHeaders.Stop;
  end;
  FreeAndNil(FProjectWatch);
  FreeAndNil(FIdleWork);
  // Vor den Frames: löst die Suchfelder, die noch leben.
  FreeAndNil(FSearch);
  FAreas.Sections.RemoveListener(FListeners.Sections);
  TAtlasStatusRegistry.Default.RemoveListener(FListeners.Status);
  FAreas.Stop;
  // Beim Beenden der IDE: Hat die IDE ihr Layout aus dem Speicher zurückgeschrieben, gilt die Marke weiter.
  TAtlasIdeWelcomePage.RemoveAll;
  FreeAndNil(FWindow);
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
var
  mLink: IAtlasWelcomePageLink;
begin
  mLink := FLink;
  FHeaders := TAtlasIdeWelcomeHeaders.Create(AStatus, FAreas,
    function: TAtlasIdeWelcomeSearch
    begin
      Result := FSearch;
    end,
    function: TAtlasWelcomeBoardFrame
    begin
      Result := WindowBoard;
    end,
    procedure
    begin
      // Der Name ist da: Kopf neu zeichnen, solange die Steuerung lebt.
      if mLink.Page <> nil then
      begin
        mLink.Page.SectionChanged(TAtlasWelcomeIds.cHeader);
      end;
    end);
end;

function TAtlasIdeWelcome.WindowBoard: TAtlasWelcomeBoardFrame;
begin
  Result := nil;
  if FWindow <> nil then
  begin
    Result := FWindow.ExistingBoard;
  end;
end;

procedure TAtlasIdeWelcome.Announce(const AIds: TArray<string>);
var
  mItems: TArray<TAtlasWhatsNewItem>;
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
    if not FAreas.Sections.Find(mId, mSection) then
    begin
      Continue;
    end;
    mItems := mItems + [FLayouts.NewsItemOf(mSection)];
  end;
  FAreas.AnnounceNews(mItems);
end;

procedure TAtlasIdeWelcome.SectionChanged(const AId: string);
var
  mId: string;
  mCollect: TThreadProcedure;
  mLink: IAtlasWelcomePageLink;
begin
  if FDirty.Stopping then
  begin
    Exit;
  end;
  mId := AId;
  mLink := FLink;
  // Beobachter melden auch aus Hintergrund-Threads; gesammelt und gezeichnet wird im Hauptthread.
  mCollect :=
    procedure
    begin
      MarkDirty(mLink, mId);
    end;
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomeUpdates, mCollect);
end;

procedure TAtlasIdeWelcome.Flush;
const
  cSyncWork = 'sync';
var
  mIds: TArray<string>;
begin
  FDirty.Queued := False;
  mIds := FDirty.Ids;
  FDirty.Ids := nil;
  // Bereiche kamen hinzu, fielen weg oder wurden ein- oder ausgeschaltet. Nicht sofort: Das Schließen der Projekte
  // beim Beenden löst das auch aus, und die IDE baut ihre Willkommensseite dann schon ab (#4720).
  if TAtlasWelcomePlugins.NeedsSync(mIds) then
  begin
    FIdleWork.Put(cSyncWork, SyncCall(FLink));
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
          UpdateSection(WindowBoard, Item);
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
  mId := TAtlasWelcomePlugins.SectionOf(APluginId);
  if SameText(mId, TAtlasWelcomeIds.cHeader) then
  begin
    mHeader := TAtlasWelcomeHeaderFrame.Create(AOwner);
    mHeader.UseRules(TAtlasPageRules.Views.Header, TAtlasPageRules.Views.Search);
    FHeaders.Fill(mHeader);
    Result := mHeader;
  end
  else if SameText(mId, TAtlasWelcomeIds.cBoard) then
  begin
    mBoard := TAtlasWelcomeBoardFrame.Create(AOwner);
    mBoard.UseRules(TAtlasPageRules.Views);
    FillBoard(mBoard, False);
    Result := mBoard;
  end
  else
  begin
    // Die IDE zeigt den Titel im Rahmen; der Bereich selbst ohne Titelzeile.
    mView := FAreas.Views.CreateView(mId, AOwner);
    if mView <> nil then
    begin
      mView.ShowTitle := False;
    end;
    Result := mView;
  end;
end;

function TAtlasIdeWelcome.FactoryOf(const APluginId: string): TAtlasWelcomeClientFactory;
var
  mLink: IAtlasWelcomePageLink;
begin
  mLink := FLink;
  Result :=
    function(AOwner: TComponent): TAtlasWelcomeFrame
    begin
      Result := nil;
      if mLink.Page <> nil then
      begin
        Result := mLink.Page.CreateClient(APluginId, AOwner);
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
    mLayout := TAtlasPageRules.Layouts.MovedToTop(mLayout, TAtlasWelcomeIds.cNews);
  end;
  ABoard.Header.Visible := TAtlasWelcomeSettings.Current.WelcomePageHeader;
  FHeaders.Fill(ABoard.Header);
  FHeaders.AttachMenu(ABoard);
  ABoard.AutoFold := AFold;
  ABoard.Source := FArrange;
  ABoard.Factories := FAreas.Views;
  ABoard.Rebuild(FAreas.Sections.Visible, mLayout, mLayout.Columns);
end;

procedure TAtlasIdeWelcome.SetLayout(const AValue: string);
begin
  // Eine Änderung meldet OnChanged; die Komposition ruft daraufhin Sync.
  if not TAtlasWelcomeSettings.ChangeLayout(AValue) then
  begin
    Sync;
  end;
end;

procedure TAtlasIdeWelcome.BeginStop;
begin
  FDirty.Stopping := True;
  FIdleWork.Clear;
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
      mIdePage := TAtlasWelcomeSettings.IdePageWanted(mCurrent) and TAtlasIdeWelcomePage.Available;
      SyncPlugins(Self, FAreas.WantedPlugins(mCurrent, mIdePage));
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
      FillBoard(FWindow.Show, True);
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
      if not TAtlasWelcomeSettings.IdePageWanted(Settings) or not FIdeLayout.Place(True) then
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
      FWindow.ApplyTheme;
      // Farben der Ergebnisliste des Suchfelds (#760).
      FHeaders.UpdateAll;
    end);
end;

end.
