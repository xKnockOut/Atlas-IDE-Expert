/// <summary>Brotkrumenleiste in der IDE: über jedem Editor der Pfad zur Stelle der Schreibmarke mit
/// Sprungmenüs.</summary>
/// <remarks>
/// Brotkrumenleiste (#590) in der IDE:
/// - Über dem Editor jedes Editorfensters steht eine Leiste
///   (TAtlasBreadcrumbBar, alTop im Eltern-Steuerelement des Editors
///   „Editor“). Fenster, die später aufgehen, bekommen sie beim nächsten Takt.
/// - Ein Zeitgeber (150 ms, nur mit offenem Quelltext-Editor laut
///   TAtlasIdeOpenWatch) rechnet für die aktive Ansicht den Pfad am Caret
///   aus dem Stand von TAtlasIdeOutlineCache (gemeinsam mit dem
///   Gliederungsfenster #537): Caret-Bewegung löst nie eine Serveranfrage
///   aus, nach Änderungen fragt der Cache erst nach einer Tipppause. Bei
///   Syntaxfehlern bleibt der letzte gültige Stand.
/// - Klick auf ein Glied (bzw. ↓/Enter mit Fokus) öffnet das Sprungmenü als
///   Atlas-Popup unter dem Glied: Geschwister in Quelltextreihenfolge, das
///   aktuelle gewählt, Filter mit Wortgrenzen-Suche bei jedem Tastendruck.
///   Enter springt zur Implementierung (ohne Rumpf zur Deklaration),
///   Umschalt+Enter zur Deklaration.
/// - Klick auf „›“ hinter einem Glied öffnet dasselbe Menü mit seinen Kindern
///   (Mitglieder des Typs, lokale Routinen, beim Unit-Glied alles auf
///   Unit-Ebene). Strg+Klick auf ein Glied springt zur Implementierung,
///   Strg+Umschalt+Klick zur Deklaration, beim Unit-Glied an den Anfang.
/// - Focus (keys.breadcrumbs, Vorgabe Strg+Umschalt+.) setzt den Fokus auf
///   das letzte Glied der aktiven Leiste; Esc gibt ihn an den Editor zurück.
/// - editor.breadcrumbs aus entfernt alle Leisten, editor.breadcrumbsShowUnit
///   setzt den Unit-Namen als erstes Glied, editor.breadcrumbsVisibility den
///   Sichtbarkeitsabschnitt hinter den Typ (#1759). Dessen Menü listet die
///   Abschnitte des Typs; Enter springt zum Schlüsselwort.
///   editor.breadcrumbsMemberBlocks setzt den Unterblock (const, type,
///   class var) dahinter (#1767).
/// - Im Menü des Sichtbarkeitsglieds stehen je Abschnitt Marke und
///   Mitgliederzahl (editor.breadcrumbsSectionCounts), dahinter „Neue Zeile
///   am Ende von …“ (editor.breadcrumbsSectionAppend) und „Abschnitt
///   anlegen: …“ für fehlende Abschnitte (editor.breadcrumbsSectionCreate,
///   #1768); geändert wird über TAtlasIdeSectionEdit.
/// - Rechtsklick, Menütaste oder Umschalt+F10 auf ein Glied öffnet das
///   Kontextmenü TAtlasIdeCrumbMenu (editor.breadcrumbsContextMenu, #1786):
///   kopieren, Verwendungen suchen, Umbenennen, Komponente im Designer
///   (Haken der Komposition aus dem Konstruktor).
/// - Überladungen (editor.breadcrumbsOverloads, #1784): Das Glied trägt den
///   Zähler „(2/3)“; Klick darauf öffnet „Überladungen von …“ mit Parametern
///   und Zeile, Enter springt zur Implementierung, Umschalt+Enter zur
///   Deklaration. Im Geschwistermenü stehen Überladungen mit Parametern,
///   gekürzt; der Hinweis über der Zeile zeigt die volle Liste.
/// - Interface-Marke (editor.breadcrumbsInterfaces, #1785): Methodenglieder
///   tragen „[IKunde]“ für die Interface-Methoden, die sie erfüllen. Die
///   Angaben holt TAtlasIdeOutlineCache mit der Gliederung
///   (atlas.server.interfaceMethods), nie bei Caret-Bewegung. Klick auf die
///   Marke öffnet „Erfüllt“ mit Unit und Zeile; Enter springt zur Deklaration
///   im Interface, auch in anderen Units.
/// - Kennzahlen-Karte (editor.breadcrumbsMetrics, #1787): Methoden- und
///   Typglieder zeigen nach der Tooltip-Verzögerung bzw. mit Strg+I die Karte
///   aus TAtlasIdeCrumbCard. Die Metriken kommen über TAtlasCrumbCardHooks aus
///   dem Abruf von Base (dieselben wie Metrik-Linse und Statusleiste); die
///   Leiste meldet dort nur Bedarf an und fragt nichts selbst.
/// - Eigene Sicherung TAtlasFeature.Breadcrumbs: Fehler anderer Editorfunktionen
///   schalten die Leiste nicht still ab.
///   Löst die eigene Sicherung aus, sagt die Leiste das, statt stehen zu
///   bleiben; nach „Abgeschaltete Funktionen einschalten“ läuft sie weiter.
/// - editor.breadcrumbsIdeColors: Fläche und Schrift wie die Werkzeugleisten
///   des IDE-Themas (TAtlasIdeStyle.ChromeColors), sonst Atlas-Palette.
/// - editor.breadcrumbsHideIdeToolbar: Die Navigationsleiste der IDE („Typ
///   suchen“/„Methode suchen“) ist ausgeblendet, solange die Leiste an ist;
///   aus oder beim Entladen kommt sie zurück. Ausgeblendet wird über die
///   IDE-Option „Navigationssymbolleiste anzeigen“ (TAtlasIdeNavigationOption).
///   Nur wenn die IDE keine solche Option hat, hängt
///   TAtlasNavigationToolbar die Leiste um (Netz).
/// - Anlegen je Editorfenster, Wächter, Freigabe nach der Sperre durch die
///   IDE, Protokoll des Sperrenden und Abbau übernimmt TAtlasEditorBarHost
///   (#1248). Bei ausgelöster Sicherung bleiben die Leisten stehen und sagen
///   „abgeschaltet“ (ShowDisabled), statt zu verschwinden.
/// - Die Sprungmenüs selbst baut TAtlasIdeCrumbLists; hier bleiben Leisten, Stand, Sprung, Karte und Diagnose.
/// - Das Objekt gehört der Kompositionswurzel; seine Freigabe entfernt alle Leisten.
/// Abgrenzung zum mitlaufenden Kopf (#506) und zum Gliederungsfenster (#537):
/// docs/architektur/Plugin-Editor.md. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.Outline.Hosting.Breadcrumbs;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Outline.Hosting.CrumbCard,
  Atlas.IDE.Base.Outline.Hosting.CrumbMenu;

