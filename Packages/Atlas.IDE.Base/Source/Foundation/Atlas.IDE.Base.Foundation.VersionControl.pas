unit Atlas.IDE.Base.Foundation.VersionControl;

// Vertrag zwischen Modulen (#1891, Modulregel 6): Das Modul Versionsverwaltung
// (Atlas.IDE.VersionControl) stellt über seinen Scope einen IAtlasVcsService (Arbeitskopie zu
// einem Ordner, Arbeit im Hintergrund, Fundort und Prüfung der Werkzeuge, Server)
// und einen IAtlasVcsDialogs (Branch anlegen, Arbeitskopien, Rückfragen beim
// Beginnen eines Issues) bereit. Base, Tracker, Welcome und Tests fragen beides
// nur über TAtlasIdeVcs (Atlas.IDE.Base.Core.VersionControl); das Modul setzt
// seine Dienste beim Start mit Bind ein und nimmt sie beim Stop mit Unbind
// zurück.
// Die Daten (Records, Aufzählungen, IAtlasVersionControl) stehen in
// Atlas.VersionControl.Repository.Contract und den reinen Units unter Source/Core/Vcs von Base;
// git und svn rufen nur die Umsetzungen im Modul auf.
// Liegt in Base (Source/Foundation).

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.BranchPlan,
  Atlas.VersionControl.Repository.Tools,
  Atlas.VersionControl.Repository.ToolCheck,
  Atlas.VersionControl.Repository.ServerCheck,
  Atlas.Plugin.Projects.VersionControl;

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
    function MainBranchOf(const AProjectFile, AGroupFile: string): string;
    function Projects: TArray<TAtlasVcsProjectMapping>;
    /// <summary>AWork im Hintergrund, ADone danach im Hauptthread; False, wenn nichts gestartet wurde.</summary>
    function Run(const AWork, ADone: TProc): Boolean;
    function Locate(AKind: TAtlasVcsKind; const APath: string): TAtlasVcsToolLocation;
    function CheckTool(AKind: TAtlasVcsKind; const APath: string; const ADone: TProc<TAtlasVcsToolCheck>): Boolean;
    function QueryProject(const AProjectFile, AGroupFile: string; const ADone: TProc<TAtlasVcsProjectState>): Boolean;
    function CheckServer(const AFolder: string; const ADone: TProc<TAtlasVcsServerCheck>): Boolean;
    function ServerState(const AFolder: string): TAtlasVcsServerCheck;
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
    function SvnOptions(const AProject: string): TAtlasVcsSvnBranchOptions;
    function GitOptions: TAtlasVcsGitBranchOptions;
    procedure OfferOpen(const AProject, ARoot, AFolder: string);
    function ServerState(AOutcome: TAtlasVcsOutcome): string;
    function AskLocal(const AFacts: TAtlasVcsBranchFacts; const ARequest: TAtlasVcsBranchRequest;
      const ASteps: TArray<TAtlasVcsBranchStep>; const ARun: TAtlasVcsBranchRun;
      out AFallback: TAtlasVcsBranchRequest): Boolean;
    function AskUncommitted(AChanges: Integer; const AName: string; out AStash: Boolean): Boolean;
    function WorktreeProject(const AProject, ARoot, AFolder: string): string;
    function OfferWorktree(const AName, AFolder, ATarget: string): Boolean;
    procedure StopAsking;
    procedure RebuildIndex;
    function Progress(AKind: TAtlasVcsKind): TAtlasVcsBranchProgress;
    function FailureText(AKind: TAtlasVcsKind; const ASteps: TArray<TAtlasVcsBranchStep>;
      const ARun: TAtlasVcsBranchRun): string;
  end;

implementation

end.
