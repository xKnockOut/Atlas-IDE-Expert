/// <summary>Dienst des Fensters „Atlas-Doku“ in der IDE: zeigt das Fenster und verbindet Ansicht, Server und
/// Editor.</summary>
/// <remarks>
/// Fenster „Atlas-Doku“ (#2430) in der IDE:
/// - ShowWindow zeigt das Fenster (Ansicht › Atlas › Atlas-Doku, Befehlspalette Atlas.DocBrowser) und lädt beim ersten
///   Öffnen den Baum (atlas/docTree); ShowHere zeigt dazu die Seite zur Stelle im Editor („In Atlas-Doku zeigen“).
///   Der Server rechnet den Baum im Hintergrund: Antwortet er "pending", bleibt „Doku wird geladen …“ stehen und der
///   Dienst fragt nach cTreePollMs wieder; einen älteren Baum ("stale") zeigt er, solange noch keiner da ist, und
///   fragt ebenso nach, bis der aktuelle kommt.
/// - Projektwechsel (TAtlasIdeOpenWatch.RegisterProjects): Baum, Seiten, Verlauf und gezeigte Seite gehören zum
///   vorigen Projekt und fallen weg; das offene Fenster lädt den Baum neu. Bis der Server das neue Projekt geladen hat,
///   liefert er noch den Baum der vorigen Projekte ("projects" ohne das aktive Projekt): Das Fenster zeigt ihn nicht,
///   sondern fragt nach. Für "pending" und den fremden Baum gilt eine Frist an der Uhr (TAtlasDocTreeWait, etwa 30 s,
///   #114): Danach meldet das Fenster, dass der Server das Projekt nicht kennt (mit Pfad; etwa wenn es nicht lädt,
///   über SUBST/UNC oder eine Verknüpfung geöffnet ist), und fragt langsamer weiter, bis der Baum passt.
/// - Das Fenster dockt über TAtlasFrameDock an und gehört dem Zustand des Diensts. Vorgabeplatz ist rechts: Beim
///   allerersten Anlegen dockt es als Reiter neben der Projektverwaltung an (gemerkt in DocBrowserWindowPlaced);
///   danach stellt die IDE die Lage aus ihrem Desktop wieder her.
/// - Hat die Gruppe mehrere Projekte, stehen die Projekte oben und ihre Units darunter.
/// - „Nach Ordnern“ (#3885, gemerkt in ui.docBrowserByFolder) zeigt dazwischen die Ordner der Dateien mit summierter
///   Abdeckung (IAtlasDocOutline.Layout); Filter, Suche und „Mit Editor verknüpfen“ wirken in beiden Ansichten.
/// - Auswahl im Baum, Verweise der Doku, Treffer der Suche (atlas/docSearch) und Zurück/Vor laden die Seite
///   (atlas/docPage) und zeigen sie rechts; Aufklappen lädt die Seite der Unit bzw. des Typs für die Kinder.
///   Ein Verweis ohne Seite (fremder Typ) springt zur Quelle.
/// - „Zur Quelle“ und Doppelklick springen zur Deklaration; „Doku anlegen“ fügt das Gerüst nach /// ein, das der
///   Server zur undokumentierten Deklaration liefert; „Im Browser öffnen“ startet die Webseiten (atlas/docServe) und
///   öffnet die Seite dort.
/// - „Mit Editor verknüpfen“ (help.docBrowser.linkWithEditor) folgt der Schreibmarke; nach dem Speichern einer Datei
///   lädt das Fenster Baum und Seite neu.
/// - help.docBrowser aus schließt das Fenster; help.docBrowser.visibility filtert die Mitglieder.
/// Den Server, die Schreibmarke und das Einfügen erreicht der Dienst über die Dienste der Shell (Install); Antworten
/// kommen im Hauptthread und nur, solange das Modul angemeldet ist. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Help.DocBrowser.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Files.Contract,
  Atlas.IDE.Help.DocBrowser.Contract,
  Atlas.IDE.Help.DocBrowser.Contract.Outline;

type
  /// <summary>Anfrage an den laufenden Server; ADone bekommt die Antwort ('' bei Fehler) im Hauptthread, nur
  /// solange das Modul angemeldet ist. False = nicht gestartet (kein Server).</summary>
  TAtlasDocBrowserRequest = reference to function(const AMethod, AParamsJson: string;
    const ADone: TProc<string>): Boolean;
  /// <summary>Fügt ALines vor Zeile ALine (1-basiert) der Datei AFileName ein; AError sagt, warum nicht.</summary>
  TAtlasDocBrowserInsert = reference to function(const AFileName: string; ALine: Integer;
    const ALines: TArray<string>; out AError: string): Boolean;

  /// <summary>Was die Shell hereinreicht.</summary>
  TAtlasDocBrowserServices = record
    Request: TAtlasDocBrowserRequest;
    Protocol: IAtlasDocBrowserProtocol;
    /// <summary>Leerer Baum für diese Anmeldung.</summary>
    Outline: IAtlasDocOutline;
    /// <summary>Schreibmarke des oberen Editors.</summary>
    Caret: TFunc<TAtlasActiveEditorPos>;
    Insert: TAtlasDocBrowserInsert;
    /// <summary>Tracker für Issue-Links in Begründungen (#1123).</summary>
    IssueUrl: TAtlasDocIssueUrl;
  end;

  TAtlasIdeDocBrowser = class
  private class var
    FState: TObject;
    /// <summary>Zählt Install hoch; Antworten eines früheren Diensts fallen weg.</summary>
    FGeneration: Integer;
  public
    /// <summary>Meldet den Dienst mit den Diensten AServices der Shell an; erst danach zeigt ShowWindow
    /// etwas.</summary>
    class procedure Install(const AServices: TAtlasDocBrowserServices); static;
    /// <summary>Meldet den Dienst ab und gibt Zustand und Fenster frei; Antworten laufender Anfragen
    /// verfallen.</summary>
    class procedure Uninstall; static;
    /// <summary>Fenster zeigen; nichts, solange help.docBrowser aus ist.</summary>
    class procedure ShowWindow; static;
    /// <summary>Fenster zeigen und die Seite zur Schreibmarke wählen.</summary>
    class procedure ShowHere; static;
    /// <summary>Übernimmt geänderte Einstellungen help.docBrowser*; ist das Fenster abgeschaltet, wird es
    /// ausgeblendet.</summary>
    class procedure ApplySettings; static;
    /// <summary>Überträgt ein neues IDE-Thema auf das offene Fenster.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Gespeichert: Baum und Seite neu laden, solange das Fenster offen ist.</summary>
    class procedure FileSaved(const AFileName: string); static;
    /// <summary>Ist das Fenster eingeschaltet: Einstellung help.docBrowser an und die Funktion nicht über den Schutz
    /// abgeschaltet?</summary>
    class function Enabled: Boolean; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.Classes,
  Vcl.Forms,
  Vcl.ExtCtrls,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Files.OpenWatch,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.Help.DocBrowser.Hosting.Settings,
  Atlas.IDE.Help.DocBrowser.Hosting.Texts,
  Atlas.IDE.Help.DocBrowser.Hosting.History,
  Atlas.IDE.Help.DocBrowser.Hosting.Sheet,
  Atlas.IDE.Help.DocBrowser.Hosting.Frame,
  Atlas.IDE.Help.DocBrowser.Hosting.TreeWait;

