/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.LabelPairs: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.LabelPairs (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.LabelPairs;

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
    /// <summary>Feld zu einem Label in ALabel; Field -1 ohne.</summary>
    ['{CCE2196F-882B-436B-8222-BDC24AD34A20}']
    function FindField(const ALabel: TRect; const AFields: TArray<TRect>;
      ADistance: Integer): TAtlasPairMatch;
    /// <summary>Lage eines neuen Labels der Größe ASize links oder über dem Feld, AGap Abstand.</summary>
    function Place(const AField: TRect; const ASize: TSize; ASide: TAtlasPairSide;
      AGap, AFieldBaseline, ALabelAscent: Integer): TPoint;
    /// <summary>Caption für ein neues Label mit Doppelpunkt.</summary>
    function CaptionFor(const AFieldName, AAbbreviations: string): string;
    /// <summary>Name für ein neues Label: lbl + Feldname ohne Präfix.</summary>
    function NameFor(const AFieldName: string): string;
    /// <summary>Caption mit „&amp;“ vor dem ersten freien Buchstaben; leer, wenn schon eins da ist oder keiner
    /// frei.</summary>
    function FreeAccelerator(const ACaption, AUsed: string): string;
    /// <summary>Tastenkürzel einer Caption (Zeichen nach dem ersten „&amp;“) als Großbuchstabe; leer ohne.</summary>
    function AcceleratorOf(const ACaption: string): string;
    /// <summary>Lage des Labels ALabel an seinem Feld: darüber auf die Textkante, links auf die Grundlinie
    /// (ALabelAscent: Grundlinie unter Top; ohne Grundlinien, Werte unter 0, bleibt Top).</summary>
    function Snapped(const ALabel, AField: TRect; ASide: TAtlasPairSide;
      ALabelAscent, AFieldBaseline: Integer): TPoint;
    /// <summary>Lage des Labels, wenn sein Feld von AOldField nach ANewField wandert: um denselben Weg.</summary>
    function Follow(const ALabel, AOldField, ANewField: TRect): TPoint;
    /// <summary>Seite neuer Labels: darüber oder links (designer.labelPairs.newLabelPosition).</summary>
    function NewSide(AAbove: Boolean): TAtlasPairSide;
    /// <summary>Abstand eines neuen Labels zur Seite ASide.</summary>
    function GapOf(ASide: TAtlasPairSide): Integer;
  end;

implementation

end.
