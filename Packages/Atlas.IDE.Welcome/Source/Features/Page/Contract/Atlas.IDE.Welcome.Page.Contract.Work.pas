/// <summary>Vertrag von „Weiterarbeiten“ zwischen Shell und Feature: Ablauf, Issues und gemerkte Stellen.</summary>
/// <remarks>
/// „Weiterarbeiten“ (#755) mit dem Reiter „Issues“ (#2052) und den gemerkten Stellen: Was die Shell vom Feature
/// braucht, ohne dessen Logik selbst einzubinden. Umgesetzt in Atlas.IDE.Welcome.Page.Providers.*; die Shell erzeugt
/// die Umsetzung.</remarks>
unit Atlas.IDE.Welcome.Page.Contract.Work;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Projects.Contract.Summary,
  Atlas.Plugin.SavedPlaces.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Welcome.Page.Contract;

const
  /// <summary>Kleinste und größte Anzahl für welcomePage.continue.count.</summary>
  cAtlasContinueMinCount = 1;
  cAtlasContinueMaxCount = 20;
  /// <summary>Kleinste und größte Anzahl für welcomePage.continue.issues.count.</summary>
  cAtlasIssueWorkMinCount = 1;
  cAtlasIssueWorkMaxCount = 30;
  /// <summary>Zeitlimit je Aufruf der Versionsverwaltung.</summary>
  cAtlasContinueCallTimeoutMs = 2000;
  /// <summary>Zeitlimit für fetch.</summary>
  cAtlasContinueFetchTimeoutMs = 5000;

type
  /// <summary>Was „Fortsetzen“ öffnet.</summary>
  TAtlasContinuePlan = record
    Project: string;
    /// <summary>Vorhandene Dateien in der Reihenfolge der Reiter.</summary>
    Open: TArray<TAtlasWorkTab>;
    /// <summary>Übersprungene Dateien (gibt es nicht mehr).</summary>
    Missing: TArray<string>;
    /// <summary>Am Ende aktiver Reiter (Index in Open); -1 ohne.</summary>
    Active: Integer;
  end;

  /// <summary>Anfrage für IAtlasContinueStepRules.ProbeIncoming: Projekt, Hauptbranch (#1286; '' = keiner),
  /// Arbeitsstand beim Schließen und Zeitpunkt der Abfrage (UTC).</summary>
  TAtlasContinueProbe = record
    Project: string;
    MainBranch: string;
    State: TAtlasWorkState;
    NowUtc: TDateTime;
    /// <summary>Prüfauftrag für eingehende Commits von AProject mit Hauptbranch, Arbeitsstand und Zeitpunkt.</summary>
    class function Create(const AProject, AMainBranch: string; const AState: TAtlasWorkState;
      ANowUtc: TDateTime): TAtlasContinueProbe; static;
  end;

  /// <summary>Gibt es die Datei AFileName?</summary>
  TAtlasContinueFileExists = reference to function(const AFileName: string): Boolean;

