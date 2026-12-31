/// <summary>Vervollständigung im Editor, unterste Stufe: Verträge zur Kompositionswurzel, Zustand der Liste und
/// Schließen.</summary>
/// <remarks>
/// Vervollständigung im Editor (#410), unterste Stufe: Verträge zur Kompositionswurzel, Zustand der offenen Liste
/// und Schließen. Die Klasse ist nach Aufgaben in eine Kette geteilt, damit jede Stufe überschaubar bleibt:
///   TAtlasEditorCompletionState (Zustand, Schließen, Tastatur-Hook) → TAtlasEditorCompletionSnippets (Code-Vorlagen
///   lesen, Postfix-Vorlagen) → TAtlasEditorCompletionOpen (Öffnen, Verzögerung) → TAtlasEditorCompletionCommit
///   (Übernehmen, Vorlagen einsetzen) → TAtlasEditorCompletion (Atlas.IDE.Editor.Completion.Hosting.Editor: Tasten,
///   Weitertippen, Detailpanel, Vorschau). Aufrufer verwenden nur TAtlasEditorCompletion; Beschreibung des Ablaufs
///   dort.</remarks>
unit Atlas.IDE.Editor.Completion.Hosting.EditorState;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Types,
  Vcl.ExtCtrls,
  ToolsAPI,
  Atlas.IDE.Editor.Completion.Contract,
  Atlas.IDE.Editor.Completion.Hosting.Parentheses,
  Atlas.Plugin.Completion.SnippetFormat,
  Atlas.Plugin.Completion.Snippets,
  Atlas.ToolsApi.Editor.CloseRules,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.EditorPreview,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Completion.Hosting.Placeholders,
  Atlas.IDE.Editor.Completion.Hosting.Popup,
  Atlas.Plugin.Completion.History,
  Atlas.Plugin.Completion.SavedFavorites,
  Atlas.Plugin.Documentation.Contract,
  Atlas.ToolsApi.Keys.Hook;