type
  /// <summary>Metriken für die Kennzahlen-Karte (#1787), aus der Komposition.</summary>
  TAtlasCrumbCardHooks = record
    Metrics: TAtlasCrumbMetricsFunc;
    /// <summary>Bedarf an den Metriken an- oder abmelden.</summary>
    WantMetrics: TProc<Boolean>;
  end;

  TAtlasIdeBreadcrumbs = class
  private
    /// <summary>Leisten, Takt und Karte; nil, solange editor.breadcrumbs aus ist.</summary>
    FState: TObject;
    FMenuHooks: TAtlasCrumbMenuHooks;
    FCardHooks: TAtlasCrumbCardHooks;
    FWantsMetrics: Boolean;
    /// <summary>Meldet dem Abruf der Metriken, ob die Leiste sie braucht; nur bei einer Änderung.</summary>
    procedure WantMetrics;
  public
    /// <summary>Den Server fragt TAtlasIdeOutlineCache (vorher installieren). AMenuHooks bedienen das
    /// Kontextmenü (#1786), ACardHooks die Kennzahlen-Karte (#1787).</summary>
    constructor Create(const AMenuHooks: TAtlasCrumbMenuHooks; const ACardHooks: TAtlasCrumbCardHooks);
    /// <summary>Entfernt alle Leisten.</summary>
    destructor Destroy; override;
    /// <summary>Übernimmt die Einstellungen: aus entfernt alle Leisten, an legt den Zustand an bzw. setzt ihn
    /// zurück.</summary>
    procedure ApplySettings;
    /// <summary>Übernimmt die Farben des IDE-Themas in alle Leisten.</summary>
    procedure ThemeChanged;
    /// <summary>Fokus auf das letzte Glied der Leiste über dem aktiven Editor.</summary>
    procedure Focus;
    /// <summary>Ist die Leiste eingeschaltet (für Palette und Tastenkürzel)?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Braucht die Leiste gerade die erfüllten Interface-Methoden (Interface-Marke, #1785)?</summary>
    function WantsInterfaces: Boolean;
  end;