const
  /// <summary>Höchstzahl der Treffer einer Suche.</summary>
  cSearchLimit = 100;
  /// <summary>Abstand, in dem „Mit Editor verknüpfen“ die Schreibmarke liest.</summary>
  cLinkPollMs = 400;
  /// <summary>Abstand, in dem das Fenster nach dem Baum fragt, solange der Server ihn noch rechnet.</summary>
  cTreePollMs = 1000;

type
{$SCOPEDENUMS ON}
  /// <summary>Was nach dem Laden einer Seite geschieht: zeigen, Knoten aufklappen, nur Kinder füllen.</summary>
  TPageUse = (Show, Expand, Silent);
{$SCOPEDENUMS OFF}

  /// <summary>„Mit Editor verknüpfen“: liest die Schreibmarke im Takt und meldet, wenn sie Datei oder Zeile
  /// gewechselt hat.</summary>
  TDocBrowserLink = class
  private
    FTimer: TTimer;
    FCaret: TFunc<TAtlasActiveEditorPos>;
    FOnMoved: TProc;
    FShown: TFunc<Boolean>;
    FFile: string;
    FLine: Integer;
    procedure Tick(Sender: TObject);
  public
    /// <summary>ACaret: Schreibmarke, AShown: Ist das Fenster zu sehen?, AOnMoved: Datei oder Zeile gewechselt.
    /// </summary>
    constructor Create(const ACaret: TFunc<TAtlasActiveEditorPos>; const AShown: TFunc<Boolean>;
      const AOnMoved: TProc);
    destructor Destroy; override;
    /// <summary>Gezeigte Stelle merken; der nächste Takt meldet nur einen Wechsel.</summary>
    procedure Remember(const AFileName: string; ALine: Integer);
    /// <summary>Nächsten Takt melden lassen.</summary>
    procedure Forget;
    /// <summary>Takt an bzw. aus.</summary>
    procedure SetEnabled(AValue: Boolean);
  end;

  /// <summary>Fragt nach dem Baum, solange der Server ihn rechnet ("pending", "stale") oder er nicht zum aktiven
  /// Projekt passt: ein Takt je Later. Meldet Projektwechsel (TAtlasIdeOpenWatch) bis zur Freigabe.</summary>
  TDocTreePoll = class
  private
    FTimer: TTimer;
    FOnDue: TProc;
    /// <summary>Anmeldung bei TAtlasIdeOpenWatch und Projekte, zu denen Baum und Seiten gehören.</summary>
    FProjectsHandle: Integer;
    FProjectsKey: string;
    /// <summary>Frist für "pending" und einen Baum ohne das aktive Projekt (#114).</summary>
    FWait: TAtlasDocTreeWait;
    procedure Tick(Sender: TObject);
  public
    constructor Create(const AOnDue, AOnProjects: TProc);
    destructor Destroy; override;
    /// <summary>In cTreePollMs einmal melden; ASlow: nach der Frist erst in TAtlasDocTreeWait.cSlowPollMs.</summary>
    procedure Later(ASlow: Boolean);
    /// <summary>Sind andere Projekte offen als beim letzten Aufruf? Merkt sich den neuen Stand.</summary>
    function NewProjects: Boolean;
    /// <summary>Baum zeigen, warten oder nach der Frist das unbekannte Projekt melden. ACovers: Der Baum passt zum
    /// erwarteten Projekt; zählt nur, wenn der Server ihn nicht noch rechnet.</summary>
    function Step(const ATree: TAtlasDocTreeInfo; ACovers: Boolean): TAtlasDocTreeWaitStep;
    /// <summary>Steht die Meldung „Projekt dem Server nicht bekannt“? Dann ersetzt keine Nachfrage sie durch
    /// „Doku wird geladen …“.</summary>
    function ProjectUnknown: Boolean;
  end;

  /// <summary>Andockbares Fenster „Atlas-Doku“.</summary>
  TDocBrowserWindow = class
  private
    FDock: TAtlasFrameDock;
  public
    destructor Destroy; override;
    /// <summary>Bei der IDE anmelden, damit sie das Fenster im Desktop speichert und wiederherstellt (#879);
    /// ACreated bekommt jeden neuen Frame, womöglich schon beim Anmelden.</summary>
    procedure Install(const ACreated: TProc<TCustomFrame>);
    /// <summary>Frame des Fensters; nil, solange es nicht angelegt ist.</summary>
    function Frame: TAtlasDocBrowserFrame;
    /// <summary>Ist das Fenster zu sehen?</summary>
    function Shown: Boolean;
    /// <summary>Fenster zeigen (bei Bedarf anlegen); nil, wenn die IDE keine andockbaren Fenster anbietet.</summary>
    function Present: TAtlasDocBrowserFrame;
    /// <summary>Fenster ausblenden, ohne es freizugeben.</summary>
    procedure Hide;
    /// <summary>IDE-Thema an Symbol und Inhalt des Fensters geben.</summary>
    procedure ApplyTheme;
  end;

  /// <summary>Was der Dienst schon geladen hat.</summary>
  TDocBrowserLoaded = record
    Tree: Boolean;
    /// <summary>Baum angefragt, Antwort steht aus.</summary>
    TreePending: Boolean;
    Page: Boolean;
  end;

  TDocBrowserState = class
  private
    FServices: TAtlasDocBrowserServices;
    FGeneration: Integer;
    FHistory: TAtlasDocHistory;
    FOutline: IAtlasDocOutline;
    FLoaded: TDocBrowserLoaded;
    /// <summary>Gezeigte Seite.</summary>
    FPage: TAtlasDocPage;
    /// <summary>Nummer der letzten Seitenanfrage zum Zeigen; ältere Antworten zeigen nichts.</summary>
    FShowRequest: Integer;
    FSearchRequest: Integer;
    FLink: TDocBrowserLink;
    FTreePoll: TDocTreePoll;
    FWindow: TDocBrowserWindow;
    procedure Ask(const AMethod, AParams: string; const ADone: TProc<string>);
    procedure LoadPage(const AAddress: TAtlasDocAddress; AUse: TPageUse; const AFallback: TAtlasDocTarget);
    procedure PageLoaded(const AAddress: TAtlasDocAddress; AUse: TPageUse; const APage: TAtlasDocPage);
    procedure ShowPage(const APage: TAtlasDocPage);
    procedure SelectInTree(const AAddress: TAtlasDocAddress);
    /// <summary>Knöpfe von AFrame (nil = keins) nach Verlauf, Seite und Gerüst.</summary>
    procedure UpdateCommands(AFrame: TAtlasDocBrowserFrame);
  public
    constructor Create(const AServices: TAtlasDocBrowserServices; AGeneration: Integer);
    destructor Destroy; override;
    /// <summary>Ist dies noch der Dienst des angemeldeten Moduls? Sonst zeigen Antworten nichts mehr.</summary>
    function Current: Boolean;
    /// <summary>Baum laden; AAgain auch, wenn er schon da ist oder unterwegs.</summary>
    procedure LoadTree(AAgain: Boolean);
    /// <summary>Antwort AAnswer von atlas/docTree übernehmen; rechnet der Server noch, später neu fragen.</summary>
    procedure TreeLoaded(const AAnswer: string);
    /// <summary>Fenster AFrame an den Dienst hängen; vom Desktop wiederhergestellt lädt es gleich.</summary>
    procedure Attach(AFrame: TAtlasDocBrowserFrame);
    /// <summary>Seite AAddress zeigen; AVisit trägt sie in den Verlauf ein.</summary>
    procedure Navigate(const AAddress: TAtlasDocAddress; AVisit: Boolean);
    /// <summary>Im Verlauf zurück bzw. (AForward) vor.</summary>
    procedure Step(AForward: Boolean);
    procedure Expand(const AAddress: TAtlasDocAddress);
    procedure OpenSource(const AAddress: TAtlasDocAddress);
    procedure CreateDoc;
    procedure OpenBrowser;
    procedure Search(const AQuery: string);
    procedure Reference(const ATarget: TAtlasDocTarget);
    /// <summary>„Nur undokumentiert“ bzw. „Nach Ordnern“ umgeschaltet: Baum neu füllen; die Ansicht merken
    /// (ui.docBrowserByFolder, #3885).</summary>
    procedure FilterChanged;
    procedure LinkChanged;
    procedure ShowCaretPage;
    procedure ApplySettings;
    procedure Reload;
    /// <summary>Andere Projekte offen: alles zum vorigen Projekt verwerfen, Baum neu laden.</summary>
    procedure ProjectsChanged;
    /// <summary>Andockbares Fenster des Diensts.</summary>
    property Window: TDocBrowserWindow read FWindow;
  end;

