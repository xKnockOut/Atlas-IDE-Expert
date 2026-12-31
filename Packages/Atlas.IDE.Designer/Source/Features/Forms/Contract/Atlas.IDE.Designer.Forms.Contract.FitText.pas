/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.FitText: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.FitText (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.FitText;

interface

uses
  System.Types;

type
  TAtlasFitItem = record
    Bounds: TRect;
    /// <summary>Breite des längsten Texts in der Schrift der Komponente.</summary>
    TextWidth: Integer;
    /// <summary>Anteil des Steuerelements: Kästchen bei Checkbox, Pfeil bei ComboBox, Glyph bei Knöpfen.</summary>
    Extra: Integer;
    /// <summary>Breite bleibt (AutoSize oder Align ohne freie Breite).</summary>
    Fixed: Boolean;
    AnchorRight: Boolean;
    /// <summary>Komponente mit Lage ABounds, gemessener Textbreite ATextWidth und Anteil AExtra des
    /// Steuerelements.</summary>
    class function Create(const ABounds: TRect; ATextWidth, AExtra: Integer; AFixed,
      AAnchorRight: Boolean): TAtlasFitItem; static;
  end;

  /// <summary>Logik von TAtlasFitText für das Hosting.</summary>
  IAtlasFitText = interface
    /// <summary>Gemeinsame Breite: das Maximum von Text + APadding + Anteil, mindestens AMinWidth.</summary>
    ['{85F5D6CD-DBEB-4FF4-9DC2-966308F27E2D}']
    function Width(const AItems: TArray<TAtlasFitItem>; APadding, AMinWidth: Integer): Integer;
    /// <summary>Neue Lage aller Komponenten bei der Breite AWidth im Elternelement der Breite AParentWidth.</summary>
    function Apply(const AItems: TArray<TAtlasFitItem>; AWidth, AParentWidth: Integer): TArray<TRect>;
    /// <summary>Zeilen des Texts (CR LF, LF oder CR), „&amp;“ entfernt.</summary>
    function Lines(const AText: string): TArray<string>;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasFitItem }

class function TAtlasFitItem.Create(const ABounds: TRect; ATextWidth, AExtra: Integer; AFixed,
  AAnchorRight: Boolean): TAtlasFitItem;
begin
  Result.Bounds := ABounds;
  Result.TextWidth := ATextWidth;
  Result.Extra := AExtra;
  Result.Fixed := AFixed;
  Result.AnchorRight := AAnchorRight;
end;

end.
