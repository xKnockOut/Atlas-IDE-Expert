/// <summary>Inhalt und Aktionen des Hover-Tooltips im Editor: Verlauf, Probleme, Debug-Wert, Klicks und
/// Aktionen.</summary>
/// <remarks>
/// Inhalt des Hover-Tooltips im Editor (#442), ohne Editor-Ereignisse, Zeitgeber und Tastatur (die stehen in
/// Atlas.IDE.Editor.Hover.Hosting.Editor):
///   - TAtlasEditorHoverContent: Tooltip, Verlauf der angeklickten Typen (#588), Sitzung, Probleme an der
///     Mausposition (#398) und das Wort unter der Maus.
///   - TAtlasEditorHoverDebug: Wert im angehaltenen Debugger (#891), Erklärung „kein Zugriff“ (#840) und
///     Ersatztext der Visualisierer (#835); Zeilen und Änderungen des aufgeklappten Werts (#895) kommen über
///     IAtlasDebugValueDetails des Debuggers, die Aktionen wirken auf die gewählte Zeile. Ausdrücke mit
///     Aufrufen (Getter, Funktionen, #3110) wertet er nur aus, wenn der Debugger es erlaubt; sonst zeigt er den
///     Hinweis „braucht Aufrufe“, ein Klick darauf wertet für dieses Wort einmal mit Nebenwirkungen aus.
///   - TAtlasEditorHoverActions: Klicks im Tooltip (Typen, Pfad, Zurück, Aktionsleiste, Aktionen unter
///     Problemen #621/#909, Links der XMLDoc #654). „Beispiel zeigen“ (#145) holt den Katalogtext über
///     TAtlasHoverServices.RuleExample, klappt ihn im Tooltip auf und heftet ihn an; ein neuer Hover beginnt
///     zugeklappt. Ein Klick auf einen Typ holt dessen Inhalt im Hintergrund (TAtlasBackgroundRequest); der
///     Hauptthread wartet nie auf den Server. Bleibt die Antwort aus (Zeitlimit, Server weg), bleibt der Tooltip, wie
///     er ist, und das Protokoll bekommt eine Zeile, kein Fehlerbericht.
/// Die Stufen bauen aufeinander auf; TAtlasEditorHover ist die oberste.</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.EditorContent;

interface

uses
  System.SysUtils,
  System.Types,
  Vcl.Controls,
  Vcl.Menus,
  ToolsAPI,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Lsp.BackgroundRequest,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.IDE.Editor.Hover.Hosting.View,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Base.Foundation.DebugValues,
  Atlas.IDE.Base.Foundation.Results,
  Atlas.IDE.Base.Foundation.SelfTest,
  Atlas.IDE.Editor.Hover.Hosting.Tip;