function Active: Boolean;
begin
  Result := TAtlasDocBrowserSettings.Current.HelpDocBrowser and not TAtlasGuard.Disabled(TAtlasFeature.DocBrowser);
end;

function NoTarget: TAtlasDocTarget;
begin
  Result := Default(TAtlasDocTarget);
end;

function CurrentVisibility: string;
begin
  Result := TAtlasDocBrowserSettings.Current.HelpDocBrowserVisibility;
end;

/// <summary>Pfad des Servers als Dateiname: Schrägstriche angleichen, relativ zum Projektordner.</summary>
function AbsoluteFile(const AFileName: string): string;
begin
  Result := AFileName.Replace('/', PathDelim);
  if (Result <> '') and (ExtractFileDrive(Result) = '') and not Result.StartsWith(PathDelim) then
  begin
    Result := ExtractFilePath(TAtlasIdeFiles.ActiveProjectFile) + Result;
  end;
end;

/// <summary>Zur Zeile ALine (1-basiert) der Datei AFileName.</summary>
procedure GoToSource(const AFileName: string; ALine: Integer);
begin
  if AFileName = '' then
  begin
    Exit;
  end;
  if ALine < 1 then
  begin
    ALine := 1;
  end;
  TAtlasIdeNavigation.GoToLocation(AbsoluteFile(AFileName), ALine - 1, 0);
end;

/// <summary>Units in den Baum von AFrame (nil = keiner), in einer Projektgruppe unter ihren Projekten, in der
/// Ordneransicht (#3885) unter ihren Ordnern; nicht, solange eine Suche läuft.</summary>
procedure FillUnits(AFrame: TAtlasDocBrowserFrame; const AOutline: IAtlasDocOutline);
begin
  if (AFrame = nil) or (AFrame.SearchText <> '') then
  begin
    Exit;
  end;
  AFrame.ShowLayout(AOutline.Layout);
end;

/// <summary>Gespeicherte .dproj des aktiven Projekts; nur solche meldet Atlas dem Server, sonst ''.</summary>
function ExpectedProject: string;
begin
  Result := TAtlasIdeFiles.ActiveProjectFile;
  if not SameText(ExtractFileExt(Result), '.dproj') or not FileExists(Result) then
  begin
    Result := '';
  end;
end;

/// <summary>Baum von AFrame (nil = keiner) aus den geladenen Seiten neu füllen (Filter geändert, Suche geleert).
/// </summary>
procedure RefreshChildren(AFrame: TAtlasDocBrowserFrame; const AOutline: IAtlasDocOutline);
var
  mAddress: TAtlasDocAddress;
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  AFrame.ForgetChildren;
  FillUnits(AFrame, AOutline);
  for mAddress in AOutline.PageAddresses do
  begin
    AFrame.SetChildren(mAddress, AOutline.Children(mAddress), False);
  end;
end;

/// <summary>Wahl „Nach Ordnern“ merken (ui.docBrowserByFolder, #3885).</summary>
procedure StoreByFolder(AValue: Boolean);
var
  mNext: TAtlasDocBrowserValues;
begin
  mNext := TAtlasDocBrowserSettings.Stored;
  mNext.DocBrowserByFolder := AValue;
  TAtlasDocBrowserSettings.Update(mNext);
end;

/// <summary>Kennzahlen in die Statuszeile von AFrame (nil = keine).</summary>
procedure UpdateStatus(AFrame: TAtlasDocBrowserFrame; const AOutline: IAtlasDocOutline);
var
  mStatus: TAtlasDocOutlineStatus;
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  mStatus := AOutline.Status;
  AFrame.SetStatus(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.Status, [mStatus.Units,
    mStatus.Declarations, FormatFloat('0', mStatus.Percent)]));
