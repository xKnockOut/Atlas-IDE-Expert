unit Atlas.IDE.Designer.Forms.Contract.LabelPairs;

// Vertrag zu Atlas.IDE.Designer.Forms.LabelPairs (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasPairSide = (None, Left, Above);
{$SCOPEDENUMS OFF}

  TAtlasPairMatch = record
    /// <summary>Index in den Feldern; -1 ohne Paar.</summary>
    Field: Integer;
    Side: TAtlasPairSide;
  end;

  /// <summary>Logik von TAtlasLabelPairs für das Hosting.</summary>
  IAtlasLabelPairs = interface
    ['{CCE2196F-882B-436B-8222-BDC24AD34A20}']
    function FindField(const ALabel: TRect; const AFields: TArray<TRect>;
      ADistance: Integer): TAtlasPairMatch;
    function Place(const AField: TRect; const ASize: TSize; ASide: TAtlasPairSide;
      AGap, AFieldBaseline, ALabelAscent: Integer): TPoint;
    function CaptionFor(const AFieldName, AAbbreviations: string): string;
    function NameFor(const AFieldName: string): string;
    function FreeAccelerator(const ACaption, AUsed: string): string;
    function AcceleratorOf(const ACaption: string): string;
    function Snapped(const ALabel, AField: TRect; ASide: TAtlasPairSide;
      ALabelAscent, AFieldBaseline: Integer): TPoint;
    function Follow(const ALabel, AOldField, ANewField: TRect): TPoint;
    function NewSide(AAbove: Boolean): TAtlasPairSide;
    function GapOf(ASide: TAtlasPairSide): Integer;
  end;

implementation

end.
