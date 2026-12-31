/// <summary>Vertrag von „Betroffene bauen“: Projekte mit Grund, Antwort und Argumente des Servers und die Dienste der
/// IDE als Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag von „Betroffene bauen“ (#565): was der Ablauf von der IDE braucht, als Methodenreferenzen. Welche Projekte
/// der Gruppe betroffen sind, entscheidet der Server (atlas.server.groupAffected, Fingerabdruck aus #569 und
/// Abhängigkeiten der Gruppe); Argumente und Antwort des Befehls übersetzt IAtlasAffectedLogic
/// (Atlas.IDE.Build.Affected.Providers.View). Die Shell setzt die Dienste aus der Open Tools API zusammen, Tests aus
/// Fälschungen.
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

  /// <summary>Antwort des Servers auf atlas.server.groupAffected.</summary>
  TAtlasAffectedAnswer = record
    /// <summary>Betroffene Projekte in Bau-Reihenfolge.</summary>
    Projects: TArray<TAtlasAffectedProject>;
    /// <summary>Namen der Projekte, die der Server noch nicht beurteilen kann.</summary>
    Pending: TArray<string>;
    /// <summary>Zahl der Projekte der Gruppe.</summary>
    Total: Integer;
  end;

  /// <summary>Argumente und Antwort des Serverbefehls atlas.server.groupAffected.</summary>
  IAtlasAffectedLogic = interface
    ['{5B0D9E63-2F71-4C8A-9A46-D13E70B8C295}']
    /// <summary>Argumente (JSON-Array) für die Gruppe AGroup, die Compilerversion ACompiler und die Ziele ATargets
    /// (JSON-Array [{"file","config","platform"}]).</summary>
    function Arguments(const AGroup, ACompiler, ATargets: string): string;
    /// <summary>Liest die Antwort des Servers; False, wenn AText kein JSON-Objekt ist.</summary>
    function Read(const AText: string; out AAnswer: TAtlasAffectedAnswer): Boolean;
  end;

  /// <summary>Befehl atlas.server.groupAffected mit Argumenten (JSON-Array) im Hintergrund; die Antwort kommt im
  /// Hauptthread. False, wenn kein Server erreichbar ist.</summary>
  TAtlasAffectedRun = reference to function(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Fragt, welche der Projekte gebaut werden sollen (Reihenfolge bleibt); leer = abgebrochen.</summary>
  TAtlasAffectedChoose = reference to function(const AProjects: TArray<TAtlasAffectedProject>): TArray<string>;

  TAtlasAffectedServices = record
    /// <summary>Übersetzt Argumente und Antwort des Serverbefehls.</summary>
    Logic: IAtlasAffectedLogic;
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