type
  TAtlasHoverSessionFunc = TFunc<TLspSession>;
  TAtlasHoverLogFunc = reference to procedure(const AMessage: string);
  /// <summary>Probleme an der Stelle (0-basiert, #398).</summary>
  TAtlasHoverProblemsFunc = reference to function(const AFileName: string; ALine, ACharacter: Integer):
    TArray<TAtlasProblem>;
  /// <summary>Bedient Atlas die Datei? Sonst zeigt die IDE ihren eigenen Tooltip.</summary>
  TAtlasHoverHandlesFunc = reference to function(const AFileName: string): Boolean;
  /// <summary>Code-Aktion mit Kennung ATag für den Bereich des Problems ausführen (#621).</summary>
  TAtlasHoverProblemActionProc = reference to procedure(const AProblem: TAtlasProblem; const ATag: string);
  /// <summary>Katalogtext der Regel ARule (#145) an ADone im Hauptthread, sofort oder nach der Antwort des Servers.
  /// </summary>
  TAtlasHoverRuleExampleProc = reference to procedure(const ARule: string; const ADone: TAtlasRuleExplanationEvent);
  /// <summary>Ersatztext für den Wert AExpression (eigene Regel #854, sonst Visualisierer #835); ATypeChain ist der
  /// Typ, dann seine Vorfahren, AText der Text der IDE. '' = den Text der IDE lassen.</summary>
  TAtlasHoverVisualizeFunc = reference to function(const AExpression: string; const ATypeChain: TArray<string>;
    const AText: string): string;
  /// <summary>Erklärung eines Problems aus dem Katalog (#54); Known False ohne Eintrag.</summary>
  TAtlasHoverExplanationFunc = reference to function(const AProblem: TAtlasProblem): TAtlasHoverExplanation;
  /// <summary>Lässt sich unter AProblem erwartet und erhalten eines fehlgeschlagenen Tests vergleichen (#1779)?
  /// </summary>
  TAtlasHoverComparableFunc = reference to function(const AProblem: TAtlasProblem): Boolean;

  /// <summary>Was der Hover von den Modulen und von Base braucht; setzt die Kompositionswurzel. Ein leeres Feld:
  /// Die Funktion fehlt im Tooltip.</summary>
  TAtlasHoverServices = record
    /// <summary>Erklärungen zu Compilermeldungen und Regeln (#54, hover.explainMessages).</summary>
    Explanation: TAtlasHoverExplanationFunc;
    /// <summary>Fehlgeschlagene Tests mit erwartetem und erhaltenem Wert (#1779).</summary>
    Comparable: TAtlasHoverComparableFunc;
    /// <summary>Ersatztext der Visualisierer (#835).</summary>
    Visualize: TAtlasHoverVisualizeFunc;
    /// <summary>Aktion unter einem Problem (#621); der Tooltip kennt die Editorbefehle nicht.</summary>
    ProblemAction: TAtlasHoverProblemActionProc;
    /// <summary>Katalogtext für „Beispiel zeigen“ (#145).</summary>
    RuleExample: TAtlasHoverRuleExampleProc;
    /// <summary>Wird „Fehlalarm melden …“ (#2604) gerade angeboten?</summary>
    FalseAlarmOffered: TFunc<Boolean>;
    /// <summary>Quelle der Debugwerte (#891).</summary>
    DebugValues: IAtlasDebugValueLookup;
    /// <summary>Ergebnisfenster für „Verwendungen“ (#400).</summary>
    Results: IAtlasResultsCommands;
    /// <summary>Tracker für Issue-Links in Begründungen (#1123).</summary>
    IssueUrl: TAtlasDocIssueUrl;
    /// <summary>Meldeweg des Prüfpunkts hover.text an den Selbsttest (#3638).</summary>
    Publish: TAtlasSelfTestPublish;
  end;

  /// <summary>Lebt der Tooltip noch? Hintergrund-Anfragen prüfen das, bevor sie ihr Ergebnis zeigen.</summary>
  TAtlasHoverAlive = class(TInterfacedObject)
  private
    FAlive: Boolean;
  public
    /// <summary>Lebt der Tooltip noch?</summary>
    property Alive: Boolean read FAlive write FAlive;
  end;

  /// <summary>Tooltip, Verlauf, Sitzung, Probleme und das Wort unter der Maus.</summary>
  TAtlasEditorHoverContent = class
  protected
    FTip: TAtlasHoverTip;
    FHistory: IAtlasHoverHistory;
    FRules: IAtlasHoverRules;
    FUsagesCount: Integer;
    FSession: TAtlasHoverSessionFunc;
    FLog: TAtlasHoverLogFunc;
    FProblemsAt: TAtlasHoverProblemsFunc;
    FHandles: TAtlasHoverHandlesFunc;
    FServices: TAtlasHoverServices;
    // Probleme an der Mausposition; nur Probleme, wenn dort kein Bezeichner steht.
    FProblems: TArray<TAtlasProblem>;
    // Aufgeklappte Beispiele je Problem (#145), gleicher Index wie FProblems; neu je Hover.
    FExamples: TArray<TAtlasRuleExplanation>;
    // FAlive endet mit dem Objekt; Hintergrund-Anfragen und späte Rückrufe prüfen es.
    FAlive: TAtlasHoverAlive;
    FAliveRef: IInterface;
    // Bezeichner unter der Maus bzw. im offenen Tooltip.
    FEditor: TWinControl;
    FView: IOTAEditView;
    FLine: Integer;
    FStart: Integer;
    FMouseCharacter: Integer;
    FProblemsOnly: Boolean;
    FWordRect: TRect;
    FKey: string;
    FShownKey: string;
    /// <summary>Schreibt AMessage ins Protokoll.</summary>
    procedure Log(const AMessage: string);
    /// <summary>Bedient Atlas die Datei AFileName? Ohne Prüfung jede.</summary>
    function Handles(const AFileName: string): Boolean;
    /// <summary>Angemeldete Quelle der Debugwerte; nil ohne Quelle.</summary>
    function DebugSource: IAtlasDebugValueSource;
    /// <summary>Ergänzungen des Debuggers; False ohne Quelle.</summary>
    function DebugDetails(out ADetails: IAtlasDebugValueDetails): Boolean;
    /// <summary>Ist mit einer Quelle der Debugwerte ein Prozess angehalten?</summary>
    function DebugStopped: Boolean;
    /// <summary>Laufende Sitzung; nil ohne Server.</summary>
    function CurrentSession: TLspSession;
    /// <summary>Inhalt für den Tooltip aus Verlauf, Einstellungen und Problemen.</summary>
    function CurrentView: TAtlasHoverView; virtual;
    /// <summary>Erklärungen zu AProblems (#54); nil, wenn abgeschaltet.</summary>
    function Explanations(const AProblems: TArray<TAtlasProblem>): TArray<TAtlasHoverExplanation>;
    /// <summary>„Vergleichen“ je Problem (#1779); nil ohne den Dienst.</summary>
    function Comparisons(const AProblems: TArray<TAtlasProblem>): TArray<Boolean>;
    /// <summary>Übernimmt die Einstellungen in den Tooltip, vor dem ersten Anzeigen wie vor jedem
    /// Auffrischen.</summary>
    procedure ApplyTipSettings;
    /// <summary>Übernimmt die Einstellungen in den Tooltip und zeigt den aktuellen Inhalt neu.</summary>
    procedure Refresh;
    /// <summary>Steht die Maus über dem gezeigten Tooltip?</summary>
    function MouseOverTip: Boolean;
    /// <summary>Liegt der Editor unter der Maus (kein anderes Fenster davor)?</summary>
    function MouseOverEditor: Boolean;
  public
    /// <summary>ALog: Protokoll, nie nil; AServices: Dienste der Module und von Base.</summary>
    constructor Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
      const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc;
      const AHandles: TAtlasHoverHandlesFunc; const AServices: TAtlasHoverServices);
    destructor Destroy; override;
    /// <summary>Blendet den Tooltip aus und vergisst Verlauf, Probleme und Wort.</summary>
    procedure Hide; virtual;
  end;

  /// <summary>Wert im angehaltenen Debugger (#891) samt Erklärung (#840) und Visualisierern (#835).</summary>
  TAtlasEditorHoverDebug = class(TAtlasEditorHoverContent)
  private
    /// <summary>Kontextmenü einer Zeile des aufgeklappten Werts (#895), beim ersten Rechtsklick angelegt.</summary>
    FMenu: TPopupMenu;
    /// <summary>Ersatztext der Visualisierer (#835) zu FDebugValue und Deklaration; Schlüssel des letzten Aufrufs.
    /// </summary>
    FVisualizedKey: string;
    FVisualized: string;
    /// <summary>Wort, für das ein Klick Aufrufe erlaubt hat (#3110); FCallsHint: Der Wert ist der Hinweis
    /// „braucht Aufrufe“.</summary>
    FCallsKey: string;
    FCallsHint: Boolean;
    /// <summary>Wert AValue zum Wort AKey ist da: im offenen Tooltip zeigen oder schließen, wenn nichts
    /// bleibt.</summary>
    procedure DebugValueDone(const AKey: string; const AValue: TAtlasDebugValue);
    /// <summary>AValue mit Erklärung „kein Zugriff“ (#840), wenn der Debugger sie gibt; die fertige an
    /// DebugValueDone.</summary>
    function Explain(const AKey: string; const AValue: TAtlasDebugValue): TAtlasDebugValue;
    /// <summary>FDebugValue, aufbereitet von den Visualisierern (#835), sobald Wert und Typ bekannt sind.</summary>
    function VisualizedDebugValue: TAtlasDebugValue;
    /// <summary>Klick auf die Korrektur des Debug-Werts, etwa „Mit Aufrufen auswerten“.</summary>
    procedure TipDebugFix(Sender: TObject; AIndex: Integer);
    /// <summary>Aktion AIndex der gewählten Zeile des Debug-Werts ausführen.</summary>
    procedure TipDebugAction(Sender: TObject; AIndex: Integer);
    /// <summary>Klick auf Zeile AIndex des Debug-Werts: wählen, auf- bzw. zuklappen; AMenu öffnet das
    /// Kontextmenü.</summary>
    procedure TipDebugRow(Sender: TObject; AIndex: Integer; AMenu: Boolean);
    /// <summary>Aktionen der gewählten Zeile als Kontextmenü (#895).</summary>
    procedure DebugRowMenu;
    /// <summary>Eintrag des Kontextmenüs einer Zeile: dessen Aktion ausführen.</summary>
    procedure DebugMenuClick(Sender: TObject);
    /// <summary>Refresh, solange derselbe Bezeichner im Tooltip steht (nachgereichte Kinder, #895).</summary>
    function DebugTreeRefresh: TProc;
    /// <summary>Laufende Auswertung der Debugwerte verwerfen (Quelle aus der Registry, sonst nichts).</summary>
    procedure CancelDebug;
    /// <summary>Darf FDebugExpression mit Aufrufen ausgewertet werden: erlaubt vom Debugger oder per
    /// Klick auf den Hinweis für dieses Wort (#3110)?</summary>
    function CallsAllowed: Boolean;
    /// <summary>Hinweis statt Wert: Der Ausdruck braucht Aufrufe, Klick wertet aus (#3110).</summary>
    function CallsHint: TAtlasDebugValue;
  protected
    // Ausdruck unter der Maus ('' ohne angehaltenen Prozess) und sein Wert.
    FDebugExpression: string;
    FDebugValue: TAtlasDebugValue;
    /// <summary>Wert des Ausdrucks unter der Maus anfordern (#891); verzögerte Werte ergänzt DebugValueDone.</summary>
    procedure EvaluateDebugValue;
    function CurrentView: TAtlasHoverView; override;
  public
    /// <summary>Inhalt mit Sitzung ASession, Regeln ARules, Protokoll ALog, Problemen AProblemsAt, Dateiprüfung
    /// AHandles und Diensten AServices.</summary>
    constructor Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
      const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc;
      const AHandles: TAtlasHoverHandlesFunc; const AServices: TAtlasHoverServices);
    destructor Destroy; override;
    procedure Hide; override;
  end;

  /// <summary>Klicks und Aktionen im Tooltip.</summary>
  TAtlasEditorHoverActions = class(TAtlasEditorHoverDebug)
  private
    /// <summary>„Beispiel zeigen“ bzw. „ausblenden“ unter Problem AProblem (#145).</summary>
    procedure ToggleExample(AProblem: Integer);
    /// <summary>Katalogtext ist da: aufklappen, wenn derselbe Tooltip (AKey) noch dasselbe Problem zeigt.</summary>
    procedure ExampleDone(const AKey: string; AProblem: Integer; const ARule: string;
      const AExplanation: TAtlasRuleExplanation);
    /// <summary>Merkt das Beispiel AExample zu Problem AProblem und zeigt es im Tooltip.</summary>
    procedure SetExample(AProblem: Integer; const AExample: TAtlasRuleExplanation);
    /// <summary>Klick auf einen Typ: anheften und Inhalt holen; mit Strg zur Deklaration springen.</summary>
    procedure TipLink(Sender: TObject; const ARef: TAtlasHoverTypeRef; AControl: Boolean);
    /// <summary>Klick in der Pfadzeile: springt auf Eintrag AIndex des Verlaufs.</summary>
    procedure TipPath(Sender: TObject; AIndex: Integer);
    /// <summary>Zeilenangabe angeklickt (#3331): Sprung zur Zeile ALine (0-basiert) in der Datei des Hovers.
    /// </summary>
    procedure TipSourceLine(Sender: TObject; ALine: Integer);
    /// <summary>Aktion AAction der Leiste ausführen; Fehler gehen an die Sicherung.</summary>
    procedure TipAction(Sender: TObject; AAction: TAtlasHoverAction);
    /// <summary>Link (href) in der XMLDoc (#654): im Browser öffnen.</summary>
    procedure TipUrl(Sender: TObject; const AUrl: string);
    /// <summary>Aktion AAction zu Problem AProblem: Beispiel umschalten oder an den Dienst ProblemAction
    /// geben.</summary>
    procedure TipProblemAction(Sender: TObject; AProblem: Integer; AAction: TAtlasHoverProblemAction;
      AItem: Integer);
    /// <summary>Zeigt die Verwendungen des gezeigten Symbols im Ergebnisfenster; ihre Anzahl kommt danach in den
    /// Tooltip.</summary>
    procedure ShowUsages;
    /// <summary>Referenzsuche fertig: Anzahl in den Tooltip, wenn er noch denselben Verlauf (AStamp) zeigt.
    /// </summary>
    procedure UsagesDone(AStamp, ACount: Integer);
    /// <summary>Strg+C: markierter Doku-Text, Liste der published-Mitglieder oder Deklaration.</summary>
    procedure CopyToClipboard(const AData: TAtlasHoverData);
    /// <summary>Inhalt zum Typ ARef im Hintergrund holen; das Ergebnis kommt in LinkDone.</summary>
    procedure StartLink(ASession: TLspSession; const ARef: TAtlasHoverTypeRef);
    /// <summary>Antwort im Hauptthread: anhängen, wenn der Tooltip noch denselben Verlauf (AStamp) zeigt; ein
    /// inzwischen geklickter Typ wird danach geholt.</summary>
    procedure LinkDone(const ARef: TAtlasHoverTypeRef; const AData: TAtlasHoverData; AStamp: Integer; AOk: Boolean;
      const AError: string);
  protected
    // Klick auf einen Typ (#588): eine Anfrage zur Zeit; ein Klick währenddessen wartet in FPendingLink.
    FLinkRequest: TAtlasBackgroundRequest;
    FPendingLink: TAtlasHoverTypeRef;
    FHasPendingLink: Boolean;
    // Stand des Verlaufs beim wartenden Klick; nach Esc oder Zurück gilt der Klick nicht mehr.
    FPendingStamp: Integer;
    /// <summary>Zurück im Verlauf des Tooltips.</summary>
    procedure TipBack(Sender: TObject);
    /// <summary>Führt AAction aus: springen, Verwendungen, kopieren oder Hilfe.</summary>
    procedure Execute(AAction: TAtlasHoverAction);
  public
    /// <summary>Tooltip mit Sitzung ASession, Regeln ARules, Protokoll ALog, Problemen AProblemsAt, Dateiprüfung
    /// AHandles und Diensten AServices.</summary>
    constructor Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
      const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc;
      const AHandles: TAtlasHoverHandlesFunc; const AServices: TAtlasHoverServices);
    destructor Destroy; override;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  Vcl.Forms,
  Vcl.Clipbrd,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Hover.DebugValue,
  Atlas.Plugin.Editor.Settings,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Editor.Hover.Hosting.ProbeValue,
  Atlas.IDE.Editor.Hover.Hosting.Settings,
  Atlas.IDE.Editor.Hover.Hosting.Texts;