implementation

uses
  Winapi.Windows,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Outline.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.CrumbPlan,
  Atlas.Plugin.Outline.Interfaces,
  Atlas.IDE.Base.Outline.Hosting.Strings,
  Atlas.Vcl.Outline.Breadcrumbs,
  Atlas.IDE.Base.Outline.Hosting.NavigationHiding,
  Atlas.IDE.Base.Outline.Hosting.CrumbProbe,
  Atlas.IDE.Base.Outline.Hosting.CrumbLists,
  Atlas.ToolsApi.EditorBars.Host,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.ToolsApi.Editor.Windows;

const
  cTickMs = 150;

type
  /// <summary>Wovon der gezeigte Pfad abhängt: Stand der Gliederung und Einstellungen der Leiste.</summary>
  TBreadcrumbsKey = record
    Status: TAtlasOutlineStatus;
    Path: TAtlasCrumbKey;
  end;

  TBreadcrumbsState = class
  private
    FTimer: TTimer;
    FHost: TAtlasEditorBarHost;
    /// <summary>Datei, Gliederung, Zeilen und Caret des gezeigten Pfads.</summary>
    FSource: TAtlasCrumbSource;
    /// <summary>Für den Pfad ausgewerteter Text, je Stand der Gliederung einmal (Remember).</summary>
    FText: TAtlasCrumbText;
    FKey: TBreadcrumbsKey;
    FInterfaces: TAtlasInterfaceMethods;
    FShown: Boolean;
    FActiveBar: TAtlasBreadcrumbBar;
    /// <summary>Navigationsleiste der IDE ausblenden, solange die Leiste an ist.</summary>
    FNavigation: TAtlasIdeNavigationHiding;
    /// <summary>Diagnose, warum die Leiste keine Maus bekommt.</summary>
    FProbe: TAtlasIdeCrumbProbe;
    /// <summary>Zeigen die Leisten gerade den Hinweis „abgeschaltet“?</summary>
    FDisabled: Boolean;
    /// <summary>Kennzahlen-Karte (#1787); erst beim ersten Zeigen angelegt.</summary>
    FCard: TAtlasIdeCrumbCard;
    /// <summary>Kontextmenü der Glieder (#1786).</summary>
    FMenu: TAtlasIdeCrumbMenu;
    /// <summary>Metriken für FCard.</summary>
    FMetrics: TAtlasCrumbMetricsFunc;
    /// <summary>Gilt bis zur Freigabe; eingereihte Menüs prüfen sie.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch: ohne Quelltext-Editor ruht der Takt.</summary>
    FOpenHandle: Integer;
    procedure OpenChanged;
    function HasCard(ABar: TAtlasBreadcrumbBar; AIndex: Integer): Boolean;
    procedure ShowCard(ABar: TAtlasBreadcrumbBar; AIndex: Integer; const APoint: TPoint);
    procedure HideCard;
    procedure Tick(Sender: TObject);
    procedure ShowDisabled;
    procedure EnsureBars;
    function CreateBar: TAtlasBreadcrumbBar;
    class procedure Place(ABar: TAtlasBreadcrumbBar; AParent: TWinControl); static;
    /// <summary>Sprungmenü AList am Glied AIndex, solange ABar die aktive Leiste ist.</summary>
    procedure Open(AList: TAtlasCrumbList; ABar: TAtlasBreadcrumbBar; AIndex: Integer; const APoint: TPoint);
    procedure ContextMenu(ABar: TAtlasBreadcrumbBar; AIndex: Integer; const APoint: TPoint);
    procedure Jump(ABar: TAtlasBreadcrumbBar; AIndex: Integer; ADeclaration: Boolean);
    procedure Later(ABar: TAtlasBreadcrumbBar; const AAction: TProc);
    function Remember(ABar: TAtlasBreadcrumbBar; const ASnapshot: TAtlasOutlineSnapshot): Boolean;
  public
    /// <summary>AMenuHooks bedienen das Kontextmenü, AMetrics die Kennzahlen-Karte.</summary>
    constructor Create(const AMenuHooks: TAtlasCrumbMenuHooks; const AMetrics: TAtlasCrumbMetricsFunc);
    destructor Destroy; override;
    procedure Removed(ABar: TControl);
    procedure Reset;
    procedure Update;
    procedure ApplyTheme;
    function ActiveBar: TAtlasBreadcrumbBar;
  end;