type
  /// <summary>Protokoll für die Diagnose (Registry-Wert Diagnose).</summary>
  TAtlasLogProc = reference to procedure(const AMessage: string);

  /// <summary>Quellen der Vervollständigung aus dem Kern (Server, XMLDoc, Code-Vorlagen); setzt die
  /// Kompositionswurzel ein. Die Funktionen wirken auf Server- und Vorlagenquelle.</summary>
  TAtlasCompletionSources = record
    /// <summary>Server; unterstützt auch IAtlasCompletionResolver.</summary>
    Server: IAtlasCompletionProvider;
    XmlDoc: IAtlasCompletionProvider;
    Snippets: IAtlasCompletionProvider;
    /// <summary>Bricht laufende Anfragen von Server und Vorlagen ab und wartet auf sie.</summary>
    Shutdown: TProc;
    /// <summary>Code-Vorlagen in der Liste und kontextabhängige Vorlagen des Servers ein/aus.</summary>
    SetSnippetsEnabled: TProc<Boolean>;
    SetSnippetList: TProc<TAtlasSnippetList>;
    /// <summary>Verlauf der lernenden Gewichtung (#418) und angeheftete Favoriten (#458) mit ihren Dateien.</summary>
    History: IAtlasIdeHistory;
    Favorites: IAtlasIdeFavorites;
    /// <summary>Teile der Vervollständigung: Sammlung der Quellen, Ablauf der Liste, Platzhalter-Modus.</summary>
    NewProviders: TAtlasCompletionProvidersFactory;
    NewController: TAtlasCompletionControllerFactory;
    NewPlaceholderSession: TAtlasPlaceholderSessionFactory;
    /// <summary>Vorschau des gewählten Eintrags im Editor (#434); nil ohne Vorschau.</summary>
    Preview: IAtlasEditorPreview;
    /// <summary>Tracker für Issue-Links in Begründungen (#1123).</summary>
    IssueUrl: TAtlasDocIssueUrl;
    /// <summary>Meldeweg des Prüfpunkts completion.items an den Selbsttest (#3638); nil: nicht melden.</summary>
    Publish: TAtlasSelfTestPublish;
  end;

  TAtlasCompletionSourcesFactory = reference to function(const ASession: TAtlasSessionFunc;
    const ALog: TAtlasLogProc): TAtlasCompletionSources;

  /// <summary>Stand der Code-Vorlagen (#51) in Liste und Server; die Postfix-Vorlagen (#188) gehen neu an den Server
  /// nach Änderung, neuem Server oder einer Minute.</summary>
  TAtlasEditorSnippetState = record
    /// <summary>Übernommener Stand von TAtlasIdeSnippets.Version; 0 = noch keiner.</summary>
    Version: Integer;
    PostfixSession: TLspSession;
    PostfixSent: UInt64;
  end;

  /// <summary>Detailpanel (#424): Schlüssel des gewählten Eintrags, Zeitpunkt der Anfrage, schon angefragt;
  /// gezeigte Überladung (#425).</summary>
  TAtlasEditorDetailState = record
    Key: string;
    Due: UInt64;
    Requested: Boolean;
    OverloadIndex: Integer;
  end;

  /// <summary>Verzögertes automatisches Öffnen (#227): Ansicht, Zeile, Zeichen und Fenster beim Auslösen.
  /// </summary>
  TAtlasEditorDelay = record
    Timer: TTimer;
    View: IOTAEditView;
    Line: Integer;
    Character: Integer;
    Window: HWND;
    State: TAtlasEditorWindowState;
    /// <summary>Invoke kommt gerade aus dem Zeitgeber.</summary>
    Running: Boolean;
  end;

  /// <summary>Zustand der offenen Vervollständigung; Fenster beim Öffnen (Fokus, oberste Zeile, Größe) für
  /// TAtlasCloseRules (#414).</summary>
  TAtlasEditorOpenState = record
    View: IOTAEditView;
    Window: HWND;
    Line: Integer;
    WordStart: Integer;
    Opened: TAtlasEditorWindowState;
  end;

  /// <summary>Commit über ein Zeichen (#429): Ende des Worts (-1 ohne) und Bytes des stehen bleibenden Zeichens.
  /// </summary>
  TAtlasEditorCommitChar = record
    WordEnd: Integer;
    SuffixBytes: Integer;
  end;

  /// <summary>Freigabe absichern (#489): Zeile (ab 1) und Datei des zuletzt übernommenen Konstruktors (0 ohne);
  /// NewLine: Das nächste automatische Öffnen kommt vom Enter am Ende dieser Zeile.</summary>
  TAtlasEditorGuard = record
    Line: Integer;
    FileName: string;
    NewLine: Boolean;
  end;

  /// <summary>"(" hinter einem Namen (#472): Das nächste automatische Öffnen kommt von dort; Stelle des zuletzt
  /// gefragten "(" (Datei, Zeile ab 1, Zeichen), damit Atlas nicht doppelt fragt.</summary>
  TAtlasEditorCall = record
    Opened: Boolean;
    FileName: string;
    Line: Integer;
    Character: Integer;
    /// <summary>Merkt die Stelle; False, wenn sie schon die zuletzt gefragte ist.</summary>
    function MoveTo(const AFileName: string; ALine, ACharacter: Integer): Boolean;
  end;

  /// <summary>Woher das nächste automatische Öffnen kommt (QueueInvoke): "(" hinter einem Namen (#472), Enter
  /// hinter einem Konstruktor (#489) oder "%" im Formatstring (#2579).</summary>
  TAtlasPendingTrigger = (Call, Guard, FormatString);

  /// <summary>Unterste Stufe der Vervollständigung im Editor: Zustand, Schließen und Tastatur-Hook.</summary>
  TAtlasEditorCompletionState = class
  protected
    FSession: TAtlasSessionFunc;
    FProviders: IAtlasCompletionProviders;
    FSources: TAtlasCompletionSources;
    FSnippets: TAtlasEditorSnippetState;
    FPlaceholders: TAtlasEditorPlaceholders;
    FPopup: TAtlasCompletionPopup;
    FDetails: TAtlasEditorDetailState;
    // Automatisch eingefügte ")" nach dem Übernehmen (#430).
    FAutoParen: TAtlasAutoParen;
    FOnOpenSignature: TProc;
    // Vorschau des gewählten Eintrags im Editor (#434).
    FPreview: IAtlasEditorPreview;
    FController: IAtlasCompletionController;
    FTimer: TTimer;
    FDelay: TAtlasEditorDelay;
    FKeys: TAtlasKeyClient;
    FNotifierIndex: Integer;
    FLog: TAtlasLogProc;
    FOpen: TAtlasEditorOpenState;
    FCommitChar: TAtlasEditorCommitChar;
    FGuard: TAtlasEditorGuard;
    FCall: TAtlasEditorCall;
    // "%" im Formatstring (#2579): wie FCall, Stelle des zuletzt gefragten "%".
    FFormat: TAtlasEditorCall;
    /// <summary>Ereignisse des Popups, die nur Ablauf, Einstellungen und Navigation brauchen.</summary>
    procedure WirePopup;
    /// <summary>Schreibt AMessage ins Protokoll.</summary>
    procedure Log(const AMessage: string);
    /// <summary>Bricht das verzögerte Öffnen ab.</summary>
    procedure CancelDelay;
    /// <summary>Gleicht Takt, Vorschau und Tastatur-Hook an, ob die Liste aktiv ist.</summary>
    procedure ActiveChanged;
    /// <summary>Blendet die Details im Popup aus und vergisst den angefragten Eintrag.</summary>
    procedure HideDetails;
    /// <summary>Meldet die Tasten der Liste beim Tastatur-Hook an; Fehler ins Protokoll.</summary>
    procedure InstallKeyHook;
    /// <summary>Meldet die Tasten der Liste beim Tastatur-Hook ab.</summary>
    procedure RemoveKeyHook;
    /// <summary>Indiziert der Server gerade (#492)?</summary>
    function IndexingNow: Boolean;
  public
    /// <summary>ASources legt die Quellen des Kerns an (Kompositionswurzel); ALog: Protokoll, nie nil.</summary>
    constructor Create(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc;
      const ASources: TAtlasCompletionSourcesFactory);
    destructor Destroy; override;
    /// <summary>Schließt die Liste und die Vorschau und bricht das verzögerte Öffnen ab.</summary>
    procedure Close;
    /// <summary>Andere Ansicht im Editor: Popup schließen und Platzhalter-Modus beenden.</summary>
    procedure ViewChanged;
    /// <summary>Bricht laufende Serveranfragen ab und wartet auf sie; vor dem Freigeben der Sitzung.</summary>
    procedure Shutdown;
    /// <summary>Ist die Liste offen, mit Treffern oder im leeren Zustand?</summary>
    function Visible: Boolean;
    /// <summary>Läuft gerade der Platzhalter-Modus einer Vorlage (#51)?</summary>
    function PlaceholdersActive: Boolean;
    /// <summary>Wurde in der Zeile des Cursors gerade ein Konstruktor übernommen (#489)? Dann fragt ";" dort
    /// nach „Mit try…finally absichern“.</summary>
    function GuardPending(const AView: IOTAEditView): Boolean;
    /// <summary>Hat Enter die Zeile des übernommenen Konstruktors gerade beendet (#489)? Der Cursor steht dann
    /// in einer leeren Zeile direkt darunter.</summary>
    function GuardNewLine(const AView: IOTAEditView): Boolean;
    /// <summary>Nach dem Übernehmen mit Klammern den Parameter-Hint öffnen (#430).</summary>
    property OnOpenSignature: TProc read FOnOpenSignature write FOnOpenSignature;
  end;

