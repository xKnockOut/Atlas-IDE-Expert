/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Gaps: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasLayoutLogic (Atlas.IDE.Designer.Forms.Hosting.LayoutLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Gaps;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasGapAxis = (None, Row, Column);
  TAtlasGapAnchor = (Center, First, Last);
{$SCOPEDENUMS OFF}

  TAtlasGapLayout = record
    Axis: TAtlasGapAxis;
    /// <summary>Indizes der Rechtecke nach Lage (links nach rechts bzw. oben nach unten).</summary>
    Order: TArray<Integer>;
    /// <summary>Abstand zwischen Order[i] und Order[i + 1].</summary>
    Gaps: TArray<Integer>;
  end;

  /// <summary>Lücke zwischen zwei Nachbarn der Gruppe.</summary>
  TAtlasGapPlace = record
    Gap: Integer;
    /// <summary>Mitte der Lücke, quer zur Achse in der Mitte des gemeinsamen Streifens.</summary>
    Center: TPoint;
    /// <summary>Weicht vom häufigsten Abstand ab.</summary>
    Deviating: Boolean;
  end;

  /// <summary>Konstanten von TAtlasGaps, die auch das Hosting braucht.</summary>
  TAtlasGapsConsts = record
  public const
    /// <summary>Höchster Abstand in Pixeln, ab dem ein Wert an einen Rastwert springt.</summary>
    cSnapRange = 3;
    cMaxGap = 1000;
  end;

  /// <summary>Logik von TAtlasGaps für das Hosting.</summary>
  IAtlasGaps = interface
    ['{A04E0C08-3C7D-43C6-B397-57F87CCC3F39}']
    /// <summary>Erkennt, ob ARects eine Reihe oder Spalte bilden, und misst die Abstände; sonst Achse None.</summary>
    function Detect(const ARects: TArray<TRect>): TAtlasGapLayout;
    /// <summary>Alle Abstände der Gruppe auf AGap; Ergebnis in der Reihenfolge von ARects.</summary>
    function Respace(const ARects: TArray<TRect>; const ALayout: TAtlasGapLayout; AGap: Integer;
      AAnchor: TAtlasGapAnchor): TArray<TRect>;
    /// <summary>AValue an den nächsten Wert aus AValues, wenn er höchstens ARange entfernt ist.</summary>
    function Snap(AValue: Integer; const AValues: TArray<Integer>; ARange: Integer): Integer;
    /// <summary>Abstände, die vom häufigsten Abstand abweichen (gedämpft gezeichnet).</summary>
    function Deviating(const AGaps: TArray<Integer>): TArray<Boolean>;
    /// <summary>Lücken zwischen den Nachbarn nach ALayout bei der Lage ARects.</summary>
    function Places(const ARects: TArray<TRect>; const ALayout: TAtlasGapLayout): TArray<TAtlasGapPlace>;
    /// <summary>Ragt das Rechteck aus AClient (Client des Parents)?</summary>
    function Outside(const ARects: TArray<TRect>; const AClient: TRect): TArray<Boolean>;
    /// <summary>Rastwerte aus „4, 8, 12, 16“: Zahlen von 0 bis cMaxGap, sortiert, ohne Doppelte.</summary>
    function ParseValues(const AText: string): TArray<Integer>;
    /// <summary>Anker aus center/first/last; Unbekanntes = Center.</summary>
    function AnchorOf(const AText: string): TAtlasGapAnchor;
  end;

implementation

end.
