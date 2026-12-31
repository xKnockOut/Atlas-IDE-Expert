/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Layers: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Layers (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Layers;

interface

uses
  System.Types;

type
  TAtlasLayerItem = record
    Name: string;
    Bounds: TRect;
    /// <summary>Fensterbehaftet (TWinControl); fensterlose liegen immer darunter.</summary>
    Windowed: Boolean;
    /// <summary>Steuerelement AName mit Lage ABounds; AWindowed: fensterbehaftet.</summary>
    class function Create(const AName: string; const ABounds: TRect; AWindowed: Boolean): TAtlasLayerItem; static;
  end;

  /// <summary>Logik von TAtlasLayers für das Hosting.</summary>
  IAtlasLayers = interface
    /// <summary>Indizes aller, die ARect schneiden, oberstes zuerst.</summary>
    ['{DE20C308-BF47-4104-8EA8-E6EAEC93595C}']
    function Stack(const AItems: TArray<TAtlasLayerItem>; const ARect: TRect): TArray<Integer>;
    /// <summary>Neue Reihenfolge, wenn AIndex eine Ebene nach vorn (AForward) bzw. hinten geht; nil ohne überlappendes
    /// Steuerelement derselben Art in dieser Richtung.</summary>
    function Step(const AItems: TArray<TAtlasLayerItem>; AIndex: Integer;
      AForward: Boolean): TArray<Integer>;
    /// <summary>Neue Reihenfolge, wenn AIndex ganz nach vorn (AFront) bzw. hinten geht; nil, wenn es schon dort
    /// liegt.</summary>
    function Extreme(const AItems: TArray<TAtlasLayerItem>; AIndex: Integer;
      AFront: Boolean): TArray<Integer>;
  end;

implementation


{ TAtlasLayerItem }

class function TAtlasLayerItem.Create(const AName: string; const ABounds: TRect;
  AWindowed: Boolean): TAtlasLayerItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
  Result.Windowed := AWindowed;
end;

end.
