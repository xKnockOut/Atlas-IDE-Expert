/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormGrid: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet (#3093).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasLayoutLogic (Atlas.IDE.Designer.Forms.Hosting.LayoutLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FormGrid;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasGridLabelAlign = (Left, Right, Above);
{$SCOPEDENUMS OFF}

  TAtlasGridItem = record
    Name: string;
    Bounds: TRect;
    IsLabel: Boolean;
    /// <summary>Feld eines Labels aus FocusControl; leer: nach Lage.</summary>
    Partner: string;
    /// <summary>Grundlinie unter der Oberkante: beim Label der Ascent, beim Feld die Textzeile;
    /// -1 mehrzeilig.</summary>
    Baseline: Integer;
    /// <summary>Steuerelement AName mit Lage ABounds; AIsLabel: Label, APartner: zugehöriges Feld.</summary>
    class function Create(const AName: string; const ABounds: TRect; AIsLabel: Boolean; const APartner: string;
      ABaseline: Integer): TAtlasGridItem; static;
  end;

  TAtlasGridOptions = record
    RowGap: Integer;
    LabelGap: Integer;
    LabelAlign: TAtlasGridLabelAlign;
    EqualWidth: Boolean;
    TwoPerRow: Boolean;
  end;

  TAtlasGridResult = record
    /// <summary>Neue Lage je Eingabe-Index.</summary>
    Bounds: TArray<TRect>;
    /// <summary>Felder (keine Labels) in Lesereihenfolge.</summary>
    TabOrder: TArray<Integer>;
  end;

  /// <summary>Logik von TAtlasFormGrid für das Hosting.</summary>
  IAtlasFormGrid = interface
    ['{C2BA4182-A50D-49A5-97C1-59E1DBA411BB}']
    /// <summary>Neue Lage der Steuerelemente AItems als Raster aus Label-Feld-Einträgen.</summary>
    function Arrange(const AItems: TArray<TAtlasGridItem>;
      const AOptions: TAtlasGridOptions): TAtlasGridResult;
  end;

implementation

{ TAtlasGridItem }

class function TAtlasGridItem.Create(const AName: string; const ABounds: TRect; AIsLabel: Boolean;
  const APartner: string; ABaseline: Integer): TAtlasGridItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
  Result.IsLabel := AIsLabel;
  Result.Partner := APartner;
  Result.Baseline := ABaseline;
end;

end.