{ TAtlasEditorHoverContent }

constructor TAtlasEditorHoverContent.Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
  const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc; const AHandles: TAtlasHoverHandlesFunc;
  const AServices: TAtlasHoverServices);
begin
  inherited Create;
  FSession := ASession;
  FRules := ARules;
  FLog := ALog;
  FProblemsAt := AProblemsAt;
  FHandles := AHandles;
  FServices := AServices;
  FUsagesCount := -1;
  FTip := TAtlasHoverTip.Create(nil);
  FHistory := ARules.NewHistory;
  FAlive := TAtlasHoverAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasEditorHoverContent.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Alive := False;
  end;
  FTip.Free;
  FHistory := nil;
  inherited Destroy;
end;

procedure TAtlasEditorHoverContent.Log(const AMessage: string);
begin
  FLog(AMessage);
end;

function TAtlasEditorHoverContent.Handles(const AFileName: string): Boolean;
begin
  Result := not Assigned(FHandles) or FHandles(AFileName);
end;

function TAtlasEditorHoverContent.DebugSource: IAtlasDebugValueSource;
begin
  Result := nil;
  if FServices.DebugValues <> nil then
  begin
    Result := FServices.DebugValues.Source;
  end;
end;

function TAtlasEditorHoverContent.DebugDetails(out ADetails: IAtlasDebugValueDetails): Boolean;
begin
  ADetails := nil;
  Result := (FServices.DebugValues <> nil) and FServices.DebugValues.Details(ADetails);
