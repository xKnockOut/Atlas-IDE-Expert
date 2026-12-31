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

implementation

end.
