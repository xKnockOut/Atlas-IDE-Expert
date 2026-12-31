/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.InsertSpace: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.InsertSpace (#3093): Datentypen und die Schnittstelle der Logik, über
/// die das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.InsertSpace;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  /// <summary>Rows: waagerechte Linie, verschoben wird senkrecht; Columns: senkrechte Linie.</summary>
  TAtlasSpaceAxis = (Rows, Columns);
  /// <summary>Align bezogen auf die Achse: Near = alTop/alLeft, Far = alBottom/alRight, Fill = alClient,
  /// Across = quer ausgerichtet (alLeft/alRight bei Rows).</summary>
  TAtlasSpaceAlign = (None, Near, Far, Fill, Across);
{$SCOPEDENUMS OFF}

  TAtlasSpaceItem = record
    Bounds: TRect;
    Align: TAtlasSpaceAlign;
    /// <summary>An beiden Seiten der Achse verankert ([akTop, akBottom] bei Rows).</summary>
    Stretch: Boolean;
    /// <summary>Steuerelement mit Lage ABounds und Align AAlign; AStretch: darf länger werden.</summary>
    class function Create(const ABounds: TRect; AAlign: TAtlasSpaceAlign; AStretch: Boolean): TAtlasSpaceItem; static;
  end;

  TAtlasSpaceResult = record
    /// <summary>Neue Lage je Steuerelement (gleiche Reihenfolge).</summary>
    Bounds: TArray<TRect>;
    /// <summary>Schneiden die Linie, wachsen aber nicht mit (ohne beide Anker).</summary>
    Untouched: TArray<Integer>;
    /// <summary>Betrag, um den der Parent wächst (negativ: schrumpft); 0 = bleibt.</summary>
    Grow: Integer;
    /// <summary>Tatsächlicher Betrag (Entfernen begrenzt).</summary>
    Amount: Integer;
  end;

  /// <summary>Logik von TAtlasInsertSpace für das Hosting.</summary>
  IAtlasInsertSpace = interface
    /// <summary>Platz AAmount (negativ: entfernen) an der Linie ALine einfügen.</summary>
    ['{219B2D20-C19E-4792-B4EF-53D7F5424EF0}']
    function Apply(const AItems: TArray<TAtlasSpaceItem>; AAxis: TAtlasSpaceAxis; ALine, AAmount: Integer;
      const AClient: TRect; AGrowParent: Boolean): TAtlasSpaceResult;
    /// <summary>Hintere Kante von ARect entlang der Achse: unten bei Zeilen, rechts bei Spalten.</summary>
    function EndOf(const ARect: TRect; AAxis: TAtlasSpaceAxis): Integer;
  end;

implementation

uses
  System.Math;


{ TAtlasSpaceItem }

class function TAtlasSpaceItem.Create(const ABounds: TRect; AAlign: TAtlasSpaceAlign;
  AStretch: Boolean): TAtlasSpaceItem;
begin
  Result.Bounds := ABounds;
  Result.Align := AAlign;
  Result.Stretch := AStretch;
end;

end.