end;

function TAtlasEditorHoverContent.DebugStopped: Boolean;
var
  mSource: IAtlasDebugValueSource;
begin
  mSource := DebugSource;
  Result := (mSource <> nil) and mSource.Stopped;
end;

function TAtlasEditorHoverContent.CurrentSession: TLspSession;
begin
  Result := TLspSession.From(FSession);
end;

/// <summary>Neu zugewiesen (#712): nur mit der Einstellung und für die gewählten Arten; der Server kennt sie
/// nicht.</summary>
function ShowsReassigned(const ARules: IAtlasHoverRules; const AData: TAtlasHoverData): Boolean;
var
  mTargets, mStyle, mColor: string;
  mEnabled: Boolean;
begin
  mEnabled := TAtlasEditorSettings.ReassignedOn(mTargets, mStyle, mColor) and
    not TAtlasGuard.Disabled(TAtlasFeature.Reassigned);
  Result := ARules.ShowsReassigned(mEnabled, mTargets, AData.ReassignedTarget);
end;

function TAtlasEditorHoverContent.CurrentView: TAtlasHoverView;
begin
  Result := TAtlasHoverView.Create(FHistory.Current);
  Result.Path := FHistory.Path;
  Result.Pinned := FHistory.Pinned;
  Result.CanGoBack := FHistory.CanGoBack;
  Result.UsagesCount := FUsagesCount;
  Result.FalseAlarmOffered := Assigned(FServices.FalseAlarmOffered) and FServices.FalseAlarmOffered();
  Result.IssueUrl := FServices.IssueUrl;
  // Anzeige der XMLDoc (#654): hints aus settings.json meldet der Server, sonst die Optionen des Plugins
  // (dieselben Werte, #227).
  if Result.Data.Display.Known then
  begin
    Result.Display := Result.Data.Display;
  end
  else
  begin
    Result.Display := TAtlasDocDisplay.Create(TAtlasDocDisplay.ExpandOf(TAtlasEditorSettings.Current.XmlDocExpand),
      TAtlasEditorSettings.Current.XmlDocMaxLines);
  end;
  if not ShowsReassigned(FRules, Result.Data) then
  begin
    Result.Data.ClearReassigned;
  end;
  // Probleme gehören zur Stelle im Editor, nicht zu angeklickten Typen.
  if FHistory.Count <= 1 then
  begin
    Result.Problems := FProblems;
    Result.Explanations := Explanations(FProblems);
    Result.Comparisons := Comparisons(FProblems);
    Result.Examples := FExamples;
  end;
end;

function TAtlasEditorHoverContent.Explanations(const AProblems: TArray<TAtlasProblem>):
  TArray<TAtlasHoverExplanation>;
var
  mIndex: Integer;
begin
  Result := nil;
  if not Assigned(FServices.Explanation) or not TAtlasHoverSettings.Current.HoverExplainMessages then
  begin
    Exit;
  end;
  SetLength(Result, Length(AProblems));
  for mIndex := 0 to High(AProblems) do
  begin
    Result[mIndex] := FServices.Explanation(AProblems[mIndex]);
  end;
end;

function TAtlasEditorHoverContent.Comparisons(const AProblems: TArray<TAtlasProblem>): TArray<Boolean>;
var
  mIndex: Integer;
begin
  Result := nil;
  if not Assigned(FServices.Comparable) then
  begin
    Exit;
  end;
  SetLength(Result, Length(AProblems));
  for mIndex := 0 to High(AProblems) do
  begin
    Result[mIndex] := FServices.Comparable(AProblems[mIndex]);
  end;
end;

procedure TAtlasEditorHoverContent.ApplyTipSettings;
begin
  FTip.ProblemActions := TAtlasHoverSettings.Current.HoverProblemActions;
  FTip.RuleExamples := TAtlasHoverSettings.Current.HoverRuleExamples;
  FTip.HideCompilerCode := not TAtlasEditorSettings.Current.ProblemsShowCompilerCode;
  FTip.MembersMaxLines := TAtlasHoverSettings.Current.HoverMembersMaxLines;
  FTip.SignatureParams := TAtlasHoverSettings.Current.HoverSignatureParams;
end;