implementation

uses
  System.StrUtils,
  System.Math,
  Winapi.ShellAPI,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Documentation.Layout,
  Atlas.IDE.Editor.Framework.CompletionList.Ranking,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.IDE.Editor.Completion.Hosting.Settings,
  Atlas.IDE.Editor.Completion.Hosting.PopupView;

const
  /// <summary>Takt, in dem die offene Liste Cursor, Details und Vorschau prüft.</summary>
  cTickMs = 50;

{ TAtlasEditorCall }

function TAtlasEditorCall.MoveTo(const AFileName: string; ALine, ACharacter: Integer): Boolean;
begin
  Result := (Line <> ALine) or (Character <> ACharacter) or not TPathKeys.Same(FileName, AFileName);
  if Result then
  begin
    FileName := AFileName;
    Line := ALine;
    Character := ACharacter;
  end;
end;

/// <summary>Gezogene Breiten (#416) und eingeklapptes Panel (#428) gelten auch beim nächsten Mal.</summary>
procedure WireSettings(APopup: TAtlasCompletionPopup);
begin
  APopup.OnWidthsChanged :=
    procedure(AListWidth, APanelWidth: Integer)
    var
      mCompletion: TAtlasCompletionListValues;
    begin
      mCompletion := TAtlasCompletionListSettings.Stored;
      mCompletion.ListWidth := AListWidth;
      mCompletion.PanelWidth := APanelWidth;
      TAtlasCompletionListSettings.Update(mCompletion);
    end;
  APopup.OnPanelToggled :=
    procedure(ACollapsed: Boolean)
    var
      mCompletion: TAtlasCompletionListValues;
    begin
      mCompletion := TAtlasCompletionListSettings.Stored;
      mCompletion.PanelCollapsed := ACollapsed;
      TAtlasCompletionListSettings.Update(mCompletion);
    end;
