/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Measure: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Measure (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Measure;

interface

uses
  System.Types;

type
  TAtlasMeasureItem = record
    Name: string;
    Bounds: TRect;
    /// <summary>Komponente AName mit Lage ABounds.</summary>
    class function Create(const AName: string; const ABounds: TRect): TAtlasMeasureItem; static;
  end;
{$SCOPEDENUMS ON}
  TAtlasMeasureSide = (Left, Top, Right, Bottom);
  /// <summary>Wo das Paar mit demselben Abstand liegt, vom Bezug aus gesehen.</summary>
  TAtlasMeasurePlace = (None, Above, Below, LeftOf, RightOf);
{$SCOPEDENUMS OFF}

  TAtlasMeasureLine = record
    Side: TAtlasMeasureSide;
    /// <summary>Anfang (an der Kante des Bezugs) und Ende der Linie.</summary>
    FromPoint: TPoint;
    ToPoint: TPoint;
    Distance: Integer;
    /// <summary>Nachbar am Ende; '' = Innenrand des Parents.</summary>
    Target: string;
    /// <summary>Derselbe Abstand kommt bei einem anderen Paar im Parent vor.</summary>
    Same: TAtlasMeasurePlace;
  end;

  TAtlasMeasureSize = record
    Width: Integer;
    Height: Integer;
    /// <summary>Geschwister mit gleicher Breite bzw. Höhe; '' ohne.</summary>
    SameWidth: string;
    SameHeight: string;
  end;

  /// <summary>Logik von TAtlasMeasure für das Hosting.</summary>
  IAtlasMeasure = interface
    /// <summary>Bis zu vier Linien von ASubject zu den nächsten Nachbarn in ASiblings (ohne den Bezug selbst) bzw. zum
    /// Innenrand AInner. Linien mit negativem Abstand (Überlappung) entfallen.</summary>
    ['{D595AA47-77A0-4243-B812-72086EB0B6B4}']
    function Lines(const ASubject: TRect; const ASiblings: TArray<TAtlasMeasureItem>;
      const AInner: TRect): TArray<TAtlasMeasureLine>;
    /// <summary>Breite, Höhe und Geschwister gleicher Größe.</summary>
    function Size(const ASubject: TRect; const ASiblings: TArray<TAtlasMeasureItem>): TAtlasMeasureSize;
    /// <summary>Abstände zwischen AFrom und ATarget (Alt-Taste): waagrecht und senkrecht von Kante zu Kante, enthält
    /// ATarget AFrom, die vier Abstände zu seinem Rand.</summary>
    function Between(const AFrom, ATarget: TRect; const ATargetName: string): TArray<TAtlasMeasureLine>;
    /// <summary>Innenrand: AClient um das Padding verkleinert.</summary>
    function Inner(const AClient: TRect; APadLeft, APadTop, APadRight, APadBottom: Integer): TRect;
    /// <summary>Text an der Linie: „8 px“, gleich „8 px wie oben“; APlaceTexts je Ort (None ungenutzt).</summary>
    function Caption(const ALine: TAtlasMeasureLine; const APlaceTexts: array of string): string;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasMeasureItem }

class function TAtlasMeasureItem.Create(const AName: string; const ABounds: TRect): TAtlasMeasureItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
end;

end.
