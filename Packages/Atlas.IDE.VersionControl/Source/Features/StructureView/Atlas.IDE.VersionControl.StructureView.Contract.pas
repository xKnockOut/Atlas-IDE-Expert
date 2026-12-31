/// <summary>Vertrag des Strukturvergleichs: beide Stände einer Datei, die Änderungen je Klasse und Methode und die
/// Dienste der IDE.</summary>
/// <remarks>
/// Vertrag des Strukturvergleichs (#3954): die beiden Stände, die die IDE dem Betrachter „Atlas (Struktur)“ übergibt,
/// die Änderungen, die der Server dazwischen findet (atlas.server.compareUnits), und die Dienste, die die Shell
/// hereinreicht (Austausch mit dem Server, Serverbefehl, andere Units derselben Änderung, Stelle im Editor,
/// Zeilenvergleich der ganzen Datei).
/// </remarks>
unit Atlas.IDE.VersionControl.StructureView.Contract;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Art einer Änderung, in der Reihenfolge der Namen im Protokoll: geändert, neu, entfernt, in der Datei
  /// verschoben, in eine andere Unit verschoben, umbenannt, Bezeichner überall ersetzt.</summary>
  TAtlasStructureChangeKind = (Changed, Added, Removed, Moved, MovedToUnit, Renamed, IdentifierRenamed);
{$SCOPEDENUMS OFF}

  /// <summary>Block von Zeilen eines Stands ab 1, beide eingeschlossen.</summary>
  TAtlasStructureLines = record
    First: Integer;
    Last: Integer;
  end;

  /// <summary>Stelle im Quelltext: Datei und Zeile ab 1.</summary>
  TAtlasStructurePlace = record
    FileName: string;
    Line: Integer;
  end;

  /// <summary>Eine Änderung zwischen den Ständen.</summary>
  TAtlasStructureChange = record
    Kind: TAtlasStructureChangeKind;
    /// <summary>Name des Elements mit Parametertypen, z. B. TKasse.Buchen(Integer).</summary>
    Name: string;
    /// <summary>Name vorher, wenn er ein anderer war (umbenannt, andere Parameter); sonst leer.</summary>
    OldName: string;
    /// <summary>IdentifierRenamed: Name nachher.</summary>
    NewName: string;
    /// <summary>Hinzugekommene und entfallene Zeilen.</summary>
    AddedLines: Integer;
    RemovedLines: Integer;
    /// <summary>Changed und Renamed: zugleich in der Datei verschoben.</summary>
    Relocated: Boolean;
    /// <summary>Neuer und alter Ort (public, interface …), wenn er sich geändert hat; sonst leer.</summary>
    Place: string;
    OldPlace: string;
    /// <summary>MovedToUnit: Datei der Ziel-Unit und Name des Elements dort.</summary>
    TargetUnit: string;
    TargetName: string;
    /// <summary>MovedToUnit: erste Zeile dort, ab 1; 0 = unbekannt.</summary>
    TargetLine: Integer;
    /// <summary>MovedToUnit: Der Rumpf hat sich dabei geändert.</summary>
    BodyChanged: Boolean;
    /// <summary>IdentifierRenamed: Zahl der ersetzten Stellen.</summary>
    Places: Integer;
    /// <summary>Alle Zeilen im alten und im neuen Stand (Deklaration und Rumpf); leer, wenn es das Element dort nicht
    /// gibt.</summary>
    OldLines: TArray<TAtlasStructureLines>;
    NewLines: TArray<TAtlasStructureLines>;
    /// <summary>Zeile, an der man es dort liest (Rumpf einer Methode), ab 1; 0 ohne.</summary>
    OldLine: Integer;
    NewLine: Integer;
  end;
  /// <summary>Änderungen in der Reihenfolge des Servers.</summary>
  TAtlasStructureChanges = TArray<TAtlasStructureChange>;

  /// <summary>Antwort des Servers.</summary>
  TAtlasStructureAnswer = record
    /// <summary>False: Ein Stand ließ sich nicht lesen (Syntaxfehler), dann ohne Änderungen.</summary>
    Parsed: Boolean;
    /// <summary>Zahl der unveränderten Elemente.</summary>
    Unchanged: Integer;
    Changes: TAtlasStructureChanges;
  end;

  /// <summary>Ein Stand der Datei, wie ihn die IDE übergibt.</summary>
  TAtlasStructureSide = record
    /// <summary>Anzeigename, z. B. r1482 oder Lokal.</summary>
    Caption: string;
    FileName: string;
    Text: string;
  end;

  /// <summary>Beide Stände eines Vergleichs.</summary>
  TAtlasStructureVersions = record
    Old: TAtlasStructureSide;
    New: TAtlasStructureSide;
  end;

  /// <summary>Eine andere Unit, die zu derselben Änderung gehört.</summary>
  TAtlasStructureUnit = record
    FileName: string;
    /// <summary>Stand vorher; '' bei einer neuen Unit.</summary>
    OldText: string;
    NewText: string;
  end;
  /// <summary>Andere geänderte Units der Arbeitskopie für den Strukturvergleich. Startet Prozesse, nur im
  /// Hintergrund.</summary>
  IAtlasStructureUnits = interface
    ['{D2A85E17-90C3-4B6E-A7F4-1C3B68E05D9A}']
    /// <summary>Die anderen Units der Änderung, zu der AVersions in der Arbeitskopie AVcs gehört; leer beim Vergleich
    /// älterer Stände. ABufferText: Text der Datei im Editor, '' wenn sie nicht offen ist.</summary>
    function Read(const AVcs: IAtlasVersionControl; const AVersions: TAtlasStructureVersions;
      const ABufferText: string): TArray<TAtlasStructureUnit>;
  end;

  /// <summary>Austausch mit atlas.server.compareUnits; reine Rechnung ohne IDE.</summary>
  IAtlasStructureComparison = interface
    ['{8B04E6C9-72FD-4A35-93B1-0C6E5A9D28F7}']
    /// <summary>Serverbefehl für den Vergleich.</summary>
    function Command: string;
    /// <summary>Argumente des Befehls als JSON-Text; AUnits: andere Units derselben Änderung.</summary>
    function Arguments(const AVersions: TAtlasStructureVersions; const AUnits: TArray<TAtlasStructureUnit>): string;
    /// <summary>Liest die Antwort; False bei unlesbarer Antwort oder Fehler.</summary>
    function Parse(const AText: string; out AAnswer: TAtlasStructureAnswer): Boolean;
  end;

  /// <summary>Nimmt die anderen Units im Hauptthread entgegen.</summary>
  TAtlasStructureUnitsDone = reference to procedure(const AUnits: TArray<TAtlasStructureUnit>);

  /// <summary>Befehl im Hintergrund an den laufenden Server; False ohne Server. ADone bekommt den JSON-Text der
  /// Antwort ('' bei Fehler oder Zeitlimit).</summary>
  TAtlasStructureRun = reference to function(const ACommand, AArgumentsJson: string; ATimeoutMs: Cardinal;
    const ADone: TProc<string>): Boolean;
  /// <summary>Lädt im Hintergrund die anderen Units der Änderung, zu der AVersions gehört (keine, wenn sich das nicht
  /// sagen lässt); False, wenn nichts gestartet wurde.</summary>
  TAtlasStructureUnitsLoad = reference to function(const AVersions: TAtlasStructureVersions;
    const ADone: TAtlasStructureUnitsDone): Boolean;
  /// <summary>Zeigt Zeile ALine (ab 1) von AFileName im Editor; False, wenn es nicht ging.</summary>
  TAtlasStructureShowPlace = reference to function(const AFileName: string; ALine: Integer): Boolean;
  /// <summary>Zeigt beide Stände der ganzen Datei als Zeilenvergleich.</summary>
  TAtlasStructureTextCompare = reference to procedure(const ATitle, AOldText, ANewText: string);

  /// <summary>Dienste der IDE für das Fenster; die Shell reicht sie herein und nimmt sie beim Abmelden zurück.
  /// </summary>
  TAtlasStructureServices = record
    /// <summary>Argumente und Antwort des Servers.</summary>
    Comparison: IAtlasStructureComparison;
    Run: TAtlasStructureRun;
    LoadUnits: TAtlasStructureUnitsLoad;
    ShowPlace: TAtlasStructureShowPlace;
    CompareText: TAtlasStructureTextCompare;
  end;

implementation

end.
