/// <summary>Was die Merge-Konflikte im Editor von außen bekommen.</summary>
/// <remarks>
/// Dienste der Merge-Konflikte (#1892): Entscheidungen und Suche (Providers), Versionsverwaltung, Code-Änderungen und
/// die Zugänge von Base (Meldungsansicht, Statusfeld, geöffnete Dateien, Compile-Ereignisse). Die Shell
/// (Atlas.IDE.VersionControl.Shell.ConflictServices) setzt sie zusammen; das Hosting kennt Base sonst nicht.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Services;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Status.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.IDE.VersionControl.Conflicts.Contract;

type
  /// <summary>Dateien beobachten, die die IDE öffnet und schließt; liefert die Prozedur, die das beendet (nil ohne
  /// IDE).</summary>
  TAtlasConflictFileWatch = reference to function(const AOpened, AClosing: TProc<string>): TProc;

  /// <summary>Dienste des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasConflictServices = record
    /// <summary>Entscheidungen zu Konfliktblöcken.</summary>
    Plan: IAtlasConflictPlan;
    /// <summary>Sucht Blöcke in Dateien; nur im Hauptthread benutzt.</summary>
    Scan: IAtlasConflictScan;
    /// <summary>Dateien im Konflikt laut Versionsverwaltung; fragt im Hintergrund.</summary>
    Copies: IAtlasConflictCopies;
    /// <summary>Arbeitskopie je Ordner und Arbeit im Hintergrund (#571).</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Auflösen im Puffer als ein Rückgängig-Schritt (#397).</summary>
    CodeEdits: IAtlasCodeEdits;
    /// <summary>Eine Zeile in der Meldungsansicht.</summary>
    Message: TProc<string>;
    /// <summary>Feld der Atlas-Statusleiste setzen; leerer Text entfernt es.</summary>
    SetStatus: TProc<TAtlasStatusExtra>;
    /// <summary>Öffnen und Schließen von Dateien beobachten.</summary>
    WatchFiles: TAtlasConflictFileWatch;
    /// <summary>Compile-Ereignisse von Base; das Ergebnis ist nil, solange Base nicht läuft.</summary>
    CompileEvents: TFunc<TAtlasCompileEvents>;
  end;

implementation

end.
