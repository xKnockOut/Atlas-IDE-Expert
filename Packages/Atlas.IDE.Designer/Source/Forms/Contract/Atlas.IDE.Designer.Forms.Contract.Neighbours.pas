unit Atlas.IDE.Designer.Forms.Contract.Neighbours;

// Vertrag zu Atlas.IDE.Designer.Forms.Neighbours (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  System.Types;

type
  TAtlasNeighbourItem = record
    Name: string;
    /// <summary>Name des Elternelements; '' = direkt auf dem Formular bzw. nichtvisuell.</summary>
    ParentName: string;
    /// <summary>Lage im Client des Formulars.</summary>
    Bounds: TRect;
    Visual: Boolean;
    /// <summary>Kann Steuerelemente aufnehmen (Panel, GroupBox …).</summary>
    Container: Boolean;
    class function Create(const AName, AParentName: string; const ABounds: TRect; AVisual,
      AContainer: Boolean): TAtlasNeighbourItem; static;
  end;
{$SCOPEDENUMS ON}
  TAtlasNeighbourDirection = (Left, Right, Up, Down);
{$SCOPEDENUMS OFF}

  /// <summary>Logik von TAtlasNeighbours für das Hosting.</summary>
  IAtlasNeighbours = interface
    ['{AA09DB9D-941D-4645-96CB-2FEB44E5F705}']
    function IndexOf(const AItems: TArray<TAtlasNeighbourItem>; const AName: string): Integer;
    function Find(const AItems: TArray<TAtlasNeighbourItem>; AFrom: Integer;
      ADirection: TAtlasNeighbourDirection; ACross: Boolean): Integer;
    function ParentOf(const AItems: TArray<TAtlasNeighbourItem>; AFrom: Integer): Integer;
    function FirstChild(const AItems: TArray<TAtlasNeighbourItem>; AContainer: Integer): Integer;
    function NextContainer(const AItems: TArray<TAtlasNeighbourItem>; AFrom: Integer;
      AForward: Boolean): Integer;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasNeighbourItem }

class function TAtlasNeighbourItem.Create(const AName, AParentName: string; const ABounds: TRect; AVisual,
  AContainer: Boolean): TAtlasNeighbourItem;
begin
  Result.Name := AName;
  Result.ParentName := AParentName;
  Result.Bounds := ABounds;
  Result.Visual := AVisual;
  Result.Container := AContainer;
end;

end.