function Active: Boolean;
begin
  Result := TAtlasSettings.Current.Breadcrumbs and not TAtlasGuard.Disabled(TAtlasFeature.Breadcrumbs);
end;

{ TBreadcrumbsState }

constructor TBreadcrumbsState.Create(const AMenuHooks: TAtlasCrumbMenuHooks; const AMetrics: TAtlasCrumbMetricsFunc);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FMetrics := AMetrics;
  FHost := TAtlasEditorBarHost.Create('Brotkrumen', TAtlasFeature.Breadcrumbs,
    function(AEditorParent: TWinControl): TControl
    begin
      Result := CreateBar;
    end,
    procedure(ABar: TControl; AEditorParent: TWinControl)
    begin
      Place(TAtlasBreadcrumbBar(ABar), AEditorParent);
    end);
  FHost.OnRemoved := Removed;
  // Im Formular-Designer hat der Pfad des Carets keinen Nutzen; dort steht die Designer-Leiste (#1442).
  FHost.Placement.ShowIn := TAtlasEditorBarView.Code;
  FNavigation := TAtlasIdeNavigationHiding.Create;
  FProbe := TAtlasIdeCrumbProbe.Create;
  FCard := TAtlasIdeCrumbCard.Create;
  FMenu := TAtlasIdeCrumbMenu.Create(AMenuHooks);
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  // Nur mit offenem Quelltext-Editor: Die Leiste steht nur in der Code-Ansicht (ShowIn), auf der Willkommensseite
  // lief der Takt sonst ohne Arbeit weiter.
  FOpenHandle := TAtlasIdeOpenWatch.Register(OpenChanged);
  FTimer.Enabled := TAtlasIdeOpenWatch.EditorOpen;
  Reset;
end;

destructor TBreadcrumbsState.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Kill;
  end;
  TAtlasIdeOpenWatch.Unregister(FOpenHandle);
  FTimer.Free;
  FCard.Free;
  FProbe.Free;
  // Navigationsleisten der IDE wieder zeigen: Option zurück, wenn Atlas sie ausgeschaltet hatte, bzw. zurückhängen.
  FNavigation.Free;
  FMenu.Free;
  FHost.Free;
  inherited Destroy;
end;

function TBreadcrumbsState.HasCard(ABar: TAtlasBreadcrumbBar; AIndex: Integer): Boolean;
begin
  Result := TAtlasSettings.Current.BreadcrumbsMetrics and (ABar = FActiveBar) and (AIndex >= 0) and
    (AIndex <= High(ABar.Crumbs)) and TAtlasIdeCrumbCard.HasCard(FSource, ABar.Crumbs[AIndex].Node);
end;

/// <summary>Karte aus den Metriken der Datei; ohne Metriken nur die Kopfzeile (#1787).</summary>
procedure TBreadcrumbsState.ShowCard(ABar: TAtlasBreadcrumbBar; AIndex: Integer; const APoint: TPoint);
begin
  if HasCard(ABar, AIndex) then
  begin
    FCard.Show(FSource, ABar.Crumbs[AIndex].Node, FMetrics, APoint);
  end;
end;

procedure TBreadcrumbsState.HideCard;
begin
  FCard.Hide;
end;

procedure TBreadcrumbsState.OpenChanged;
begin
  if TAtlasIdeOpenWatch.EditorOpen then
  begin
    FTimer.Enabled := True;
    Exit;
  end;
  // Letzter Quelltext-Editor zu: ein letzter Takt blendet die Leisten aus (Ansicht Code), danach Ruhe.
  FTimer.Enabled := False;
  HideCard;
  Tick(nil);
end;

procedure TBreadcrumbsState.Tick(Sender: TObject);
begin
  if not TAtlasSettings.Current.Breadcrumbs then
  begin
    Exit;
  end;
  if TAtlasGuard.Disabled(TAtlasFeature.Breadcrumbs) then
  begin
    ShowDisabled;
    Exit;
  end;
  if FDisabled then
  begin
    // Wieder eingeschaltet: alles neu zeichnen.
    FDisabled := False;
    FShown := False;
    FSource.Line := -1;
    FSource.Character := -1;
    TAtlasGuard.Log('Brotkrumen: wieder eingeschaltet');
  end;
  TAtlasGuard.Run(TAtlasFeature.Breadcrumbs,
    procedure
    begin
      Update;
      FProbe.Check(FActiveBar);
    end);
end;

