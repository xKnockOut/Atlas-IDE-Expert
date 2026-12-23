/// <summary>Gemeinsame Schnittstellen und Records der Versionsverwaltung für Git, SVN und „keine
/// Versionsverwaltung“.</summary>
/// <remarks>
/// Versionsverwaltung über eine gemeinsame Schnittstelle (#571). Funktionen, die
/// Branch, Revision, geänderte Dateien oder Zeilenherkunft brauchen, fragen nur
/// IAtlasVersionControl; ob dahinter Git, SVN oder nichts steht, entscheidet die
/// Auswahl (Atlas.VersionControl.Repository.Composition) nach gefundener Arbeitskopie und der
/// Einstellung vcs.provider.
/// Die Umsetzungen rufen git bzw. svn über IAtlasVcsRunner auf (Kommandozeile,
/// keine Bibliotheken). Jeder Aufruf startet einen Prozess: Er gehört nie in
/// den Hauptthread der IDE (siehe Atlas.Plugin.Diagnostics.BackgroundJobs), der Prozessläufer der
/// IDE lehnt ihn dort ab.
/// Ohne VCL und Open Tools API; auch der Server (--changed mit SVN, #276)
/// übersetzt diese Units mit.
/// IAtlasVcsLocalWork (#762) ergänzt, was noch nicht auf dem Server liegt:
/// lokale Branches mit Vorsprung, Commits, die nur lokal sind, Stashes und das
/// Pushen nach Bestätigung. Abfragen lesen nur das lokale Repository (kein
/// fetch); nur Push spricht mit dem Server.
/// IAtlasVcsIncoming (#755) liefert eingehende Commits: was auf dem verfolgten
/// Branch (z. B. origin/main) liegt, aber nicht in gemerkten Ständen, mit Autor
/// und geänderten Dateien. Grundlage ist der lokale Stand der Remote-Branches;
/// nur Fetch spricht mit dem Server (ohne Rückfrage nach Zugangsdaten).
/// IAtlasVcsUpdate (#764) holt neue Commits in die Arbeitskopie: Git nur
/// vorwärts (wie pull --ff-only), SVN mit update; für die Schnellaktion „Pull“
/// der Willkommensseite.
/// IAtlasVcsBranching (#765) legt für ein Issue einen Branch an und wechselt
/// dorthin: Git lokal von einer Basis (checkout -b), SVN als Kopie im
/// Repository (svn copy ^/trunk ^/branches/…) mit svn switch; dazu die Ordner
/// für den Commit-Hook (Git prepare-commit-msg). Atlas.VersionControl.Repository.BranchPlan
/// baut die Schritte (TAtlasVcsBranchStep, #1288), der Dialog „Branch anlegen“
/// zeigt sie und IAtlasVcsBranching.RunStep führt genau diese
/// aus. TAtlasVcsSvnBranchOptions (#1290) bestimmt, wo SVN-Branches liegen
/// (vcs.branch.svn.location, Vorgabe {projektwurzel}/branches/{name}); Anlegen,
/// BranchExists und SwitchBranch nutzen denselben Ort.
/// IAtlasVcsSvnWorkingCopy bündelt, was nur SVN kennt (Revisionen der
/// Arbeitskopie über svnversion, svn:externals (#1291), Wurzel des
/// Repositorys und Version von svn); nur die SVN-Umsetzung bietet sie an.
/// Externals beim Branch (#1291): TAtlasVcsSvnExternal beschreibt eine Zeile
/// aus svn:externals samt Zustand der Arbeitskopie; TAtlasVcsExternalAction
/// sagt, was mit ihr im neuen Branch geschieht (festschreiben, lassen,
/// mitverzweigen); Regeln und Vorgaben stehen in TAtlasVcsSvnBranchOptions.
/// Externals im Alltag (#1292): IAtlasVcsSvnExternals liest den Status samt
/// Externals, aktualisiert mit oder ohne Externals (vcs.externals.update),
/// zählt neue Commits auf dem Server und setzt svn:externals eines Ordners
/// lokal (ohne Commit); IAtlasVcsSubmodules liefert git submodule status.
/// IAtlasVcsLineHistory (#1275) liefert ganze Commit-Nachrichten zu Revisionen
/// (für Issue-Kennungen in der Zeilenhistorie) und die Commits, die einen
/// Zeilenbereich einer Datei geändert haben (Befehl „Issues zu dieser
/// Methode“): Git über log -L, SVN über log --diff, rückwärts verfolgt.
/// IAtlasVcsHistory (#1269) sucht für den Reiter „Entwicklung“ der
/// Issue-Vorschau: Commits mit einem Text in der Nachricht über alle Branches
/// (Git log --all --grep, SVN log --search), Branches samt entfernten bzw. unter
/// ^/branches, Vorsprung und Rückstand gegenüber einer Basis und den Inhalt einer
/// Datei in einem Commit bzw. davor (für den Diff).
/// Auch die Daten, die der Vertrag zwischen Modulen (Atlas.IDE.Base.Foundation.VersionControl)
/// braucht, stehen hier: Fundort und Prüfung der Werkzeuge (TAtlasVcsToolLocation, TAtlasVcsToolCheck),
/// Zugang zum Server (TAtlasVcsServerCheck) und Fakten, Anfrage und Ergebnis von „Branch anlegen“
/// (TAtlasVcsBranchFacts, TAtlasVcsBranchRequest, TAtlasVcsBranchRun); die Abläufe dazu bleiben in
/// Tools, ToolCheck, ServerCheck und BranchPlan.</remarks>
unit Atlas.VersionControl.Repository.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Stellen einer kurzen Git-Kennung (wie git log --oneline).</summary>
  cAtlasVcsShortHashLength = 7;

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Arbeitskopie.</summary>
  TAtlasVcsKind = (None, Git, Svn);

  /// <summary>Einstellung vcs.provider: auto wählt nach gefundener Arbeitskopie (die nächstliegende gilt,
  /// bei Gleichstand Git), git bzw. svn nur diese Art, off schaltet die Versionsverwaltung ab.</summary>
  TAtlasVcsProvider = (Auto, Git, Svn, Off);

  /// <summary>Ergebnis eines Aufrufs. Ok: Werte gültig. NoWorkingCopy: Ordner liegt in keiner Arbeitskopie.
  /// Disabled: vcs.provider = off. ToolMissing: git bzw. svn nicht installiert. Failed: Programm meldete einen
  /// Fehler (Exit-Code ungleich 0 oder unlesbare Ausgabe). TimedOut: Zeitlimit überschritten, Prozess
  /// beendet. Cancelled: Abbruch (Entladen der IDE). MainThread: im Hauptthread abgelehnt. LoginNeeded: der
  /// Server verlangt Zugangsdaten, die fehlen (#1287; nur Aufrufe, die mit dem Server sprechen).</summary>
  TAtlasVcsOutcome = (Ok, NoWorkingCopy, Disabled, ToolMissing, Failed, TimedOut, Cancelled, MainThread,
    LoginNeeded);

  /// <summary>Art einer Änderung gegenüber dem Stand im Repository.</summary>
  TAtlasVcsChangeKind = (Modified, Added, Deleted, Renamed, Copied, TypeChanged, Replaced, Untracked,
    Conflicted, Missing);

  /// <summary>Erkannter Wechsel zwischen zwei Ständen. Branch: anderer Branch bzw. SVN-Pfad (git checkout,
  /// git switch, svn switch). Revision: gleicher Branch, andere Revision (Commit, Pull, svn update).</summary>
  TAtlasVcsSwitch = (None, Branch, Revision);

  /// <summary>Woher die Art der Versionsverwaltung für ein Projekt kommt (#1285): Setting = globales
  /// vcs.provider, Project = persönliche Zeile in vcs.projects (#1286), TeamFile = Abschnitt vcs der .atlas.
  /// </summary>
  TAtlasVcsProviderSource = (Setting, Project, TeamFile);

  /// <summary>Wovon ein SVN-Branch kopiert wird (#1290, vcs.branch.svn.source): Head = Hauptbranch @ HEAD,
  /// WorkingCopy = Pfad der Arbeitskopie @ ihrer Revision (bei gemischter Arbeitskopie die höchste).</summary>
  TAtlasVcsSvnSource = (Head, WorkingCopy);

  /// <summary>Was nach dem Anlegen eines SVN-Branchs passiert (#1290, vcs.branch.svn.after): Switch = Arbeitskopie
  /// umschalten, Checkout = frisch in einen eigenen Ordner auschecken, None = nur anlegen.</summary>
  TAtlasVcsSvnAfter = (Switch, Checkout, None);

  /// <summary>Was mit einem External im neuen Branch geschieht (#1291): Ask = noch nicht gewählt (vcs.externals.
  /// onBranch = ask), Pin = auf die Revision der Arbeitskopie festschreiben, Keep = unverändert lassen, Branch =
  /// das Package mitverzweigen und die Zeile auf den neuen Ort umschreiben.</summary>
  TAtlasVcsExternalAction = (Ask, Pin, Keep, Branch);

  /// <summary>Wann „mitverzweigen“ vorgeschlagen wird (#1291, vcs.externals.suggestBranch).</summary>
  TAtlasVcsExternalSuggest = (Modified, Never, Always);

  /// <summary>Update mit oder ohne Externals (#1292, vcs.externals.update); Ask fragt beim Pull.</summary>
  TAtlasVcsExternalsUpdate = (WithExternals, WithoutExternals, Ask);

  /// <summary>Ergebnis von Pull (TAtlasVcsPull): neue Commits geholt, schon aktuell, wegen lokaler Änderungen nicht
  /// geholt, keine Arbeitskopie, Fehler (auch Zeitüberschreitung oder fehlendes Programm).</summary>
  TAtlasPullOutcome = (Updated, UpToDate, Blocked, NoWorkingCopy, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Feste Behandlung je Quelle (#1291, vcs.externals.rules): Source ist ein Präfix einer Repository-URL
  /// bzw. ein Pfad mit "^/"; die längste passende Regel gewinnt vor den Vorgaben.</summary>
  TAtlasVcsExternalRule = record
    Source: string;
    Action: TAtlasVcsExternalAction;
    /// <summary>Regel für die Quelle ASource mit der Behandlung AAction.</summary>
    class function Make(const ASource: string; AAction: TAtlasVcsExternalAction): TAtlasVcsExternalRule; static;
  end;

  /// <summary>Inhalt von svn:externals an einem Ordner (#1291).</summary>
  TAtlasVcsSvnExternalDefinition = record
    /// <summary>Ordner relativ zur Wurzel der Arbeitskopie, mit "/" ('' = Wurzel).</summary>
    Owner: string;
    /// <summary>Wert der Eigenschaft, Zeilen mit LF getrennt.</summary>
    Text: string;
    /// <summary>Definition des Ordners AOwner mit dem Wert AText.</summary>
    class function Make(const AOwner, AText: string): TAtlasVcsSvnExternalDefinition; static;
  end;

  /// <summary>Eine Zeile aus svn:externals (#1291) mit dem Zustand der Arbeitskopie.</summary>
  TAtlasVcsSvnExternal = record
    /// <summary>Ordner mit der Eigenschaft relativ zur Wurzel der Arbeitskopie, mit "/" ('' = Wurzel). In einem
    /// Gesamt-Checkout nennt der Plan eines Branchs ihn relativ zum Ordner des Branchs.</summary>
    Owner: string;
    /// <summary>Index der Zeile in der Eigenschaft von Owner (ab 0, Kommentare und Leerzeilen mitgezählt).</summary>
    Line: Integer;
    /// <summary>Zielordner relativ zu Owner, mit "/", ohne Anführungszeichen.</summary>
    Folder: string;
    /// <summary>URL, wie sie dasteht, ohne -r und Peg (relativ wie "^/…", "../…" oder vollständig).</summary>
    Url: string;
    /// <summary>Vollständige URL nach dem Auflösen der relativen Angaben.</summary>
    FullUrl: string;
    /// <summary>Pfad im Repository ohne "^/" (dekodiert); '' bei fremdem Repository.</summary>
    Source: string;
    /// <summary>Operative Revision (-r N) bzw. Peg (@N); '' ohne.</summary>
    Revision: string;
    Peg: string;
    /// <summary>Altes Format "Ordner [-r N] URL" (vor svn 1.5).</summary>
    OldFormat: Boolean;
    /// <summary>Quelle liegt in einem anderen Repository: nie mitverzweigen.</summary>
    Foreign: Boolean;
    /// <summary>Datei-External: nur festschreiben oder lassen.</summary>
    IsFile: Boolean;
    /// <summary>Höchste Revision der External-Arbeitskopie (svnversion); '' unbekannt.</summary>
    WorkingRevision: string;
    /// <summary>Lokale Änderungen in der External-Arbeitskopie (svnversion „M“).</summary>
    Modified: Boolean;
    /// <summary>Mit -r bzw. Peg: behält die Revision immer.</summary>
    function Fixed: Boolean;
    /// <summary>Zielordner mit Owner davor ("Packages/Drucken").</summary>
    function Path: string;
    /// <summary>Darf mitverzweigt werden (gleiches Repository, Ordner, ohne feste Revision).</summary>
    function CanBranch: Boolean;
  end;

  /// <summary>Optionen für SVN-Branches (#1290) mit den Werten für die Platzhalter. Location und Message sind
  /// Muster; Location beginnt mit {projektwurzel} oder ^/ und kennt {name} und {kennung}; Message kennt
  /// {kennung}, {titel} und {name}; CheckoutFolder kennt {projekt}, {name} und {kennung} und gilt relativ zur
  /// Wurzel der Arbeitskopie. Aufgelöst wird mit TAtlasSvnLayout
  /// (Atlas.VersionControl.Repository.Internals.SvnLayout).</summary>
  TAtlasVcsSvnBranchOptions = record
    Location: string;
    Source: TAtlasVcsSvnSource;
    After: TAtlasVcsSvnAfter;
    CheckoutFolder: string;
    Message: string;
    /// <summary>Kennung und Titel des Issues ('' ohne Issue) und Name des Projekts ('' = Ordner der Arbeitskopie)
    /// für die Platzhalter.</summary>
    Key: string;
    Title: string;
    Project: string;
    /// <summary>Externals (#1291): Vorgabe für Externals ohne Revision (vcs.externals.onBranch), wann
    /// „mitverzweigen“ vorgeschlagen wird (vcs.externals.suggestBranch) und Regeln je Quelle
    /// (vcs.externals.rules).</summary>
    ExternalsOnBranch: TAtlasVcsExternalAction;
    ExternalsSuggest: TAtlasVcsExternalSuggest;
    ExternalsRules: TArray<TAtlasVcsExternalRule>;
    /// <summary>Vorgaben der Einstellungen (vcs.branch.svn.*, vcs.externals.*).</summary>
    class function Default: TAtlasVcsSvnBranchOptions; static;
    /// <summary>Verhalten vor #1290: ^/branches/{name}, HEAD, umschalten, Nachricht „Branch &lt;Name&gt;“; Externals
    /// unverändert, nie mitverzweigen (vor #1291).</summary>
    class function Legacy: TAtlasVcsSvnBranchOptions; static;
  end;


  /// <summary>Gefundene Arbeitskopie.</summary>
  TAtlasVcsWorkingCopy = record
    Kind: TAtlasVcsKind;
    /// <summary>Wurzelordner ohne abschließenden Trenner; '' ohne Arbeitskopie.</summary>
    Root: string;
    /// <summary>Keine Arbeitskopie: Kind None, Root ''.</summary>
    class function Empty: TAtlasVcsWorkingCopy; static;
  end;

  /// <summary>Aktueller Stand der Arbeitskopie.</summary>
  TAtlasVcsHead = record
    /// <summary>Git: Name des Branchs, '' bei losgelöstem HEAD. SVN: Pfad im Repository wie "trunk" oder
    /// "branches/x".</summary>
    Branch: string;
    /// <summary>SVN: ganzer Pfad der Wurzel im Repository ohne "^/", mit %XX wie in der URL ("Kasse/trunk"); Git ''.
    /// </summary>
    Path: string;
    /// <summary>Git: vollständiger Commit-Hash, '' vor dem ersten Commit. SVN: Revisionsnummer der
    /// Arbeitskopie.</summary>
    Revision: string;
    /// <summary>Git: HEAD zeigt auf keinen Branch.</summary>
    Detached: Boolean;
    /// <summary>Git: verfolgter Branch, z. B. "origin/main"; '' ohne (SVN immer '').</summary>
    Upstream: string;
    /// <summary>Git: Commits vor bzw. hinter dem verfolgten Branch nach dem letzten Abruf; -1 unbekannt
    /// (kein verfolgter Branch, SVN).</summary>
    Ahead: Integer;
    Behind: Integer;
    /// <summary>Leerer Stand: ohne Branch und Revision, Ahead und Behind -1 (unbekannt).</summary>
    class function Empty: TAtlasVcsHead; static;
    /// <summary>Kurzform der Revision: Git die ersten 7 Zeichen, SVN "r42".</summary>
    function ShortRevision(AKind: TAtlasVcsKind): string;
  end;

  /// <summary>Stand der Versionsverwaltung für das geöffnete Projekt (#1285, Gruppe „Aktuelles Projekt“ der
  /// Optionsseite).</summary>
  TAtlasVcsProjectState = record
    /// <summary>Geöffnete .groupproj bzw. aktive .dproj; '' ohne Projekt.</summary>
    ProjectFile: string;
    Provider: TAtlasVcsProvider;
    Source: TAtlasVcsProviderSource;
    /// <summary>Bei Source Project: „Gilt für“ der Zeile; sonst ''.</summary>
    SourceMatch: string;
    /// <summary>Hauptbranch aus .atlas bzw. vcs.projects (#1286); '' = raten.</summary>
    MainBranch: string;
    WorkingCopy: TAtlasVcsWorkingCopy;
    /// <summary>Ergebnis der Abfrage von Head; NoWorkingCopy, Disabled oder ToolMissing ohne Abfrage.</summary>
    Outcome: TAtlasVcsOutcome;
    Head: TAtlasVcsHead;
    /// <summary>Leerer Stand: Provider Auto aus den Einstellungen, Outcome NoWorkingCopy, leere Arbeitskopie und leerer
    /// Head.</summary>
    class function Empty: TAtlasVcsProjectState; static;
  end;

  /// <summary>Geänderte oder neue Datei gegenüber dem Stand im Repository.</summary>
  TAtlasVcsChange = record
    /// <summary>Vollständiger Pfad.</summary>
    Path: string;
    /// <summary>Vorheriger vollständiger Pfad bei Renamed und Copied, bei SVN bei Added nach svn move, sonst ''.
    /// </summary>
    OldPath: string;
    Kind: TAtlasVcsChangeKind;
    /// <summary>Git: Änderung steht (auch) im Index. SVN: immer False.</summary>
    Staged: Boolean;
    /// <summary>Git: Änderung steht (auch) nur im Arbeitsverzeichnis. SVN: immer True.</summary>
    Unstaged: Boolean;
    /// <summary>Git: Submodul, in dem nur Dateien geändert oder neu sind; sein Commit ist derselbe, "git add" nähme
    /// also nichts auf. SVN: immer False.</summary>
    DirtySubmodule: Boolean;
  end;

  /// <summary>Herkunft einer Zeile (blame).</summary>
  TAtlasVcsBlameLine = record
    /// <summary>Zeilennummer, 1-basiert.</summary>
    Line: Integer;
    /// <summary>Commit bzw. Revision; '' für noch nicht übernommene Zeilen.</summary>
    Revision: string;
    Author: string;
    /// <summary>Zeitpunkt in UTC; 0 für noch nicht übernommene Zeilen.</summary>
    Date: TDateTime;
    /// <summary>Git: erste Zeile der Commit-Nachricht. SVN: ''.</summary>
    Summary: string;
    /// <summary>Datei in Revision wie in TAtlasVcsLogFile.RepositoryPath; nach einer Umbenennung ihr damaliger Name. ''
    /// = unbekannt (SVN nennt nur die Revision).</summary>
    RepositoryPath: string;
    /// <summary>Zeile ist noch nicht übernommen (lokale Änderung).</summary>
    function Uncommitted: Boolean;
  end;

  /// <summary>Lokaler Branch (Git, #762).</summary>
  TAtlasVcsBranch = record
    /// <summary>Kurzname, z. B. "feature/x".</summary>
    Name: string;
    /// <summary>Verfolgter Branch, z. B. "origin/main"; '' ohne.</summary>
    Upstream: string;
    /// <summary>Remote des verfolgten Branchs, z. B. "origin"; '' ohne.</summary>
    Remote: string;
    /// <summary>Ref auf dem Remote, z. B. "refs/heads/main"; '' ohne.</summary>
    RemoteRef: string;
    /// <summary>Der verfolgte Branch existiert nicht mehr (auf dem Server gelöscht).</summary>
    Gone: Boolean;
    /// <summary>Commits vor bzw. hinter dem verfolgten Branch nach dem letzten Abruf; -1 unbekannt bzw. ohne.</summary>
    Ahead: Integer;
    Behind: Integer;
    /// <summary>Zeitpunkt des letzten Commits (Committer, UTC); 0 unbekannt.</summary>
    TipDate: TDateTime;
    /// <summary>HEAD zeigt auf diesen Branch.</summary>
    Current: Boolean;
    /// <summary>Hat einen verfolgten Branch, der noch existiert.</summary>
    function Tracked: Boolean;
  end;

  /// <summary>Eintrag der Stash-Liste (Git, #762).</summary>
  TAtlasVcsStash = record
    /// <summary>Commit des Stashs (bleibt gleich, wenn neuere dazukommen).</summary>
    Hash: string;
    /// <summary>Auswahl wie "stash@{0}".</summary>
    Ref: string;
    /// <summary>Branch beim Anlegen.</summary>
    Branch: string;
    /// <summary>Name bzw. Nachricht ohne "WIP on …:"/"On …:".</summary>
    Message: string;
    /// <summary>Angelegt (UTC).</summary>
    Date: TDateTime;
  end;

  /// <summary>Commit in einer Liste (z. B. noch nicht gepusht, #762).</summary>
  TAtlasVcsCommit = record
    Hash: string;
    /// <summary>Committer-Zeitpunkt (UTC).</summary>
    Date: TDateTime;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    /// <summary>Kurzform des Hashs (7 Zeichen).</summary>
    function ShortHash: string;
  end;

  /// <summary>Eingehender Commit mit Autor und geänderten Dateien (#755).</summary>
  TAtlasVcsIncomingCommit = record
    Hash: string;
    /// <summary>Committer-Zeitpunkt (UTC).</summary>
    Date: TDateTime;
    Author: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    /// <summary>Geänderte Dateien, vollständige Pfade; leer bei Merges.</summary>
    Files: TArray<string>;
    /// <summary>Kurzform des Hashs (7 Zeichen).</summary>
    function ShortHash: string;
  end;

  /// <summary>Ganze Commit-Nachricht einer Revision (#1275).</summary>
  TAtlasVcsRevisionMessage = record
    /// <summary>Git: Commit; SVN: Revisionsnummer.</summary>
    Revision: string;
    /// <summary>Ganze Nachricht ohne Leerraum am Ende.</summary>
    Message: string;
  end;

  /// <summary>Commit, der einen Zeilenbereich einer Datei geändert hat (#1275).</summary>
  TAtlasVcsLineCommit = record
    /// <summary>Git: Commit; SVN: Revisionsnummer.</summary>
    Revision: string;
    Author: string;
    /// <summary>Zeitpunkt in UTC (Git: Committer).</summary>
    Date: TDateTime;
    /// <summary>Ganze Nachricht ohne Leerraum am Ende.</summary>
    Message: string;
    /// <summary>Unterschied dieses Commits an der Datei als Zeilen eines Unified-Diffs (Git: nur der verfolgte
    /// Bereich, SVN: die ganze Datei).</summary>
    Patch: TArray<string>;
  end;

  /// <summary>Datei eines Commits aus der Suche (#1269).</summary>
  TAtlasVcsLogFile = record
    /// <summary>Vollständiger Pfad in der Arbeitskopie; '' bei SVN, wenn der Commit außerhalb der
    /// Arbeitskopie liegt (anderes Projekt im Repository).</summary>
    Path: string;
    /// <summary>Git: Pfad relativ zur Wurzel mit "/". SVN: Pfad im Repository wie "/branches/x/src/A.pas".
    /// </summary>
    RepositoryPath: string;
    Kind: TAtlasVcsChangeKind;
  end;

  /// <summary>Commit aus der Suche nach einem Text in der Nachricht (#1269).</summary>
  TAtlasVcsLogEntry = record
    /// <summary>Git: vollständiger Hash. SVN: Revisionsnummer.</summary>
    Revision: string;
    /// <summary>Zeitpunkt (Git Committer, SVN Commit) in UTC.</summary>
    Date: TDateTime;
    Author: string;
    /// <summary>Erste Zeile der Nachricht.</summary>
    Summary: string;
    /// <summary>Ganze Nachricht (Zeilenenden LF).</summary>
    Message: string;
    /// <summary>Geänderte Dateien; leer bei Merges.</summary>
    Files: TArray<TAtlasVcsLogFile>;
    /// <summary>Git: die ersten 7 Zeichen, SVN "r42".</summary>
    function ShortRevision(AKind: TAtlasVcsKind): string;
  end;

  /// <summary>Branch aus IAtlasVcsHistory.AllBranches (#1269).</summary>
  TAtlasVcsRef = record
    /// <summary>Git: Kurzname wie "feature/x" bzw. "origin/feature/x". SVN: Name am Ort der Branches.</summary>
    Name: string;
    /// <summary>Git: Name ohne Remote ("feature/x"), zum Wechseln. SVN: wie Name.</summary>
    LocalName: string;
    /// <summary>Git: Remote-Branch (refs/remotes). SVN: immer True (liegt auf dem Server).</summary>
    Remote: Boolean;
    /// <summary>Git: HEAD zeigt auf diesen Branch. SVN: die Arbeitskopie zeigt dorthin.</summary>
    Current: Boolean;
    /// <summary>Zeitpunkt des letzten Commits (UTC); 0 unbekannt.</summary>
    TipDate: TDateTime;
    /// <summary>SVN: letzte Revision des Branchs; Git: ''.</summary>
    Revision: string;
    /// <summary>SVN: Autor der letzten Revision; Git: ''.</summary>
    Author: string;
  end;

  /// <summary>Ergebnis eines Prozessaufrufs.</summary>
  TAtlasVcsRunResult = record
    Outcome: TAtlasVcsOutcome;
    ExitCode: Integer;
    /// <summary>stdout als Bytes; die Umsetzung kennt die Kodierung (Git und svn --xml: UTF-8).</summary>
    Output: TBytes;
    /// <summary>stderr, nur für die Fehlersuche; enthält Pfade und gehört deshalb nie ins Protokoll.</summary>
    ErrorText: string;
    /// <summary>Outcome ist Failed, weil stdout größer als die Grenze des Prozessläufers war; Output ist dann leer.
    /// </summary>
    OutputTooLarge: Boolean;
    /// <summary>Ergebnis mit AOutcome, AExitCode und stdout AOutput; ErrorText '', OutputTooLarge False.</summary>
    class function Make(AOutcome: TAtlasVcsOutcome; AExitCode: Integer; const AOutput: TBytes): TAtlasVcsRunResult;
      static;
  end;

  /// <summary>Ein Schritt beim Anlegen eines Branchs (#1288), gebaut von TAtlasVcsBranchPlan: Argumente für git
  /// bzw. svn ohne die festen Optionen der Umsetzung (Git: --no-optional-locks, -c core.quotepath=off …).</summary>
  TAtlasVcsBranchStep = record
    Arguments: TArray<string>;
    /// <summary>Spricht mit dem Server: läuft ohne Rückfrage nach Zugangsdaten, fehlende Anmeldung ergibt
    /// LoginNeeded (#1287).</summary>
    Remote: Boolean;
    /// <summary>Ändert das Repository auf dem Server (svn copy, git push); im Dialog markiert, wird bei einem
    /// späteren Fehler nicht zurückgenommen.</summary>
    ChangesServer: Boolean;
    /// <summary>Kann lange dauern (svn switch und checkout holen die ganze Arbeitskopie samt Externals): läuft mit
    /// LongTimeoutMs statt dem Zeitlimit eines Aufrufs (#1290).</summary>
    Long: Boolean;
    /// <summary>Datei, die RunStep vor dem Aufruf mit InputText (UTF-8 ohne BOM, Zeilenende LF) schreibt, z. B.
    /// für svn propset -F (#1291); '' ohne.</summary>
    InputFile: string;
    InputText: string;
    /// <summary>Zusatz für die Anzeige („Was passiert“), z. B. welche Externals umgeschrieben werden; '' ohne.
    /// </summary>
    Note: string;
    /// <summary>Schritt mit AArguments, der nicht lange dauert (Long False), ohne Eingabedatei und Zusatz.</summary>
    class function Make(const AArguments: TArray<string>; ARemote, AChangesServer: Boolean): TAtlasVcsBranchStep;
      overload; static;
    /// <summary>Schritt mit AArguments; ALong wählt das lange Zeitlimit. Ohne Eingabedatei und Zusatz.</summary>
    class function Make(const AArguments: TArray<string>; ARemote, AChangesServer,
      ALong: Boolean): TAtlasVcsBranchStep; overload; static;
    /// <summary>Zeitlimit des Schritts bei ADefaultMs je Aufruf: mit Long mindestens cLongTimeoutMs.</summary>
    function TimeoutMs(ADefaultMs: Cardinal): Cardinal;
  public const
    /// <summary>Zeitlimit für Schritte mit Long (10 Minuten).</summary>
    cLongTimeoutMs = 600000;
  end;

  /// <summary>Startet git bzw. svn unsichtbar (ohne Konsolenfenster) und wartet höchstens ATimeoutMs.</summary>
  IAtlasVcsRunner = interface
    ['{6B3C8E1D-2F47-4A9B-B0C5-8D1E7A2F9C34}']
    /// <summary>AExecutable: vollständiger Pfad des Programms. AWorkingDir: Arbeitsverzeichnis des Prozesses.
    /// Outcome ist Ok, sobald der Prozess gelaufen ist, auch bei Exit-Code ungleich 0.</summary>
    function Run(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  /// <summary>Zusatz eines Prozessläufers für Programme, die Bytes statt Zeichen vergleichen sollen: git log -G in
  /// Dateien, deren Kodierung nicht zur Umgebung passt.</summary>
  IAtlasVcsBytesRunner = interface
    ['{0D5B7C92-4E16-4B8F-A3D7-6C29E1F0B854}']
    /// <summary>Wie IAtlasVcsRunner.Run, der Prozess läuft mit LC_ALL=C.</summary>
    function RunBytes(const AExecutable: string; const AArguments: TArray<string>; const AWorkingDir: string;
      ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  /// <summary>Prozessläufer, der dem Programm eine Eingabe mitgibt (git cat-file --batch). Die Läufer für Windows und
  /// Linux bieten das zusätzlich zu IAtlasVcsRunner (Supports).</summary>
  IAtlasVcsInputRunner = interface
    ['{2D9B5F60-7C14-4E8A-A3D1-6F0B94C2E857}']
    /// <summary>Wie IAtlasVcsRunner.Run; das Programm liest AInput von stdin, danach folgt das Dateiende. nil: keine
    /// Eingabe.</summary>
    function RunWithInput(const AExecutable: string; const AArguments: TArray<string>; const AInput: TBytes;
      const AWorkingDir: string; ATimeoutMs: Cardinal): TAtlasVcsRunResult;
  end;

  /// <summary>Gemeinsame Schnittstelle für Git, SVN und „keine Versionsverwaltung“ (#571). Jede Methode
  /// außer Kind, WorkingCopy und ChangeMarker startet einen Prozess: nur aus einem Hintergrund-Thread
  /// aufrufen. Implementierungen sind zustandslos und dürfen aus mehreren Threads benutzt werden.</summary>
  IAtlasVersionControl = interface
    /// <summary>Art der Umsetzung: Git, Svn oder None (leere Umsetzung). Startet keinen Prozess.</summary>
    ['{9A2E4C61-7D3B-4F58-8E19-C4B6A0D2F713}']
    function Kind: TAtlasVcsKind;
    /// <summary>Arbeitskopie mit Wurzelordner und Art.</summary>
    function WorkingCopy: TAtlasVcsWorkingCopy;
    /// <summary>Aktueller Branch bzw. SVN-Pfad und Revision bzw. Commit.</summary>
    function Head(out AHead: TAtlasVcsHead): TAtlasVcsOutcome;
    /// <summary>Geänderte und neue Dateien gegenüber dem Stand im Repository (Git: HEAD samt Index, SVN: BASE),
    /// unversionierte eingeschlossen, ignorierte nicht.</summary>
    function Changes(out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <summary>Inhalt von AFileName (vollständiger Pfad) in ARevision als Bytes, für Vergleiche.
    /// ARevision '' = Stand im Repository (Git HEAD, SVN BASE).</summary>
    function FileAt(const AFileName, ARevision: string; out AContent: TBytes): TAtlasVcsOutcome;
    /// <summary>Herkunft jeder Zeile von AFileName im Arbeitsverzeichnis (blame), Zeile für Zeile.</summary>
    function Blame(const AFileName: string; out ALines: TArray<TAtlasVcsBlameLine>): TAtlasVcsOutcome;
    /// <summary>Billige Marke aus Dateizeitstempeln der Verwaltungsdaten (ohne Prozess); ändert sie sich, kann
    /// sich Branch oder Revision geändert haben. '' ohne Arbeitskopie.</summary>
    function ChangeMarker: string;
  end;

  /// <summary>Was noch nicht auf dem Server liegt (#762). Git, SVN und die leere Umsetzung bieten diese
  /// Schnittstelle zusätzlich zu IAtlasVersionControl (Supports). SVN kennt weder lokale Commits noch Stashes:
  /// Branches, Stashes, Remotes und Outgoing liefern dort Ok mit leerer Liste, ChangesIn und Push Failed. Jede
  /// Methode startet einen Prozess: nur aus einem Hintergrund-Thread aufrufen. Keine Abfrage spricht mit dem
  /// Server (kein fetch); Vorsprung und Rückstand gelten seit dem letzten Abruf.</summary>
  IAtlasVcsLocalWork = interface
    ['{3F1C7B52-8E4A-4D19-A6E0-5B2D9C8F7A61}']
    /// <summary>Lokale Branches mit verfolgtem Branch und Vorsprung.</summary>
    function Branches(out ABranches: TArray<TAtlasVcsBranch>): TAtlasVcsOutcome;
    /// <summary>Stashes, neuester zuerst.</summary>
    function Stashes(out AStashes: TArray<TAtlasVcsStash>): TAtlasVcsOutcome;
    /// <summary>Namen der Remotes, z. B. "origin".</summary>
    function Remotes(out ANames: TArray<string>): TAtlasVcsOutcome;
    /// <summary>Commits von ABranch, die nicht in AUpstream liegen ('' = auf keinem Remote), neueste zuerst,
    /// höchstens AMax.</summary>
    function Outgoing(const ABranch, AUpstream: string; AMax: Integer;
      out ACommits: TArray<TAtlasVcsCommit>): TAtlasVcsOutcome;
    /// <summary>Dateien, die ARevision (Commit oder Stash) gegenüber ihrem ersten Vorgänger ändert.</summary>
    function ChangesIn(const ARevision: string; out AChanges: TArray<TAtlasVcsChange>): TAtlasVcsOutcome;
    /// <summary>Pusht ABranch nach ARemote auf ARemoteRef (z. B. "refs/heads/main"); ASetUpstream trägt ihn als
    /// verfolgten Branch ein. Spricht mit dem Server; nur nach Bestätigung durch den Benutzer.</summary>
    function Push(const ABranch, ARemote, ARemoteRef: string; ASetUpstream: Boolean): TAtlasVcsOutcome;
  end;

  /// <summary>Eingehende Commits (#755). Git, SVN und die leere Umsetzung bieten diese Schnittstelle
  /// zusätzlich zu IAtlasVersionControl (Supports). Resolve und Incoming lesen nur das lokale Repository (Git:
  /// den Stand der Remote-Branches seit dem letzten Abruf); nur Fetch spricht mit dem Server. SVN hält keinen
  /// lokalen Stand des Servers: Resolve liefert dort '', Incoming eine leere Liste und Fetch tut nichts (alle
  /// Ok ohne Prozess). Jede Methode der Git-Umsetzung startet einen Prozess: nur aus einem Hintergrund-Thread
  /// aufrufen.</summary>
  IAtlasVcsIncoming = interface
    ['{5D8B2E47-1C9A-4F63-B7D0-2E6A4C9F1B83}']
    /// <summary>Commit zu ARef (z. B. "origin/main", "HEAD" oder ein Hash); Failed, wenn es ihn nicht gibt.
    /// </summary>
    function Resolve(const ARef: string; out ARevision: string): TAtlasVcsOutcome;
    /// <summary>Commits von AUpstream, die in keinem Stand aus AExclude liegen (leere Einträge zählen nicht),
    /// neueste zuerst, höchstens AMax, mit Autor und geänderten Dateien.</summary>
    function Incoming(const AUpstream: string; const AExclude: TArray<string>; AMax: Integer;
      out ACommits: TArray<TAtlasVcsIncomingCommit>): TAtlasVcsOutcome;
    /// <summary>Remote-Branches von ARemote abrufen ('' = Remote des aktuellen Branchs bzw. origin), ohne
    /// Rückfrage nach Zugangsdaten. Spricht mit dem Server.</summary>
    function Fetch(const ARemote: string): TAtlasVcsOutcome;
  end;

  /// <summary>Arbeitskopie auf den Stand des Servers bringen (#764). Git: wie pull --ff-only ohne Rückfrage nach
  /// Zugangsdaten (kein Merge, kein Rebase; weicht der Branch ab, Failed); SVN: update. Das Zeitlimit des Aufrufers
  /// gilt nur für das Abrufen von Git; Schreiben und svn update haben das lange. Die leere Umsetzung
  /// liefert ihr Outcome. Ob lokale Änderungen das Holen sperren, entscheidet der Aufrufer vorher. Spricht mit
  /// dem Server und startet einen Prozess: nur aus einem Hintergrund-Thread aufrufen, mit Zeitlimit.</summary>
  IAtlasVcsUpdate = interface
    /// <summary>Holt den Stand des Servers (Git wie pull --ff-only, SVN update); Outcome der leeren Umsetzung ohne
    /// Arbeitskopie.</summary>
    ['{8AFD73A9-6F83-48FE-B1B8-4B4D0E96D7E8}']
    function Pull: TAtlasVcsOutcome;
  end;

  /// <summary>Branch für ein Issue anlegen und dorthin wechseln (#765, #1288). Git: lokaler Branch von einer
  /// Basis (checkout -b, ohne verfolgten Branch); SVN: Kopie im Repository (svn copy ^/&lt;Basis&gt;
  /// ^/branches/&lt;Name&gt; --parents) und Umstellen der Arbeitskopie (svn switch). Die Schritte baut
  /// TAtlasVcsBranchPlan, RunStep führt sie aus. Die leere Umsetzung liefert ihr Outcome. Ob lokale Änderungen
  /// vorher eine Rückfrage brauchen, entscheidet der Aufrufer. Jede Methode der Git- und SVN-Umsetzung startet
  /// einen Prozess (SVN spricht dabei mit dem Server): nur aus einem Hintergrund-Thread aufrufen, mit Zeitlimit.
  /// Namen mit Leer- oder Steuerzeichen, „..“ oder „-“ am Anfang lehnen alle mit Failed ab.</summary>
  IAtlasVcsBranching = interface
    ['{7E31B5C2-94D8-4A6F-8C27-D15E9F0A3B46}']
    /// <summary>Git: lokaler Branch refs/heads/&lt;AName&gt; existiert. SVN: ^/branches/&lt;AName&gt; existiert
    /// (fehlt er oder antwortet der Server mit einem Fehler, gilt er als nicht vorhanden).</summary>
    function BranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <summary>Wie oben; SVN sucht am Ort aus AOptions (#1290, {projektwurzel} aus dem Pfad der Arbeitskopie).
    /// Lässt sich der Ort nicht auflösen (kein erkennbares Layout), Failed. Git und die leere Umsetzung
    /// ignorieren AOptions.</summary>
    function BranchExists(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AExists: Boolean): TAtlasVcsOutcome; overload;
    /// <summary>Git: Remote-Branch refs/remotes/origin/&lt;AName&gt; existiert im lokalen Stand (ohne fetch).
    /// SVN kennt keine Remote-Branches: Ok mit False.</summary>
    function RemoteBranchExists(const AName: string; out AExists: Boolean): TAtlasVcsOutcome;
    /// <summary>SVN: aktuelle Revision des Repositorys für ^/&lt;APath&gt; (svn info --show-item revision, mit dem
    /// Server). Git: Ok mit ''.</summary>
    function ServerRevision(const APath: string; out ARevision: string): TAtlasVcsOutcome;
    /// <summary>SVN: die Arbeitskopie hat svn:externals (propget -R, ohne Server). Git: Ok mit False.</summary>
    function HasExternals(out AHas: Boolean): TAtlasVcsOutcome;
    /// <summary>SVN: voller Pfad der Arbeitskopie im Repository ohne "^/", z. B. "Kasse/trunk" (info --show-item
    /// relative-url, ohne Server; Head.Branch kürzt auf "trunk"). Git: Ok mit ''.</summary>
    function RepositoryPath(out APath: string): TAtlasVcsOutcome;
    /// <summary>Einen Schritt aus TAtlasVcsBranchPlan ausführen (#1288); Remote: ohne Rückfrage, LoginNeeded bei
    /// fehlender Anmeldung. Ohne Argumente Failed.</summary>
    function RunStep(const AStep: TAtlasVcsBranchStep): TAtlasVcsOutcome;
    /// <summary>Zu einem vorhandenen Branch wechseln (Git checkout, SVN switch ^/branches/&lt;AName&gt;).</summary>
    function SwitchBranch(const AName: string): TAtlasVcsOutcome; overload;
    /// <summary>Wie oben; SVN schaltet auf den Ort aus AOptions um (#1290). Git und die leere Umsetzung
    /// ignorieren AOptions.</summary>
    function SwitchBranch(const AName: string; const AOptions: TAtlasVcsSvnBranchOptions): TAtlasVcsOutcome;
      overload;
    /// <summary>Git: Ordner der Hooks (beachtet core.hooksPath) und Verwaltungsordner dieser Arbeitskopie
    /// (bei Worktrees der eigene), beide vollständig. SVN kennt keine Hooks auf dem Rechner: Ok mit ''. Die leere
    /// Umsetzung liefert ihr Outcome mit ''.</summary>
    function HookFolders(out AHooks, AGitDir: string): TAtlasVcsOutcome;
  end;

  /// <summary>Was nur SVN kennt (#1290); nur die SVN-Umsetzung bietet diese Schnittstelle (Supports). Jede
  /// Methode startet einen Prozess: nur aus einem Hintergrund-Thread aufrufen.</summary>
  IAtlasVcsSvnWorkingCopy = interface
    ['{C4E7A1D9-3B62-4F85-9A0E-6D21F8B57C34}']
    /// <summary>Ausgabe von svnversion für die Wurzel (z. B. "48213", "48190:48213M"); ohne Server. Liegt
    /// svnversion nicht neben svn, ToolMissing.</summary>
    function WorkingRevisions(out AText: string): TAtlasVcsOutcome; overload;
    /// <summary>Wie oben für AFolder relativ zur Wurzel (z. B. ein External, #1291).</summary>
    function WorkingRevisions(const AFolder: string; out AText: string): TAtlasVcsOutcome; overload;
    /// <summary>Ausgabe von svn propget svn:externals --xml -R . (#1291, ohne Server).</summary>
    function ExternalsXml(out AText: string): TAtlasVcsOutcome;
    /// <summary>URL der Wurzel des Repositorys (info --show-item repos-root-url ., ohne Server).</summary>
    function RepositoryRoot(out AUrl: string): TAtlasVcsOutcome;
    /// <summary>Version von svn ("1.14.3", svn --version --quiet).</summary>
    function ToolVersion(out AVersion: string): TAtlasVcsOutcome;
  end;

  /// <summary>Dateien in gelöschten Ordnern (#2587), nur SVN: svn status nennt einen gelöschten Ordner nur als Ganzes.
  /// Ohne Server; startet einen Prozess je 100 Pfade.</summary>
  IAtlasVcsSvnDeletedPaths = interface
    ['{8D41B6F7-2E95-4C0A-B3D8-71A5E90C46BF}']
    /// <summary>Gelöschte Pfade in und unter APaths: jede Datei und jeder Ordner für sich, vollständig, auch die Pfade
    /// aus APaths selbst.</summary>
    function DeletedPaths(const APaths: TArray<string>; out ADeleted: TArray<string>): TAtlasVcsOutcome;
  end;

  /// <summary>Sperre der Arbeitskopie (#513), nur SVN: Solange svn sie ändert (switch, update), ist sie gesperrt. Der
  /// neue Branch steht dann schon in den Verwaltungsdaten, die Dateien kommen erst noch. Ohne Server; startet einen
  /// Prozess: nur aus einem Hintergrund-Thread aufrufen.</summary>
  IAtlasVcsSvnLock = interface
    ['{E2B70C5D-4A91-4D3E-8F16-7C0B95D8A2F4}']
    /// <summary>Ist die Wurzel gesperrt? Auch eine liegengebliebene Sperre (svn cleanup nötig) zählt.</summary>
    function Locked(out ALocked: Boolean): TAtlasVcsOutcome;
  end;

  /// <summary>Externals im Alltag (#1292), nur SVN. StatusXml und SetExternals ohne Server; Update und
  /// CommitsSince sprechen mit dem Server: nur aus einem Hintergrund-Thread, mit Zeitlimit.</summary>
  IAtlasVcsSvnExternals = interface
    ['{5B8E2F14-7C3A-4D96-A1E0-9F6B2C8D4E71}']
    /// <summary>Ausgabe von svn status --xml . samt Externals (je External ein eigener target-Abschnitt).
    /// </summary>
    function StatusXml(out AText: string): TAtlasVcsOutcome;
    /// <summary>svn update der Wurzel; AIgnoreExternals mit --ignore-externals (nur diese Arbeitskopie).</summary>
    function Update(AIgnoreExternals: Boolean): TAtlasVcsOutcome;
    /// <summary>Commits auf ^/APath nach ARevision bis HEAD (svn log -q --xml -r HEAD:ARevision).</summary>
    function CommitsSince(const APath, ARevision: string; out ACount: Integer): TAtlasVcsOutcome;
    /// <summary>svn:externals des Ordners AOwner (relativ zur Wurzel, '' = Wurzel) auf AText setzen: nur in
    /// der Arbeitskopie (propset -F), der Commit bleibt beim Nutzer.</summary>
    function SetExternals(const AOwner, AText: string): TAtlasVcsOutcome;
  end;

  /// <summary>Git-Submodule (#1292): Ausgabe von git submodule status --recursive (ohne Server).</summary>
  IAtlasVcsSubmodules = interface
    /// <summary>Ausgabe von git submodule status --recursive als Text in AText; '' bei einem Fehler.</summary>
    ['{2D6A9C47-E1B8-4F35-8C0D-7A4E5B3F9162}']
    function SubmoduleStatus(out AText: string): TAtlasVcsOutcome;
  end;

  /// <summary>Tags am aktuellen Stand (#2642): der Release-Wächter liest daraus die Version, die ein Release-Build
  /// tragen soll (build.releaseVersionSource = tag). Git bietet diese Schnittstelle zusätzlich zu IAtlasVersionControl
  /// (Supports); SVN legt Tags als Pfad an (tags/2.2.1, Pfad der Arbeitskopie) und die leere Umsetzung kennt keine.
  /// Die Git-Umsetzung startet einen Prozess: nur mit Zeitlimit aufrufen.</summary>
  IAtlasVcsTags = interface
    ['{7B960234-FE28-42D8-A55C-2E2DFA4A9C10}']
    /// <summary>Tags, die auf den aktuellen Commit zeigen, höchste Version zuerst (git tag --points-at HEAD
    /// --sort=-version:refname); leere Liste ohne Tag.</summary>
    function TagsAtHead(out ATags: TArray<string>): TAtlasVcsOutcome;
  end;

  /// <summary>Merge-Konflikte abschließen (#1892). Git und SVN bieten diese Schnittstelle zusätzlich zu
  /// IAtlasVersionControl (Supports), die leere Umsetzung nicht. Welche Dateien in Konflikt stehen, sagt
  /// IAtlasVersionControl.Changes (TAtlasVcsChangeKind.Conflicted). MarkResolved startet einen Prozess ohne Netz:
  /// nur aus einem Hintergrund-Thread aufrufen, mit Zeitlimit.</summary>
  IAtlasVcsConflicts = interface
    ['{A6C1F0D8-52B7-4E39-9D14-7E83B5F2C06A}']
    /// <summary>Markiert AFileName (vollständiger Pfad) mit dem Inhalt der Arbeitskopie als gelöst (Git: add, SVN:
    /// resolve --accept working, das auch .mine und .rNNN entfernt). Ändert die Datei nicht; Failed außerhalb der
    /// Arbeitskopie.</summary>
    function MarkResolved(const AFileName: string): TAtlasVcsOutcome;
    /// <summary>Marke aus den Verwaltungsdateien, ohne Prozess: ändert sich, sobald Konflikte entstehen, gelöst oder
    /// mit dem Merge verworfen werden. IAtlasVersionControl.ChangeMarker tut das bei Git nicht: HEAD und die Branches
    /// bleiben dabei stehen.</summary>
    function ConflictMarker: string;
  end;

  /// <summary>Was die Versionsverwaltung ignoriert (#2303): Der Bau-Zwilling baut aus einer Kopie des Arbeitsstands
  /// und lässt dabei Ausgaben und andere ignorierte Dateien weg. Git und SVN bieten diese Schnittstelle zusätzlich zu
  /// IAtlasVersionControl (Supports); ohne Versionsverwaltung ist nichts ignoriert. Startet einen Prozess: nur aus
  /// einem Hintergrund-Thread aufrufen.</summary>
  IAtlasVcsIgnored = interface
    ['{84F5DC41-745A-449A-8251-EE3307D4F1D2}']
    /// <summary>Ignorierte Dateien und Ordner relativ zur Wurzel, mit "/" und ohne Trenner am Ende; ein ganz
    /// ignorierter Ordner steht nur selbst da, nicht sein Inhalt.</summary>
    function IgnoredPaths(out APaths: TArray<string>): TAtlasVcsOutcome;
  end;

  /// <summary>Herkunft von Zeilen über Commits (#1275). Git, SVN und die leere Umsetzung bieten diese Schnittstelle
  /// zusätzlich zu IAtlasVersionControl (Supports). Jede Methode der Git- und SVN-Umsetzung startet einen Prozess
  /// (SVN spricht dabei mit dem Server): nur aus einem Hintergrund-Thread aufrufen. Die leere Umsetzung liefert
  /// ihr Outcome mit leerer Liste.</summary>
  IAtlasVcsLineHistory = interface
    ['{4E7A2C95-3B18-4D6F-A0E2-91C5B8D47F36}']
    /// <summary>Ganze Nachrichten zu ARevisions (Git: Commits aus blame, SVN: Revisionsnummern) der Datei AFileName,
    /// in der Reihenfolge von git bzw. svn; unbekannte fehlen. Revisionen, die als Option gelesen würden, lehnen
    /// beide mit Failed ab. Leere Liste: Ok ohne Prozess.</summary>
    function Messages(const AFileName: string; const ARevisions: TArray<string>;
      out AMessages: TArray<TAtlasVcsRevisionMessage>): TAtlasVcsOutcome;
    /// <summary>Commits, die die Zeilen AFirstLine bis ALastLine (1-basiert, im Stand Git HEAD bzw. SVN BASE) von
    /// AFileName geändert haben, neueste zuerst. AMaxRevisions begrenzt bei Git die Commits des Bereichs, bei SVN
    /// die durchsuchten Revisionen der Datei.</summary>
    function LineHistory(const AFileName: string; AFirstLine, ALastLine, AMaxRevisions: Integer;
      out ACommits: TArray<TAtlasVcsLineCommit>): TAtlasVcsOutcome;
  end;

  /// <summary>Ursprung einer Zeile hinter einem Merge (#2588).</summary>
  TAtlasVcsLineOrigin = record
    /// <summary>Revision, die die Zeile im Branch geändert hat (SVN mit Merge-Verfolgung); '' = blame nennt sie schon
    /// selbst.</summary>
    Revision: string;
    /// <summary>Autor von Revision.</summary>
    Author: string;
    /// <summary>Zeitpunkt von Revision in UTC.</summary>
    Date: TDateTime;
    /// <summary>Ganze Nachricht von Revision; '' ohne Antwort des Servers.</summary>
    Message: string;
    /// <summary>Pfad der Datei im Repository in Revision ("/branches/x/src/A.pas"); Git ''.</summary>
    Path: string;
    /// <summary>Merge, mit dem die Zeile in den aktuellen Branch kam (Git: Commit, SVN: Revision); '' ohne.</summary>
    Merge: string;
  end;

  /// <summary>Ursprung einer Zeile hinter einem Merge (#2588); Git und SVN bieten diese Schnittstelle zusätzlich zu
  /// IAtlasVersionControl (Supports). Startet Prozesse, SVN spricht mit dem Server: nur im Hintergrund und nur auf
  /// Anforderung (hinter einem Merge sind es mehrere Aufrufe).</summary>
  IAtlasVcsLineOrigin = interface
    ['{2D5F8B61-7C3E-4A90-B1D4-6E8F2C9A7053}']
    /// <summary>Ursprung der Zeile ALine (1-basiert, im Stand Git HEAD bzw. SVN BASE) von AFileName, für die blame
    /// ARevision nennt. Ohne Merge Ok mit leerem AOrigin.</summary>
    function LineOrigin(const AFileName: string; ALine: Integer; const ARevision: string;
      out AOrigin: TAtlasVcsLineOrigin): TAtlasVcsOutcome;
  end;

  /// <summary>Entwicklung zu einem Issue (#1269): Commits mit der Kennung, Branches, Abstand zur Basis und Inhalt
  /// einer Datei in einem Commit. Git, SVN und die leere Umsetzung bieten diese Schnittstelle zusätzlich zu
  /// IAtlasVersionControl (Supports). Git liest nur das lokale Repository (auch die Remote-Branches seit dem letzten
  /// Abruf); SVN spricht für Log, Liste und Inhalt mit dem Server. Jede Methode der Git- und SVN-Umsetzung startet
  /// einen Prozess: nur aus einem Hintergrund-Thread aufrufen, mit Zeitlimit.</summary>
  IAtlasVcsHistory = interface
    ['{B1D7E0A4-6C52-4F39-8E1B-3A95D4C7F260}']
    /// <summary>Commits, deren Nachricht AText enthält (ohne Groß-/Kleinschreibung, kein Muster), über alle Branches,
    /// neueste zuerst, höchstens AMax, mit Autor, ganzer Nachricht und Dateien. Die Suche ist grob: ob die Kennung
    /// als ganzes Wort vorkommt, prüft der Aufrufer.</summary>
    function SearchLog(const AText: string; AMax: Integer; out AEntries: TArray<TAtlasVcsLogEntry>): TAtlasVcsOutcome;
    /// <summary>Git: lokale und entfernte Branches (ohne "origin/HEAD"), AOptions ohne Wirkung. SVN: Ordner am Ort
    /// aus AOptions (vcs.branch.svn.location); Failed, wenn das Muster keinen eigenen Ordner nennt.</summary>
    function AllBranches(const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranches: TArray<TAtlasVcsRef>): TAtlasVcsOutcome;
    /// <summary>Commits von ABranch, die nicht in ABase liegen (AAhead), und umgekehrt (ABehind); Namen wie in
    /// TAtlasVcsRef.Name, -1 ohne Ergebnis. SVN: noch nicht übernommene Revisionen (svn mergeinfo) zwischen dem
    /// Branch am Ort aus AOptions und dem Hauptbranch ABase ('' = trunk); ohne Merge-Verfolgung übernommene zählen
    /// weiter als voraus. Git: AOptions ohne Wirkung.</summary>
    function Distance(const ABranch, ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      out AAhead, ABehind: Integer): TAtlasVcsOutcome;
    /// <summary>Inhalt von AFile in ARevision (ABefore = False) bzw. im Stand davor (Git erster Vorgänger, SVN
    /// Revision − 1). Neue Dateien sind davor, gelöschte danach leer (Ok mit leerem Inhalt).</summary>
    function ContentOf(const ARevision: string; const AFile: TAtlasVcsLogFile; ABefore: Boolean;
      out AContent: TBytes): TAtlasVcsOutcome;
  end;

  /// <summary>Fehler beim Lesen einer Ausgabe; die Umsetzungen machen daraus Outcome Failed.</summary>
  EAtlasVcsParse = class(Exception);

/// <summary>Name für Meldungen: "Git", "SVN" oder "".</summary>
function AtlasVcsKindName(AKind: TAtlasVcsKind): string;
/// <summary>Name des Ergebnisses für Protokoll und Meldungen, z. B. "TimedOut".</summary>
function AtlasVcsOutcomeName(AOutcome: TAtlasVcsOutcome): string;
/// <summary>vcs.provider aus dem Text der Einstellung (auch in Anführungszeichen); unbekannt oder leer =
/// Auto.</summary>
function AtlasVcsProviderOf(const AText: string): TAtlasVcsProvider;
/// <summary>Text der Einstellung: "auto", "git", "svn" oder "off".</summary>
function AtlasVcsProviderText(AProvider: TAtlasVcsProvider): string;
/// <summary>vcs.branch.svn.source (#1290): "workingCopy" = WorkingCopy, sonst Head.</summary>
function AtlasVcsSvnSourceOf(const AText: string): TAtlasVcsSvnSource;
/// <summary>vcs.branch.svn.after (#1290): "checkout", "none", sonst Switch.</summary>
function AtlasVcsSvnAfterOf(const AText: string): TAtlasVcsSvnAfter;
/// <summary>vcs.externals.onBranch bzw. onBranch einer Regel (#1291): "keep", "ask", "branch", sonst Pin.</summary>
function AtlasVcsExternalActionOf(const AText: string): TAtlasVcsExternalAction;
/// <summary>Text der Einstellung: "ask", "pin", "keep" bzw. "branch".</summary>
function AtlasVcsExternalActionText(AAction: TAtlasVcsExternalAction): string;
/// <summary>vcs.externals.suggestBranch (#1291): "never", "always", sonst Modified.</summary>
function AtlasVcsExternalSuggestOf(const AText: string): TAtlasVcsExternalSuggest;

/// <summary>vcs.externals.update: "without", "ask", sonst WithExternals.</summary>
function AtlasVcsExternalsUpdateOf(const AText: string): TAtlasVcsExternalsUpdate;

type
{$SCOPEDENUMS ON}
  /// <summary>Zugang zum Server. Unknown: nicht geprüft. Reachable: Antwort mit gültiger Anmeldung.
  /// LoginNeeded: Server verlangt Zugangsdaten, die fehlen oder abgelehnt werden. Unreachable: DNS, Verbindung
  /// oder Zeitgrenze. NoServer: kein Remote bzw. keine Repository-Wurzel. ToolMissing: git bzw. svn fehlt.
  /// Failed: anderer Fehler.</summary>
  TAtlasVcsServerState = (Unknown, Reachable, LoginNeeded, Unreachable, NoServer, ToolMissing, Failed);
{$SCOPEDENUMS OFF}

{$SCOPEDENUMS ON}
  /// <summary>Fundort von git bzw. svn (#1285). None: nicht gefunden. Configured: eigener Pfad aus den
  /// Einstellungen. Path: aus PATH. KnownDir: aus einem üblichen Installationsordner. ConfiguredMissing: eigener
  /// Pfad gesetzt, die Datei fehlt dort.</summary>
  TAtlasVcsToolSource = (None, Configured, Path, KnownDir, ConfiguredMissing);
{$SCOPEDENUMS OFF}

  /// <summary>Gefundenes Programm mit Fundort (#1285).</summary>
  TAtlasVcsToolLocation = record
    /// <summary>Vollständiger Pfad; '' wenn nicht gefunden.</summary>
    Executable: string;
    Source: TAtlasVcsToolSource;
    /// <summary>Eigener Pfad aus den Einstellungen, wie eingetragen; '' ohne.</summary>
    Configured: string;
    /// <summary>Nicht gefunden: kein Pfad, Source None, kein eigener Pfad.</summary>
    class function Empty: TAtlasVcsToolLocation; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Found: Programm antwortet mit Version. Missing: nicht gefunden (oder eigener Pfad fehlt).
  /// StartFailed: Exit-Code ungleich 0 oder Start misslungen. NoAnswer: Zeitgrenze überschritten.
  /// NotRecognized: Exit-Code 0, aber keine Versionsangabe von git bzw. svn.</summary>
  TAtlasVcsToolState = (Found, Missing, StartFailed, NoAnswer, NotRecognized);
{$SCOPEDENUMS OFF}

  /// <summary>Ergebnis einer Prüfung.</summary>
  TAtlasVcsToolCheck = record
    Kind: TAtlasVcsKind;
    State: TAtlasVcsToolState;
    /// <summary>Versionsangabe, z. B. "git version 2.47.1" bzw. "svn 1.14.3"; '' ohne.</summary>
    Version: string;
    /// <summary>Exit-Code bei StartFailed; -1, wenn der Prozess nicht lief.</summary>
    ExitCode: Integer;
    Location: TAtlasVcsToolLocation;
  end;

  /// <summary>Ergebnis der Prüfung einer Arbeitskopie.</summary>
  TAtlasVcsServerCheck = record
    Kind: TAtlasVcsKind;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Git: Remote des verfolgten Branchs (sonst origin bzw. das erste); SVN: ''.</summary>
    Remote: string;
    /// <summary>Git: Adresse des Remotes; SVN: Repository-Wurzel. Ohne Benutzer und Kennwort.</summary>
    Url: string;
    State: TAtlasVcsServerState;
    /// <summary>Zeitpunkt der Prüfung (Ortszeit); 0 = nie geprüft.</summary>
    CheckedAt: TDateTime;
    /// <summary>Nie geprüft: Kind None, Zustand Unknown, CheckedAt 0.</summary>
    class function Empty: TAtlasVcsServerCheck; static;
    /// <summary>„Anmelden …“ ist möglich: Anmeldung nötig und ein Server bekannt.</summary>
    function CanLogin: Boolean;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wovon der neue Branch abzweigt.</summary>
  TAtlasVcsBranchBaseKind = (
    /// <summary>Git: origin/&lt;Hauptbranch&gt; im Stand des letzten Abrufs.</summary>
    RemoteMain,
    /// <summary>Git: lokaler Hauptbranch.</summary>
    LocalMain,
    /// <summary>Git: aktueller Branch (losgelöst: HEAD).</summary>
    Current,
    /// <summary>SVN: Hauptbranch @ HEAD.</summary>
    Head,
    /// <summary>SVN: Pfad der Arbeitskopie @ ihrer Revision.</summary>
    WorkingCopy);
  /// <summary>vcs.branch.git.base (#1289): Vorgabe der Basis unter Git.</summary>
  TAtlasVcsGitBaseOption = (
    /// <summary>Stand auf dem Server: vorher fetch, dann &lt;Remote&gt;/&lt;Hauptbranch&gt;.</summary>
    Remote,
    /// <summary>Lokaler Hauptbranch, sonst origin/&lt;Hauptbranch&gt; (Verhalten vor #1289).</summary>
    Local,
    /// <summary>Aktueller Branch (losgelöst: HEAD).</summary>
    Current);

  /// <summary>vcs.branch.git.uncommitted (#1289): offene Änderungen beim Umschalten.</summary>
  TAtlasVcsGitUncommitted = (
    /// <summary>Wandern mit (checkout -b, Verhalten vor #1289).</summary>
    Carry,
    /// <summary>Vorher beiseitelegen (stash push --include-untracked); der Stash bleibt liegen.</summary>
    Stash,
    /// <summary>Nachfragen: mitnehmen, beiseitelegen oder abbrechen.</summary>
    Ask);
{$SCOPEDENUMS OFF}

  /// <summary>Git-Vorgaben für „Branch anlegen“ (#1289) aus vcs.branch.git.*; der Dialog zeigt sie vorbelegt.
  /// </summary>
  TAtlasVcsGitBranchOptions = record
  public const
    cDefaultWorktreeFolder = '..\{repo}-{kennung}';
  public
    Base: TAtlasVcsGitBaseOption;
    /// <summary>vcs.branch.git.push = now: nach dem Anlegen pushen und verfolgen.</summary>
    PushNow: Boolean;
    Uncommitted: TAtlasVcsGitUncommitted;
    /// <summary>vcs.branch.git.worktree: Branch in eigenem Ordner (git worktree add).</summary>
    Worktree: Boolean;
    /// <summary>vcs.branch.git.worktreeFolder mit {repo}, {name}, {kennung}; relativ zur Wurzel der
    /// Arbeitskopie.</summary>
    WorktreeFolder: string;
    /// <summary>Verhalten vor #1289: lokaler Hauptbranch, beim ersten Push, mitnehmen, kein worktree.</summary>
    class function Classic: TAtlasVcsGitBranchOptions; static;
    /// <summary>Aus den Werten der Einstellungen ("remote"/"local"/"current", "later"/"now",
    /// "carry"/"stash"/"ask"); Unbekanntes gilt als Vorgabe des Schemas (remote, later, carry), ein leerer
    /// Ordner als DefaultWorktreeFolder.</summary>
    class function FromSettings(const ABase, APush, AUncommitted: string; AWorktree: Boolean;
      const AWorktreeFolder: string): TAtlasVcsGitBranchOptions; static;
  end;

  /// <summary>Git- und SVN-Vorgaben zusammen (für „Beginnen“ ohne Dialog): je nach Art der Arbeitskopie gilt die
  /// eine oder die andere Gruppe.</summary>
  TAtlasVcsBranchOptions = record
    Git: TAtlasVcsGitBranchOptions;
    Svn: TAtlasVcsSvnBranchOptions;
    /// <summary>Vorgaben aus den Git-Optionen AGit und den SVN-Optionen ASvn.</summary>
    class function Make(const AGit: TAtlasVcsGitBranchOptions;
      const ASvn: TAtlasVcsSvnBranchOptions): TAtlasVcsBranchOptions; static;
  end;

  TAtlasVcsBranchBase = record
  public const
    /// <summary>Remote ohne eigene Angabe.</summary>
    cDefaultRemote = 'origin';
  public
    Kind: TAtlasVcsBranchBaseKind;
    /// <summary>Git: Branch ohne "origin/" ('' = losgelöster HEAD); SVN: Pfad im Repository wie "trunk".
    /// </summary>
    Name: string;
    /// <summary>SVN: Revision der Quelle; '' = HEAD beim Kopieren. Git ''.</summary>
    Revision: string;
    /// <summary>Git (#1289): Remote für Basis, Abruf und Push; '' = origin.</summary>
    Remote: string;
    /// <summary>Basis der Art AKind mit Name und Revision, Remote '' (= origin).</summary>
    class function Make(AKind: TAtlasVcsBranchBaseKind; const AName, ARevision: string): TAtlasVcsBranchBase;
      overload; static;
    /// <summary>Basis der Art AKind mit Name, Revision und Remote ARemote ('' = origin).</summary>
    class function Make(AKind: TAtlasVcsBranchBaseKind; const AName, ARevision,
      ARemote: string): TAtlasVcsBranchBase; overload; static;
    /// <summary>Remote oder origin.</summary>
    function RemoteName: string;
  end;

  /// <summary>Was Atlas vor dem Anlegen über die Arbeitskopie weiß.</summary>
  TAtlasVcsBranchFacts = record
    Kind: TAtlasVcsKind;
    /// <summary>Ergebnis von Inspect; ungleich Ok: keine Basen.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Git: aktueller Branch ('' = losgelöst); SVN: voller Pfad der Arbeitskopie im Repository wie
    /// "Kasse/trunk".</summary>
    Current: string;
    /// <summary>SVN: Revision der Arbeitskopie; Git ''.</summary>
    Revision: string;
    /// <summary>Hauptbranch: der erste der Kandidaten, den es gibt (Git lokal oder auf origin); SVN der erste
    /// Kandidat. '' = keiner.</summary>
    MainBranch: string;
    LocalMain: Boolean;
    RemoteMain: Boolean;
    /// <summary>SVN: Revision von ^/&lt;MainBranch&gt; auf dem Server (InspectServer); '' = unbekannt.</summary>
    HeadRevision: string;
    /// <summary>InspectServer ist gelaufen (mit ServerOutcome).</summary>
    ServerChecked: Boolean;
    ServerOutcome: TAtlasVcsOutcome;
    /// <summary>SVN: die Arbeitskopie hat svn:externals.</summary>
    Externals: Boolean;
    /// <summary>Wurzel der Arbeitskopie (AVcs.WorkingCopy.Root); '' ohne. Git (#1289): Bezug für den
    /// worktree-Ordner.</summary>
    Root: string;
    /// <summary>Git (#1289): Remote des lokalen Hauptbranchs (verfolgter Branch), sonst origin.</summary>
    Remote: string;
    /// <summary>Geänderte Dateien der Arbeitskopie (ohne unversionierte); setzt der Aufrufer, Inspect nicht.
    /// </summary>
    LocalChanges: Integer;
    /// <summary>SVN (#1290): Projektwurzel im Repository ohne "^/" ('' = Wurzel des Repositorys), gültig mit
    /// LayoutKnown; ohne erkennbares Layout (kein trunk, branches/&lt;x&gt;, tags/&lt;x&gt;) False.</summary>
    ProjectRoot: string;
    LayoutKnown: Boolean;
    /// <summary>SVN (#1290): Arbeitskopie hat mehrere Revisionen (svnversion mit ":"); Revision ist die höchste.
    /// </summary>
    MixedRevision: Boolean;
    /// <summary>SVN (#1291): Zeilen aus svn:externals mit Zustand, die Definitionen je Ordner (zum Umschreiben),
    /// die URL der Wurzel des Repositorys und die Version von svn ('' unbekannt).</summary>
    SvnExternals: TArray<TAtlasVcsSvnExternal>;
    SvnDefinitions: TArray<TAtlasVcsSvnExternalDefinition>;
    RepositoryRoot: string;
    SvnVersion: string;
    /// <summary>Leere Fakten: Kind None, Outcome NoWorkingCopy, nichts bekannt.</summary>
    class function Empty: TAtlasVcsBranchFacts; static;
    /// <summary>Werte vom Server noch nötig: SVN, bevor InspectServer gelaufen ist.</summary>
    function NeedsServer: Boolean;
  end;

  /// <summary>Was angelegt werden soll; im Dialog änderbar.</summary>
  TAtlasVcsBranchRequest = record
    Kind: TAtlasVcsKind;
    Name: string;
    Base: TAtlasVcsBranchBase;
    /// <summary>SVN: Nachricht für svn copy; '' = "Branch &lt;Name&gt;".</summary>
    Message: string;
    /// <summary>SVN (#1290): Ort des Branchs im Repository ohne "^/"; Make setzt "branches/&lt;Name&gt;" (wie vor
    /// #1290), ApplySvn den Ort aus den Optionen. '' = kein Ort, keine Schritte.</summary>
    Location: string;
    /// <summary>SVN (#1290): was nach der Kopie passiert; Make setzt Switch.</summary>
    After: TAtlasVcsSvnAfter;
    /// <summary>SVN (#1290): vollständiger Ordner für After = Checkout; sonst ''.</summary>
    CheckoutFolder: string;
    /// <summary>SVN (#1291): Externals aus den Fakten, je External die Wahl und bei Branch der Ort des Packages
    /// (ohne "^/"); dazu Definitionen, Wurzel des Repositorys und Version von svn aus den Fakten. Make setzt
    /// alles leer (Externals unverändert wie vor #1291).</summary>
    Externals: TArray<TAtlasVcsSvnExternal>;
    ExternalActions: TArray<TAtlasVcsExternalAction>;
    ExternalLocations: TArray<string>;
    Definitions: TArray<TAtlasVcsSvnExternalDefinition>;
    RepositoryRoot: string;
    SvnVersion: string;
    /// <summary>SVN (#1291): Arbeitsordner für das Umschreiben der Externals ('' = keiner nötig bzw. keiner da).
    /// </summary>
    WorkFolder: string;
    /// <summary>Git (#1289): vorher fetch &lt;Remote&gt; &lt;Hauptbranch&gt;; nur mit Basis RemoteMain.</summary>
    Fetch: Boolean;
    /// <summary>Git: danach push --set-upstream.</summary>
    PushNow: Boolean;
    /// <summary>Git: vorher stash push --include-untracked (nicht mit worktree).</summary>
    Stash: Boolean;
    /// <summary>Git: vollständiger Ordner für git worktree add; '' = in dieser Arbeitskopie umschalten.</summary>
    WorktreeFolder: string;
    /// <summary>Auftrag für den Branch AName auf ABase mit der Commit-Nachricht AMessage; SVN-Ort branches/AName,
    /// danach umschalten, Git ohne fetch, push, stash und worktree.</summary>
    class function Make(AKind: TAtlasVcsKind; const AName: string; const ABase: TAtlasVcsBranchBase;
      const AMessage: string): TAtlasVcsBranchRequest; static;
  end;

  /// <summary>Ergebnis der Ausführung.</summary>
  TAtlasVcsBranchRun = record
    Outcome: TAtlasVcsOutcome;
    /// <summary>So viele Schritte sind fertig.</summary>
    Done: Integer;
    /// <summary>Index des gescheiterten Schritts; -1 ohne.</summary>
    Failed: Integer;
    /// <summary>Alle Schritte fertig: Outcome Ok und kein gescheiterter Schritt.</summary>
    function Succeeded: Boolean;
  end;

  /// <summary>Frage „Branch anlegen“ beim Beginnen eines Issues (#765, #1288): Ordner des Projekts, Lage der
  /// Arbeitskopie, vorgeschlagener Name, Commit-Nachricht und Kennung des Issues, SVN-Vorgaben;
  /// OfferNeverAsk zeigt „Nicht mehr fragen“.</summary>
  TAtlasVcsBranchAsk = record
    Folder: string;
    Facts: TAtlasVcsBranchFacts;
    Name: string;
    Message: string;
    Key: string;
    Svn: TAtlasVcsSvnBranchOptions;
    OfferNeverAsk: Boolean;
  end;

  /// <summary>Fortschritt: Schritt AIndex (ab 0) von ACount beginnt (aus dem Hintergrund-Thread).</summary>
  TAtlasVcsBranchProgress = reference to procedure(AIndex, ACount: Integer; const AStep: TAtlasVcsBranchStep);

{$SCOPEDENUMS ON}
  /// <summary>Lässt sich der Hauptbranch in einen Branch zusammenführen (#3637)? Ready: ja. NoWorkingCopy: kein Git.
  /// Detached: HEAD zeigt auf keinen Branch. NoMainBranch: keinen der Kandidaten gibt es. OnMainBranch: der Branch
  /// ist selbst der Hauptbranch. Failed: Abfrage gescheitert (Reason).</summary>
  TAtlasVcsMergeState = (Ready, NoWorkingCopy, Detached, NoMainBranch, OnMainBranch, Failed);

  /// <summary>Ergebnis des Zusammenführens (#3637). Merged: neuer Stand. UpToDate: der Hauptbranch war schon
  /// enthalten. LocalChanges: geänderte Dateien oder ein offener Merge, nichts getan. Moved: Branch oder
  /// Hauptbranch stehen inzwischen woanders, nicht zusammengeführt. Rejected: Git hat abgelehnt (Konflikt, Hook,
  /// unversionierte Datei im Weg), die Arbeitskopie ist wie vorher. Unfinished: der abgebrochene Merge ließ sich
  /// nicht vollständig zurücknehmen, in der Arbeitskopie können Änderungen davon stehen. Failed: Stand nicht lesbar,
  /// nichts getan.</summary>
  TAtlasVcsMergeOutcome = (Merged, UpToDate, LocalChanges, Moved, Rejected, Unfinished, Failed);
{$SCOPEDENUMS OFF}

  /// <summary>Was zusammengeführt wird und auf welchem Stand (#3637), aus TAtlasVcsMerge.TargetOf.</summary>
  TAtlasVcsMergeTarget = record
    /// <summary>Lässt sich zusammenführen?</summary>
    State: TAtlasVcsMergeState;
    /// <summary>Bei Failed: Ergebnis des gescheiterten Aufrufs; sonst Ok.</summary>
    Reason: TAtlasVcsOutcome;
    /// <summary>Wurzel der Arbeitskopie; '' ohne.</summary>
    Root: string;
    /// <summary>Branch, der den Hauptbranch bekommt.</summary>
    Branch: string;
    /// <summary>Commit des Branches.</summary>
    Head: string;
    /// <summary>Branch ist ausgecheckt: Nur dann kann Atlas zusammenführen.</summary>
    CheckedOut: Boolean;
    /// <summary>Hauptbranch ohne Remote.</summary>
    MainBranch: string;
    /// <summary>Remote des Hauptbranches; '' = der lokale Branch.</summary>
    Remote: string;
    /// <summary>Commit des Hauptbranches.</summary>
    Revision: string;
    /// <summary>Abruf vor der Prüfung gescheitert: Es gilt der Stand des letzten Abrufs.</summary>
    Stale: Boolean;
    /// <summary>Kein Ziel: State NoWorkingCopy, Reason Ok, sonst leer.</summary>
    class function Empty: TAtlasVcsMergeTarget; static;
    /// <summary>Anzeigename: "origin/main" bzw. "main".</summary>
    function Name: string;
    /// <summary>Voller Ref, auch Argument für --merge-risks: "refs/remotes/origin/main" bzw. "refs/heads/main".
    /// </summary>
    function Ref: string;
  end;

implementation

function AtlasVcsKindName(AKind: TAtlasVcsKind): string;
begin
  case AKind of
    TAtlasVcsKind.Git:
      Result := 'Git';
    TAtlasVcsKind.Svn:
      Result := 'SVN';
  else
    Result := '';
  end;
end;

function AtlasVcsOutcomeName(AOutcome: TAtlasVcsOutcome): string;
const
  cNames: array[TAtlasVcsOutcome] of string = ('Ok', 'NoWorkingCopy', 'Disabled', 'ToolMissing', 'Failed',
    'TimedOut', 'Cancelled', 'MainThread', 'LoginNeeded');
begin
  Result := cNames[AOutcome];
end;

function AtlasVcsProviderOf(const AText: string): TAtlasVcsProvider;
var
  mText: string;
begin
  // Auch als JSON-Text mit Anführungszeichen, wie ihn TAtlasJsonText.ValueAt liefert.
  mText := LowerCase(Trim(AText).Trim(['"']));
  if mText = 'git' then
  begin
    Result := TAtlasVcsProvider.Git;
  end
  else if mText = 'svn' then
  begin
    Result := TAtlasVcsProvider.Svn;
  end
  else if mText = 'off' then
  begin
    Result := TAtlasVcsProvider.Off;
  end
  else
  begin
    Result := TAtlasVcsProvider.Auto;
  end;
end;

function AtlasVcsProviderText(AProvider: TAtlasVcsProvider): string;
begin
  case AProvider of
    TAtlasVcsProvider.Git:
      Result := 'git';
    TAtlasVcsProvider.Svn:
      Result := 'svn';
    TAtlasVcsProvider.Off:
      Result := 'off';
  else
    Result := 'auto';
  end;
end;

function AtlasVcsSvnSourceOf(const AText: string): TAtlasVcsSvnSource;
begin
  if SameText(Trim(AText), 'workingCopy') then
  begin
    Result := TAtlasVcsSvnSource.WorkingCopy;
  end
  else
  begin
    Result := TAtlasVcsSvnSource.Head;
  end;
end;

function AtlasVcsSvnAfterOf(const AText: string): TAtlasVcsSvnAfter;
begin
  if SameText(Trim(AText), 'checkout') then
  begin
    Result := TAtlasVcsSvnAfter.Checkout;
  end
  else if SameText(Trim(AText), 'none') then
  begin
    Result := TAtlasVcsSvnAfter.None;
  end
  else
  begin
    Result := TAtlasVcsSvnAfter.Switch;
  end;
end;

function AtlasVcsExternalActionOf(const AText: string): TAtlasVcsExternalAction;
begin
  if SameText(Trim(AText), 'keep') then
  begin
    Result := TAtlasVcsExternalAction.Keep;
  end
  else if SameText(Trim(AText), 'ask') then
  begin
    Result := TAtlasVcsExternalAction.Ask;
  end
  else if SameText(Trim(AText), 'branch') then
  begin
    Result := TAtlasVcsExternalAction.Branch;
  end
  else
  begin
    Result := TAtlasVcsExternalAction.Pin;
  end;
end;

function AtlasVcsExternalActionText(AAction: TAtlasVcsExternalAction): string;
begin
  case AAction of
    TAtlasVcsExternalAction.Ask:
      Result := 'ask';
    TAtlasVcsExternalAction.Keep:
      Result := 'keep';
    TAtlasVcsExternalAction.Branch:
      Result := 'branch';
  else
    Result := 'pin';
  end;
end;

function AtlasVcsExternalSuggestOf(const AText: string): TAtlasVcsExternalSuggest;
begin
  if SameText(Trim(AText), 'never') then
  begin
    Result := TAtlasVcsExternalSuggest.Never;
  end
  else if SameText(Trim(AText), 'always') then
  begin
    Result := TAtlasVcsExternalSuggest.Always;
  end
  else
  begin
    Result := TAtlasVcsExternalSuggest.Modified;
  end;
end;

function AtlasVcsExternalsUpdateOf(const AText: string): TAtlasVcsExternalsUpdate;
begin
  if SameText(Trim(AText), 'without') then
  begin
    Result := TAtlasVcsExternalsUpdate.WithoutExternals;
  end
  else if SameText(Trim(AText), 'ask') then
  begin
    Result := TAtlasVcsExternalsUpdate.Ask;
  end
  else
  begin
    Result := TAtlasVcsExternalsUpdate.WithExternals;
  end;
end;

{ TAtlasVcsExternalRule }

class function TAtlasVcsExternalRule.Make(const ASource: string;
  AAction: TAtlasVcsExternalAction): TAtlasVcsExternalRule;
begin
  Result.Source := ASource;
  Result.Action := AAction;
end;

{ TAtlasVcsSvnExternalDefinition }

class function TAtlasVcsSvnExternalDefinition.Make(const AOwner, AText: string): TAtlasVcsSvnExternalDefinition;
begin
  Result.Owner := AOwner;
  Result.Text := AText;
end;

{ TAtlasVcsSvnExternal }

function TAtlasVcsSvnExternal.Fixed: Boolean;
begin
  Result := (Revision <> '') or (Peg <> '');
end;

function TAtlasVcsSvnExternal.Path: string;
begin
  if Owner = '' then
  begin
    Result := Folder;
  end
  else
  begin
    Result := Owner + '/' + Folder;
  end;
end;

function TAtlasVcsSvnExternal.CanBranch: Boolean;
begin
  Result := not Foreign and not IsFile and not Fixed and (Source <> '');
end;

{ TAtlasVcsWorkingCopy }

class function TAtlasVcsWorkingCopy.Empty: TAtlasVcsWorkingCopy;
begin
  Result.Kind := TAtlasVcsKind.None;
  Result.Root := '';
end;

{ TAtlasVcsProjectState }

class function TAtlasVcsProjectState.Empty: TAtlasVcsProjectState;
begin
  Result.ProjectFile := '';
  Result.Provider := TAtlasVcsProvider.Auto;
  Result.Source := TAtlasVcsProviderSource.Setting;
  Result.SourceMatch := '';
  Result.MainBranch := '';
  Result.WorkingCopy := TAtlasVcsWorkingCopy.Empty;
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  Result.Head := TAtlasVcsHead.Empty;
end;

{ TAtlasVcsHead }

class function TAtlasVcsHead.Empty: TAtlasVcsHead;
begin
  Result.Branch := '';
  Result.Path := '';
  Result.Revision := '';
  Result.Detached := False;
  Result.Upstream := '';
  Result.Ahead := -1;
  Result.Behind := -1;
end;

function TAtlasVcsHead.ShortRevision(AKind: TAtlasVcsKind): string;
begin
  if Revision = '' then
  begin
    Result := '';
  end
  else if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'r' + Revision;
  end
  else
  begin
    Result := Copy(Revision, 1, cAtlasVcsShortHashLength);
  end;
end;

{ TAtlasVcsBlameLine }

function TAtlasVcsBlameLine.Uncommitted: Boolean;
begin
  Result := Revision = '';
end;

{ TAtlasVcsBranch }

function TAtlasVcsBranch.Tracked: Boolean;
begin
  Result := (Upstream <> '') and not Gone;
end;

{ TAtlasVcsCommit }

function TAtlasVcsCommit.ShortHash: string;
begin
  Result := Copy(Hash, 1, cAtlasVcsShortHashLength);
end;

{ TAtlasVcsIncomingCommit }

function TAtlasVcsIncomingCommit.ShortHash: string;
begin
  Result := Copy(Hash, 1, cAtlasVcsShortHashLength);
end;

{ TAtlasVcsLogEntry }

function TAtlasVcsLogEntry.ShortRevision(AKind: TAtlasVcsKind): string;
begin
  if Revision = '' then
  begin
    Result := '';
  end
  else if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'r' + Revision;
  end
  else
  begin
    Result := Copy(Revision, 1, cAtlasVcsShortHashLength);
  end;
end;

{ TAtlasVcsRunResult }

class function TAtlasVcsRunResult.Make(AOutcome: TAtlasVcsOutcome; AExitCode: Integer;
  const AOutput: TBytes): TAtlasVcsRunResult;
begin
  Result.Outcome := AOutcome;
  Result.ExitCode := AExitCode;
  Result.Output := AOutput;
  Result.ErrorText := '';
  Result.OutputTooLarge := False;
end;

{ TAtlasVcsBranchStep }

class function TAtlasVcsBranchStep.Make(const AArguments: TArray<string>; ARemote,
  AChangesServer: Boolean): TAtlasVcsBranchStep;
begin
  Result := Make(AArguments, ARemote, AChangesServer, False);
end;

class function TAtlasVcsBranchStep.Make(const AArguments: TArray<string>; ARemote, AChangesServer,
  ALong: Boolean): TAtlasVcsBranchStep;
begin
  Result.Arguments := AArguments;
  Result.Remote := ARemote;
  Result.ChangesServer := AChangesServer;
  Result.Long := ALong;
  Result.InputFile := '';
  Result.InputText := '';
  Result.Note := '';
end;

function TAtlasVcsBranchStep.TimeoutMs(ADefaultMs: Cardinal): Cardinal;
begin
  Result := ADefaultMs;
  if Long and (Result < cLongTimeoutMs) then
  begin
    Result := cLongTimeoutMs;
  end;
end;

{ TAtlasVcsSvnBranchOptions }

class function TAtlasVcsSvnBranchOptions.Default: TAtlasVcsSvnBranchOptions;
begin
  Result.Location := '{projektwurzel}/branches/{name}';
  Result.Source := TAtlasVcsSvnSource.Head;
  Result.After := TAtlasVcsSvnAfter.Switch;
  Result.CheckoutFolder := '..\{projekt}-{kennung}';
  Result.Message := '{kennung} Branch für {titel}';
  Result.Key := '';
  Result.Title := '';
  Result.Project := '';
  Result.ExternalsOnBranch := TAtlasVcsExternalAction.Pin;
  Result.ExternalsSuggest := TAtlasVcsExternalSuggest.Modified;
  Result.ExternalsRules := nil;
end;

class function TAtlasVcsSvnBranchOptions.Legacy: TAtlasVcsSvnBranchOptions;
const
  /// <summary>Commit-Nachricht vor #1290; steht so in bestehenden Repositorys.</summary>
  cLegacyBranchMessage = 'Branch {name}';
begin
  Result := Default;
  Result.Location := '^/branches/{name}';
  Result.Message := cLegacyBranchMessage;
  Result.ExternalsOnBranch := TAtlasVcsExternalAction.Keep;
  Result.ExternalsSuggest := TAtlasVcsExternalSuggest.Never;
end;

{ TAtlasVcsToolLocation }

class function TAtlasVcsToolLocation.Empty: TAtlasVcsToolLocation;
begin
  Result.Executable := '';
  Result.Source := TAtlasVcsToolSource.None;
  Result.Configured := '';
end;

{ TAtlasVcsServerCheck }

class function TAtlasVcsServerCheck.Empty: TAtlasVcsServerCheck;
begin
  Result.Kind := TAtlasVcsKind.None;
  Result.Root := '';
  Result.Remote := '';
  Result.Url := '';
  Result.State := TAtlasVcsServerState.Unknown;
  Result.CheckedAt := 0;
end;

function TAtlasVcsServerCheck.CanLogin: Boolean;
begin
  Result := (State = TAtlasVcsServerState.LoginNeeded) and (Root <> '') and
    ((Kind = TAtlasVcsKind.Svn) or ((Kind = TAtlasVcsKind.Git) and (Remote <> '')));
end;

{ TAtlasVcsGitBranchOptions }

class function TAtlasVcsGitBranchOptions.Classic: TAtlasVcsGitBranchOptions;
begin
  Result.Base := TAtlasVcsGitBaseOption.Local;
  Result.PushNow := False;
  Result.Uncommitted := TAtlasVcsGitUncommitted.Carry;
  Result.Worktree := False;
  Result.WorktreeFolder := cDefaultWorktreeFolder;
end;

class function TAtlasVcsGitBranchOptions.FromSettings(const ABase, APush, AUncommitted: string; AWorktree: Boolean;
  const AWorktreeFolder: string): TAtlasVcsGitBranchOptions;
begin
  Result.Base := TAtlasVcsGitBaseOption.Remote;
  if SameText(Trim(ABase), 'local') then
  begin
    Result.Base := TAtlasVcsGitBaseOption.Local;
  end
  else if SameText(Trim(ABase), 'current') then
  begin
    Result.Base := TAtlasVcsGitBaseOption.Current;
  end;
  Result.PushNow := SameText(Trim(APush), 'now');
  Result.Uncommitted := TAtlasVcsGitUncommitted.Carry;
  if SameText(Trim(AUncommitted), 'stash') then
  begin
    Result.Uncommitted := TAtlasVcsGitUncommitted.Stash;
  end
  else if SameText(Trim(AUncommitted), 'ask') then
  begin
    Result.Uncommitted := TAtlasVcsGitUncommitted.Ask;
  end;
  Result.Worktree := AWorktree;
  Result.WorktreeFolder := Trim(AWorktreeFolder);
  if Result.WorktreeFolder = '' then
  begin
    Result.WorktreeFolder := cDefaultWorktreeFolder;
  end;
end;

{ TAtlasVcsBranchOptions }

class function TAtlasVcsBranchOptions.Make(const AGit: TAtlasVcsGitBranchOptions;
  const ASvn: TAtlasVcsSvnBranchOptions): TAtlasVcsBranchOptions;
begin
  Result.Git := AGit;
  Result.Svn := ASvn;
end;

{ TAtlasVcsBranchBase }

class function TAtlasVcsBranchBase.Make(AKind: TAtlasVcsBranchBaseKind; const AName,
  ARevision: string): TAtlasVcsBranchBase;
begin
  Result := Make(AKind, AName, ARevision, '');
end;

class function TAtlasVcsBranchBase.Make(AKind: TAtlasVcsBranchBaseKind; const AName, ARevision,
  ARemote: string): TAtlasVcsBranchBase;
begin
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Revision := ARevision;
  Result.Remote := ARemote;
end;

function TAtlasVcsBranchBase.RemoteName: string;
begin
  Result := Remote;
  if Result = '' then
  begin
    Result := TAtlasVcsBranchBase.cDefaultRemote;
  end;
end;

{ TAtlasVcsBranchFacts }

class function TAtlasVcsBranchFacts.Empty: TAtlasVcsBranchFacts;
begin
  Result.Kind := TAtlasVcsKind.None;
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  Result.Current := '';
  Result.Revision := '';
  Result.MainBranch := '';
  Result.LocalMain := False;
  Result.RemoteMain := False;
  Result.HeadRevision := '';
  Result.ServerChecked := False;
  Result.ServerOutcome := TAtlasVcsOutcome.Ok;
  Result.Externals := False;
  Result.Root := '';
  Result.Remote := '';
  Result.LocalChanges := 0;
  Result.ProjectRoot := '';
  Result.LayoutKnown := False;
  Result.MixedRevision := False;
  Result.SvnExternals := nil;
  Result.SvnDefinitions := nil;
  Result.RepositoryRoot := '';
  Result.SvnVersion := '';
end;

function TAtlasVcsBranchFacts.NeedsServer: Boolean;
begin
  Result := (Kind = TAtlasVcsKind.Svn) and (Outcome = TAtlasVcsOutcome.Ok) and not ServerChecked;
end;

{ TAtlasVcsBranchRequest }

class function TAtlasVcsBranchRequest.Make(AKind: TAtlasVcsKind; const AName: string;
  const ABase: TAtlasVcsBranchBase; const AMessage: string): TAtlasVcsBranchRequest;
begin
  Result.Kind := AKind;
  Result.Name := AName;
  Result.Base := ABase;
  Result.Message := AMessage;
  Result.Location := 'branches/' + AName;
  Result.After := TAtlasVcsSvnAfter.Switch;
  Result.CheckoutFolder := '';
  Result.Externals := nil;
  Result.ExternalActions := nil;
  Result.ExternalLocations := nil;
  Result.Definitions := nil;
  Result.RepositoryRoot := '';
  Result.SvnVersion := '';
  Result.WorkFolder := '';
  Result.Fetch := False;
  Result.PushNow := False;
  Result.Stash := False;
  Result.WorktreeFolder := '';
end;

{ TAtlasVcsBranchRun }

function TAtlasVcsBranchRun.Succeeded: Boolean;
begin
  Result := (Outcome = TAtlasVcsOutcome.Ok) and (Failed < 0);
end;

{ TAtlasVcsMergeTarget }

class function TAtlasVcsMergeTarget.Empty: TAtlasVcsMergeTarget;
begin
  Result := Default(TAtlasVcsMergeTarget);
  Result.State := TAtlasVcsMergeState.NoWorkingCopy;
end;

function TAtlasVcsMergeTarget.Name: string;
begin
  Result := MainBranch;
  if Remote <> '' then
  begin
    Result := Remote + '/' + MainBranch;
  end;
end;

function TAtlasVcsMergeTarget.Ref: string;
begin
  if Remote <> '' then
  begin
    Result := 'refs/remotes/' + Name;
  end
  else
  begin
    Result := 'refs/heads/' + Name;
  end;
end;

end.
