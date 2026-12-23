/// <summary>Vertrag der Branch-Übersicht (#2586): Stand je Branch, Auswahl zum Löschen und die Schnittstelle, die Git
/// und SVN dafür zusätzlich zu IAtlasVersionControl bieten.</summary>
unit Atlas.VersionControl.Repository.Contract.Branches;

interface

uses
  Atlas.VersionControl.Repository.Contract;

{$SCOPEDENUMS ON}
type
  /// <summary>Stand eines Branchs gegenüber der Basis. Contained: alle Commits liegen in der Basis. Equivalent: die
  /// Commits fehlen, ihr Inhalt steckt aber in der Basis (Squash- oder Rebase-Merge). Unmerged: Commits fehlen.
  /// Unknown: nicht ermittelt. Unused (SVN): seit dem Anlegen ohne eigene Revision; nicht gemergt, nur unbenutzt.
  /// </summary>
  TAtlasVcsBranchMergeState = (Unknown, Contained, Equivalent, Unmerged, Unused);

  /// <summary>Warum ein Branch nicht gelöscht wird; None = löschbar.</summary>
  TAtlasVcsCleanupBlock = (None, Current, Main, Worktree, Unmerged, Unknown, Equivalent, RemoteNotIncluded,
    UnsafeName);
{$SCOPEDENUMS OFF}