/// <summary>Nach ausgelöster Sicherung einmal den Hinweis in alle Leisten schreiben; sonst bliebe die Leiste mit
/// dem letzten Pfad stehen und reagierte auf keinen Klick.</summary>
procedure TBreadcrumbsState.ShowDisabled;
begin
  if FDisabled then
  begin
    Exit;
  end;
  FDisabled := True;
  TAtlasGuard.Log('Brotkrumen: durch die Sicherung abgeschaltet');
  // Je Leiste abgesichert (Host): Läuft außerhalb von TAtlasGuard.Run, nichts darf in die IDE durchschlagen.
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasBreadcrumbBar(ABar).EmptyText := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsDisabled);
      TAtlasBreadcrumbBar(ABar).SetCrumbs(nil);
    end);
end;

/// <summary>Hinweistexte der Leiste aus den Texten der Gliederung.</summary>
function BarTexts: TAtlasCrumbBarSetup;
begin
  Result := Default(TAtlasCrumbBarSetup);
  Result.CrumbHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsCrumbHint);
  Result.SeparatorHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsChildrenHint);
  Result.MarkHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsMarkHint);
  Result.OverloadHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsOverloadsHint);
  Result.InterfaceHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsInterfacesHint);
  Result.InterfaceKeyHint := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsInterfacesKey);
end;

/// <summary>Menü am Glied erst nach dem Klick öffnen (siehe Later); AOpen bekommt Glied und Stelle.</summary>
function Deferred(AState: TBreadcrumbsState; ABar: TAtlasBreadcrumbBar;
  const AOpen: TProc<Integer, TPoint>): TAtlasCrumbMenuEvent;
begin
  Result :=
    procedure(AIndex: Integer; const APoint: TPoint)
    var
      At: TPoint;
    begin
      At := APoint;
      AState.Later(ABar,
        procedure
        begin
          AOpen(AIndex, At);
        end);
    end;
end;

/// <summary>Sprungmenü AList am Glied, nach dem Klick geöffnet.</summary>
function ListEvent(AState: TBreadcrumbsState; ABar: TAtlasBreadcrumbBar; AList: TAtlasCrumbList): TAtlasCrumbMenuEvent;
begin
  Result := Deferred(AState, ABar,
    procedure(AIndex: Integer; APoint: TPoint)
    begin
      AState.Open(AList, ABar, AIndex, APoint);
    end);
end;

/// <summary>Kennzahlen-Karte (#1787) an den Gliedern von ABar in ASetup eintragen.</summary>
procedure AddCardEvents(AState: TBreadcrumbsState; ABar: TAtlasBreadcrumbBar; var ASetup: TAtlasCrumbBarSetup);
begin
  ASetup.HasCard :=
    function(AIndex: Integer): Boolean
    begin
      Result := AState.HasCard(ABar, AIndex);
    end;
  ASetup.OnShowCard :=
    procedure(AIndex: Integer; const APoint: TPoint)
    var
      At: TPoint;
    begin
      At := APoint;
      TAtlasGuard.Run(TAtlasFeature.Breadcrumbs,
        procedure
        begin
          AState.ShowCard(ABar, AIndex, At);
        end);
    end;
  ASetup.OnHideCard :=
    procedure
    begin
      AState.HideCard;
    end;
end;

procedure TBreadcrumbsState.EnsureBars;
var
  mServices: INTAEditorServices;
  mIndex: Integer;
begin
  FHost.Ensure;
  if not Supports(BorlandIDEServices, INTAEditorServices, mServices) then
  begin
    Exit;
  end;
  // Die IDE legt die Navigationsleiste je Fenster an; neue Fenster beim nächsten Takt.
  for mIndex := 0 to mServices.EditWindowCount - 1 do
  begin
    if TAtlasIdeEditorWindows.EditorOf(mServices.EditWindow[mIndex]) <> nil then
    begin
      FNavigation.ApplyTo(mServices.EditWindow[mIndex].Form);
    end;
  end;
end;

/// <summary>Eigene Methode: Jede Leiste braucht ihre eigene gefangene Variable. Einordnen und Wächter: Host.</summary>
function TBreadcrumbsState.CreateBar: TAtlasBreadcrumbBar;
var
  mBar: TAtlasBreadcrumbBar;
  mHost: TAtlasEditorBarHost;
  mSetup: TAtlasCrumbBarSetup;
