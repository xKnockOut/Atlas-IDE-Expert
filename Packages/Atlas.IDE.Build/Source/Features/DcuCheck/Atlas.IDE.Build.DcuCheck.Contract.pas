/// <summary>Vertrag der Prüfung auf veraltete und fremde .dcu-Dateien: Kontext, Befunde und Dienste der IDE.</summary>
/// <remarks>
/// Vertrag der Prüfung auf veraltete und fremde .dcu-Dateien (#552): was die Prüfung von der IDE braucht, als
/// Methodenreferenzen. Die Ordner und die Dateien prüft der Server (atlas.server.dcuCheck); das Plugin liefert die
/// Ordner des Projekts und räumt nach Rückfrage auf. Die Shell setzt die Dienste aus der Open Tools API zusammen,
/// Tests aus Fälschungen.</remarks>
unit Atlas.IDE.Build.DcuCheck.Contract;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasDcuKind = (Duplicate, Stale, Foreign);
  {$SCOPEDENUMS OFF}

  /// <summary>Was die Prüfung vom aktiven Projekt wissen muss; Project = '' heißt: kein Projekt.</summary>
  TAtlasDcuContext = record
    /// <summary>Gespeicherte Projektdatei.</summary>
    Project: string;
    Configuration: string;
    Platform: string;
    /// <summary>DCU-Ausgabeordner des Projekts (absolut, Makros aufgelöst); '' ohne.</summary>
    OutputFolder: string;
    /// <summary>Suchpfade des Projekts und Bibliothekspfade der IDE (absolut, Makros aufgelöst).</summary>
    SearchFolders: TArray<string>;
    LibraryFolders: TArray<string>;
    /// <summary>Installationsordner von RAD Studio ($(BDS)); '' ohne.</summary>
    InstallFolder: string;
  end;

  /// <summary>Eine .dcu aus der Antwort des Servers.</summary>
  TAtlasDcuFile = record
    FileName: string;
    Name: string;
    /// <summary>Datum mit Uhrzeit, wie der Server es nennt (jjjj-mm-tt hh:nn:ss).</summary>
    Date: string;
    /// <summary>output, search, library oder install.</summary>
    Role: string;
    /// <summary>Darf die Aktion die Datei anbieten?</summary>
    Removable: Boolean;
  end;

  TAtlasDcuFinding = record
    Kind: TAtlasDcuKind;
    UnitName: string;
    Files: TArray<TAtlasDcuFile>;
    /// <summary>Stale: die jüngere .pas und ihr Datum.</summary>
    Source: string;
    SourceDate: string;
    /// <summary>Foreign: Kopf der Datei und der Bezugsdateien (hexadezimal).</summary>
    Header: string;
    Reference: string;
  end;

  /// <summary>Befehl atlas.server.dcuCheck mit Argumenten (JSON-Array) im Hintergrund; die Antwort kommt im
  /// Hauptthread. False, wenn kein Server erreichbar ist.</summary>
  TAtlasDcuRun = reference to function(const AArgumentsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Startet den Build des Projekts neu (Make); False mit Grund, wenn er nicht startet.</summary>
  TAtlasDcuRebuild = reference to function(const AContext: TAtlasDcuContext; out AReason: string): Boolean;

  TAtlasDcuServices = record
    /// <summary>Das Projekt AProjectFile ('' = das aktive) mit seinen Ordnern; Project = '' ohne; im Hauptthread.
    /// </summary>
    Context: TFunc<string, TAtlasDcuContext>;
    Run: TAtlasDcuRun;
    /// <summary>Verschiebt eine .dcu in den Papierkorb; False, wenn sie bleibt. Der Dienst nimmt keine andere Datei
    /// und nie eine unter dem Installationsordner.</summary>
    Recycle: TFunc<string, Boolean>;
    Rebuild: TAtlasDcuRebuild;
    /// <summary>Zeile in die Gruppe Atlas des Meldungsfensters.</summary>
    Message: TProc<string>;
    /// <summary>Frage mit Ja und Nein; True = Ja.</summary>
    Confirm: TFunc<string, Boolean>;
    /// <summary>Führt die Prozedur später im Hauptthread aus (nicht im Rückruf des Servers).</summary>
    Defer: TProc<TProc>;
    /// <summary>Einstellung build.checkDcus: prüft Atlas nach den Fehlern F2051, F2063 und F2084 von selbst?</summary>
    Enabled: TFunc<Boolean>;
  end;

implementation

end.
