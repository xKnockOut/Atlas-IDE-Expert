/// <summary>Probleme im Editor: Takt und Anzeige der Diagnosen des Servers mit Zeichnern und Meldungsliste.</summary>
/// <remarks>
/// Probleme im Editor (#398, Rest von #528/#548): Takt und Anzeige der
/// Diagnosen des Servers. Was wann geholt und wie eingeordnet wird, entscheidet
/// TAtlasProblemsFlow (Atlas.Plugin.Problems.Flow, ohne IDE testbar); hier
/// laufen der Takt, die Zeichner und die Meldungsliste.
///   - Ein Timer (250 ms, kürzer bei kürzerer Verzögerung problems.liveDelayMs,
///     länger nach Hängern, #4009) treibt den Ablauf; danach werden Wellenlinien, Meldungsliste (Gruppe
///     „Atlas-Probleme“, erst 800 ms nach der letzten Änderung) und Zähler
///     aktualisiert.
///   - Server und IDE erreicht der Ablauf über IAtlasProblemsServer und
///     IAtlasProblemsEditors (Atlas.Plugin.Problems.Contract.Sync). Die Adapter
///     (Atlas.IDE.Base.Adapters.ProblemsServer und .Editors) setzt die
///     Kompositionswurzel über ServerFactory und EditorsFactory ein.
/// Zähler für die Statusleiste (#509): nach jeder Änderung des Speichers gehen
/// Fehler, Warnungen und Hinweise wie in der Liste „Atlas-Probleme“ (ohne
/// Compilermeldungen) an OnCounts; mit problems.statusCounter aus einmal
/// AShow = False.
/// Die letzte Prüfung einer Datei (Datei, Dauer, Zeitpunkt) steht in LastCheck
/// für die Statuszeile des Fensters „Atlas-Prüfung“; Checking meldet eine
/// laufende Anfrage für die Atlas-Statusleiste (#1155), ProjectRun den Stand der
/// Projektprüfung des Servers (#1247).
/// Antworten kommen im Hauptthread; der Speicher wird nur dort benutzt.
/// BeginShutdown hält das Holen an, bevor die Sitzung endet: Der Manager
/// schließt dazwischen die Verbindung, damit laufende Anfragen sofort
/// zurückkehren, und wartet dann mit WaitShutdown.
/// Beim Debuggen (#2962, problems.hideWhileDebugging): Jeder Takt sieht nach, ob
/// ein Programm im Debugger läuft; wechselt der Zustand, zeichnet der Zeichner
/// nichts mehr bzw. wieder, und ProblemsAt liefert dem Hover so lange nichts.</remarks>
unit Atlas.ToolsApi.Problems.Controller;

interface

uses
  System.SysUtils,
  Vcl.ExtCtrls,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Contract.Sync,
  Atlas.Plugin.Problems.Store,
  Atlas.Plugin.Problems.InlineHints,
  Atlas.Plugin.Problems.Flow,
  Atlas.Plugin.Problems.UnitSummary,
  Atlas.ToolsApi.Problems.Painter,
  Atlas.ToolsApi.Problems.MessageList,
  Atlas.Plugin.Diagnostics.Deadline;

