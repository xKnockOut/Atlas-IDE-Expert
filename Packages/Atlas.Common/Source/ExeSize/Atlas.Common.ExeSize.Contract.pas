/// <summary>Typen für die Größe der exe nach Units (#559) aus der detaillierten Map-Datei.</summary>
/// <remarks>
/// Größe der exe nach Units (#559): Typen für die Auswertung der detaillierten Map-Datei (DCC_MapFile=3). Die
/// Segmentliste der Map nennt je Segment die Länge und die Unit („M=“); gezählt wird je Unit nach Klasse (Code,
/// Daten, BSS, TLS).</remarks>
unit Atlas.Common.ExeSize.Contract;

interface

{$SCOPEDENUMS ON}

type
  /// <summary>Herkunft einer Unit: das Projekt (samt Projektgruppe), eine Bibliothek im Bibliothekspfad
  /// (Drittanbieter), die Delphi-Installation (RTL, VCL …) oder unbekannt.</summary>
  TExeSizeOrigin = (Project, Library_, Installation, Unknown);

  /// <summary>Stand der Map-Datei: Ok (detailliert gelesen), NoMap (keine gefunden), NotDetailed (ohne
  /// Segmentliste, nicht detailliert), Unreadable.</summary>
  TExeSizeMapState = (Ok, NoMap, NotDetailed, Unreadable);

  TExeSizeUnit = record
    Name: string;
    Code: Int64;
    Data: Int64;
    Bss: Int64;
    Tls: Int64;
    /// <summary>Summe der vier Klassen.</summary>
    Total: Int64;
    Origin: TExeSizeOrigin;
    /// <summary>Gelinkt, aber unter der Schwelle.</summary>
    Small: Boolean;
    /// <summary>Klein und mit initialization-Abschnitt: wohl nur deswegen dabei.</summary>
    InitOnly: Boolean;
  end;

  /// <summary>Summe je Herkunft.</summary>
  TExeSizeGroup = record
    Origin: TExeSizeOrigin;
    Units: Integer;
    Total: Int64;
  end;

  TExeSizeReport = record
    /// <summary>Nach Größe absteigend, bei Gleichstand nach Namen.</summary>
    Units: TArray<TExeSizeUnit>;
    /// <summary>Nur Herkünfte mit Units, in der Reihenfolge der Aufzählung.</summary>
    Groups: TArray<TExeSizeGroup>;
    Total: Int64;
    /// <summary>Schwelle in Bytes für Small.</summary>
    Threshold: Int64;
  end;

const
  /// <summary>Vorgabe der Schwelle, unter der eine gelinkte Unit als klein gilt.</summary>
  cExeSizeDefaultThreshold = 64;

implementation

end.