end;

/// <summary>Verlauf, Baum und Verweise des Fensters zu AState.</summary>
procedure FillNavigation(AState: TDocBrowserState; var AHandlers: TAtlasDocBrowserHandlers);
begin
  AHandlers.OnBack :=
    procedure
    begin
      AState.Step(False);
    end;
  AHandlers.OnForward :=
    procedure
    begin
      AState.Step(True);
    end;
  AHandlers.OnSelect :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      AState.Navigate(AAddress, True);
    end;
  AHandlers.OnExpand :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      AState.Expand(AAddress);
    end;
  AHandlers.OnReference :=
    procedure(ATarget: TAtlasDocTarget)
    begin
      AState.Reference(ATarget);
    end;
  AHandlers.OnUrl :=
    procedure(AUrl: string)
    begin
      ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
    end;
end;

/// <summary>Knöpfe, Suche und Schalter des Fensters zu AState.</summary>
procedure FillCommands(AState: TDocBrowserState; var AHandlers: TAtlasDocBrowserHandlers);
begin
  AHandlers.OnOpenSource :=
    procedure(AAddress: TAtlasDocAddress)
    begin
      AState.OpenSource(AAddress);
    end;
  AHandlers.OnCreateDoc :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.CreateDoc);
    end;
  AHandlers.OnOpenBrowser :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.OpenBrowser);
    end;
  AHandlers.OnSearch :=
    procedure(AQuery: string)
    begin
      AState.Search(AQuery);
    end;
  AHandlers.OnFilterChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.FilterChanged);
    end;
  AHandlers.OnLinkChanged :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.LinkChanged);
    end;
end;

/// <summary>AFrame (nil = keiner) von allen Ereignissen lösen.</summary>
procedure UnwireFrame(AFrame: TAtlasDocBrowserFrame);
begin
  if AFrame <> nil then
  begin
    AFrame.SetHandlers(Default(TAtlasDocBrowserHandlers));
  end;
end;

/// <summary>Takt von „Mit Editor verknüpfen“: die Seite zur Schreibmarke zeigen.</summary>
function CaretMoved(AState: TDocBrowserState): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.ShowCaretPage);
    end;
end;

/// <summary>Fenster beim Anlegen an AState hängen.</summary>
function FrameCreated(AState: TDocBrowserState): TProc<TCustomFrame>;
begin
  Result :=
    procedure(AFrame: TCustomFrame)
    begin
      AState.Attach(TAtlasDocBrowserFrame(AFrame));
    end;
end;

/// <summary>Antwort von atlas/docTree.</summary>
function TreeAnswer(AState: TDocBrowserState): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    begin
      AState.TreeLoaded(AAnswer);
    end;
end;

/// <summary>Baum von AState neu laden.</summary>
function TreeReload(AState: TDocBrowserState): TProc;
begin
  Result :=
    procedure
    begin
      AState.LoadTree(True);
    end;
end;

/// <summary>Andere Projekte offen: AState verwirft das vorige.</summary>
function ProjectsMoved(AState: TDocBrowserState): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, AState.ProjectsChanged);
    end;
end;

/// <summary>Takt der Nachfrage nach dem Baum: neu laden.</summary>
function TreeDue(AState: TDocBrowserState): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.DocBrowser, TreeReload(AState));
    end;
end;

/// <summary>Antwort von atlas/docPage für AAddress.</summary>
function PageAnswer(AState: TDocBrowserState; const AAddress: TAtlasDocAddress; AUse: TPageUse; ARequest: Integer;
  const AFallback: TAtlasDocTarget): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mPage: TAtlasDocPage;
    begin
      if not AState.Current then
      begin
        Exit;
      end;
      if AState.FServices.Protocol.ParsePage(AAnswer, mPage) then
      begin
        AState.FOutline.AddPage(mPage);
        if (AUse <> TPageUse.Show) or (ARequest = AState.FShowRequest) then
        begin
          AState.PageLoaded(AAddress, AUse, mPage);
        end;
        Exit;
      end;
      if (AUse <> TPageUse.Show) or (ARequest <> AState.FShowRequest) then
      begin
        Exit;
      end;
      // Keine Seite: ein Verweis springt zur Quelle, sonst ein Hinweis.
      if AFallback.HasLocation then
      begin
        GoToSource(AFallback.FileName, AFallback.Line + 1);
      end
      else if AState.Window.Frame <> nil then
      begin
        AState.Window.Frame.ShowEmpty(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoPage));
      end;
    end;
end;

/// <summary>Antwort von atlas/docServe: die Seite AAddress im Browser öffnen.</summary>
function ServeAnswer(AState: TDocBrowserState; const AProtocol: IAtlasDocBrowserProtocol;
  const AAddress: TAtlasDocAddress): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mUrl: string;
    begin
      if not AState.Current then
      begin
        Exit;
      end;
      if not AProtocol.ParseServeUrl(AAnswer, mUrl) then
      begin
        if AState.Window.Frame <> nil then
        begin
          AState.Window.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoBrowser));
        end;
        Exit;
      end;
      ShellExecute(0, 'open', PChar(AProtocol.PageUrl(mUrl, AAddress)), nil, nil, SW_SHOWNORMAL);
    end;
end;

/// <summary>Antwort von atlas/docSearch zur Anfrage ARequest.</summary>
function SearchAnswer(AState: TDocBrowserState; ARequest: Integer; const AQuery: string): TProc<string>;
begin
  Result :=
    procedure(AAnswer: string)
    var
      mResult: TAtlasDocSearchResult;
      mNodes: TArray<TAtlasDocNode>;
      mIndex: Integer;
    begin
      if not AState.Current or (ARequest <> AState.FSearchRequest) or (AState.Window.Frame = nil) or
        (AState.Window.Frame.SearchText <> AQuery) then
      begin
        Exit;
      end;
      if not AState.FServices.Protocol.ParseSearch(AAnswer, mResult) then
      begin
        AState.Window.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Failed));
        Exit;
      end;
      SetLength(mNodes, Length(mResult.Hits));
      for mIndex := 0 to High(mResult.Hits) do
      begin
        mNodes[mIndex] := Default(TAtlasDocNode);
        mNodes[mIndex].Address := mResult.Hits[mIndex].Address;
        mNodes[mIndex].Name := mResult.Hits[mIndex].Address.Path;
        mNodes[mIndex].Kind := mResult.Hits[mIndex].Kind;
        mNodes[mIndex].Percent := -1;
        mNodes[mIndex].Documented := mResult.Hits[mIndex].Summary <> '';
        mNodes[mIndex].Line := mResult.Hits[mIndex].Line;
      end;
      AState.Window.Frame.ShowHits(mNodes);
      if Length(mNodes) = 0 then
      begin
        AState.Window.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoHits));
      end
      else if mResult.More then
      begin
        AState.Window.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.SearchMore));
      end
      else
      begin
        AState.Window.Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.SearchResults, [AQuery]));
      end;
    end;
