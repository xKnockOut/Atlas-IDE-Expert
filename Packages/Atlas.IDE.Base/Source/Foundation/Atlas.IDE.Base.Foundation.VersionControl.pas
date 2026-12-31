/// <summary>Vertrag zwischen Modulen: Dienste und Dialoge des Moduls Versionsverwaltung.</summary>
/// <remarks>
/// Vertrag zwischen Modulen (#1891, Modulregel 6): Das Modul Versionsverwaltung
/// (Atlas.IDE.VersionControl) stellt über seinen Scope einen IAtlasVcsService (Arbeitskopie zu
/// einem Ordner, Arbeit im Hintergrund, Fundort und Prüfung der Werkzeuge, Server)
/// und einen IAtlasVcsDialogs (Branch anlegen, Arbeitskopien, Rückfragen beim
/// Beginnen eines Issues) bereit. Base, Tracker, Welcome und Tests fragen beides
/// nur über TAtlasIdeVcs (Atlas.IDE.Base.Core.VersionControl); das Modul setzt
/// seine Dienste beim Start mit Provide über seinen Scope ein und löst die
/// Anmeldung beim Stop.
/// Die Daten (Records, Aufzählungen, IAtlasVersionControl) stehen in
/// Atlas.VersionControl.Repository.Contract und Atlas.Plugin.Projects.Contract.VersionControl;
/// git und svn rufen nur die Umsetzungen im Modul auf.
/// Liegt in Base (Source/Foundation).</remarks>
unit Atlas.IDE.Base.Foundation.VersionControl;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Projects.Contract.VersionControl;

type
  /// <summary>Versionsverwaltung der IDE. ForFolder und Run in jedem Thread, alles andere im Hauptthread.</summary>
  IAtlasVcsService = interface
    ['{8E0B6C4D-5A21-4F3E-9C7B-2D61A4E9B305}']
    /// <summary>Meldung an den Benutzer (Meldungsfenster bzw. Statuszeile).</summary>
    procedure Report(const AText: string);
    /// <summary>Gewählter Anbieter aus vcs.provider.</summary>
    function Provider: TAtlasVcsProvider;
    /// <summary>Zeitlimit eines Aufrufs (vcs.timeoutMs).</summary>
    function TimeoutMs: Cardinal;
    /// <summary>settings.json neu lesen (neuer Pfad, neues Zeitlimit).</summary>
    procedure Reload;
    /// <summary>Arbeitskopie zu AFolder; ATimeoutMs 0 = Zeitlimit der Einstellung.</summary>
    function ForFolder(const AFolder: string; ATimeoutMs: Cardinal): IAtlasVersionControl;
    /// <summary>Hauptbranch für AProjectFile aus .atlas bzw. vcs.projects; leer heißt raten.</summary>
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    /// <summary>Persönliche Zuordnungen von Projekten aus vcs.projects.</summary>
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    /// <summary>Fundort von git bzw. svn für den Pfad APath, nur nach den Dateien geprüft; darf im Hauptthread
    /// laufen.</summary>
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    /// <summary>Prüft das Werkzeug AKind am Pfad APath im Hintergrund, ADone im Hauptthread; False, wenn nichts
    /// gestartet wurde.</summary>
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    /// <summary>Fragt Branch und Änderungen des Projekts AProjectFile im Hintergrund ab, ADone im
    /// Hauptthread.</summary>
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    /// <summary>Prüft den Server der Arbeitskopie in AFolder im Hintergrund, ADone im Hauptthread.</summary>
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    /// <summary>Letztes Ergebnis von CheckServer für AFolder in dieser Sitzung.</summary>
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
    /// <summary>Öffnet die Anmeldung am Server zu ACheck; AClosed, wenn das Fenster schließt.</summary>
    function OpenServerLogin(const ACheck: TAtlasVcsServerCheck; const AClosed: TProc): Boolean;
  end;

  /// <summary>Dialoge und Rückfragen der Versionsverwaltung (Hauptthread).</summary>
  IAtlasVcsDialogs = interface
    ['{3F7A92C1-0B4D-4E86-A5D3-9C1E7B2F6048}']
    /// <summary>Dialog „Branch anlegen“ für das Projekt AProject; ADone nach Erfolg.</summary>
    procedure CreateBranchFor(const AProject: string; const ADone: TProc);
    /// <summary>Dialog „Arbeitskopien“ für AProject; ADone nach Änderungen.</summary>
    procedure ShowWorkingCopies(const AProject: string; const ADone: TProc);
    /// <summary>Dialog „Branch anlegen“ beim Beginnen eines Issues (#765, #1288).</summary>
    function AskBranch(const AAsk: TAtlasVcsBranchAsk; out ARequest: TAtlasVcsBranchRequest;
      out ANeverAsk: Boolean): Boolean;
    /// <summary>SVN-Optionen aus den Einstellungen für das Projekt AProject.</summary>
    function SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
    /// <summary>Git-Vorgaben aus den Einstellungen.</summary>
    function GitOptions: TAtlasVcsGitBranchOptions;
    /// <summary>Fragt nach frischem Auschecken, ob AProject im neuen Ordner AFolder geöffnet werden soll; ARoot ist die
    /// alte Wurzel.</summary>
    procedure OfferOpen(const AProject, ARoot, AFolder: string);
    /// <summary>Zustand des Servers zu AOutcome in Worten.</summary>
    function ServerState(AOutcome: TAtlasVcsOutcome): string;
    /// <summary>Fragt nach gescheitertem Abruf, ob vom lokalen Stand abgezweigt werden soll; True mit AFallback bei
    /// „Ja“.</summary>
    function AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
      const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
      out AFallback: TAtlasVcsBranchRequest): Boolean;
    /// <summary>Fragt nach AChanges offenen Änderungen: mitnehmen, beiseitelegen (AStash) oder abbrechen.</summary>
    function AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
    /// <summary>Projekt im neuen worktree unter ARoot zu AProject; leer, wenn nichts darunter liegt.</summary>
    function WorktreeProject(const AProject, ARoot, AFolder: string): string;
    /// <summary>Fragt nach dem Anlegen im worktree, ob ATarget geöffnet werden soll.</summary>
    function OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
    /// <summary>Fragt künftig nicht mehr: „Beginnen“ legt ohne Dialog mit den Vorgaben an.</summary>
    procedure StopAsking;
    /// <summary>Baut den Index nach geänderten Externals neu auf und meldet das.</summary>
    procedure RebuildIndex;
    /// <summary>Fortschritt der Schritte für das Werkzeug AKind.</summary>
    function Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
    /// <summary>Meldung nach einem Fehler: Schritt, Grund und schon Ausgeführtes.</summary>
    function FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
      const ARun: TAtlasVcsBranchRun): string;
  end;

implementation

end.