type
  /// <summary>Sitzung, auf Wunsch gestartet; nil, wenn keine läuft bzw. der Start scheitert.</summary>
  TAtlasProblemsSessionFunc = reference to function(AStart: Boolean): TLspSession;
  /// <summary>Zähler für die Statusleiste (#509); AShow False = Feld entfernen.</summary>
  TAtlasProblemCountsProc = reference to procedure(AShow: Boolean; const ACounts: TAtlasProblemCounts);
  /// <summary>Liegt im Ablauf; Alias für bestehende Nutzer.</summary>
  TAtlasProblemsCheck = Atlas.Plugin.Problems.Flow.TAtlasProblemsCheck;
  /// <summary>Legt den Server-Adapter an: ASession liefert die Sitzung, Antworten gehen an ADocument und AWorkspace.
  /// </summary>
  TAtlasProblemsServerFactory = reference to function(const ASession: TAtlasProblemsSessionFunc;
    const ADocument: TAtlasProblemsDocumentProc; const AWorkspace: TAtlasProblemsWorkspaceProc;
    const ALog: TAtlasProblemsLogProc): IAtlasProblemsServer;
  TAtlasProblemsEditorsFactory = reference to function: IAtlasProblemsEditors;

  TAtlasProblemsController = class
  public const
    cTickMs = 250;
    /// <summary>Meldungsliste erst so lange nach der letzten Änderung des Speichers neu aufbauen.</summary>
    cListDelayMs = 800;
  private
    FServer: IAtlasProblemsServer;
    FFlow: TAtlasProblemsFlow;
    FPainter: TAtlasProblemsPainter;
    FList: TAtlasProblemsList;
    FTimer: TTimer;
    /// <summary>Abstand in ms im geltenden Takt: nach Hängern länger (#4009).</summary>
    FStretched: TFunc<Integer, Integer>;
    FPaintedVersion: Integer;
    FListedVersion: Integer;
    // Stand des Schalters ProblemsMessageList beim letzten Aufbau der Liste.
    FListShown: Boolean;
    FListDue: TAtlasDeadline;
    class var FOnCounts: TAtlasProblemCountsProc;
    class var FServerFactory: TAtlasProblemsServerFactory;
    class var FEditorsFactory: TAtlasProblemsEditorsFactory;
    /// <summary>Takt des Zeitgebers: holt Diagnosen nach dem Ablauf und zeigt sie; ruht, wenn die Sicherung
    /// abschaltet.</summary>
    procedure Tick(Sender: TObject);
    /// <summary>Ein Durchgang des Takts, geschützt aufgerufen.</summary>
    procedure Follow;
    /// <summary>Befunde beim Debuggen aus- bzw. wieder einblenden (#2962); zeichnet nur bei einem Wechsel neu.
    /// </summary>
    procedure FollowDebugging;
    /// <summary>Zeigt Zähler, Markierungen und Meldungsliste, wenn sich der Stand geändert hat.</summary>
    procedure Publish;
    /// <summary>Befunde an der Schreibmarke für den Weg zum Befund (#2574); beim Debuggen keine.</summary>
    function PathProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
    /// <summary>Befundzahlen der Datei für die Leiste oben im Editor (#2571); beim Debuggen keine.</summary>
    function UnitSummaryOf(const AFileName: string; out AView: TAtlasUnitSummaryView): Boolean;
    /// <summary>Gibt die Zähler an OnCounts, wenn sie fällig sind.</summary>
    procedure PublishCounts;
    /// <summary>Übernimmt den Bericht AReport des Servers für das Dokument aus APull.</summary>
    procedure DeliverDocument(const APull: TAtlasProblemsPull; const AReport: TLspDiagnosticReport);
    /// <summary>Übernimmt die Berichte AReports der Projektprüfung ARun.</summary>
    procedure DeliverWorkspace(const AReports: TArray<TLspDiagnosticReport>; const ARun: TLspWorkspaceRun);
    /// <summary>Letzte Prüfung des laufenden Controllers; ohne Controller leer.</summary>
    class function GetLastCheck: TAtlasProblemsCheck; static;
  public
    /// <summary>Controller, der über ASession beim Server fragt und an ALog protokolliert; AStretched verlängert den
    /// Takt nach Hängern. Die Adapter müssen gesetzt sein.</summary>
    constructor Create(const ASession: TAtlasProblemsSessionFunc; const ALog: TAtlasProblemsLogProc;
      const AStretched: TFunc<Integer, Integer>);
    destructor Destroy; override;
    /// <summary>Holen anhalten (Teil 1); danach die Verbindung schließen und WaitShutdown aufrufen.</summary>
    procedure BeginShutdown;
    /// <summary>Auf das Holen warten (Teil 2); danach darf die Sitzung enden.</summary>
    procedure WaitShutdown;
    /// <summary>Probleme an der Stelle (0-basiert) für den Hover-Tooltip; mit Abblenden auch der Hinweis
    /// „Inaktiv: Bedingung … nicht erfüllt“ eines inaktiven Zweigs (#615) und mit DimUnusedUses der Grund eines
    /// auffälligen uses-Eintrags (#621).</summary>
    function ProblemsAt(const AFileName: string; ALine, ACharacter: Integer): TArray<TAtlasProblem>;
    /// <summary>Text zum uses-Hinweis in der Sprache des Plugins („Aus Vcl.Grids wird nichts verwendet“).</summary>
    class function UsesHint(const AProblem: TAtlasProblem): string; static;
    /// <summary>Speicher des laufenden Controllers für andere Zeichner (inaktive Zweige, #615); nil ohne.</summary>
    class function Current: TAtlasProblemStore; static;
    /// <summary>Oberster Befund der Art AKind in AFileName aus allen Befunden der Datei, auch wenn das Fenster ihn
    /// ausblendet (#2571, Klick auf eine Zahl der Leiste oben im Editor); False ohne.</summary>
    class function FirstOfKind(const AFileName: string; AKind: TAtlasFindingKind; out ATarget: TAtlasProblem): Boolean;
      static;
    /// <summary>Läuft gerade eine Prüfung (textDocument/diagnostic) des laufenden Controllers? (#1155)</summary>
    class function Checking: Boolean; static;
    /// <summary>Läuft ein Programm im Debugger? Dann ruht die Prüfung (#1241).</summary>
    class function Paused: Boolean; static;
    /// <summary>Stand der Projektprüfung des Servers (#1247); AFinishedAgoMs = Zeit seit dem Ende des letzten Laufs
    /// (High(UInt64) ohne). False ohne laufenden Controller oder solange der Server keinen Stand gemeldet hat. Im
    /// Hauptthread.</summary>
    class function ProjectRun(out ARun: TLspWorkspaceRun; out AFinishedAgoMs: UInt64): Boolean; static;
    /// <summary>Prüfung der Datei im oberen Editor anfordern; der laufende Controller holt sie im nächsten Takt nach.
    /// Ohne Controller geschieht nichts. Im Hauptthread.</summary>
    class procedure RequestCheck; static;
    /// <summary>Prüfung der Dateien AFiles anfordern, auch ungeöffneter (#1817); sonst wie RequestCheck.</summary>
    class procedure RequestFiles(const AFiles: TArray<string>); static;
    /// <summary>Letzte Prüfung einer Datei (#909) des laufenden Controllers; im Hauptthread.</summary>
    class property LastCheck: TAtlasProblemsCheck read GetLastCheck;
    /// <summary>Empfänger der Zähler (#509); setzt die Composition, nil = keiner. Im Hauptthread.</summary>
    class property OnCounts: TAtlasProblemCountsProc read FOnCounts write FOnCounts;
    /// <summary>Legen die Adapter an; setzt die Kompositionswurzel vor dem ersten Controller.</summary>
    class property ServerFactory: TAtlasProblemsServerFactory read FServerFactory write FServerFactory;
    /// <summary>Legt die Adapter für die Editoren an; setzt die Kompositionswurzel vor dem ersten Controller.</summary>
    class property EditorsFactory: TAtlasProblemsEditorsFactory read FEditorsFactory write FEditorsFactory;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Problems.Plan,
  Atlas.Plugin.Problems.Switches,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Problems.Texts,
  Atlas.ToolsApi.Problems.Internals.PathTrace,
  Atlas.ToolsApi.Problems.Internals.UnitSummary,
  Atlas.Plugin.Settings.Access;