begin
  mBar := TAtlasBreadcrumbBar.Create(nil);
  mHost := FHost;
  mBar.SetColors(TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors));
  mBar.EmptyText := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsEmpty);
  mSetup := BarTexts;
  mSetup.OnOpenMenu := ListEvent(Self, mBar, TAtlasCrumbList.Siblings);
  mSetup.OnOpenChildren := ListEvent(Self, mBar, TAtlasCrumbList.Children);
  mSetup.OnOpenOverloads := ListEvent(Self, mBar, TAtlasCrumbList.Overloads);
  mSetup.OnOpenInterfaces := ListEvent(Self, mBar, TAtlasCrumbList.Interfaces);
  mSetup.OnContextMenu := Deferred(Self, mBar,
    procedure(AIndex: Integer; APoint: TPoint)
    begin
      ContextMenu(mBar, AIndex, APoint);
    end);
  mSetup.OnJump :=
    procedure(AIndex: Integer; ADeclaration: Boolean)
    begin
      TAtlasGuard.Run(TAtlasFeature.Breadcrumbs,
        procedure
        begin
          Jump(mBar, AIndex, ADeclaration);
        end);
    end;
  mSetup.OnLeave :=
    procedure
    begin
      TAtlasIdeEditorWindows.FocusEditor(mBar);
    end;
  AddCardEvents(Self, mBar, mSetup);
  mBar.Setup := mSetup;
  mBar.OnDisabled :=
    procedure(ASender: TObject)
    begin
      mHost.Disabled(ASender);
    end;
  Result := mBar;
end;

class procedure TBreadcrumbsState.Place(ABar: TAtlasBreadcrumbBar; AParent: TWinControl);
begin
  if ABar.Parent = AParent then
  begin
    Exit;
  end;
  // Über dem Editor: zuerst ganz oben einhängen, dann oben ausrichten.
  ABar.Top := 0;
  ABar.Align := alTop;
  ABar.Parent := AParent;
end;

procedure TBreadcrumbsState.Open(AList: TAtlasCrumbList; ABar: TAtlasBreadcrumbBar; AIndex: Integer;
  const APoint: TPoint);
begin
  if (ABar = FActiveBar) and (AIndex >= 0) and (AIndex <= High(ABar.Crumbs)) then
  begin
    TAtlasIdeCrumbLists.Open(AList, FSource, ABar, AIndex, APoint);
  end;
end;

/// <summary>Ob ABar beim Stand AStatus einen Pfad zeigt; sonst steht der passende Hinweis darin (beim Warten
/// bleibt der alte Pfad).</summary>
function ShowsPath(ABar: TAtlasBreadcrumbBar; AStatus: TAtlasOutlineStatus): Boolean;
begin
  Result := False;
  case AStatus of
    TAtlasOutlineStatus.NoFile:
      begin
        ABar.EmptyText := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsEmpty);
        ABar.SetCrumbs(nil);
      end;
    TAtlasOutlineStatus.NoServer:
      begin
        ABar.EmptyText := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.OutlineNoServer);
        ABar.SetCrumbs(nil);
      end;
    TAtlasOutlineStatus.Waiting:
      // Alter Pfad bleibt stehen, bis die Gliederung da ist.
      Result := False;
  else
    Result := True;
  end;
end;

/// <summary>Caret der Ansicht AView als Zeile und Zeichen (0-basiert); False ohne gültige Zeile.</summary>
function CaretOf(const AView: IOTAEditView; out ALine, ACharacter: Integer): Boolean;
var
  mCursor: TOTAEditPos;
begin
  mCursor := AView.CursorPos;
  ALine := mCursor.Line - 1;
  ACharacter := 0;
  Result := mCursor.Line >= 1;
  if Result then
  begin
    ACharacter := TLspSession.ColumnToIndex(TAtlasEditorBuffer.LineText(AView, mCursor.Line), mCursor.Col,
      TAtlasEditorBuffer.TabWidth(AView.Buffer));
  end;
end;

/// <summary>Kontextmenü am Glied AIndex (#1786); nur mit editor.breadcrumbsContextMenu.</summary>
procedure TBreadcrumbsState.ContextMenu(ABar: TAtlasBreadcrumbBar; AIndex: Integer; const APoint: TPoint);
begin
  if (ABar <> FActiveBar) or (FSource.FileName = '') or not TAtlasSettings.Current.BreadcrumbsContextMenu then
  begin
    Exit;
  end;
  FMenu.Show(APoint, TAtlasCrumbMenuFile.Create(FSource.FileName, FSource.Nodes, FSource.Lines), ABar.Crumbs,
    AIndex);
end;

procedure TBreadcrumbsState.Jump(ABar: TAtlasBreadcrumbBar; AIndex: Integer; ADeclaration: Boolean);
var
  mJump: TAtlasCrumbJump;
