/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Neighbours: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Neighbours (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Neighbours;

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
    /// <summary>Komponente AName im Elternelement AParentName mit Lage ABounds.</summary>
    class function Create(const AName, AParentName: string; const ABounds: TRect; AVisual,
      AContainer: Boolean): TAtlasNeighbourItem; static;
  end;
{$SCOPEDENUMS ON}
  TAtlasNeighbourDirection = (Left, Right, Up, Down);
{$SCOPEDENUMS OFF}

  /// <summary>Logik von TAtlasNeighbours für das Hosting.</summary>
  IAtlasNeighbours = interface
    /// <summary>Index der Komponente AName; -1 ohne sie.</summary>
    ['{AA09DB9D-941D-4645-96CB-2FEB44E5F705}']
    function IndexOf(const AItems: TArray<TAtlasNeighbourItem>; const AName: string): Integer;
    /// <summary>Nächste Komponente in ADirection von AFrom aus; -1 ohne.</summary>
    function Find(const AItems: TArray<TAtlasNeighbourItem>; AFrom: Integer;
      ADirection: TAtlasNeighbourDirection; ACross: Boolean): Integer;
    /// <summary>Elternelement von AFrom; -1 direkt auf dem Formular.</summary>
    function ParentOf(const AItems: TArray<TAtlasNeighbourItem>; AFrom: Integer): Integer;
    /// <summary>Kind oben links von AContainer; -1 ohne Kinder.</summary>
    function FirstChild(const AItems: TArray<TAtlasNeighbourItem>; AContainer: Integer): Integer;
    /// <summary>Nächster (AForward) bzw. vorheriger Container auf der Ebene des Containers um AFrom, dort das erste
    /// Kind oder ohne Kinder der Container selbst; -1 ohne.</summary>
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
