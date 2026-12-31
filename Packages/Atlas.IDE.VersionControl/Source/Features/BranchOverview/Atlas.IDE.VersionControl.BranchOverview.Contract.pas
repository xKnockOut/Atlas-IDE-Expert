/// <summary>Vertrag der Branch-Übersicht (#2586): gezeigte Daten, Filter, Auswahl zum Löschen und die Entscheidungen
/// als IAtlasBranchOverviewPlan.</summary>
/// <remarks>
/// Die Rechnung steht in Atlas.IDE.VersionControl.BranchOverview.Internals.Plan und wird über Providers.Plan
/// bereitgestellt; die Shell setzt sie beim Start zusammen mit den Diensten von Base ein. Git und SVN liefern die
/// Branches über IAtlasVcsBranchOverview (Atlas.VersionControl.Repository.Contract.Branches), die Issues dazu der
/// Tracker über IAtlasBranchIssues (Atlas.IDE.Base.Foundation.IssueWork).</remarks>
unit Atlas.IDE.VersionControl.BranchOverview.Contract;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Branches,
  Atlas.IDE.Base.Foundation.IssueWork;

{$SCOPEDENUMS ON}

type
  /// <summary>Anzeige: alle Branches, nur lokale, nur entfernte oder nur gemergte (auch gleichwertig enthaltene).
  /// </summary>
  TAtlasBranchFilter = (All, Local, Remote, Merged);

  /// <summary>Rolle eines Branchs im Vergleich: Hauptbranch und Basis sind nie „gemergt“ und nie löschbar.</summary>
  TAtlasBranchRole = (Branch, Main, Base);

  /// <summary>Gezeigte Daten einer Arbeitskopie.</summary>
  TAtlasBranchOverviewData = record
    /// <summary>None, solange nichts gelesen ist.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>SVN: Ort der Branches ohne "^/"; Git: ''.</summary>
    SvnFolder: string;
    /// <summary>Hauptbranch (Git: Name wie in Branches, SVN: Pfad wie "trunk"); '' ohne erkennbaren.</summary>
    Main: string;
    /// <summary>Gewählte Basis des Vergleichs, geschrieben wie Main.</summary>
    Base: string;
    /// <summary>Branches in der Reihenfolge der Anzeige.</summary>
    Branches: TArray<TAtlasVcsBranchStatus>;
    /// <summary>Issue je Branch in derselben Reihenfolge (Key '' ohne); leer ohne Tracker.</summary>
    Issues: TArray<TAtlasIssueWorkInfo>;
    /// <summary>Ergebnis der letzten Abfrage der Liste.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Issue zum Branch AIndex; leer ohne.</summary>
    function IssueOf(AIndex: Integer): TAtlasIssueWorkInfo;
  end;

  /// <summary>Zahlen der Statuszeile; Basis und Hauptbranch zählen nicht als gemergt.</summary>
  TAtlasBranchCounts = record
    Total: Integer;
    /// <summary>Ganz enthalten.</summary>
    Merged: Integer;
    /// <summary>Gleichwertig enthalten (Squash oder Rebase).</summary>
    Equivalent: Integer;
    /// <summary>Stand noch nicht ermittelt.</summary>
    Unknown: Integer;
  end;

  /// <summary>Haken und Nachricht im Dialog „Branches löschen“.</summary>
  TAtlasBranchDeleteOptions = record
    /// <summary>Git: „Entfernte auch“.</summary>
    IncludeRemote: Boolean;
    /// <summary>Git: auch Branches, die nur git branch -D löscht (gleichwertig enthalten oder nicht im aktuellen
    /// Branch).</summary>
    Force: Boolean;
    /// <summary>SVN: Nachricht für svn delete mit {name}.</summary>
    Message: string;
  end;

  /// <summary>Wie viele der gewählten Branches erst ein Haken löscht.</summary>
  TAtlasBranchDeleteChoice = record
    /// <summary>Git: entfernte Branches.</summary>
    Remote: Integer;
    /// <summary>Git: gleichwertig enthaltene und lokale Branches, die nur git branch -D löscht.</summary>
    Forced: Integer;
  end;

  /// <summary>Ergebnis des Löschens.</summary>
  TAtlasBranchDeleteRun = record
    /// <summary>Gelöschte Branches.</summary>
    Deleted: Integer;
    /// <summary>Gescheiterte Schritte in der Reihenfolge des Plans; alle, wenn sich der Stand davor nicht lesen ließ.
    /// </summary>
    Failed: TArray<TAtlasVcsBranchStep>;
    /// <summary>Grund des ersten Fehlers; Ok ohne Fehler.</summary>
    Reason: TAtlasVcsOutcome;
    /// <summary>Nicht ausgeführte Schritte: nach einem Fehler, der alle treffen würde (Anmeldung, Zeitlimit,
    /// Werkzeug), und auf dem Server zu lokalen Branches, deren Löschen gescheitert ist.</summary>
    Skipped: Integer;
    /// <summary>Nicht gelöscht, weil sich der Branch seit dem Einlesen geändert hat, nicht mehr löschbar ist oder auf
    /// dem Server noch nicht in der Basis liegt.</summary>
    Changed: TArray<string>;
    /// <summary>Die Wiederherstellungsliste ließ sich nicht schreiben; dann ist nichts gelöscht.</summary>
    SaveFailed: Boolean;
  end;

  /// <summary>Schreibt die Wiederherstellungsliste zu ARequest; False, wenn das nicht geht. Läuft im Hintergrund.
  /// </summary>
  TAtlasBranchRestoreSave = reference to function(const ARequest: TAtlasVcsCleanupRequest): Boolean;

  /// <summary>Wiederherstellungsliste auf diesem Rechner: die letzten Stände gelöschter Branches.</summary>
  IAtlasBranchRestoreStore = interface
    ['{5D9E2A74-83C6-4F1B-A07D-E16B4C92F358}']
    /// <summary>Voller Pfad der Liste, auch wenn es sie noch nicht gibt.</summary>
    function FileName: string;
    /// <summary>Hängt AText an die Liste an, nach einer Leerzeile hinter dem Bisherigen. False, wenn sie sich nicht
    /// lesen oder schreiben lässt; sie bleibt dann, wie sie ist. Auch im Hintergrund erlaubt.</summary>
    function Append(const AText: string): Boolean;
  end;

  /// <summary>Entscheidungen der Branch-Übersicht; ohne VCL und Open Tools API. Indizes meinen
  /// TAtlasBranchOverviewData.Branches.</summary>
  IAtlasBranchOverviewPlan = interface
    ['{2C7E5A90-41BD-4D6F-9E38-B5A07F61C8D2}']
    /// <summary>Liest die Branches von AVcs in der Reihenfolge der Anzeige, ohne Abstände (Measure) und Issues.
    /// AConfigured ist der Hauptbranch des Projekts ('' = der übliche), ABase die zuletzt gewählte Basis; gibt es sie
    /// nicht mehr, gilt der Hauptbranch. Outcome nennt, warum die Liste leer ist. Startet Prozesse: nur im Hintergrund.
    /// </summary>
    function Read(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AConfigured, ABase: string): TAtlasBranchOverviewData;
    /// <summary>Branch AIndex mit Abstand und Stand gegenüber der Basis; ohne Ergebnis Unknown. Startet Prozesse: nur
    /// im Hintergrund.</summary>
    function Measure(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsBranchStatus;
    /// <summary>Schaltet auf ABranch um; aus einem entfernten Git-Branch wird der lokale gleichen Namens, der dieses
    /// Remote verfolgt; gibt es ihn schon, gilt er. Startet Prozesse: nur im Hintergrund.</summary>
    function Switch(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
    /// <summary>Auswahl „Basis“: der Hauptbranch zuerst, dann die übrigen Branches.</summary>
    function Bases(const AData: TAtlasBranchOverviewData): TArray<string>;
    /// <summary>Gezeigte Branches nach AFilter; ASearch trifft Name, Autor, Kennung und Titel des Issues.</summary>
    function Shown(const AData: TAtlasBranchOverviewData; AFilter: TAtlasBranchFilter;
      const ASearch: string): TArray<Integer>;
    /// <summary>Rolle jedes Branchs in der Reihenfolge von Branches, auch des entfernten Hauptbranchs. Sie hängt nur
    /// an den Namen, nicht am gemessenen Stand.</summary>
    function Roles(const AData: TAtlasBranchOverviewData): TArray<TAtlasBranchRole>;
    /// <summary>Zahlen der Statuszeile.</summary>
    function Counts(const AData: TAtlasBranchOverviewData): TAtlasBranchCounts;
    /// <summary>Warum der Branch AIndex auch mit allen Haken nicht gelöscht wird; None = löschbar.</summary>
    function Block(const AData: TAtlasBranchOverviewData; AIndex: Integer): TAtlasVcsCleanupBlock;
    /// <summary>„Gemergte löschen …“: alle Branches, die mit allen Haken löschbar sind; ohne die unbenutzten von SVN,
    /// main, master, develop, trunk und den Standardbranch des Servers. Die löscht nur „Auswahl löschen …“.
    /// </summary>
    function Merged(const AData: TAtlasBranchOverviewData): TArray<Integer>;
    /// <summary>„Auswahl löschen …“: löschbare Branches aus ASelected, zu lokalen auch die entfernten gleichen
    /// Namens (für „Entfernte auch“).</summary>
    function Selected(const AData: TAtlasBranchOverviewData; const ASelected: TArray<Integer>): TArray<Integer>;
    /// <summary>Wie viele Branches aus AIndexes erst ein Haken löscht.</summary>
    function Choice(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>): TAtlasBranchDeleteChoice;
    /// <summary>Auftrag für TAtlasVcsBranchCleanup (Schritte und Wiederherstellungsliste).</summary>
    function Request(const AData: TAtlasBranchOverviewData; const AIndexes: TArray<Integer>;
      const AOptions: TAtlasBranchDeleteOptions): TAtlasVcsCleanupRequest;
    /// <summary>Lässt sich auf den Branch AIndex umschalten? Nicht auf den aktuellen und nicht auf einen, der in einem
    /// anderen Ordner ausgecheckt ist, auch nicht auf den entfernten dazu.</summary>
    function CanSwitch(const AData: TAtlasBranchOverviewData; AIndex: Integer): Boolean;
    /// <summary>Abschnitt der Wiederherstellungsliste für ARequest: Kopf mit Zeit AWhen und Ordner ARoot, je Branch
    /// Name, letzter Stand und Befehl; '' ohne löschbare Branches.</summary>
    function RestoreText(const ARequest: TAtlasVcsCleanupRequest; const ARoot: string; AWhen: TDateTime): string;
    /// <summary>Führt ASteps nacheinander aus. Ein Fehler betrifft nur seinen Branch: Lässt sich der lokale nicht
    /// löschen, bleibt auch der auf dem Server. Fehlen Anmeldung oder Werkzeug oder läuft das Zeitlimit ab, endet der
    /// Lauf. Startet Prozesse: nur im Hintergrund.</summary>
    function Run(const ABranching: IAtlasVcsBranching;
      const ASteps: TArray<TAtlasVcsBranchStep>): TAtlasBranchDeleteRun;
    /// <summary>Löscht die Branches aus ARequest: liest ihren Stand neu, lässt geänderte aus, schreibt mit ASave die
    /// Wiederherstellungsliste und führt erst dann die Schritte aus. Das Fenster kann Stunden alte Daten zeigen, und
    /// git branch -D wie svn delete löschen auch, was seither dazukam. Entfernte Git-Branches müssen in der Basis auf
    /// ihrem Server liegen, nicht nur in der lokalen. Startet Prozesse: nur im Hintergrund.</summary>
    function Delete(const AVcs: IAtlasVersionControl; const AOptions: TAtlasVcsSvnBranchOptions;
      const ARequest: TAtlasVcsCleanupRequest; const ASave: TAtlasBranchRestoreSave): TAtlasBranchDeleteRun;
  end;

implementation

{ TAtlasBranchOverviewData }

function TAtlasBranchOverviewData.IssueOf(AIndex: Integer): TAtlasIssueWorkInfo;
begin
  Result := Default(TAtlasIssueWorkInfo);
  if (AIndex >= 0) and (AIndex <= High(Issues)) then
  begin
    Result := Issues[AIndex];
  end;
end;

end.