type
  /// <summary>Ein Branch der Übersicht.</summary>
  TAtlasVcsBranchStatus = record
    /// <summary>Git: Kurzname ("feature/x" bzw. "origin/feature/x"). SVN: Name unter dem Ort der Branches.
    /// </summary>
    Name: string;
    /// <summary>Git: Name ohne Remote. SVN: wie Name.</summary>
    LocalName: string;
    /// <summary>Git: Remote-Branch (refs/remotes). SVN: immer True (liegt auf dem Server).</summary>
    Remote: Boolean;
    /// <summary>Git: Remote eines entfernten Branchs ("origin"); sonst ''.</summary>
    RemoteName: string;
    /// <summary>Git: Standardbranch eines Servers nach refs/remotes/&lt;Remote&gt;/HEAD, auch der lokale gleichen
    /// Namens.</summary>
    ServerDefault: Boolean;
    /// <summary>Die Arbeitskopie steht auf diesem Branch.</summary>
    Current: Boolean;
    /// <summary>Git: der verfolgte Branch ist auf dem Server gelöscht (nur ein Hinweis, nie Grund zum Löschen). Bei
    /// einem entfernten nach CheckServer: Der Server hat ihn nicht mehr, nur die lokale Kopie ist noch da.</summary>
    Gone: Boolean;
    /// <summary>Git: der lokale Branch verfolgt einen vorhandenen entfernten; dann vergleicht git branch -d mit
    /// diesem statt mit dem aktuellen Branch.</summary>
    Tracked: Boolean;
    /// <summary>Git: git branch -d nimmt den lokalen Branch an, weil seine Commits alle im verfolgten Branch liegen,
    /// ohne verfolgten im aktuellen. Mit der Basis vergleicht es nicht.</summary>
    PlainDelete: Boolean;
    /// <summary>Ordner eines anderen Worktrees bzw. einer Arbeitskopie auf diesem Branch; '' ohne.</summary>
    Worktree: string;
    /// <summary>Git: Sperre eines entfernten Branchs, dessen lokales Gegenstück der aktuelle Branch (Current) oder in
    /// einem anderen Worktree ausgecheckt ist (Worktree); sonst None.</summary>
    Held: TAtlasVcsCleanupBlock;
    /// <summary>Git: Hash der Spitze. SVN: letzte Revision.</summary>
    Tip: string;
    /// <summary>SVN: Revision, in der es den Branch unter diesem Pfad sicher gibt (CheckServer): Nach dem Umbenennen
    /// eines Ordners darüber gibt es ihn in der letzten eigenen noch nicht. '' unbekannt.</summary>
    Peg: string;
    /// <summary>Zeitpunkt des letzten Commits (UTC); 0 unbekannt.</summary>
    TipDate: TDateTime;
    /// <summary>Autor des letzten Commits; '' unbekannt.</summary>
    Author: string;
    /// <summary>Commits bzw. Revisionen voraus und zurück gegenüber der Basis; -1 unbekannt.</summary>
    Ahead: Integer;
    Behind: Integer;
    State: TAtlasVcsBranchMergeState;
  end;

  /// <summary>Auswahl zum Löschen samt Optionen.</summary>
  TAtlasVcsCleanupRequest = record
    Kind: TAtlasVcsKind;
    /// <summary>Gewählte Branches.</summary>
    Branches: TArray<TAtlasVcsBranchStatus>;
    /// <summary>Hauptbranch (Git: Kurzname ohne Remote, SVN: Name des Hauptbranchs), nie löschbar.</summary>
    Main: string;
    /// <summary>Basis des Vergleichs (Git: Name wie in Name, SVN: Pfad wie bei MeasureBranch), nie löschbar; ''
    /// ohne eigene.</summary>
    Base: string;
    /// <summary>Git: Basis ohne Remote; der lokale und die entfernten Branches dieses Namens sind nie löschbar. ''
    /// ohne.</summary>
    BaseLocal: string;
    /// <summary>Git: „Entfernte auch“.</summary>
    IncludeRemote: Boolean;
    /// <summary>Git: eigene Bestätigung für Branches, die nur git branch -D löscht: gleichwertig enthaltene und
    /// solche, die in der Basis, aber nicht im aktuellen Branch liegen.</summary>
    ConfirmEquivalent: Boolean;
    /// <summary>SVN: Ort der Branches ohne "^/" (IAtlasVcsBranchOverview.BranchesFolder).</summary>
    SvnFolder: string;
    /// <summary>SVN: Nachricht für svn delete mit {name}; '' = "Branch &lt;Name&gt;".</summary>
    Message: string;
  end;

  /// <summary>Branches mit ihrem Stand (Supports auf IAtlasVersionControl). Git liest nur das lokale Repository,
  /// auch die entfernten Branches seit dem letzten Abruf; SVN spricht mit dem Server. Jede Methode startet Prozesse:
  /// nur aus einem Hintergrund-Thread aufrufen. Git ignoriert AOptions.</summary>
  IAtlasVcsBranchOverview = interface
    ['{8D2F6B14-59C7-4E3A-B0A6-71E4C93D5F28}']
    /// <summary>Alle Branches ohne Abstand (Ahead und Behind -1, State Unknown), damit die Liste sofort steht.
    /// Git: lokale und entfernte samt Worktree. SVN: Ordner unter dem Ort aus AOptions.</summary>
    function ListBranches(const AOptions: TAtlasVcsSvnBranchOptions;
      out ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
    /// <summary>Abstand und Stand von ABranch gegenüber ABase ermitteln (Git: voller Ref wie "refs/heads/main", damit
    /// kein Tag gleichen Namens gewinnt, SVN: Pfad des Hauptbranchs, '' = trunk). Ohne Ergebnis -1 und Unknown.
    /// </summary>
    function MeasureBranch(const ABase: string; const AOptions: TAtlasVcsSvnBranchOptions;
      var ABranch: TAtlasVcsBranchStatus): TAtlasVcsOutcome;
    /// <summary>Fragt vor dem Löschen den Server: Git trägt Gone bei entfernten ein, die er nicht mehr hat, SVN Peg.
    /// Ohne Antwort bleibt ABranches, wie es ist.</summary>
    function CheckServer(var ABranches: TArray<TAtlasVcsBranchStatus>): TAtlasVcsOutcome;
    /// <summary>SVN: Ort der Branches im Repository ohne "^/" aus AOptions; Failed ohne Layout oder bei einem Muster
    /// ohne eigenen Ordner. Git: Ok mit ''.</summary>
    function BranchesFolder(const AOptions: TAtlasVcsSvnBranchOptions; out AFolder: string): TAtlasVcsOutcome;
  end;

implementation

end.