procedure TAtlasEditorHoverContent.Refresh;
var
  mView: TAtlasHoverView;
begin
  ApplyTipSettings;
  mView := CurrentView;
  FTip.UpdateContent(mView);
  TAtlasHoverProbe.Show(FServices.Publish, mView);
end;

function TAtlasEditorHoverContent.MouseOverTip: Boolean;
begin
  Result := FTip.IsShown and PtInRect(FTip.BoundsRect, Mouse.CursorPos);
end;

function TAtlasEditorHoverContent.MouseOverEditor: Boolean;
var
  mUnder: HWND;
begin
  // Liegt ein anderes Fenster über dem Editor (z. B. „Units suchen“), kein Tooltip darüber.
  mUnder := WindowFromPoint(Mouse.CursorPos);
  Result := (FEditor <> nil) and FEditor.HandleAllocated and
    ((mUnder = FEditor.Handle) or IsChild(FEditor.Handle, mUnder));
end;

procedure TAtlasEditorHoverContent.Hide;
begin
  FTip.HidePopup;
  TAtlasHoverProbe.Hide(FServices.Publish);
  FHistory.Clear;
  FProblems := nil;
  FExamples := nil;
  FUsagesCount := -1;
  FShownKey := '';
  FKey := '';
  FView := nil;
end;

{ TAtlasEditorHoverDebug }

constructor TAtlasEditorHoverDebug.Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
  const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc; const AHandles: TAtlasHoverHandlesFunc;
  const AServices: TAtlasHoverServices);
begin
  inherited Create(ASession, ARules, ALog, AProblemsAt, AHandles, AServices);
  FTip.OnDebugFix := TipDebugFix;
  FTip.OnDebugAction := TipDebugAction;
  FTip.OnDebugRow := TipDebugRow;
end;

destructor TAtlasEditorHoverDebug.Destroy;
begin
  FMenu.Free;
  CancelDebug;
  inherited Destroy;
end;

procedure TAtlasEditorHoverDebug.CancelDebug;
var
  mSource: IAtlasDebugValueSource;
begin
  mSource := DebugSource;
  if mSource <> nil then
  begin
    mSource.Cancel;
  end;
end;

function TAtlasEditorHoverDebug.CurrentView: TAtlasHoverView;
var
  mDetails: IAtlasDebugValueDetails;
begin
  Result := inherited CurrentView;
  // Der Wert im Debugger gehört zur Stelle im Editor, nicht zu angeklickten Typen.
  if FHistory.Count <= 1 then
  begin
    Result.DebugValue := VisualizedDebugValue;
    if Result.DebugValue.State <> TAtlasDebugValueState.Value then
    begin
      Exit;
    end;
    // Baum, Etiketten und Aktionen ergänzt der Debugger (IAtlasDebugValueDetails); ohne ihn bleibt der Wert.
    if not DebugDetails(mDetails) then
    begin
      Exit;
    end;
    if FView <> nil then
    begin
      Result.DebugValue := mDetails.Decorate(Result.DebugValue, FView.Buffer.FileName, FLine, DebugTreeRefresh());
    end;
    // Aktionen wirken auf die gewählte Zeile (#895).
    Result.DebugValue.Actions := mDetails.Actions(FRules.Subject(Result.DebugValue, FTip.DebugSelectedIndex));
  end;
end;

procedure TAtlasEditorHoverDebug.Hide;
begin
  CancelDebug;
  FDebugValue := Default(TAtlasDebugValue);
  FVisualizedKey := '';
  FVisualized := '';
  inherited Hide;
end;

procedure TAtlasEditorHoverDebug.DebugValueDone(const AKey: string; const AValue: TAtlasDebugValue);
begin
  // Nur für das Wort, auf dem die Maus noch steht: Eine ältere Auswertung kann noch antworten.
  if AKey <> FKey then
  begin
    Exit;
  end;
  FDebugValue := AValue;
  if not FTip.IsShown or (FShownKey <> AKey) then
  begin
    Exit;
  end;
  // Kein Wert (Fehler, weitergelaufen) und sonst nichts zu zeigen: schließen.
  if not FRules.HasContent(FHistory.Current.Found, Length(FProblems), FDebugValue.Visible) then
  begin
    Hide;
  end
  else
  begin
    Refresh;
  end;
end;

function TAtlasEditorHoverDebug.Explain(const AKey: string; const AValue: TAtlasDebugValue): TAtlasDebugValue;
var
  mOwner: TAtlasEditorHoverDebug;
  mAlive: TAtlasHoverAlive;
  mAliveRef: IInterface;
  mDetails: IAtlasDebugValueDetails;
begin
  Result := AValue;
  if not FRules.NeedsExplanation(AValue) or (AKey <> FKey) or
    not DebugDetails(mDetails) then
  begin
    Exit;
  end;
  mOwner := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  Result := mDetails.Explain(AValue,
    procedure(const ADone: TAtlasDebugValue)
    begin
      // mAliveRef hält die Markierung, bis die Erklärung kommt; das Objekt selbst kann schon weg sein.
      if mAlive.Alive and (mAliveRef <> nil) then
      begin
        mOwner.DebugValueDone(AKey, ADone);
      end;
    end);
end;

function TAtlasEditorHoverDebug.VisualizedDebugValue: TAtlasDebugValue;
var
  mData: TAtlasHoverData;
  mKey: string;
begin
  Result := FDebugValue;
  if (FDebugValue.State <> TAtlasDebugValueState.Value) or not Assigned(FServices.Visualize) then
  begin
    Exit;
  end;
  mData := FHistory.Current;
  if not mData.Found then
  begin
    Exit;
  end;
  // Einmal je Wert und Typ: Die Visualisierer werten im Debugger aus, Refresh kommt öfter.
  mKey := FRules.VisualizeKey(FDebugValue, mData.Declaration);
  if mKey <> FVisualizedKey then
  begin
    FVisualizedKey := mKey;
    FVisualized := FServices.Visualize(FDebugValue.Expression, FRules.TypeChain(mData), FDebugValue.Text);
  end;
  if FVisualized <> '' then
  begin
    Result := TAtlasDebugValue.Evaluated(FDebugValue.Expression, FVisualized);
  end;
end;

procedure TAtlasEditorHoverDebug.TipDebugFix(Sender: TObject; AIndex: Integer);
var
  mValue: TAtlasDebugValue;
  mDetails: IAtlasDebugValueDetails;
