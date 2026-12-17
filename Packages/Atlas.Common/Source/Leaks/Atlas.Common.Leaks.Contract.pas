/// <summary>Vertrag der Leckprüfung: Lieferungen der Komposition für die Einrichtung und Datentypen des Leck-Rückspiels
/// (#3840).</summary>
/// <remarks>
/// Vertrag der Leckprüfung: was die Komposition für die Einrichtung (Atlas.Common.Leaks.Setup) liefert, dazu die
/// Datentypen des Leck-Rückspiels (#3840, Atlas.Common.Leaks.Gaps): Leckbericht eines Testlaufs und Ergebnis.</remarks>
unit Atlas.Common.Leaks.Contract;

interface

type
  /// <summary>Ein Rahmen eines Belegungsstapels aus dem Leckbericht.</summary>
  TLeakFrame = record
    /// <summary>Modul aus "Modul+$Offset"; '' ohne.</summary>
    Module: string;
    /// <summary>Offset relativ zur Modulbasis; 0 ohne.</summary>
    Offset: UInt64;
    /// <summary>Routine mit Unit-Namen; '' unaufgelöst.</summary>
    Routine: string;
    /// <summary>Quelltextdatei laut Map; '' unaufgelöst.</summary>
    FileName: string;
    /// <summary>Zeile ab 1; 0 ohne.</summary>
    Line: Integer;
  end;

  /// <summary>Ein Stapel des Berichts: wo Speicher belegt wurde, der übrig blieb. Frames von oben (Belegung) nach
  /// unten (Aufrufer).</summary>
  TLeakStack = record
    Bytes: Int64;
    Blocks: Integer;
    /// <summary>Block von vor dem Test, der im Test wuchs (Zwischenspeicher), kein neues Objekt.</summary>
    Grown: Boolean;
    Frames: TArray<TLeakFrame>;
  end;

  TLeakReport = record
    Stacks: TArray<TLeakStack>;
    /// <summary>Stapel, die der Bericht selbst nur zählt ("… und N weitere Stapel mit M Bytes").</summary>
    OmittedStacks: Integer;
    OmittedBytes: Int64;
  end;

  /// <summary>Ein Befund einer Prüfregel für den Abgleich mit dem Leckbericht.</summary>
  TLeakGapFinding = record
    FileName: string;
    /// <summary>Zeile ab 1.</summary>
    Line: Integer;
    RuleId: string;
  end;

{$SCOPEDENUMS ON}
  TLeakGapState = (Gap, Covered);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Create-Stelle mit Leck: Gap, wenn keine Regel dort meldet, sonst Covered mit den Regeln.</summary>
  TLeakGapEntry = record
    State: TLeakGapState;
    FileName: string;
    Line: Integer;
    Routine: string;
    Bytes: Int64;
    Blocks: Integer;
    Grown: Boolean;
    Rules: TArray<string>;
  end;

  TLeakGapResult = record
    /// <summary>Lücken zuerst, dann nach Bytes absteigend.</summary>
    Entries: TArray<TLeakGapEntry>;
    /// <summary>Stapel des Berichts insgesamt.</summary>
    Stacks: Integer;
    /// <summary>Stapel ohne zuordenbare Stelle im Quelltext des Projekts, nicht verschwiegen.</summary>
    UnmatchedStacks: Integer;
    UnmatchedBytes: Int64;
    OmittedStacks: Integer;
    OmittedBytes: Int64;
    GapCount: Integer;
  end;

  /// <summary>Dateizugriffe von außen (Tests ohne Platte).</summary>
  ILeakSetupFiles = interface
    ['{62B7614D-5288-48D9-BA5E-A2FB3237CC5B}']
    /// <summary>True, wenn die Datei AFileName existiert.</summary>
    function FileExists(const AFileName: string): Boolean;
    /// <summary>Liest eine Textdatei; False, wenn sie fehlt.</summary>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

implementation

end.