end;

{ TDocBrowserLink }

constructor TDocBrowserLink.Create(const ACaret: TFunc<TAtlasActiveEditorPos>; const AShown: TFunc<Boolean>;
  const AOnMoved: TProc);
begin
  inherited Create;
  FCaret := ACaret;
  FShown := AShown;
  FOnMoved := AOnMoved;
  FLine := -1;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cLinkPollMs;
  FTimer.OnTimer := Tick;
end;

destructor TDocBrowserLink.Destroy;
begin
  FTimer.Free;
  inherited Destroy;
end;

procedure TDocBrowserLink.SetEnabled(AValue: Boolean);
begin
  FTimer.Enabled := AValue;
end;

procedure TDocBrowserLink.Remember(const AFileName: string; ALine: Integer);
begin
  FFile := AFileName;
  FLine := ALine;
end;

procedure TDocBrowserLink.Forget;
begin
  FLine := -1;
end;

procedure TDocBrowserLink.Tick(Sender: TObject);
var
  mCaret: TAtlasActiveEditorPos;
begin
  if not Active or not FShown() or not Assigned(FCaret) then
  begin
    Exit;
  end;
  mCaret := FCaret();
  if not mCaret.Present or (TPathKeys.Same(mCaret.FileName, FFile) and (mCaret.Line = FLine)) then
  begin
    Exit;
  end;
  FOnMoved();
end;

{ TDocTreePoll }

constructor TDocTreePoll.Create(const AOnDue, AOnProjects: TProc);
begin
  inherited Create;
  FOnDue := AOnDue;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTreePollMs;
  FTimer.OnTimer := Tick;
  FWait := TAtlasDocTreeWait.Create(nil);
  FProjectsKey := TAtlasIdeOpenWatch.ProjectsKey;
  FProjectsHandle := TAtlasIdeOpenWatch.RegisterProjects(AOnProjects);
end;

destructor TDocTreePoll.Destroy;
begin
  // Danach erreicht kein Projektwechsel und kein Takt mehr den Dienst (Regel 3).
  TAtlasIdeOpenWatch.Unregister(FProjectsHandle);
  FTimer.Free;
  FWait.Free;
  inherited Destroy;
end;

function TDocTreePoll.NewProjects: Boolean;
var
  mKey: string;
begin
  mKey := TAtlasIdeOpenWatch.ProjectsKey;
  Result := mKey <> FProjectsKey;
  if Result then
  begin
    FProjectsKey := mKey;
    FWait.Restart;
  end;
end;

function TDocTreePoll.Step(const ATree: TAtlasDocTreeInfo; ACovers: Boolean): TAtlasDocTreeWaitStep;
begin
  // ACovers zählt nur ohne "pending": Ein rechnender Server liefert noch keine Projekte.
  if ATree.Pending then
  begin
    Exit(FWait.Step(True, False));
  end;
  Result := FWait.Step(False, ACovers);
end;

function TDocTreePoll.ProjectUnknown: Boolean;
begin
  Result := FWait.Unknown;
end;

procedure TDocTreePoll.Later(ASlow: Boolean);
begin
  FTimer.Enabled := False;
  FTimer.Interval := cTreePollMs;
  if ASlow then
  begin
    FTimer.Interval := TAtlasDocTreeWait.cSlowPollMs;
  end;
  FTimer.Enabled := True;
end;

procedure TDocTreePoll.Tick(Sender: TObject);
begin
  FTimer.Enabled := False;
  FOnDue();
end;

{ TDocBrowserWindow }

destructor TDocBrowserWindow.Destroy;
begin
  // Meldet ab und gibt die Form nur frei, wenn die IDE sie nicht schon zerstört hat.
  FreeAndNil(FDock);
  inherited Destroy;
end;

procedure TDocBrowserWindow.Install(const ACreated: TProc<TCustomFrame>);
begin
  FDock := TAtlasFrameDock.Create('AtlasDocBrowser',
    function: string
    begin
      Result := TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Caption);
    end, TAtlasDocBrowserFrame, ACreated);
end;

function TDocBrowserWindow.Frame: TAtlasDocBrowserFrame;
begin
  Result := nil;
  if (FDock <> nil) and (FDock.Frame is TAtlasDocBrowserFrame) then
  begin
    Result := TAtlasDocBrowserFrame(FDock.Frame);
  end;
end;

function TDocBrowserWindow.Shown: Boolean;
begin
  Result := TAtlasFrameDock.IsShown(FDock);
end;

function TDocBrowserWindow.Present: TAtlasDocBrowserFrame;
var
  mNext: TAtlasDocBrowserValues;
begin
  if FDock.PresentBesideProjectManager(TAtlasDocBrowserSettings.Stored.DocBrowserWindowPlaced) then
  begin
    mNext := TAtlasDocBrowserSettings.Stored;
    mNext.DocBrowserWindowPlaced := True;
    TAtlasDocBrowserSettings.Update(mNext);
  end;
  Result := Frame;
end;

procedure TDocBrowserWindow.Hide;
begin
  FDock.Hide;
end;

procedure TDocBrowserWindow.ApplyTheme;
begin
  FDock.ApplyTheme;
  if Frame <> nil then
  begin
    Frame.ApplyTheme;
  end;
end;

{ TDocBrowserState }

constructor TDocBrowserState.Create(const AServices: TAtlasDocBrowserServices; AGeneration: Integer);
begin
  inherited Create;
  FServices := AServices;
  FGeneration := AGeneration;
  FHistory := TAtlasDocHistory.Create;
  FOutline := AServices.Outline;
  FOutline.Visibility := CurrentVisibility;
  FWindow := TDocBrowserWindow.Create;
  FLink := TDocBrowserLink.Create(AServices.Caret, FWindow.Shown, CaretMoved(Self));
  FTreePoll := TDocTreePoll.Create(TreeDue(Self), ProjectsMoved(Self));
  FWindow.Install(FrameCreated(Self));
  // Kam der Frame schon beim Anmelden, kannte Attach das Fenster noch nicht: jetzt laden, falls es zu sehen ist.
  if FWindow.Frame <> nil then
  begin
    Attach(FWindow.Frame);
  end;