const
  /// <summary>Programmierfehler beim Zusammenstecken, nie beim Benutzer.</summary>
  cNoAdapters = 'Problems: adapters not installed';

var
  // Laufender Controller für Current, Checking, LastCheck und ProjectRun (#615, #1155).
  CurrentController: TAtlasProblemsController = nil;

{ TAtlasProblemsController }

procedure TAtlasProblemsController.Tick(Sender: TObject);
begin
  // Fängt Ausnahmen, ruht nach dem Abschalten durch die Sicherung (#493) und nennt dem Einfrier-Wächter die Funktion.
  TAtlasGuard.Run(TAtlasFeature.Problems, Follow);
end;

procedure TAtlasProblemsController.Follow;
begin
  FollowDebugging;
  FFlow.Tick(TAtlasSettings.Current);
  // Kürzere Verzögerung als der Takt: öfter nachsehen; nach Hängern gebremst (#4009).
  FTimer.Interval := FStretched(FFlow.TickMs);
  Publish;
  TAtlasIdePathTrace.Follow(PathProblemsAt);
  TAtlasIdeUnitSummary.Follow(UnitSummaryOf);
end;

function TAtlasProblemsController.PathProblemsAt(const AFileName: string; ALine, ACharacter: Integer):
  TArray<TAtlasProblem>;
begin
  Result := nil;
  if not FPainter.Hidden then
  begin
    Result := FFlow.Results.Store.At(AFileName, ALine, ACharacter);
  end;
end;

