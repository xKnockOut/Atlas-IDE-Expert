/// <summary>Vertrag der Prüfung der Kompilierreihenfolge einer Projektgruppe: Befunde und Dienste der IDE als
/// Methodenreferenzen.</summary>
/// <remarks>
/// Vertrag der Prüfung der Kompilierreihenfolge einer Projektgruppe (#557): was die Prüfung von der IDE braucht, als
/// Methodenreferenzen. Die Gruppe liest und prüft der Server (atlas.server.groupOrder); das Plugin wertet die
/// .groupproj nicht selbst aus. Die Shell setzt die Dienste aus der Open Tools API zusammen, Tests aus Fälschungen.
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

  TAtlasGroupOrderServices = record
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