end;

destructor TDocBrowserState.Destroy;
begin
  // Nach dem Abmelden fragt kein Takt mehr nach dem Baum und kein Projektwechsel erreicht den Dienst (Regel 3).
  FTreePoll.Free;
  FLink.Free;
  UnwireFrame(FWindow.Frame);
  FWindow.Free;
  FHistory.Free;
  inherited Destroy;
end;

function TDocBrowserState.Current: Boolean;
begin
  Result := (TAtlasIdeDocBrowser.FState = Self) and (TAtlasIdeDocBrowser.FGeneration = FGeneration);
end;

procedure TDocBrowserState.Ask(const AMethod, AParams: string; const ADone: TProc<string>);
begin
  if not Assigned(FServices.Request) or not FServices.Request(AMethod, AParams, ADone) then
  begin
    if FWindow.Frame <> nil then
    begin
      FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoServer));
    end;
    FLoaded.TreePending := False;
  end;
end;

{ Baum }

procedure TDocBrowserState.Attach(AFrame: TAtlasDocBrowserFrame);
var
  mHandlers: TAtlasDocBrowserHandlers;
begin
  FOutline.ByFolder := TAtlasDocBrowserSettings.Current.DocBrowserByFolder;
  AFrame.SetOptions(FOutline.OnlyUndocumented, TAtlasDocBrowserSettings.Current.HelpDocBrowserLinkWithEditor,
    FOutline.ByFolder);
  AFrame.ApplyTheme;
  mHandlers := Default(TAtlasDocBrowserHandlers);
  FillNavigation(Self, mHandlers);
  FillCommands(Self, mHandlers);
  AFrame.SetHandlers(mHandlers);
  AFrame.Box.IssueUrl := FServices.IssueUrl;
  FLink.SetEnabled(AFrame.LinkWithEditor);
  UpdateCommands(AFrame);
  // Vom Desktop wiederhergestellt: gleich laden, sonst erst beim Zeigen.
  FLoaded.Tree := False;
  if FWindow.Shown then
  begin
    LoadTree(False);
  end;
end;

procedure TDocBrowserState.LoadTree(AAgain: Boolean);
begin
  if (FWindow.Frame = nil) or (not AAgain and (FLoaded.Tree or FLoaded.TreePending)) then
  begin
    Exit;
  end;
  if TAtlasIdeFiles.ActiveProjectFile = '' then
  begin
    FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.NoProject));
    Exit;
  end;
  FLoaded.TreePending := True;
  if not FTreePoll.ProjectUnknown then
  begin
    FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Loading));
  end;
  Ask(cAtlasDocTreeMethod, FServices.Protocol.TreeParams(CurrentVisibility, ExpectedProject),
    TreeAnswer(Self));
end;

procedure TDocBrowserState.TreeLoaded(const AAnswer: string);
var
  mTree: TAtlasDocTreeInfo;
  mStep: TAtlasDocTreeWaitStep;
  mWait: Boolean;
begin
  if not Current then
  begin
    Exit;
  end;
  FLoaded.TreePending := False;
  if FWindow.Frame = nil then
  begin
    Exit;
  end;
  if not FServices.Protocol.ParseTree(AAnswer, mTree) then
  begin
    FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Failed));
    Exit;
  end;
  // Der Server rechnet noch oder liefert den Baum der vorigen Projekte (er kennt den Wechsel noch nicht): „Doku
  // wird geladen …“ bleibt stehen, gleich wieder fragen. Einen älteren Baum nur zeigen, solange keiner da ist;
  // sonst klappte jede Nachfrage den Baum zu. Nach der Frist (#114) steht statt dessen, dass der Server das Projekt
  // nicht kennt, und das Fenster fragt langsamer.
  mStep := FTreePoll.Step(mTree, FServices.Protocol.Covers(mTree, ExpectedProject));
  mWait := mStep <> TAtlasDocTreeWaitStep.Show;
  if (mStep = TAtlasDocTreeWaitStep.Unknown) and not FLoaded.Tree then
  begin
    FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.UnknownProject,
      [TAtlasIdeFiles.ActiveProjectFile]));
  end;
  if mWait or mTree.Stale then
  begin
    FLoaded.TreePending := True;
    FTreePoll.Later(mStep = TAtlasDocTreeWaitStep.Unknown);
    if mWait or FLoaded.Tree then
    begin
      Exit;
    end;
  end;
  FLoaded.Tree := True;
  FOutline.SetTree(mTree);
  FWindow.Frame.SetMessage('');
  FWindow.Frame.ForgetChildren;
  FillUnits(FWindow.Frame, FOutline);
  UpdateStatus(FWindow.Frame, FOutline);
  // Die gezeigte Seite neu laden (nach dem Speichern bzw. mit anderer Sichtbarkeit).
  if FLoaded.Page and not mTree.Stale then
  begin
    LoadPage(FPage.Address, TPageUse.Show, NoTarget);
  end
  else
  begin
    UpdateCommands(FWindow.Frame);
  end;
end;

procedure TDocBrowserState.ProjectsChanged;
begin
  if not FTreePoll.NewProjects then
  begin
    Exit;
  end;
  // Baum, Seiten, Verlauf und Seite gehören zum vorigen Projekt; Antworten darauf zeigen nichts mehr.
  Inc(FShowRequest);
  Inc(FSearchRequest);
  FHistory.Clear;
  FPage := Default(TAtlasDocPage);
  FLoaded.Page := False;
  FLoaded.Tree := False;
  FOutline.SetTree
(Default(TAtlasDocTreeInfo));
  FLink.Forget;

  if FWindow.Frame <> nil then
  begin
    FWindow.Frame.ForgetChildren;
    FWindow.Frame.ShowLayout(Default(TAtlasDocLayout));
    FWindow.Frame.ShowEmpty('');
    FWindow.Frame.SetStatus('');
    UpdateCommands(FWindow.Frame);
  end;
  if FWindow.Shown then
  begin
    LoadTree(True);
  end;
end;

procedure TDocBrowserState.UpdateCommands(AFrame: TAtlasDocBrowserFrame);
begin
  if AFrame = nil then
  begin
    Exit;
  end;
  // „Im Browser öffnen“ braucht nur den Server, nicht den Baum: Die Webseiten rechnen ihre Übersicht selbst.
  AFrame.SetCommands(FHistory.CanGoBack, FHistory.CanGoForward, FLoaded.Page and (FPage.FileName <> ''),
    FLoaded.Page and FPage.Skeleton.Exists and Assigned(FServices.Insert), True);
