/// <summary>Vertrag von „Betroffene bauen“: Projekte mit Grund und die Dienste der IDE als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Betroffene bauen“ (#565): was der Ablauf von der IDE braucht, als Methodenreferenzen. Welche Projekte
/// der Gruppe betroffen sind, entscheidet der Server (atlas.server.groupAffected, Fingerabdruck aus #569 und
/// Abhängigkeiten der Gruppe); die Shell setzt die Dienste aus der Open Tools API zusammen, Tests aus Fälschungen.
/// </remarks>
unit Atlas.IDE.Build.Affected.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasAffectedReason = (UnitsChanged, OptionsChanged, NeverBuilt, DependsOn);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein betroffenes Projekt aus der Antwort des Servers, in Bau-Reihenfolge.</summary>
  TAtlasAffectedProject = record
    /// <summary>Pfad der .dproj.</summary>
    FileName: string;
    /// <summary>Dateiname ohne Endung.</summary>
    Name: string;
    Reason: TAtlasAffectedReason;
    /// <summary>UnitsChanged: die Units; DependsOn: das Package; sonst ''.</summary>
    Detail: string;
  end;

  /// <summary>Befehl atlas.server.groupAffected mit Argumenten (JSON-Array) im Hintergrund; die Antwort kommt im
  /// Hauptthread. False, wenn kein Server erreichbar ist.</summary>
  TAtlasAffectedRun = reference to function(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Fragt, welche der Projekte gebaut werden sollen (Reihenfolge bleibt); leer = abgebrochen.</summary>
  TAtlasAffectedChoose = reference to function(const AProjects: TArray<TAtlasAffectedProject>): TArray<string>;

  TAtlasAffectedServices = record
    /// <summary>Gespeicherte .groupproj der geöffneten Projektgruppe; '' ohne.</summary>
    GroupFile: TFunc<string>;
    /// <summary>Compilerversion der IDE.</summary>
    Compiler: TFunc<string>;
    /// <summary>Konfiguration und Plattform der Gruppenprojekte als JSON-Array [{"file","config","platform"}].
    /// </summary>
    Targets: TFunc<string>;
    Run: TAtlasAffectedRun;
    Choose: TAtlasAffectedChoose;
    /// <summary>Baut die Projekte (Dateien der .dproj) in dieser Reihenfolge; False, wenn nichts gestartet wurde.
    /// </summary>
    Build: TFunc<TArray<string>, Boolean>;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
    /// <summary>Führt die Prozedur später im Hauptthread aus (nicht im Rückruf des Servers).</summary>
    Defer: TProc<TProc>;
  end;

implementation

end.