end;

{ TAtlasEditorCompletionState }

constructor TAtlasEditorCompletionState.Create(const ASession: TAtlasSessionFunc; const ALog: TAtlasLogProc;
  const ASources: TAtlasCompletionSourcesFactory);
begin
  inherited Create;
  FSession := ASession;
  FLog := ALog;
  FNotifierIndex := -1;
  FCommitChar.WordEnd := -1;
  FSources := ASources(ASession,
    procedure(const AMessage: string)
    begin
      Log(AMessage);
    end);
  FProviders := FSources.NewProviders();
  FProviders.Add(FSources.Server);
  // XMLDoc-Tags in ///-Kommentaren (#435), lokal.
  FProviders.Add(FSources.XmlDoc);
  // Code-Vorlagen (#51), lokal; die eigenen liest RefreshSnippets beim ersten Öffnen.
  FProviders.Add(FSources.Snippets);
  FPlaceholders := TAtlasEditorPlaceholders.Create(FSources.NewPlaceholderSession);
  FPopup := TAtlasCompletionPopup.Create(nil);
  FPopup.DetailView.IssueUrl := FSources.IssueUrl;
  FController := FSources.NewController(FProviders, TAtlasCompletionPopupView.Create(FPopup, FSources.Publish));
  WirePopup;
  FPreview := FSources.Preview;
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cTickMs;
  FDelay.Timer := TTimer.Create(nil);
  FDelay.Timer.Enabled := False;
end;

destructor TAtlasEditorCompletionState.Destroy;
begin
  // Erst schließen und Anfragen beenden, solange Zeitgeber und Vorschau noch bestehen; dann freigeben.
  Shutdown;
  RemoveKeyHook;
  FreeAndNil(FPlaceholders);
  FPreview := nil;
  FTimer.Free;
  FDelay.Timer.Free;
  FController := nil;
  FPopup.Free;
  FKeys.Free;
  FSources := Default(TAtlasCompletionSources);
  FProviders := nil;
  inherited;
end;

procedure TAtlasEditorCompletionState.WirePopup;
begin
  FPopup.OnSelect :=
    procedure(APosition: Integer)
    begin
      FController.Select(APosition);
    end;
  // XMLDoc im Panel (#654): Links im Browser, Verweise mit Strg+Klick zur Deklaration.
  FPopup.OnDocLink :=
    procedure(const ALink: TAtlasDocLink; AControl: Boolean)
    begin
      if ALink.Kind = TAtlasDocLinkKind.Url then
      begin
        if StartsText('http://', ALink.Url) or StartsText('https://', ALink.Url) or
          StartsText('mailto:', ALink.Url) then
        begin
          ShellExecute(0, 'open', PChar(ALink.Url), nil, nil, SW_SHOWNORMAL);
        end;
      end
      else if AControl and ALink.Target.HasLocation then
      begin
        Close;
        TAtlasIdeNavigation.GoToLocation(ALink.Target.FileName, ALink.Target.Line, ALink.Target.Character);
      end;
    end;
  // Zeilenangabe der Warnleiste (#457): Liste schließen, Caret an den Fehler.
  FPopup.OnSyntaxLine :=
    procedure(ALine, ACharacter: Integer)
    begin
      Close;
      TAtlasIdeNavigation.GoToPosition(ALine, Max(0, ACharacter));
    end;
  FPopup.OnChip :=
    procedure(AChip: TAtlasChip)
    begin
      FController.SelectChip(AChip);
    end;
  FPopup.OnAccept :=
    procedure(APosition: Integer)
    begin
      FController.Select(APosition);
      FController.CommitSelected;
    end;
  WireSettings(FPopup);
