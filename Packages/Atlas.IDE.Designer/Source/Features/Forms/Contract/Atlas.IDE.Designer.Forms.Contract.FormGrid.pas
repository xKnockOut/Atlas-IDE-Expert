/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormGrid: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FormGrid (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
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
    /// <summary>Neue Lage der Steuerelemente AItems als Raster aus Label-Feld-Einträgen.</summary>
    ['{C2BA4182-A50D-49A5-97C1-59E1DBA411BB}']
    function Arrange(const AItems: TArray<TAtlasGridItem>;
      const AOptions: TAtlasGridOptions): TAtlasGridResult;
  end;

implementation

uses
  System.SysUtils,
  System.Math;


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