{$SCOPEDENUMS ON}
  /// <summary>Branch bei „Fortsetzen“: bleiben (gleich oder keiner gespeichert), nach Rückfrage wechseln, oder es
  /// gibt ihn nicht mehr (nur Reiter).</summary>
  TAtlasIssueBranchStep = (Keep, Ask, Missing);
{$SCOPEDENUMS OFF}

  /// <summary>Gespeicherte Arbeitsstände, neueste zuerst.</summary>
  TAtlasIssueWorkEntries = TArray<TAtlasIssueWorkEntry>;

  /// <summary>Zustand der Issues AKeys im Tracker von AProject, in derselben Reihenfolge; fehlende Einträge gelten als
  /// unbekannt.</summary>
  TAtlasIssueStatusLookup = reference to function(const AProject: string;
    const AKeys: TArray<string>): TArray<TAtlasIssueStateKind>;

  /// <summary>Ablauf von „Weiterarbeiten“: Arbeitsstände mitschreiben, abfragen und fortsetzen.</summary>
  IAtlasContinueWork = interface
    ['{2E89DEC7-20C9-5498-B0F7-0E576EBFB82F}']
    /// <summary>welcomePage.continue an und nicht angehalten.</summary>
    function Enabled: Boolean;
    /// <summary>Mitschreiben: Enabled und die Willkommensseite ist an.</summary>
    function Recording: Boolean;
    /// <summary>Datei AFileName an Zeile und Spalte geändert (bei jedem Tastendruck).</summary>
    procedure Modified(const AFileName: string; ALine, ACol: Integer);
    /// <summary>Editor aktiviert: HEAD aktuell halten (höchstens einmal je Minute).</summary>
    procedure Activated;
    /// <summary>Eine Quelltextdatei wird geschlossen.</summary>
    procedure SourceClosing;
    /// <summary>Projekt geöffnet: HEAD des Ziels im Hintergrund abfragen.</summary>
    procedure ProjectOpened(const AFileName: string);
    /// <summary>Projekt wird geschlossen: Arbeitsstand einmal je Schließen schreiben.</summary>
    procedure ProjectClosing(const AFileName: string);
    /// <summary>Plugin nach dem Öffnen eines Projekts geladen: HEAD trotzdem kennen.</summary>
    procedure Started;
    /// <summary>Stand des offenen Projekts schreiben (Beenden der IDE), danach wirkungslos.</summary>
    procedure Stop;
    /// <summary>Arbeitsstände der zuletzt geschlossenen Projekte; leer, wenn ausgeschaltet.</summary>
    function Entries: TAtlasContinueEntries;
    /// <summary>Eingehende Commits zum obersten Eintrag; leer, wenn ausgeschaltet.</summary>
    function Incoming: TAtlasContinueIncoming;
    /// <summary>Läuft gerade die Abfrage der eingehenden Commits zum obersten Eintrag?</summary>
    function IncomingQuerying: Boolean;
    /// <summary>Hinweis für den Bereich; leer, wenn ausgeschaltet.</summary>
    function Notice: string;
    /// <summary>Arbeitsstand von AProject fortsetzen: Projekt, Reiter in ihrer Reihenfolge, der aktive zuletzt.
    /// </summary>
    procedure Resume(const AProject: string);
    /// <summary>Obersten Arbeitsstand fortsetzen (Palettenbefehl Atlas.Continue).</summary>
    procedure ResumeLatest;
    /// <summary>Eingehende Commits abfragen, wenn fällig (AForce: auch bei frischem Ergebnis).</summary>
    procedure RefreshIncoming(AForce: Boolean);
    /// <summary>Lesezugriff von Stopped.</summary>
    function GetStopped: Boolean;
    /// <summary>Lesezugriff von Changes.</summary>
    function GetChanges: TDictionary<string, TAtlasWorkTab>;
    /// <summary>Lesezugriff von OnWritten.</summary>
    function GetOnWritten: TProc<string, TAtlasContinueSnapshot>;
    /// <summary>Schreibzugriff von OnWritten.</summary>
    procedure SetOnWritten(const AValue: TProc<string, TAtlasContinueSnapshot>);
    /// <summary>Angehalten (nach Stop)?</summary>
    property Stopped: Boolean read GetStopped;
    /// <summary>Änderungsstellen dieser Sitzung (für den Reiter „Issues“, #2052); sie gehören dem Ablauf.</summary>
    property Changes: TDictionary<string, TAtlasWorkTab> read GetChanges;
    /// <summary>Nach dem Schreiben eines Stands: Ziel und Reiter (Reiter „Issues“, #2052).</summary>
    property OnWritten: TProc<string, TAtlasContinueSnapshot> read GetOnWritten write SetOnWritten;
  end;

  /// <summary>Schritte von „Weiterarbeiten“: Arbeitsstand bilden, Plan zum Fortsetzen, Abfragen.</summary>
  IAtlasContinueStepRules = interface
    ['{325DDCEE-72CC-59E9-986F-8C8865B7E001}']
    /// <summary>Arbeitsstand beim Schließen: AOpen sind die offenen Reiter in ihrer Reihenfolge mit der
    /// Cursorstelle, AActive die aktive Datei, AChanges die Änderungen dieser Sitzung (letzte Stelle je Datei).
    /// Reiter ohne Änderung in dieser Sitzung behalten eine gespeicherte Änderung aus AOld.</summary>
    function Build(const AOpen: TArray<TAtlasWorkTab>; const AActive: string; const AChanges: TArray<TAtlasWorkTab>;
      const AOld: TAtlasWorkState; ANowUtc: TDateTime): TAtlasWorkState;
    /// <summary>Methode um ALine (ab 1) in AText (Pascal); '' außerhalb jeder Methode.</summary>
    function MethodAt(const AText: string; ALine: Integer): string;
    /// <summary>Plan für „Fortsetzen“; AExists prüft, ob es eine Datei gibt (nil = alle vorhanden).</summary>
    function Plan(const AProject: string; const AState: TAtlasWorkState;
      const AExists: TAtlasContinueFileExists): TAtlasContinuePlan;
    /// <summary>Beim Schließen (startet Prozesse: nur im Hintergrund): Art, HEAD, verfolgter Branch und dessen
    /// Commit in AState. False bei Fehler; ohne Arbeitskopie VcsKind = "none" und True.</summary>
    function ProbeHead(const AVcs: IAtlasVersionControl; var AState: TAtlasWorkState): Boolean;
    /// <summary>Eingehende Commits (startet Prozesse: nur im Hintergrund); ohne verfolgten Branch vergleicht es gegen
    /// den Hauptbranch AProbe.MainBranch des Projekts (#1286; zuerst origin/MainBranch, sonst MainBranch).
    /// MainBranch '' = kein Abschnitt wie bisher.</summary>
    function ProbeIncoming(const AVcs, AFetchVcs: IAtlasVersionControl; const AProbe: TAtlasContinueProbe;
      out AResult: TAtlasContinueIncoming): Boolean;
    /// <summary>Zuerst aktiver Reiter des Plans liegt in AOpenCount Reitern.</summary>
    function ActiveInPlan(AActive, AOpenCount: Integer): Boolean;
    /// <summary>Dateinamen ohne Pfad, mit Komma getrennt; '' ohne.</summary>
    function MissingNames(const AMissing: TArray<string>): string;
    /// <summary>AFiles mit den Dateien aus AOwn zuerst, sonst in ihrer Reihenfolge.</summary>
    function OwnFirst(const AOwn, AFiles: TArray<string>): TArray<string>;
  end;

  /// <summary>Arbeitsstände je Issue: lesen, schreiben, auswählen.</summary>
  IAtlasIssueWorkRules = interface
    ['{A0F6D477-D670-5B61-AEF2-7222146519CB}']
    /// <summary>Abschnitt "continueIssues" aus der Zusammenfassung, neueste zuerst; False ohne.</summary>
    function Read(const ASummary: TAtlasProjectSummary; out AEntries: TAtlasIssueWorkEntries): Boolean;
    /// <summary>Abschnitt "continueIssues" in die Zusammenfassung (über Raw); ohne Einträge fällt er weg. Die übrigen
    /// Felder bleiben.</summary>
    procedure Write(var ASummary: TAtlasProjectSummary; const AEntries: TAtlasIssueWorkEntries);
    /// <summary>AEntry vorn einsetzen (ein Eintrag gleicher Kennung fällt weg), höchstens ACount (auf
    /// die Grenzen der Einstellung begrenzt) Einträge; ohne Kennung oder ohne Reiter unverändert.</summary>
    function Store(const AEntries: TAtlasIssueWorkEntries; const AEntry: TAtlasIssueWorkEntry;
      ACount: Integer): TAtlasIssueWorkEntries;
    /// <summary>AEntries ohne die Kennungen AKeys.</summary>
    function Without(const AEntries: TAtlasIssueWorkEntries; const AKeys: TArray<string>): TAtlasIssueWorkEntries;
    /// <summary>Eintrag mit der Issue-Kennung AKey; False, wenn es keinen gibt.</summary>
    function Find(const AEntries: TAtlasIssueWorkEntries; const AKey: string;
      out AEntry: TAtlasIssueWorkEntry): Boolean;
    /// <summary>Kennungen in der Reihenfolge der Einträge.</summary>
    function Keys(const AEntries: TAtlasIssueWorkEntries): TArray<string>;
    /// <summary>Kennungen aus AKeys, deren Zustand in AStates Resolved ist (gleiche Reihenfolge).</summary>
    function ResolvedKeys(const AKeys: TArray<string>; const AStates: TArray<TAtlasIssueStateKind>): TArray<string>;
    /// <summary>Zeilen des Reiters „Issues“ zu AProjects (jedes Projekt einmal): nur mit Reitern, ohne behobene
    /// Issues (AStatus nil: alle unbekannt), neueste zuerst, höchstens ACount (auf die Grenzen der Einstellung
    /// begrenzt).</summary>
    function Rows(const AProjects: TArray<string>; const ALoad: TAtlasProjectSummaryLoader;
      const AStatus: TAtlasIssueStatusLookup; ACount: Integer): TAtlasIssueWorkRows;
    /// <summary>Was „Fortsetzen“ mit dem Branch tut: AStored gespeichert, ACurrent ausgecheckt, AExists, ob es
    /// AStored noch gibt.</summary>
    function BranchStep(const AStored, ACurrent: string; AExists: Boolean): TAtlasIssueBranchStep;
    /// <summary>Änderungen aus ATabs ab ASince (UTC; 0 = alle), zum Speichern unter einem Issue.</summary>
    function ChangesSince(const ATabs: TArray<TAtlasWorkTab>; ASince: TDateTime): TArray<TAtlasWorkTab>;
    /// <summary>Zustand je Kennung aus AKeys nach den gemeldeten AFoundKeys mit AFoundStates (gleiche Länge);
    /// nicht gemeldete bleiben Unknown.</summary>
    function MatchStates(const AKeys, AFoundKeys: TArray<string>;
      const AFoundStates: TArray<TAtlasIssueStateKind>): TArray<TAtlasIssueStateKind>;
    /// <summary>AEntry mit Titel und Branch aus AOld, wo AEntry keine hat.</summary>
    function KeepNames(const AEntry, AOld: TAtlasIssueWorkEntry): TAtlasIssueWorkEntry;
  end;

  /// <summary>Gemerkte Stellen: Fundstelle eines Favoriten und Projekte einer Gruppe.</summary>
  IAtlasSavedRules = interface
    ['{CFEB5158-1338-5C97-9FDD-24A285DC9135}']
    /// <summary>Zeile (0-basiert) der Deklaration von ATypeName.AMember in AText: Methodenkopf in der
    /// Typdeklaration, sonst Implementierung, sonst die erste Zeile nach "ATypeName =" mit AMember als Wort;
    /// ohne Typ der erste Routinenkopf AMember. -1, wenn nichts passt.</summary>
    function DeclarationLine(const AText, ATypeName, AMember: string): Integer;
    /// <summary>Projekte der Projektgruppe AGroupFile mit dem Inhalt AText (&lt;Projects Include="…"/&gt;),
    /// relative Pfade aufgelöst gegen den Ordner der Gruppe.</summary>
    function GroupProjects(const AGroupFile, AText: string): TArray<string>;
  end;

  /// <summary>Alle gemerkten Stellen: Notizen, Lesezeichen und Favoriten.</summary>
  IAtlasSavedList = interface
    ['{31B2AED7-AA09-5E96-A65F-95823451F9D0}']
    /// <summary>Einträge aus APlaces und den Favoriten in der Reihenfolge der Liste.</summary>
    function Collect(const APlaces: TAtlasSavedPlaces): TAtlasSavedItems;
  end;

implementation

{ TAtlasContinueProbe }

class function TAtlasContinueProbe.Create(const AProject, AMainBranch: string; const AState: TAtlasWorkState;
  ANowUtc: TDateTime): TAtlasContinueProbe;
begin
  Result.Project := AProject;
  Result.MainBranch := AMainBranch;
  Result.State := AState;
  Result.NowUtc := ANowUtc;
end;

end.