begin
  if (ABar <> FActiveBar) or (AIndex < 0) or (AIndex > High(ABar.Crumbs)) or (FSource.FileName = '') then
  begin
    Exit;
  end;
  TAtlasGuard.Log(Format('Brotkrumen: Sprung zu Glied %d', [AIndex]));
  mJump := TAtlasCrumbPlan.Jump(FSource.Nodes, ABar.Crumbs[AIndex], ADeclaration);
  case mJump.Kind of
    TAtlasCrumbJumpKind.FileStart:
      TAtlasIdeNavigation.GoToLocation(FSource.FileName, 0, 0);
    TAtlasCrumbJumpKind.Place:
      TAtlasIdeNavigation.GoToLocation(FSource.FileName, mJump.Line, mJump.Character);
  else
    // None: kein Ziel.
  end;
end;

/// <summary>Menü erst nach dem Klick öffnen: Die IDE holt den Fokus in den Editor zurück; ein sofort geöffnetes
/// Menü verlöre die Aktivierung und ginge gleich wieder zu. Läuft nur, wenn Zustand und Leiste dann noch
/// leben.</summary>
procedure TBreadcrumbsState.Later(ABar: TAtlasBreadcrumbBar; const AAction: TProc);
var
  mAlive: IAtlasRequestAlive;
  mBar: TAtlasBreadcrumbBar;
  mAction: TProc;
begin
  TAtlasGuard.Log('Brotkrumen: Klick, Menü folgt');
  mAlive := FAlive;
  mBar := ABar;
  mAction := AAction;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Breadcrumbs,
    procedure
    begin
      if not mAlive.Alive or not FHost.Contains(mBar) then
      begin
        Exit;
      end;
      mAction();
    end);
end;

/// <summary>Stand ASnapshot und Leiste ABar übernehmen; True, wenn sich gegenüber dem letzten Stand etwas
/// geändert hat (dann ist der Pfad neu zu bilden).</summary>
function TBreadcrumbsState.Remember(ABar: TAtlasBreadcrumbBar; const ASnapshot: TAtlasOutlineSnapshot): Boolean;
var
  mKey: TAtlasCrumbKey;
  mLines: TArray<string>;
begin
  mKey := TAtlasCrumbKey.Create(ASnapshot.FileName, ASnapshot.Stamp, TAtlasSettings.Current);
  Result := not FShown or (ABar <> FActiveBar) or (ASnapshot.Status <> FKey.Status) or not mKey.Same(FKey.Path);
  if (ASnapshot.Stamp <> FKey.Path.Stamp) or (Pointer(ASnapshot.Nodes) <> Pointer(FSource.Nodes)) then
  begin
    mLines := FSource.Lines;
    if ASnapshot.Stamp <> FKey.Path.Stamp then
    begin
      mLines := TTextLines.SplitLines(ASnapshot.Text);
    end;
    FText := TAtlasBreadcrumbs.Prepare(ASnapshot.Nodes, mLines);
    FSource.Lines := mLines;
  end;
  FShown := True;
  FActiveBar := ABar;
  FKey.Status := ASnapshot.Status;
  FSource.FileName := ASnapshot.FileName;
  FKey.Path := mKey;
  FSource.Nodes := ASnapshot.Nodes;
  FInterfaces := ASnapshot.Interfaces;
end;

procedure TBreadcrumbsState.Removed(ABar: TControl);
begin
  if FActiveBar = ABar then
  begin
    FActiveBar := nil;
    FShown := False;
  end;
end;

procedure TBreadcrumbsState.Reset;
begin
  FSource.FileName := '';
  FKey.Path.Stamp := 0;
  FShown := False;
  HideCard;
  FSource.Line := -1;
  FSource.Character := -1;
  // Farben und Navigationsleiste der IDE nach geänderten Einstellungen.
  ApplyTheme;
  FNavigation.Apply;
end;

procedure TBreadcrumbsState.Update;
var
  mBar: TAtlasBreadcrumbBar;
  mView: IOTAEditView;
  mSnapshot: TAtlasOutlineSnapshot;
  mLine, mCharacter: Integer;
  mChanged: Boolean;
  mRequest: TAtlasCrumbRequest;
  mInterfaces: TAtlasInterfaceMethods;
