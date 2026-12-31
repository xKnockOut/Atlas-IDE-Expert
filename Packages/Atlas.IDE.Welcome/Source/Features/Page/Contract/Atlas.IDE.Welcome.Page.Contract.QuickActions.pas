/// <summary>Vertrag der Schnellaktionen zwischen Shell und Feature.</summary>
/// <remarks>
/// Schnellaktionen je Projekt (#764): Was die Shell vom Feature braucht, ohne dessen Logik selbst einzubinden.
/// Umgesetzt in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.QuickActions;

interface

uses
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.IDE.Welcome.Page.Contract;

const
  /// <summary>Zeitlimit für Pull bzw. svn update (spricht mit dem Server).</summary>
  cAtlasQuickPullTimeoutMs = 120000;
  /// <summary>Auftraggeber der Builds in den Compile-Ereignissen (#527): keine Tests nach dem Build (#69).</summary>
  cAtlasQuickRequestedBy = 'welcome';

type
  /// <summary>Schlüssel zu einem Projektpfad.</summary>
  TAtlasQuickActionKeyOf = reference to function(const AProject: string): string;

  /// <summary>Gibt es die Datei AFileName?</summary>
  TAtlasQuickFileExists = reference to function(const AFileName: string): Boolean;

  /// <summary>Zeilen einer Datei ohne Zeilenende; False, wenn sie nicht lesbar ist.</summary>
  TAtlasQuickReadLines = reference to function(const AFileName: string; out ALines: TArray<string>): Boolean;

  /// <summary>Gilt das gedrückte Kürzel AShortCut (TShortCut) als Taste einer Schnellaktion?</summary>
  TAtlasQuickKeyAccept = reference to function(AShortCut: Integer): Boolean;