begin
  try
    mValue := FTip.View.DebugValue;
    if FCallsHint then
    begin
      // „Mit Aufrufen auswerten“ (#3110): nur für dieses Wort, der Tooltip bleibt offen.
      FCallsKey := FKey;
      EvaluateDebugValue;
      Refresh;
      Exit;
    end;
    if not DebugDetails(mDetails) or (AIndex < 0) or (AIndex > High(mValue.Note.Fixes)) then
    begin
      Exit;
    end;
    Hide;
    mDetails.Fix(mValue, AIndex);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverDebug.TipDebugAction(Sender: TObject; AIndex: Integer);
var
  mValue: TAtlasDebugValue;
  mFileName: string;
  mLine: Integer;
  mDetails: IAtlasDebugValueDetails;
begin
  try
    mValue := FRules.Subject(FTip.View.DebugValue, FTip.DebugSelectedIndex);
    if not DebugDetails(mDetails) or (FView = nil) or (AIndex < 0) or
      (AIndex > High(mValue.Actions)) then
    begin
      Exit;
    end;
    // Stelle vor Hide sichern: Hide vergisst den Bezeichner unter der Maus.
    mFileName := FView.Buffer.FileName;
    mLine := FLine;
    Hide;
    mDetails.Act(mValue, mFileName, mLine, mValue.Actions[AIndex].Id);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverDebug.TipDebugRow(Sender: TObject; AIndex: Integer; AMenu: Boolean);
var
  mDetails: IAtlasDebugValueDetails;
begin
  try
    if AMenu then
    begin
      DebugRowMenu;
      Exit;
    end;
    // Klick wählt die Zeile; aufklappbare klappen, Getter und „weitere …“ werten aus. Refresh holt die neuen
    // Zeilen und die Aktionen der gewählten.
    if DebugDetails(mDetails) then
    begin
      mDetails.Row(FTip.View.DebugValue, AIndex);
    end;
    Refresh;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverDebug.DebugRowMenu;
var
  mActions: TArray<TAtlasDebugValueFix>;
  mItem: TMenuItem;
  mIndex: Integer;
begin
  // Aktionen der eben gewählten Zeile (Refresh rechnet sie neu) als Kontextmenü.
  Refresh;
  mActions := FTip.View.DebugValue.Actions;
  if Length(mActions) = 0 then
  begin
    Exit;
  end;
  if FMenu = nil then
  begin
    FMenu := TPopupMenu.Create(nil);
  end;
  FMenu.Items.Clear;
  for mIndex := 0 to High(mActions) do
  begin
    mItem := TMenuItem.Create(FMenu);
    mItem.Caption := mActions[mIndex].Caption;
    mItem.Tag := mIndex;
    mItem.OnClick := DebugMenuClick;
    FMenu.Items.Add(mItem);
  end;
  FMenu.Popup(Mouse.CursorPos.X, Mouse.CursorPos.Y);
end;

procedure TAtlasEditorHoverDebug.DebugMenuClick(Sender: TObject);
begin
  TipDebugAction(Sender, TMenuItem(Sender).Tag);
end;

function TAtlasEditorHoverDebug.DebugTreeRefresh: TProc;
var
  mOwner: TAtlasEditorHoverDebug;
  mAlive: TAtlasHoverAlive;
  mAliveRef: IInterface;
  mKey: string;
begin
  mOwner := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  mKey := FKey;
  Result :=
    procedure
    begin
      if mAlive.Alive and (mAliveRef <> nil) and (mOwner.FShownKey = mKey) and mOwner.FTip.IsShown then
      begin
        mOwner.Refresh;
      end;
    end;
end;

function TAtlasEditorHoverDebug.CallsAllowed: Boolean;
var
  mDetails: IAtlasDebugValueDetails;
begin
  Result := ((FCallsKey <> '') and (FCallsKey = FKey)) or
    (DebugDetails(mDetails) and mDetails.SideEffectsAllowed);
end;

function TAtlasEditorHoverDebug.CallsHint: TAtlasDebugValue;
begin
  Result := TAtlasDebugValue.Failed(FDebugExpression, '');
  Result.Note.Caption := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugNeedsCalls);
  Result.Note.Reason := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugNeedsCallsReason);
  Result.Note.Fixes := [TAtlasDebugValueFix.Create(0,
    TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverDebugEvaluateCalls))];
end;

procedure TAtlasEditorHoverDebug.EvaluateDebugValue;
var
  mOwner: TAtlasEditorHoverDebug;
  mKey: string;
  mCalls: Boolean;
  mDone: TAtlasDebugValueEvent;
  mSource: IAtlasDebugValueSource;
begin
  CancelDebug;
  FDebugValue := Default(TAtlasDebugValue);
  FCallsHint := False;
  if (FDebugExpression = '') or FProblemsOnly or not TAtlasEditorSettings.Current.DebugHoverValues then
  begin
    Exit;
  end;
  mCalls := TAtlasDebugExpression.HasCall(FDebugExpression);
  if mCalls and not CallsAllowed then
  begin
    FDebugValue := CallsHint;
    FCallsHint := True;
    Exit;
  end;
  mOwner := Self;
  mKey := FKey;
  // Im Hauptthread: Der Debugger der IDE ist nicht threadsicher. Sofortige Werte stehen gleich im Tooltip.
  // Anonyme Methode als Argument bei Überladungen (E2250 in Delphi): erst in eine typisierte Variable.
  mDone :=
    procedure(const AValue: TAtlasDebugValue)
    begin
      mOwner.DebugValueDone(mKey, mOwner.Explain(mKey, AValue));
    end;
  mSource := DebugSource;
  if mSource = nil then
  begin
    Exit;
  end;
  FDebugValue := Explain(mKey, mSource.Evaluate(FDebugExpression, FView.Buffer.FileName, FLine, mCalls, mDone));
end;

{ TAtlasEditorHoverActions }

constructor TAtlasEditorHoverActions.Create(const ASession: TAtlasHoverSessionFunc; const ARules: IAtlasHoverRules;
  const ALog: TAtlasHoverLogFunc; const AProblemsAt: TAtlasHoverProblemsFunc; const AHandles: TAtlasHoverHandlesFunc;
  const AServices: TAtlasHoverServices);
