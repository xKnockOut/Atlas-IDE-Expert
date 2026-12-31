/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Anchors: Datentypen und die Schnittstelle der Logik, über die
/// das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.Anchors (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Anchors;

interface

uses
  System.Types;

type
{$SCOPEDENUMS ON}
  TAtlasAnchorSide = (Left, Top, Right, Bottom);
  TAtlasAnchorReason = (Aligned, Existing, Fill, WideBottom, Wide, BottomRight, Right, Bottom, Row, FollowsField,
    Default);
{$SCOPEDENUMS OFF}

  TAtlasAnchorSet = set of TAtlasAnchorSide;

  TAtlasAnchorItem = record
    Name: string;
    Bounds: TRect;
    Aligned: Boolean;
    Fill: Boolean;
    Existing: TAtlasAnchorSet;
    /// <summary>Name des Felds bei einem Label mit FocusControl; leer ohne.</summary>
    FocusOf: string;
    /// <summary>Eintrag für die Komponente AName mit Lage ABounds; AAligned: hat Align, AFill: füllende
    /// Klasse.</summary>
    class function Create(const AName: string; const ABounds: TRect; AAligned, AFill: Boolean;
      AExisting: TAtlasAnchorSet; const AFocusOf: string): TAtlasAnchorItem; static;
  end;

  TAtlasAnchorSuggestion = record
    Anchors: TAtlasAnchorSet;
    Reason: TAtlasAnchorReason;
    /// <summary>Weicht vom vorhandenen Wert ab (und wird damit angeboten)?</summary>
    Changed: Boolean;
  end;

  /// <summary>Logik von TAtlasAnchorSuggest für das Hosting.</summary>
  IAtlasAnchorSuggest = interface
    /// <summary>Vorschlag je Komponente AItems im Client AClient; „am Rand“ heißt höchstens AEdge Pixel Abstand. Mit
    /// AKeepExisting bleiben gesetzte Anchors.</summary>
    ['{2C5EB794-17D3-4689-B6DA-ACB26F074B8D}']
    function Suggest(const AItems: TArray<TAtlasAnchorItem>; const AClient: TSize; AEdge: Integer;
      AKeepExisting: Boolean): TArray<TAtlasAnchorSuggestion>;
    /// <summary>„L T R B“ mit „-“ für fehlende Seiten.</summary>
    function Text(AAnchors: TAtlasAnchorSet): string;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasAnchorItem }

class function TAtlasAnchorItem.Create(const AName: string; const ABounds: TRect; AAligned, AFill: Boolean;
  AExisting: TAtlasAnchorSet; const AFocusOf: string): TAtlasAnchorItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
  Result.Aligned := AAligned;
  Result.Fill := AFill;
  Result.Existing := AExisting;
  Result.FocusOf := AFocusOf;
end;

end.