begin
  EnsureBars;
  mBar := ActiveBar;
  if mBar = nil then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.ActiveView;
  mSnapshot := TAtlasIdeOutlineCache.Refresh(mView);
  mChanged := Remember(mBar, mSnapshot);
  if not ShowsPath(mBar, mSnapshot.Status) or not CaretOf(mView, mLine, mCharacter) then
  begin
    Exit;
  end;
  if not mChanged and (mLine = FSource.Line) and (mCharacter = FSource.Character) then
  begin
    Exit;
  end;
  FSource.Line := mLine;
  FSource.Character := mCharacter;
  mBar.EmptyText := TAtlasOutlineStrings.Text(TAtlasOutlineTextId.BreadcrumbsEmpty);
  mRequest := TAtlasCrumbRequest.Create(FSource.Line, FSource.Character,
    ChangeFileExt(ExtractFileName(FSource.FileName), ''), FKey.Path.ShowUnit, FKey.Path.Parts);
  mInterfaces := nil;
  if FKey.Path.WithInterfaces then
  begin
    mInterfaces := FInterfaces;
  end;
  mBar.SetCrumbs(TAtlasIdeCrumbLists.Prepared(TAtlasBreadcrumbs.Path(FText, mRequest),
    mInterfaces, FSource.Nodes));
end;

procedure TBreadcrumbsState.ApplyTheme;
var
  mColors: TAtlasColors;
begin
  mColors := TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors);
  FHost.ForEach(
    procedure(ABar: TControl)
    begin
      TAtlasBreadcrumbBar(ABar).SetColors(mColors);
    end);
end;

function TBreadcrumbsState.ActiveBar: TAtlasBreadcrumbBar;
begin
  Result := TAtlasBreadcrumbBar(FHost.ActiveBar);
end;

{ TAtlasIdeBreadcrumbs }

/// <summary>Bedarf an den Metriken nur mit Leiste und Karte (#1787); meldet nur Änderungen.</summary>
procedure TAtlasIdeBreadcrumbs.WantMetrics;
var
  mWants: Boolean;
begin
  mWants := (FState <> nil) and TAtlasSettings.Current.BreadcrumbsMetrics;
  if (mWants = FWantsMetrics) or not Assigned(FCardHooks.WantMetrics) then
  begin
    Exit;
  end;
  FWantsMetrics := mWants;
  FCardHooks.WantMetrics(mWants);
end;

function TAtlasIdeBreadcrumbs.WantsInterfaces: Boolean;
begin
  Result := (FState <> nil) and TAtlasSettings.Current.BreadcrumbsInterfaces;
end;

constructor TAtlasIdeBreadcrumbs.Create(const AMenuHooks: TAtlasCrumbMenuHooks;
  const ACardHooks: TAtlasCrumbCardHooks);
begin
  inherited Create;
  FMenuHooks := AMenuHooks;
  FCardHooks := ACardHooks;
  // Auch bei ausgelöster Sicherung: Die Leiste zeigt dann den Hinweis (ShowDisabled).
  if Enabled then
  begin
    FState := TBreadcrumbsState.Create(FMenuHooks, FCardHooks.Metrics);
  end
  else
  begin
    // Hatte Atlas die Navigationsleiste ausgeblendet und die IDE endete ohne Entladen: wieder zeigen.
    TAtlasIdeNavigationHiding.ShowAgain;
  end;
  WantMetrics;
end;

destructor TAtlasIdeBreadcrumbs.Destroy;
begin
  FreeAndNil(FState);
  WantMetrics;
  inherited Destroy;
end;

procedure TAtlasIdeBreadcrumbs.ApplySettings;
begin
  // Aus: alle Leisten weg, der Editor bekommt seine Höhe zurück.
  if not Enabled then
  begin
    FreeAndNil(FState);
    WantMetrics;
    Exit;
  end;
  if FState = nil then
  begin
    FState := TBreadcrumbsState.Create(FMenuHooks, FCardHooks.Metrics);
  end
  else
  begin
    TBreadcrumbsState(FState).Reset;
  end;
  WantMetrics;
end;

procedure TAtlasIdeBreadcrumbs.ThemeChanged;
begin
  if FState <> nil then
  begin
    TBreadcrumbsState(FState).ApplyTheme;
  end;
end;

procedure TAtlasIdeBreadcrumbs.Focus;
var
  mBar: TAtlasBreadcrumbBar;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  TBreadcrumbsState(FState).Update;
  mBar := TBreadcrumbsState(FState).ActiveBar;
  if mBar <> nil then
  begin
    mBar.FocusLast;
  end;
end;

class function TAtlasIdeBreadcrumbs.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.Breadcrumbs;
end;

end.
