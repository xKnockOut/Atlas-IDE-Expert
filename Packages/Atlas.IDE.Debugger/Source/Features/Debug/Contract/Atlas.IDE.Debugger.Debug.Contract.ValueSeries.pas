/// <summary>Werteverlauf aus Logpunkten als Vertrag: Treffer, Kennzahlen, IAtlasValueSeries, IAtlasValueSeriesSet und
/// Logik.</summary>
/// <remarks>
/// Werteverlauf aus Logpunkten (#2552) als Vertrag zwischen Logik und Hosting (#3093): Treffer, Kennzahlen,
/// IAtlasValueSeries und IAtlasValueSeriesSet. Umgesetzt in Atlas.IDE.Debugger.Debug.Internals.ValueSeries; das Hosting erreicht
/// diese Logik über TAtlasDebugValueSeriesLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.ValueSeries;

interface

uses
  System.SysUtils;

type
  TAtlasValuePoint = record
    /// <summary>Millisekunden seit Beginn der Sitzung.</summary>
    AtMs: Int64;
    Thread: string;
    Value: Double;
    /// <summary>Keine Zahl: Lücke in der Linie.</summary>
    IsGap: Boolean;
    /// <summary>Zeile im Ereignisprotokoll (zum Springen).</summary>
    Line: string;
  end;

  TAtlasValuePoints = TArray<TAtlasValuePoint>;

  TAtlasValueStats = record
    /// <summary>Treffer samt Lücken.</summary>
    Count: Integer;
    /// <summary>Treffer mit Zahl.</summary>
    Numbers: Integer;
    Min: Double;
    Max: Double;
    Last: Double;
  end;

  /// <summary>Treffer eines Logpunkts, höchstens Limit (die ältesten fallen heraus).</summary>
  IAtlasValueSeries = interface
    /// <summary>Hängt einen Treffer an; über Limit fällt der älteste weg.</summary>
    ['{CB799F27-6EDF-4D76-A034-A73828862955}']
    procedure Add(const APoint: TAtlasValuePoint);
    /// <summary>Höchstzahl ändern; bei weniger fallen die ältesten heraus.</summary>
    procedure SetLimit(ALimit: Integer);
    /// <summary>Höchstzahl der Treffer je Reihe.</summary>
    function Limit: Integer;
    /// <summary>Threads in der Reihenfolge ihres ersten Treffers.</summary>
    function Threads: TArray<string>;
    /// <summary>Treffer des Threads AThread ('' = alle) in Zeitfolge.</summary>
    function PointsOf(const AThread: string): TAtlasValuePoints;
    /// <summary>Kennzahlen der Treffer des Threads AThread ('' = alle): Anzahl samt Lücken, Treffer mit Zahl, Minimum,
    /// Maximum, letzter Wert.</summary>
    function Stats(const AThread: string): TAtlasValueStats;
    /// <summary>„Zeit_s,Thread,Wert“ je Treffer von AThread ('' = alle), Punkt als Dezimaltrenner; Lücken leer.
    /// </summary>
    function ToCsv(const AThread: string): string;
    /// <summary>Lesezugriff für Name.</summary>
    function GetName: string;
    /// <summary>Schreibzugriff für Name.</summary>
    procedure SetName(const AName: string);
    /// <summary>Lesezugriff für Place.</summary>
    function GetPlace: string;
    /// <summary>Lesezugriff für Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Points.</summary>
    function GetPoint(AIndex: Integer): TAtlasValuePoint;
    /// <summary>Anzeigename der Reihe (Vorlage des Logpunkts, umbenennbar).</summary>
    property Name: string read GetName write SetName;
    /// <summary>Stelle des Logpunkts (Datei und Zeile) als Text.</summary>
    property Place: string read GetPlace;
    /// <summary>Anzahl der Treffer.</summary>
    property Count: Integer read GetCount;
    /// <summary>Treffer AIndex (ab 0, ältester zuerst).</summary>
    property Points[AIndex: Integer]: TAtlasValuePoint read GetPoint; default;
  end;

  /// <summary>Reihen der Sitzung je Ort.</summary>
  IAtlasValueSeriesSet = interface
    /// <summary>Vergisst alle Reihen.</summary>
    ['{26104EE6-8841-44C8-A3C7-BD8566E30B09}']
    procedure Clear;
    /// <summary>Reihe zu APlace; nil ohne.</summary>
    function Find(const APlace: string): IAtlasValueSeries;
    /// <summary>Reihe zu APlace, neu mit AName und ALimit, wenn es keine gibt; der Name wird übernommen.</summary>
    function Ensure(const APlace, AName: string; ALimit: Integer): IAtlasValueSeries;
    /// <summary>Lesezugriff für Count.</summary>
    function GetCount: Integer;
    /// <summary>Lesezugriff für Items.</summary>
    function GetItem(AIndex: Integer): IAtlasValueSeries;
    /// <summary>Anzahl der Reihen.</summary>
    property Count: Integer read GetCount;
    /// <summary>Reihe AIndex (ab 0).</summary>
    property Items[AIndex: Integer]: IAtlasValueSeries read GetItem; default;
  end;

  /// <summary>Zeile ALine des Ereignisprotokolls ohne Präfix APrefix und ohne Ort; APlace ist der Ort ('' ohne).
  /// </summary>
  TAtlasValueSplit = reference to function(const ALine, APrefix: string; out AMessage, APlace: string): Boolean;
  /// <summary>Hat die Vorlage ATemplate (Text des Logpunkts) genau einen Platzhalter?</summary>
  TAtlasValueCanRecord = reference to function(const ATemplate: string): Boolean;
  /// <summary>Treffer aus der Zeile AMessage (ohne Präfix und Ort) zur Vorlage ATemplate (Text des Logpunkts); ohne
  /// Zahl eine Lücke. False, wenn die Zeile nicht zur Vorlage passt.</summary>
  TAtlasValuePointOf = reference to function(const ATemplate, AMessage: string; AAtMs: Int64;
    const AThread, ALine: string; out APoint: TAtlasValuePoint): Boolean;
  /// <summary>Kurzer Text eines Werts: ganze Zahlen ohne Nachkommastellen, sonst bis zu 4 Stellen.</summary>
  TAtlasValueTextOf = reference to function(AValue: Double; const AFormat: TFormatSettings): string;
  /// <summary>Neue, leere Reihen.</summary>
  TAtlasValueSeriesSetFactory = reference to function: IAtlasValueSeriesSet;

  /// <summary>Logik des Werteverlaufs für das Hosting.</summary>
  TAtlasDebugValueSeriesLogic = record
    Split: TAtlasValueSplit;
    CanRecord: TAtlasValueCanRecord;
    PointOf: TAtlasValuePointOf;
    ValueText: TAtlasValueTextOf;
    NewSeriesSet: TAtlasValueSeriesSetFactory;
  end;

implementation

end.