function TAtlasProblemsController.UnitSummaryOf(const AFileName: string; out AView: TAtlasUnitSummaryView): Boolean;
begin
  AView := Default(TAtlasUnitSummaryView);
  Result := not FPainter.Hidden and FFlow.Results.UnitSummary(AFileName, AView);
end;

procedure TAtlasProblemsController.Publish;
var
  mShow: Boolean;
  mStore: TAtlasProblemStore;
begin
  PublishCounts;
  mStore := FFlow.Results.Store;
  if mStore.Version <> FPaintedVersion then
  begin
    FPaintedVersion := mStore.Version;
    TAtlasProblemsPainter.Invalidate;
    FListDue := TAtlasDeadline.After(cListDelayMs);
  end;
  mShow := TAtlasProblemsPlan.Active(TAtlasSettings.Current) and TAtlasSettings.Current.ProblemsMessageList;
  if (mShow <> FListShown) or ((FListedVersion <> mStore.Version) and FListDue.Reached) then
  begin
    FListedVersion := mStore.Version;
    FListShown := mShow;
    if mShow then
    begin
      FList.Update(mStore);
    end
    else
    begin
      FList.Clear;
    end;
  end;
end;

procedure TAtlasProblemsController.FollowDebugging;
var
  mHidden: Boolean;
begin
  mHidden := TAtlasProblemSwitches.HiddenWhileDebugging(TAtlasSettings.CurrentRef^, Paused);
  if mHidden = FPainter.Hidden then
  begin
    Exit;
  end;
  FPainter.Hidden := mHidden;
  TAtlasProblemsPainter.Invalidate;
end;

procedure TAtlasProblemsController.PublishCounts;
var
  mShow: Boolean;
  mCounts: TAtlasProblemCounts;
begin
  if Assigned(FOnCounts) and FFlow.Results.CountsDue(TAtlasSettings.Current, mShow, mCounts) then
  begin
    FOnCounts(mShow, mCounts);
  end;
end;

procedure TAtlasProblemsController.DeliverDocument(const APull: TAtlasProblemsPull;
  const AReport: TLspDiagnosticReport);
begin
  FFlow.Results.Document(TAtlasSettings.Current, APull, AReport);
end;

procedure TAtlasProblemsController.DeliverWorkspace(const AReports: TArray<TLspDiagnosticReport>;
  const ARun: TLspWorkspaceRun);
begin
  FFlow.Results.Workspace(TAtlasSettings.Current, AReports, ARun);
end;

class function TAtlasProblemsController.GetLastCheck: TAtlasProblemsCheck;
begin
  Result := Default(TAtlasProblemsCheck);
  if CurrentController <> nil then
  begin
    Result := CurrentController.FFlow.Results.LastCheck;
  end;
end;

constructor TAtlasProblemsController.Create(const ASession: TAtlasProblemsSessionFunc;
  const ALog: TAtlasProblemsLogProc; const AStretched: TFunc<Integer, Integer>);
begin
  inherited Create;
  if not (Assigned(FServerFactory) and Assigned(FEditorsFactory)) then
  begin
    raise EInvalidOpException.Create(cNoAdapters);
  end;
  FStretched := AStretched;
  FServer := FServerFactory(ASession, DeliverDocument, DeliverWorkspace, ALog);
  FFlow := TAtlasProblemsFlow.Create(FServer, FEditorsFactory(), ALog);
  CurrentController := Self;
  FPainter := TAtlasProblemsPainter.Create(FFlow.Results.Store);
  FList := TAtlasProblemsList.Create;
  FTimer := TTimer.Create(nil);
  FTimer.Interval := cTickMs;
  FTimer.OnTimer := Tick;
  FTimer.Enabled := True;
end;

destructor TAtlasProblemsController.Destroy;
begin
  if CurrentController = Self then
  begin
    CurrentController := nil;
  end;
  FTimer.Free;
  if FFlow <> nil then
  begin
    BeginShutdown;
    WaitShutdown;
  end;
  FList.Free;
  FPainter.Free;
  FFlow.Free;
  FServer := nil;
  inherited Destroy;
end;

procedure TAtlasProblemsController.BeginShutdown;
begin
  FFlow.StopPulls;
end;

procedure TAtlasProblemsController.WaitShutdown;
begin
  FServer.WaitStopped;
  FFlow.Stopped;
end;

function TAtlasProblemsController.ProblemsAt(const AFileName: string; ALine,
  ACharacter: Integer): TArray<TAtlasProblem>;