begin
  inherited Create(ASession, ARules, ALog, AProblemsAt, AHandles, AServices);
  FLinkRequest := TAtlasBackgroundRequest.Create(TAtlasFeature.Hover);
  FTip.OnLink := TipLink;
  FTip.OnPath := TipPath;
  FTip.OnBack := TipBack;
  FTip.OnSourceLine := TipSourceLine;
  FTip.OnAction := TipAction;
  FTip.OnUrl := TipUrl;
  FTip.OnProblemAction := TipProblemAction;
end;

destructor TAtlasEditorHoverActions.Destroy;
begin
  // Zuerst: Der Destruktor wartet die laufende Anfrage ab und verwirft ihren Abschluss.
  FreeAndNil(FLinkRequest);
  inherited Destroy;
end;

procedure TAtlasEditorHoverActions.ToggleExample(AProblem: Integer);
var
  mOwner: TAtlasEditorHoverActions;
  mAlive: TAtlasHoverAlive;
  mAliveRef: IInterface;
  mKey, mRule: string;
begin
  if (AProblem < 0) or (AProblem > High(FTip.View.Problems)) then
  begin
    Exit;
  end;
  if FTip.View.ExampleShown(AProblem) then
  begin
    SetExample(AProblem, Default(TAtlasRuleExplanation));
    Exit;
  end;
  if not Assigned(FServices.RuleExample) then
  begin
    Exit;
  end;
  // Angeheftet wie nach einem Klick auf einen Typ: Der Tooltip bleibt, während man das Beispiel liest.
  FHistory.Pinned := True;
  mRule := FTip.View.Problems[AProblem].Code;
  mKey := FShownKey;
  mOwner := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  FServices.RuleExample(mRule,
    procedure(const AExplanation: TAtlasRuleExplanation)
    begin
      // mAliveRef hält die Markierung, bis der Katalog kommt; das Objekt selbst kann schon weg sein.
      if mAlive.Alive and (mAliveRef <> nil) then
      begin
        mOwner.ExampleDone(mKey, AProblem, mRule, AExplanation);
      end;
    end);
end;

procedure TAtlasEditorHoverActions.ExampleDone(const AKey: string; AProblem: Integer; const ARule: string;
  const AExplanation: TAtlasRuleExplanation);
var
  mExample: TAtlasRuleExplanation;
begin
  try
    if not FTip.IsShown or (AKey <> FShownKey) or (AProblem > High(FTip.View.Problems)) or
      (FTip.View.Problems[AProblem].Code <> ARule) then
    begin
      Exit;
    end;
    // Ohne Katalogeintrag trotzdem aufklappen: Der Tooltip sagt dann, dass der Katalog nichts zur Regel hat.
    mExample := AExplanation;
    mExample.Id := FRules.ExampleId(ARule, AExplanation.Id);
    SetExample(AProblem, mExample);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.SetExample(AProblem: Integer; const AExample: TAtlasRuleExplanation);
begin
  if Length(FExamples) <> Length(FProblems) then
  begin
    SetLength(FExamples, Length(FProblems));
  end;
  if (AProblem >= 0) and (AProblem <= High(FExamples)) then
  begin
    FExamples[AProblem] := AExample;
  end;
  FTip.SetExample(AProblem, AExample, FHistory.Pinned);
end;

procedure TAtlasEditorHoverActions.TipLink(Sender: TObject; const ARef: TAtlasHoverTypeRef; AControl: Boolean);
var
  mSession: TLspSession;
begin
  try
    // Strg+Klick: zur Deklaration im Quelltext.
    if AControl then
    begin
      if ARef.HasLocation then
      begin
        Hide;
        TAtlasIdeNavigation.GoToLocation(ARef.FileName, ARef.Line, ARef.Character);
      end;
      Exit;
    end;
    case FHistory.BeginOpen(ARef) of
      TAtlasHoverOpenStep.Shown:
        begin
          FUsagesCount := -1;
          Refresh;
        end;
      TAtlasHoverOpenStep.Fetch:
        begin
          mSession := CurrentSession;
          if mSession = nil then
          begin
            Exit;
          end;
          if FLinkRequest.Busy then
          begin
            // Der jüngste Klick zählt; die laufende Antwort wird dann verworfen.
            FPendingLink := ARef;
            FHasPendingLink := True;
            FPendingStamp := FHistory.Stamp;
            Exit;
          end;
          StartLink(mSession, ARef);
        end;
    end;
  except
    on E: Exception do
    begin
      Log('Hover: ' + E.Message);
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
    end;
  end;
end;

procedure TAtlasEditorHoverActions.StartLink(ASession: TLspSession; const ARef: TAtlasHoverTypeRef);
var
  mOwner: TAtlasEditorHoverActions;
  mRef: TAtlasHoverTypeRef;
  mStamp: Integer;
  mData: TAtlasHoverData;
  mRules: IAtlasHoverRules;
begin
  mOwner := Self;
  mRules := FRules;
  mRef := ARef;
  mStamp := FHistory.Stamp;
  mData := Default(TAtlasHoverData);
  // Den Abschluss ruft FLinkRequest nur, solange es lebt; es gehört diesem Objekt.
  FLinkRequest.Start(
    procedure
    begin
      mData := mRules.ReadResponse(ASession.HoverResponseAt(mRef.FileName, mRef.Line, mRef.Character, 0));
    end,
    procedure(AOk: Boolean; const AError: string)
    begin
      mOwner.LinkDone(mRef, mData, mStamp, AOk, AError);
    end);
end;

procedure TAtlasEditorHoverActions.LinkDone(const ARef: TAtlasHoverTypeRef; const AData: TAtlasHoverData;
  AStamp: Integer; AOk: Boolean; const AError: string);
var
  mSession: TLspSession;
begin
  try
    if FHasPendingLink then
    begin
      FHasPendingLink := False;
      mSession := CurrentSession;
      // Der Tooltip ist inzwischen zu oder zeigt etwas anderes: Der Klick gehört nicht zum nächsten.
      if (mSession <> nil) and (FPendingStamp = FHistory.Stamp) then
      begin
        StartLink(mSession, FPendingLink);
      end;
      Exit;
    end;
    if not AOk then
    begin
      // Zeitlimit oder Server weg: kein Fehler von Atlas, der Tooltip bleibt.
      Log('Hover: ' + AError);
      Exit;
    end;
    if FTip.IsShown and FHistory.FinishOpen(ARef, AData, AStamp) then
    begin
      FUsagesCount := -1;
      Refresh;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.TipPath(Sender: TObject; AIndex: Integer);
