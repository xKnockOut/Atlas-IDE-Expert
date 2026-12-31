/// <summary>Vertrag des Features „Branch anlegen“: Entscheidungen als IAtlasVcsBranchingPlan und die Dienste des
/// Hostings.</summary>
/// <remarks>
/// Vertrag des Features „Branch anlegen“ (#1288): die Entscheidungen als IAtlasVcsBranchingPlan (Rechnung in
/// Atlas.IDE.VersionControl.Branching.Internals.Plan, bereitgestellt von Providers.Plan) und die Dienste, die das
/// Hosting von außen braucht (TAtlasVcsBranchingServices); beides setzt die Shell beim Start ein.</remarks>
unit Atlas.IDE.VersionControl.Branching.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Base.Foundation.VersionControl;

{$SCOPEDENUMS ON}

type
  /// <summary>Was nach „Branch anlegen“ im Hauptthread folgt.</summary>
  TAtlasVcsBranchFinish = (
    /// <summary>Den Branch gibt es schon: melden, nichts angelegt.</summary>
    Exists,
    /// <summary>Den Ordner des worktree gibt es schon: melden, nichts angelegt.</summary>
    FolderTaken,
    /// <summary>Angelegt (auch wenn nur der Push scheiterte): melden, danach anbieten.</summary>
    Created,
    /// <summary>Abruf gescheitert: fragen, ob vom lokalen Stand abgezweigt wird.</summary>
    OfferLocal,
    /// <summary>Gescheitert: Schritt und Grund melden.</summary>
    Failed);

  /// <summary>Entscheidungen von „Branch anlegen“; ohne VCL und Open Tools API.</summary>
  IAtlasVcsBranchingPlan = interface
    ['{1C0D5FBC-ABF2-4739-AE6A-5D0BC3E9045D}']
    /// <summary>Ort der Suche nach dem Branch: der Ort aus dem Dialog (ALocation, unter „^/“), sonst ADefault.
    /// </summary>
    function SearchLocation(const ALocation, ADefault: string): string;
    /// <summary>Was nach dem Lauf folgt: AExists Branch da, ATaken Ordner da, ACreated angelegt (oder nur der Push
    /// scheiterte), AOfferLocal Rückfrage nach gescheitertem Abruf erlaubt, AFetchFailed der Abruf scheiterte.
    /// </summary>
    function BranchFinish(AExists, ATaken, ACreated, AOfferLocal, AFetchFailed: Boolean): TAtlasVcsBranchFinish;
  end;

  /// <summary>Was das Hosting von „Branch anlegen“ von außen bekommt; leer (Default), solange das Feature nicht
  /// läuft.</summary>
  TAtlasVcsBranchingServices = record
    Plan: IAtlasVcsBranchingPlan;
    /// <summary>Arbeitskopie je Ordner, Meldungen und Arbeit im Hintergrund (#571).</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Das größere aus dem übergebenen Mindestwert und dem eingestellten Zeitlimit (#765).</summary>
    AtLeast: TFunc<Cardinal, Cardinal>;
    /// <summary>Index des Servers neu aufbauen (#1291); True, wenn der Befehl angenommen wurde.</summary>
    RebuildIndex: TFunc<Boolean>;
  end;

  /// <summary>Dialoge zu „Branch anlegen“, wie sie andere über IAtlasVcsDialogs von Base erreichen. Nur im
  /// Hauptthread.</summary>
  IAtlasVcsBranchingDialogs = interface
    ['{0E5B93D7-C264-4A1F-B78E-46F1D0A2C935}']
    /// <summary>Dialog „Branch anlegen“ für das Projekt AProject; ADone nach Erfolg.</summary>
    procedure CreateBranchFor(const AProject: string; const ADone: TProc);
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
