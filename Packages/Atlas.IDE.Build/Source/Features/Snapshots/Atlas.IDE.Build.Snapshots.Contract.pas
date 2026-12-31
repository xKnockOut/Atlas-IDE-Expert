/// <summary>Vertrag von „Was hat den Build kaputt gemacht?“: Ablauf, Änderungen, Ziel und Dienste als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Was hat den Build kaputt gemacht?“ (#555): der Ablauf (IAtlasSnapshots, erfüllt von
/// Atlas.IDE.Build.Snapshots.Providers.Service) und was er von der IDE braucht, als Methodenreferenzen.
/// Die Schnappschüsse selbst liegen im Cache des Servers (atlas.server.buildSnapshots); die Shell setzt die Dienste
/// aus der Open Tools API zusammen, Tests aus Fälschungen.</remarks>
unit Atlas.IDE.Build.Snapshots.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract;

type
  {$SCOPEDENUMS ON}
  TAtlasSnapshotKind = (Changed, Added, Removed);
  {$SCOPEDENUMS OFF}

  /// <summary>Eine Datei, die sich seit dem letzten erfolgreichen Build geändert hat.</summary>
  TAtlasSnapshotChange = record
    Kind: TAtlasSnapshotKind;
    FileName: string;
    /// <summary>Der letzte Build meldete in dieser Datei einen Fehler.</summary>
    HasError: Boolean;
  end;

  /// <summary>Das Ziel eines Builds: Projekt, Konfiguration, Plattform.</summary>
  TAtlasSnapshotTarget = record
    Project: string;
    Configuration: string;
    Platform: string;
  end;

  /// <summary>Befehl atlas.server.buildSnapshots mit Argumenten (JSON-Array) im Hintergrund; die Antwort kommt im
  /// Hauptthread. False, wenn kein Server erreichbar ist.</summary>
  TAtlasSnapshotRun = reference to function(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Fragt, welche Datei verglichen wird; '' = nichts gewählt.</summary>
  TAtlasSnapshotChoose = reference to function(const AChanges: TArray<TAtlasSnapshotChange>;
    const ATime: string): string;

  /// <summary>Zeigt den Unterschied einer Datei: Name, Stand beim letzten erfolgreichen Build, jetziger Stand.
  /// </summary>
  TAtlasSnapshotShowDiff = reference to procedure(const AFileName, AOld, ACurrent: string);

  /// <summary>Der Stand wurde gemerkt (oder nicht, dann AKnown False): was sich seit dem vorigen Stand geändert hat
  /// (#570: Ursache eines langsamen Builds); ATime ist, wann das Merken angestoßen wurde.</summary>
  TAtlasSnapshotStored = reference to procedure(const ATarget: TAtlasSnapshotTarget; ATime: TDateTime;
    AKnown: Boolean; const AChanges: TArray<TAtlasSnapshotChange>);

  TAtlasSnapshotServices = record
    /// <summary>build.snapshots: wie viele erfolgreiche Builds gemerkt werden; 0 = aus.</summary>
    Keep: TFunc<Integer>;
    /// <summary>Ziel des aktiven Projekts; Project = '' ohne.</summary>
    Active: TFunc<TAtlasSnapshotTarget>;
    Run: TAtlasSnapshotRun;
    Choose: TAtlasSnapshotChoose;
    ShowDiff: TAtlasSnapshotShowDiff;
    /// <summary>Hört auf das Merken des Stands; nil = niemand.</summary>
    Stored: TAtlasSnapshotStored;
    /// <summary>Jetziger Text der Datei (Editorpuffer, sonst Platte); '' ohne.</summary>
    CurrentText: TFunc<string, string>;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
    /// <summary>Führt die Prozedur später im Hauptthread aus (nicht im Rückruf des Servers).</summary>
    Defer: TProc<TProc>;
  end;

  /// <summary>Ablauf von „Was hat den Build kaputt gemacht?“. Nur im Hauptthread.</summary>
  IAtlasSnapshots = interface
    ['{BDE1D234-B4E9-4BAF-9A8B-978363F1A20A}']
    /// <summary>Ein Compilerlauf ist zu Ende: bei Erfolg Stand merken, sonst die geänderten Dateien melden.
    /// </summary>
    procedure CompileFinished(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Befehl: geänderte Dateien des aktiven Projekts zeigen, eine zum Vergleich wählen.</summary>
    procedure Show;
  end;

implementation

end.
