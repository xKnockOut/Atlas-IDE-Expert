/// <summary>Vertrag der Prüfung der Kompilierreihenfolge einer Projektgruppe: Befunde und Dienste der IDE als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag der Prüfung der Kompilierreihenfolge einer Projektgruppe (#557): was die Prüfung von der IDE braucht, als
/// Methodenreferenzen, dazu Argumente und Antworten des Servers (IAtlasGroupOrderLogic, umgesetzt in
/// Atlas.IDE.Build.GroupOrder.Providers.View). Die Gruppe liest und prüft der Server (atlas.server.groupOrder); das
/// Plugin wertet die .groupproj nicht selbst aus. Die Shell setzt die Dienste aus der Open Tools API zusammen, Tests
/// aus Fälschungen.
/// </remarks>
unit Atlas.IDE.Build.GroupOrder.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasGroupOrderKind = (WrongOrder, Cycle);
  {$SCOPEDENUMS OFF}

  /// <summary>Ein Verstoß aus der Antwort des Servers; Namen sind die Dateinamen ohne Endung, Includes die Einträge
  /// der .groupproj.</summary>
  TAtlasGroupOrderFinding = record
    Kind: TAtlasGroupOrderKind;
    ProjectName: string;
    PackageName: string;
    ProjectInclude: string;
    PackageInclude: string;
    /// <summary>Bei Zyklen die Namen der Projekte auf dem Weg.</summary>
    Cycle: TArray<string>;
  end;

  /// <summary>Unterschied zweier Kombinationen im selben DCU-Ordner (#562).</summary>
  TAtlasOutputDirDifference = record
    /// <summary>defines, platform oder switch.</summary>
    Kind: string;
    Name: string;
    ValueA: string;
    ValueB: string;
    OnlyA: TArray<string>;
    OnlyB: TArray<string>;
  end;

  /// <summary>Zwei Kombinationen aus Projekt, Konfiguration und Plattform, die in dasselbe Ziel schreiben.</summary>
  TAtlasOutputDirFinding = record
    /// <summary>True: dieselbe Ausgabedatei (exe, bpl, dcp); sonst derselbe DCU-Ordner.</summary>
    SharedFile: Boolean;
    Target: string;
    NameA: string;
    NameB: string;
    /// <summary>"Debug, Win32".</summary>
    TargetsA: string;
    TargetsB: string;
    Differences: TArray<TAtlasOutputDirDifference>;
  end;

  /// <summary>Befehl atlas.server.groupOrder mit Argumenten (JSON-Array) im Hintergrund; die Antwort kommt im
  /// Hauptthread. False, wenn kein Server erreichbar ist.</summary>
  TAtlasGroupOrderRun = reference to function(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Argumente und Antworten von atlas.server.groupOrder.</summary>
  IAtlasGroupOrderLogic = interface
    ['{7E0B5A64-3C1D-4F92-B8A7-2D95C6E13F48}']
    /// <summary>Argumente der Prüfung von AGroupFile als JSON-Array; mit AOutputDirs auch die Ausgabeordner.</summary>
    function CheckArguments(const AGroupFile: string; AOutputDirs: Boolean): string;
    /// <summary>Argumente zum Eintragen der Abhängigkeiten AFixes in AGroupFile als JSON-Array.</summary>
    function FixArguments(const AGroupFile: string; const AFixes: TArray<TAtlasGroupOrderFinding>): string;
    /// <summary>Liest die Verstöße aus der Antwort des Servers; False, wenn sie keine Antwort der Prüfung ist.
    /// </summary>
    function Read(const AAnswer: string; out AFindings: TArray<TAtlasGroupOrderFinding>): Boolean;
    /// <summary>Liest die Befunde der Ausgabeordner (#562) aus der Antwort; leer ohne.</summary>
    function ReadOutputDirs(const AAnswer: string): TArray<TAtlasOutputDirFinding>;
    /// <summary>Neuer Text der .groupproj aus der Antwort auf FixArguments; '' ohne.</summary>
    function FixedText(const AAnswer: string): string;
  end;

  TAtlasGroupOrderServices = record
    Logic: IAtlasGroupOrderLogic;
    /// <summary>Gespeicherte .groupproj der geöffneten Projektgruppe; '' ohne.</summary>
    GroupFile: TFunc<string>;
    Run: TAtlasGroupOrderRun;
    /// <summary>build.checkOutputDirs: Ausgabeordner mitprüfen (#562).</summary>
    OutputDirs: TFunc<Boolean>;
    /// <summary>Schreibt den Text der .groupproj; False bei einem Fehler.</summary>
    WriteText: TFunc<string, string, Boolean>;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
    /// <summary>Frage mit Ja und Nein; True = Ja.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Führt die Prozedur später im Hauptthread aus (nicht im Rückruf des Servers).</summary>
    Defer: TProc<TProc>;
  end;

implementation

end.