end;

{ Seiten }

procedure TDocBrowserState.LoadPage(const AAddress: TAtlasDocAddress; AUse: TPageUse;
  const AFallback: TAtlasDocTarget);
var
  mPage: TAtlasDocPage;
  mRequest: Integer;
begin
  if AUse = TPageUse.Show then
  begin
    Inc(FShowRequest);
  end;
  mRequest := FShowRequest;
  if FOutline.TryPage(AAddress, mPage) then
  begin
    PageLoaded(AAddress, AUse, mPage);
    Exit;
  end;
  if (AUse = TPageUse.Show) and (FWindow.Frame <> nil) then
  begin
    FWindow.Frame.ShowEmpty(TAtlasDocBrowserStrings.Text(TAtlasDocBrowserTextId.Loading));
  end;
  Ask(cAtlasDocPageMethod, FServices.Protocol.PageParams(AAddress, CurrentVisibility),
    PageAnswer(Self, AAddress, AUse, mRequest, AFallback));
end;

procedure TDocBrowserState.PageLoaded(const AAddress: TAtlasDocAddress; AUse: TPageUse;
  const APage: TAtlasDocPage);
begin
  if FWindow.Frame = nil then
  begin
    Exit;
  end;
  case AUse of
    TPageUse.Show:
      begin
        ShowPage(APage);
        SelectInTree(APage.Address);
      end;
    TPageUse.Expand:
      FWindow.Frame.SetChildren(AAddress, FOutline.Children(AAddress), True);
    TPageUse.Silent:
      begin
        FWindow.Frame.SetChildren(AAddress, FOutline.Children(AAddress), False);
        // Weg zur gezeigten Seite vollständig: jetzt wählen.
        if FLoaded.Page then
        begin
          SelectInTree(FPage.Address);
        end;
      end;
  end;
  UpdateStatus(FWindow.Frame, FOutline);
end;

procedure TDocBrowserState.ShowPage(const APage: TAtlasDocPage);
begin
  FPage := APage;
  FLoaded.Page := True;
  FWindow.Frame.ShowDoc(TAtlasDocSheet.Compose(APage), TAtlasDocSheet.Signature(APage));
  // Kinder der Unit bzw. des Typs sind mit der Seite da.
  if APage.IsUnit or (Length(APage.Members) > 0) then
  begin
    FWindow.Frame.SetChildren(APage.Address, FOutline.Children(APage.Address), False);
  end;
  UpdateCommands(FWindow.Frame);
end;

procedure TDocBrowserState.SelectInTree(const AAddress: TAtlasDocAddress);
var
  mPath: TArray<TAtlasDocAddress>;
  mIndex: Integer;
begin
  if (FWindow.Frame = nil) or (FWindow.Frame.SearchText <> '') then
  begin
    Exit;
  end;
  mPath := FOutline.PathTo(AAddress);
  // Fehlen Seiten auf dem Weg (Unit, Typ), erst laden; die Antwort wählt dann erneut.
  for mIndex := 0 to High(mPath) - 1 do
  begin
    if not FOutline.HasPage(mPath[mIndex]) then
    begin
      LoadPage(mPath[mIndex], TPageUse.Silent, NoTarget);
      Exit;
    end;
  end;
  FWindow.Frame.SelectAddress(mPath);
end;

procedure TDocBrowserState.Navigate(const AAddress: TAtlasDocAddress; AVisit: Boolean);
begin
  if AAddress.IsEmpty then
  begin
    Exit;
  end;
  if AVisit then
  begin
    FHistory.Visit(AAddress);
  end;
  LoadPage(AAddress, TPageUse.Show, NoTarget);
  UpdateCommands(FWindow.Frame);
end;

procedure TDocBrowserState.Step(AForward: Boolean);
var
  mAddress: TAtlasDocAddress;
  mMoved: Boolean;
begin
  if AForward then
  begin
    mMoved := FHistory.GoForward(mAddress);
  end
  else
  begin
    mMoved := FHistory.GoBack(mAddress);
  end;
  if mMoved then
  begin
    Navigate(mAddress, False);
  end;
end;

procedure TDocBrowserState.Expand(const AAddress: TAtlasDocAddress);
begin
  LoadPage(AAddress, TPageUse.Expand, NoTarget);
end;

procedure TDocBrowserState.Reference(const ATarget: TAtlasDocTarget);
var
  mAddress: TAtlasDocAddress;
begin
  mAddress := FOutline.ResolveLink(ATarget.Name, ATarget.UnitName);
  if mAddress.IsEmpty or not FOutline.KnowsUnit(mAddress.UnitName) then
  begin
    // Nicht im Projekt (etwa die RTL): zur Quelle, wenn der Server sie kennt.
    if ATarget.HasLocation then
    begin
      GoToSource(ATarget.FileName, ATarget.Line + 1);
    end;
    Exit;
  end;
  FHistory.Visit(mAddress);
  LoadPage(mAddress, TPageUse.Show, ATarget);
  UpdateCommands(FWindow.Frame);
end;

{ Befehle }

procedure TDocBrowserState.OpenSource(const AAddress: TAtlasDocAddress);
var
  mNode: TAtlasDocNode;
  mPage: TAtlasDocPage;
begin
  if FOutline.TryPage(AAddress, mPage) and (mPage.FileName <> '') then
  begin
    GoToSource(mPage.FileName, mPage.Line);
  end
  else if FOutline.TryNode(AAddress, mNode) then
  begin
    GoToSource(mNode.FileName, mNode.Line);
  end;
end;

procedure TDocBrowserState.CreateDoc;
var
  mError: string;
  mFile: string;
begin
  if not FLoaded.Page or not FPage.Skeleton.Exists or not Assigned(FServices.Insert) or (FWindow.Frame = nil) then
  begin
    Exit;
  end;
  mFile := AbsoluteFile(FPage.FileName);
  if not FServices.Insert(mFile, FPage.Skeleton.Line, FPage.Skeleton.Lines, mError) then
  begin
    FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.DocNotCreated, [mError]));
    Exit;
  end;
  FWindow.Frame.SetMessage(TAtlasDocBrowserStrings.Fmt(TAtlasDocBrowserTextId.DocCreated, [FPage.Address.Path]));
  // Zur Stelle, damit der Text gleich geschrieben werden kann.
  GoToSource(FPage.FileName, FPage.Skeleton.Line);
