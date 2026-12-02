unit Atlas.IDE.Designer.Forms.Contract.Gaps;

// Vertrag zu Atlas.IDE.Designer.Forms.Gaps (#3093): Datentypen und die Schnittstelle der Logik, über die das Hosting
// des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge TAtlasLayoutLogic,
// TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic) an das Hosting.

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
    function Detect(const ARects: TArray<TRect>): TAtlasGapLayout;
    function Respace(const ARects: TArray<TRect>; const ALayout: TAtlasGapLayout; AGap: Integer;
      AAnchor: TAtlasGapAnchor): TArray<TRect>;
    function Snap(AValue: Integer; const AValues: TArray<Integer>; ARange: Integer): Integer;
    function Deviating(const AGaps: TArray<Integer>): TArray<Boolean>;
    function Outside(const ARects: TArray<TRect>; const AClient: TRect): TArray<Boolean>;
    function ParseValues(const AText: string): TArray<Integer>;
    function AnchorOf(const AText: string): TAtlasGapAnchor;
  end;

implementation

end.