{$SCOPEDENUMS ON}
  /// <summary>Nach dem Bauen eines Projekts der Zeile: abgelehnt (mit Grund), fehlgeschlagen, nächstes Projekt der
  /// Gruppe bauen oder fertig.</summary>
  TAtlasQuickBuildStep = (Refused, Failed, Next, Done);
{$SCOPEDENUMS OFF}

  /// <summary>Stand der Schnellaktionen, Testläufe und Projektaufgaben dieser Sitzung.</summary>
  IAtlasQuickActionRuns = interface
    ['{02FCE170-F128-5882-9E24-FC81826BFDC5}']
    /// <summary>Stand von AProject; ohne Aktion Idle.</summary>
    function State(const AProject: string): TAtlasQuickActionState;
    /// <summary>Setzt den Stand von AProject auf AState.</summary>
    procedure SetState(const AProject: string; const AState: TAtlasQuickActionState);
    /// <summary>Aktion AAction von AProject endet mit APhase und ADetail (Zeitpunkt des Starts bleibt).</summary>
    procedure Finish(const AProject: string; AAction: TAtlasQuickAction; APhase: TAtlasQuickActionPhase;
      const ADetail: string);
    /// <summary>Läuft auf einem anderen Projekt als AProject eine Aktion, die die IDE braucht?</summary>
    function OtherUsesIde(const AProject: string): Boolean;
    /// <summary>Tests von ATestProject laufen für die Zeile ARow.</summary>
    procedure TestsStarted(const ATestProject, ARow: string);
    /// <summary>Der Testlauf von ATestProject kam nicht in Gang: vergessen.</summary>
    procedure TestsDropped(const ATestProject: string);
    /// <summary>Wartet ein Testlauf von ATestProject auf sein Ergebnis?</summary>
    function TestsPending(const ATestProject: string): Boolean; overload;
    /// <summary>Wartet irgendein Testlauf auf sein Ergebnis?</summary>
    function TestsPending: Boolean; overload;
    /// <summary>Ergebnis des Testlaufs von ATestProject in seine Zeile; False, wenn kein Lauf dazu wartet.
    /// </summary>
    function TestsFinished(const ATestProject: string; APassed, AFailed: Integer): Boolean;
    /// <summary>Testläufe, die ohne Ergebnis endeten (Zeile läuft nicht mehr oder die Schonzeit AGraceMs ist um),
    /// vergessen; liefert die Zeilen, die noch als laufend stehen.</summary>
    function EndTests(ANowMs, AGraceMs: UInt64): TArray<string>;
    /// <summary>Projektaufgabe AName von AProject gestartet.</summary>
    procedure TaskStarted(const AProject, AName: string);
    /// <summary>Die Projektaufgabe von AProject kam nicht in Gang: vergessen.</summary>
    procedure TaskDropped(const AProject: string);
    /// <summary>Projektaufgabe AName von AProject ist fertig; False, wenn die Schnellaktion sie nicht gestartet
    /// hat.</summary>
    function TaskFinished(const AProject, AName: string): Boolean;
  end;

  /// <summary>Schnellaktionen: Einstellungen lesen, Knöpfe, Ziele, Testprojekte und nächster Schritt.</summary>
  IAtlasQuickActionStepRules = interface
    ['{E4C4D289-5406-5CF3-B83F-A299343DDE68}']
    /// <summary>Bekannte Namen aus AText (Komma, Semikolon, Leerzeichen; Groß-/Kleinschreibung egal).</summary>
    function ParseItems(const AText: string): TAtlasQuickActions;
    /// <summary>Namen in fester Reihenfolge, durch Komma getrennt; '' ohne.</summary>
    function ItemsText(AItems: TAtlasQuickActions): string;
    /// <summary>Für die Einstellungen: bekannte Namen in fester Reihenfolge, jeder einmal.</summary>
    function NormalizedItems(const AText: string): string;
    /// <summary>Programm für „Konsole“: getrimmt; leer = Vorgabe.</summary>
    function NormalizedConsole(const AText: string): string;
    /// <summary>Gesperrt? None = Pull ist möglich (auch bei unbekanntem Stand; Pull prüft dann selbst).</summary>
    function PullBlock(const AVcs: TAtlasProjectVcs): TAtlasPullBlock;
    /// <summary>SVN: Der Knopf heißt „Aktualisieren“.</summary>
    function IsUpdate(const AVcs: TAtlasProjectVcs): Boolean;
    /// <summary>Knöpfe aus AItems in fester Reihenfolge. ABusy: auf dem Projekt läuft eine Aktion; dann gehen nur
    /// „Ordner“ und „Konsole“. AIdeBusy: in der IDE läuft schon eine Aktion eines anderen Projekts (Bauen, Tests,
    /// Start); dann gehen „Öffnen und bauen“, „Tests“ und „Startprofil“ nicht, Pull schon.</summary>
    function Buttons(AItems: TAtlasQuickActions; const AVcs: TAtlasProjectVcs; ABusy: Boolean;
      AIdeBusy: Boolean): TAtlasQuickActionButtons;
    /// <summary>Programm und Parameter für „Konsole“ in AFolder; Arbeitsordner ist immer AFolder. False ohne
    /// Ordner.</summary>
    function ConsoleCommand(const AProgram, AFolder: string; out AFileName, AParameters: string): Boolean;
    /// <summary>Konfigurationen und Plattformen aus dem Text einer .dproj.</summary>
    function ReadTargets(const AText: string): TAtlasProjectTargets;
    /// <summary>Vorgabe der Auswahl: die zuletzt benutzte Konfiguration bzw. Plattform, wenn das Projekt sie
    /// kennt; sonst '' (aktive der IDE).</summary>
    procedure ChooseTarget(const ATargets: TAtlasProjectTargets; const ALastConfiguration, ALastPlatform: string;
      out AConfiguration, APlatform: string);
    /// <summary>Ist AFileName eine Projektgruppe (.groupproj)?</summary>
    function IsGroup(const AFileName: string): Boolean;
    /// <summary>Testprojekt zu AProject: das Projekt selbst, wenn es ein DUnitX-Programm ist, sonst das erste
    /// gefundene nach TestCandidates; bei einer Projektgruppe ihr einziges DUnitX-Projekt bzw. das mit passendem
    /// Namen. '' ohne bzw. bei mehreren gleichwertigen (ACandidates nennt sie dann; die IDE fragt).</summary>
    function TestProjectFor(const AProject: string; const AExists: TAtlasQuickFileExists;
      const AReadLines: TAtlasQuickReadLines; out ACandidates: TArray<string>): string;
    /// <summary>Pull-Knöpfe unter SVN mit vcs.externals.update = ask bekommen die Auswahl (#1292).</summary>
    procedure AskExternals(var AButtons: TAtlasQuickActionButtons);
    /// <summary>Gezeigte Knöpfe: ohne „Tests ausführen“ (#69) kein Knopf „Tests“, „Aufgaben ▾“ nur mit Aufgaben im
    /// Projekt (AHasTasks, schon mit eingeschalteten Projektaufgaben, #900).</summary>
    function ShownItems(AItems: TAtlasQuickActions; ATestRun, AHasTasks: Boolean): TAtlasQuickActions;
    /// <summary>Ergebnis des Bauens von Projekt AIndex (ab 0) aus ACount: AError nicht leer = abgelehnt.</summary>
    function AfterBuild(const AError: string; ASucceeded: Boolean; AIndex, ACount: Integer): TAtlasQuickBuildStep;
    /// <summary>Kam der Aufruf über die Taste (vor weniger als AWindowMs, AKeyAt 0 = nie)? Dann zählt die
    /// Beobachtung der Tastatur (#600) die Nutzung schon.</summary>
    function ByKey(ANowMs, AKeyAt, AWindowMs: UInt64): Boolean;
    /// <summary>Ersatz, wenn AProgram nicht startet: cmd.exe nur für die Vorgabe wt.exe.</summary>
    function ConsoleFallback(const AProgram: string; out AFallback: string): Boolean;
  end;

implementation

end.
