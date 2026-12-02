unit Atlas.IDE.Designer.Forms.Contract.Layout;

// Vertrag zu Atlas.IDE.Designer.Forms.Layout (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasLayoutAlign = (None, Top, Bottom, Left, Right, Client, Custom);
  TAtlasLayoutAnchor = (Left, Top, Right, Bottom);
  // Clipped, ScreenWidth und ScreenHeight setzt erst die Vorschau in anderen Skalierungen (#607).
  TAtlasLayoutProblem = (TooSmall, OutRight, OutBottom, OutLeft, OutTop, Overlap, TwoClient, AnchorsWithAlign, Clipped,
    ScreenWidth, ScreenHeight);
{$SCOPEDENUMS OFF}

  TAtlasLayoutAnchors = set of TAtlasLayoutAnchor;

  TAtlasLayoutNode = record
    Name: string;
    ClassName: string;
    /// <summary>Index des Parents in der Liste; -1 = direkt auf dem Formular.</summary>
    Parent: Integer;
    /// <summary>Lage im Client des Parents.</summary>
    Bounds: TRect;
    Align: TAtlasLayoutAlign;
    Anchors: TAtlasLayoutAnchors;
    AlignWithMargins: Boolean;
    /// <summary>Margins als Left, Top, Right, Bottom.</summary>
    Margins: TRect;
    /// <summary>Padding als Left, Top, Right, Bottom (nur Container).</summary>
    Padding: TRect;
    /// <summary>Rand zwischen Lage und Client (Rahmen, Beschriftung einer GroupBox) als Left, Top, Right, Bottom.
    /// </summary>
    Inset: TRect;
    MinWidth: Integer;
    MinHeight: Integer;
    /// <summary>0 = ohne Grenze.</summary>
    MaxWidth: Integer;
    MaxHeight: Integer;
    Visible: Boolean;
    class function Create(const AName, AClassName: string; AParent: Integer; const ABounds: TRect): TAtlasLayoutNode;
      static;
  end;

  TAtlasLayoutFinding = record
    /// <summary>Index des Knotens; -1 = das Formular selbst (Bildschirmgröße).</summary>
    Node: Integer;
    Problem: TAtlasLayoutProblem;
    /// <summary>Pixel, um die es herausragt.</summary>
    Amount: Integer;
    /// <summary>Überlappt: Name des Geschwisters; zwei alClient: Name des anderen.</summary>
    Other: string;
  end;

  /// <summary>Logik von TAtlasFormLayout für das Hosting.</summary>
  IAtlasFormLayout = interface
    ['{4B4328DC-DFC7-43F5-A650-EF01EB87F311}']
    function Arrange(const ANodes: TArray<TAtlasLayoutNode>; const AOldClient, ANewClient: TSize): TArray<TRect>;
    function Problems(const ANodes: TArray<TAtlasLayoutNode>; const ANew: TArray<TRect>;
      const ANewClient: TSize): TArray<TAtlasLayoutFinding>;
    function Constrain(const AClient: TSize; AMinWidth, AMinHeight, AMaxWidth, AMaxHeight: Integer): TSize;
    function InForm(const ANodes: TArray<TAtlasLayoutNode>; const ABounds: TArray<TRect>;
      AIndex: Integer): TRect;
    function ParseSizes(const AText: string): TArray<TSize>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


{ TAtlasLayoutNode }

class function TAtlasLayoutNode.Create(const AName, AClassName: string; AParent: Integer;
  const ABounds: TRect): TAtlasLayoutNode;
begin
  Result := Default(TAtlasLayoutNode);
  Result.Name := AName;
  Result.ClassName := AClassName;
  Result.Parent := AParent;
  Result.Bounds := ABounds;
  Result.Anchors := [TAtlasLayoutAnchor.Left, TAtlasLayoutAnchor.Top];
  Result.Visible := True;
end;

end.
