unit Atlas.IDE.Designer.Forms.Contract.Measure;

// Vertrag zu Atlas.IDE.Designer.Forms.Measure (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
  TAtlasMeasureItem = record
    Name: string;
    Bounds: TRect;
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
    ['{D595AA47-77A0-4243-B812-72086EB0B6B4}']
    function Lines(const ASubject: TRect; const ASiblings: TArray<TAtlasMeasureItem>;
      const AInner: TRect): TArray<TAtlasMeasureLine>;
    function Size(const ASubject: TRect; const ASiblings: TArray<TAtlasMeasureItem>): TAtlasMeasureSize;
    function Between(const AFrom, ATarget: TRect; const ATargetName: string): TArray<TAtlasMeasureLine>;
    function Inner(const AClient: TRect; APadLeft, APadTop, APadRight, APadBottom: Integer): TRect;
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
