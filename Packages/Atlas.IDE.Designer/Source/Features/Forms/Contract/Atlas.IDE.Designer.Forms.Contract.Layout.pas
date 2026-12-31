/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Layout: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Layout (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Layout;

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
    /// <summary>Knoten AName der Klasse AClassName unter dem Parent AParent mit Lage ABounds, links oben verankert und
    /// sichtbar.</summary>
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
    /// <summary>Neue Lagen aller Knoten, wenn der Client des Formulars von AOldClient auf ANewClient
    /// wechselt.</summary>
    ['{4B4328DC-DFC7-43F5-A650-EF01EB87F311}']
    function Arrange(const ANodes: TArray<TAtlasLayoutNode>; const AOldClient, ANewClient: TSize): TArray<TRect>;
    /// <summary>Befunde in den neuen Lagen ANew (aus Arrange); Bezug für Überlappung sind die Lagen der
    /// Knoten.</summary>
    function Problems(const ANodes: TArray<TAtlasLayoutNode>; const ANew: TArray<TRect>;
      const ANewClient: TSize): TArray<TAtlasLayoutFinding>;
    /// <summary>Client des Formulars nach den Constraints des Formulars (AMin*, AMax*; 0 = ohne Grenze), bezogen auf
    /// den Client: Rahmen und Titel zählt der Aufrufer heraus.</summary>
    function Constrain(const AClient: TSize; AMinWidth, AMinHeight, AMaxWidth, AMaxHeight: Integer): TSize;
    /// <summary>Lage von Knoten AIndex im Client des Formulars (Lagen der Parents aufaddiert).</summary>
    function InForm(const ANodes: TArray<TAtlasLayoutNode>; const ABounds: TArray<TRect>;
      AIndex: Integer): TRect;
    /// <summary>Größen aus „1366x768, 1920x1080“ (auch mit ×); Unbrauchbares entfällt.</summary>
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