end;

procedure TDocBrowserState.OpenBrowser;
var
  mAddress: TAtlasDocAddress;
begin
  mAddress := Default(TAtlasDocAddress);
  if FLoaded.Page then
  begin
    mAddress := FPage.Address;
  end;
  // Die Adresse fragen wir jedes Mal: Nach einem Neustart des Servers hat sie einen anderen Port.
  Ask(cAtlasDocServeMethod, '{}', ServeAnswer(Self, FServices.Protocol, mAddress));
end;

procedure TDocBrowserState.Search(const AQuery: string);
begin
  Inc(FSearchRequest);
  if FWindow.Frame = nil then
  begin
    Exit;
  end;
  if AQuery = '' then
  begin
    FWindow.Frame.SetMessage('');
    RefreshChildren(FWindow.Frame, FOutline);
    if FLoaded.Page then
    begin
      SelectInTree(FPage.Address);
    end;
    Exit;
  end;
  Ask(cAtlasDocSearchMethod, FServices.Protocol.SearchParams(AQuery, cSearchLimit, CurrentVisibility),
    SearchAnswer(Self, FSearchRequest, AQuery));
end;

procedure TDocBrowserState.FilterChanged;
begin
  if FWindow.Frame = nil then
  begin
    Exit;
  end;
  FOutline.OnlyUndocumented := FWindow.Frame.OnlyUndocumented;
  if FOutline.ByFolder <> FWindow.Frame.ByFolder then
  begin
    FOutline.ByFolder := FWindow.Frame.ByFolder;
    StoreByFolder(FOutline.ByFolder);
  end;
  RefreshChildren(FWindow.Frame, FOutline);
  if FLoaded.Page then
  begin
    SelectInTree(FPage.Address);
  end;
end;

procedure TDocBrowserState.LinkChanged;
var
  mNext: TAtlasDocBrowserValues;
begin
  if FWindow.Frame = nil then
  begin
    Exit;
  end;
  mNext := TAtlasDocBrowserSettings.Stored;
  mNext.HelpDocBrowserLinkWithEditor := FWindow.Frame.LinkWithEditor;
  TAtlasDocBrowserSettings.Update(mNext);
  FLink.Forget;
  FLink.SetEnabled(FWindow.Frame.LinkWithEditor);
  if FWindow.Frame.LinkWithEditor then
  begin
    ShowCaretPage;
  end;
end;

procedure TDocBrowserState.ShowCaretPage;
var
  mCaret: TAtlasActiveEditorPos;
  mLines: TArray<string>;
  mAddress: TAtlasDocAddress;
begin
  if not Assigned(FServices.Caret) then
  begin
    Exit;
  end;
  mCaret := FServices.Caret();
  if not mCaret.Present or not TAtlasIdeFiles.ReadLines(mCaret.FileName, mLines) then
  begin
    Exit;
  end;
  FLink.Remember(mCaret.FileName, mCaret.Line);
  mAddress := FServices.Protocol.AddressAt(mLines, mCaret.Line, mCaret.FileName);
  if mAddress.IsEmpty or (FLoaded.Page and FPage.Address.SameAs(mAddress)) then
  begin
    Exit;
  end;
  // Der geladene Baum kennt die Unit nicht (etwa aus einem anderen Projekt): Seite behalten.
  if FLoaded.Tree and not FOutline.KnowsUnit(mAddress.UnitName) then
  begin
    Exit;
  end;
  Navigate(mAddress, True);
end;

procedure TDocBrowserState.ApplySettings;
begin
  if not SameText(FOutline.Visibility, CurrentVisibility) then
  begin
    FOutline.Visibility := CurrentVisibility;
    Reload;
  end;
  if FWindow.Frame <> nil then
  begin
    FWindow.Frame.SetOptions(FWindow.Frame.OnlyUndocumented,
      TAtlasDocBrowserSettings.Current.HelpDocBrowserLinkWithEditor,
      FWindow.Frame.ByFolder);
    FLink.SetEnabled(FWindow.Frame.LinkWithEditor);
  end;
end;

procedure TDocBrowserState.Reload;
begin
  FOutline.ClearPages;
  FLoaded.Tree := False;
  if FWindow.Shown then
  begin
    LoadTree(True);
  end;
end;

{ TAtlasIdeDocBrowser }

class procedure TAtlasIdeDocBrowser.Install(const AServices: TAtlasDocBrowserServices);
begin
  FreeAndNil(FState);
  Inc(FGeneration);
  FState := TDocBrowserState.Create(AServices, FGeneration);
end;

class procedure TAtlasIdeDocBrowser.Uninstall;
begin
  Inc(FGeneration);
  FreeAndNil(FState);
end;

class procedure TAtlasIdeDocBrowser.ShowWindow;
var
  mFrame: TAtlasDocBrowserFrame;
begin
  if (FState = nil) or not Active then
  begin
    Exit;
  end;
  mFrame := TDocBrowserState(FState).Window.Present;
  if mFrame = nil then
  begin
    Exit;
  end;
  TDocBrowserState(FState).LoadTree(False);
  if mFrame.Tree.CanFocus and mFrame.Tree.Showing then
  begin
    mFrame.Tree.SetFocus;
  end;
end;

class procedure TAtlasIdeDocBrowser.ShowHere;
begin
  ShowWindow;
  if (FState <> nil) and Active and (TDocBrowserState(FState).Window.Frame <> nil) then
  begin
    TDocBrowserState(FState).ShowCaretPage;
  end;
end;

class procedure TAtlasIdeDocBrowser.ApplySettings;
begin
  if FState = nil then
  begin
    Exit;
  end;
  if not Active then
  begin
    TDocBrowserState(FState).Window.Hide;
    Exit;
  end;
  TDocBrowserState(FState).ApplySettings;
end;

class procedure TAtlasIdeDocBrowser.ThemeChanged;
begin
  if FState <> nil then
  begin
    TDocBrowserState(FState).Window.ApplyTheme;
  end;
end;

class procedure TAtlasIdeDocBrowser.FileSaved(const AFileName: string);
begin
  if (FState = nil) or not Active or not TDocBrowserState(FState).Window.Shown then
  begin
    Exit;
  end;
  // Nur Pascal-Quellen ändern die Doku.
  if not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    Exit;
  end;
  TDocBrowserState(FState).Reload;
end;

class function TAtlasIdeDocBrowser.Enabled: Boolean;
begin
  Result := Active;
end;

end.