var
  mProblem: TAtlasProblem;
  mUnused: Integer;
  mStore: TAtlasProblemStore;
begin
  Result := nil;
  // Beim Debuggen ausgeblendet (#2962): Der Hover zeigt nur den Wert.
  if FPainter.Hidden then
  begin
    Exit;
  end;
  mStore := FFlow.Results.Store;
  if TAtlasProblemsPlan.Shown(TAtlasSettings.Current) then
  begin
    Result := mStore.At(AFileName, ALine, ACharacter);
  end;
  if TAtlasProblemsPlan.InactiveShown(TAtlasSettings.Current) then
  begin
    for mProblem in mStore.InactiveAt(AFileName, ALine, ACharacter) do
    begin
      Result := Result + [mProblem];
      // Hinweis in der Sprache des Plugins statt der Meldung des Servers.
      Result[High(Result)].Message := mProblem.InactiveHint(TAtlasProblemsStrings.Text(
        TAtlasProblemsTextId.InactiveCondition),
        TAtlasProblemsStrings.Text(TAtlasProblemsTextId.InactiveTarget),
        TAtlasProblemsStrings.Text(TAtlasProblemsTextId.InactiveRegion));
    end;
  end;
  // uses-Einträge (#621): Grund in der Sprache des Plugins, Zahl der ungenutzten für „Alle entfernen“.
  if not TAtlasProblemsPlan.UsesDimmed(TAtlasSettings.Current) then
  begin
    Exit;
  end;
  mUnused := Length(mStore.UnusedUses(AFileName));
  for mProblem in mStore.UsesAt(AFileName, ALine, ACharacter) do
  begin
    Result := Result + [mProblem];
    Result[High(Result)].Message := UsesHint(mProblem);
    Result[High(Result)].UsesUnusedCount := mUnused;
  end;
end;

class function TAtlasProblemsController.UsesHint(const AProblem: TAtlasProblem): string;
const
  cHints: array[TAtlasProblemsUsesHint] of TAtlasProblemsTextId = (TAtlasProblemsTextId.UsesUnusedHint,
    TAtlasProblemsTextId.UsesInitializationHint, TAtlasProblemsTextId.UsesAllowlistHint,
    TAtlasProblemsTextId.UsesImplementationHint);
begin
  Result := TAtlasProblemsStrings.Fmt(cHints[TAtlasProblemsPlan.UsesHint(AProblem.UsesState)], [AProblem.UsesUnit]);
end;

class function TAtlasProblemsController.Current: TAtlasProblemStore;
begin
  Result := nil;
  if CurrentController <> nil then
  begin
    Result := CurrentController.FFlow.Results.Store;
  end;
end;

class function TAtlasProblemsController.FirstOfKind(const AFileName: string; AKind: TAtlasFindingKind;
  out ATarget: TAtlasProblem): Boolean;
var
  mProblems: TArray<TAtlasProblem>;
begin
  mProblems := nil;
  if (Current <> nil) and (AFileName <> '') then
  begin
    mProblems := Current.ForFile(AFileName);
  end;
  Result := TAtlasUnitSummaryPlan.TargetOf(mProblems, AKind, ATarget);
end;

class function TAtlasProblemsController.Checking: Boolean;
begin
  Result := (CurrentController <> nil) and CurrentController.FFlow.Checking;
end;

class procedure TAtlasProblemsController.RequestCheck;
begin
  if CurrentController <> nil then
  begin
    CurrentController.FFlow.Requests.Request;
  end;
end;

class procedure TAtlasProblemsController.RequestFiles(const AFiles: TArray<string>);
begin
  if CurrentController <> nil then
  begin
    CurrentController.FFlow.Requests.RequestFiles(AFiles);
  end;
end;

class function TAtlasProblemsController.Paused: Boolean;
var
  mDebugger: IOTADebuggerServices;
begin
  Result := Supports(BorlandIDEServices, IOTADebuggerServices, mDebugger) and (mDebugger.ProcessCount > 0);
end;

class function TAtlasProblemsController.ProjectRun(out ARun: TLspWorkspaceRun; out AFinishedAgoMs: UInt64): Boolean;
begin
  ARun := Default(TLspWorkspaceRun);
  AFinishedAgoMs := High(UInt64);
  Result := (CurrentController <> nil) and CurrentController.FFlow.Results.ProjectRun(ARun, AFinishedAgoMs);
end;

end.