begin
  try
    if FHistory.JumpTo(AIndex) then
    begin
      FUsagesCount := -1;
      Refresh;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.TipSourceLine(Sender: TObject; ALine: Integer);
var
  mFileName: string;
begin
  try
    // Zeilen gehören zur Datei, in der gefragt wurde: an der Stelle im Editor dessen Datei, nach einem Klick auf
    // einen Typ die seiner Deklaration.
    mFileName := '';
    if FHistory.Count > 1 then
    begin
      mFileName := FHistory.Current.Location.FileName;
    end
    else if (FView <> nil) and (FView.Buffer <> nil) then
    begin
      mFileName := FView.Buffer.FileName;
    end;
    if (mFileName = '') or (ALine < 0) then
    begin
      Exit;
    end;
    Hide;
    TAtlasIdeNavigation.GoToLocation(mFileName, ALine, 0);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.TipAction(Sender: TObject; AAction: TAtlasHoverAction);
begin
  try
    Execute(AAction);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.TipUrl(Sender: TObject; const AUrl: string);
begin
  try
    // Nur Web- und Mail-Adressen.
    if FRules.OpensUrl(AUrl) then
    begin
      ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.TipProblemAction(Sender: TObject; AProblem: Integer;
  AAction: TAtlasHoverProblemAction; AItem: Integer);
var
  mProblem: TAtlasProblem;
  mTag: string;
begin
  try
    if AAction = TAtlasHoverProblemAction.Example then
    begin
      ToggleExample(AProblem);
      Exit;
    end;
    if not Assigned(FServices.ProblemAction) or (AProblem < 0) or (AProblem > High(FTip.View.Problems)) then
    begin
      Exit;
    end;
    mProblem := FTip.View.Problems[AProblem];
    if AAction = TAtlasHoverProblemAction.DocWiki then
    begin
      if AProblem <= High(FTip.View.Explanations) then
      begin
        mTag := FTip.View.Explanations[AProblem].DocWiki;
        Hide;
        TipUrl(Self, mTag);
      end;
      Exit;
    end;
    mTag := FRules.ProblemActionTag(AAction, AItem);
    Hide;
    FServices.ProblemAction(mProblem, mTag);
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.ShowUsages;
var
  mData: TAtlasHoverData;
  mOwner: TAtlasEditorHoverActions;
  mAlive: TAtlasHoverAlive;
  mAliveRef: IInterface;
  mStamp: Integer;
begin
  mData := FHistory.Current;
  if (CurrentSession = nil) or not mData.Location.HasLocation then
  begin
    Exit;
  end;
  mOwner := Self;
  mAlive := FAlive;
  mAliveRef := FAliveRef;
  mStamp := FHistory.Stamp;
  if FServices.Results = nil then
  begin
    Exit;
  end;
  // Im Ergebnisfenster (#400), nach Unit gruppiert, samt Fundstellen in Formularen. Die Suche läuft im
  // Hintergrund; die Zahl kommt in den Tooltip, solange er denselben Verlauf zeigt.
  FServices.Results.ShowReferences(mData.Location.FileName, mData.Location.Line, mData.Location.Character,
    mData.Title,
    procedure(ACount: Integer)
    begin
      // mAliveRef hält die Markierung, bis die Suche fertig ist; das Objekt selbst kann schon weg sein.
      if mAlive.Alive and (mAliveRef <> nil) then
      begin
        mOwner.UsagesDone(mStamp, ACount);
      end;
    end);
end;

procedure TAtlasEditorHoverActions.UsagesDone(AStamp, ACount: Integer);
begin
  try
    if not FTip.IsShown or (FHistory.Stamp <> AStamp) or (ACount < 0) then
    begin
      Exit;
    end;
    FUsagesCount := ACount;
    Refresh;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.CopyToClipboard(const AData: TAtlasHoverData);
var
  mMemberCount: Integer;
begin
  // Markierter Doku-Text (#654) hat Vorrang, bei Komponentenklassen die gezeigte Liste (#110), mit der
  // Mitgliedertabelle (#3076) deren Zeilen, sonst die Deklaration.
  mMemberCount := Length(AData.Members);
  if FTip.View.TypeMembersShown then
  begin
    mMemberCount := Length(AData.Facts.TypeMembers.Members);
  end;
  case FRules.CopySource(FTip.HasSelection, mMemberCount) of
    TAtlasHoverCopySource.Selection:
      Clipboard.AsText := FTip.SelectedText;
    TAtlasHoverCopySource.Members:
      if FTip.View.TypeMembersShown then
      begin
        Clipboard.AsText := AData.Facts.TypeMembers.Text(not FTip.View.HideInherited);
      end
      else
      begin
        Clipboard.AsText := AData.MembersText(not FTip.View.HideInherited, FTip.View.OnlyDefaults,
          TAtlasHoverStrings.Text(TAtlasHoverTextId.PublishedImplicit));
      end;
  else
    Clipboard.AsText := AData.Declaration;
  end;
end;

procedure TAtlasEditorHoverActions.TipBack(Sender: TObject);
begin
  try
    if FHistory.Back then
    begin
      FUsagesCount := -1;
      Refresh;
    end;
  except
    on E: Exception do
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
  end;
end;

procedure TAtlasEditorHoverActions.Execute(AAction: TAtlasHoverAction);
var
  mData: TAtlasHoverData;
begin
  try
    mData := FHistory.Current;
    case AAction of
      TAtlasHoverAction.Navigate:
        if mData.Location.HasLocation then
        begin
          Hide;
          TAtlasIdeNavigation.GoToLocation(mData.Location.FileName, mData.Location.Line, mData.Location.Character);
        end;
      TAtlasHoverAction.Usages:
        ShowUsages;
      TAtlasHoverAction.Copy:
        CopyToClipboard(mData);
      TAtlasHoverAction.Help:
        if mData.DocWiki <> '' then
        begin
          ShellExecute(0, 'open', PChar(mData.DocWiki), nil, nil, SW_SHOWNORMAL);
        end;
    end;
  except
    on E: Exception do
    begin
      Log('Hover: ' + E.Message);
      TAtlasGuard.Report(TAtlasFeature.Hover, E);
    end;
  end;
end;

end.