end;

procedure TAtlasEditorCompletionState.Log(const AMessage: string);
begin
  FLog(AMessage);
end;

procedure TAtlasEditorCompletionState.CancelDelay;
begin
  FDelay.Timer.Enabled := False;
  FDelay.View := nil;
end;

procedure TAtlasEditorCompletionState.ActiveChanged;
begin
  FTimer.Enabled := FController.Active;
  if not FController.Active and (FPreview <> nil) then
  begin
    FPreview.Clear;
  end;
  if FController.Active then
  begin
    InstallKeyHook;
  end
  else
  begin
    RemoveKeyHook;
    HideDetails;
    FOpen.View := nil;
  end;
end;

procedure TAtlasEditorCompletionState.HideDetails;
begin
  FPopup.ClearDetails(False);
  FDetails.Key := '';
  FDetails.Requested := False;
end;

procedure TAtlasEditorCompletionState.InstallKeyHook;
begin
  TAtlasKeyHook.Add(FKeys);
  if not TAtlasKeyHook.Installed then
  begin
    Log('Vervollständigung: Tastatur-Hook nicht möglich: ' + SysErrorMessage(GetLastError));
  end;
end;

procedure TAtlasEditorCompletionState.RemoveKeyHook;
begin
  TAtlasKeyHook.Remove(FKeys);
end;

function TAtlasEditorCompletionState.IndexingNow: Boolean;
var
  mSession: TLspSession;
begin
  Result := False;
  if not Assigned(FSession) then
  begin
    Exit;
  end;
  mSession := FSession();
  Result := (mSession <> nil) and (mSession.IndexingText <> '');
end;

procedure TAtlasEditorCompletionState.Close;
begin
  CancelDelay;
  FController.Close;
  if FPreview <> nil then
  begin
    FPreview.Clear;
  end;
  ActiveChanged;
end;

procedure TAtlasEditorCompletionState.ViewChanged;
begin
  Close;
  if FPlaceholders <> nil then
  begin
    FPlaceholders.Stop;
  end;
end;

procedure TAtlasEditorCompletionState.Shutdown;
begin
  Close;
  if Assigned(FSources.Shutdown) then
  begin
    FSources.Shutdown();
  end;
end;

function TAtlasEditorCompletionState.Visible: Boolean;
begin
  // Auch der leere Zustand (#423) nimmt Esc entgegen.
  Result := FController.Visible or FController.Empty;
end;

function TAtlasEditorCompletionState.PlaceholdersActive: Boolean;
begin
  Result := (FPlaceholders <> nil) and FPlaceholders.Active;
end;

function TAtlasEditorCompletionState.GuardPending(const AView: IOTAEditView): Boolean;
begin
  Result := (FGuard.Line > 0) and (AView <> nil) and (AView.Buffer <> nil) and
    (AView.CursorPos.Line = FGuard.Line) and TPathKeys.Same(AView.Buffer.FileName, FGuard.FileName);
end;

function TAtlasEditorCompletionState.GuardNewLine(const AView: IOTAEditView): Boolean;
begin
  Result := (FGuard.Line > 0) and (AView <> nil) and (AView.Buffer <> nil) and
    (AView.CursorPos.Line = FGuard.Line + 1) and TPathKeys.Same(AView.Buffer.FileName, FGuard.FileName) and
    (Trim(TAtlasEditorBuffer.LineText(AView, AView.CursorPos.Line)) = '') and
    not TAtlasEditorBuffer.LineText(AView, FGuard.Line).TrimRight.EndsWith(';');
end;

end.
